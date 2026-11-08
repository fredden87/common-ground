# Progress

## Current status
Phase 1 in progress. `Defs`, `Grid` (+`checksum()`), `Rng`, `MapGen`, `CityState` (serialisation + checksum) exist with tests. No gameplay/rendering yet.

## Next up
- PLAN.md task 1.4 (Command framework: road_line, bulldoze_rect).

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
- `Rng` wraps RandomNumberGenerator (PCG32); `get_state()/set_state()` for snapshots.
  Never use global randf/randi in sim.
- `MapGen.generate(seed)`: mean-reverting meandering river (edge to edge, off-centre band),
  noisy-ellipse lake in a quadrant grown until ≥6% water (seeds give 6–8%), tree clusters
  (~7% of tiles), map centre mostly clear. `Grid.checksum()` = MD5 hex of all layers.
- `CityState`: `create(seed)` generates map; `add_building(btype, rect, extra)` /
  `remove_building(id)` keep `grid.building` in sync — always use them. `buildings` keyed by
  int id. `to_dict()` is JSON-safe (layers base64, buildings as id-sorted list, rng_state as
  string). `checksum()` = md5 of canonical JSON (sorted keys, whole floats→int), so it
  matches after a JSON round-trip. Keep sim numbers ints where possible.
- Test runner reports test files that fail to load/compile as failures.
- Host-authoritative listen server, commands in, deltas/snapshots out (see DESIGN.md).

## Log
- 2026-11-08: Project scaffolded; plan written.
- 2026-11-08: 1.1 Defs & Grid done (7 tests). Hardened test runner against broken test files; removed orphan `tests/test_zz_bad.gd.uid`.
- 2026-11-08: 1.2 Rng & MapGen done (6 tests). First river version drifted diagonally across the map; added mean reversion.
- 2026-11-08: 1.3 CityState done (6 tests). 64-bit RNG state stored as string because JSON numbers are doubles.
