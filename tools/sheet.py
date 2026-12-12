"""Contact sheet with labels (decision #75): many frames in one picture for the agent to look at.

  python tools/sheet.py <dir> [--from N] [--to M] [--cols 4] [--tile 480] [--every S] [--start S]
  python tools/sheet.py --last          the newest playtest folder: its F8 marks, labelled with the time

<dir> is a CAPTURE --out folder (frame_*.png; --every/--start as given to the capture put the game
time on every frame) or a playtest folder (mark_*.png; the time comes from its journal.txt).
Writes <dir>/sheet_labeled.png (or --out) and prints its path.
"""

import argparse
import os
import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

PLAYTEST = Path(os.environ.get("APPDATA", "")) / "Godot" / "app_userdata" / "Некромант" / "playtest"


def newest_playtest() -> Path:
    runs = sorted(p for p in PLAYTEST.glob("*") if p.is_dir())
    if not runs:
        sys.exit(f"no playtest folders in {PLAYTEST}")
    return runs[-1]


def mark_times(folder: Path) -> dict:
    """mark_01.png → "12:34" from the journal's "12:34  F8 mark_01.png" lines."""
    times = {}
    journal = folder / "journal.txt"
    if journal.exists():
        for line in journal.read_text(encoding="utf-8").splitlines():
            m = re.match(r"(\d+:\d+)\s+F8 (\S+)", line)
            if m:
                times[m.group(2)] = m.group(1)
    return times


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("dir", nargs="?")
    ap.add_argument("--last", action="store_true")
    ap.add_argument("--from", dest="first", type=int, default=0)
    ap.add_argument("--to", dest="last_n", type=int, default=10**6)
    ap.add_argument("--cols", type=int, default=4)
    ap.add_argument("--tile", type=int, default=480, help="tile width, px")
    ap.add_argument("--every", type=float, default=0.0)
    ap.add_argument("--start", type=float, default=0.0)
    ap.add_argument("--out")
    a = ap.parse_args()
    folder = newest_playtest() if a.last or not a.dir else Path(a.dir)
    frames = sorted(folder.glob("frame_*.png")) or sorted(folder.glob("mark_*.png"))
    frames = [f for f in frames if a.first <= int(re.sub(r"\D", "", f.stem) or 0) <= a.last_n]
    if not frames:
        sys.exit(f"no frame_*.png or mark_*.png in {folder}")
    times = mark_times(folder)
    first = Image.open(frames[0])
    tw = a.tile
    th = round(first.height * tw / first.width)
    cols = min(a.cols, len(frames))
    rows = -(-len(frames) // cols)
    sheet = Image.new("RGB", (cols * tw, rows * th), (16, 16, 18))
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default(size=max(12, tw // 30))
    for i, f in enumerate(frames):
        x, y = (i % cols) * tw, (i // cols) * th
        sheet.paste(Image.open(f).convert("RGB").resize((tw, th), Image.NEAREST), (x, y))
        n = int(re.sub(r"\D", "", f.stem) or 0)
        label = f.stem
        if f.name in times:
            label += "  " + times[f.name]
        elif a.every > 0:
            label += f"  t={a.start + n * a.every:.1f}s"
        box = draw.textbbox((x + 4, y + 3), label, font=font)
        draw.rectangle((box[0] - 3, box[1] - 2, box[2] + 3, box[3] + 2), fill=(0, 0, 0))
        draw.text((x + 4, y + 3), label, font=font, fill=(79, 240, 208))
    out = Path(a.out) if a.out else folder / "sheet_labeled.png"
    sheet.save(out)
    print(out)


if __name__ == "__main__":
    main()
