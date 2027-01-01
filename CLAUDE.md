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
**Moving to feature folders (Phase 3B):** the layers below still hold, but files are leaving
`scripts/`, `scenes/`, `shaders/` and `ui/` for `core/` (shared), `app/` (main, GameSession, Commands,
Simulation, menus) and `features/<name>/`. Tests, scenes and shaders move next to their code. Where each file goes: `docs/vertical-slice-migration.md`.
- `scripts/sim/` — **pure simulation**, `RefCounted` classes, no Nodes, no rendering, no
  networking. Fully unit-tested. `CityState` (all data, `to_dict()`/`from_dict()`),
  `Grid`, `Commands` (validate + apply), `Simulation` (tick), `Economy`, `Utilities`,
  `Demand`, `Rng` (seeded, deterministic).
- `scripts/net/` — `NetworkManager` autoload (ENet host/join, peers, RPCs), `Lobby`,
  presence (cursors). Never mutates `CityState` except via the command/delta paths.
- `scripts/world/` — 3D presentation: terrain, roads, buildings, camera, picking, effects.
  Reads `CityState` + listens to signals from `GameSession`; never owns game data.
- `scripts/ui/` — Control scenes; talk to `GameSession`, never to sim internals directly.
- `GameSession` (autoload) is the hub: owns the `CityState`, routes local actions as
  commands through the network layer, emits signals (`tiles_changed(rect)`,
  `stats_changed`, `player_joined`, ...).
- All player actions go through **commands** even in single-player.
- Data flows: UI/input → GameSession.submit(cmd) → host validates/applies → broadcast →
  every peer applies → signals → world/UI refresh.

## Code conventions
- Static typing everywhere (`var x: int`, typed arrays, return types). Tabs for indentation.
- `class_name` for sim classes. Constants in `core/defs.gd` (`Defs`), not magic numbers.
- Scenes in `scenes/`, one script per scene root. Prefer building UI in `.tscn` files.
- No external assets/addons; everything is procedural or generated in code/shaders.
  Fonts: Godot default unless a task says otherwise.
- Keep files < ~400 lines; split when they grow.
- Every sim feature gets unit tests in `tests/test_<area>.gd` (extend `TestCase`).
- Don't break the boot smoke: the main scene must start with zero errors in headless mode
  (guard rendering-only code with `DisplayServer.get_name() != "headless"` if needed).

## Git
- One task = one commit: `git add -A && git commit -m "<task id>: <summary>"` then `git push`.
- Never commit when `tools/check.sh` fails. Never force-push. Never rewrite history.
