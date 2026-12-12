# M09 Сцены и реплики — research (2026-11-30)
Plan of the project: cutscenes CS01 (the chancellery refuses the licence), CS02 (the king's last warning
at the gate), CS03 (Mortimer stamps his own licence on the throne); humans' lines in battle. Story
voices: Mortimer's dry irony, the king's bureaucratic politeness, Sister Agatha's zeal, Хорст's calm.
Sources: [Valve, GDC 2012: Dynamic Dialog (Ruskin)](https://cdn.fastly.steamstatic.com/apps/valve/2012/GDC2012_Ruskin_Elan_DynamicDialog.pdf) ·
[Emily Short on the talk](https://emshort.blog/2012/03/16/gdc-2012-talk-on-dynamic-dialogue/) ·
[Game Developer: Adding life to worlds with dialogue barks](https://gamedeveloper.com/design/adding-life-to-worlds-with-dialogue-barks) ·
[Game Developer: Dramatic dialogue is avoiding repetition](https://gamedeveloper.com/design/dramatic-dialogue-is-avoiding-repetition) ·
[GDC Vault: Dialog Systems in Double Fine Games (Kipnis)](https://gdcvault.com/play/1020864/Dialog-Systems-in-Double-Fine)

## How others do it
- Barks are lines matched to what just happened (a rule: trigger + speaker + chance + cool-down);
  how often a line plays matters as much as what it says — repetition kills the joke (Splinter Cell,
  Valve's L4D2 system).
- Barks need lots of variety per trigger and short length; they must read at a glance.
- Short story scenes between runs/levels are skippable and cheap: staging with the game's own
  sprites and typed-out lines carries tone without full animation.

## What it means for us
- Barks in data by trigger (an M16 ability, a spell cast, lightning, battle start) with chance and a
  gap per trigger; colour by speaker (Mortimer teal, holy and royal gold, humans bone).
- Cutscenes as data: a backdrop drawn in code, actors from units.png at 3×, steps (move, say, stamp,
  shake, wait); any key skips — a veteran's run stays 15 minutes.
- The stamp is the running gag: «ОТКАЗАНО» at the start, «ОДОБРЕНО» on the throne, «ПОХОРОНЕН» on
  the obituary.

## Risk
- Lines repeat across runs — 4–6 lines per trigger and gaps of 5–10 s; grow the pools later.
- not verified: whether players read 5–6 px bubble text during a busy battle — barks kept short.
