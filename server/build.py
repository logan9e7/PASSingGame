"""Prepare the small, graphics-free Godot authority used by Render."""
from pathlib import Path
import hashlib
import os
import shutil
import stat
import subprocess
import urllib.request
import zipfile

ROOT = Path(__file__).resolve().parent.parent
RUNTIME = ROOT / '.runtime'
VERSION = '4.7.2-stable'
ARCHIVE_SHA256 = 'cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4'
NAME = f'Godot_v{VERSION}_linux.x86_64'
RUNTIME.mkdir(exist_ok=True)
binary = RUNTIME / 'godot'
if os.environ.get('GODOT_BIN'):
    shutil.copy2(shutil.which(os.environ['GODOT_BIN']) or os.environ['GODOT_BIN'], binary)
else:
    archive = RUNTIME / 'godot.zip'
    url = f'https://github.com/godotengine/godot-builds/releases/download/{VERSION}/{NAME}.zip'
    with urllib.request.urlopen(url, timeout=180) as response, archive.open('wb') as output:
        shutil.copyfileobj(response, output)
    if hashlib.file_digest(archive.open('rb'), 'sha256').hexdigest() != ARCHIVE_SHA256:
        raise SystemExit('Official Godot archive checksum did not match')
    with zipfile.ZipFile(archive) as source, source.open(NAME) as data, binary.open('wb') as output:
        shutil.copyfileobj(data, output)
    archive.unlink()
binary.chmod(binary.stat().st_mode | stat.S_IXUSR)
project = RUNTIME / 'project'
for relative in ['scripts/core/avatar_catalog.gd', 'scripts/core/round_rules.gd', 'scripts/net/session.gd']:
    destination = project / relative
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(ROOT / relative, destination)
for name in ['project.godot', 'boot.gd', 'boot.tscn']:
    shutil.copy2(ROOT / 'server' / name, project / name)
subprocess.run([str(binary), '--headless', '--path', str(project), '--editor', '--quit'], check=True)
print('Dedicated server runtime prepared', flush=True)
