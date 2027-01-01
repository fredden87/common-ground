#!/usr/bin/env bash
# Checks which parts of the code may use which (rules: tools/boundary_rules.gd).
set -euo pipefail
cd "$(dirname "$0")/.."
"${GODOT:-godot}" --headless --path . -s res://tools/check_boundaries.gd
