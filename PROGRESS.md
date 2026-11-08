# Progress

## Current status
Scaffold only: Godot 4.7 project, headless test runner, `tools/check.sh` gate,
off-screen screenshot tool (`tools/screenshot.sh`). No gameplay yet.

## Next up
- PLAN.md task 1.1 (Defs & Grid).

## Known issues
- (none)

## Decisions
- Godot 4.7.2, GDScript, Forward+ renderer. No external assets; all procedural.
- Tests: custom runner `tests/run_tests.gd`, tests extend `TestCase` (`tests/test_case.gd`).
- Screenshots render with Vulkan on llvmpipe under Xvfb (software, slow but faithful to Forward+).
- Host-authoritative listen server, commands in, deltas/snapshots out (see DESIGN.md).

## Log
- 2026-11-08: Project scaffolded; plan written.
