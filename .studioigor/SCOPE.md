# Scope — the contract in numbers

What "the game is done" means for this project. The scale is agreed in phase 1,
the numbers are refined in phase 8. Lines are never deleted — they are ticked or marked
`BLOCKED: <why>`. Counted by `scope.py`.

Line syntax:

    - [ ] <name>: <N> <unit> — count: <command that prints a number>

## Reference inventory
Slay the Spire (по памяти, уточнить при ресерче): 3 акта по ~15 этажей + босс, ~50 событий, ~180 реликвий, 4 класса по ~75 карт. Наш MVP — примерно один акт без классов.

## Contract
<!-- phase 8 (2026-12-03, #97/#98): the demo for Steam is act 1, polished. Numbers refined: the slice
already has more than phase 1 promised; the demo's new mechanics get their own lines. -->
- [x] регионы на карте акта: 12 шт — count: python -I -c "import json;print(json.load(open('data/balance/kingdom.json',encoding='utf-8'))['columns'])"
- [x] типы нежити: 10 шт — count: python tools/count.py data/balance/units.json units undead
- [x] типы людей: 6 шт — count: python tools/count.py data/balance/units.json units humans
- [x] генералы элит: 6 шт — count: python tools/count.py data/balance/units.json units generals
- [x] заклинания некроманта: 5 шт — count: python tools/count.py data/balance/spells.json spells
- [x] реликвии: 25 шт — count: python tools/count.py data/balance/rewards.json relics
- [x] события: 17 шт — count: python tools/count.py content/events/act1.json events
- [x] боссы: 1 шт — count: python tools/count.py data/balance/units.json units bosses
- [x] сюжетные сцены: 3 шт — count: python tools/count.py content/cutscenes/act1.json .
- [ ] ритуалы за души (M17): 4 шт — BLOCKED: сняты решением пользователя #107 (PT-26: «ритуалы — это лишнее, игра и так будет перегружена»)
- [x] вызовы генералов (M18): 4 шт — count: python tools/count.py data/balance/challenges.json challenges
- [x] указы короля (M15): 6 шт — count: python tools/count.py content/decrees/act1.json decrees
- [x] открытия между походами (M10): 6 шт — count: python tools/count.py data/balance/unlocks.json unlocks
- [x] уроки обучения (бой, карта, найм): 3 шт — count: python -I -c "import os;print(sum(os.path.exists('content/tutorial/'+f) for f in ('battle.json','map.json','hire.json')))"
