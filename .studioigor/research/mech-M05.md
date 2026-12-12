# M05 Глобальная карта акта — research (2026-11-30)
Plan of the project: a map of the kingdom with branching routes; region types — battle, elite, event,
shop (Хорст), camp, boss (the king); 10–12 regions per act, a map of the kingdom rather than abstract
nodes; the enemies of a region are visible before entering (DESIGN: difficulty philosophy).
MVP = one act (decision #34), a run ~30 min for a newcomer, ~15 for a veteran (phase 1).
Sources: [Slay the Spire wiki: Mechanics](https://slaythespire.wiki.gg/wiki/Mechanics) ·
[Kosgames: StS map generation guide](https://kosgames.com/slay-the-spire-map-generation-guide-26769/) ·
[yurkth/stsmapgen (StS-style generator)](https://github.com/yurkth/stsmapgen) ·
[Game mechanics notes: branching DAG map](https://saschb2b.github.io/game-mechanics/concepts/branching-dag-map) ·
[Game Developer: Road to the IGF — Slay the Spire](https://www.gamedeveloper.com/disciplines/road-to-the-igf-mega-crit-games-i-slay-the-spire-i-) ·
[arXiv: uncertainty in StS maps](https://arxiv.org/html/2504.03918v1)

## How others do it
- Slay the Spire: an act is a layered DAG drawn bottom → top, ~15 floors + boss, ~7 columns, 6 paths
  that cross; the whole map is visible from the start, so the route is planned, not guessed.
  Node types: monster, elite, event «?», shop, rest, treasure, boss. Placement rules (fan guides
  disagree on exact floors): first floor — monsters only; no elite/rest in the first ~5 floors; elite,
  shop, rest never twice in a row on one path; a fixed treasure mid-act and a rest right before the boss;
  a node's outgoing paths lead to different types, so every fork is a real choice.
- The designer's own framing: «the core design is risk versus reward»; the map is where the player
  plans risk (elites for better rewards vs camps/shops for safety). Research on StS runs: winning runs
  take more uncertain routes — the risky branch must pay.
- Pattern note: some nodes should be obvious wins, some obvious traps, most interesting trades.

## What it means for us
- Our battle is ~35–100 s + after-battle screen ~15 s + choice ~10 s → 30 min ≈ 10–12 stops with
  7–8 battles; fits «10–12 регионов».
- Geography instead of abstract dots: regions are places on a drawn kingdom (village, mill, outpost,
  monastery, baron's castle, the capital at the top) joined by roads; the graph is generated per run,
  names and pictures come from a pool by type.
- Preview before entering: battle regions show the human army as small unit icons with counts and
  priest marks — priests matter since PT-08/09 (banish = permanent loss).
- Rules to take: first regions — plain battles; elite not in the first 3; camp/shop/elite never
  twice in a row; a camp right before the capital; every fork offers different types.
- M06 rewards, M07 events/shop/camp, M08 boss come later: in the M05 gym those regions are stubs
  (a line of text and «Дальше»), battles use the locked M01/M03/M04 run (run_gym).

## Risk
- An empty map choice («all roads look the same») — forks must differ in type and in who defends them.
- Procedural roads over a drawn map can cross ugly — keep the layered layout, roads as curves.
- not verified: how long the map screen takes a newcomer; measure in the gym playtest.
