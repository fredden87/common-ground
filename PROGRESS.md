# Progress

## Current status
Phases 1–3 complete: tested simulation, 3D world, full UI (menu, HUD, toolbar, info panel, overlays,
budget, toasts, pause, settings, save slots). Single-player in play; `NetworkManager` + `Lobby` connect peers and hand joiners the city; `CommandRouter` shares commands. Simulation ticks aren't synced yet.
Phase 3B is complete: code is grouped by feature in `core/`, `app/` and `features/<name>/`, and the gate checks the dependency rules.

## Next up
- PLAN.md task 4.4 (Simulation sync): clients must stop running their own ticks. Also make time controls host-only on clients: HUD speed buttons, Space, Budget tax slider, and PauseMenu's speed changes (the host rejects them from clients, but the UI still offers them). The main menu's Join button is disabled until 4.10.

## Known issues
- llvmpipe's shader compiler crashed (signal 11) when building shaders sampled a texture inside a helper function using a varying; inlining into fragment() fixed it. `tools/check.sh` doesn't render, so a shader crash can't fail the gate: always run a real screenshot after shader edits and confirm the "screenshot saved" line. The user has run a macOS build on a MacBook Pro and reports that it works; no other real GPU has been tried.
- Balance note for 6.5: in the demo, plant pollution makes nearby housing unhappy and most industry sits in the red; happiness 50 is the bare level-up threshold.
- ToolController's Esc branch can't run in tests (needs a viewport); cancel() itself is tested.
- Camera input (keys/mouse) is only verified through its maths in unit tests; there's no display here to drive real input. Check by hand when a display is available.
- Perf (for 6.4): on a pathological full 128² map (10.7k buildings) `Utilities.recompute`
  ≈65 ms and `CityState.checksum()` ≈155 ms (JSON of every building). recompute runs after
  every command. Before 4.4 consider a cheaper checksum (grid MD5 + packed building fields)
  and caching per-building rect/indices.
- Tick ≈17 ms with ~400 buildings (Happiness.update ≈6.5 ms, spawn-candidate scan of all
  tiles, Utilities.recompute). 6.4 target is < 8 ms on a full map — consider running
  Happiness every N days (deterministic on `day`) and incremental candidate lists.
- Growth is fast (pop ≈1000 by day 90 with 4 plants, no water). Balance in 6.5.
- Export notes (for 7.1), from a macOS build made by hand with Godot 4.8 standard (nothing about it is in the repo yet):
  a universal macOS export needs `rendering/textures/vram_compression/import_etc2_astc=true`; leave out
  `tests/`, `tools/`, `docs/` and the `test_*.gd` files inside the feature folders; the build is only ad-hoc signed, so macOS blocks
  it until the user allows it under Privacy & Security. The .NET editor can't export to the web, and a web build is untested.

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
- `CityState`: `MapGen.new_city(seed)` makes a fresh city on a generated map; `add_building(btype, rect, extra)` /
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
  Per-command logic lives in `Cmd*`, `RoadCommand` and `BulldozeCommand`; `Commands` is only the
  dispatcher. `CommandUtil` (core) has the shared helpers `check_funds`, `buildings_in`, `cmd_rect`, `rect_from_corners`, `line_path`.
- place_building `{btype, x, y}` (top-left). Footprint must be in bounds, dry, free of
  buildings/roads/lines, and orthogonally touch a road; pump must touch water. Clears trees
  (+$1 each) and zones. Stores `owner` = player_id on the building (for "Built by").
- Utilities: `Commands.apply()` always ends with `Utilities.recompute(state)` (also call it in
  the tick). Power conducts via roads, power lines and building tiles (4-adjacency) from
  plants; road/line tiles of a live network get power=1 even with no spare capacity.
  Water: only *powered* pumps; flows through ROAD tiles only; buildings must touch a
  watered road. Capacity per network allocated oldest-id-first. Usage in
  `Defs.POWER_USE_GROWN` and `Utilities.POWER_USE_PLACED`/`WATER_USE_*` (grown = base×level). Stats: power_capacity/used,
  water_capacity/used. Parks use no power/water.
- Demand: `Demand.compute_from(pop, jobs_c, jobs_i, tax)` is pure; `Demand.update(state)`
  writes stats population/jobs_c/jobs_i/demand_r/c/i (floats −1..1). Constants in `Demand`
  (WORKER_RATIO 0.6, R_SLACK 40, …). Empty city: R=+1, I≈+0.75, C=0. Tax: −0.04/point above 9%.
- Simulation: `Simulation.tick(state)` uses/stores `state.rng_state` (no rng param). The distress,
  spawn and level passes are in `Growth`; `tick` only fixes their order.
  Order: day+1 → distress/abandon/collapse → spawn → level → recompute (if changed) →
  Demand.update. Spawn: zoned empty tile, road within 3, a powered 4-neighbour, global spare
  power ≥ need; chance 0.15+0.7·demand; caps in Growth. Level-up: powered+watered+happiness≥50,
  chance 0.25·demand. Distress (unpowered or happiness<15) 30 days → abandoned (pop/jobs 0);
  abandoned 90 days → removed (zone stays). Grown buildings get a `seed` field for visuals.
  pop/jobs = Growth.GROWN_CAPACITY[type][level] (full immediately).
  Delta keys: day, money, rng_state(str), stats, history, unlocked, next_id, added[],
  updated[] (full building dicts), removed[ids], cleared_trees[tile idx], dirty[x,y,w,h]|[].
  Monthly economy hook goes in tick (1.11).
- Building fields: id,type,zone,level,x,y,w,h,pop,jobs,abandoned,abandoned_days,
  distress_days,happiness,owner(placed),seed(grown).
- Happiness: `Happiness.update(state)` runs at the start of each tick: rebuilds derived
  layers `state.coverage` (Defs.Cover bitmask), `state.pollution` (0–255),
  `state.land_value` (0–100) — NOT serialised; call `Happiness.compute_layers()` after load
  / on clients for overlays — and writes per-building `happiness` + stats.happiness (avg).
  Services other than parks need power to cover. Near-water mask is cached per Grid
  instance (static var) — if terrain ever turns into water later, invalidate it.
  Packed arrays passed into static funcs are mutated in place (tests rely on it).
- Economy: `Economy.monthly()` runs inside the tick on day%30==0 (after Demand.update).
  Taxes: pop×$20 + jobs×$25 × tax%/100 (int division). Upkeep in Defs.UPKEEP + roads $1/2
  tiles + lines $1/5 tiles. stats.last_budget = breakdown dict; history keys money/income/
  expenses/population (≤24 entries); stats.bankrupt_months / stats.bankrupt (bool).
  `Economy.estimate()` for UI projections. Commands `set_tax {rate}` / `set_speed {speed}`
  exist; host-only restriction is the net layer's job (4.4).
- Milestones: Milestones.MILESTONES (pop 100 Village: police+clinic; 500 Town: fire+school;
  2000 City, 10000 Metropolis: titles only — DESIGN's "bigger plants" not implemented yet).
  stats.milestone = highest index reached (−1/absent = none). `Milestones.update()` runs in
  the tick after Demand; delta["milestones"] lists names reached that tick (for toasts).
  Tests that place locked services call `Milestones.unlock_all(s)`.
- Delta rule: any building field changed in a tick MUST put the id in ctx.updated, or clients
  drift (test_delta caught abandoned_days doing this). `Simulation.apply_delta()` applies
  removed→added→updated, recomputes utilities, then copies host stats last.
- SaveSystem: JSON at user://saves/<name>.json, written via .tmp + rename. `load_city()`
  returns null for missing/corrupt/wrong-version files. Names go through validate_filename.
  Call `Happiness.compute_layers()` after load before reading overlay layers.
- GameSession (app/game_session.gd, no class_name since it's an autoload): new_game /
  load_game / save_game, submit(cmd) -> reason, toggle_pause, advance(real_seconds). Signals:
  city_changed (full rebuild), tiles_changed(rect), stats_changed, ticked(delta),
  command_applied, command_rejected(reason, cmd), milestone_reached(name). At most
  Defs.MAX_TICKS_PER_FRAME ticks per frame, excess backlog dropped. Tests instantiate the
  script directly (`load(...).new()`), so they don't touch the autoload.
- World coords: tile (x,y) spans world x..x+4, z = y..y+4; ground at Y=0; map is 512×512.
- CameraRig (in main.tscn, child Camera3D fov 40): rig position = focus. `snap_to(focus,
  distance)` for framing, `edge_scroll` export is off by default (settings toggle in 3.9).
  RMB under 4 px of travel is deliberately not a pan so 2.6 can treat it as "cancel".
  Uses `_unhandled_input`, so UI gets input first.
- TerrainView: single plane (5× map size) + features/terrain/terrain.gdshader; RG8 per-tile data texture
  (R water, G shore distance), built once per city because water never changes. Trees: 3
  MultiMesh variants, placement hashed from city seed + tile; rebuilt only if a changed rect
  really altered a tree tile. `set_grid_visible(bool)` for 2.6. Water visually rounds tile
  corners a little, so its drawn edge isn't exactly the tile edge.
  `MeshUtil.add(st, primitive, xform, color)` composes vertex-coloured meshes (use in 2.10).
- Colour: author palettes in sRGB. Vertex-colour materials need `vertex_color_is_srgb = true`
  (MeshUtil does it); shaders must convert (terrain does `pow(ALBEDO, 2.2)`). Skipping this
  renders everything pale.
- Look (main.tscn): AgX, white 8, procedural sky, sky-independent ambient 0.75, sun 2.6 warm
  with shadows to 900 units, SSAO, light glow, faint fog, saturation 1.08, contrast 1.08.
- TilePicker (main.tscn): `hovered` tile, `NO_TILE` = (-1,-1), signal hovered_changed; returns
  NO_TILE while the mouse is over any Control. `tile_center()` / `world_to_tile()` are the
  shared coordinate helpers.
- ToolController (main.tscn): tool/btype state, `set_tool()`, `current_command()` (feeds 2.8
  previews), signals tool_changed / drag_changed. Hotkeys: 1 road, 2/3/4 zone R/C/I, 5 dezone,
  6 bulldoze, 7 power line, 8 plant, 9 pump; services need the toolbar (3.3). L-shapes take
  the longer leg first. Placement centres the footprint on the cursor. Esc is only consumed
  while a tool is active, leaving it free for the pause menu (3.9).
- RoadView: one mesh per 16×16 chunk from Grid.net; each road tile is a 3×3 of cells (centre +
  connected arms = asphalt, rest = sidewalk). `changed_chunks()` diffs against a net snapshot
  because tick dirty rects are large and usually don't touch roads. Heights: asphalt 0.06,
  sidewalk 0.16, hover highlight 0.24 — ghosts should sit above that. Power lines (poles +
  wires) are drawn here too, though no task names them. Mesh normals come back slightly
  inexact after commit (compressed), so tests must compare them with a tolerance.
- BuildPreview (main.tscn): MultiMesh of ghost tiles + Label3D, fed only by
  `Commands.validate/cost` so the preview can't disagree with the host's rules. Zone previews
  show just the tiles that would really be zoned. Ghosts use depth_test_disabled, at Y 0.3.
- ZoneView (main.tscn): per-chunk quads for zoned tiles with no building, diffed against a
  snapshot like RoadView, at Y 0.05. Mesh vertex colours are 8-bit, so tests need a tolerance.
- BuildingFactory.mesh_for(btype, level, variant): cached ArrayMesh centred on its footprint,
  Y=0, surface 0 body + surface 1 glass (the park has no glass surface, so check get_surface_count()). Placed buildings ignore level/variant, use (type,1,0). `glass_material()` is
  shared: set its `night_amount` (0..1) in 5.1. Glass vertex alpha = lit at night.
  Pieces: BuildingParts; placed shapes: BuildingsPlaced.
- Winding: Godot front faces are clockwise from outside, so (b-a)×(c-a) must oppose the
  normal. Don't paper over it with cull_disabled, which also flips the normals.
- check.sh now fails on SCRIPT ERROR during unit tests, not only during boot.
- BuildingView (main.tscn): one MultiMesh per (type, level, variant), slots tracked by
  InstanceBuckets (swap-remove). Ticks apply `delta` only; commands call `sync_all()` via the
  new GameSession signal `buildings_edited` (a dictionary diff, no mesh rebuild). Instance
  alpha 0 = abandoned: features/buildings/building_body.gdshader greys it and windows stay dark.
  Headless MultiMesh getters return 0, so tests assert on `buckets`, not the MultiMesh.
- DemoCity (app/demo_city.gd): `DemoCity.build(session, ticks)` returns {area, failures}.
  Uses only commands, except starting with $2M. Finds dry land near water, 4×4 blocks (R/R/C/I
  columns), plants on both flanks, up to 5 pumps with their own roads, a civic block whose
  services go in halfway through (once milestones unlock them). Takes a few seconds at boot.
- UI theme: core/theme.tres is the project default (`gui/theme/custom`), so Controls need no
  per-node styling. `UiScale.apply(window, value)` for the setting in 3.9.
- Temporary screenshot code must go inside `_ready` of main.gd, not at the end of the file.
- UI scenes: `session` var injectable, node lookups done in `_ready` (not @onready). In the
  test runner the tree never delivers `_ready`, so tests instantiate the scene and call
  `_ready()` themselves without adding it to the tree. HUD buttons use focus_mode none so
  Space stays pause.
- Toolbar (features/build_tools/toolbar.tscn): buttons generated from `ToolbarData.groups()` (costs read
  from Defs; a test ties hotkey labels to ToolController.HOTKEYS). Icons are `ToolIcons.draw`.
  Lock state only recomputed when `state.unlocked` grows.
- Info panel: clicking with no tool active emits `ToolController.inspect_requested(tile)`.
  `InfoData` builds the text. `Happiness.breakdown()` duplicates `building_happiness()` as an
  itemised list (a tick-speed path stays allocation-light); a test requires they agree, so
  change both together. 4.8 should add "Built by" to `InfoData.rows`.
- Overlays: `OverlayView` (main.tscn) + `OverlayData.pixels(state, mode)` (RGBA per tile).
  Refreshes at most every 0.5 s and only while a mode is on. The same texture goes to both
  building shaders (`overlay_tiles/overlay_strength/map_size_world`), because buildings cover
  the ground under them. Keep overlay sampling inline in `fragment()` (see Known issues).
- `tools/screenshot.sh` deletes the output first, so a crash can't pass on a stale file.
- Budget panel (B or HUD button): rows from `BudgetData.rows(Economy.estimate(state))`; tax via
  `set_tax`. BudgetChart plots income and expenses on one axis; funds are deliberately left
  out (different scale; never dual-axis). Line colours pass the dataviz validator on the panel
  surface: re-run it if you change them. A Range out of the tree doesn't emit value_changed.
- Toasts (UI/Toasts): `Notifier.check(state)` per tick decides what to report (outages on
  start + every 90 days; bankruptcy on transition); milestones via GameSession. Fully mouse
  transparent. `$UI/Toasts._push(Notifier.toast(text, kind))` adds one; 4.8's activity feed
  can reuse it. Temporary screenshot edits: undo them precisely; `git checkout` of main.gd
  also discards real uncommitted work.
- Boot: default opens the menu over a 200-tick demo (delays launch a few seconds, and the boot
  smoke runs it too). `--demo` = grown city in-game; `--newgame` = empty city in-game (use it
  for screenshots of a fresh map; the bare default is now the menu). While the menu is up,
  `_gameplay_nodes()` are PROCESS_MODE_DISABLED and CameraRig.locked is true. Host is a local
  new game until Phase 4. `GameSession.profile` = PlayerProfile (name + colour index into
  Defs.PLAYER_COLORS), saved on Host.
- Settings: `GameSession.settings` (GameSettings, user://settings.json). SettingsPanel only edits
  and signals; main.gd applies (`_apply_settings`) and saves on close. Quality: low = no
  shadows/glow/SSAO, medium = shadows+glow, high = all. Volume drives bus 0 (no audio until 5.7).
- Pause (Esc, UI/PauseMenu): sets speed 0 and restores on close, via commands, so in Phase 4
  it must be host-only or stop pausing for clients. Saves record the pre-pause speed.
  Quit to Menu reloads the scene.
- SaveLoadPanel: `open(mode, speed_to_record)`; two-press delete, "Overwrite" label. main.gd opens
  it from the menu and pause menu and hides the pause menu behind dialogs.
- NetworkManager (autoload, features/multiplayer/): host/join/shutdown, signals hosting_started,
  joined_server, join_failed(reason), server_lost, peer_joined/left. Up to 4 players = host + 3
  clients (PLAN said "max 4 clients"; DESIGN's "up to 4 friends" won). Tests run real ENet on
  loopback: each instance `bind(SceneMultiplayer.new())` and is pumped with `api.poll()`.
  An "ERROR: Couldn't create an ENet host" line in test output is the port-in-use test.
- Never free a Control from inside its own signal: use `call_deferred` for list rebuilds.
- Net messages: `NetworkManager.send(peer, dict, reliable)` / signal message_received(from, dict),
  raw packets via SceneMultiplayer.send_bytes (no RPC paths, so several peers can share a test
  process; bytes_to_var never decodes objects). Treat every field as untrusted and check its
  type before comparing (an int `type` used to crash the handler). Test APIs need
  `root_path = ^"/root"`. `kick_after_flush` uses peer_disconnect_later: a plain disconnect drops
  queued packets.
- Lobby (`GameSession.lobby`): hello → welcome {players, snapshot, size} (var_to_bytes + zstd) or
  reject; player_joined/left broadcasts. `players` = id -> {name, color}; colour clashes get the next
  free one. Bump `Lobby.PROTOCOL_VERSION` on incompatible changes. Snapshots go through
  `SaveSystem.city_from_dict` (validated) and `GameSession.install_city`.
- CommandRouter (`GameSession.router`, set up by `connect_network(net)`): client `submit` sends a
  request and returns "" (the result arrives later as command_applied or command_rejected); host
  validates, applies, broadcasts {seq, cmd} to players in the lobby only. `player_id` is stamped by
  the host from the connection, and never sent by clients (ENet ids are huge and would fail
  `is_safe`, which bounds numbers so a forged line can't loop for billions of tiles).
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
- 2026-11-08: 1.9 Growth/Simulation.tick done (6 tests). Manual run: demand self-balances near 0, growth stops at power capacity.
- 2026-11-08: 1.10 Happiness/services/pollution/land value done (6 tests). Inlined disc stamping + cached water mask: 21→6.5 ms per update.
- 2026-11-08: 1.11 Economy done (7 tests) + set_tax/set_speed commands.
- 2026-11-08: 1.12 Milestones & unlocks done (3 tests); existing tests now unlock_all where they place services.
- 2026-11-08: 1.13 apply_delta done (3 tests). Mirror test found a real desync: abandoned_days never entered the delta; fixed.
- 2026-11-08: 1.14 SaveSystem done (4 tests). Phase 1 complete, 81 tests.
- 2026-11-08: 2.1 GameSession done (8 tests); confirmed the autoload ticks in the real main scene (day 5 after 400 frames).
- 2026-11-08: 2.2 CameraRig done (6 tests). Framing checked by screenshot with a temporary test ground (not committed).
- 2026-11-08: 2.3 TerrainView done (6 tests). Screenshot review: softened harsh water normals and staircased shores, extended shadow range to 900 so trees cast shadows at normal zoom.
- 2026-11-08: 2.4 Lighting & environment done (3 screenshot rounds). The washed-out first result was an sRGB/linear mistake in the palette and vertex colours, not the lighting.
- 2026-11-08: 2.5 TilePicker + hover highlight done (6 tests), placement checked by screenshot with a forced tile.
- 2026-11-08: 2.6 ToolController done (9 tests driving it with real input events).
- 2026-11-08: 2.7 RoadView done (8 tests), shapes reviewed by screenshot with temporary roads.
- 2026-11-08: 2.8 BuildPreview done (7 tests). Screenshot review: smaller sharper label, stronger invalid red, quieter grid, violet demolish colour (the violet itself was not re-screenshotted).
- 2026-11-08: 2.9 ZoneView done (5 tests), reviewed by screenshot with all three zones.
- 2026-11-08: 2.10 BuildingFactory done (8 tests). Screenshot review found windows culled on half the walls (winding), fixed at source incl. roofs and curbs. A bad typed-array ternary slipped past assertions, so the gate now scans unit-test output too.
- 2026-11-08: 2.11 BuildingView done (10 tests). Screenshot used real simulated growth with levels and abandonment forced for variety; abandoned tint replaced by true desaturation because multiply only turned them brown.
- 2026-11-08: 2.12 DemoCity + `--demo` done (5 tests, sharing one build). Phase 2 complete.
- 2026-11-08: 3.1 Theme + UiScale done (5 tests), reviewed with a temporary control gallery.
- 2026-11-08: 3.2 HUD done (8 tests) and shown with live demo stats. Freed the demo tests' shared session, which caused a leak message at exit.
- 2026-11-08: 3.3 Toolbar done (7 tests), reviewed by screenshot; redrew the bulldoze icon.
- 2026-11-08: 3.4 Info panel done (11 tests), shown on a live demo building.
- 2026-11-08: 3.5 Overlays done (13 tests). First version was a ground plane that buildings hid, so buildings now take the colour themselves.
- 2026-11-08: 3.6 Budget panel done (12 tests). Real slider confirmed in the running scene; chart colours validated.
- 2026-11-08: 3.7 Notifications done (10 tests), all three kinds reviewed by screenshot.
- 2026-11-08: 3.8 Main menu + PlayerProfile done (9 tests); Host transition confirmed in the real scene.
- 2026-11-08: 3.9 Pause menu and settings done (10 tests). Gate caught a crash on a malformed settings file; fixed.
- 2026-11-08: 3.10 Save slots done (10 tests); replaced the quicksave slot; real load path confirmed in the running scene. Phase 3 complete.
- 2026-11-08: 4.1 NetworkManager done (11 tests over loopback). 
- 2026-11-08: Correction: a "freed while emitting" engine error first blamed on 4.1 was really 3.10's Delete button freeing itself during its `pressed` signal. Fixed (rebuild deferred); the unneeded network deferral was removed; check.sh now fails on that error.
- 2026-11-08: 4.2 Lobby handshake done (9 tests over loopback). Found: crash on non-string message type, and rejection messages lost to an immediate disconnect.
- 2026-11-08: 4.3 Command routing done (11 tests over loopback, 3 clean gate runs).
- 2026-11-08: Graphics overhaul: day/night cycle with golden-hour start, SSIL, colour-grade LUT, surface-style shaders with weathering, new house plans and lot props, street lamps, traffic and pedestrians, smoke, birds, cloud shadows, build-rise animation, depth of field, far-view LOD meshes, warm UI theme. The ground is flat, so bare soil and rock follow noise rather than slope. Time of day is local to each player (cosmetic).
- 2027-01-01: 3B.1 Flaky ordering test fixed (30 clean runs). The test was wrong, not `CommandRouter`: commands from different players race to the host, so the number of refused bulldozes varies. It now waits until every command is either applied or refused.
- 2027-01-01: 3B.2 Safety net done. The test runner searches `tests/`, `core/`, `features/` and `app/` recursively and fails below `MIN_TESTS` (the exact count: raise it when adding tests). `tests/test_golden.gd` plays all 8 command types over 200 ticks and compares a recorded checksum. Both checked by hiding a test file and changing an RNG call.
- 2027-01-01: 3B.3 Moved the shared files to `core/` and the composition root to `app/` (main scene, GameSession autoload and theme paths updated in project.godot). The demo and menu screenshots are pixel-identical to before, rendered with `--fixed-fps 30`, which makes them repeatable.
- 2027-01-01: 3B.4 Pilot slice `features/economy/`: sim, budget panel, chart, scene and tests side by side. The user approved the layout. The pilot showed that two panels reach into `app/hud` (budget panel: its button signal; save panel: its date and number text), which rule 1 forbids; 3B.10 fixes that.
- 2027-01-01: 3B.5 Moved terrain, zoning, utilities and growth, one slice at a time with a gate run after each. Demo renders after the terrain, zoning and growth moves are pixel-identical to the original (utilities has no views).
- 2027-01-01: 3B.6 Moved progression, saves, settings and inspector, one slice at a time with a gate run after each. Demo and menu renders are pixel-identical after every move.
- 2027-01-01: 3B.7 Moved roads, traffic and atmosphere with their shaders, one slice at a time with a gate run after each. Demo and menu renders are pixel-identical after every move.
- 2027-01-01: 3B.8 Moved buildings, happiness and build_tools with their shaders, one slice at a time with a gate run after each. Demo and menu renders are pixel-identical after every move.
- 2027-01-01: 3B.9 Moved multiplayer to `features/multiplayer/`, including the NetworkManager autoload path. `scripts/`, `scenes/`, `shaders/` and `ui/` are gone.
- 2027-01-01: 3B.10 Dependency cycles removed: `ViewGroups` (core) holds the group names, `MapGen.new_city` replaces `CityState.create`, `TextFormat` (core) holds the number and date text, and main connects the HUD's budget button to the budget panel. Core uses no feature and no two features depend on each other. Renders pixel-identical.
- 2027-01-01: 3B.11 `RoadCommand` (roads), `BulldozeCommand` (build_tools) and `CommandUtil` (core) split out of `commands.gd`, which keeps the types and the dispatch. Golden checksum unchanged.
- 2027-01-01: 3B.12 `Growth` (features/growth) split out of `simulation.gd`: the distress, spawn and level passes. `Simulation.tick` still holds the order in one list. Golden checksum unchanged.
- 2027-01-01: 3B.13 Constants that only one slice uses moved from `Defs` to that slice's class: `Growth`, `Demand`, `Happiness`, `Economy`, `Milestones`, `Utilities`, `Lobby` and the NetworkManager script. Values and golden checksum unchanged.
- 2027-01-01: 3B.14 Boundary check in the gate (`tools/check_boundaries.sh`, rules in `tools/boundary_rules.gd`): layer dependencies, no circles between features, and purity of the files marked `# layer: sim`. A deliberate violation of each rule failed the gate. `test_living_world.gd` and `test_settings_pause.gd` split by feature.
- 2027-01-01: 3B.15 Docs updated: `CLAUDE.md` (folders, dependency rules, layers, where constants and tests live), `README.md`, `LOOP.md` and the migration document. The open tasks in PLAN.md held no old paths.
- 2027-01-01: Docs follow-up to 3B: notes from the first macOS build, which the user ran on a real Mac, and two wording fixes in `CLAUDE.md` and the migration document.
