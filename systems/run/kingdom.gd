class_name Kingdom
extends RefCounted
## M05 act map, v2 (PT-14…PT-18, decisions #59, #61, #63, #71): the kingdom as a long strip from
## our graveyard (left) to the capital (right) in columns of 2–4 regions. The army goes forward
## only: a region leads to 1–2 regions of the next column — no side steps, never back. A river lets
## through only at its bridges — the far bank holds one ford per bridge; a mountain ridge across the
## middle has one pass — the place of a relic of your choice; gorges split some neighbours of a
## column. Every cell of the grid is a region id, or one of the barriers below (drawn by the map).
## Data: data/balance/kingdom.json.

const WATER := -2
const BRIDGE := -3
const ROCK := -4
const RAVINE := -5

var cfg: Dictionary
var w := 160
var h := 90
var cells := PackedInt32Array()  ## region id (or a barrier) of every grid cell, row by row
## {at, type, name, col, land, terrain, depth, garrison, owned, near}
var regions: Array[Dictionary] = []
var columns: Array[PackedInt32Array] = []  ## region ids per column, top to bottom
var crossings: Array[Dictionary] = []  ## {at: Vector2 (cells), kind: bridge | pass}
var start := 0
var capital := 0
var pass_id := -1  ## the region on the mountain pass
var turn := 0  ## regions taken so far
var here := 0  ## where the necromancer's army stands
var capital_mul := 1.0  ## M07 events make the capital stronger or weaker
## PT-26 (#108): easy | medium | hard; level_cfg — its kingdom.json difficulty entry ({} — none)
var level := "medium":
	set(v):
		level = v
		level_cfg = (cfg.get("difficulty", {}) as Dictionary).get(v, {})
var level_cfg := {}
var seed_used := 0  ## the land is rebuilt from it when a saved run is loaded
var _to_capital := PackedInt32Array()  ## steps from each region to the capital
var _lines: Array[Dictionary] = []  ## barriers: {x, kind, gaps: [y…], phase}
var _cut: Array[Vector2i] = []  ## region pairs a gorge keeps apart
var _rivers: Array[int] = []  ## a river after each of these columns (JSON numbers are floats)
var _prev: Array[PackedInt32Array] = []  ## each region's links back a column (counting the ways)
var _next: Array[PackedInt32Array] = []  ## …and forward a column


func generate(p_cfg: Dictionary, p_seed: int) -> void:
	cfg = p_cfg
	seed_used = p_seed
	level = level  # its entry from this cfg
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	w = int(cfg["grid"][0])
	h = int(cfg["grid"][1])
	turn = 0
	capital_mul = 1.0
	regions.clear()
	columns.clear()
	crossings.clear()
	_lines.clear()
	_cut.clear()
	_rivers.clear()
	for r in cfg["rivers"]:
		_rivers.append(int(r))
	_layout(rng)
	_links(rng)
	_fill_cells(rng)
	_bfs_depth()
	_to_capital = _steps_from(capital)
	_index_links()
	_lands(rng)
	_types(rng)
	_names(rng)
	_garrisons(rng)
	regions[start]["owned"] = true
	here = start


func _col_x(c: int) -> float:
	var n := int(cfg["columns"])
	var margin := float(cfg["margin"])
	return margin + c * (w - 2.0 * margin) / float(n + 1)


## Columns of points: the start, `columns` columns of rows_min…rows_max, the capital; the pass
## column holds the pass alone.
func _layout(rng: RandomNumberGenerator) -> void:
	var n := int(cfg["columns"])
	var pass_col := int(cfg["pass_column"])
	var top := float(cfg["top_rows"])
	var bottom := h - float(cfg["bottom_rows"])
	var j := float(cfg["jitter"])
	var step := _col_x(1) - _col_x(0)
	for c in n + 2:
		var single := c == 0 or c == n + 1 or c == pass_col
		var rows := 1 if single else rng.randi_range(int(cfg["rows_min"]), int(cfg["rows_max"]))
		if _rivers.has(c - 1):
			rows = int(cfg["river_crossings"])  # the far bank: a ford behind each bridge
		var ids := PackedInt32Array()
		for r in rows:
			var y := (top + bottom) * 0.5
			var x := _col_x(c)
			if not single:
				var band := (bottom - top) / rows
				y = top + (r + 0.5) * band + rng.randf_range(-j, j) * band * 0.5
				x += rng.randf_range(-j, j) * step * 0.4
			var reg := {"at": Vector2(x, y), "type": "battle", "name": "", "col": c, "depth": -1}
			reg["land"] = "meadow"
			reg["terrain"] = "meadow"
			reg["garrison"] = {}
			reg["owned"] = false
			reg["near"] = PackedInt32Array()
			regions.append(reg)
			ids.append(regions.size() - 1)
		columns.append(ids)
	start = columns[0][0]
	capital = columns[n + 1][0]
	pass_id = columns[pass_col][0]


## Each region of a column leads to the nearest of the next (and, when close, the second
## nearest); the pass gathers all. A river gets a bridge in front of each ford of its far bank;
## some neighbours of a column get a gorge between them (no side steps: PT-18, decision #71).
func _links(rng: RandomNumberGenerator) -> void:
	var pass_col := int(cfg["pass_column"])
	for c in columns.size() - 1:
		for pr in _pairs(columns[c], columns[c + 1]):
			_join(pr.x, pr.y)
		if _rivers.has(c):
			var gaps: Array[float] = []
			for b in columns[c + 1]:
				gaps.append(_y(b))
			_lines.append({"x": (_col_x(c) + _col_x(c + 1)) * 0.5, "kind": WATER, "gaps": gaps})
	var py := _y(pass_id)
	for c in [pass_col - 1, pass_col]:
		_lines.append({"x": (_col_x(c) + _col_x(c + 1)) * 0.5, "kind": ROCK, "gaps": [py]})
	for ln in _lines:
		ln["phase"] = rng.randf_range(0.0, TAU)
	for ln in _lines:  # the bridges (and the pass) where the roads cross
		for g in ln["gaps"]:
			var at := Vector2(_line_x(ln, float(g)), float(g))
			crossings.append({"at": at, "kind": "bridge" if int(ln["kind"]) == WATER else "pass"})
	var gorges := int(cfg["gorges"])
	for c in range(1, columns.size() - 1):
		var ids := columns[c]
		for r in ids.size() - 1:
			if gorges > 0 and ids.size() >= 3 and rng.randf() < 0.35:
				_cut.append(Vector2i(ids[r], ids[r + 1]))
				gorges -= 1


func _pairs(a_ids: PackedInt32Array, b_ids: PackedInt32Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var gap_b := (h - float(cfg["top_rows"]) - float(cfg["bottom_rows"])) / maxf(1.0, b_ids.size())
	for a in a_ids:
		var order := _by_distance(a, b_ids)
		out.append(Vector2i(a, order[0]))
		if order.size() > 1:
			var d1 := absf(_y(order[1]) - _y(a))
			if d1 < gap_b * 0.8:
				out.append(Vector2i(a, order[1]))
	for b in b_ids:
		var pr := Vector2i(_by_distance(b, a_ids)[0], b)
		if not out.has(pr):
			out.append(pr)
	return out


func _y(id: int) -> float:
	return (regions[id]["at"] as Vector2).y


func _by_distance(from: int, ids: PackedInt32Array) -> Array[int]:
	var order: Array[int] = []
	for i in ids:
		order.append(i)
	order.sort_custom(
		func(p: int, q: int) -> bool: return absf(_y(p) - _y(from)) < absf(_y(q) - _y(from))
	)
	return order


func _join(a: int, b: int) -> void:
	if a == b:
		return
	var na: PackedInt32Array = regions[a]["near"]
	if not na.has(b):
		na.append(b)
		regions[a]["near"] = na
		var nb: PackedInt32Array = regions[b]["near"]
		nb.append(a)
		regions[b]["near"] = nb


## A barrier line's x on row y: wavy, so rivers wind and ridges are not ruled.
func _line_x(ln: Dictionary, y: float) -> float:
	var ph := float(ln["phase"])
	return float(ln["x"]) + sin(y * 0.09 + ph) * 3.0 + sin(y * 0.031 + ph * 2.0) * 4.0


## Every cell goes to the nearest region point on its side of the barriers (pushed around by
## noise, so borders wobble); then rivers, ridges and gorges are laid over.
func _fill_cells(rng: RandomNumberGenerator) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = float(cfg["noise_freq"])
	var wobble := float(cfg["border_wobble"])
	_lines.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool: return float(a["x"]) < float(b["x"])
	)
	var line_xs: Array[PackedFloat32Array] = []  # each barrier's x on every row
	for ln in _lines:
		var xs := PackedFloat32Array()
		xs.resize(h)
		for y in h:
			xs[y] = _line_x(ln, y)
		line_xs.append(xs)
	var by_zone: Array[PackedInt32Array] = []  # the regions on each side of the barriers
	for z in _lines.size() + 1:
		by_zone.append(PackedInt32Array())
	var pts := PackedVector2Array()
	for i in regions.size():
		var at: Vector2 = regions[i]["at"]
		pts.append(at)
		by_zone[_zone(at.x, at.y)].append(i)
	var pass_at: Vector2 = regions[pass_id]["at"]
	var pass_zone := _zone(pass_at.x, pass_at.y)
	cells.resize(w * h)
	for y in h:
		for x in w:
			var z := 0
			for xs in line_xs:
				if x > xs[y]:
					z += 1
			var p := Vector2(
				x + noise.get_noise_2d(x, y) * wobble, y + noise.get_noise_2d(x + 917.0, y) * wobble
			)
			var best := -1
			var best_d := INF
			for i in by_zone[z]:
				var d := p.distance_squared_to(pts[i])
				if d < best_d:
					best_d = d
					best = i
			var v := best
			if z == pass_zone and Vector2((x - pass_at.x) / 1.4, y - pass_at.y).length() > 13.0:
				v = ROCK  # the ridge around the pass's little valley
			cells[y * w + x] = v
	for ln in _lines:
		_lay_line(ln)
	for cut in _cut:
		_lay_gorge(cut.x, cut.y)


func _zone(x: float, y: float) -> int:
	var z := 0
	for ln in _lines:
		if x > _line_x(ln, y):
			z += 1
	return z


func _lay_line(ln: Dictionary) -> void:
	var water := int(ln["kind"]) == WATER
	var half := 2.5 if water else 6.0
	for y in h:
		var cx := _line_x(ln, y)
		var gap := false
		for g in ln["gaps"]:
			if absf(y - float(g)) <= (3.5 if water else 5.0):
				gap = true
		for x in range(int(cx - half), int(cx + half) + 1):
			if x < 0 or x >= w:
				continue
			if gap:
				if water:
					cells[y * w + x] = BRIDGE
				elif cells[y * w + x] == ROCK:  # the pass: the valley opens to both sides
					cells[y * w + x] = pass_id
			else:
				cells[y * w + x] = int(ln["kind"])


## A gorge along the border of two regions of a column.
func _lay_gorge(a: int, b: int) -> void:
	var mark := PackedInt32Array()
	for y in h - 1:
		for x in w:
			var c := cells[y * w + x]
			var d := cells[(y + 1) * w + x]
			if (c == a and d == b) or (c == b and d == a):
				mark.append(y * w + x)
				mark.append((y + 1) * w + x)
	for i in mark:
		cells[i] = RAVINE


func _bfs_depth() -> void:
	var steps := _steps_from(start)
	for i in regions.size():
		regions[i]["depth"] = steps[i]


func _steps_from(from: int) -> PackedInt32Array:
	var steps := PackedInt32Array()
	steps.resize(regions.size())
	steps.fill(-1)
	steps[from] = 0
	var queue := [from]
	while not queue.is_empty():
		var a: int = queue.pop_front()
		for b in regions[a]["near"]:
			if steps[b] < 0:
				steps[b] = steps[a] + 1
				queue.append(b)
	return steps


## The land of each region (its look and its battle's formation): weighted at random; the far
## side of a river crossing is a ford; the capital, the pass and the start are themselves.
func _lands(rng: RandomNumberGenerator) -> void:
	var weights: Dictionary = cfg["lands"]
	var total := 0.0
	for l in weights:
		total += float(weights[l])
	for reg in regions:
		var roll := rng.randf() * total
		for l in weights:
			roll -= float(weights[l])
			if roll <= 0.0:
				reg["land"] = l
				reg["terrain"] = l
				break
	for c in _rivers:
		for b in columns[c + 1]:
			for a in regions[b]["near"]:
				if int(regions[a]["col"]) == c:
					regions[b]["terrain"] = "ford"
	regions[capital]["terrain"] = "capital"
	regions[pass_id]["terrain"] = "pass"
	regions[pass_id]["land"] = "hills"
	regions[start]["terrain"] = "start"


## Places (PT-16 #66, PT-17 #70): all battles at first; then each kind of path.fill goes on a
## battle region of a way still short of its minimum, until every way forward meets it; then
## path.extra more of some kinds (a risky way, a calm way); then random changes kept while every way
## stays within path.counts [min, max] and the map gets no less varied (_variety); last, a column
## still of one kind gets every change tried; PT-26: the calm rule mended. Up to path.attempts
## layouts; the first in bounds, calm, no column all of one place (battles may be) is kept.
func _types(rng: RandomNumberGenerator) -> void:
	var spec: Dictionary = cfg["path"]
	regions[start]["type"] = "start"
	regions[capital]["type"] = "capital"
	regions[pass_id]["type"] = "treasure"
	var rest := _rest_col()
	if rest > 0:
		for id in columns[rest]:
			regions[id]["type"] = "camp"
	var free: Array[int] = []  # the columns that take places (not the first fight, the pass, the camp)
	for c in range(int(spec["first_free"]), columns.size() - 1):
		if c != int(cfg["pass_column"]) and c != rest:
			free.append(c)
	var best: Array[String] = []
	var best_flaws := 1 << 20
	var tries := int(spec["attempts"])
	for attempt in tries + 1:  # the last one is the safe layout: columns of one kind, then mixed
		_lay_places(rng, free, attempt == tries)
		var flaws := (0 if balanced() else 1000) + 6 * MapCalm.flaws(self)
		for c in free:  # a column of one place (all elites, all shops…) is a flaw; of battles, not
			flaws += 0 if _mixed(c) or regions[columns[c][0]]["type"] == "battle" else 4
		if flaws < best_flaws:
			best_flaws = flaws
			best.clear()
			for r in regions:
				best.append(str(r["type"]))
		if flaws <= int(spec.get("good_enough", 4)):  # PT-26: calm enough — stop (PT-32: data)
			break
	for id in regions.size():
		regions[id]["type"] = best[id]


## PT-27 (#119): the column before the capital is all camps when path.camp_before_capital — the
## rest before the boss, as in Slay the Spire; -1 — none.
func _rest_col() -> int:
	return columns.size() - 2 if bool(cfg["path"].get("camp_before_capital", false)) else -1


## One layout of the places; `layered`: the safe one — a column of one kind per path.layers entry
## (every way meets each minimum), battles elsewhere — before the extras and the mixing.
func _lay_places(rng: RandomNumberGenerator, free: Array[int], layered := false) -> void:
	var spec: Dictionary = cfg["path"]
	var layer := {}
	if layered:
		for l in spec["layers"]:
			var pool: Array[int] = []
			for c in free:
				if not layer.has(c) and c >= int(l["cols"][0]) and c <= int(l["cols"][1]):
					pool.append(c)
			if pool.is_empty():
				for c in free:
					if not layer.has(c):
						pool.append(c)
			layer[pool[rng.randi_range(0, pool.size() - 1)]] = str(l["type"])
	for c in range(1, columns.size() - 1):
		for id in columns[c]:
			if id != pass_id and c != _rest_col():
				regions[id]["type"] = layer.get(c, "battle")
	if not layered:
		for kind in spec["fill"]:
			_fill(str(kind), rng, free)
	for kind in spec["extra"]:
		for n in int(spec["extra"][kind]):
			_place(str(kind), rng, free, -1, 2)
	var score := _variety(free)
	for t in int(spec["mix_tries"]):
		score = _mix(rng, free, score)
	for c in free:  # what chance left of one kind: every change tried, alone or with a partner
		if not _mixed(c):
			_unflatten(c, free)
	MapCalm.mend(self, free)


## Puts `kind` on battle regions of the ways short of its minimum until every way meets it.
func _fill(kind: String, rng: RandomNumberGenerator, free: Array[int]) -> void:
	var need := int(cfg["path"]["counts"][kind][0])
	for guard in 40:
		if path_span(kind).x >= need:
			return
		if not _place(kind, rng, free, need, 0) and not _place(kind, rng, free, need, 1):
			if not _place(kind, rng, free, need, 2):  # a long map (PT-20): up to the max
				return


## Turns a battle region (on a way with fewer than `short` of `kind`, if short >= 0) into `kind`:
## the best first — in a column without it yet, then the fewest of the kind on the richest way
## through it, ties at random; where no way goes past a cap (`level` 0: each kind's minimum, 1: the
## minimum + 1 — so the minimums of all kinds fit before any way gets rich, 2: the maximum) or
## under the battles' minimum. False: nowhere.
func _place(
	kind: String, rng: RandomNumberGenerator, free: Array[int], short: int, level: int
) -> bool:
	var lo := _through(kind, false)
	var hi := _through(kind, true)
	var spare := _through("battle", false)
	var least := int(cfg["path"]["counts"]["battle"][0])
	if short < 0:  # an extra place leaves a battle to spare on its ways, for the mixing after
		least += 1
	var pool: Array[Vector2i] = []  # (rank, region)
	for c in free:
		var here := 0
		for id in columns[c]:
			here += 1 if regions[id]["type"] == kind else 0
		for id in columns[c]:
			if regions[id]["type"] != "battle" or not _fits(kind, id) or spare[id] <= least:
				continue
			if short < 0 or lo[id] < short:
				pool.append(Vector2i(here * 1000 + hi[id] * 100 + rng.randi_range(0, 99), id))
	pool.sort()
	var calm := MapCalm.flaws(self)
	for strict in [true, false]:  # PT-26 (#105): first where no way gets a longer calm stretch
		for pr in pool:
			regions[pr.y]["type"] = kind
			if _within_max(kind, level) and (not strict or MapCalm.flaws(self) <= calm):
				return true
			regions[pr.y]["type"] = "battle"
	return false


## No way meets more of a kind than its cap (`level` 0: the placed kind's minimum, 1: a minimum + 1,
## 2: the maximum), nor fewer battles than their minimum.
func _within_max(placed: String, level: int) -> bool:
	var bounds: Dictionary = cfg["path"]["counts"]
	for kind in bounds:
		var cap := int(bounds[kind][0]) + (0 if level == 0 and kind == placed else 1)
		if level == 2:
			cap = int(bounds[kind][1])
		if kind != "battle" and path_span(kind).y > cap:
			return false
	return path_span("battle").x >= int(bounds["battle"][0])


## For every region, the fewest (or the most) of `kind` on a way forward through it.
func _through(kind: String, most: bool) -> PackedInt32Array:
	var fwd := _ends(kind, true, most)
	var back := _ends(kind, false, most)
	var out := PackedInt32Array()
	out.resize(regions.size())
	for id in regions.size():
		out[id] = fwd[id] + back[id] - (1 if regions[id]["type"] == kind else 0)
	return out


## The fewest (or the most) of `kind` on a way from the start to each region (or from it to the
## capital).
func _ends(kind: String, from_start: bool, most: bool) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(regions.size())
	var order: Array = range(columns.size())
	if not from_start:
		order.reverse()
	var edge_col: int = order[0]
	for c in order:
		for id in columns[c]:
			var add := 1 if regions[id]["type"] == kind else 0
			var best := 0 if c == edge_col or most else 1 << 20
			for p in _prev[id] if from_start else _next[id]:
				best = maxi(best, out[p]) if most else mini(best, out[p])
			out[id] = best + add
	return out


## One try at variety: a region (more likely one in a column of a single kind) takes another kind,
## and maybe a region of another column takes its old one; undone if some way forward leaves the
## bounds or the map gets less varied. Returns the map's variety after the try.
func _mix(rng: RandomNumberGenerator, free: Array[int], score: int) -> int:
	var kinds: Array = (cfg["path"]["counts"] as Dictionary).keys()
	var flat: Array[int] = []
	for c in free:
		if not _mixed(c) or rng.randf() < 0.5:
			flat.append_array(columns[c])
	if flat.is_empty():
		return score
	var a := flat[rng.randi_range(0, flat.size() - 1)]
	var was: String = regions[a]["type"]
	var to := str(kinds[rng.randi_range(0, kinds.size() - 1)])
	if to == was or not _fits(to, a):
		return score
	var b := -1
	if rng.randf() < 0.5:
		var others: Array[int] = []
		for c in free:
			if c == int(regions[a]["col"]):
				continue
			for id in columns[c]:
				if regions[id]["type"] == to and _fits(was, id):
					others.append(id)
		if not others.is_empty():
			b = others[rng.randi_range(0, others.size() - 1)]
	regions[a]["type"] = to
	if b >= 0:
		regions[b]["type"] = was
	var now := _variety(free) if balanced() else -(1 << 20)  # out of bounds never wins (PT-26)
	if now < score:
		regions[a]["type"] = was
		if b >= 0:
			regions[b]["type"] = to
		return score
	return now


## Mixes column `c`: the first change of one of its regions (with a region elsewhere taking the old
## kind, if needed) that keeps every way in bounds and the map no less varied.
func _unflatten(c: int, free: Array[int]) -> void:
	var score := _variety(free)
	var calm := MapCalm.flaws(self)
	for a in columns[c]:
		var was: String = regions[a]["type"]
		for to in cfg["path"]["counts"]:
			if to == was or not _fits(to, a):
				continue
			var partners: Array[int] = [-1]
			for oc in free:
				if oc != c:
					for id in columns[oc]:
						if regions[id]["type"] == to and _fits(was, id):
							partners.append(id)
			for b in partners:
				regions[a]["type"] = to
				if b >= 0:
					regions[b]["type"] = was
				if balanced() and _variety(free) > score and MapCalm.flaws(self) <= calm:
					return
				regions[a]["type"] = was
				if b >= 0:
					regions[b]["type"] = to


func _mixed(c: int) -> bool:
	var first: String = regions[columns[c][0]]["type"]
	for id in columns[c]:
		if regions[id]["type"] != first:
			return true
	return columns[c].size() < 2


## How varied the places are: columns with more than one kind (worth the most; a column of battles
## only is half as bad as one of a single place — its battles differ), then how far apart the ways
## are in the path.vary kinds — a risky way with more elites, a calm one with more events; less
## for every break of the calm rule (MapCalm, PT-26).
func _variety(free: Array[int]) -> int:
	var score := 0
	for c in free:
		if _mixed(c):
			score += 10
		elif regions[columns[c][0]]["type"] == "battle":
			score += 6
	for kind in cfg["path"]["vary"]:
		var span := path_span(kind)
		score += mini(span.y - span.x, 2)
	return score - 8 * MapCalm.flaws(self) - 2 * MapCalm.twins(self).y  # PT-31: battle or battle


## A kind goes only where data allows it (path.cols: elites not too early, the camp late…).
func _fits(kind: String, id: int) -> bool:
	var cols: Dictionary = cfg["path"]["cols"]
	if not cols.has(kind):
		return true
	var c := int(regions[id]["col"])
	return c >= int(cols[kind][0]) and c <= int(cols[kind][1])


## Every way forward (a region per column, start to capital) meets each kind of path.counts
## within its [min, max].
func balanced() -> bool:
	var bounds: Dictionary = cfg["path"]["counts"]
	for kind in bounds:
		var span := path_span(kind)
		if span.x < int(bounds[kind][0]) or span.y > int(bounds[kind][1]):
			return false
	return true


## The links back and forward a column, once: the ways are counted thousands of times (PT-20).
func _index_links() -> void:
	_prev.clear()
	_next.clear()
	for id in regions.size():
		var back := PackedInt32Array()
		var fwd := PackedInt32Array()
		var c := int(regions[id]["col"])
		for o in regions[id]["near"]:
			var oc := int(regions[o]["col"])
			if oc == c - 1:
				back.append(o)
			elif oc == c + 1:
				fwd.append(o)
		_prev.append(back)
		_next.append(fwd)


## The fewest and the most regions of a kind on a way forward from the start to the capital.
func path_span(kind: String) -> Vector2i:
	var lo := PackedInt32Array()
	var hi := PackedInt32Array()
	lo.resize(regions.size())
	hi.resize(regions.size())
	for c in columns.size():
		for id in columns[c]:
			var add := 1 if regions[id]["type"] == kind else 0
			var mn := 0 if c == 0 else 1 << 20
			var mx := 0
			for p in _prev[id]:
				mn = mini(mn, lo[p])
				mx = maxi(mx, hi[p])
			lo[id] = mn + add
			hi[id] = mx + add
	return Vector2i(lo[capital], hi[capital])


func _count(t: String) -> int:
	var n := 0
	for r in regions:
		if r["type"] == t:
			n += 1
	return n


## PT-26: every kind has more names than a map has places of it (20 maps: elites up to 12,
## events 15, camps 7); should a map still run out, a new shuffled round (Хорст has many shops).
func _names(rng: RandomNumberGenerator) -> void:
	var pools := {}
	for t in cfg["names"]:
		pools[t] = []
	for i in regions.size():
		var t: String = regions[i]["type"]
		var pool: Array = pools[t]
		if pool.is_empty():
			pool.append_array(cfg["names"][t])
			for k in range(pool.size() - 1, 0, -1):  # shuffle with our own stream
				var m := rng.randi_range(0, k)
				var tmp = pool[k]
				pool[k] = pool[m]
				pool[m] = tmp
		regions[i]["name"] = str(pool.pop_back())


## Defenders by how far along the strip a region is: the tiers spread over the columns; then
## each battle draws its company (the tier's strength in other kinds), weather, feature and goal
## (PT-15, decision #64).
func _garrisons(rng: RandomNumberGenerator) -> void:
	var tiers: Array = cfg["tiers"]
	var last := tiers.size() - 1
	var n := float(cfg["columns"])
	for r in regions:
		var col := int(r["col"])
		var tier := clampi(int(floor((col - 1) / n * tiers.size())), 0, last)
		for key in ["company", "weather", "feature", "goal"]:
			r[key] = ""
		if r["type"] in ["battle", "elite"]:
			r["company"] = _draw("companies", col, rng)
			r["weather"] = _draw("weather", col, rng)
			r["feature"] = _draw("features", col, rng)
			r["goal"] = _draw("goals", col, rng)
		match r["type"]:
			"battle":
				r["garrison"] = _compose(tiers[tier], str(r["company"]), _budget(col, "battle"))
			"elite":
				var budget := _budget(col, "elite")
				var gen := _draw("generals", int(r["col"]), rng)  # PT-22 (#89): the elite's general
				if gen != "":
					budget -= UnitPower.army({gen: 1})
				var mix: Dictionary = tiers[tier].duplicate()
				var extra: Dictionary = cfg["elite_extra"]
				for k in extra:
					mix[k] = int(mix.get(k, 0)) + int(extra[k])
				var g := _compose(mix, str(r["company"]), budget)
				if gen != "":
					r["general"] = gen
					g[gen] = 1
				r["garrison"] = g


## A weighted draw from a table of kingdom.json, among the entries open at this column.
func _draw(table: String, col: int, rng: RandomNumberGenerator) -> String:
	var t: Dictionary = cfg.get(table, {})
	var total := 0.0
	for k in t:
		if col >= int(t[k].get("min_col", 0)):
			total += float(t[k]["w"])
	var roll := rng.randf() * total
	for k in t:
		if col < int(t[k].get("min_col", 0)):
			continue
		roll -= float(t[k]["w"])
		if roll <= 0.0:
			return k
	return ""


## PT-33 (#152, #153): the power a garrison has — the army expected at this column
## (power.army × (1 + power.growth) ^ (column − 1)) × the ratio of its kind of place (battles from
## power.first to power.last along the map, an elite × power.elite, the capital power.capital).
## Fixed by the map: the kingdom no longer answers the army.
func _budget(col: int, type: String) -> float:
	var p: Dictionary = cfg["power"]
	var army := float(p["army"]) * pow(1.0 + float(p["growth"]), col - 1)
	var t := clampf((col - 1) / maxf(1.0, float(cfg["columns"]) - 1.0), 0.0, 1.0)
	var ratio := lerpf(float(p["first"]), float(p["last"]), t)
	if type == "elite":
		ratio *= float(p["elite"])
	elif type == "capital":
		ratio = float(p["capital"])
	return army * ratio


## `budget` of power in the tier's mix of kinds, or shared out the company's way (its shares — of
## the power).
func _compose(tier: Dictionary, company: String, budget: float) -> Dictionary:
	var comp: Dictionary = cfg.get("companies", {}).get(company, {})
	if not comp.has("shares"):
		return _scaled(tier, budget)
	budget *= float(comp.get("budget", 1.0))
	var g := {}
	var shares: Dictionary = comp["shares"]
	for k in shares:
		g[k] = maxi(1, roundi(budget * float(shares[k]) / UnitPower.army({k: 1})))
	return g


## The mix `mix` (kind → heads) scaled to `budget` of power.
static func _scaled(mix: Dictionary, budget: float) -> Dictionary:
	var unit := maxf(1.0, float(UnitPower.army(mix)))
	var g := {}
	for k in mix:
		g[k] = maxi(1, roundi(int(mix[k]) * budget / unit)) if int(mix[k]) > 0 else 0
	return g


## The battle's own conditions for the sim (merged into the land's field): weather, feature, goal.
func battle_extras(id: int) -> Dictionary:
	var r: Dictionary = regions[id]
	var out := {}
	for pair in [["weather", "weather"], ["feature", "features"], ["goal", "goals"]]:
		var key: String = r.get(pair[0], "")
		if key != "" and key not in ["clear", "none"]:
			var e: Dictionary = (cfg[pair[1]][key] as Dictionary).duplicate()
			e["id"] = key
			out[pair[0]] = e
	return out


## What the map card and the battle's opening box say about a battle region.
func battle_lines(id: int) -> Array[String]:
	var r: Dictionary = regions[id]
	var out: Array[String] = []
	var comp: Dictionary = cfg.get("companies", {}).get(r.get("company", ""), {})
	if not comp.is_empty():
		out.append("Отряд: %s — %s" % [comp["title"], comp["hint"]])
	if r.has("general"):
		var gen: Dictionary = cfg["generals"][r["general"]]
		out.append("Генерал: %s — %s" % [gen["title"], gen["hint"]])
	var x := battle_extras(id)
	if x.has("weather"):
		out.append("Погода: %s — %s" % [x["weather"]["title"], x["weather"]["hint"]])
	if x.has("feature"):
		out.append("На поле: %s — %s" % [x["feature"]["title"], x["feature"]["hint"]])
	if x.has("goal"):
		out.append("Цель: %s%s" % [x["goal"]["title"], goal_prize(x["goal"])])
	return out


static func goal_prize(goal: Dictionary) -> String:
	if goal.has("gold"):
		return " (+%d золота)" % int(goal["gold"])
	if goal.has("souls"):
		return " (+%d душ)" % int(goal["souls"])
	return ""


## Who defends a region: its garrison (the capital — its mix at its power, × capital_mul of the
## events), the difficulty's share. PT-33 (#152): the same all run — the capital no longer grows.
func garrison(id: int) -> Dictionary:
	return _leveled(_garrison(id))


func _garrison(id: int) -> Dictionary:
	if id != capital:
		return regions[id]["garrison"]
	var base: Dictionary = cfg["capital"].duplicate()
	base.erase("king")
	var budget := _budget(int(regions[id]["col"]), "capital") * capital_mul
	var g := _scaled(base, budget - UnitPower.army({"king": 1}))
	g["king"] = 1
	return g


## Heads × the difficulty's garrison share; the king and the generals stay one. PT-31 (#142): no
## more than crowd.head_cap heads (`capped`) — a bigger crowd comes as tougher men (_crowd_veteran).
func _leveled(g: Dictionary, capped := true) -> Dictionary:
	var mul := float(level_cfg.get("garrison", 1.0))
	var out := {}
	for k in g:
		out[k] = int(g[k]) if _one(k) or int(g[k]) <= 0 else maxi(1, roundi(int(g[k]) * mul))
	var crowd := _crowd_veteran(out) if capped else 1.0
	for k in out:
		if crowd > 1.0 and not _one(k) and int(out[k]) > 0:
			out[k] = maxi(1, roundi(int(out[k]) / crowd))
	return out


static func _one(kind: String) -> bool:
	return kind == "king" or kind.begins_with("gen_")


## PT-31 (#142): a garrison of more than crowd.head_cap heads (575 in the capital: «a very
## unequal fight») comes as head_cap tougher men — their health and damage × this (≥ 1).
func _crowd_veteran(g: Dictionary) -> float:
	var cap := float(cfg.get("crowd", {}).get("head_cap", 0))
	var n := 0
	for k in g:
		n += 0 if _one(k) else int(g[k])
	return clampf(n / cap, 1.0, float(cfg["crowd"]["crowd_max"])) if cap > 0.0 else 1.0


## The humans' health and damage × in the region `id`: a crowd of more than head_cap comes as
## fewer, tougher men (PT-31); 1 elsewhere.
func veteran(id := -1) -> float:
	return _crowd_veteran(_leveled(_garrison(id), false)) if id >= 0 else 1.0


func apply_veterans(roster: Dictionary, id := -1) -> void:
	var v := veteran(id)
	if v <= 1.0:
		return
	for kind in roster["units"]:
		var d: Dictionary = roster["units"][kind]
		if int(d.get("side", 0)) == 1 and str(kind) != "king":
			d["hp"] = float(d["hp"]) * v
			d["damage"] = float(d["damage"]) * v


## PT-33 (#153): a garrison's power, its veterans counted (health and damage × v — power × v).
func power(id: int) -> int:
	return roundi(UnitPower.army(garrison(id)) * veteran(id))


func defenders(id: int) -> int:
	var n := 0
	var g := garrison(id)
	for k in g:
		n += int(g[k])
	return n


func is_battle(id: int) -> bool:
	return regions[id]["type"] in ["battle", "elite", "capital"]


## A move goes along a way from where the army stands to the next column — forward only (PT-18,
## decision #71). Every region but the capital has a way forward, so there is no dead end.
func can_attack(id: int) -> bool:
	if id < 0 or regions[id]["owned"]:
		return false
	if not (regions[here]["near"] as PackedInt32Array).has(id):
		return false
	return int(regions[id]["col"]) > int(regions[here]["col"])


## Where a way between two regions crosses rivers and the ridge (cells, in order from a to b):
## the bridge in front of the far bank's ford, the pass's gap. Roads are drawn through them.
func gaps_between(a: int, b: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var ca := int(regions[a]["col"])
	var cb := int(regions[b]["col"])
	if ca == cb:
		return out
	var x0 := _col_x(mini(ca, cb))
	var x1 := _col_x(maxi(ca, cb))
	var far := b if cb > ca else a
	for ln in _lines:
		var lx := float(ln["x"])
		if lx <= x0 or lx >= x1:
			continue
		var gy := _y(far) if int(ln["kind"]) == WATER else _y(pass_id)
		out.append(Vector2(_line_x(ln, gy), gy))
	if cb < ca:
		out.reverse()
	return out


## Behind the army: a column it has left (the map greys these out).
func behind(id: int) -> bool:
	return int(regions[id]["col"]) < int(regions[here]["col"])


func conquer(id: int) -> void:
	regions[id]["owned"] = true
	turn += 1
	here = id


func steps_to_capital(id: int) -> int:
	return _to_capital[id]


## The region of a grid cell; -1 off the map and on rivers, ridges and gorges.
func region_at(cell: Vector2i) -> int:
	if cell.x < 0 or cell.y < 0 or cell.x >= w or cell.y >= h:
		return -1
	return maxi(-1, cells[cell.y * w + cell.x])


## The barrier of a grid cell (WATER, BRIDGE, ROCK, RAVINE) or 0.
func barrier_at(cell: Vector2i) -> int:
	if cell.x < 0 or cell.y < 0 or cell.x >= w or cell.y >= h:
		return 0
	var v := cells[cell.y * w + cell.x]
	return v if v < -1 else 0


func to_save() -> Dictionary:
	var owned: Array[int] = []
	for i in regions.size():
		if regions[i]["owned"]:
			owned.append(i)
	return {
		"seed": seed_used,
		"owned": owned,
		"here": here,
		"turn": turn,
		"capital_mul": capital_mul,
		"level": level,
	}


## A saved kingdom: the same land from the seed, then what was taken.
func load_save(p_cfg: Dictionary, d: Dictionary) -> void:
	generate(p_cfg, int(d["seed"]))
	for id in d["owned"]:
		regions[int(id)]["owned"] = true
	here = int(d["here"])
	turn = int(d["turn"])
	level = str(d.get("level", "medium"))
	capital_mul = float(d["capital_mul"])
