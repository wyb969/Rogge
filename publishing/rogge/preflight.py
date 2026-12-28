"""Build and test a committed Rogge revision locally. Never push or upload."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile


HERE = Path(__file__).resolve().parent


def prepare(commit, tree, version, digest):
    request = dict(mode="publish", commit=commit, tree=tree, version=version,
                   checks_sha256=digest)
    with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", dir=HERE,
                                     delete=False) as stream:
        temp = Path(stream.name)
        json.dump(request, stream, indent=2)
        stream.write("\n")
    try:
        temp.replace(HERE / "request.json")
    finally:
        temp.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, required=True)
    parser.add_argument("--godot", required=True, help="Godot 4.7.x executable")
    parser.add_argument("--ref", default="HEAD", help="Committed revision to test")
    parser.add_argument("--out", type=Path, help="New or empty output directory")
    parser.add_argument("--prepare", action="store_true",
                        help="Write request.json only after the checks pass")
    args = parser.parse_args()
    binary = shutil.which(args.godot)
    if not binary:
        parser.error("Cannot find Godot executable")
    godot = str(Path(binary).resolve())
    engine = subprocess.check_output([godot, "--version"], text=True).strip()
    if not re.match(r"^4\.7(?:\.|$)", engine):
        parser.error(f"Expected Godot 4.7.x, found {engine}")
    git = ["git", "-C", str(args.repo.resolve())]

    def resolve(rev):
        sha = subprocess.check_output(
            git + ["rev-parse", "--verify", "--end-of-options", rev], text=True
        ).strip()
        if not re.fullmatch("[0-9a-f]{40}", sha):
            parser.error(f"Unexpected Git object ID for {rev}")
        return sha

    commit = resolve(args.ref + "^{commit}")
    tree = resolve(commit + "^{tree}")
    checks = HERE / "checks.txt"
    digest = hashlib.sha256(checks.read_bytes()).hexdigest()
    root = args.out.resolve() if args.out else Path(tempfile.mkdtemp(prefix="rogge-")).resolve()
    root.mkdir(parents=True, exist_ok=True)
    if any(root.iterdir()):
        parser.error("--out must be a new or empty directory")
    print(f"{engine} | {commit} | {root}", flush=True)
    game, web, logs = root / "game", root / "web-build", root / "release-evidence"
    web.mkdir()
    logs.mkdir()
    subprocess.run(git + ["worktree", "add", "--detach", str(game), commit], check=True)
    try:
        project = (game / "project.godot").read_text(encoding="utf-8")
        match = re.search(r'^config/version="([0-9]{8}-[0-9]{6})"$', project, re.M)
        if not match:
            parser.error("Expected config/version in yyyyMMdd-HHmmss format")
        version = match.group(1)
        if "variant/thread_support=false" not in (game / "export_presets.cfg").read_text(encoding="utf-8").splitlines():
            parser.error("Expected the non-threaded Web preset")
        base = [godot, "--headless", "--audio-driver", "Dummy", "--rendering-method",
                "gl_compatibility", "--path", str(game)]
        warmup = ["--editor", "--import", "--quit"]
        export = ["--export-release", "Web", str(web / "index.html")]
        for stage, flags in [("import-warmup", warmup), ("import", warmup), ("export", export)]:
            print(stage, flush=True)
            with (logs / (stage + ".log")).open("wb") as stream:
                subprocess.run(base + flags, cwd=root, stdout=stream,
                               stderr=subprocess.STDOUT, check=True)
        subprocess.run([sys.executable, str(HERE / "check_pack.py"), "--root", str(root),
                        "--godot", godot, "--version", version, "--commit", commit],
                       cwd=root, check=True)
    finally:
        subprocess.run(git + ["worktree", "remove", "--force", str(game)], check=True)
    if hashlib.sha256(checks.read_bytes()).hexdigest() != digest:
        parser.error("checks.txt changed during preflight. Run again.")
    if args.prepare:
        prepare(commit, tree, version, digest)
        print(f"Prepared {HERE / 'request.json'}")
    print(f"Checks passed for {version}. Nothing was uploaded.")


if __name__ == "__main__":
    try:
        main()
    except (OSError, subprocess.CalledProcessError) as exc:
        sys.exit(f"Preflight failed: {exc}")
