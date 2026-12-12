# M03 Заклинания некроманта — research (2026-11-29)
Plan of the project: 3 spells in MVP with an area — «Поднятие мёртвых» (skeletons from corpses in
the area, only for this battle), «Костяной щит» (allies in the area absorb one hit), «Облако миазм»
(damage over time to enemies in the area); mana + cooldown; spells help but don't win the battle.
Already in the game: lightning on LMB (M01/PT-02 — damage 2 base HP, radius 10, cooldown 2.5 s).
Sources: [WoW wiki: AOE](https://warcraft.wiki.gg/wiki/AOE) · [RuneScape: Area of effect](https://runescape.wiki/w/Area_of_effect) ·
[Obsidian forum: AoE spells and effects](https://forums.obsidian.net/topic/64239-aoe-spells-and-effects) ·
[LoL wiki: Targeting](https://wiki.leagueoflegends.com/en-us/Targeting) · [LoL wiki: Area of effect](https://wiki.leagueoflegends.com/en-us/Area_of_effect?oldid=3111280)

## How others do it
- Ground-targeted AoE: the player places a circle on the ground, the circle IS the spell's area
  (WoW, RuneScape). The cursor shows the radius; the better version also highlights who will be hit
  (Obsidian devs: "we show the radius but do not yet highlight characters who will be affected").
- Forgiveness: if the click is slightly off, cast on the nearest valid spot (LoL); clicks beyond
  max range clamp to max range instead of failing.
- Area damage against big crowds is capped (WoW) — important with our 200+ unit fights.

## What it means for us
- Our flow: key 1/2/3 (or a click on the HUD slot) arms the spell → reticle of the spell's radius
  under the cursor, units it would affect get a thin outline → LMB casts, RMB/Esc cancels.
  LMB without an armed spell stays the lightning.
- Mana bar already in the HUD mock; regen + cost + cooldown per spell; numbers in data.
- «Поднятие мёртвых» needs corpses: they already lie on the field (M01), raisable ones shimmer teal.
- Cap: miasma damage per tick is fine (few hundred units, cheap), but the shield must not cover the
  whole army — radius ~24 px.
- Approved hook M14 «Кровавая мана» (mana from dying undead) conflicts with plain regen — choose in designs.

## Risk
- Too many buttons with lightning + 3 spells: keep the HUD to 3 slots + mana; lightning stays on LMB.
- Raise dead can snowball (raised skeletons kill → more corpses). Cap per cast and a cooldown.
