#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT_BIN="${GODOT_BIN:-godot}"
mkdir -p artifacts
check_log() {
  if rg -n 'SCRIPT ERROR|ERROR:' "$1"; then return 1; fi
}
"$GODOT_BIN" --headless --path . --editor --quit > artifacts/import.log 2>&1
check_log artifacts/import.log
for name in rules movement scene hud; do
  "$GODOT_BIN" --headless --path . --script "tests/${name}_test.gd" > "artifacts/${name}.log" 2>&1
  check_log "artifacts/${name}.log"
  cat "artifacts/${name}.log"
done
"$GODOT_BIN" --headless --path . --quit-after 120 -- --practice > artifacts/smoke.log 2>&1
check_log artifacts/smoke.log
python3 tools/network_test.py

python3 tools/websocket_test.py
