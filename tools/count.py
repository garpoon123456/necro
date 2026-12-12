"""Scope counts for SCOPE.md: python tools/count.py <json> <key.path> [filter] -> entries (0 if no file yet).

Filters for units.json: undead (side 0 but the necromancer), humans (side 1 but generals and
the king), generals (gen_*), bosses (king).
"""

import json
import os
import sys

path, key = sys.argv[1], sys.argv[2]
flt = sys.argv[3] if len(sys.argv) > 3 else ""
if not os.path.exists(path):
    print(0)
    sys.exit()
data = json.load(open(path, encoding="utf-8"))
for k in filter(None, key.split(".")):
    data = data[k]
items = list(data.items()) if isinstance(data, dict) else list(enumerate(data))
items = [(k, v) for k, v in items if not str(k).startswith("_")]
KEEP = {
    "undead": lambda k, v: v.get("side") == 0 and k != "necromancer",
    "humans": lambda k, v: v.get("side") == 1 and not k.startswith("gen_") and k != "king",
    "generals": lambda k, v: k.startswith("gen_"),
    "bosses": lambda k, v: k == "king",
}
if flt:
    items = [(k, v) for k, v in items if KEEP[flt](k, v)]
print(len(items))
