class_name ArmyLayout
extends RefCounted
## PT-27 (#115): the player places the undead by hand before a battle — a block per kind on the
## near side of the field, {kind: {x, y, f, b}}: the middle of its front (x, y), its frontage f
## (px along the line) and its bend b (−1 the middle ahead — a wedge … +1 the ends ahead — a
## crescent). The units fill a block front column first: more units make it deeper, not wider.
## The formation is read from where they stand (read); a template lays one out (the scouts'
## advice, a new kind of unit). Numbers: data/balance/formations.json (placement, each
## formation's template). PT-29 (#127): a kind's block can be split — "kind#2"… with its own
## "n" units; the kind's own block holds the rest.

const GAP := 7.0  ## between neighbours in a block (BattleSim.BODY × 2)
const ZONE := Rect2(20, 46, 208, 250)  ## where the undead may stand before a battle
const BEND := 0.5  ## a full bend puts the front's middle and its ends this share of f apart
const EDGE := 36.0  ## riders this near the top or the bottom ride round that flank


## A block's spots for `n` units: columns of up to f / GAP + 1, the front one first, each centred
## on the block's middle (every other one half a step off, as BattleSim._deploy does).
static func slots(blk: Dictionary, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var f := maxf(0.0, float(blk["f"]))
	var per := per_column(f, n)
	var at := Vector2(float(blk["x"]), float(blk["y"]))
	var bend := clampf(float(blk.get("b", 0.0)), -1.0, 1.0) * maxf(f, GAP) * BEND
	for j in n:
		var col := j / per
		var here := mini(per, n - col * per)
		var dy := (j % per - (here - 1) * 0.5) * GAP + (GAP * 0.5 if col % 2 == 1 else 0.0)
		var u := absf(dy) / maxf(GAP, f * 0.5)  # 0 the middle … 1 an end
		u = u * u if bend > 0.0 else u  # a crescent curves, a wedge comes to a point
		var p := at + Vector2(-col * GAP + bend * (u - 0.5), dy)
		out.append(p.clamp(ZONE.position, ZONE.end))
	return out


static func per_column(f: float, n: int) -> int:
	return clampi(int(f / GAP) + 1, 1, maxi(1, n))


## How far back a block of `n` reaches from its front (unbent).
static func depth(n: int, f: float) -> float:
	return ceilf(n / float(per_column(f, n))) * GAP


## The undead (the necromancer aside) of each kind in `layout` go to its blocks; riders near the
## top or the bottom ride round that flank, the rest go straight at the enemy.
static func apply(sim: BattleSim, layout: Dictionary) -> void:
	var by_kind := {}
	for i in sim.pos.size():
		var n: String = sim.kind_names[sim.kind[i]]
		if sim.side[i] == 0 and i != sim.necro_id and layout.has(n):
			if not by_kind.has(n):
				by_kind[n] = []
			by_kind[n].append(i)
	var heads := {}
	for n in by_kind:
		heads[n] = (by_kind[n] as Array).size()
	var per := block_counts(layout, heads)
	var used := {}
	for k in layout:
		var n := kind_of(k)
		if not by_kind.has(n):
			continue
		var ids: Array = by_kind[n].slice(int(used.get(n, 0)), int(used.get(n, 0)) + int(per[k]))
		used[n] = int(used.get(n, 0)) + ids.size()
		var spots := slots(layout[k], ids.size())
		for j in ids.size():
			var i: int = ids[j]
			sim.pos[i] = spots[j]
			sim.state[i] = BattleSim.State.ADVANCE
			sim.waypoint[i] = spots[j]
			var top := spots[j].y < ZONE.position.y + EDGE
			var rider := sim.k_role[sim.kind[i]] == BattleSim.Role.CAVALRY
			if rider and (top or spots[j].y > ZONE.end.y - EDGE):
				sim.state[i] = BattleSim.State.FLANK
				var wy := BattleSim.ARENA.position.y + 14.0 if top else BattleSim.ARENA.end.y - 14.0
				sim.waypoint[i] = Vector2(390.0, wy)


## The formation the undead stand in: {id, score 0…1, scores {id: 0…1}}, from the shape of the
## melee — wall: wide and straight, not deep; wedge: the middle ahead of the ends, or a column
## deeper than wide; envelop: wide with the ends ahead; square: compact, about as deep as wide.
## Wide and compact against the widest line these units could make (a small army is wide too).
## `cfg` — formations.json placement.read: the [from, to] of each smooth step.
static func read(sim: BattleSim, cfg: Dictionary) -> Dictionary:
	var pts := PackedVector2Array()
	var rest := PackedVector2Array()
	for i in sim.pos.size():
		if sim.side[i] == 0 and i != sim.necro_id and sim.state[i] <= BattleSim.State.ROUT:
			if sim.k_role[sim.kind[i]] == BattleSim.Role.MELEE:
				pts.append(sim.pos[i])
			else:
				rest.append(sim.pos[i])
	if pts.size() < 4:  # an army of archers: their own shape
		pts.append_array(rest)
	if pts.is_empty():
		return {"id": "wall", "score": 0.0, "scores": {}}
	var lo := pts[0]
	var hi := pts[0]
	for p in pts:
		lo = lo.min(p)
		hi = hi.max(p)
	var f := hi.y - lo.y + GAP
	var d := hi.x - lo.x + GAP
	var mid := (lo.y + hi.y) * 0.5
	var span := minf(ZONE.size.y, pts.size() * GAP)  # the widest these could stand
	var front := [lo.x, lo.x, lo.x]  # the farthest forward of the top end, the middle, the bottom
	for p in pts:
		var u := (p.y - mid) / (f * 0.5)
		var band := 1 if absf(u) < 0.35 else (0 if u <= -0.6 else (2 if u >= 0.6 else -1))
		if band >= 0:
			front[band] = maxf(front[band], p.x)
	var lead := (float(front[1]) - (float(front[0]) + float(front[2])) * 0.5) / f
	var wide := _s(cfg["wide"], f / span)
	var even := absf(log(f / d))  # 0 — as deep as wide
	var scores := {
		"wall": wide * (1.0 - _s(cfg["straight"], absf(lead))) * (1.0 - _s(cfg["shallow"], d / f)),
		"wedge": maxf(_s(cfg["point"], lead), _s(cfg["column"], d / f) * (1.0 - wide)),
		"envelop": wide * _s(cfg["point"], -lead),
		"square": (1.0 - _s(cfg["compact"], f / span)) * (1.0 - _s(cfg["square"], even)),
	}
	var best := "wall"
	for id in scores:
		if float(scores[id]) > float(scores[best]):
			best = id
	return {"id": best, "score": float(scores[best]), "scores": scores}


static func _s(edge: Array, v: float) -> float:
	return smoothstep(float(edge[0]), float(edge[1]), v)


## The blocks of a formation for an army of `counts`, by `t` (its template in formations.json):
## the melee by `mode` (line, stack, crescent), the ranged behind them `ranged_f` wide, the riders
## half at the top, half at the bottom (riders_back: behind with the ranged — «Каре» keeps them in).
static func template(t: Dictionary, counts: Dictionary, roster: Dictionary) -> Dictionary:
	var units: Dictionary = roster["units"]
	var melee: Array[String] = []
	var back: Array[String] = []
	var riders: Array[String] = []
	for n in counts:
		if n == "necromancer" or int(counts[n]) <= 0 or not units.has(n):
			continue
		match str(units[n]["role"]):
			"melee":
				melee.append(n)
			"cavalry" when not t.get("riders_back", false):
				riders.append(n)
			_:
				back.append(n)
	melee.sort_custom(
		func(a: String, b: String) -> bool: return float(units[a]["hp"]) > float(units[b]["hp"])
	)
	var out := {}
	var x := float(t["x"])
	if not melee.is_empty():
		match str(t["mode"]):
			"line":
				x = _line(out, melee, counts, t)
			"stack":
				x = _stack(out, melee, counts, t)
			"crescent":
				x = _crescent(out, melee, counts, t)
	for name in back:
		var n := int(counts[name])
		var f := _width(float(t["ranged_f"]), n)
		out[name] = {"x": x, "y": ZONE.get_center().y, "f": f, "b": 0.0}
		x -= depth(n, f) + GAP
	var rx := float(t["x"]) - 30.0
	for name in riders:  # PT-33: each kind of riders on both flanks — half top, half bottom
		var n := int(counts[name])
		var f := 3.0 * GAP
		out[name] = {"x": rx, "y": ZONE.position.y + GAP, "f": f, "b": 0.0}
		if n >= 2:
			out[name + "#2"] = {"x": rx, "y": ZONE.end.y - GAP, "f": f, "b": 0.0, "n": n / 2}
		rx -= depth(n - n / 2, f) + GAP
	return out


## Wall, square: the melee side by side along the front, the heaviest in the middle, each as many
## columns deep (cols at least) as keep the line within f (f 0: no longer than deep — a square).
## The x behind them.
static func _line(
	out: Dictionary, melee: Array[String], counts: Dictionary, t: Dictionary
) -> float:
	var cols := int(t.get("cols", 1))
	while cols < 40 and _line_len(melee, counts, cols) > maxf(float(t["f"]), cols * GAP):
		cols += 1
	var order: Array[String] = []
	for k in melee.size():  # the heaviest in the middle, the next ones round it
		if k % 2 == 0:
			order.append(melee[k])
		else:
			order.push_front(melee[k])
	var y := ZONE.get_center().y - _line_len(melee, counts, cols) * 0.5
	for n in order:
		var f := (ceili(int(counts[n]) / float(cols)) - 1) * GAP
		out[n] = {"x": float(t["x"]), "y": y + f * 0.5, "f": f, "b": 0.0}
		y += f + 2.0 * GAP
	return float(t["x"]) - (cols + 1) * GAP


static func _line_len(melee: Array[String], counts: Dictionary, cols: int) -> float:
	var len := -2.0 * GAP
	for n in melee:
		len += (ceili(int(counts[n]) / float(cols)) + 1) * GAP
	return len


## Wedge: the melee one behind another from the front, the heaviest first, each `grow` wider, the
## first bent by b (the rest 0.7 of it), each one's point behind the last's. The x behind them.
static func _stack(
	out: Dictionary, melee: Array[String], counts: Dictionary, t: Dictionary
) -> float:
	var tip := float(t["x"])  # where the next block's point stands
	var back := tip  # behind the rearmost unit (a bent block's ends)
	for k in melee.size():
		var n := int(counts[melee[k]])
		var f := _width(float(t["f"]) + k * float(t["grow"]), n)
		var b := float(t["b"]) * (1.0 if k == 0 else 0.7)
		var ahead := 0.5 * absf(b) * f * BEND
		out[melee[k]] = {"x": tip - ahead, "y": ZONE.get_center().y, "f": f, "b": b}
		back = minf(back, tip - 2.0 * ahead - depth(n, f))
		tip -= depth(n, f) + GAP
	return back - GAP


## Envelop: the biggest melee block f wide, bent by b, its ends at x; the other melee one behind
## another in its middle, `inner_f` wide. The x behind them.
static func _crescent(
	out: Dictionary, melee: Array[String], counts: Dictionary, t: Dictionary
) -> float:
	var big := melee[0]
	for n in melee:
		if int(counts[n]) > int(counts[big]):
			big = n
	var f := _width(float(t["f"]), int(counts[big]))
	var b := float(t["b"])
	var x := float(t["x"]) - 0.5 * b * f * BEND
	out[big] = {"x": x, "y": ZONE.get_center().y, "f": f, "b": b}
	x -= 0.5 * b * f * BEND + depth(int(counts[big]), f) + GAP
	for n in melee:
		if n != big:
			var fi := _width(float(t["inner_f"]), int(counts[n]))
			out[n] = {"x": x, "y": ZONE.get_center().y, "f": fi, "b": 0.0}
			x -= depth(int(counts[n]), fi) + GAP
	return x


## A frontage of `f` px — no wider than the zone or than `n` units in one column; 0 — a block as
## deep as wide.
static func _width(f: float, n: int) -> float:
	if f <= 0.0:
		return (ceilf(sqrt(float(n))) - 1.0) * GAP
	return minf(f, minf(ZONE.size.y - GAP, (n - 1) * GAP))


## The layout for this army: the blocks kept (split ones too), a kind new to it where `fresh` (a
## template) puts it, the kinds gone dropped.
static func fit(layout: Dictionary, fresh: Dictionary) -> Dictionary:
	var out := {}
	for n in fresh:
		out[n] = (layout[n] as Dictionary).duplicate() if layout.has(n) else fresh[n]
	for k in layout:
		if k != kind_of(k) and fresh.has(kind_of(k)):
			out[k] = (layout[k] as Dictionary).duplicate()
	return out


## The kind a block is of: "skeleton_warrior#2" → "skeleton_warrior".
static func kind_of(key: String) -> String:
	return key.get_slice("#", 0)


## How many units each block holds of `heads` (kind → units): a split block its "n" (no more than
## are left), the kind's own block the rest.
static func block_counts(layout: Dictionary, heads: Dictionary) -> Dictionary:
	var out := {}
	var left := heads.duplicate()
	for k in layout:
		var n := kind_of(k)
		if k != n:
			out[k] = mini(int(layout[k].get("n", 0)), int(left.get(n, 0)))
			left[n] = int(left.get(n, 0)) - int(out[k])
	for k in layout:
		if k == kind_of(k):
			out[k] = int(left.get(k, 0))
	return out


## Splits block `key` of `n` units in two equal halves where it stands: a front of an even number
## of rows (or one file across) — its top and bottom halves; otherwise — its front and back
## columns. The new block ("kind#i") is returned; "" — too few to split.
static func split(layout: Dictionary, key: String, n: int) -> String:
	if n < 2:
		return ""
	var kind := kind_of(key)
	var i := 2
	while layout.has("%s#%d" % [kind, i]):
		i += 1
	var blk: Dictionary = layout[key]
	var per := per_column(maxf(0.0, float(blk["f"])), n)
	var cols := ceili(float(n) / per)
	var nb := blk.duplicate()
	var n2 := n / 2  # PT-30: 20 split 13 and 7 — a front of three rows halved by rows
	if per >= 2 and (per % 2 == 0 or cols == 1):  # the top rows stay, the bottom ones go
		var top := (per + 1) / 2
		var y0 := float(blk["y"]) - (per - 1) * GAP * 0.5
		blk["f"] = (top - 1) * GAP
		blk["y"] = y0 + (top - 1) * GAP * 0.5
		nb["f"] = (per - top - 1) * GAP
		nb["y"] = y0 + (top + per - 1) * GAP * 0.5
	else:  # the back columns step behind the front ones
		nb["x"] = float(blk["x"]) - ceili(float(n - n2) / per) * GAP
		var out := ZONE.position.x - (float(nb["x"]) - (ceili(float(n2) / per) - 1) * GAP)
		if out > 0.0:  # no room behind: both step forward
			blk["x"] = float(blk["x"]) + out
			nb["x"] = float(nb["x"]) + out
	if key != kind:
		blk["n"] = n - n2
	nb["n"] = n2
	var key2 := "%s#%d" % [kind, i]
	layout[key2] = nb
	return key2


## Block `from` joins `into` (one kind): the joined block stands where `into` stood, as deep as it
## was — its front wider. `counts` — block_counts, as they were.
static func merge(layout: Dictionary, from: String, into: String, counts: Dictionary) -> void:
	var n := int(counts[into]) + int(counts[from])
	var cols := ceili(float(counts[into]) / per_column(float(layout[into]["f"]), int(counts[into])))
	var f := (ceili(float(n) / maxi(1, cols)) - 1) * GAP
	if from == kind_of(from):  # the kind's own block takes the split one's place
		for k in ["x", "y", "b"]:
			layout[from][k] = layout[into].get(k, 0.0)
		layout[from]["f"] = f
		layout.erase(into)
		return
	layout[into]["f"] = f
	if into != kind_of(into):
		layout[into]["n"] = n
	layout.erase(from)


## The block's frame on the field: around its units' spots.
static func frame(blk: Dictionary, n: int) -> Rect2:
	var spots := slots(blk, n)
	if spots.is_empty():
		return Rect2(float(blk["x"]), float(blk["y"]), 0, 0)
	var r := Rect2(spots[0], Vector2.ZERO)
	for p in spots:
		r = r.expand(p)
	return r.grow_individual(4.0, 10.0, 4.0, 3.0)  # a figure stands 16 px tall over its feet
