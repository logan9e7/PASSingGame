"""Package a Godot single-thread web export for static hosts with small asset limits.
Usage: python3 tools/package_web.py builds/web /absolute/path/to/dist
"""
import gzip
import hashlib
import json
import re
from pathlib import Path
import shutil
import sys

source, target = map(Path, sys.argv[1:3])
assert (source / 'index.wasm').is_file(), 'Export Godot Web first'
target.mkdir(parents=True, exist_ok=True)
shutil.copy2(Path(__file__).resolve().parent.parent / 'web/GODOT-NOTICES.txt', target / 'GODOT-NOTICES.txt')
for p in source.glob('index.*'):
    if p.name not in ('index.wasm', 'index.pck'):
        shutil.copy2(p, target / p.name)
pack = (source / 'index.pck').read_bytes()
pack_hash = hashlib.sha256(pack).hexdigest()[:16]
pack_name = 'game-' + pack_hash + '.pck'
for old in target.glob('game-*.pck'):
    if old.name != pack_name: old.unlink()
(target / 'index.pck').unlink(missing_ok=True)
(target / pack_name).write_bytes(pack)
(target / 'build.json').write_text(json.dumps({'version': '0.5.0', 'pack': pack_name, 'sha256': hashlib.sha256(pack).hexdigest()}, indent=2))
wasm = (source / 'index.wasm').read_bytes()
(target / 'index.wasm.gz').write_bytes(gzip.compress(wasm, compresslevel=9, mtime=0))
# Explicit decompression keeps this build portable without custom CDN headers.
# Intercept only the same-origin Godot binary; all other requests pass through.
(target / 'compressed-wasm.js').write_text('''(() => {
  const nativeFetch = window.fetch.bind(window);
  const binaryURL = new URL('index.wasm', document.baseURI).href;
  window.fetch = async (input, init) => {
    const url = new URL(input instanceof Request ? input.url : input, document.baseURI);
    if (url.href !== binaryURL) return nativeFetch(input, init);
    if (!('DecompressionStream' in window)) {
      throw new Error('Please use a recent Chrome, Edge, Firefox or Safari to play.');
    }
    const response = await nativeFetch(new URL('index.wasm.gz', document.baseURI), init);
    if (!response.ok) throw new Error('Game download failed (' + response.status + '). Reload to retry.');
    const stream = response.body.pipeThrough(new DecompressionStream('gzip'));
    return new Response(stream, {headers: {'Content-Type': 'application/wasm'}});
  };
})();
''')
p = target / 'index.html'
s = p.read_text().replace('<script src="index.js"></script>', '<script src="compressed-wasm.js"></script>\n\t\t<script src="index.js"></script>')
s = s.replace('<title>Passing Game</title>', '<title>Passing Game · 3D Playground</title>')
s = s.replace('<progress id="status-progress"></progress>', '<p style="z-index:1;font:18px system-ui;background:#142f29;padding:12px 18px;border-radius:12px">Loading your 3D playground…</p><progress id="status-progress" aria-label="Loading game"></progress>')
s = s.replace('<canvas id="canvas">', '<a href="GODOT-NOTICES.txt" target="_blank" rel="noopener" style="position:fixed;bottom:4px;right:8px;z-index:5;font:11px system-ui;color:#d9e4d2;background:#183b32;padding:2px 6px;border-radius:4px">Engine notices</a><canvas id="canvas">')
match = re.search(r'const GODOT_CONFIG = (.*?);', s)
assert match, 'Godot config missing from export'
config = json.loads(match.group(1))
config['mainPack'] = pack_name
config['fileSizes'].pop('index.pck', None)
config['fileSizes'][pack_name] = len(pack)
s = s[:match.start(1)] + json.dumps(config, separators=(',', ':')) + s[match.end(1):]
s = s.replace('</head>', '<meta name="passing-game-build" content="0.5.0-' + pack_hash + '"></head>')
p.write_text(s)
assert gzip.decompress((target / 'index.wasm.gz').read_bytes()) == wasm
print(f'Packaged browser preview: {len(wasm):,} bytes → {(target / "index.wasm.gz").stat().st_size:,} download bytes')
