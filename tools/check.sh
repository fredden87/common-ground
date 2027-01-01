#!/usr/bin/env bash
# Full verification gate. Every loop iteration must pass this before committing.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
echo "== import =="
"$GODOT" --headless --path . --import >/tmp/cg_import.log 2>&1 || { cat /tmp/cg_import.log; exit 1; }
echo "== unit tests =="
"$GODOT" --headless --path . -s res://tests/run_tests.gd 2>&1 | tee /tmp/cg_tests.log
test "${PIPESTATUS[0]}" -eq 0 || exit 1
if grep -E "SCRIPT ERROR|Parse Error|freed or unreferenced" /tmp/cg_tests.log; then
  echo "Script errors during unit tests"; exit 1
fi
echo "== boundaries =="
tools/check_boundaries.sh
echo "== boot smoke (main scene runs 120 frames) =="
"$GODOT" --headless --path . --quit-after 120 >/tmp/cg_boot.log 2>&1 || { cat /tmp/cg_boot.log; exit 1; }
if grep -E "SCRIPT ERROR|Parse Error|ERROR:" /tmp/cg_boot.log; then
  echo "Errors during boot"; exit 1
fi
if [ -x tools/mp_smoke.sh ]; then
  echo "== multiplayer smoke =="
  tools/mp_smoke.sh
fi
echo "ALL CHECKS PASSED"
