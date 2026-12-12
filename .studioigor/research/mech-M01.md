# M01 Автобой — research (2026-11-29)
Sources: [Mechabellum, Steam](https://store.steampowered.com/app/669330/Mechabellum) ·
[PC Gamer review](https://www.pcgamer.com/i-cant-stop-playing-this-autobattling-strategy-masterpiece) ·
[howtorts: steering/flocking](https://howtorts.github.io/2014/01/03/steering-flocking.html) ·
[Spatial hashing for crowds, Leiden thesis](https://theses.liacs.nl/pdf/2013-2014Jonathan-Robijn.pdf) ·
[Godot MultiMesh docs 4.7](https://docs.godotengine.org/en/4.7/tutorials/performance/using_multimesh.html) ·
[Godot forum: 2D rendering performance](https://forum.godotengine.org/t/2d-rendering-performance/45719)

## How the references do it
- Mechabellum (autobattler, hundreds of units): fun to watch because counters land visibly and lines
  break where you expected; "chaotic but understandable"; placement before the fight matters and
  can't be undone; momentum swings back and forth. No reflexes — choices decide.
- TABS / UEBS: the show is the clash itself — readable roles (spear wall, archers arcing, cavalry
  charge), physical reactions on hit, piles of bodies.
- Vampire Survivors-like hordes: the crowd reads as a texture; effects louder than units.
- Takeaway for us: the player must SEE why the battle goes the way it goes — the front line, the
  flank, the archers' volleys — and must have something to react to (M02 priorities, M03 spells).

## Simulation (hundreds of units)
- Data-oriented: units in packed arrays (position, velocity, hp, type, side, target, cooldown),
  no node per unit. Neighbour queries through a uniform grid (spatial hash), cell ≈ 16 px, rebuilt
  every tick; separation steering from neighbours in the 3×3 cells; no pathfinding (open field).
- Target choice is the expensive part: retarget on a stagger (each unit every ~0.4–0.6 s), not
  every tick; search outward over grid rings.
- Fixed timestep 60 Hz for gameplay, drawing in _process (code.md).

## Rendering on Godot 4.7
- MultiMeshInstance2D = one draw call for thousands of identical instances, but one texture and
  per-instance atlas region needs a custom shader + instance data.
- Single-node `_draw` with draw_texture_rect_region from one atlas: the look-dev drew ~260 units +
  ~300 additive glows at 60 fps on the GTX 1050 Ti (VSync-capped). The forum reports slowdowns at
  ~1000 draws via the scene tree; we stay in one canvas item, which Godot batches by texture.
- Plan: start with `_draw` (simplest, already proven at ~260); measure frame time in the gym at
  300/500/1000 units; switch to MultiMesh + shader only if 500 units drop below 60 fps.

## Numbers for the spec (starting guesses, to tune in the gym)
- unit speed 12–30 px/s (field 640 px wide → armies meet in 5–8 s)
- melee reach 6–8 px; archer range 90–120 px; attack period 0.8–1.5 s
- a 150 vs 100 fight lasts 40–70 s; hit flash 2–3 frames; death → corpse that stays

## Risk
- "Boring autobattle" (plan, section 6): a blob mosh pit where nothing reads. Countered by role
  formations, a visible front line, cavalry and archers doing visibly different things.
- Performance of target search at 500+ units in GDScript. Not verified: fps above 300 units.
