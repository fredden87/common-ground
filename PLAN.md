# Common Ground — Build Plan

Work top to bottom. Each task is one loop iteration and one commit. A task is done only
when its **Done when** criteria hold and `tools/check.sh` passes. Check the box `[x]` when
done. If a task is too big, split it into sub-tasks right here (e.g. `2.3a`, `2.3b`) and do
the first one. Visual tasks (🎨) require a screenshot reviewed with the Read tool.

Milestone order is deliberate: **playable early, then multiplayer, then polish.**

---

## Phase 1 — Simulation core (pure, headless, tested)

- [x] **1.1 Defs & Grid.** `scripts/sim/defs.gd` (tile types, zone types, costs, map size
  128, building footprints) and `grid.gd` (typed packed arrays per layer: terrain, road,
  zone, building_id, power, water; `in_bounds`, `get/set`, neighbours).
  *Done when:* tests cover bounds, set/get, neighbours.
- [x] **1.2 Seeded RNG & map generation.** `rng.gd` wrapper (deterministic from seed);
  `mapgen.gd` makes a river + lake and tree clusters from a seed.
  *Done when:* same seed → identical grid (test via checksum); water ≈ 5–12% of tiles.
- [x] **1.3 CityState + serialization.** `city_state.gd`: grid, buildings dict
  (id → {type, zone, level, x, y, w, h, pop, jobs, abandoned_days}), money, date, tax
  rate, speed, stats, next_id. `to_dict()/from_dict()` and `checksum()`.
  *Done when:* round-trip test equal; checksum stable and changes on any edit.
- [x] **1.4 Command framework.** `commands.gd`: `validate(state, cmd) -> String` (""=ok,
  else reason) and `apply(state, cmd) -> Rect2i` (changed area). Cmd is a Dictionary
  `{type, player_id, ...}`. Implement `road_line` (straight/L from a→b), `bulldoze_rect`.
  Costs deducted; insufficient funds rejected; water rejected; trees cleared.
  *Done when:* tests for valid/invalid road placement, costs, bulldoze refunds nothing.
- [x] **1.5 Zoning commands.** `zone_rect` (R/C/I, only within 3 tiles of a road, skips
  occupied), `dezone_rect`. *Done when:* tests incl. road-distance rule.
- [x] **1.6 Placeable buildings.** `place_building` for power plant, water pump (adjacent
  to water), police, fire, clinic, school, park; footprint checks; must touch a road.
  *Done when:* tests for footprint overlap, road adjacency, pump-water rule.
- [x] **1.7 Utilities networks.** `utilities.gd`: flood-fill power from plants through
  roads/power lines/buildings (adjacency), capacity vs. demand; water likewise from pumps
  through roads (pipes under roads). Add `power_line` command. Recompute on change.
  *Done when:* tests: connected building powered, disconnected not, over-capacity → some
  unpowered deterministically.
- [x] **1.8 Demand (RCI).** `demand.gd` computing R/C/I in −1..1 from pop, jobs, stats.
  *Done when:* tests for empty city (R positive), job surplus, etc.
- [x] **1.9 Growth.** `simulation.gd` `tick(state, rng)`: date advance; spawn/level/abandon
  buildings per DESIGN rules with a per-tick cap; returns a **delta** (changed tiles,
  buildings added/removed/updated, stats). *Done when:* test: zoned + road + power → grows
  over N ticks; no power → no growth; deterministic for same seed.
- [x] **1.10 Happiness, services, pollution, land value.** Coverage radii, per-building
  happiness, pollution from industry, land value. *Done when:* tests for coverage effect.
- [x] **1.11 Economy.** Monthly income/expenses, tax rate effect on demand/happiness,
  history arrays (last 24 months) for charts. *Done when:* tests for monthly balance.
- [x] **1.12 Milestones & unlocks.** Population thresholds unlock tools; state stores
  unlocked set; commands validate unlocks. *Done when:* tests.
- [x] **1.13 Delta apply.** `apply_delta(state, delta)` so clients can mirror host
  results exactly. *Done when:* test: host state after tick == client state after delta
  (checksums equal) across 200 ticks with random commands.
- [x] **1.14 Save/Load.** `save_system.gd`: write/read `user://saves/*.json` with version
  field. *Done when:* round-trip test.

## Phase 2 — Playable single-player in 3D

- [x] **2.1 GameSession autoload.** Owns CityState, timer-driven ticks by speed, `submit()`
  (local path for now), signals. Register in `project.godot`. Boot smoke still clean.
- [x] **2.2 Camera rig.** 🎨 Orbit/pan/zoom (WASD/arrows, mouse drag MMB/RMB, wheel zoom,
  Q/E rotate, edge scroll toggle), smooth interpolation, clamped to map.
- [x] **2.3 Terrain rendering.** 🎨 Ground mesh with grass shader (subtle noise variation
  + optional grid lines when a tool is active), water tiles with animated water shader,
  trees via MultiMesh (2–3 procedural tree shapes, random scale/rotation).
- [x] **2.4 Lighting & environment baseline.** 🎨 WorldEnvironment: procedural sky, AgX,
  SSAO, glow, fog; DirectionalLight3D with soft shadows tuned for the map size.
  *Done when:* screenshot looks warm and clean, no shadow acne.
- [x] **2.5 Tile picking.** Mouse ray → ground plane → tile coords; hover highlight quad.
- [x] **2.6 Tool system + input.** Tool state machine (none, road, zone R/C/I, dezone,
  bulldoze, power line, place X). Drag start/end, Esc cancels, RMB cancels. Hotkeys 1–9.
- [x] **2.7 Road rendering.** 🎨 Auto-tiled road meshes (end, straight, corner, T, cross)
  with lane markings & sidewalk, rebuilt per changed chunk (16×16 chunks).
- [x] **2.8 Build preview ghosts.** 🎨 Translucent preview of road line / zone rect /
  building footprint; red when invalid (with reason tooltip), cost label near cursor.
- [x] **2.9 Zone overlay.** 🎨 Zoned-but-empty tiles shown as tinted soft squares (R green,
  C blue, I yellow).
- [x] **2.10 Procedural buildings.** 🎨 `building_factory.gd`: generates varied meshes per
  zone & level (R: houses → townhouses → apartments; C: shops → offices → glass tower;
  I: sheds → factories with chimneys) from seed; window material with emission mask.
  Service buildings & power plant/pump with distinct recognisable shapes.
- [x] **2.11 World sync from signals.** World updates only changed chunks/buildings on
  `tiles_changed` / delta signals; no full rebuilds per tick. Abandoned buildings greyed.
- [x] **2.12 Demo city.** `--demo` user arg (see `tools/screenshot.sh`) generates a
  representative grown city via commands + fast ticks, and frames the camera nicely.
  Used for all later screenshots. 🎨

## Phase 3 — UI & game flow

- [x] **3.1 Theme.** 🎨 `ui/theme.tres`: rounded panels, soft shadow, palette, font sizes,
  button states. UI scale setting.
- [x] **3.2 HUD top bar.** 🎨 Money (green/red), population, date, speed buttons
  (pause/1×/2×/4×, Space toggles pause), RCI demand bars.
- [x] **3.3 Toolbar.** 🎨 Bottom toolbar with grouped tool buttons, procedural icons
  (drawn via `_draw` or simple SVG strings generated at runtime), tooltips with cost &
  hotkey, locked tools greyed with unlock requirement.
- [x] **3.4 Info panel.** 🎨 Click a building → panel with type, level, residents/jobs,
  power/water status, happiness breakdown.
- [x] **3.5 Overlays.** 🎨 Toggleable heatmaps: power, water, happiness, land value,
  pollution, service coverage (tile colour overlay shader driven by an ImageTexture).
- [x] **3.6 Budget panel.** 🎨 Tax slider, income/expense breakdown, 24-month line chart.
- [x] **3.7 Notifications.** 🎨 Toasts (milestone reached, no power, bankrupt warning).
- [x] **3.8 Main menu.** 🎨 Title screen with animated city in the background (demo city,
  slow camera orbit), buttons Host / Join / Load / Settings / Quit, name + colour picker.
- [x] **3.9 Pause menu & settings.** Save, Load, Settings (volume, UI scale, edge scroll,
  graphics quality: low/med/high toggling SSAO/shadows/glow), Quit to menu.
- [x] **3.10 Save/Load UI.** Save slots list with date & population.

## Phase 3B — Vertical slice migration

Move from layer folders to flat feature slices: `features/<name>/` holds a feature's sim, view, UI,
shaders and tests together. Rules, file map and details: `docs/vertical-slice-migration.md`; read it
before each task. No behaviour changes. Moves (3B.3–3B.9) contain no logic edits.

- [x] **3B.1 Fix the flaky ordering test.** `test_many_commands_from_everyone_stay_in_order` fails
  about half its runs. Find out whether the test or `CommandRouter` is wrong, and fix that.
  Done when: 30 runs in a row pass.
- [x] **3B.2 Safety net.** Test runner searches `tests/`, `core/`, `features/` and `app/` recursively,
  and fails below a minimum test count. Add a golden test: fixed seed + scripted commands + 200 ticks
  → recorded checksum. Update the file map with files added since it was written.
  Done when: a deliberately hidden test file and a changed RNG call each fail the gate.
- [x] **3B.3 `core/` and `app/`.** Move the shared files, autoload, main scene and theme.
  Done when: boot smoke passes and a screenshot matches the one from before. 🎨
- [x] **3B.4 Pilot slice: economy.** Move sim, budget UI, scene and tests. Adjust the rules if
  something feels wrong. Done when: the user has reviewed the layout; don't start 3B.5 before that.
- [x] **3B.5 Simple slices.** terrain, zoning, utilities, growth. One commit per slice. 🎨
- [x] **3B.6 Panel slices.** progression, saves, settings, inspector. One commit per slice. 🎨
- [x] **3B.7 World slices.** roads, traffic, atmosphere. One commit per slice. 🎨
- [x] **3B.8 Connected slices.** buildings, happiness, build_tools. One commit per slice. 🎨
- [x] **3B.9 Multiplayer slice.** Includes the `NetworkManager` autoload path.
  Done when: `scripts/`, `scenes/`, `shaders/` and `ui/` are gone.
- [x] **3B.10 Break dependency cycles.** `ViewGroups` in core; city creation moves to `MapGen`.
  Done when: `core` uses no feature and no two features depend on each other. 🎨
- [x] **3B.11 Split commands.** `RoadCommand`, `BulldozeCommand` and `CommandUtil` leave
  `commands.gd`, which keeps only types and dispatch. Done when: golden checksum is unchanged.
- [x] **3B.12 Split growth.** `Growth` leaves `simulation.gd`; tick order stays in one place.
  Done when: golden checksum is unchanged.
- [x] **3B.13 Move single-slice constants** out of `Defs`. Done when: values and golden checksum
  are unchanged.
- [x] **3B.14 Boundary check.** Split the two mixed test files, then add `tools/check_boundaries.sh`
  to the gate: `# layer: sim` purity, allowed dependencies, no cycles.
  Done when: a deliberate violation of each rule fails the gate.
- [x] **3B.15 Docs.** Update `CLAUDE.md` (architecture, conventions, where constants live),
  `README.md` and `LOOP.md`, and paths in open `PLAN.md` tasks.

## Phase 4 — Multiplayer (the core promise)

- [x] **4.1 NetworkManager autoload.** ENet host(port, max 4 clients)/join(ip, port),
  peer connect/disconnect signals, clean shutdown, errors surfaced to UI.
- [x] **4.2 Lobby/handshake.** On connect, client sends name/colour + protocol version;
  host replies with player list + **full snapshot** (compressed with
  `var_to_bytes` + `compress`); version mismatch rejected with message.
- [x] **4.3 Command routing.** GameSession.submit → if host: validate/apply/broadcast;
  if client: `rpc_id(1, "request_command")`. Host broadcasts `apply_command(seq, cmd)`
  reliable; clients apply in order; rejection feedback to the requester only.
- [ ] **4.4 Simulation sync.** Host ticks; broadcasts tick deltas reliably; clients apply;
  checksum every 30 ticks; mismatch → client requests snapshot. Speed/tax host-only.
- [ ] **4.5 Multiplayer smoke test.** `tools/mp_smoke.sh`: launches headless host + client
  (`--host`, `--join=127.0.0.1`, `--autotest` user args), client submits scripted commands,
  both run ~300 ticks at max speed, both print final checksum; script asserts equal and
  exits non-zero otherwise. Picked up automatically by `tools/check.sh`.
- [ ] **4.6 Presence: cursors.** 🎨 Unreliable cursor + tool broadcast at ~15 Hz,
  interpolated coloured markers with name labels; other players' build ghosts in their
  colour.
- [ ] **4.7 Player list & chat.** 🎨 Top-right player list (colour dot, name, ping);
  chat box (Enter to type), system messages ("Ana joined").
- [ ] **4.8 Activity feed.** Toast "Ana built a Power Plant", attribution stored on
  buildings ("Built by Ana" in info panel).
- [ ] **4.9 Join/leave robustness.** Mid-game join gets snapshot; disconnect removes
  cursor; host quitting returns clients to menu with message; reconnect with same name
  keeps colour. Extend mp_smoke with a second client joining mid-game.
- [ ] **4.10 Join UI.** 🎨 Join dialog (IP, port, recent servers), connecting spinner,
  error states; Host dialog (port, city name, load save or new seed). Show host's LAN IP.
- [ ] **4.11 Latency feel.** Client-side optimistic preview: own placed roads appear
  immediately as pending ghosts until confirmed (rolled back if rejected).

## Phase 5 — Life & visual polish

- [ ] **5.1 Day/night cycle.** 🎨 Sun & sky colours over a day; night: window emission,
  street lights (instanced emissive + few real lights near camera), ambient tweaks.
  Toggle in settings. Screenshot at noon, sunset, night.
- [ ] **5.2 Traffic.** 🎨 Visual-only cars (MultiMesh, several colours) following road
  graph between buildings; density from population; cheap (no physics).
- [ ] **5.3 Pedestrians & details.** 🎨 Tiny pedestrian dots on sidewalks near commercial,
  benches/lamps in parks, chimney smoke particles on industry.
- [ ] **5.4 Construction juice.** 🎨 Buildings rise/scale-in with ease-out bounce, dust
  puff particles; bulldoze poof; road placement pop; level-up sparkle.
- [ ] **5.5 Hover & selection polish.** 🎨 Outline/rim shader on hovered building,
  selection ring, smooth tool cursor.
- [ ] **5.6 Tilt-shift & colour grading.** 🎨 Optional DOF tilt-shift at high zoom,
  colour correction LUT-like adjustments; screenshot comparison before/after.
- [ ] **5.7 Audio.** Procedurally synthesised SFX via `AudioStreamGenerator`/`AudioStreamWAV`
  built in code (click, place, bulldoze, coin, notification), ambient city hum scaling
  with population; volume settings respected.
- [ ] **5.8 Minimap.** 🎨 Corner minimap (ImageTexture from grid, other players' cameras
  as coloured rectangles), click to jump.

## Phase 6 — Game feel & quality

- [ ] **6.1 Tutorial hints.** Contextual first-time tips (place a road, zone, add power).
- [ ] **6.2 Undo.** Ctrl+Z undoes your own last command within 10 s (as an inverse
  command through the host).
- [ ] **6.3 Keyboard shortcuts & help overlay.** F1 shows all shortcuts.
- [ ] **6.4 Performance pass.** Fill 128×128 with demo city; measure frame time and tick
  time headless (`--benchmark` arg prints ms). Targets: tick < 8 ms, no per-frame allocs
  in hot paths, MultiMesh for buildings/cars. Fix hotspots.
- [ ] **6.5 Balance pass.** Run headless 20-year autoplay script; tune growth/economy so a
  reasonable strategy reaches 10k pop in ~60–90 minutes and money doesn't explode.
- [ ] **6.6 Bug sweep.** Write a fuzz test: 5,000 random commands from 3 fake players on
  host+mirror, assert no errors and checksums match. Fix everything found.
- [ ] **6.7 UI consistency review.** 🎨 Screenshot every panel; fix alignment, spacing,
  contrast, text overflow, consistent icons.

## Phase 7 — Ship it

- [ ] **7.1 Export presets.** Windows & Linux presets in `export_presets.cfg`; export
  templates install note in README; `tools/export.sh` (skips gracefully if templates absent).
- [ ] **7.2 README.** What it is, screenshots (from `--demo`), how to host/join (LAN, port
  forward 7777, or tools like Tailscale/ZeroTier), controls, build from source.
- [ ] **7.3 Final polish review.** Fresh-eyes playthrough via screenshots of a full flow
  (menu → host → build → grow → night); list remaining issues in PROGRESS.md and fix the
  top ones as new tasks.

## Phase 8 — Stretch (only when everything above is done)
- [ ] 8.1 Bigger maps option (256×256) with chunk streaming.
- [ ] 8.2 Districts & per-district policies.
- [ ] 8.3 Bus lines.
- [ ] 8.4 Per-player permissions (host can lock bulldozing others' buildings).
- [ ] 8.5 Terrain height & hills.
