# M04 Поднятие трупов после боя — research (2026-11-30)
Plan of the project: after a won battle enemy corpses give soul points (1–6 by enemy rank) → spent on
undead (1–6 per unit), leftover points carry over; army cap (30 at start, +5 per level); fallen undead
are gone for good, survivors go on to the next battle.
Sources: [Heroes 3 wiki: Necromancy](https://heroes.thelazy.net/index.php/Necromancy) ·
[heroes3wog: how Necromancy works](https://heroes3wog.net/how-does-the-necromancy-skill-work-exactly) ·
[TW:Warhammer wiki: Vampire Counts](https://totalwarwarhammer.fandom.com/wiki/Vampire_Counts) ·
[PC Gamer: Vampire Counts guide](https://www.pcgamer.com/total-war-warhammer-vampire-counts-guide) ·
[Wikipedia: Despot's Game](https://en.wikipedia.org/wiki/Despot%27s_Game)

## How others do it
- Heroes III Necromancy: after a win, a share of slain living enemies rises automatically as skeletons —
  10% basic … 30% expert; artifacts add +5…+20%. Hard caps: never more raised than slain, total HP of the
  raised never above the HP of the slain. No choice, no screen — a number grows. Famous for snowballing,
  which is why HotA cut the shares to 5/10/15%.
- TW:Warhammer Vampire Counts: Raise Dead recruits instantly from corpses where battles happened; bigger
  battle sites give more and better units; usually only a few basic units per turn. Later rework: corpses
  are a resource next to dark magic and blood; unit caps by buildings.
- Despot's Game (roguelike auto-battler): the army is bought between fights, units are expendable, cap
  49 units, army size eats food each step — a running cost keeps the army from ballooning.

## What it means for us
- The source of the army must be visible: the battlefield's corpses ARE the shop's stock — the human who
  fell becomes the undead you buy (knight corpse → bone knight). Pillar «Армия из павших».
- Snowball control (HoMM lesson): hard cap on army + losses for good + corpses that escaped (routed humans
  who got away) or were used by the in-battle «Поднятие» give nothing. That last one is a real choice:
  raise now for this battle, or keep the body for a soldier for the whole run.
- Scale gap: the plan's cap 30 predates M01 — battles now are ~130 undead vs ~110 humans (budget 500 units).
  Either the cap moves to battle scale (start ~60, grows to ~250–300) or battles shrink. Decide in designs.
- Our measured losses (M03 bots, army A): undead lose 33–58 of 131 per battle, humans 88–99 die, 11–23
  rout. Income must roughly cover losses on a good battle and fall short on a bad one («Победа стоит потерь»).
- Screen after a battle: 10–20 s, not a menu marathon. Anti-pillar: no economy beyond «очки → юниты».

## Risk
- An after-battle screen can feel like bookkeeping — needs the corpses and the rising on screen, with sound.
- Rounding/caps make the numbers opaque — show the sum: «94 тела · 141 душа · лимит 120».
- not verified: how much a «good» vs «bad» battle should yield — tune in the gym with the bot battles.
