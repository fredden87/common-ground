# Common Ground

A co-op multiplayer city builder: up to 4 friends build one shared city at the same time.
Built with Godot 4.7. Everything (art, audio) is procedural.

> Early development, built by an autonomous Claude Code loop. See `PLAN.md` / `PROGRESS.md`.

## Run from source
1. Install [Godot 4.7](https://godotengine.org/download) (standard, not .NET).
2. Open `project.godot` in Godot and press F5, or run `godot --path .`.

## Development
- `tools/check.sh` runs import, unit tests, boot smoke and the multiplayer smoke test.
- `tools/screenshot.sh out.png 150 --demo` renders an off-screen screenshot.
- `LOOP.md` is the per-iteration prompt for the Claude Code `/loop` build.
