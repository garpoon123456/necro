"""Balance stand (decision #75): the measuring bot over several seeds at once, a table at the end.

  python tools/balance.py act [--seeds 7,21,42,5,99] [--jobs N] [--tag NAME] [-- gym args]
      the whole act (act_gym) with the bot; gym args default to --route=grow:4 --elite --pick=learn
      (e.g. -- --formation=wedge --tune=lightning_damage=40)
  python tools/balance.py formations [--army B] [--lands meadow,forest,hills,ford] [--seeds 3,8,13]
      one battle (abilities_gym) per formation × land × seed: the undead's mean losses, wins

Raw outputs: build/balance/<tag>/. The same seeds give the same runs: compare a change against them.
Godot: $GODOT, else `godot` on PATH, else the winget package. A run over its time is killed (tree).
"""

import argparse
import os
import re
import shutil
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FORMATIONS = ["wall", "wedge", "envelop", "square"]
## formations --vs: the humans of a kingdom company at about army A's worth (PT-20 #83: the scouts'
## advice must be the best formation against each)
VS = {
    "levy": "militia:255,archer:30,footman:15",
    "archers": "archer:105,footman:38,militia:52",
    "riders": "horseman:52,knight:12,archer:38",
    "order": "knight:39,footman:45,militia:30",
    "garrison": "militia:105,archer:52,footman:33,horseman:15",
}


def godot() -> str:
    for c in [os.environ.get("GODOT"), shutil.which("godot")]:
        if c:
            return c
    pk = Path(os.environ.get("LOCALAPPDATA", "")) / "Microsoft" / "WinGet" / "Packages"
    for c in pk.glob("GodotEngine.GodotEngine*/godot.cmd"):
        return str(c)
    sys.exit("Godot not found: set GODOT")


def run(args: list, out: Path, limit: float) -> str:
    """One headless run of a gym; its output is kept in `out`."""
    cmd = [godot(), "--headless", "--path", str(ROOT), "--fixed-fps", "60"] + args
    t0 = time.time()
    with open(out, "w", encoding="utf-8", errors="replace") as f:
        p = subprocess.Popen(cmd, stdout=f, stderr=subprocess.STDOUT, cwd=ROOT)
        try:
            p.wait(timeout=limit)
        except subprocess.TimeoutExpired:
            if os.name == "nt":  # godot is a .cmd: the real engine is a grandchild
                subprocess.run(["taskkill", "/T", "/F", "/PID", str(p.pid)], capture_output=True)
            else:
                p.kill()
            f.write(f"\nTIMEOUT after {limit:.0f}s\n")
    text = out.read_text(encoding="utf-8", errors="replace")
    return text + f"\nwall {time.time() - t0:.0f}s\n"


def act_row(seed: int, text: str) -> dict:
    r = {"seed": seed, "result": "?", "turn": "", "level": "", "army": "", "souls": "", "gold": ""}
    m = re.search(r"act won on turn (\d+): army (\d+) / (\d+), souls (\d+)", text)
    if m:
        r.update(result="WON", turn=m[1], army=f"{m[2]}/{m[3]}", souls=m[4])
    else:
        m = re.search(r"lost on turn (\d+)", text)
        r.update(result="lost", turn=m[1] if m else "?")
        if "TIMEOUT" in text:
            r["result"] = "timeout"
    rewards = re.findall(r"reward: gold \+\d+ → (\d+), (?:level|wins) (\d+)", text)  # PT-30: wins
    if rewards:
        r["gold"], r["level"] = rewards[-1]
    times = [float(t) for t in re.findall(r"^battle end ([\d.]+)s", text, re.M)]
    r["battles"] = len(times)
    r["avg_s"] = f"{sum(times) / len(times):.0f}" if times else ""
    r["lost"] = sum(int(x) for x in re.findall(r"^battle end .*undead lost (\d+)", text, re.M))
    cap = text.split("capital «", 1)
    r["capital"] = ""
    if len(cap) > 1:
        d = re.search(r"», (\d+) defenders", cap[1])
        b = re.search(r"battle end ([\d.]+)s winner (\S+); undead lost (\d+)", cap[1])
        if d and b:
            r["capital"] = f"{d[1]} def, lost {b[3]}, {float(b[1]):.0f}s"
    r["picks"] = ",".join(f"{w}:{i}" for w, i in re.findall(r"(\w+) pick: \w+ (\w+)", text))
    r["errors"] = len(re.findall(r"SCRIPT ERROR|Parse Error", text))
    return r


def cmd_act(a, extra: list) -> None:
    seeds = [int(s) for s in a.seeds.split(",")]
    extra = extra or ["--route=grow:4", "--elite", "--pick=learn"]
    out = ROOT / "build" / "balance" / a.tag
    out.mkdir(parents=True, exist_ok=True)
    base = ["res://scenes/gyms/act_gym.tscn", "--", "--autostart", "--autobolt", "--autospell"]
    base += ["--autorun", "--report"]

    def one(s: int) -> dict:
        return act_row(s, run(base + ["--seed", str(s)] + extra, out / f"seed_{s}.txt", a.limit))

    with ThreadPoolExecutor(a.jobs) as ex:
        rows = list(ex.map(one, seeds))
    print(f"act · {' '.join(extra)} · raw: {out}")
    print("| seed | result | turn | wins | army | souls | gold | battles | avg s | lost | capital | err |")
    print("|---|---|---|---|---|---|---|---|---|---|---|---|")
    for r in rows:
        print(
            f"| {r['seed']} | {r['result']} | {r['turn']} | {r['level']} | {r['army']} | {r['souls']}"
            f" | {r['gold']} | {r['battles']} | {r['avg_s']} | {r['lost']} | {r['capital']}"
            f" | {r['errors']} |"
        )
    won = sum(r["result"] == "WON" for r in rows)
    print(f"won {won}/{len(rows)}")
    for r in rows:
        print(f"  {r['seed']} picks: {r['picks']}")


def cmd_formations(a, extra: list) -> None:
    seeds = [int(s) for s in a.seeds.split(",")]
    lands = a.vs.split(",") if a.vs else a.lands.split(",")
    out = ROOT / "build" / "balance" / a.tag
    out.mkdir(parents=True, exist_ok=True)
    jobs = [(land, f, s) for land in lands for f in FORMATIONS for s in seeds]

    def one(job) -> tuple:
        land, f, s = job
        args = ["res://scenes/gyms/abilities_gym.tscn", "--", "--autostart", "--autobolt", "--report"]
        where = [f"--humans={VS[land]}"] if a.vs else [f"--land={land}"]
        args += [f"--army={a.army}", f"--formation={f}", "--seed", str(s)] + where + extra
        text = run(args, out / f"{land}_{f}_{s}.txt", a.limit)
        m = re.search(r"winner (\S+); undead lost (\d+)", text)
        return job, (m[1].startswith("нежить"), int(m[2])) if m else None

    with ThreadPoolExecutor(a.jobs) as ex:
        res = dict(ex.map(one, jobs))
    print(f"formations · army {a.army} · seeds {a.seeds} · undead's mean losses (wins) · raw: {out}")
    print(f"| {'humans' if a.vs else 'land'} | " + " | ".join(FORMATIONS) + " |")
    print("|---|" + "---|" * len(FORMATIONS))
    for land in lands:
        cells = []
        for f in FORMATIONS:
            got = [res[(land, f, s)] for s in seeds if res[(land, f, s)]]
            if not got:
                cells.append("—")
                continue
            lost = sum(g[1] for g in got) / len(got)
            cells.append(f"{lost:.0f} ({sum(g[0] for g in got)}/{len(got)})")
        print(f"| {land} | " + " | ".join(cells) + " |")


def main() -> None:
    argv = sys.argv[1:]
    extra = []
    if "--" in argv:
        i = argv.index("--")
        argv, extra = argv[:i], argv[i + 1 :]
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="what", required=True)
    p = sub.add_parser("act")
    p.add_argument("--seeds", default="7,21,42,5,99")
    p.add_argument("--limit", type=float, default=600.0, help="seconds per run")
    p = sub.add_parser("formations")
    p.add_argument("--army", default="B")
    p.add_argument("--lands", default="meadow,forest,hills,ford")
    p.add_argument("--vs", default="", help="levy,archers,riders,order,garrison instead of lands")
    p.add_argument("--seeds", default="3,8,13")
    p.add_argument("--limit", type=float, default=300.0, help="seconds per run")
    for p in sub.choices.values():
        p.add_argument("--jobs", type=int, default=max(1, (os.cpu_count() or 2) // 2))
        p.add_argument("--tag", default=time.strftime("%m%d-%H%M"))
    a = ap.parse_args(argv)
    {"act": cmd_act, "formations": cmd_formations}[a.what](a, extra)


if __name__ == "__main__":
    main()
