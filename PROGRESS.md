# Progress

## Current status
Phase 1 in progress. `Defs` (constants/enums) and `Grid` (flat packed tile layers) exist
with tests. No gameplay/rendering yet.

## Next up
- PLAN.md task 1.2 (Seeded RNG & map generation).

## Known issues
- (none)

## Decisions
- Godot 4.7.2, GDScript, Forward+ renderer. No external assets; all procedural.
- Tests: custom runner `tests/run_tests.gd`, tests extend `TestCase` (`tests/test_case.gd`).
- Screenshots render with Vulkan on llvmpipe under Xvfb (software, slow but faithful to Forward+).
- Grid layers: `terrain` (GRASS/WATER/TREES — trees are a terrain value, cleared to GRASS),
  `net` (NONE/ROAD/POWER_LINE — a tile is road OR power line), `zone`, `building` (id, 0=none),
  `power`/`water` (derived flags). Index = y*width+x. Road mask bits: E=1,S=2,W=4,N=8.
- Building types `Defs.BType`; grown R/C/I are 1×1; placeables have `Defs.FOOTPRINT`.
- Test runner reports test files that fail to load/compile as failures.
- Host-authoritative listen server, commands in, deltas/snapshots out (see DESIGN.md).

## Log
- 2026-11-08: Project scaffolded; plan written.
- 2026-11-08: 1.1 Defs & Grid done (7 tests). Hardened test runner against broken test files; removed orphan `tests/test_zz_bad.gd.uid`.
