"""Check the actual Godot Web export locally and in CI. Never contacts itch."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import zipfile

CHECKS = Path(__file__).with_name('checks.txt')
EXIT_AUDIO = re.compile(r'ERROR: \d+ resources still in use at exit \(run with --verbose for details\)\.')
ERROR = re.compile(r'SCRIPT ERROR|Parse Error|^ERROR:')
PASS = re.compile(r'\b(?:OK|PASS)\b')


def names():
    tests = CHECKS.read_text(encoding='utf-8').splitlines()
    if not tests or len(tests) != len(set(tests)) or not all(re.fullmatch(r'smoke_[a-z0-9_]+', t) for t in tests):
        raise ValueError('Invalid or duplicate smoke test in checks.txt')
    return tests


def classify(name, code, log):
    lines = log.splitlines()
    errors = [line for line in lines if ERROR.search(line) and not EXIT_AUDIO.fullmatch(line)]
    warnings = [line for line in lines if 'leaked at exit' in line or EXIT_AUDIO.fullmatch(line)]
    passed = code == 0 and not errors and bool(PASS.search(log))
    return dict(name=name, passed=passed, exit_code=code, runtime_errors=errors, shutdown_warnings=warnings)


def run_test(godot, pack, name, evidence):
    script = 'res://tools/' + name + '.gd'
    args = [str(godot), '--headless', '--rendering-method', 'gl_compatibility', '--audio-driver',
            'Dummy', '--main-pack', str(pack), '--script', script]
    path = evidence / (name + '.log')
    with tempfile.TemporaryDirectory(prefix='rogge-check-') as save, path.open('wb') as stream:
        try:
            code = subprocess.run(args, stdout=stream, stderr=subprocess.STDOUT,
                                  env=dict(os.environ, XDG_DATA_HOME=save),
                                  timeout=240 if name == 'smoke_codex_menu' else 100).returncode
        except subprocess.TimeoutExpired:
            code = 124
            stream.write(b'\nERROR: smoke test timed out\n')
    return classify(name, code, path.read_text(encoding='utf-8', errors='replace'))


def verify_web(web):
    files = sorted(p for p in web.iterdir() if p.is_file())
    manifest = {p.name: dict(bytes=p.stat().st_size, sha256=hashlib.sha256(p.read_bytes()).hexdigest()) for p in files}
    for name in ('index.html', 'index.js', 'index.wasm', 'index.pck'):
        if not manifest.get(name, {}).get('bytes'):
            raise ValueError(f'Missing or empty {name}')
    html = (web / 'index.html').read_text(encoding='utf-8')
    config = json.loads(re.search(r'const (?:GODOT_CONFIG|config) = (\{.*?\});', html).group(1))
    for name, size in config['fileSizes'].items():
        if manifest[name]['bytes'] != size:
            raise ValueError('Wrong size: ' + name)
    return manifest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, required=True)
    parser.add_argument('--godot', type=Path, required=True)
    parser.add_argument('--commit', required=True)
    parser.add_argument('--version', required=True)
    args = parser.parse_args()
    base = args.root.resolve()
    web = base / 'web-build'
    evidence = base / 'release-evidence'
    for stage in ['import', 'export']:
        log = (evidence / (stage + '.log')).read_text(encoding='utf-8', errors='replace')
        if any(ERROR.search(line) for line in log.splitlines()):
            raise SystemExit(f'See {stage}.log for Godot errors')
    manifest = verify_web(web)
    audit = subprocess.run([sys.executable, str(base / 'game/tools/audit_localization.py')],
                           cwd=base, capture_output=True)
    (evidence / 'localization-audit.json').write_bytes(audit.stdout)
    if audit.returncode:
        raise SystemExit('Localization audit failed: ' + audit.stderr.decode(errors='replace')[:500])
    tests = names()
    results = []
    for name in tests:
        row = run_test(args.godot, web / 'index.pck', name, evidence)
        results.append(row)
        print(json.dumps(row), flush=True)
        if not row['passed']:
            print(f"Failed {name}, see {name}.log (exit {row['exit_code']})", file=sys.stderr)
            if os.getenv('GITHUB_ACTIONS') == 'true':
                print(f'::error title=ROGGE {name}::See {name}.log in the release artifact')
    (evidence / 'packed-checks.json').write_text(json.dumps(results, indent=2))
    failed = [r['name'] for r in results if not r['passed']]
    if failed:
        raise SystemExit('Packed checks failed: ' + ', '.join(failed))
    print('ROGGE_WEB_MANIFEST ' + json.dumps(manifest))
    (evidence / 'web-manifest.json').write_text(json.dumps(manifest, indent=2))
    info = dict(repository='wyb969/Rogge', source_commit=args.commit, version=args.version,
                target='ybwangrogger/rogue-white:html', checks=len(results), browser_qa='not run',
                physical_device_qa='not run')
    (evidence / 'release-info.json').write_text(json.dumps(info, indent=2))
    with zipfile.ZipFile(evidence / f'ROGGE-{args.version}-web.zip', 'w', zipfile.ZIP_DEFLATED, compresslevel=6) as z:
        for name in manifest:
            z.write(web / name, name)
    print(f'{len(results)} exported-PCK checks passed.')


if __name__ == '__main__':
    main()
