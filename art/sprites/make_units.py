"""Unit sprites for «Некромант», built from pixel parts in the ART_BIBLE palette.

Run from the project root:  python art/sprites/make_units.py
Writes  assets/sprites/units.png  (atlas: one row per unit, columns walk0, walk1, attack, dead)
        assets/sprites/units.json (unit name -> row, frame size, column names)
        .studioigor/captures/sprites/units_x6.png (enlarged preview for review, not in git)

Frame 16x16, feet on the bottom row. Undead face right, humans face left (mirrored here).
Teal #4ff0d0 appears only on undead and the necromancer. Outline (1 px, #1a1b26) is added
automatically around every opaque pixel.
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
F = 16
COLS = ["walk0", "walk1", "attack", "dead"]


def hx(s: str, a: int = 255) -> tuple[int, int, int, int]:
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


C = {
    "out": hx("1a1b26"),
    "bone": hx("d1ba8c"), "bone_d": hx("9c8763"),
    "glow": hx("4ff0d0"),
    "robe": hx("3b3550"), "robe_d": hx("2a2540"),
    "zomb": hx("7b8a62"), "zomb_d": hx("56603f"), "rag": hx("5b5152"),
    "steel": hx("8f99a8"), "steel_d": hx("5d6575"),
    "skin": hx("d09a74"), "skin_d": hx("a8714f"),
    "red": hx("a5452f"), "red_d": hx("7a3122"),
    "ochre": hx("b98a3e"), "ochre_d": hx("8a6328"),
    "wood": hx("6b4a2f"), "wood_d": hx("4a3220"),
    "cream": hx("b3a98f"), "cream_d": hx("8c836c"),
    "gold": hx("e8c15a"), "warm": hx("e0873a"),
    "horse": hx("7a5236"), "horse_d": hx("553824"),
    "ghost": hx("9fe8dc", 150), "ghost_d": hx("5fb8ac", 120),
    "royal": hx("6a2f4a"), "royal_d": hx("4a1f34"), "ermine": hx("e8e2d4"),
    # PT-30 (#135): the humans' other looks
    "green": hx("5a6e3a"), "green_d": hx("3f4f28"), "blue": hx("3e5a7a"), "blue_d": hx("2b405a"),
    "black": hx("2e2622"), "blond": hx("d4b46a"), "grey": hx("b0aca0"), "grey_d": hx("75726a"),
    "dun": hx("4a3a30"), "dun_d": hx("2e241e"),
}


class Frame:
    def __init__(self) -> None:
        self.img = Image.new("RGBA", (F, F), (0, 0, 0, 0))

    def p(self, x: int, y: int, c: str) -> None:
        if 0 <= x < F and 0 <= y < F:
            self.img.putpixel((x, y), C[c])

    def rect(self, x: int, y: int, w: int, h: int, c: str) -> None:
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.p(xx, yy, c)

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


# ---------- humanoid parts (facing right; x grows forward) ----------

def legs(f: Frame, frame: str, c: str, cd: str, top: int = 11) -> None:
    if frame == "walk1":
        f.rect(6, top, 1, 1, c); f.rect(5, top + 1, 1, 15 - top - 1, cd)
        f.rect(8, top, 1, 1, c); f.rect(9, top + 1, 1, 15 - top - 1, c)
    else:
        f.rect(6, top, 1, 15 - top, cd); f.rect(8, top, 1, 15 - top, c)


def torso(f: Frame, c: str, cd: str, ribs: bool = False, top: int = 7) -> None:
    if ribs:
        f.rect(6, top, 3, 1, c); f.p(6, top + 1, cd); f.p(7, top + 1, c); f.p(8, top + 1, cd)
        f.rect(6, top + 2, 3, 1, c); f.rect(6, top + 3, 3, 1, cd)
    else:
        f.rect(6, top, 3, 4, c); f.rect(6, top + 3, 3, 1, cd)


def skull(f: Frame, c: str = "bone", cd: str = "bone_d", top: int = 3) -> None:
    f.rect(6, top, 3, 3, c); f.p(6, top + 2, cd)
    f.p(8, top + 1, "glow"); f.p(7, top + 3, cd)


def human_head(f: Frame, hair: str, top: int = 3) -> None:
    f.rect(6, top, 3, 3, "skin"); f.p(6, top + 2, "skin_d")
    f.rect(6, top, 3, 1, hair); f.p(6, top + 1, hair)
    f.p(8, top + 1, "out")


def helmet(f: Frame, top: int = 3) -> None:
    f.rect(6, top, 3, 3, "steel"); f.p(6, top + 2, "steel_d")
    f.p(8, top + 1, "skin"); f.p(8, top + 2, "skin_d"); f.p(5, top + 1, "steel_d")


def arm_back(f: Frame, c: str, top: int = 7) -> None:
    f.rect(5, top, 1, 3, c)


def weapon(f: Frame, kind: str, frame: str, hand=(9, 9)) -> None:
    hx_, hy = hand
    atk = frame == "attack"
    if kind == "sword":
        f.p(hx_, hy, "steel_d")
        if atk:
            f.rect(hx_ + 1, hy - 1, 4, 1, "steel")
        else:
            f.rect(hx_ + 1, hy - 4, 1, 4, "steel")
    elif kind == "spear":
        if atk:
            f.rect(hx_, hy - 1, 6, 1, "wood"); f.p(hx_ + 6, hy - 1, "steel")
        else:
            f.rect(hx_ + 1, hy - 7, 1, 9, "wood"); f.p(hx_ + 1, hy - 8, "steel")
    elif kind == "bow":
        bx = hx_ + 1
        f.rect(bx, hy - 3, 1, 5, "wood"); f.p(bx - 1, hy - 4, "wood"); f.p(bx - 1, hy + 2, "wood")
        if atk:
            f.rect(bx + 1, hy - 1, 3, 1, "bone_d")
    elif kind == "mace":
        f.rect(hx_ + 1, hy - 3, 1, 4, "wood"); f.rect(hx_, hy - 5, 3, 2, "steel")
        if atk:
            f.rect(hx_ + 1, hy - 3, 1, 4, "wood")
    elif kind == "claws":
        if atk:
            f.rect(hx_ + 1, hy - 2, 2, 1, "zomb"); f.p(hx_ + 3, hy - 2, "bone")
        else:
            f.p(hx_ + 1, hy - 1, "zomb")


def shield(f: Frame, c: str, cd: str, frame: str, x: int = 9) -> None:
    sx = x + (1 if frame == "attack" else 0)
    f.rect(sx, 7, 2, 4, c); f.rect(sx, 10, 2, 1, cd)


# ---------- grid-drawn parts: one char = one palette key ----------

KEYS = {"B": "bone", "b": "bone_d", "k": "out", "g": "glow", "s": "steel", "S": "steel_d",
        "w": "wood", "W": "wood_d", "r": "rag", "h": "horse", "H": "horse_d", "y": "gold",
        "z": "zomb", "Z": "zomb_d", "p": "robe_d"}


def grid(f: Frame, rows: list[str], ox: int = 0, oy: int = 0) -> None:
    for y, line in enumerate(rows):
        for x, ch in enumerate(line):
            if ch in KEYS:
                f.p(ox + x, oy + y, KEYS[ch])


# skull with eye socket (teal pupil), nasal hole and teeth; thin neck; ribs with gaps; pelvis
SKEL_UPPER = [
    "......BBBB......",  # 2
    "......BBgB......",  # 3
    "......bBBk......",  # 4
    ".......BkB......",  # 5
    ".......b........",  # 6
    "......BBB.......",  # 7
    ".....bkbk.......",  # 8
    ".....bBBB.......",  # 9
    ".....bkbk.......",  # 10
    "......bbb.......",  # 11
]
SKEL_LEGS = {
    "walk0": ["......b.b.......", "......B.B.......", "......b.b.......", "......B.BB......"],
    "walk1": ["......b.b.......", ".....B...B......", ".....b...b......", "....BB...BB....."],
}


def skeleton_body(f: Frame, fr: str) -> None:
    grid(f, SKEL_UPPER, 0, 2)
    grid(f, SKEL_LEGS["walk1" if fr == "walk1" else "walk0"], 0, 12)


# ---------- units ----------

def skeleton_warrior(f: Frame, fr: str) -> None:
    skeleton_body(f, fr)
    if fr == "attack":
        grid(f, ["...........S....", ".........BBsssss", "...........S...."], 0, 7)
    else:
        # forearm forward, notched sword held up
        grid(f, ["...........s....", "...........s....", "...........s....", "...........s....",
                 ".........B.s....", "..........BS....", "..........SSS...", "...........w...."], 0, 3)


def skeleton_archer(f: Frame, fr: str) -> None:
    skeleton_body(f, fr)
    grid(f, ["......rrrr......", ".....r..........", ".....r.........."], 0, 1)  # ragged hood
    grid(f, ["..........w.....", "...........w....", "...........w....", ".........B.w....",
             "..........Bw....", "...........w....", "...........w....", "..........w....."], 0, 5)
    if fr == "attack":
        grid(f, ["..........bbbbB."], 0, 9)  # arrow on the string


def bone_horse(f: Frame, fr: str) -> None:
    grid(f, [
        "............BB..",   # 5 skull top
        "...........BBgB.",   # 6 eye
        "...........b.BBB",   # 7 long muzzle pointing forward
        "..........bb....",   # 8 neck leaning forward
        "..bBBBBBBBB.....",   # 9 spine and tail
        "...BkBkBkBb.....",   # 10 ribs
        "...bBBBBBBb.....",   # 11 belly
    ], 0, 5)
    if fr == "walk1":
        grid(f, ["...b.b..b.b.....", "..B...B.B...B...", "..b...b.b...b...", "..b...b.b...b..."], 0, 12)
    else:
        grid(f, ["...b.b..b.b.....", "...B.B..B.B.....", "...b.b..b.b.....", "...b.b..b.b....."], 0, 12)


def flesh_horse(f: Frame, fr: str) -> None:
    grid(f, [
        "............hH..",   # 5 ears/mane
        "...........hhhk.",   # 6 eye dark
        "...........H.hhh",   # 7 muzzle forward
        "..........HH....",   # 8 neck
        "..Hhhhhhhhh.....",   # 9 back, tail
        "...hhhhhhhh.....",   # 10
        "...HHHHHHHH.....",   # 11 belly
    ], 0, 5)
    if fr == "walk1":
        grid(f, ["...H.H..H.H.....", "..H...H.H...H...", "..H...H.H...H...", "..k...k.k...k..."], 0, 12)
    else:
        grid(f, ["...H.H..H.H.....", "...H.H..H.H.....", "...H.H..H.H.....", "...k.k..k.k....."], 0, 12)


def zombie(f: Frame, fr: str) -> None:
    legs(f, fr, "zomb", "zomb_d")
    f.rect(5, 7, 4, 4, "rag"); f.rect(5, 10, 4, 1, "zomb_d")
    f.rect(6, 3, 3, 3, "zomb"); f.p(6, 5, "zomb_d"); f.p(8, 4, "glow"); f.p(7, 6, "zomb_d")
    f.rect(9, 7, 2, 1, "zomb"); weapon(f, "claws", fr, (10, 8))


def bone_knight(f: Frame, fr: str) -> None:
    legs(f, fr, "steel_d", "out")
    f.rect(5, 6, 4, 5, "steel_d"); f.rect(6, 7, 2, 2, "bone")  # armour with ribs showing
    f.rect(6, 2, 3, 4, "steel_d"); f.p(8, 4, "glow"); f.p(7, 1, "bone_d"); f.p(6, 1, "bone_d")  # horned helm
    shield(f, "steel_d", "out", fr, 9); weapon(f, "sword", fr, (10, 9))


def bone_rider(f: Frame, fr: str) -> None:
    bone_horse(f, fr)
    # skeletal rider: skull, ribs, spear
    grid(f, ["......BBBB......", "......BBgB......", "......bBBk......", ".......BkB......",
             "......BBB.......", "......kbk.......", "......BBB......."], 0, 1)
    if fr == "attack":
        grid(f, [".........WWWWWWs"], 0, 6)
    else:
        grid(f, ["..........s.....", "..........W.....", "..........W.....", "..........W.....",
                 ".........BW.....", "..........W....."], 0, 0)


def ghost(f: Frame, fr: str) -> None:
    y0 = 1 if fr == "walk1" else 2
    f.rect(5, y0 + 2, 5, 8, "ghost"); f.rect(6, y0 + 1, 3, 1, "ghost")
    tail = y0 + 10
    for i, x in enumerate(range(5, 10)):
        if (i + (1 if fr == "walk1" else 0)) % 2 == 0:
            f.p(x, tail, "ghost_d")
    f.p(8, y0 + 4, "glow"); f.p(6, y0 + 4, "glow")
    if fr == "attack":
        f.rect(10, y0 + 5, 3, 1, "ghost")


def ghoul(f: Frame, fr: str) -> None:
    # PT-20: a hunched flesh-eater — the head low and thrust forward, long arms with bone claws
    grid(f, [
        "........zzz.....",   # 4 skull-like head
        ".......zzzgz....",   # 5 eye
        ".......Zzzzk....",   # 6 jaw open
        ".....zzzzZ......",   # 7 neck into a hunched back
        "....zzzzzzz.....",   # 8
        "....Zzzzz.zz....",   # 9 arm reaching down and forward
        ".....rrrZ..zB...",   # 10 rags, claws
        ".....ZzzZ.......",   # 11 hips
    ], 0, 4)
    if fr == "attack":
        grid(f, ["...........zzBB.", "............B..."], 0, 8)  # the claws lunge
    if fr == "walk1":
        grid(f, [".....z..z.......", ".....z...z......", "....Z.....z.....", "...zz.....zz...."], 0, 12)
    else:
        grid(f, [".....z..z.......", "....z...Z.......", "....Z...z.......", "...zz...zz......"], 0, 12)


def banshee(f: Frame, fr: str) -> None:
    # PT-20: a pale wailing woman — long hair streaming back, an open mouth, a trailing shroud
    y0 = 1 if fr == "walk1" else 2
    f.rect(5, y0, 4, 1, "cream"); f.rect(4, y0 + 1, 2, 7, "cream"); f.p(3, y0 + 3, "cream_d")  # hair
    f.rect(6, y0 + 1, 3, 3, "ghost"); f.p(8, y0 + 2, "glow"); f.p(8, y0 + 3, "out")  # face, wail
    f.rect(6, y0 + 4, 4, 4, "ghost"); f.rect(5, y0 + 8, 6, 3, "ghost")  # shroud
    for i, x in enumerate(range(5, 11)):
        if (i + (1 if fr == "walk1" else 0)) % 2 == 0:
            f.p(x, y0 + 11, "ghost_d")
    if fr == "attack":
        f.rect(10, y0 + 1, 1, 3, "ghost")  # arms up, the wail goes out in rings
        f.p(12, y0 + 2, "ghost_d"); f.p(13, y0 + 1, "ghost_d"); f.p(13, y0 + 3, "ghost_d")
    else:
        f.rect(10, y0 + 5, 1, 2, "ghost")


def abomination(f: Frame, fr: str) -> None:
    # PT-20: a stitched hulk filling the frame — a small head on a huge body, a cleaver, bones out
    step = 1 if fr == "walk1" else 0
    f.rect(5, 12, 2, 4, "zomb_d"); f.rect(9 + step, 12, 2, 4, "zomb_d")  # thick legs
    f.rect(4, 5, 8, 7, "zomb"); f.rect(3, 6, 1, 5, "zomb_d"); f.rect(5, 11, 6, 1, "zomb_d")  # body
    f.rect(6, 6, 1, 4, "out"); f.p(5, 7, "out"); f.p(7, 7, "out"); f.p(5, 9, "out"); f.p(7, 9, "out")
    f.p(9, 9, "red_d"); f.p(10, 9, "red"); f.p(10, 8, "red_d")  # a wound
    f.p(5, 4, "bone"); f.p(7, 4, "bone"); f.p(4, 4, "bone_d")  # bone spikes on the back
    f.rect(8, 2, 3, 3, "zomb"); f.p(10, 3, "glow"); f.p(8, 4, "zomb_d")  # the small head
    f.rect(12, 6, 1, 4, "zomb")  # the arm
    if fr == "attack":
        f.rect(13, 8, 3, 2, "steel"); f.p(15, 10, "steel_d")  # the cleaver swung forward
    else:
        f.rect(12, 2, 2, 4, "steel"); f.p(13, 5, "steel_d")  # raised


def bone_mage(f: Frame, fr: str) -> None:
    # PT-20: a skeleton in a dark robe with a skull-topped staff and teal grave fire
    skeleton_body(f, fr)
    f.rect(5, 7, 4, 5, "robe_d"); f.rect(5, 11, 4, 1, "robe"); f.p(6, 8, "bone")  # robe
    grid(f, ["......pppp......", ".....p..........", ".....p.........."], 0, 1)  # hood
    sx = 11
    f.rect(sx, 4, 1, 11, "wood"); f.rect(sx - 1, 2, 3, 2, "bone"); f.p(sx, 2, "glow")
    f.rect(9, 8, 2, 1, "bone")  # the hand on the staff
    if fr == "attack":
        f.rect(13, 4, 2, 2, "glow"); f.p(12, 5, "glow"); f.p(15, 4, "glow")  # the fire flies


def necromancer(f: Frame, fr: str) -> None:
    sway = 1 if fr == "walk1" else 0
    # robe flares out towards the hem: narrow shoulders, wide skirt
    f.rect(6, 6, 4, 3, "robe"); f.rect(5, 9, 5, 3, "robe"); f.rect(4, 12, 7, 3, "robe_d")
    f.rect(5, 12, 4, 2, "robe"); f.p(3 + sway, 14, "robe_d"); f.p(10 - sway, 14, "robe_d")
    f.rect(5, 2, 4, 4, "robe"); f.rect(6, 3, 3, 3, "robe_d"); f.p(4, 3, "robe")  # pointed hood
    f.p(8, 4, "glow"); f.p(7, 4, "glow")
    f.rect(6, 9, 3, 1, "bone_d"); f.p(7, 10, "bone")  # belt of bones with a skull buckle
    sx = 11 if fr != "attack" else 12
    f.rect(sx, 3, 1, 12, "wood"); f.p(sx, 1, "glow"); f.p(sx - 1, 2, "glow"); f.p(sx + 1, 2, "glow"); f.p(sx, 2, "glow")
    f.rect(10, 8, 1, 1, "bone")


def militia(f: Frame, fr: str) -> None:
    legs(f, fr, "wood", "wood_d"); torso(f, "red", "red_d"); human_head(f, "wood_d")
    arm_back(f, "red_d"); f.rect(9, 7, 1, 2, "skin"); weapon(f, "spear", fr)


def archer(f: Frame, fr: str) -> None:
    legs(f, fr, "wood", "wood_d"); torso(f, "ochre", "ochre_d"); human_head(f, "ochre_d")
    f.rect(5, 2, 3, 1, "ochre_d")  # hat
    arm_back(f, "ochre_d"); f.rect(9, 8, 1, 1, "skin"); weapon(f, "bow", fr)


def footman(f: Frame, fr: str) -> None:
    legs(f, fr, "steel_d", "wood_d"); torso(f, "red", "red_d"); f.rect(6, 7, 3, 1, "steel")
    helmet(f); shield(f, "red", "red_d", fr, 9); weapon(f, "sword", fr, (10, 9))


def crossbowman(f: Frame, fr: str) -> None:  # PT-31 (#144): blue coat, kettle hat, a crossbow held level
    legs(f, fr, "wood", "wood_d"); torso(f, "blue", "blue_d"); human_head(f, "wood_d")
    f.rect(5, 2, 5, 1, "steel"); f.rect(6, 1, 3, 1, "steel_d")  # a kettle hat, wide brim
    arm_back(f, "blue_d"); f.rect(9, 8, 1, 1, "skin")
    f.rect(8, 9, 5, 1, "wood"); f.rect(13, 7, 1, 5, "steel_d")  # the stock and the steel bow
    if fr == "attack":
        f.rect(14, 9, 2, 1, "bone")  # the bolt flies
    else:
        f.rect(10, 8, 3, 1, "bone_d")  # loaded


def halberdier(f: Frame, fr: str) -> None:  # PT-31 (#144): red and gold stripes, a morion, a halberd
    legs(f, fr, "steel_d", "wood_d"); torso(f, "red", "red_d"); f.rect(7, 7, 1, 3, "gold")
    helmet(f); f.rect(5, 2, 5, 1, "steel_d"); f.p(7, 1, "steel")  # a morion: brim and comb
    arm_back(f, "red_d"); f.rect(9, 8, 1, 1, "skin")
    if fr == "attack":  # swung forward: the shaft level, the blade over the front
        f.rect(7, 8, 7, 1, "wood"); f.rect(13, 5, 2, 3, "steel"); f.p(15, 8, "steel"); f.p(12, 9, "steel_d")
    else:  # upright: the shaft above the head, the axe blade, the spike, the hook
        f.rect(10, 1, 1, 14, "wood"); f.rect(11, 2, 2, 3, "steel"); f.p(11, 5, "steel_d")
        f.p(10, 0, "steel"); f.p(9, 3, "steel_d")


def knight(f: Frame, fr: str) -> None:
    legs(f, fr, "steel", "steel_d")
    f.rect(5, 6, 4, 5, "steel"); f.rect(6, 7, 2, 3, "red"); f.rect(5, 10, 4, 1, "steel_d")
    f.rect(6, 2, 3, 4, "steel"); f.p(8, 4, "out"); f.p(7, 1, "red")  # great helm + plume
    shield(f, "steel", "steel_d", fr, 9); weapon(f, "sword", fr, (11, 9))


def horseman(f: Frame, fr: str) -> None:
    flesh_horse(f, fr)
    f.rect(6, 5, 3, 4, "red"); f.rect(6, 8, 3, 1, "red_d"); helmet(f, top=2)
    if fr == "attack":
        grid(f, [".........WWWWWWs"], 0, 6)
    else:
        grid(f, ["..........s.....", "..........W.....", "..........W.....", "..........W.....",
                 "..........W.....", "..........W....."], 0, 1)


def priest(f: Frame, fr: str) -> None:
    sway = 1 if fr == "walk1" else 0
    # shorter, hooded robe with a gold sash; a small halo ring, not a bar
    f.rect(6, 7, 3, 3, "cream"); f.rect(5, 10, 5, 3, "cream"); f.rect(5, 13, 5, 2, "cream_d")
    f.p(4 + sway, 14, "cream_d"); f.rect(6, 9, 3, 1, "gold")
    f.rect(6, 4, 3, 3, "skin"); f.p(8, 5, "out"); f.rect(6, 4, 3, 1, "cream_d"); f.p(6, 5, "cream_d")
    f.p(6, 2, "gold"); f.p(8, 2, "gold"); f.p(7, 1, "gold")  # halo ring
    sx = 10 if fr != "attack" else 11
    f.rect(sx, 5, 1, 10, "wood"); f.p(sx, 4, "gold"); f.p(sx - 1, 5, "gold"); f.p(sx + 1, 5, "gold")


def king(f: Frame, fr: str) -> None:
    sway = 1 if fr == "walk1" else 0
    # a wide crimson mantle with an ermine edge, a white beard, a gold crown with a red stone
    f.rect(5, 7, 5, 3, "royal"); f.rect(4, 10, 7, 3, "royal"); f.rect(4, 13, 7, 2, "royal_d")
    f.rect(9, 7, 1, 8, "ermine"); f.rect(4, 14, 7, 1, "ermine"); f.p(3 + sway, 14, "royal_d")
    f.rect(6, 3, 3, 3, "skin"); f.p(8, 4, "out"); f.rect(6, 5, 3, 2, "ermine"); f.p(5, 4, "ermine")
    f.rect(6, 2, 3, 1, "gold"); f.p(6, 1, "gold"); f.p(8, 1, "gold"); f.p(7, 1, "red")
    sx = 11 if fr != "attack" else 12
    f.rect(sx, 5, 1, 9, "gold"); f.rect(sx - 1, 3, 3, 2, "gold"); f.p(sx, 3, "red")  # sceptre


# ---------- PT-22 (#89): the elites' generals — gold on every one, each with his own colours

def gen_paladin(f: Frame, fr: str) -> None:
    # white tabard with a gold cross over steel, a white cape, a crested helm, a kite shield
    f.rect(3, 6, 2, 8, "ermine")  # the cape behind
    legs(f, fr, "steel", "steel_d")
    f.rect(5, 6, 4, 5, "steel"); f.rect(6, 6, 2, 4, "ermine"); f.rect(6, 7, 2, 1, "gold"); f.rect(6, 6, 1, 3, "gold")
    f.rect(6, 2, 3, 4, "steel"); f.p(8, 4, "out"); f.rect(6, 1, 3, 1, "gold")
    shield(f, "ermine", "gold", fr, 9); weapon(f, "sword", fr, (11, 9))


def gen_inquisitor(f: Frame, fr: str) -> None:
    # a red robe with gold trim, a tall pointed hat, a burning book held up
    sway = 1 if fr == "walk1" else 0
    f.rect(5, 7, 4, 3, "red"); f.rect(4, 10, 6, 4, "red"); f.rect(4, 14, 6, 1, "gold")
    f.p(3 + sway, 13, "red_d"); f.rect(6, 7, 1, 7, "gold")
    f.rect(6, 4, 3, 3, "skin"); f.p(8, 5, "out")
    f.rect(6, 1, 3, 3, "red"); f.p(7, 0, "red"); f.rect(6, 3, 3, 1, "gold")  # the hat
    bx = 10 if fr != "attack" else 11
    f.rect(bx, 6, 3, 2, "cream"); f.p(bx + 1, 5, "warm"); f.p(bx, 4, "warm"); f.p(bx + 2, 4, "gold")


def gen_captain(f: Frame, fr: str) -> None:
    # on a horse: a purple cloak, a steel helm with a gold plume, a lance with a pennant
    flesh_horse(f, fr)
    f.rect(5, 5, 4, 4, "royal"); f.rect(6, 8, 3, 1, "royal_d"); f.rect(6, 5, 1, 3, "gold")
    helmet(f, top=2); f.p(6, 1, "gold"); f.p(5, 0, "gold")
    if fr == "attack":
        grid(f, [".........WWWWWWs"], 0, 6); f.p(13, 5, "gold")
    else:
        grid(f, ["..........s.....", "..........W.....", "..........W.....", "..........W.....",
                 "..........W.....", "..........W....."], 0, 0)
        f.p(11, 1, "gold"); f.p(12, 1, "gold"); f.p(11, 2, "gold")


def gen_archer(f: Frame, fr: str) -> None:
    # a cream hood and cloak with a gold brooch, an ochre tunic, a long bow taller than her
    legs(f, fr, "wood", "wood_d"); torso(f, "ochre", "ochre_d")
    f.rect(4, 6, 2, 6, "cream"); f.rect(5, 2, 4, 2, "cream"); f.p(5, 4, "cream")
    f.rect(6, 4, 3, 2, "skin"); f.p(8, 4, "out"); f.p(7, 7, "gold")
    bx = 11
    f.rect(bx, 2, 1, 12, "wood"); f.p(bx - 1, 1, "wood"); f.p(bx - 1, 14, "wood")
    if fr == "attack":
        f.rect(bx + 1, 7, 4, 1, "bone_d"); f.p(bx + 4, 7, "gold")
    f.rect(9, 8, 1, 1, "skin")


def gen_baron(f: Frame, fr: str) -> None:
    # steel plate under a purple mantle, a gold chain, a big two-handed sword
    f.rect(3, 6, 3, 8, "royal")
    legs(f, fr, "steel", "steel_d")
    f.rect(5, 6, 4, 5, "steel_d"); f.rect(5, 7, 4, 1, "gold"); f.rect(6, 10, 3, 1, "steel")
    f.rect(6, 3, 3, 3, "skin"); f.p(8, 4, "out"); f.rect(6, 2, 3, 1, "wood_d"); f.rect(6, 5, 3, 1, "wood_d")
    if fr == "attack":
        f.rect(9, 7, 6, 1, "steel"); f.rect(9, 6, 1, 3, "gold")
    else:
        f.rect(10, 1, 1, 8, "steel"); f.rect(9, 8, 3, 1, "gold"); f.p(10, 9, "wood")


def gen_sister(f: Frame, fr: str) -> None:
    # a white habit with a red cross, a gold staff topped with a sun
    sway = 1 if fr == "walk1" else 0
    f.rect(5, 6, 4, 4, "ermine"); f.rect(4, 10, 6, 5, "ermine"); f.p(3 + sway, 14, "cream_d")
    f.rect(6, 7, 1, 3, "red"); f.rect(5, 8, 3, 1, "red")
    f.rect(5, 2, 4, 4, "cream_d"); f.rect(6, 3, 3, 3, "skin"); f.p(8, 4, "out")
    sx = 10 if fr != "attack" else 11
    f.rect(sx, 4, 1, 11, "gold"); f.rect(sx - 1, 2, 3, 2, "gold"); f.p(sx, 1, "warm")


def clerk(f: Frame, fr: str) -> None:
    # the chancellery clerk (cutscenes only): grey coat, bald head, round spectacles, a quill
    legs(f, fr, "steel_d", "out")
    f.rect(5, 7, 4, 4, "steel_d"); f.rect(6, 7, 2, 1, "cream"); f.rect(5, 10, 4, 1, "out")
    f.rect(6, 3, 3, 3, "skin"); f.p(6, 5, "skin_d"); f.p(8, 4, "bone"); f.p(7, 4, "bone"); f.p(6, 3, "skin_d")
    qx = 10 if fr != "attack" else 11
    f.rect(qx, 5, 1, 4, "cream"); f.p(qx, 4, "bone"); f.rect(9, 8, 1, 1, "skin")


UNDEAD = ["necromancer", "skeleton_warrior", "skeleton_archer", "zombie", "bone_rider", "bone_knight", "ghost",
          "ghoul", "banshee", "abomination", "bone_mage"]
HUMANS = ["militia", "archer", "crossbowman", "footman", "halberdier", "horseman", "knight", "priest", "king", "clerk",
          "gen_paladin", "gen_inquisitor", "gen_captain", "gen_archer", "gen_baron", "gen_sister"]
DRAW = {n: globals()[n] for n in UNDEAD + HUMANS}


def dead_frame(name: str) -> Frame:
    f = Frame()
    if name in UNDEAD:
        # scattered bone pile
        f.rect(4, 13, 3, 1, "bone_d"); f.rect(8, 12, 4, 1, "bone"); f.rect(6, 14, 4, 1, "bone")
        f.rect(11, 13, 2, 2, "bone"); f.p(12, 13, "bone_d")
        return f
    body = {"militia": "red", "archer": "ochre", "footman": "red", "horseman": "red",
            "crossbowman": "blue", "halberdier": "red",
            "knight": "steel", "priest": "cream", "king": "royal", "clerk": "steel_d",
            "gen_paladin": "ermine", "gen_inquisitor": "red", "gen_captain": "royal",
            "gen_archer": "cream", "gen_baron": "royal", "gen_sister": "ermine"}[name]
    if name in ["horseman", "gen_captain"]:
        f.rect(2, 12, 8, 2, "horse"); f.rect(10, 12, 3, 2, "horse_d")
    f.rect(4, 13, 6, 2, body); f.rect(10, 13, 2, 2, "skin")  # lying figure, head to the right
    f.rect(3, 14, 1, 1, "wood_d")
    return f


# PT-23 (#95): a bought upgrade shows on the unit — tier 1 a bone pauldron on the shoulder,
# tier 2 gold and red marks on the top and the front, tier 3 a teal glow round the outline.
TIERED = [n for n in UNDEAD if n != "necromancer"]


def tier_frame(base: Frame, tier: int) -> Frame:
    f = Frame()
    f.img = base.img.copy()
    px = f.img.load()
    solid = [(x, y) for y in range(F) for x in range(F) if px[x, y][3] > 100 and px[x, y] != C["out"]]
    if not solid:
        return f
    top = min(y for _, y in solid)
    left = min(x for x, y in solid if y <= top + 6)
    front = max(x for x, y in solid if top + 4 <= y <= top + 9) if any(top + 4 <= y <= top + 9 for _, y in solid) else left
    if tier >= 1:  # a pauldron of bone on the back shoulder
        for dx, dy in ((0, 0), (1, 0), (0, 1)):
            x, y = left - 1 + dx, top + 5 + dy
            if 0 <= x < F and 0 <= y < F:
                px[x, y] = C["bone"]
        if 0 <= left - 1 < F:
            px[left - 1, top + 4] = C["bone_d"]
    if tier >= 2:  # gold on the crown, a red war mark on the chest, a gleam at the front
        for x, y in solid:
            if y == top:
                px[x, y] = C["gold"]
        mid = sorted(x for x, y in solid if y == top + 6)
        if mid:
            px[mid[len(mid) // 2], top + 6] = C["red"]
        if 0 <= front < F:
            px[front, top + 5] = C["gold"]
    if tier >= 3:  # a teal glow round the outer edge only (the inner dark lines stay)
        edge = []
        for y in range(F):
            for x in range(F):
                if px[x, y] != C["out"]:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if not (0 <= nx < F and 0 <= ny < F) or px[nx, ny][3] == 0:
                        edge.append((x, y))
                        break
        for x, y in edge:
            px[x, y] = (42, 156, 138, 255)
    return f


# PT-30 (#135): «among the enemies a little different models of one type» — each common human
# type in two more looks. PT-31 (#143): «too varied — you can't tell the type» — the type's own
# colours stay; only hair, hats, beards, plumes, a horse's coat and a shield's band change.
def recolor(f: Frame, mapping: dict, x0: int = 0, y0: int = 0, x1: int = F, y1: int = F) -> None:
    px = f.img.load()
    for y in range(y0, y1):
        for x in range(x0, x1):
            for a, b in mapping.items():
                if px[x, y] == C[a]:
                    px[x, y] = C[b]
                    break


def hair(f: Frame, c: str, top: int = 3) -> None:
    f.rect(6, top, 3, 1, c); f.p(6, top + 1, c)


def look_militia(f: Frame, fr: str, v: int) -> None:  # the red smock stays (PT-31)
    if v == 1:  # fair hair, a straw hat
        hair(f, "blond"); f.rect(5, 2, 5, 1, "ochre"); f.rect(6, 1, 3, 1, "ochre")
    else:  # black hair and a beard
        hair(f, "black"); f.rect(7, 5, 2, 1, "black"); f.p(7, 6, "black")


def look_archer(f: Frame, fr: str, v: int) -> None:  # the ochre jerkin and hat stay
    if v == 1:  # black hair, a darker hood down the back
        hair(f, "black"); f.rect(5, 3, 1, 3, "ochre_d")
    else:  # fair hair, a white feather in the hat
        hair(f, "blond"); f.p(4, 1, "ermine"); f.p(3, 0, "ermine")


def look_footman(f: Frame, fr: str, v: int) -> None:  # red tunic and shield stay
    sx = 9 + (1 if fr == "attack" else 0)
    if v == 1:  # a cream band across the shield
        f.rect(sx, 8, 2, 1, "cream")
    else:  # a red crest on the helmet
        f.p(7, 2, "red"); f.p(6, 2, "red_d")


def look_horseman(f: Frame, fr: str, v: int) -> None:  # the red rider stays, the horse changes
    if v == 1:
        recolor(f, {"horse": "dun", "horse_d": "dun_d"})
    else:
        recolor(f, {"horse": "grey", "horse_d": "grey_d"})


def look_knight(f: Frame, fr: str, v: int) -> None:  # the red tabard stays, the plume changes
    if v == 1:
        f.p(7, 1, "gold"); f.p(7, 0, "gold")
    else:
        f.p(7, 1, "ermine"); f.p(8, 0, "ermine")


def look_priest(f: Frame, fr: str, v: int) -> None:  # the cream robe stays
    if v == 1:  # a white beard
        f.rect(7, 6, 2, 1, "ermine"); f.p(8, 7, "ermine")
    else:  # a darker hood
        f.rect(6, 4, 3, 1, "cream_d"); f.p(5, 5, "cream_d")


def look_crossbowman(f: Frame, fr: str, v: int) -> None:  # the blue coat and the hat stay
    if v == 1:  # fair hair and a beard
        hair(f, "blond"); f.rect(7, 5, 2, 1, "blond")
    else:  # black hair, a red band round the hat
        hair(f, "black"); f.rect(6, 2, 3, 1, "red")


def look_halberdier(f: Frame, fr: str, v: int) -> None:  # the stripes and the morion stay
    if v == 1:  # a white plume
        f.p(6, 1, "ermine"); f.p(5, 0, "ermine")
    else:  # a gold stripe more on the legs
        f.p(6, 12, "gold"); f.p(8, 12, "gold")


LOOKS = {"militia": look_militia, "archer": look_archer, "footman": look_footman,
         "crossbowman": look_crossbowman, "halberdier": look_halberdier,
         "horseman": look_horseman, "knight": look_knight, "priest": look_priest}


def build() -> None:
    names = UNDEAD + HUMANS + [f"{n}@{t}" for n in TIERED for t in (1, 2, 3)]
    names += [f"{n}~{v}" for n in LOOKS for v in (1, 2)]
    atlas = Image.new("RGBA", (F * len(COLS), F * len(names)), (0, 0, 0, 0))
    for row, name in enumerate(names):
        base_name, tier = (name.split("@")[0], int(name.split("@")[1])) if "@" in name else (name, 0)
        base_name, look = (base_name.split("~")[0], int(base_name.split("~")[1])) if "~" in base_name else (base_name, 0)
        for col, fr in enumerate(COLS):
            f = dead_frame(base_name) if fr == "dead" else Frame()
            if fr != "dead":
                DRAW[base_name](f, fr)
                if look:
                    LOOKS[base_name](f, fr, look)
            f.outline()
            if tier and fr != "dead":
                f = tier_frame(f, tier)
            img = f.img if base_name in UNDEAD else f.img.transpose(Image.FLIP_LEFT_RIGHT)
            atlas.paste(img, (col * F, row * F))
    out = ROOT / "assets" / "sprites"
    out.mkdir(parents=True, exist_ok=True)
    atlas.save(out / "units.png")
    meta = {"frame": [F, F], "columns": COLS, "rows": {n: i for i, n in enumerate(names)},
            "undead": UNDEAD, "humans": HUMANS}
    (out / "units.json").write_text(json.dumps(meta, ensure_ascii=False, indent=1), encoding="utf-8")
    prev_dir = ROOT / ".studioigor" / "captures" / "sprites"
    prev_dir.mkdir(parents=True, exist_ok=True)
    bg = Image.new("RGBA", atlas.size, hx("4e515a"))
    bg.alpha_composite(atlas)
    bg.resize((atlas.width * 6, atlas.height * 6), Image.NEAREST).save(prev_dir / "units_x6.png")
    print(f"units.png {atlas.size}, {len(names)} units x {len(COLS)} frames -> {out}")


if __name__ == "__main__":
    build()
