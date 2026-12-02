"""Dedicated authority + four real WebSocket clients and a rejected room-code probe."""
import json
import os
from pathlib import Path
import subprocess
import time
root = Path(__file__).resolve().parent.parent
out = root / 'artifacts'
out.mkdir(exist_ok=True)
processes, logs = [], []
try:
    roles = [('intruder', 'Intruder'), ('client', 'Host'), ('client', 'Bee'), ('client', 'Cee'), ('client', 'Dee')]
    if not os.environ.get('WS_TEST_ENDPOINT'):
        roles.insert(0, ('server', 'Server'))
    for role, name in roles:
        report = out / f'websocket-{name}.json'
        report.unlink(missing_ok=True)
        log = open(out / f'websocket-{name}.log', 'w')
        logs.append(log)
        command = [os.environ.get('GODOT_BIN', 'godot'), '--headless', '--path', str(root),
                   '--script', 'tests/websocket_probe.gd', '--', f'--role={role}', f'--name={name}',
                   '--port=24682', f'--report={report}']
        if os.environ.get('WS_TEST_ENDPOINT'):
            command.append('--endpoint=' + os.environ['WS_TEST_ENDPOINT'])
            command.append('--code=' + os.environ.get('WS_TEST_ROOM_CODE', 'TEST42'))
        processes.append((name, report, subprocess.Popen(command, stdout=log, stderr=log)))
        time.sleep(0.7 if role == 'server' else 0.25)
    failed = []
    for name, report, process in processes:
        code = process.wait(timeout=30)
        data = json.loads(report.read_text()) if report.exists() else {'passed': False, 'message': 'Missing report'}
        text = (out / f'websocket-{name}.log').read_text()
        errors = [line for line in text.splitlines() if 'ERROR:' in line]
        print(name, data, errors[:3])
        if code or not data['passed'] or errors:
            failed.append(name)
    if failed:
        raise SystemExit('WebSocket test failed: ' + ', '.join(failed))
finally:
    for _, _, process in processes:
        if process.poll() is None:
            process.terminate()
    for log in logs:
        log.close()
