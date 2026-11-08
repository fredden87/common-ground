# Common Ground — Design Document

## Pitch
A cozy-but-deep **co-op city builder**. Up to 4 friends build **one shared city at the
same time**, in real time: you lay the highway while your friend zones the suburbs and
another plans the power grid. One budget, one city, everyone's cursor visible.

## Pillars
1. **Together, live.** Every action anyone takes appears for everyone within a fraction
   of a second. You always see where others are and what they're building.
2. **Readable and beautiful.** Clean low-poly stylized 3D (tilt-shift miniature feel):
   soft shadows, warm lighting, day/night cycle, glowing windows at night. It should look
   great in a screenshot. Everything is procedural — no imported art required.
3. **Satisfying growth.** Zone land, watch buildings pop up, level up, and fill with traffic.
4. **Simple to learn, room to optimise.** Roads, zones, power, water, services, budget.

## Core loop
Place roads → zone Residential / Commercial / Industrial → provide power & water →
buildings grow based on demand → taxes come in → spend on services & expansion → unlock
milestones → repeat with a bigger city.

## World
- Square tile grid, **128 × 128** tiles (1 tile = 4 × 4 world units / metres).
- Flat buildable land with some decoration: a river/lake (unbuildable water tiles),
  trees (cleared automatically when building, cost a little).
- Seeded procedural map so host and clients generate the same terrain from a seed.

## Tools (player actions = Commands)
| Tool | Behaviour | Cost |
|---|---|---|
| Road | drag a straight / L-shaped line; auto-connects (straight, corner, T, cross, end) | $10/tile |
| Zone R / C / I | drag a rectangle; only tiles within 3 of a road become zoned | $5/tile |
| Dezone | drag rectangle | free |
| Bulldoze | drag rectangle, removes roads/buildings/zones/trees | $2/tile |
| Power plant (3×3) | produces 400 power units | $3000 |
| Power line | drag line; conducts power (buildings & roads conduct too, adjacent) | $5/tile |
| Water pump (2×2) | must be adjacent to water; 500 water units | $2000 |
| Services: Police, Fire, Clinic, School, Park (various footprints) | radius coverage → happiness | $500–$2500 |

## Simulation (host-authoritative, fixed tick)
- Tick = 1 game day at 1× speed every 0.5 s; speeds: paused, 1×, 2×, 4×. Month = 30 days.
- **Demand (RCI):** R grows with jobs available; C grows with residents & industry;
  I grows with residents (workers). Values −1..1, shown in the RCI bar.
- **Growth:** each tick a bounded number of zoned, road-connected, powered tiles may
  spawn/level a building (levels 1–3) if demand > 0. Level-up needs water + happiness.
- **Abandonment:** unpowered for 30 days or very low happiness → building abandons.
- **Utilities:** flood-fill networks from plants/pumps through conductors; capacity vs. usage.
- **Happiness** per building: base + service coverage + parks − pollution (industry radius)
  − taxes. Land value derives from happiness & proximity to parks / commercial.
- **Economy:** monthly taxes (per pop/job, tax rate 0–20%, default 9%) minus upkeep.
  Start money $50,000. Bankrupt (< −$10,000 for 3 months) → warning, not game over.
- **Milestones:** population 100 / 500 / 2,000 / 10,000 unlock services & bigger plants.
- Simulation uses a seeded RNG owned by the host; clients never simulate, they display.

## Multiplayer model
- **Listen server**: one player hosts (Host Game), others Join by IP:port (default 7777).
  ENet via Godot `MultiplayerAPI`. LAN and port-forwarded internet both work.
- **Commands, not state edits:** clients send `request_command(cmd: Dictionary)` to host.
  Host validates (`CommandProcessor`), applies to `CityState`, assigns a sequence number
  and broadcasts `apply_command(seq, cmd)` to all peers (including itself).
- **Sim results** (growth, money, stats) are broadcast as compact **deltas** each tick and
  a periodic checksum; on mismatch or join the host sends a **full snapshot**.
- **Presence:** each player has a name + colour; cursor position & active tool are sent
  unreliably ~15 Hz and rendered as coloured markers with labels. Build previews of other
  players are visible as translucent ghosts in their colour.
- **Chat** + toast notifications ("Ana built a Power Plant").
- Host controls game speed & tax rate. Shared budget.
- Single-player is just hosting with no one else joining (same code path).
- Saves: host saves to `user://saves/<name>.json` (full snapshot); loading starts a host.

## Visual style
- Forward+ renderer, `WorldEnvironment` with procedural sky, AgX tonemap, SSAO, glow,
  soft directional shadows, slight fog; tilt-shift DOF option.
- Palette: warm grass greens, soft cream roads with white markings, buildings in pastel
  colours by zone (R: warm whites/terracotta roofs, C: blues/glass, I: greys/ochre).
- Buildings: procedurally composed from boxes/prisms (base, floors, roof, windows via
  shader emission) with per-building random variation from a seed. MultiMesh where possible.
- Juice: buildings scale/bounce in when constructed, dust particles, bulldoze poof,
  hover highlight, smooth camera, cars driving on roads, night window glow, street lights.

## UI
- Main menu: Host, Join, Load, Settings, Quit. Name & colour pick.
- In-game: top bar (money, population, date, speed, RCI bar), bottom toolbar with icons,
  player list (top-right), chat (bottom-left), info panel on click, overlays (power, water,
  happiness, land value, pollution), minimap, pause/escape menu.
- Theme: one cohesive `Theme` resource: rounded panels, soft shadows, a clean font.

## Out of scope (for v1)
Terrain editing, public transport, districts/policies, host migration, mods, Steam integration.
