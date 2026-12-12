# Assets — research (2026-11-29)
Game: 2D pixel art, top-down 3/4, units 12–16 px at 640×360 ×2–3, palette and glow from ART_BIBLE.
Tools on this machine: Python 3.13 + Pillow 11.2 (no Aseprite, no ImageMagick, no Blender, no image generator).

## Findings
- Unit sprites: the cheapest exact match to ART_BIBLE is pixel art authored as text grids in code
  (one char = one palette color) → PNG sheets via Pillow. Versioned, recolorable, no licenses.
  A 12–16 px unit with 2–4 frames is ~30–60 grid lines; 12 unit types ≈ one evening of work.
- Kenney Tiny Dungeon — CC0, 16×16, ~130 files; but palette and proportions are Kenney's own
  (bright, rounded) and would need recoloring to ART_BIBLE; the direct zip link isn't on the page
  (download button is an inline anchor) — UNVERIFIED how to fetch without a browser.
- 0x72 16x16 DungeonTileset II — CC0, skeletons/knights/wizards, itch.io only (user downloads) — UNVERIFIED version.
- Font: Pixelify Sans — OFL, Stefie Justprince, subsets cyrillic + latin + latin-ext, variable weight;
  file `ofl/pixelifysans/PixelifySans[wght].ttf` in github.com/google/fonts. Fits UI section of ART_BIBLE.
- Terrain: dusk ground as a procedural tile (noise quantized to 3–4 palette greys + moss), generated
  at runtime in Godot (`Image`/`FastNoiseLite`) or baked with Pillow.
- VFX: glow = additive soft circles (procedural texture) + `CanvasItemMaterial` BLEND_MODE_ADD;
  darkness/warm light — CanvasModulate + PointLight2D or a multiply layer; particles — GPUParticles2D.
- SFX: procedural synthesis (Python wave + math, jsfxr-style presets) or Kenney audio packs (CC0).
  No ffmpeg yet — needed for OGG/loudnorm in phase 9.
- Music: CC0/CC-BY candidates (OpenGameArt, incompetech CC BY 4.0) — pick for the vertical slice.

## What this changes
- Strategy proposal: sprites, tiles, UI, VFX — made by us in code to the ART_BIBLE palette;
  font — Pixelify Sans (OFL); SFX — procedural first, Kenney CC0 as backup; music — user's choice.
- Look-dev scene in Godot: dusk field, ~150 undead vs ~100 humans, torches, corpses, a miasma cloud,
  HUD mock with the real font — captured from the gameplay camera.

## Sources
- https://raw.githubusercontent.com/google/fonts/main/ofl/pixelifysans/METADATA.pb (2026-11-29)
- https://kenney.nl/assets/tiny-dungeon (CC0, 16×16)
- https://fontsource.org/fonts/pixelify-sans/about (OFL)
