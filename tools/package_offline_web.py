"""Pack a single-threaded Godot Web export for local play in a modern browser.

Usage: python tools/package_offline_web.py <export directory> <destination.html>
Run after export. Only the generated engine's asset loader is replaced. Code
inside the game still sees the same virtual index.pck file and game arguments.
"""
import argparse
import base64
import gzip
import json
from pathlib import Path


def replace_once(source, marker, replacement):
    if source.count(marker) != 1:
        raise ValueError(f"Unexpected Godot Web template at {marker!r}")
    return source.replace(marker, replacement, 1)


def pack(root, output):
    def b64(data):
        return base64.b64encode(data).decode("ascii")

    page = (root / "index.html").read_text(encoding="utf-8")
    engine = (root / "index.js").read_text(encoding="utf-8")
    if "</script" in engine.lower():
        raise ValueError("Engine contains a script closing tag")
    for name in ("index.icon.png", "index.apple-touch-icon.png"):
        page = page.replace('href="'+name+'"', 'href="data:image/png;base64,' + b64((root/name).read_bytes()) + '"')
    for kind in ("audio", "audio.position"):
        name = f"index.{kind}.worklet.js"
        data = b64((root / name).read_bytes())
        engine = replace_once(engine, 'return `${loadPath}.' + kind + '.worklet.js`;',
                              "return URL.createObjectURL(new Blob([atob('" + data + "')], {type: 'text/javascript'}));")
    engine = replace_once(engine, "return fetch(file).then(function (response) {",
                          "return roggeLocalAsset(file).then(function (response) {")
    packed = {}
    for name in ("index.wasm", "index.pck"):
        data = (root / name).read_bytes()
        packed[name] = b64(gzip.compress(data, compresslevel=6, mtime=0))
    loader = 'const roggeLocalData = ' + json.dumps(packed, separators=(',', ':')) + ';\n' + """
async function roggeLocalAsset(file) {
    const name = file.split('/').pop();
    const encoded = roggeLocalData[name];
    if (!encoded) throw new Error('Missing local asset ' + name);
    if (!globalThis.DecompressionStream) throw new Error('请使用新版浏览器 / Please use a current browser');
    const chunks = [];
    for (let i = 0; i < encoded.length; i += 65536) {
        const str = atob(encoded.slice(i, i+65536));
        const bytes = new Uint8Array(str.length);
        for (let k = 0; k < str.length; k++) bytes[k] = str.charCodeAt(k);
        chunks.push(bytes);
    }
    const type = name.endsWith('.wasm') ? 'application/wasm' : 'application/octet-stream';
    const stream = new Blob(chunks).stream().pipeThrough(new DecompressionStream('gzip'));
    return new Response(stream, {headers: {'Content-Type': type}});
}
"""
    html = replace_once(page, '<script src="index.js"></script>',
                        '<script>\n' + loader + '</script>\n<script>\n' + engine + '\n</script>')
    output.write_text(html, encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('export', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    pack(args.export, args.output)
