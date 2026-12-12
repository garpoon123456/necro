class_name FieldLife
extends RefCounted
## PT-24 (#99): the battlefield lives (the user: «поля сражений выглядят по прежнему пусто»).
## Crows peck on the field, fly up when an army comes near, circle over the fight and come down to
## the dead; cloud shadows drift with the wind; smoke rises from burning farms on the top edge;
## the land's motes drift (leaves, pollen, chaff, dust, ash); fireflies glow at night.
## Reads the sim, never changes it; its own random numbers come from the battle's seed.
## Numbers: data/tuning/field_life.json.

const CFG_PATH := "res://data/tuning/field_life.json"
const CROW := Color("#1d1e28")
const CROW_LIT := Color("#55586c")
const BEAK := Color("#8a7a50")
const SHADOW := Color(0.04, 0.05, 0.1, 0.3)
const FIRE := [Color("#e0873a"), Color("#e8c15a"), Color("#c0393f")]
const RUIN := Color("#3b3128")
const SMOKE := Color(0.36, 0.36, 0.4)
const MOTES := {
	"forest": [Color("#a0662d"), Color("#7a8a3a"), Color("#c08a3a")],
	"meadow": [Color("#e6e0d0"), Color("#d8c86a")],
	"ford": [Color("#e6e0d0"), Color("#b8d0d8")],
	"field": [Color("#d8bc70"), Color("#c9a85a")],
	"hills": [Color("#9a8a72"), Color("#7a6e5e")],
	"capital": [Color("#8a8a92"), Color("#e0873a")],
	"": [Color("#6b6e76")],
}
const FLY_H := 26.0  ## how high a flying crow is drawn over its shadow
const SIT := ["....XX.", ".XXXXXB", "XXXXX..", ".XXX...", "..l.l.."]
const PECK := [".......", ".XXXX..", "XXXXXX.", ".XXX.XB", "..l.l.."]
const WINGS_UP := ["XX.......XX", "..XX...XX..", "...XXXXXB.."]
const WINGS_DOWN := ["...XXXXXB..", "..XX...XX..", "XX.......XX"]

static var _cfg: Dictionary

var crows: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _land := ""
var _wind := Vector2.ZERO
var _clouds: Array[Dictionary] = []
var _fires: Array[Vector2] = []
var _motes: Array[Dictionary] = []
var _flies: Array[Dictionary] = []
var _t := 0.0
var _night := false


func setup(sim: BattleSim, seed_value: int) -> void:
	if _cfg.is_empty():
		_cfg = JSON.parse_string(FileAccess.get_file_as_string(CFG_PATH))
	_rng.seed = seed_value
	_land = sim.terrain
	_night = sim.courage_mul < 1.0
	_wind = Vector2(float(_cfg["wind"][0]), float(_cfg["wind"][1]))
	if _rng.randf() < 0.5:
		_wind.x = -_wind.x
	_place_crows(sim)
	var cc: Dictionary = _cfg["clouds"]
	for k in int(cc["count"]):
		var s := _rng.randf_range(float(cc["size"][0]), float(cc["size"][1]))
		_clouds.append(
			{"p": Vector2(_rng.randf_range(-100, 740), _rng.randf_range(60, 300)), "s": s}
		)
	var sc: Dictionary = _cfg["smoke"]
	for k in _rng.randi_range(int(sc["columns"][0]), int(sc["columns"][1])):
		var x := _rng.randf_range(190, 420) + 70.0 * k  # clear of the chips at the top
		_fires.append(Vector2(minf(x, 430.0), _rng.randf_range(62, 74)).round())
	var cols: Array = MOTES.get(_land, MOTES[""])
	for k in int(_cfg["motes"]):
		(
			_motes
			. append(
				{
					"p": Vector2(_rng.randf_range(0, 640), _rng.randf_range(0, 360)),
					"c": cols[k % cols.size()],
					"ph": _rng.randf() * TAU,
					"v": _rng.randf_range(0.6, 1.4),
				}
			)
		)
	if _night:
		for k in int(_cfg["fireflies"]):
			var p := Vector2(_rng.randf_range(20, 620), _rng.randf_range(70, 300))
			_flies.append({"p": p, "ph": _rng.randf() * TAU})


## Crows where no army stands yet: the middle of the field and its edges.
func _place_crows(sim: BattleSim) -> void:
	var c: Dictionary = _cfg["crows"]
	var far := float(c["scare_r"]) + 14.0
	var n := _rng.randi_range(int(c["count"][0]), int(c["count"][1]))
	var tries := 0
	while crows.size() < n and tries < 200:
		tries += 1
		var p := Vector2(_rng.randf_range(150, 500), _rng.randf_range(90, 280)).round()
		if _nearest(sim, p, true) < far:
			continue
		var flock := _rng.randi_range(1, 3)  # crows keep together
		for k in flock:
			var q := (p + Vector2(_rng.randf_range(-9, 9), _rng.randf_range(-5, 5))).round()
			crows.append(_crow(q))


func _crow(p: Vector2) -> Dictionary:
	return {
		"p": p,
		"st": "sit",
		"t": _rng.randf_range(0.2, 1.4),
		"h": 0.0,
		"f": 1 if _rng.randf() < 0.5 else -1,  # facing
		"peck": false,
		"v": Vector2.ZERO,
	}


## The distance to the nearest living unit (or corpse with `living` false).
func _nearest(sim: BattleSim, p: Vector2, living: bool) -> float:
	var best := INF
	for i in sim.pos.size():
		var st := sim.state[i]
		var ok := st <= BattleSim.State.ROUT if living else st == BattleSim.State.DEAD
		if ok:
			best = minf(best, p.distance_squared_to(sim.pos[i]))
	return sqrt(best)


func update(delta: float, sim: BattleSim) -> void:
	_t += delta
	var c: Dictionary = _cfg["crows"]
	var scare := float(c["scare_r"])
	var speed := float(c["fly_speed"])
	var landing := 0  # crows come down to the dead a few at a time
	for cr in crows:
		landing += 1 if cr.get("lander", false) and cr["st"] in ["down", "sit"] else 0
	var k := 0
	while k < crows.size():
		var cr := crows[k]
		var p: Vector2 = cr["p"]
		cr["t"] = float(cr["t"]) - delta
		match cr["st"]:
			"sit":
				if float(cr["t"]) <= 0.0:
					cr["t"] = _rng.randf_range(0.25, 1.1)
					cr["peck"] = not cr["peck"]
					if _rng.randf() < 0.25:  # a hop
						cr["f"] = -int(cr["f"]) if _rng.randf() < 0.4 else cr["f"]
						cr["p"] = p + Vector2(2 * int(cr["f"]), _rng.randi_range(-1, 1))
				if _looks(cr, delta) and _nearest(sim, p, true) < scare:
					_take_off(cr, sim, speed)
			"fly":
				cr["p"] = p + (cr["v"] as Vector2) * delta
				cr["h"] = minf(FLY_H, float(cr["h"]) + 40.0 * delta)
				if float(cr["t"]) <= 0.0:
					_circle(cr, c)
			"circle":
				cr["a"] = float(cr["a"]) + float(cr["w"]) * delta
				var o := Vector2(cos(cr["a"]), sin(cr["a"]) * 0.5) * float(cr["r"])
				cr["p"] = (cr["c"] as Vector2) + o
				cr["f"] = 1 if cos(float(cr["a"]) + PI * 0.5) * float(cr["w"]) > 0.0 else -1
				if float(cr["t"]) <= 0.0:
					var spot := _corpse_spot(sim, scare)
					var room := landing < int(c["landers"])
					if sim.time > float(c["land_after"]) and room and spot != Vector2.INF:
						cr["st"] = "down"
						cr["to"] = spot
						cr["lander"] = true
						landing += 1
					else:
						cr["st"] = "leave"
						cr["v"] = Vector2(speed * (1.0 if p.x > 320.0 else -1.0), -12.0)
			"down":
				var to: Vector2 = cr["to"]
				cr["p"] = p.move_toward(to, speed * 0.8 * delta)
				cr["f"] = 1 if to.x > p.x else -1
				cr["h"] = minf(FLY_H, p.distance_to(to) * 0.4)
				if p.distance_to(to) < 1.0:
					cr["p"] = to.round()
					cr["h"] = 0.0
					cr["st"] = "sit"
				elif _looks(cr, delta) and _nearest(sim, to, true) < scare:
					_take_off(cr, sim, speed)
			"leave":
				cr["p"] = p + (cr["v"] as Vector2) * delta
				if p.x < -30.0 or p.x > 670.0:
					crows.remove_at(k)
					continue
		k += 1
	for m in _motes:
		var p: Vector2 = m["p"]
		var drift := _wind * float(m["v"])
		match _land:
			"forest":  # leaves fall and sway
				drift += Vector2(sin(_t * 1.7 + float(m["ph"])) * 6.0, 7.0)
			"capital":  # ash drifts, embers rise
				drift.y -= 5.0
			_:
				drift.y += sin(_t * 1.3 + float(m["ph"])) * 3.0
		p += drift * delta
		m["p"] = Vector2(fposmod(p.x, 640.0), fposmod(p.y, 360.0))
	for cl in _clouds:
		var p: Vector2 = cl["p"]
		p.x += _wind.x * 0.8 * delta
		var s := float(cl["s"])
		if p.x > 640.0 + s:
			p.x = -s
		elif p.x < -s:
			p.x = 640.0 + s
		cl["p"] = p
	for f in _flies:
		f["p"] = (
			(f["p"] as Vector2)
			+ (
				Vector2(sin(_t * 0.7 + float(f["ph"])), cos(_t * 0.9 + float(f["ph"]) * 1.3))
				* 4.0
				* delta
			)
		)


## PT-27: a crow on the ground looks round a few times a second, not every frame (400 units).
func _looks(cr: Dictionary, delta: float) -> bool:
	cr["look"] = float(cr.get("look", 0.0)) - delta
	if float(cr["look"]) > 0.0:
		return false
	cr["look"] = 0.15
	return true


func _take_off(cr: Dictionary, sim: BattleSim, speed: float) -> void:
	var p: Vector2 = cr["p"]
	var away := Vector2(_rng.randf_range(-1, 1), -1.0)
	var best := INF
	for i in sim.pos.size():
		if sim.state[i] <= BattleSim.State.ROUT:
			var d := p.distance_squared_to(sim.pos[i])
			if d < best:
				best = d
				away = (p - sim.pos[i]).normalized() + Vector2(0, -0.6)
	cr["st"] = "fly"
	cr["v"] = away.normalized() * speed
	cr["f"] = 1 if away.x > 0.0 else -1
	cr["t"] = _rng.randf_range(0.8, 1.4)


func _circle(cr: Dictionary, c: Dictionary) -> void:
	var p: Vector2 = cr["p"]
	var center := Vector2(_rng.randf_range(220, 420), _rng.randf_range(130, 210))
	cr["st"] = "circle"
	cr["c"] = center
	cr["r"] = clampf(p.distance_to(center), float(c["circle_r"][0]), float(c["circle_r"][1]))
	cr["a"] = (p - center).angle()
	cr["w"] = _rng.randf_range(0.5, 0.9) * (1.0 if _rng.randf() < 0.5 else -1.0)
	cr["t"] = _rng.randf_range(float(c["circle_t"][0]), float(c["circle_t"][1]))


## A body away from the living to come down to, or INF.
func _corpse_spot(sim: BattleSim, scare: float) -> Vector2:
	for k in 6:
		var i := _rng.randi_range(0, sim.pos.size() - 1)
		if sim.state[i] != BattleSim.State.DEAD:
			continue
		var spot := sim.pos[i] + Vector2(_rng.randf_range(-4, 4), 2)
		if _nearest(sim, spot, true) > scare * 1.4:
			return spot.round()
	return Vector2.INF


# ---------------------------------------------------------------- drawing


## Under the fighters: the burning farms, the crows on the ground and the flying ones' shadows.
func draw_ground(ci: CanvasItem) -> void:
	for at in _fires:
		_ruin(ci, at)
	for cr in crows:
		var p: Vector2 = (cr["p"] as Vector2).round()
		if float(cr["h"]) > 0.5:
			ci.draw_rect(Rect2(p + Vector2(-4, 0), Vector2(9, 1)), SHADOW)
		elif cr["st"] == "sit":
			_sitting(ci, p, int(cr["f"]), bool(cr["peck"]))


## Over the fighters: crows in the air, smoke, the land's motes and the clouds' shadows.
func draw_air(ci: CanvasItem, soft: Texture2D) -> void:
	var sc: Dictionary = _cfg["smoke"]
	var life := float(sc["life"])
	var n := int(sc["puffs"])
	for base in _fires:
		var at := base + Vector2(2, -16)  # out of the roof's hole
		for k in n:
			var age := fmod(_t / life + float(k) / n + at.x * 0.013, 1.0)
			var p := (
				at
				+ Vector2(_wind.x * age * 3.0 + sin(age * 6.0 + k) * 3.0, -age * float(sc["rise"]))
			)
			var r := 4.0 + age * 16.0
			var a := float(sc["alpha"]) * (1.0 - age) * minf(1.0, age * 6.0)
			ci.draw_texture_rect(
				soft, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(SMOKE, a)
			)
		for k in 4:  # sparks
			var age := fmod(_t * 0.9 + k * 0.29 + at.y * 0.07, 1.0)
			var p := at + Vector2(sin(age * 9.0 + k) * 4.0 + _wind.x * age, -age * 26.0 - 3.0)
			ci.draw_rect(Rect2(p.round(), Vector2.ONE), Color(FIRE[k % 2], 1.0 - age))
	for cr in crows:
		if float(cr["h"]) > 0.5:
			var p := ((cr["p"] as Vector2) - Vector2(0, float(cr["h"]))).round()
			_flying(ci, p, int(cr["f"]), fmod(_t * 7.0 + p.x * 0.1, 1.0) > 0.5)
	for m in _motes:
		var c: Color = m["c"]
		var p := (m["p"] as Vector2).round()
		var a := 0.55 + 0.35 * sin(_t * 2.0 + float(m["ph"]))
		if _land in ["field", "forest"]:
			ci.draw_rect(Rect2(p, Vector2(2, 1)), Color(c, a))
		else:
			ci.draw_rect(Rect2(p, Vector2.ONE), Color(c, a))
	var ca := float(_cfg["clouds"]["alpha"])
	for cl in _clouds:
		var s := float(cl["s"])
		var p: Vector2 = cl["p"]
		ci.draw_texture_rect(
			soft,
			Rect2(p - Vector2(s, s * 0.45), Vector2(s * 2.0, s * 0.9)),
			false,
			Color(0.03, 0.04, 0.1, ca)
		)


## Light of its own: the fires' glow and the fireflies (the view's additive layer).
func draw_glow(ci: CanvasItem, soft: Texture2D) -> void:
	for at in _fires:
		var r := 16.0 + 2.0 * sin(_t * 9.0 + at.x)
		var c := at + Vector2(2, -14)  # the fire in the roof
		ci.draw_texture_rect(
			soft, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(FIRE[0], 0.4)
		)
	for f in _flies:
		var a := maxf(0.0, sin(_t * 1.6 + float(f["ph"]) * 3.0))
		var p: Vector2 = f["p"]
		ci.draw_texture_rect(
			soft, Rect2(p - Vector2(4, 4), Vector2(8, 8)), false, Color(0.75, 0.95, 0.45, 0.5 * a)
		)
		ci.draw_rect(Rect2(p.round(), Vector2.ONE), Color(0.9, 1.0, 0.6, a))


## A farmhouse burning on the top edge (PT-25: «непонятно что за здание»): plastered walls with
## timber, a thatched gable roof with a hole burnt through, a chimney, a window lit from inside,
## flames out of the hole and the doorway.
func _ruin(ci: CanvasItem, at: Vector2) -> void:
	var wall := Color("#a8987c")
	var timber := Color("#4a3a2a")
	var thatch := Color("#8a6a3a")
	var thatch_dark := Color("#5a4428")
	ci.draw_rect(Rect2(at + Vector2(-15, 1), Vector2(31, 3)), SHADOW)
	ci.draw_rect(Rect2(at + Vector2(-12, -9), Vector2(24, 10)), wall)  # the walls
	ci.draw_rect(Rect2(at + Vector2(-12, -9), Vector2(24, 1)), timber)
	for x in [-12, -4, 4, 11]:  # timber framing
		ci.draw_rect(Rect2(at + Vector2(x, -9), Vector2(1, 10)), timber)
	ci.draw_rect(Rect2(at + Vector2(-12, -9), Vector2(24, 10)), Color(0.1, 0.08, 0.06, 0.25))  # soot
	var roof := PackedVector2Array(
		[at + Vector2(-15, -9), at + Vector2(0, -21), at + Vector2(15, -9)]
	)
	ci.draw_colored_polygon(roof, thatch)
	ci.draw_line(at + Vector2(-15, -9), at + Vector2(0, -21), thatch_dark, 1.0)
	ci.draw_line(at + Vector2(0, -21), at + Vector2(15, -9), thatch_dark, 1.0)
	ci.draw_line(at + Vector2(-14, -9), at + Vector2(14, -9), thatch_dark, 1.0)
	# burnt through: black edges, fire inside
	var hole := PackedVector2Array(
		[at + Vector2(1, -18), at + Vector2(8, -12), at + Vector2(2, -10), at + Vector2(-3, -13)]
	)
	ci.draw_colored_polygon(hole, Color("#1a1b26"))
	ci.draw_rect(Rect2(at + Vector2(-10, -24), Vector2(3, 8)), Color("#6a5a4a"))  # the chimney
	var lit := 0.6 + 0.4 * sin(_t * 11.0 + at.x)
	ci.draw_rect(Rect2(at + Vector2(6, -6), Vector2(3, 3)), Color(FIRE[1], lit))  # a window
	ci.draw_rect(Rect2(at + Vector2(-8, -6), Vector2(3, 3)), Color(FIRE[0], lit * 0.8))
	ci.draw_rect(Rect2(at + Vector2(-2, -5), Vector2(3, 6)), Color("#1a1b26"))  # the door
	ci.draw_rect(Rect2(at + Vector2(-2, -2), Vector2(3, 3)), Color(FIRE[0], lit))
	for k in 6:  # flames out of the roof
		var h := 3.0 + 6.0 * absf(sin(_t * (6.0 + k) + k * 1.7))
		var x := -2.0 + k * 1.5
		var base := at + Vector2(x, -13.0 - absf(k - 2.5))
		ci.draw_rect(Rect2(base - Vector2(0, h), Vector2(2, h)), FIRE[k % 3])
		ci.draw_rect(Rect2(base - Vector2(0, h * 0.45), Vector2(2, h * 0.45)), FIRE[1])


## A pixel picture from rows of text: X — the crow (lit where nothing is above it),
## B — the beak, l — a leg; mirrored when the crow faces left.
func _pattern(ci: CanvasItem, rows: Array, p: Vector2, f: int) -> void:
	var w: int = (rows[0] as String).length()
	for r in rows.size():
		var row: String = rows[r]
		for c in w:
			var ch := row[c]
			if ch == ".":
				continue
			var x := c - w / 2 if f > 0 else w / 2 - c
			var col := BEAK if ch == "B" else CROW
			if ch == "l":
				col = CROW_LIT
			elif ch == "X" and (r == 0 or (rows[r - 1] as String)[c] == "."):
				col = CROW_LIT
			ci.draw_rect(Rect2(p + Vector2(x, r - rows.size()), Vector2.ONE), col)


func _sitting(ci: CanvasItem, p: Vector2, f: int, peck: bool) -> void:
	ci.draw_rect(Rect2(p + Vector2(-3, 0), Vector2(7, 1)), SHADOW)
	_pattern(ci, PECK if peck else SIT, p, f)


func _flying(ci: CanvasItem, p: Vector2, f: int, up: bool) -> void:
	_pattern(ci, WINGS_UP if up else WINGS_DOWN, p, f)
