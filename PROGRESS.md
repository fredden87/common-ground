# Progress

## Current status
Phase 1 in progress. `Defs`, `Grid` (+`checksum()`), `Rng`, `MapGen`, `CityState` (serialisation + checksum), `Commands` (road_line, bulldoze_rect, zone_rect, dezone_rect, place_building, power_line) `Utilities` (power/water networks) and `Demand` (RCI) exist with tests. No gameplay/rendering yet.

## Next up
- PLAN.md task 1.9 (Growth: `scripts/sim/simulation.gd` `tick(state, rng) -> delta`).
  Call `Utilities.recompute` + `Demand.update` in the tick. Pick pop/jobs per level in Defs.

## Known issues
- Perf (for 6.4): on a pathological full 128² map (10.7k buildings) `Utilities.recompute`
  ≈65 ms and `CityState.checksum()` ≈155 ms (JSON of every building). recompute runs after
  every command. Before 4.4 consider a cheaper checksum (grid MD5 + packed building fields)
  and caching per-building rect/indices.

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
- Commands: dict `{type, player_id, ...}` with int fields only (RPC/JSON-safe). Rects are
  `x,y,w,h`; lines `ax,ay,bx,by,vertical_first` (L-shape: horizontal leg first by default).
  `Commands.cost()` gives preview price; `try_apply()` = validate+apply. apply() returns the
  dirty rect (grown by 1 for roads so neighbour road masks refresh).
  Bulldoze: $2 per road/line/tree tile + $2 per footprint tile of every building touched;
  zone-only tiles are free; whole building removed if any of its tiles is in the rect.
  Roads clear zone & trees on their tiles; roads may overwrite power lines.
- Zoning: Manhattan distance ≤3 to a road; skips road/line/water/building tiles and tiles
  already that zone; trees may be zoned (growth clears them later). Rezoning charges $5.
  Dezone is free and also removes grown R/C/I buildings it touches (service buildings stay).
  Per-command logic lives in `Cmd*` helper classes; `Commands` is the dispatcher and exposes
  shared helpers `check_funds`, `buildings_in`, `cmd_rect`, `rect_from_corners`, `line_path`.
- place_building `{btype, x, y}` (top-left). Footprint must be in bounds, dry, free of
  buildings/roads/lines, and orthogonally touch a road; pump must touch water. Clears trees
  (+$1 each) and zones. Stores `owner` = player_id on the building (for "Built by").
- Utilities: `Commands.apply()` always ends with `Utilities.recompute(state)` (also call it in
  the tick). Power conducts via roads, power lines and building tiles (4-adjacency) from
  plants; road/line tiles of a live network get power=1 even with no spare capacity.
  Water: only *powered* pumps; flows through ROAD tiles only; buildings must touch a
  watered road. Capacity per network allocated oldest-id-first. Usage in
  `Defs.POWER_USE_*`/`WATER_USE_*` (grown = base×level). Stats: power_capacity/used,
  water_capacity/used. Parks use no power/water.
- Demand: `Demand.compute_from(pop, jobs_c, jobs_i, tax)` is pure; `Demand.update(state)`
  writes stats population/jobs_c/jobs_i/demand_r/c/i (floats −1..1). Constants in Defs
  (WORKER_RATIO 0.6, R_SLACK 40, …). Empty city: R=+1, I≈+0.75, C=0. Tax: −0.04/point above 9%.
- Test runner reports test files that fail to load/compile as failures.
- Host-authoritative listen server, commands in, deltas/snapshots out (see DESIGN.md).

## Log
- 2026-11-08: Project scaffolded; plan written.
- 2026-11-08: 1.1 Defs & Grid done (7 tests). Hardened test runner against broken test files; removed orphan `tests/test_zz_bad.gd.uid`.
- 2026-11-08: 1.2 Rng & MapGen done (6 tests). First river version drifted diagonally across the map; added mean reversion.
- 2026-11-08: 1.3 CityState done (6 tests). 64-bit RNG state stored as string because JSON numbers are doubles.
- 2026-11-08: 1.4 Commands (road_line, bulldoze_rect) done (8 tests).
- 2026-11-08: 1.5 zone_rect/dezone_rect done in `CmdZone` (5 tests).
- 2026-11-08: 1.6 place_building done in `CmdBuild` (6 tests).
- 2026-11-08: 1.7 Utilities + power_line (`CmdNet`) done (7 tests). Replaced Callable-per-tile flood fill with inline check (79→65 ms on worst case).
- 2026-11-08: 1.8 Demand done (6 tests).
