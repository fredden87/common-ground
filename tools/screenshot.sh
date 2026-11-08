#!/usr/bin/env bash
# Render the game off-screen (Xvfb + Vulkan/llvmpipe, Forward+) and save a PNG.
# Usage: tools/screenshot.sh [out.png] [frames] [extra game args, e.g. --demo]
# Then view the PNG with the Read tool to judge visuals.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="${1:-screenshots/latest.png}"; FRAMES="${2:-90}"; shift $(( $# > 2 ? 2 : $# )) || true
case "$OUT" in /*) ;; *) OUT="$PWD/$OUT";; esac
rm -f "$OUT"  # a stale image must not pass the final check if the render crashes
timeout 180 xvfb-run -a -s "-screen 0 1600x900x24" "${GODOT:-godot}" --path . \
  --rendering-method forward_plus --rendering-driver vulkan \
  -s res://tools/screenshot.gd -- --out="$OUT" --frames="$FRAMES" "$@" 2>&1 \
  | grep -E "screenshot saved|SCRIPT ERROR|Parse Error" || true
test -f "$OUT"
