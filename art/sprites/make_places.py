"""Map place icons for «Некромант» (PT-22, decision #90): 24×24 pixel pictures, two frames each
(a flicker, a glow, sparks), drawn from parts in the ART_BIBLE palette with a 1 px dark outline.

Run from the project root:  python art/sprites/make_places.py
Writes  assets/sprites/places.png  (one row per place, columns: frame0, frame1)
        assets/sprites/places.json (place -> row, frame size)
        .studioigor/captures/sprites/places_x6.png (enlarged preview, not in git)
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
F = 24


def hx(s: str, a: int = 255) -> tuple[int, int, int, int]:
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


C = {
    "out": hx("1a1b26"), "bone": hx("d1ba8c"), "bone_d": hx("9c8763"), "glow": hx("4ff0d0"),
    "glow_d": hx("2a9c8a"), "stone": hx("8a8a92"), "stone_d": hx("5d5d66"), "steel": hx("b0b8c4"),
    "steel_d": hx("6d7585"), "wood": hx("7a5236"), "wood_d": hx("4a3220"), "red": hx("b0403a"),
    "red_d": hx("7a2a26"), "gold": hx("e8c15a"), "gold_d": hx("b08a30"), "warm": hx("e0873a"),
    "cream": hx("d8cca8"), "cream_d": hx("a89c78"), "ochre": hx("b98a3e"), "royal": hx("6a2f4a"),
    "royal_d": hx("4a1f34"), "grass": hx("4e5a3a"), "ink": hx("2b2230"), "purple": hx("a98ad8"),
}


class Icon:
    def __init__(self) -> None:
        self.img = Image.new("RGBA", (F, F), (0, 0, 0, 0))

    def p(self, x: int, y: int, c: str) -> None:
        if 0 <= x < F and 0 <= y < F:
            self.img.putpixel((x, y), C[c])

    def rect(self, x: int, y: int, w: int, h: int, c: str) -> None:
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.p(xx, yy, c)

    def line(self, x0: int, y0: int, x1: int, y1: int, c: str) -> None:
        n = max(abs(x1 - x0), abs(y1 - y0))
        for i in range(n + 1):
            self.p(round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n), c)

    def outline(self) -> None:
        src = self.img.copy()
        for y in range(F):
            for x in range(F):
                if src.getpixel((x, y))[3] != 0:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < F and 0 <= ny < F and src.getpixel((nx, ny))[3] > 200:
                        self.img.putpixel((x, y), C["out"])
                        break


def start(i: Icon, f: int) -> None:  # our graveyard: a tombstone, a teal cross glowing on it
    i.rect(5, 19, 14, 2, "grass")
    i.rect(8, 7, 8, 12, "stone"); i.rect(9, 6, 6, 1, "stone"); i.rect(15, 8, 1, 11, "stone_d")
    g = "glow" if f == 0 else "glow_d"
    i.rect(11, 9, 2, 7, g); i.rect(9, 11, 6, 2, g)


def battle(i: Icon, f: int) -> None:  # two crossed swords over a red round shield
    for y in range(6, 19):
        for x in range(6, 19):
            if (x - 12) ** 2 + (y - 12) ** 2 <= 36:
                i.p(x, y, "red" if (x + y) % 5 else "red_d")
    i.line(4, 4, 18, 18, "steel"); i.line(5, 4, 19, 18, "steel_d")
    i.line(19, 4, 5, 18, "steel"); i.line(20, 4, 6, 18, "steel_d")
    i.rect(3, 18, 4, 2, "wood"); i.rect(17, 18, 4, 2, "wood")
    i.p(2, 20, "gold"); i.p(21, 20, "gold")
    if f == 1:
        i.p(12, 3, "gold"); i.p(11, 4, "gold"); i.p(13, 4, "gold")  # a glint at the cross


def elite(i: Icon, f: int) -> None:  # a horned helm before a tattered red banner
    i.rect(3, 2, 1, 20, "wood")
    i.rect(4, 3, 9, 6, "red"); i.rect(4, 9, 3, 2, "red"); i.rect(9, 9, 3, 1, "red_d")
    i.rect(7, 10, 11, 9, "steel"); i.rect(8, 9, 9, 1, "steel"); i.rect(16, 11, 1, 8, "steel_d")
    i.rect(5, 7, 3, 2, "bone"); i.rect(4, 5, 2, 2, "bone"); i.rect(17, 7, 3, 2, "bone"); i.rect(19, 5, 2, 2, "bone")
    i.rect(9, 13, 7, 2, "out")
    eye = "red" if f == 0 else "warm"
    i.p(10, 13, eye); i.p(14, 13, eye)
    i.rect(12, 15, 1, 3, "out")


def event(i: Icon, f: int) -> None:  # an unrolled scroll with a big question mark
    i.rect(5, 4, 14, 16, "cream"); i.rect(4, 3, 16, 2, "cream_d"); i.rect(4, 19, 16, 2, "cream_d")
    i.rect(18, 5, 1, 14, "cream_d")
    i.rect(9, 7, 6, 2, "ink"); i.rect(13, 8, 2, 4, "ink"); i.rect(11, 11, 3, 2, "ink"); i.rect(11, 13, 2, 2, "ink")
    i.rect(11, 16, 2, 2, "ink" if f == 0 else "red")


def shop(i: Icon, f: int) -> None:  # Хорст's sign: a board on a bracket, a gold coin, a lantern
    i.rect(3, 3, 18, 2, "wood_d"); i.rect(19, 3, 2, 18, "wood_d")
    i.rect(5, 5, 1, 3, "stone_d"); i.rect(14, 5, 1, 3, "stone_d")
    i.rect(3, 8, 14, 9, "wood"); i.rect(3, 16, 14, 1, "wood_d")
    for y in range(9, 17):
        for x in range(6, 15):
            if (x - 10) ** 2 + (y - 12.5) ** 2 <= 10:
                i.p(x, y, "gold")
    i.rect(9, 11, 2, 3, "gold_d")
    lamp = "warm" if f == 0 else "gold"
    i.rect(16, 18, 3, 3, lamp); i.p(17, 17, "stone_d")


def camp(i: Icon, f: int) -> None:  # a tent and a campfire before it
    for y in range(4, 17):
        half = (y - 4) * 0.7
        for x in range(int(9 - half), int(9 + half) + 1):
            i.p(x, y, "ochre" if x < 9 else "wood")
    i.rect(8, 11, 2, 6, "wood_d")
    i.rect(13, 19, 8, 2, "wood_d")
    flame = [(16, 18, "warm"), (17, 17, "warm"), (18, 18, "warm"), (17, 16, "gold"), (16, 15, "gold")]
    if f == 1:
        flame = [(16, 18, "warm"), (17, 17, "gold"), (18, 18, "warm"), (18, 16, "gold"), (17, 14, "gold")]
    for x, y, c in flame:
        i.p(x, y, c)
    i.rect(16, 17, 3, 2, "warm")


def crypt(i: Icon, f: int) -> None:  # a stone crypt, its arched door glowing teal inside
    i.rect(4, 8, 16, 12, "stone"); i.rect(4, 19, 16, 2, "stone_d"); i.rect(18, 9, 2, 10, "stone_d")
    for x in range(3, 21):
        h = 4 - abs(x - 12) // 3
        i.rect(x, 8 - h, 1, h, "stone_d")
    i.rect(9, 11, 6, 9, "out"); i.rect(10, 10, 4, 1, "out")
    g = "glow" if f == 0 else "glow_d"
    i.rect(10, 12, 4, 7, g); i.p(11, 11, g); i.p(12, 11, g)
    i.p(12, 4, "purple"); i.rect(11, 5, 3, 1, "purple")


def forge(i: Icon, f: int) -> None:  # an anvil, a hammer raised over it, sparks
    i.rect(4, 12, 16, 3, "steel"); i.rect(2, 12, 2, 2, "steel"); i.rect(8, 15, 8, 2, "steel_d")
    i.rect(6, 17, 12, 3, "steel_d"); i.rect(4, 20, 16, 1, "stone_d")
    i.line(10, 3, 17, 9, "wood"); i.line(10, 4, 17, 10, "wood")
    i.rect(7, 2, 5, 4, "steel"); i.rect(7, 5, 5, 1, "steel_d")
    sparks = [(14, 10, "gold"), (17, 11, "warm"), (19, 9, "gold")] if f == 0 else [(15, 9, "warm"), (18, 10, "gold"), (20, 7, "gold"), (13, 9, "gold")]
    for x, y, c in sparks:
        i.p(x, y, c)


def treasure(i: Icon, f: int) -> None:  # a chest with gold bands on the mountain pass
    i.rect(4, 10, 16, 10, "wood"); i.rect(4, 7, 16, 4, "wood_d"); i.rect(5, 6, 14, 1, "wood_d")
    i.rect(4, 11, 16, 1, "gold"); i.rect(4, 18, 16, 1, "gold_d"); i.rect(7, 7, 1, 12, "gold_d"); i.rect(16, 7, 1, 12, "gold_d")
    i.rect(11, 11, 2, 3, "gold")
    if f == 1:
        i.p(5, 4, "gold"); i.p(19, 3, "gold"); i.p(12, 2, "gold")


def capital(i: Icon, f: int) -> None:  # two towers, a gate, a royal flag with a crown
    i.rect(3, 8, 5, 13, "stone"); i.rect(16, 8, 5, 13, "stone"); i.rect(7, 11, 10, 10, "stone_d")
    for x in (3, 5, 7, 16, 18, 20):
        i.rect(x, 6, 1, 2, "stone")
    i.rect(10, 15, 4, 6, "out"); i.p(11, 14, "out"); i.p(12, 14, "out")
    i.rect(12, 1, 1, 10, "wood")
    flag = "royal" if f == 0 else "royal_d"
    i.rect(13, 1, 7, 5, flag); i.rect(15, 2, 3, 1, "gold"); i.p(15, 3, "gold"); i.p(17, 3, "gold")


DRAW = {"start": start, "battle": battle, "elite": elite, "event": event, "shop": shop, "camp": camp,
        "crypt": crypt, "forge": forge, "treasure": treasure, "capital": capital}


def build() -> None:
    names = list(DRAW)
    atlas = Image.new("RGBA", (F * 2, F * len(names)), (0, 0, 0, 0))
    for row, name in enumerate(names):
        for f in range(2):
            ic = Icon()
            DRAW[name](ic, f)
            ic.outline()
            atlas.paste(ic.img, (f * F, row * F))
    out = ROOT / "assets" / "sprites"
    atlas.save(out / "places.png")
    meta = {"frame": [F, F], "frames": 2, "rows": {n: i for i, n in enumerate(names)}}
    (out / "places.json").write_text(json.dumps(meta, ensure_ascii=False, indent=1), encoding="utf-8")
    prev = ROOT / ".studioigor" / "captures" / "sprites"
    prev.mkdir(parents=True, exist_ok=True)
    bg = Image.new("RGBA", atlas.size, hx("4e515a"))
    bg.alpha_composite(atlas)
    bg.resize((atlas.width * 6, atlas.height * 6), Image.NEAREST).save(prev / "places_x6.png")
    print(f"places.png {atlas.size}, {len(names)} places x 2 frames -> {out}")


if __name__ == "__main__":
    build()
