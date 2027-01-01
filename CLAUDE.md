# Common Ground — rules for Claude

Co-op multiplayer city builder in **Godot 4.7 (GDScript)**. Read `DESIGN.md` for the game,
`PLAN.md` for the task list, `PROGRESS.md` for state and notes from previous iterations.

## Commands
- Full gate (MUST pass before every commit): `tools/check.sh`
  (import → unit tests → boundary check → 120-frame boot smoke → multiplayer smoke if `tools/mp_smoke.sh` exists)
- Unit tests only: `godot --headless --path . -s res://tests/run_tests.gd`
- Screenshot (real Forward+ render, off-screen): `tools/screenshot.sh screenshots/x.png 120 --demo`
  then **view the PNG with the Read tool**. Use this for every visual/UI task.
  Rendering is software (llvmpipe), so it is slow; keep frames ≤ 300.
- Run the game windowed is not possible here (no display); use screenshots.

## Architecture (keep to it)
Code is grouped by feature, not by layer. Everything for a feature sits flat in one folder: simulation,
3D view, UI scene, shaders and tests.
- `features/<name>/` — one folder per feature: `atmosphere`, `build_tools`, `buildings`, `economy`,
  `growth`, `happiness`, `inspector`, `multiplayer`, `progression`, `roads`, `saves`, `settings`,
  `terrain`, `traffic`, `utilities`, `zoning`.
- `core/` — what several features share: `CityState` (all data, `to_dict()`/`from_dict()`), `Grid`, `Defs`,
  `Rng` (seeded, deterministic), `CommandUtil`, `ViewGroups`, `TextFormat`, camera, mesh helpers, theme.
- `app/` — puts it together: `main`, `GameSession`, `Commands` (types + dispatch), `Simulation` (tick
  order), HUD, main and pause menu, demo city.

**Dependencies** (checked by `tools/check_boundaries.sh`, part of the gate):
- `core` uses neither features nor `app`. `app` may use everything.
- A feature may use `core`, other features (never in a circle) and only `GameSession` and `Commands`
  from `app`. A feature never reaches into the HUD or a menu: `app/main.gd` connects
  their signals (the HUD may embed a feature's widget, as it does with the demand bars).
- Test files may use anything, but they still count when looking for circles between features.

**Layers inside a feature:**
- **Simulation** files start with the line `# layer: sim`: `RefCounted`, no nodes, rendering, networking
  or autoloads, only other marked files. Fully unit-tested. Random numbers only through `Rng`.
- **Views** read `CityState` and listen to signals from `GameSession`; they never own game data.
- **UI** scenes talk to `GameSession`; they never change sim data directly (one exception: the save panel
  sets `state.speed` while it saves and puts it back).
- **Networking** (`features/multiplayer/`) never mutates `CityState` except via the command/delta paths.

**Flow:**
- `GameSession` (autoload) is the hub: owns the `CityState`, routes local actions as
  commands through the network layer, emits signals (`city_changed`, `tiles_changed(rect)`,
  `stats_changed`, `ticked(delta)`, ...). The player list is in its `lobby` (`Lobby.players_changed`).
- All player actions go through **commands** even in single-player.
- Data flows: UI/input → GameSession.submit(cmd) → host validates/applies → broadcast →
  every peer applies → signals → world/UI refresh.

## Code conventions
- Static typing everywhere (`var x: int`, typed arrays, return types). Tabs for indentation.
- `class_name` for sim classes. No magic numbers: a constant that only one feature uses lives in that
  feature's class (`Growth`, `Economy`, ...); one that several features use lives in `core/defs.gd` (`Defs`).
  The few exceptions are listed under "Constants" in `docs/vertical-slice-migration.md`.
- A scene sits next to its script, one script per scene root. Prefer building UI in `.tscn` files.
- No external assets/addons; everything is procedural or generated in code/shaders.
  Fonts: Godot default unless a task says otherwise.
- Keep files < ~400 lines; split when they grow.
- Every sim feature gets unit tests in `test_<area>.gd` next to the code (extend `TestCase`).
  Road, bulldoze and growth rules are tested in `app/test_commands.gd` and `app/test_simulation.gd`. `tests/` holds
  the runner and tests that cover many features. Raise `MIN_TESTS` in `tests/run_tests.gd` when you add tests.
- `tests/test_golden.gd` holds a recorded checksum. Update it only for an intended rule change.
- Don't break the boot smoke: the main scene must start with zero errors in headless mode
  (guard rendering-only code with `DisplayServer.get_name() != "headless"` if needed).

## Git
- One task = one commit: `git add -A && git commit -m "<task id>: <summary>"` then `git push`.
- Never commit when `tools/check.sh` fails. Never force-push. Never rewrite history.
