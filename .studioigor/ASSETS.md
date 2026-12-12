# Assets — Некромант

<!-- Phase 5 (references/assets.md). -->

## Inventory
<!-- one line per asset card (references/assets.md): name · category · style · budget · source · status -->
| asset | category | style | budget | source | status |
|---|---|---|---|---|---|
| A001 necromancer | unit sprite | flared robe + pointed hood, teal eyes, staff with teal orb | 16×16, 4 frames | code (art/sprites/make_units.py) | approved |
| A002 skeleton_warrior / A003 skeleton_archer / A004 zombie / A005 bone_rider / A006 bone_knight / A007 ghost | unit sprites (undead) | pixel-grid skulls with teeth, ribs with gaps, thin bones; teal eyes; bone horse with ribcage | 16×16, 4 frames each | code | approved |
| A008 militia / A009 archer / A010 footman / A011 horseman / A012 knight / A013 priest | unit sprites (humans) | warm cloth, round helmets, horse with neck forward, short priest with halo ring | 16×16, 4 frames each | code | approved |
| A014 corpses | unit sprite frame "dead" | lying body / bone pile; raisable shimmer in teal | per unit | code | approved |
| A015 dusk ground | terrain | #4e515a base pulled 22% to #2b2d3c, darker patches, sparse moss, vignette | 640×360 runtime | code (Godot Image) | approved |
| A016 glow / torch light | VFX | additive soft circle; teal halo under every undead, warm torches, small gold around priests' heads | runtime | code | approved |
| A017 miasma cloud | VFX | teal blobs + rising motes over enemies | runtime | code | approved |
| A018 HUD | UI | slate panels, bone text, auto-sized to the text | 640×360 | code + font | approved |
| A019 Press Start 2P | font | pixel, Cyrillic, size 6/5 | — | google/fonts (OFL) | approved |

## Strategy by category
| category | source (pack / Blender / procedural / generation / user) | why | status |
|---|---|---|---|
| unit sprites, corpses | procedural: pixel parts in Python + Pillow → atlas PNG | exact ART_BIBLE palette and sizes, no licenses, quick edits | agreed |
| terrain, props | procedural (Godot Image / Pillow noise to palette) | dusk ground per ART_BIBLE | agreed |
| UI and icons | code (StyleBox, 9-slice), font Pixelify Sans (OFL) | style from ART_BIBLE UI section | agreed |
| VFX | Godot additive draw + GPUParticles2D, procedural textures | glow is the dominant technique | agreed |
| SFX | procedural synthesis; Kenney audio CC0 as backup | no licenses, fast | agreed |
| music | Kevin MacLeod «Танец смерти» (incompetech, CC BY 4.0): меню, карта, бой, король — выбрано на доске boards/music | user choice 2026-11-30 (#57) | agreed |

## Conventions
- Base screen 640×360, integer scale; nearest filtering (default_texture_filter=0).
- Unit frame 16×16, feet on the bottom row (pivot = bottom center), undead face right, humans face left.
- Atlas columns: walk0, walk1, attack, dead; one row per unit; `assets/sprites/units.json` maps names to rows.
- Sprite ramps derived from ART_BIBLE (bone, robe, steel, skin, warm cloth, wood); teal #4ff0d0 only on undead/necromancer; outline #1a1b26, 1 px, auto.
- Sources in `art/` (ignored by Godot via `art/.gdignore`), exports in `assets/`; ASCII file names.

## Requests to the user
- none

## License registry
| asset / pack | source (URL) | license | author | path | attribution |
|---|---|---|---|---|---|
| Press Start 2P (font) | https://github.com/google/fonts/tree/main/ofl/pressstart2p | SIL OFL 1.1 | The Press Start 2P Project Authors (Cody "CodeMan38" Boisclair) | assets/fonts/PressStart2P.ttf (+ OFL-PressStart2P.txt) | license text shipped with the font; credit in titles |
| godot-ai (editor addon, not in builds) | https://github.com/hi-godot/godot-ai | MIT | Godot AI | addons/godot_ai/ | excluded from export |
| GUT (test addon, not in builds) | https://github.com/bitwes/Gut | MIT | bitwes | addons/gut/ | excluded from export |
| «Danse Macabre» (music) | https://incompetech.com/music/royalty-free/mp3-royaltyfree/Danse%20Macabre.mp3 | CC BY 4.0 | Kevin MacLeod (incompetech.com) | assets/music/danse_macabre.mp3 | «Danse Macabre» Kevin MacLeod (incompetech.com), Licensed under Creative Commons: By Attribution 4.0 License, http://creativecommons.org/licenses/by/4.0/ — on the «Авторы» screen |
| «Netherworld Shanty» (music) | https://incompetech.com/music/royalty-free/mp3-royaltyfree/Netherworld%20Shanty.mp3 | CC BY 4.0 | Kevin MacLeod (incompetech.com) | assets/music/netherworld_shanty.mp3 | «Netherworld Shanty» Kevin MacLeod (incompetech.com), Licensed under Creative Commons: By Attribution 4.0 License, http://creativecommons.org/licenses/by/4.0/ — on the «Авторы» screen |
| «Five Armies» (music) | https://incompetech.com/music/royalty-free/mp3-royaltyfree/Five%20Armies.mp3 | CC BY 4.0 | Kevin MacLeod (incompetech.com) | assets/music/five_armies.mp3 | «Five Armies» Kevin MacLeod (incompetech.com), Licensed under Creative Commons: By Attribution 4.0 License, http://creativecommons.org/licenses/by/4.0/ — on the «Авторы» screen |
| «Hall of the Mountain King» (music) | https://incompetech.com/music/royalty-free/mp3-royaltyfree/Hall%20of%20the%20Mountain%20King.mp3 | CC BY 4.0 | Kevin MacLeod (incompetech.com) | assets/music/hall_of_the_mountain_king.mp3 | «Hall of the Mountain King» Kevin MacLeod (incompetech.com), Licensed under Creative Commons: By Attribution 4.0 License, http://creativecommons.org/licenses/by/4.0/ — on the «Авторы» screen |
| «Crusade» (music) | https://incompetech.com/music/royalty-free/mp3-royaltyfree/Crusade.mp3 | CC BY 4.0 | Kevin MacLeod (incompetech.com) | assets/music/crusade.mp3 | «Crusade» Kevin MacLeod (incompetech.com), Licensed under Creative Commons: By Attribution 4.0 License, http://creativecommons.org/licenses/by/4.0/ — on the «Авторы» screen (PT-22, user approved the download) |
| «Volatile Reaction» (music) | https://incompetech.com/music/royalty-free/mp3-royaltyfree/Volatile%20Reaction.mp3 | CC BY 4.0 | Kevin MacLeod (incompetech.com) | assets/music/volatile_reaction.mp3 | «Volatile Reaction» Kevin MacLeod (incompetech.com), Licensed under Creative Commons: By Attribution 4.0 License, http://creativecommons.org/licenses/by/4.0/ — on the «Авторы» screen (PT-22, user approved the download) |
| «Curse of the Scarab» (music) | https://incompetech.com/music/royalty-free/mp3-royaltyfree/Curse%20of%20the%20Scarab.mp3 | CC BY 4.0 | Kevin MacLeod (incompetech.com) | assets/music/curse_of_the_scarab.mp3 | «Curse of the Scarab» Kevin MacLeod (incompetech.com), Licensed under Creative Commons: By Attribution 4.0 License, http://creativecommons.org/licenses/by/4.0/ — on the «Авторы» screen (PT-22, user approved the download) |
| «Unholy Knight» (music) | https://incompetech.com/music/royalty-free/mp3-royaltyfree/Unholy%20Knight.mp3 | CC BY 4.0 | Kevin MacLeod (incompetech.com) | assets/music/unholy_knight.mp3 | «Unholy Knight» Kevin MacLeod (incompetech.com), Licensed under Creative Commons: By Attribution 4.0 License, http://creativecommons.org/licenses/by/4.0/ — on the «Авторы» screen (PT-22, user approved the download) |
| «Teller of the Tales» (music) | https://incompetech.com/music/royalty-free/mp3-royaltyfree/Teller%20of%20the%20Tales.mp3 | CC BY 4.0 | Kevin MacLeod (incompetech.com) | assets/music/teller_of_the_tales.mp3 | «Teller of the Tales» Kevin MacLeod (incompetech.com), Licensed under Creative Commons: By Attribution 4.0 License, http://creativecommons.org/licenses/by/4.0/ — on the «Авторы» screen (PT-22, user approved the download) |
| «Midnight Tale» (music) | https://incompetech.com/music/royalty-free/mp3-royaltyfree/Midnight%20Tale.mp3 | CC BY 4.0 | Kevin MacLeod (incompetech.com) | assets/music/midnight_tale.mp3 | «Midnight Tale» Kevin MacLeod (incompetech.com), Licensed under Creative Commons: By Attribution 4.0 License, http://creativecommons.org/licenses/by/4.0/ — on the «Авторы» screen (PT-22, user approved the download) |
| «Prelude and Action» (music) | https://incompetech.com/music/royalty-free/mp3-royaltyfree/Prelude%20and%20Action.mp3 | CC BY 4.0 | Kevin MacLeod (incompetech.com) | assets/music/prelude_and_action.mp3 | «Prelude and Action» Kevin MacLeod (incompetech.com), Licensed under Creative Commons: By Attribution 4.0 License, http://creativecommons.org/licenses/by/4.0/ — on the «Авторы» screen (PT-30, user approved the download) |
| «Heroic Age» (music) | https://incompetech.com/music/royalty-free/mp3-royaltyfree/Heroic%20Age.mp3 | CC BY 4.0 | Kevin MacLeod (incompetech.com) | assets/music/heroic_age.mp3 | «Heroic Age» Kevin MacLeod (incompetech.com), Licensed under Creative Commons: By Attribution 4.0 License, http://creativecommons.org/licenses/by/4.0/ — on the «Авторы» screen (PT-30, user approved the download) |
| «Myst on the Moor» (music) | https://incompetech.com/music/royalty-free/mp3-royaltyfree/Myst%20on%20the%20Moor.mp3 | CC BY 4.0 | Kevin MacLeod (incompetech.com) | assets/music/myst_on_the_moor.mp3 | «Myst on the Moor» Kevin MacLeod (incompetech.com), Licensed under Creative Commons: By Attribution 4.0 License, http://creativecommons.org/licenses/by/4.0/ — on the «Авторы» screen (PT-30, user approved the download) |
| «Village Consort» (music) | https://incompetech.com/music/royalty-free/mp3-royaltyfree/Village%20Consort.mp3 | CC BY 4.0 | Kevin MacLeod (incompetech.com) | assets/music/village_consort.mp3 | «Village Consort» Kevin MacLeod (incompetech.com), Licensed under Creative Commons: By Attribution 4.0 License, http://creativecommons.org/licenses/by/4.0/ — on the «Авторы» screen (PT-30, user approved the download) |
| «Rites» (music) | https://incompetech.com/music/royalty-free/mp3-royaltyfree/Rites.mp3 | CC BY 4.0 | Kevin MacLeod (incompetech.com) | assets/music/rites.mp3 | «Rites» Kevin MacLeod (incompetech.com), Licensed under Creative Commons: By Attribution 4.0 License, http://creativecommons.org/licenses/by/4.0/ — on the «Авторы» screen (PT-30, user approved the download) |
| «Black Vortex» (music) | https://incompetech.com/music/royalty-free/mp3-royaltyfree/Black%20Vortex.mp3 | CC BY 4.0 | Kevin MacLeod (incompetech.com) | assets/music/black_vortex.mp3 | «Black Vortex» Kevin MacLeod (incompetech.com), Licensed under Creative Commons: By Attribution 4.0 License, http://creativecommons.org/licenses/by/4.0/ — on the «Авторы» screen (PT-30, user approved the download) |
| «Ossuary 5 - Rest» (music) | https://incompetech.com/music/royalty-free/mp3-royaltyfree/Ossuary%205%20-%20Rest.mp3 | CC BY 4.0 | Kevin MacLeod (incompetech.com) | assets/music/ossuary_5_rest.mp3 | «Ossuary 5 - Rest» Kevin MacLeod (incompetech.com), Licensed under Creative Commons: By Attribution 4.0 License, http://creativecommons.org/licenses/by/4.0/ — on the «Авторы» screen (PT-30, user approved the download) |
