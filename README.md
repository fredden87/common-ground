<div align="center">

# Common Ground

**One city, built together.**

A co-op city builder where up to four friends shape one shared city in real time.

![Godot 4.7](https://img.shields.io/badge/Godot-4.7-478CBF?logo=godotengine&logoColor=white)
![GDScript](https://img.shields.io/badge/GDScript-statically%20typed-355570)
![Status](https://img.shields.io/badge/status-early%20development-E8A33D)

![A growing city with residential, commercial and industrial districts beside a river](docs/images/city.png)

</div>

## About

Common Ground is a low-poly 3D city builder designed around co-op play: one map, one budget and everyone building at once. Lay roads, zone land, connect power and water, then watch the city grow and level up as demand rises.

All art is generated in code and shaders, so the project uses no imported models or textures. It is built with [Godot 4.7](https://godotengine.org/) and GDScript.

> [!NOTE]
> **The game is playable in single-player today; online play isn't yet.** The networking layer exists and is tested, but it isn't connected to the menus. **Host Game** currently starts a local city and **Join Game** is disabled. See the [roadmap](#roadmap).

## Features

**Available now**

- **City building:** drag out roads, zone residential, commercial and industrial land, and place utilities and services on a seeded 128 × 128 map
- **Living simulation:** demand-driven growth, three building levels, abandonment, happiness, pollution and land value
- **Utilities:** power and water networks with real capacity limits
- **Economy:** taxes, upkeep, a budget panel with charts, and milestones that unlock new buildings
- **Data overlays:** power, water, happiness, land value, pollution and service coverage
- **Living world:** a day/night cycle, traffic, pedestrians, chimney smoke, and buildings that rise in a puff of dust
- **Full game flow:** main menu, player profile, notifications, settings, pause menu and save slots

**In development**

- Live multiplayer with visible cursors, build previews, a player list and chat
- Procedural audio, a minimap, undo and a tutorial

<div align="center">

<img src="docs/images/main-menu.png" alt="Main menu over a live demo city" width="720">

</div>

## Getting started

**Requirements:** [Godot 4.7](https://godotengine.org/download), standard build (not .NET).

```bash
git clone https://github.com/fredden87/common-ground.git
cd common-ground
godot --path .
```

You can also open `project.godot` in the Godot editor and press <kbd>F5</kbd>.

| Launch option | Effect |
|---|---|
| `godot --path . -- --demo` | Skip the menu and open a pre-built demo city |
| `godot --path . -- --newgame` | Skip the menu and start a new city |

## Controls

| Input | Action |
|---|---|
| <kbd>W</kbd> <kbd>A</kbd> <kbd>S</kbd> <kbd>D</kbd> or arrow keys | Pan the camera |
| Right-drag | Pan the camera |
| <kbd>Q</kbd> / <kbd>E</kbd> or middle-drag | Rotate the camera |
| Mouse wheel | Zoom |
| Left-click or left-drag | Use the selected tool |
| Right-click | Cancel the selected tool |
| <kbd>Esc</kbd> | Cancel the selected tool, or open the pause menu |
| <kbd>Space</kbd> | Pause or resume |

| Key | Tool | Key | Tool |
|---|---|---|---|
| <kbd>1</kbd> | Road | <kbd>6</kbd> | Bulldoze |
| <kbd>2</kbd> | Residential zone | <kbd>7</kbd> | Power line |
| <kbd>3</kbd> | Commercial zone | <kbd>8</kbd> | Power plant |
| <kbd>4</kbd> | Industrial zone | <kbd>9</kbd> | Water pump |
| <kbd>5</kbd> | Remove zoning | | |

Services are placed from the toolbar.

## Architecture

The simulation is kept separate from networking and presentation, and every player action travels through the same command path, even in single-player:

```text
UI / input → GameSession.submit(cmd) → host validates and applies → broadcast
           → every peer applies → signals → world and UI refresh
```

| Path | Responsibility |
|---|---|
| `core/` | What several features share: city state, grid, constants, random numbers, camera and theme |
| `features/<name>/` | One folder per feature (`roads`, `economy`, `multiplayer` and so on) with its simulation, 3D view, UI, shaders and tests |
| `app/` | Puts it together: main scene, `GameSession`, command dispatch, tick order, HUD and menus |
| `tests/` | Test runner and tests that cover many features |
| `tools/` | Verification gate, dependency check and off-screen screenshots |

Simulation files are marked `# layer: sim` and use no nodes, rendering or networking. The gate checks that, and that features don't depend on each other in circles.

## Development

```bash
# Full verification gate: import, unit tests, dependency check and a boot smoke test
tools/check.sh

# Unit tests only
godot --headless --path . -s res://tests/run_tests.gd

# Render a screenshot off-screen (Linux, needs xvfb and Vulkan)
tools/screenshot.sh screenshots/city.png 150 --demo
```

The project is being built by an autonomous Claude Code loop, working through the task list one verified commit at a time.

| Document | Contents |
|---|---|
| [`DESIGN.md`](DESIGN.md) | Game design and multiplayer model |
| [`PLAN.md`](PLAN.md) | Full task list |
| [`PROGRESS.md`](PROGRESS.md) | Current state and notes from each iteration |
| [`CLAUDE.md`](CLAUDE.md) | Architecture and code conventions |
| [`LOOP.md`](LOOP.md) | Prompt for each iteration of the build loop |
| [`docs/vertical-slice-migration.md`](docs/vertical-slice-migration.md) | How the code was moved to feature folders, and the rules |

## Roadmap

| Phase | Focus | Status |
|---|---|---|
| 1 | Simulation core | ✅ Done |
| 2 | Playable single-player in 3D | ✅ Done |
| 3 | UI and game flow | ✅ Done |
| 3B | Move to feature folders (vertical slices) | ✅ Done |
| 4 | Multiplayer | 🚧 Partly done: networking, lobby and command routing work; the rest is next |
| 5 | Life and visual polish | 🚧 Partly done: day/night cycle, traffic and ambient life work; audio and the minimap are among what's left |
| 6 | Game feel and quality | Planned |
| 7 | Release builds | Planned |
