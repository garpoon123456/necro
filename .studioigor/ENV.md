# Environment — Некромант

<!-- Phase 4 (references/environment.md). Commands verified by a real run.
VERIFIED is switched only by `studio.py verify`. CAPTURE writes images to
.studioigor/captures/. -->
VERIFIED: yes

## Installed
| tool | version | why |
|---|---|---|
| Godot | 4.7.2.stable (winget; `godot.cmd` shim → console exe) | engine, CLI |
| export templates | 4.7.2.stable in `%APPDATA%\Godot\export_templates` | Windows/Linux/macOS export |
| GUT | 9.7.1 in `addons/gut` | TEST |
| godot-ai | 4.4.2 in `addons/godot_ai` | editor MCP |
| uv | 0.13.10 (winget) | runs the godot-ai server, gdtoolkit |
| gdtoolkit | 4.5.0 (`uv tool`) | gdlint, gdformat |
| git / git-lfs | 2.56.1 / 3.8.1 | versions, large files |
| Python | 3.13.3 | studioigor scripts, godot-ai |

## Agent integrations
- godot-ai MCP: plugin enabled in project.godot; editor started with `GODOT_AI_DISABLE_TELEMETRY=true`;
  Configure for Claude Code writes `mcpServers.godot-ai` to `~/.claude.json` (no `claude` CLI on PATH). Status: pending the Configure click.
- No official Claude Code plugin for Godot (research 2026-11-29). GDScript LSP — in the open editor, tcp 6005.

## Commands
RUN: godot --path . -- --windowed   (PT-30: the agent's launches stay in a window, the player's fullscreen setting kept; main scene scenes/main.tscn: title → act → pause/settings → end card; phase 7)
TEST: godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit
BUILD: godot --headless --path . --export-release "Windows Desktop" build/windows/necromancer.exe
CAPTURE: godot --path . --resolution 640x360 --position 1268,660 --fixed-fps 60 --script res://tools/capture.gd -- --out .studioigor/captures/hello --duration 5 --every 1 --inputs tools/inputs/hello.json --seed 7
EDITOR: set GODOT_AI_DISABLE_TELEMETRY=true&& godot -e --path .
LINT: gdlint core scenes systems view ui debug data tests && gdformat --check core scenes systems view ui debug data tests
SMOKE: godot --headless --path . res://scenes/gyms/spells_gym.tscn --quit-after 60 -- --autostart   (no window; grep "SCRIPT ERROR|Parse Error" — run after every GDScript edit, before any window)

## Gyms
- M01 автобой: `godot --path . res://scenes/gyms/battle_gym.tscn` (способности выкл, B — вкл)
- M16 способности: `godot --path . res://scenes/gyms/abilities_gym.tscn`
- замеры: `-- --autostart --speed=4 [--autobolt] [--autospell] [--army=B] [--abilities=on|off] [--spells=on|off]`
- M03 заклинания: `godot --path . res://scenes/gyms/spells_gym.tscn`
- клавиши во всех залах забега: I — справочник (юниты, заклинания, молния, реликвии), F — бой ×2, Shift или пауза — карточка юнита под курсором; бой начинается Пробелом (автостарт убран в PT-13)
- M08 весь акт (канцелярия → карта → бои, награды, места → письмо → король → «ОДОБРЕНО» / некролог): `godot --path . res://scenes/gyms/act_gym.tscn`; карточки и бой с королём без игры: `-- --demo=cs02|cs03|letter|win|lose|king` (CS01 — при обычном запуске)
- M07 события, лавка Хорста, лагерь: `godot --path . res://scenes/gyms/events_gym.tscn` (весь акт: карта, бои, награды, места); диалоги без игры: `-- --demo=event|shop|camp`
- M06 награды (элита 1 из 3, золото, уровень): `godot --path . res://scenes/gyms/rewards_gym.tscn`; замер: `... rewards_gym.tscn -- --autostart --autobolt --autospell --autorun --report --seed 7 --route=grow:4 [--elite] [--pick=unit|relic|spell]`; экраны без игры: `-- --demo=reward` / `-- --demo=hire`
- M05 карта акта (захват областей): `godot --path . res://scenes/gyms/map_gym.tscn`; замер: `godot --headless --path . --fixed-fps 60 res://scenes/gyms/map_gym.tscn -- --autostart --autobolt --autospell --autorun --report --seed 7 --route=grow:4` (`--route=rush` — прямо к столице)
- M04 забег (5 боёв, души, экран «После боя»): `godot --path . res://scenes/gyms/run_gym.tscn`; замер: `godot --headless --path . --fixed-fps 60 res://scenes/gyms/run_gym.tscn -- --autostart --autobolt --autospell --autorun --report --seed 7`
- замер одного боя без окна: `godot --headless --path . --fixed-fps 60 res://scenes/gyms/spells_gym.tscn -- --autostart --autobolt --autospell --report --seed 7 [--tune=name=value]`
- автопроверки — окно 640×360 в правом нижнем углу (`--resolution 640x360 --position 1268,660`), предупреждать пользователя заранее (PREFERENCES)

## Playtest and measuring (decision #75)
- JOURNAL: the game (scenes/main.tscn) writes `%APPDATA%\Godot\app_userdata\Некромант\playtest\<launch time>\`: `journal.txt` (every event, mm:ss since the launch), `mark_NN.png` (F8 in the game: the screen at that moment), `battle_NN.json` (every battle, for a replay). `--journal` opens it in a gym or a bot run too. After every playtest read the newest folder BEFORE asking the questions.
- REPLAY: `godot --headless --path . --fixed-fps 60 res://scenes/gyms/act_gym.tscn -- --replay=<battle_NN.json>` → `replay SAME|DIFFERS` (the battle from the run as it was at its start + the player's moves). Frames: CAPTURE with `--scene res://scenes/gyms/act_gym.tscn ... --replay=<path>` (the game argument passes through capture.gd).
- SHEET: `python tools/sheet.py <capture dir> --every 0.5 [--from N --to M --tile 480]` or `python tools/sheet.py --last` (the F8 marks of the newest playtest, with their time) → `sheet_labeled.png`.
- BALANCE: `python tools/balance.py act [--seeds 7,21,42,5,99] [--jobs N] [-- gym args]` (the act bot: won/lost, turn, level, army, the capital fight, picks) and `python tools/balance.py formations [--army B] [--lands meadow,forest,hills,ford] [--seeds 3,8,13]` (losses per formation × land) → a table; raw outputs in `build/balance/<tag>/`. Not while the user plays: it takes every core. Bot keys (gym args after `--`): `--formation=auto` (the scouts' advice every battle; `--formation=wedge` — that formation's template until placed by hand, PT-27), `--no-raise` (never takes Raise), `--buy=legion` (hires skeleton warriors only), `--humans=militia:40,gen_paladin:1` (a gym battle's humans); `formations --vs levy,archers,riders,order,garrison` — company matchups.

## Pitfalls
- Windows: winget can't create the `godot` alias without admin → `godot.cmd` in the Godot package folder (it is on PATH).
- Git Bash does not run `godot.cmd` by name: call the console exe by path — `$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe`.
- Windows: studioigor scripts `refs.py`/`autopilot.py` need the fcntl shim: `PYTHONPATH=%USERPROFILE%\.studioigor-winshim`.
- Windows: gate checks use `test`/`grep`/`ls` → add `C:\Program Files\Git\usr\bin` to PATH for studio.py.
- envcheck.py looks for brew and templates in ~/Library — false negatives on Windows; templates are in `%APPDATA%\Godot\export_templates\4.7.2.stable`.
- godot-ai: install `godot-ai-v4-plugin.zip`, not `godot-ai-plugin.zip` (that one is the v3→v4 migrator).
- Godot exits 0 even on script errors — CAPTURE (Logger) catches them. A parse error in a gym script = grey window with nothing happening (2026-11-29): run SMOKE first.
- `--check-only --script` does not load autoloads (Rng, Metrics…) — false errors; use SMOKE instead.
- Windows: studio.py читает git log в cp1251 и падает на кириллице в коммитах → запускать скрипты скилла с `PYTHONUTF8=1` (2026-11-30).
- Windows PowerShell 5.1: Get-Content/Set-Content читают UTF-8 без BOM как cp1251 — документы правим только Python/Edit.
- new `class_name` script → `Identifier not declared` in headless runs until the class cache is rebuilt: `godot --headless --path . --import` (2026-11-30)
- game flow capture: `godot --path . --resolution 640x360 --position 1268,660 --fixed-fps 60 --script res://tools/capture.gd -- --out .studioigor/captures/p7/01-flow --duration 15.5 --every 0.5 --inputs tools/inputs/P7_flow.json --seed 7` (creates a save and settings in user:// — delete `%APPDATA%\Godot\app_userdata\Некромант\run.json` and `settings.cfg` after)
- `godot` is a .cmd shim: killing the started process on a timeout leaves the real Godot (console exe → win64 exe) running headless and eating CPU — kill the tree: `taskkill /T /F /PID <pid>` (2026-11-30)
