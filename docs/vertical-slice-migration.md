# Vertical slice migration (flat slices)

Detail for **Phase 3B** in [`PLAN.md`](../PLAN.md). Goal: everything for a feature sits directly in
one folder, with no subfolders per layer. Behaviour, saves and the network protocol don't change.

## Target

```text
app/        composition root: main, GameSession, Simulation, Commands, HUD, menus, demo city
core/       shared by many slices: CityState, Grid, Defs, Rng, camera, mesh helpers, theme
features/
  economy/  economy.gd  budget_panel.gd  budget_panel.tscn  budget_chart.gd  test_economy.gd ...
  roads/    road_command.gd  road_view.gd  street_lights.gd  road.gdshader  test_road_view.gd ...
  ...
tests/      run_tests.gd, test_case.gd, test_sanity.gd, cross-slice tests only
tools/      gate, screenshots and the boundary check
```

`scripts/`, `scenes/`, `shaders/` and `ui/` are gone. Status: done (all of Phase 3B).

### Rules
1. **Dependencies:** `app` may use everything. A feature may use `core`, other features (no cycles)
   and only two things from `app`: `GameSession` and `Commands`. `core` uses neither features nor `app`.
   Test files may use anything, but they still count when looking for cycles between features.
   `tools/check_boundaries.sh` enforces rules 1 and 2; the exact rules are in `tools/boundary_rules.gd`.
2. **Pure sim stays pure.** Flat folders don't show which files are simulation, so each sim file
   carries the comment `# layer: sim` on its first line. A marked file extends `RefCounted`, uses no nodes,
   rendering, networking or autoloads, and refers only to other marked classes. `Simulation` and
   `Commands` must be marked, so everything they reach is covered too.
3. **Tick order is explicit.** `Simulation.tick` stays one readable list in `app/`. Slices never
   register themselves: the order of calls and RNG draws must be the same on every peer.
4. **Shared means used by several slices.** Code used by one slice lives in that slice.
5. Files keep their names and `class_name`s when they move.

## What a dry run showed (2027-01-01, at `587b094`)
All moves below were done at once in a throwaway copy, before the separate `inspector` slice was
added to the map. It imported, booted without errors and rendered the demo city.
- Only path references break: 96 lines in scripts, scenes, shaders, tests and `project.godot`.
  Scenes store no `uid=`, so their paths must be right. `class_name` references need no edits.
- All 321 tests load and run. One is flaky, **and equally so before the move**:
  `test_many_commands_from_everyone_stay_in_order` failed 5 of 8 runs on untouched `main` and 3 of 8
  after the move. It expects 18 accepted commands and got 16 or 17. Task 3B.1 fixes this first,
  because a flaky gate can't protect a refactor.
- Steps 3B.10 to 3B.14 change code and were **not** part of the dry run.

## How to move a slice
1. `git mv` each file **together with its `.uid`**.
2. Replace every old `res://` path: `.gd`, `.tscn`, `.tres`, `.gdshader` (`#include`) and `project.godot`
   (autoloads, main scene, theme).
3. Search for each old path; only history in `PROGRESS.md` may still mention it.
4. Run `tools/check.sh`; the test count must not drop. It doesn't render, so if the slice has shaders or
   views also run `tools/screenshot.sh` and compare with a screenshot from before the move.
5. Commit. Never mix a move with a logic change; that keeps `git log --follow` and reverts useful.

## File map
Made from the files at `587b094` and checked again in 3B.2: every file that existed then is listed. 3B.2 added
`tests/test_golden.gd`. It covers many slices, so it stays in `tests/` with `run_tests.gd`,
`test_case.gd` and `test_sanity.gd`. Files that later tasks added are in "Code changes after the moves" or next
to the code they belong to.

| To | From |
|---|---|
| `core/` | `scripts/sim/`: `city_state.gd`, `defs.gd`, `grid.gd`, `rng.gd`<br>`scripts/ui/`: `ui_scale.gd`<br>`scripts/world/`: `camera_rig.gd`, `instance_buckets.gd`, `mesh_util.gd`<br>`shaders/`: `world_fx.gdshaderinc`<br>`tests/`: `test_camera_rig.gd`, `test_city_state.gd`, `test_grid.gd`, `test_ui_theme.gd`<br>`ui/`: `theme.tres` |
| `app/` | `scenes/`: `main.tscn`<br>`scenes/ui/`: `hud.tscn`, `main_menu.tscn`, `pause_menu.tscn`<br>`scripts/`: `demo_city.gd`, `game_session.gd`, `main.gd`<br>`scripts/sim/`: `commands.gd`, `simulation.gd`<br>`scripts/ui/`: `hud.gd`, `main_menu.gd`, `pause_menu.gd`<br>`tests/`: `test_commands.gd`, `test_delta.gd`, `test_demo_city.gd`, `test_game_session.gd`, `test_hud.gd`, `test_main_menu.gd`, `test_simulation.gd` |
| `features/atmosphere/` | `scripts/world/`: `ambient_view.gd`, `color_grade.gd`, `day_cycle.gd`, `world_look.gd`<br>`shaders/`: `bird.gdshader`, `puff.gdshader`<br>`tests/`: `test_world_look.gd` |
| `features/build_tools/` | `scenes/ui/`: `toolbar.tscn`<br>`scripts/ui/`: `tool_button.gd`, `tool_icons.gd`, `toolbar.gd`, `toolbar_data.gd`<br>`scripts/world/`: `build_preview.gd`, `tile_picker.gd`, `tool_controller.gd`<br>`shaders/`: `ghost_tile.gdshader`, `tile_highlight.gdshader`<br>`tests/`: `test_build_preview.gd`, `test_tile_picker.gd`, `test_tool_controller.gd`, `test_toolbar.gd` |
| `features/buildings/` | `scripts/sim/`: `cmd_build.gd`<br>`scripts/world/`: `building_details.gd`, `building_factory.gd`, `building_parts.gd`, `building_view.gd`, `buildings_placed.gd`, `houses.gd`<br>`shaders/`: `building_body.gdshader`, `window.gdshader`<br>`tests/`: `test_building_factory.gd`, `test_building_view.gd`, `test_place_building.gd` |
| `features/economy/` | `scenes/ui/`: `budget_panel.tscn`<br>`scripts/sim/`: `economy.gd`<br>`scripts/ui/`: `budget_chart.gd`, `budget_data.gd`, `budget_panel.gd`<br>`tests/`: `test_budget_panel.gd`, `test_economy.gd` |
| `features/growth/` | `scripts/sim/`: `demand.gd`<br>`scripts/ui/`: `rci_bars.gd`<br>`tests/`: `test_demand.gd` |
| `features/happiness/` | `scenes/ui/`: `overlay_bar.tscn`<br>`scripts/sim/`: `happiness.gd`<br>`scripts/ui/`: `overlay_bar.gd`<br>`scripts/world/`: `overlay_data.gd`, `overlay_view.gd`<br>`shaders/`: `overlay.gdshader`<br>`tests/`: `test_happiness.gd`, `test_overlays.gd` |
| `features/inspector/` | `scenes/ui/`: `info_panel.tscn`<br>`scripts/ui/`: `info_data.gd`, `info_panel.gd`<br>`tests/`: `test_info_panel.gd` |
| `features/multiplayer/` | `scripts/`: `player_profile.gd`<br>`scripts/net/`: `command_router.gd`, `lobby.gd`, `network_manager.gd`<br>`tests/`: `test_command_routing.gd`, `test_lobby.gd`, `test_network_manager.gd` |
| `features/progression/` | `scenes/ui/`: `toasts.tscn`<br>`scripts/sim/`: `milestones.gd`<br>`scripts/ui/`: `notifier.gd`, `toasts.gd`<br>`tests/`: `test_milestones.gd`, `test_toasts.gd` |
| `features/roads/` | `scripts/world/`: `road_view.gd`, `street_lights.gd`<br>`shaders/`: `lamp_glow.gdshader`, `road.gdshader`, `street_lamp.gdshader`<br>`tests/`: `test_road_view.gd` |
| `features/saves/` | `scenes/ui/`: `save_load_panel.tscn`<br>`scripts/sim/`: `save_system.gd`<br>`scripts/ui/`: `save_load_panel.gd`<br>`tests/`: `test_save_load_panel.gd`, `test_save_system.gd` |
| `features/settings/` | `scenes/ui/`: `settings_panel.tscn`<br>`scripts/`: `game_settings.gd`<br>`scripts/ui/`: `settings_panel.gd`<br>`tests/`: `test_settings_pause.gd` |
| `features/terrain/` | `scripts/sim/`: `mapgen.gd`<br>`scripts/world/`: `terrain_view.gd`<br>`shaders/`: `foliage.gdshader`, `terrain.gdshader`<br>`tests/`: `test_mapgen.gd`, `test_terrain_view.gd` |
| `features/traffic/` | `scripts/world/`: `traffic_model.gd`, `traffic_view.gd`, `vehicle_meshes.gd`<br>`shaders/`: `vehicle.gdshader`<br>`tests/`: `test_living_world.gd` |
| `features/utilities/` | `scripts/sim/`: `cmd_net.gd`, `utilities.gd`<br>`tests/`: `test_utilities.gd` |
| `features/zoning/` | `scripts/sim/`: `cmd_zone.gd`<br>`scripts/world/`: `zone_view.gd`<br>`shaders/`: `zone_tile.gdshader`<br>`tests/`: `test_zone_view.gd`, `test_zoning.gd` |

## Code changes after the moves

**Dependency cycles (3B.10)**
- Five slices use `WorldLook` only for the group names `FAR_LISTENERS` and `NIGHT_LISTENERS`. Move those
  to `core/view_groups.gd` (`ViewGroups`). This removes buildings ↔ atmosphere.
- `CityState.create` calls `MapGen`, so `core` depends on `terrain`. Move it to
  `MapGen.new_city(seed, w, h)` and update the callers: `GameSession`, four test files and the golden test.
- Two panels use `app/hud`, which rule 1 forbids (found in 3B.4). `budget_panel.gd` connects to the HUD's
  budget button: `app/main.gd` makes that connection instead. `save_load_panel.gd` borrows the HUD's date
  and number text: move it to `core/text_format.gd` (`TextFormat`).
- The info panel is its own slice, `inspector`, because it reads build_tools, happiness and utilities.
  Inside `buildings` it would create two more cycles.

**Commands (3B.11)**
- Road functions → `features/roads/road_command.gd` (`RoadCommand`).
- Bulldoze functions → `features/build_tools/bulldoze_command.gd` (`BulldozeCommand`).
- Helpers (`cmd_rect`, `rect_from_corners`, `line_path`, `road_path`, `path_bounds`, `check_funds`,
  `buildings_in`) → `core/command_util.gd` (`CommandUtil`).
- `app/commands.gd` keeps the type constants and the `validate`/`apply`/`cost` dispatch.

**Growth (3B.12)**
- Distress, spawn and level passes with their private helpers, plus `capacity_for` →
  `features/growth/growth.gd` (`Growth`). `tick`, `apply_delta` and `_make_delta` stay in
  `app/simulation.gd`. Keep the order distress → spawn → level and every RNG call as it is.

**Constants (3B.13)**
- Move a `Defs` constant only if exactly one slice uses it, tests included in the search. Candidates:
  demand and growth tuning, pollution/land value/happiness tuning, tax and bankruptcy, milestones, plant
  and pump capacity, port and protocol version.
- "Slice" means a feature folder here: `app/` tests may still refer to a moved constant.
- Of the candidates, these stay in `Defs` because another slice's tests use them: `HAPPINESS_BASE`,
  `HAPPINESS_NO_POWER`, `HAPPINESS_NO_WATER`, `POWER_PLANT_CAPACITY` (inspector) and `MAX_TAX_RATE` (growth).
- `BTYPE_FOR_ZONE` stays too, although only growth uses it: it is the inverse of `ZONE_FOR_BTYPE`.
  So does `COST_BULLDOZE` (build_tools): all tool costs are kept together.
- Enums, map and tile size, footprints, costs, `UPKEEP`, `SERVICE_RADIUS` and `POWER_USE_GROWN` stay in
  `Defs`: several slices use them. Values never change here.

**Mixed tests (3B.14)**
- `test_living_world.gd` → traffic (agents, poses, resync), roads (lamps), atmosphere (chimney smoke),
  buildings (rise, weathering, far meshes, house plans), terrain (far trees), core (buckets).
- `test_settings_pause.gd` → settings (values, file, panel) and app (pause menu).

## Risks
| Risk | Guard |
|---|---|
| Desync from changed order or RNG use | Golden checksum test from 3B.2, never updated during Phase 3B |
| Tests silently not found after a move | Runner fails below `MIN_TESTS` in `tests/run_tests.gd`, which is the exact count |
| A shader path breaks only when rendering | Screenshot for every slice with shaders or views |
| Sim code starts using nodes | `# layer: sim` check in the gate (3B.14) |
| Conflicts with feature work | No feature branches open during the moves (3B.3 to 3B.9) |

**Rollback:** each task is its own commit, so `git revert` the latest one. Stopping after any task leaves
a working game, just with both folder styles.
