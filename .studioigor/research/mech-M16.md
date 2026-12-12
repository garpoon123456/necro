# M16 Способности юнитов — research (2026-11-29)
Replaces M02 «Приоритеты целей» (cut in PT-02: «пусть лучше будут способности у юнитов»).
Sources: [Star Wars: Unlimited — template adjustment](https://starwarsunlimited.com/articles/a-template-adjustment) ·
[PC Gamer: the autobattler genre](https://www.pcgamer.com/games/strategy/from-competitive-inventory-rearranging-with-cheese-eating-slimes-to-roguelike-pokemon-combat-the-autobattler-genre-is-more-alive-than-everand-theres-never-been-a-better-time-to-jump-in) ·
[Lordsworn devlog: designing combat](https://adantede.itch.io/lordsworn/devlog/870992/designing-combat-i-how-bazaar) ·
[Necrosmith, Steam](https://store.steampowered.com/app/1949190/Necrosmith/) ·
[Dominions 5 unit abilities](https://illwiki.com/dom5/unit-abilities) ·
[Age of Wonders 3: Necromancer](https://age-of-wonders-3.fandom.com/wiki/Necromancer)

## How others do it
- Triggered abilities read well only with few trigger kinds: SW:Unlimited cut its trigger phrasings
  because even designers lost track; a fleeting trigger with no visual is missed (Dimensionals players).
- Automatic vs player-activated is a real axis: a "100% autobattler" has the player only watch;
  Ability Arena puts player spell combos first and players re-plan mid-game more.
- Necromancy games tie abilities to the dead: Necrosmith builds undead from body parts of races and
  inherits their abilities; AoW3 cadavers inherit rank of the corpse; Dominions "Blood Surge" after a kill.

## What it means for us
- Our player already acts mid-battle (lightning now, spells in M03) and plans before it (army, M04).
  Pillar «Решает подготовка, а не реакция» + anti-pillar «ручное управление юнитами» → abilities
  should fire by themselves; the player's choice is which units to raise and bring.
- At most 3 trigger kinds (on cooldown · on kill/death · on contact), one ability per unit type,
  each with a visible tell (flash, icon over the unit, short shout or sound) — 1 s on screen.
- The hook for our theme: abilities that feed «Армия из павших» (a zombie bite raises a corpse
  mid-battle, a skeleton re-assembles once).
- Cost: S–M per ability in BattleSim (timers per unit, per-kind params in units.json).

## Risk
- 13 abilities at once is noise. Gym: 3–4 abilities first, the rest after the playtest.
- Not verified: how many simultaneous tells a 240-unit battle can show before they blur.
