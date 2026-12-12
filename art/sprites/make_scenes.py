"""Event scenes for «Некромант» (PT-23, decision #94): a 112×84 pixel picture for every event, the
shop, the camp and the forge — dioramas built from a small kit (sky, ground, trees, houses, figures,
props) in the ART_BIBLE palette, a 1 px dark outline on the things in front.

Run from the project root:  python art/sprites/make_scenes.py
Writes  assets/sprites/scenes.png  (one scene per row)
        assets/sprites/scenes.json (scene id -> row, frame size)
        .studioigor/captures/sprites/scenes_x3.png (enlarged preview, not in git)
"""
from __future__ import annotations

import json
import math
import random
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
W, H = 112, 84


def hx(s: str, a: int = 255) -> tuple[int, int, int, int]:
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


C = {
    "out": hx("1a1b26"), "bone": hx("d1ba8c"), "bone_d": hx("9c8763"), "glow": hx("4ff0d0"),
    "glow_d": hx("2a9c8a"), "stone": hx("8a8a92"), "stone_d": hx("5d5d66"), "stone_l": hx("a4a4ac"),
    "steel": hx("b0b8c4"), "steel_d": hx("6d7585"), "wood": hx("7a5236"), "wood_d": hx("4a3220"),
    "red": hx("b0403a"), "red_d": hx("7a2a26"), "gold": hx("e8c15a"), "warm": hx("e0873a"),
    "cream": hx("d8cca8"), "ochre": hx("b98a3e"), "royal": hx("6a2f4a"), "grass": hx("4e5a3a"),
    "grass_d": hx("394430"), "leaf": hx("3d5233"), "leaf_l": hx("58714a"), "swamp": hx("3e4a36"),
    "water": hx("2e4a58"), "skin": hx("d09a74"), "robe": hx("3b3550"), "grey": hx("6a6a72"),
    "green": hx("7fae5a"), "night": hx("161722"), "black": hx("0e0e14"),
}
SKIES = {
    "night": (hx("10111c"), hx("262a40")), "dusk": (hx("2a2238"), hx("8a4a3a")),
    "dawn": (hx("2c3248"), hx("a08a6a")), "grey": (hx("3a3c46"), hx("6a6c72")),
    "swamp": (hx("1c2420"), hx("3c4a3a")), "fire": (hx("2a1418"), hx("8a3a22")),
}


class Scene:
    def __init__(self, sky: str, seed: int) -> None:
        self.img = Image.new("RGBA", (W, H), (0, 0, 0, 255))
        self.fg = Image.new("RGBA", (W, H), (0, 0, 0, 0))  # things that get an outline
        self.rng = random.Random(seed)
        top, low = SKIES[sky]
        for y in range(H):
            t = y / (H - 1)
            c = tuple(int(top[i] + (low[i] - top[i]) * t) for i in range(3)) + (255,)
            for x in range(W):
                self.img.putpixel((x, y), c)
        if sky in ("night", "swamp", "grey"):
            for _ in range(28):
                self.img.putpixel((self.rng.randrange(W), self.rng.randrange(40)), hx("c8c8d8"))

    def bg(self, x: int, y: int, c) -> None:
        if 0 <= x < W and 0 <= y < H:
            self.img.putpixel((x, y), C[c] if isinstance(c, str) else c)

    def p(self, x: int, y: int, c: str) -> None:
        if 0 <= x < W and 0 <= y < H:
            self.fg.putpixel((x, y), C[c])

    def rect(self, x: int, y: int, w: int, h: int, c: str, back: bool = False) -> None:
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                (self.bg if back else self.p)(xx, yy, c)

    def line(self, x0: int, y0: int, x1: int, y1: int, c: str) -> None:
        n = max(abs(x1 - x0), abs(y1 - y0), 1)
        for i in range(n + 1):
            self.p(round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n), c)

    def disc(self, cx: int, cy: int, r: int, c: str, back: bool = False) -> None:
        for y in range(cy - r, cy + r + 1):
            for x in range(cx - r, cx + r + 1):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
                    (self.bg if back else self.p)(x, y, c)

    def done(self) -> Image.Image:
        fg = self.fg.copy()
        for y in range(H):
            for x in range(W):
                if fg.getpixel((x, y))[3] != 0:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < W and 0 <= ny < H and fg.getpixel((nx, ny))[3] > 200:
                        self.fg.putpixel((x, y), C["out"])
                        break
        self.img.alpha_composite(self.fg)
        for x in range(W):  # a dark frame
            self.img.putpixel((x, 0), C["out"]); self.img.putpixel((x, H - 1), C["out"])
        for y in range(H):
            self.img.putpixel((0, y), C["out"]); self.img.putpixel((W - 1, y), C["out"])
        return self.img


# ---------------------------------------------------------------- the kit

def ground(s: Scene, y: int, c: str = "grass", c2: str = "grass_d") -> None:
    for x in range(W):
        top = y + int(2 * math.sin(x * 0.11 + s.rng.random() * 0.3))
        for yy in range(top, H):
            s.bg(x, yy, C[c] if (x * 7 + yy * 3) % 11 else C[c2])


def moon(s: Scene, x: int, y: int) -> None:
    s.disc(x, y, 5, "cream", True)
    s.disc(x + 2, y - 1, 4, "night", True)


def hill(s: Scene, cx: int, base: int, w: int, h: int, c: str) -> None:
    for x in range(cx - w, cx + w + 1):
        top = base - int(h * math.cos((x - cx) / w * math.pi / 2))
        for y in range(top, base + 1):
            s.bg(x, y, c)


def tree(s: Scene, x: int, y: int, h: int = 14, dead: bool = False) -> None:
    s.rect(x, y - h, 2, h, "wood_d")
    if dead:
        for k in range(4):
            s.line(x, y - h + 3 + k * 2, x - 3 - k, y - h - k, "wood_d")
            s.line(x + 1, y - h + 4 + k * 2, x + 4 + k, y - h + 1 - k, "wood_d")
        return
    s.disc(x, y - h - 2, 5, "leaf")
    s.disc(x - 2, y - h - 4, 3, "leaf_l")


def house(s: Scene, x: int, y: int, w: int = 16, h: int = 10, roof: str = "red_d", burnt: bool = False) -> None:
    s.rect(x, y - h, w, h, "stone_d" if burnt else "cream")
    for k in range(w // 2 + 1):
        s.rect(x - 1 + k, y - h - k // 1 - 1 if k < w // 2 else y - h - w // 2, w + 2 - 2 * k, 1, roof if not burnt else "black")
    s.rect(x + w // 2 - 1, y - 5, 3, 5, "wood_d")
    s.rect(x + 2, y - h + 3, 3, 3, "warm" if not burnt else "black")


def tombstone(s: Scene, x: int, y: int) -> None:
    s.rect(x, y - 7, 5, 7, "stone"); s.rect(x + 1, y - 8, 3, 1, "stone"); s.rect(x + 4, y - 7, 1, 7, "stone_d")


def cross(s: Scene, x: int, y: int) -> None:
    s.rect(x + 1, y - 9, 2, 9, "wood"); s.rect(x - 1, y - 7, 6, 2, "wood")


def figure(s: Scene, x: int, y: int, body: str, head: str = "skin", hat: str = "", item: str = "") -> None:
    s.rect(x - 1, y - 2, 1, 2, "wood_d"); s.rect(x + 1, y - 2, 1, 2, "wood_d")
    s.rect(x - 2, y - 9, 5, 7, body)
    s.rect(x - 1, y - 12, 3, 3, head)
    if hat == "pointed":
        s.rect(x - 2, y - 13, 5, 1, "black"); s.rect(x - 1, y - 15, 3, 2, "black"); s.p(x, y - 16, "black")
    elif hat == "hood":
        s.rect(x - 2, y - 13, 5, 2, body); s.p(x - 2, y - 11, body)
    elif hat == "helm":
        s.rect(x - 2, y - 13, 5, 2, "steel"); s.p(x + 1, y - 11, "out")
    elif hat == "hat":
        s.rect(x - 3, y - 13, 7, 1, "wood_d"); s.rect(x - 1, y - 15, 3, 2, "wood_d")
    if item == "scroll":
        s.rect(x + 3, y - 9, 3, 5, "cream")
    elif item == "sword":
        s.rect(x + 3, y - 14, 1, 10, "steel"); s.rect(x + 2, y - 5, 3, 1, "gold")
    elif item == "shovel":
        s.rect(x + 3, y - 14, 1, 11, "wood"); s.rect(x + 2, y - 4, 3, 3, "steel_d")
    elif item == "staff":
        s.rect(x - 4, y - 15, 1, 14, "wood"); s.p(x - 4, y - 16, "green")
    elif item == "quill":
        s.rect(x + 3, y - 8, 3, 4, "cream"); s.p(x + 5, y - 10, "bone")


def skeleton(s: Scene, x: int, y: int, item: str = "") -> None:
    s.rect(x - 1, y - 3, 1, 3, "bone"); s.rect(x + 1, y - 3, 1, 3, "bone")
    s.rect(x - 1, y - 8, 3, 5, "bone"); s.p(x, y - 7, "out"); s.p(x, y - 5, "out")
    s.rect(x - 1, y - 11, 3, 3, "bone"); s.p(x + 1, y - 10, "glow")
    if item == "hammer":
        s.rect(x + 2, y - 10, 1, 6, "wood"); s.rect(x + 1, y - 12, 3, 2, "steel")


def cart(s: Scene, x: int, y: int, load: str = "ochre") -> None:
    s.rect(x, y - 7, 18, 4, "wood"); s.rect(x + 1, y - 11, 16, 4, load)
    s.disc(x + 4, y - 2, 2, "wood_d"); s.disc(x + 14, y - 2, 2, "wood_d")
    s.line(x + 18, y - 5, x + 24, y - 3, "wood_d")


def tent(s: Scene, x: int, y: int, c: str = "ochre", stripes: bool = False) -> None:
    for k in range(12):
        for xx in range(x + 12 - k, x + 12 + k + 1):
            s.p(xx, y - 12 + k, c if not stripes or (xx // 3) % 2 else "red")
    s.rect(x + 11, y - 6, 3, 6, "black")


def fire(s: Scene, x: int, y: int) -> None:
    s.rect(x - 4, y - 1, 9, 2, "wood_d")
    for k, c in enumerate(["warm", "warm", "gold", "gold", "cream"]):
        s.rect(x - 2 + k // 2, y - 3 - k, 5 - k, 1, c)
    for k in range(10):  # its light on the ground
        s.bg(x - 12 + s.rng.randrange(25), y + s.rng.randrange(3), hx("8a5a2a"))


def anvil(s: Scene, x: int, y: int) -> None:
    s.rect(x, y - 6, 12, 3, "steel"); s.rect(x - 2, y - 6, 2, 2, "steel")
    s.rect(x + 3, y - 3, 6, 1, "steel_d"); s.rect(x + 1, y - 2, 10, 2, "steel_d")


def crows(s: Scene, n: int, y0: int, y1: int) -> None:
    for _ in range(n):
        x, y = s.rng.randrange(6, W - 6), s.rng.randrange(y0, y1)
        s.bg(x - 1, y, "black"); s.bg(x + 1, y, "black"); s.bg(x, y + 1, "black")


def swords(s: Scene, n: int, y: int) -> None:
    for _ in range(n):
        x = s.rng.randrange(8, W - 8)
        yy = y + s.rng.randrange(0, 12)
        tilt = s.rng.choice([-1, 0, 1])
        s.line(x, yy, x + tilt * 2, yy - 9, "steel_d")
        s.rect(x + tilt - 1, yy - 7, 3, 1, "wood_d")


def menhirs(s: Scene, cx: int, y: int, n: int, r: int) -> None:
    for k in range(n):
        a = k / n * math.pi * 2
        x = int(cx + math.cos(a) * r)
        yy = int(y + math.sin(a) * r * 0.3)
        h = 10 + (k % 3) * 2
        s.rect(x, yy - h, 4, h, "stone"); s.rect(x + 3, yy - h, 1, h, "stone_d")


def mist(s: Scene, y: int, c=None) -> None:
    c = c or hx("8a8ea0", 255)
    for _ in range(140):
        x, yy = s.rng.randrange(W), y + s.rng.randrange(8)
        px = s.img.getpixel((x, yy))
        s.img.putpixel((x, yy), tuple(int(px[i] * 0.6 + c[i] * 0.4) for i in range(3)) + (255,))


# ---------------------------------------------------------------- the scenes

def decree(s):
    ground(s, 62); s.rect(0, 66, W, 6, "ochre", True)
    tree(s, 14, 64); tree(s, 96, 63)
    figure(s, 56, 70, "royal", hat="hat", item="scroll")
    s.rect(70, 40, 1, 30, "wood"); s.rect(71, 41, 10, 8, "royal"); s.rect(74, 43, 4, 3, "gold")


def barrow(s):
    moon(s, 88, 14); ground(s, 64, "grass_d", "grass")
    hill(s, 56, 66, 34, 22, C["grass"]); menhirs(s, 56, 46, 5, 18)
    mist(s, 60)


def agatha(s):
    ground(s, 66, "stone_d", "stone")
    s.rect(30, 20, 52, 46, "stone", True); s.rect(48, 10, 16, 12, "stone", True); s.rect(54, 4, 4, 8, "wood_d", True)
    s.rect(50, 40, 12, 26, "black", True); s.disc(56, 40, 6, "black", True)
    s.rect(34, 52, 8, 8, "wood"); s.rect(37, 52, 2, 1, "out")
    figure(s, 72, 72, "cream", hat="hood")
    s.p(46, 46, "gold"); s.p(66, 46, "gold")


def fair(s):
    ground(s, 64, "ochre", "grass_d")
    tent(s, 10, 64, "cream", True); tent(s, 66, 62, "cream", True)
    for x in range(0, W, 8):
        s.p(x, 24 + (x // 8) % 2 * 2, "red" if (x // 8) % 2 else "gold")
    s.line(0, 24, W, 26, "wood_d")
    figure(s, 48, 74, "red"); figure(s, 58, 74, "ochre", hat="hat"); figure(s, 92, 74, "royal")


def well(s):
    moon(s, 20, 14); ground(s, 64, "grass_d")
    s.rect(46, 52, 20, 12, "stone"); s.rect(44, 50, 24, 3, "stone_l")
    s.rect(46, 32, 2, 20, "wood"); s.rect(64, 32, 2, 20, "wood"); s.rect(44, 30, 24, 3, "red_d")
    s.rect(50, 50, 12, 2, "glow")
    house(s, 84, 64, 14, 9, "black", burnt=True)
    mist(s, 56, hx("4ff0d0"))


def deserters(s):
    moon(s, 90, 12); ground(s, 64)
    tree(s, 10, 64); tree(s, 22, 62); tree(s, 100, 63)
    fire(s, 56, 70)
    figure(s, 40, 72, "red_d", hat="helm"); figure(s, 70, 72, "red", hat="helm", item="sword")
    s.rect(78, 66, 10, 2, "steel_d")


def crypt(s):
    moon(s, 14, 12); ground(s, 66, "grass_d")
    s.rect(30, 28, 52, 38, "stone_d", True)
    for x in range(28, 85):
        s.bg(x, 28 - max(0, 10 - abs(x - 56) // 2), C["stone"])
    s.rect(46, 40, 20, 26, "black", True); s.rect(48, 42, 16, 24, "glow_d", True)
    s.line(56, 44, 56, 60, "steel"); s.rect(53, 56, 7, 1, "gold")
    tombstone(s, 14, 72); tombstone(s, 92, 70); cross(s, 102, 74)


def smith(s):
    ground(s, 66, "stone_d", "stone")
    s.rect(70, 30, 30, 36, "stone_d", True); s.rect(78, 44, 14, 12, "warm", True); s.rect(80, 46, 10, 8, "gold", True)
    anvil(s, 36, 72); figure(s, 56, 74, "wood_d", hat="", item="sword")
    for k in range(4):
        s.p(40 + k * 3, 60 - k * 2, "gold")


def old_field(s):
    ground(s, 58, "grass_d", "ochre")
    swords(s, 9, 64)
    for k in range(4):
        x = 12 + k * 26
        s.disc(x, 76, 2, "steel_d")
    crows(s, 14, 8, 34)


def witch(s):
    moon(s, 92, 12); ground(s, 64, "swamp", "grass_d")
    for x in range(0, W, 2):
        s.bg(x, 70 + (x // 6) % 3, C["water"])
    s.rect(40, 60, 18, 10, "black"); s.rect(38, 58, 22, 3, "steel_d")
    for k in range(10):
        s.bg(46 + s.rng.randrange(8), 44 + k * 1, C["green"])
    fire(s, 49, 72)
    figure(s, 70, 72, "robe", hat="pointed", item="staff")
    tree(s, 14, 64, 16, dead=True)


def plague(s):
    ground(s, 66, "grass_d")
    house(s, 8, 66, 18, 11); house(s, 40, 64, 16, 10, "black"); house(s, 80, 66, 18, 11)
    crows(s, 10, 30, 52)
    cart(s, 40, 76, "stone_d")


def gravedigger(s):
    moon(s, 90, 14); ground(s, 64, "grass_d")
    for x in (10, 26, 74, 92):
        tombstone(s, x, 66)
    cross(s, 40, 68)
    s.rect(46, 70, 18, 6, "black")
    figure(s, 72, 76, "grey", hat="hood", item="shovel")


def duel(s):
    ground(s, 60); s.rect(0, 64, W, 10, "ochre", True)
    figure(s, 50, 72, "steel", hat="helm", item="sword")
    s.rect(30, 40, 1, 30, "wood"); s.rect(31, 41, 9, 8, "red"); s.rect(34, 43, 3, 4, "cream")
    skeleton(s, 80, 74)
    tree(s, 100, 60)


def caravan(s):
    ground(s, 60); s.rect(0, 64, W, 10, "ochre", True)
    cart(s, 6, 74, "cream"); cart(s, 40, 74, "red"); cart(s, 74, 74, "cream")
    figure(s, 30, 74, "steel_d", hat="helm"); figure(s, 66, 74, "ochre", hat="hat")


def crows_scene(s):
    ground(s, 58, "ochre", "grass_d")
    crows(s, 60, 6, 50)
    tree(s, 90, 60, 18, dead=True)
    for k in range(5):
        s.p(20 + k * 12, 68 + k % 2, "bone")


def spy(s):
    ground(s, 62)
    for x in (8, 22, 90, 104):
        s.disc(x, 62, 7, "leaf"); s.disc(x - 2, 59, 4, "leaf_l")
    figure(s, 56, 72, "grey", hat="hood", item="quill")


def shrine(s):
    ground(s, 64, "grass_d")
    tree(s, 10, 64, 18); tree(s, 100, 62, 16); tree(s, 22, 60, 12)
    s.rect(42, 54, 28, 10, "stone"); s.rect(40, 52, 32, 3, "stone_l"); s.rect(46, 64, 4, 6, "stone_d"); s.rect(62, 64, 4, 6, "stone_d")
    for x in (46, 54, 62):
        s.rect(x, 48, 1, 4, "cream"); s.p(x, 47, "warm")
    s.rect(54, 40, 4, 4, "glow")


def shop(s):
    ground(s, 64, "stone_d", "stone")
    s.rect(14, 30, 84, 6, "red_d"); s.rect(14, 30, 84, 1, "red")
    for x in range(14, 98, 6):
        s.rect(x, 36, 3, 2, "red_d")
    s.rect(16, 36, 2, 28, "wood"); s.rect(94, 36, 2, 28, "wood")
    s.rect(18, 56, 76, 8, "wood")
    for k, c in enumerate(["gold", "red", "glow", "bone", "royal", "gold"]):
        s.rect(24 + k * 11, 52, 5, 4, c)
    figure(s, 56, 52, "ochre", hat="hat")
    s.rect(84, 40, 4, 6, "warm")


def camp(s):
    moon(s, 90, 12); ground(s, 64)
    tent(s, 8, 64); tent(s, 74, 62, "wood")
    fire(s, 56, 72)
    skeleton(s, 44, 74); skeleton(s, 68, 76)


def forge(s):
    ground(s, 66, "stone_d", "stone")
    s.rect(72, 24, 30, 42, "stone_d", True); s.rect(80, 40, 14, 14, "glow_d", True); s.rect(82, 42, 10, 10, "glow", True)
    s.rect(86, 10, 4, 14, "stone", True)
    anvil(s, 34, 72); skeleton(s, 56, 74, "hammer")
    for k in range(5):
        s.p(30 + k * 2, 58 - k, "gold")
    for x in (10, 14, 18):  # a rack of bones
        s.rect(x, 50, 1, 16, "bone")
    s.rect(8, 52, 14, 1, "wood")


DRAW = {
    ("decree", "dusk"): decree, ("barrow", "night"): barrow, ("agatha", "grey"): agatha,
    ("fair", "dawn"): fair, ("well", "night"): well, ("deserters", "night"): deserters,
    ("crypt", "night"): crypt, ("smith", "fire"): smith, ("old_field", "dusk"): old_field,
    ("witch", "swamp"): witch, ("plague", "grey"): plague, ("gravedigger", "night"): gravedigger,
    ("duel", "dawn"): duel, ("caravan", "dawn"): caravan, ("crows", "dusk"): crows_scene,
    ("spy", "grey"): spy, ("shrine", "night"): shrine, ("shop", "dusk"): shop,
    ("camp", "night"): camp, ("forge", "fire"): forge,
}


def build() -> None:
    names = [k[0] for k in DRAW]
    atlas = Image.new("RGBA", (W, H * len(names)), (0, 0, 0, 0))
    for row, ((name, sky), fn) in enumerate(DRAW.items()):
        s = Scene(sky, row * 7 + 3)
        fn(s)
        atlas.paste(s.done(), (0, row * H))
    out = ROOT / "assets" / "sprites"
    atlas.save(out / "scenes.png")
    meta = {"frame": [W, H], "rows": {n: i for i, n in enumerate(names)}}
    (out / "scenes.json").write_text(json.dumps(meta, ensure_ascii=False, indent=1), encoding="utf-8")
    prev = ROOT / ".studioigor" / "captures" / "sprites"
    prev.mkdir(parents=True, exist_ok=True)
    cols = 4
    rows = -(-len(names) // cols)
    sheet = Image.new("RGBA", (W * cols, H * rows), hx("4e515a"))
    for i in range(len(names)):
        sheet.paste(atlas.crop((0, i * H, W, (i + 1) * H)), ((i % cols) * W, (i // cols) * H))
    sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST).save(prev / "scenes_x3.png")
    print(f"scenes.png {atlas.size}, {len(names)} scenes -> {out}")


if __name__ == "__main__":
    build()
