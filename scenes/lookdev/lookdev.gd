extends Node2D
## Look-dev scene: "this is how the game will look" (ART_BIBLE «Сумеречная ярмарка»).
## A frozen mid-battle moment: undead left, humans right, corpses in the middle,
## a miasma cloud over the human ranks, torches and holy light. Not gameplay code.
## Timeline for CAPTURE: 0–2 s wide, 2–3.5 s close-up on the clash, then wide again.

const BASE := Vector2(640, 360)
const GROUND := Color("#4e515a")
const GROUND_DARK := Color("#43464f")
const GROUND_LIGHT := Color("#5a5d66")
const NIGHT := Color("#2b2d3c")
const MOSS := Color("#284935")
const MOSS_LIGHT := Color("#33503e")
const BONE := Color("#d1ba8c")
const GLOW := Color("#4ff0d0")
const WARM := Color("#e0873a")
const GOLD := Color("#e8c15a")
const FRAME := 16
const UNDEAD: Array[String] = [
	"necromancer",
	"skeleton_warrior",
	"skeleton_archer",
	"zombie",
	"bone_rider",
	"bone_knight",
	"ghost"
]

var _atlas: Texture2D
var _rows: Dictionary = {}
var _ground: ImageTexture
var _soft: ImageTexture
var _units: Array[Dictionary] = []
var _corpses: Array[Dictionary] = []
var _torches: Array[Vector2] = []
var _priests: Array[Vector2] = []
var _ghosts: Array[Vector2] = []
var _necro := Vector2(64, 186)
var _numbers: Array[Dictionary] = []
var _arrows: Array[Dictionary] = []
var _motes: Array[Dictionary] = []
var _time := 0.0
var _glow: Node2D
var _camera: Camera2D


func _ready() -> void:
	_atlas = load("res://assets/sprites/units.png")
	var meta: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://assets/sprites/units.json")
	)
	_rows = meta["rows"]
	_ground = _make_ground()
	_soft = _make_soft_circle()
	_build_armies()
	_glow = Node2D.new()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = mat
	_glow.draw.connect(_draw_glow)
	add_child(_glow)
	_camera = Camera2D.new()
	_camera.position = BASE * 0.5
	add_child(_camera)
	_camera.make_current()
	Metrics.units = _units.size()


func _physics_process(delta: float) -> void:
	_time += delta
	var close := _time > 2.0 and _time < 3.5
	var target_zoom := Vector2(2.2, 2.2) if close else Vector2.ONE
	var target_pos := Vector2(316, 190) if close else BASE * 0.5
	_camera.zoom = _camera.zoom.lerp(target_zoom, minf(1.0, delta * 8.0))
	_camera.position = _camera.position.lerp(target_pos, minf(1.0, delta * 8.0))
	for n in _numbers:
		n["age"] = fmod(float(n["age"]) + delta, 1.2)
	for a in _arrows:
		a["t"] = fmod(float(a["t"]) + delta * 0.9, 1.0)
	for m in _motes:
		m["age"] = fmod(float(m["age"]) + delta, 2.0)
	if _time > 1.0:
		Metrics.completed = true


func _process(_delta: float) -> void:
	queue_redraw()
	_glow.queue_redraw()


# ---------- building the moment ----------


func _build_armies() -> void:
	# undead (left): archers back, warriors and zombies front, knights at the tip, riders on flanks
	_block("skeleton_archer", Rect2(150, 120, 60, 150), 34)
	_block("zombie", Rect2(215, 130, 40, 130), 22)
	_block("skeleton_warrior", Rect2(240, 115, 55, 160), 52)
	_block("bone_knight", Rect2(282, 165, 28, 50), 10)
	_block("bone_rider", Rect2(250, 70, 70, 30), 8)
	_block("bone_rider", Rect2(250, 285, 70, 30), 8)
	_block("ghost", Rect2(200, 150, 70, 80), 6)
	for u in _units:
		if u["name"] == "ghost":
			_ghosts.append(u["pos"])
	_units.append({"name": "necromancer", "pos": _necro, "phase": 0.0, "attack": false})
	# humans (right): militia and footmen front, knights centre, archers and priests back
	_block("militia", Rect2(330, 120, 40, 150), 30)
	_block("footman", Rect2(350, 140, 40, 100), 22)
	_block("knight", Rect2(338, 170, 30, 40), 8)
	_block("archer", Rect2(450, 115, 70, 150), 26)
	_block("priest", Rect2(415, 150, 40, 80), 5)
	_block("horseman", Rect2(360, 75, 80, 28), 7)
	_block("horseman", Rect2(360, 280, 80, 28), 7)
	for u in _units:
		if u["name"] == "priest":
			_priests.append(u["pos"])
		if u["name"] == "militia" and Rng.randi_range(0, 4) == 0:
			_torches.append(u["pos"])
	_torches.append(Vector2(540, 110))
	_torches.append(Vector2(545, 262))
	# the clash line: whoever stands near x≈315 is attacking
	for u in _units:
		var x: float = (u["pos"] as Vector2).x
		u["attack"] = x > 285.0 and x < 350.0
	_units.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["pos"].y < b["pos"].y)
	# corpses in no-man's land, some still raisable
	for i in 46:
		var kinds: Array[String] = ["militia", "footman", "archer", "knight"]
		var who: String = kinds[i % 4] if i % 3 != 0 else "skeleton_warrior"
		var p := Vector2(Rng.randf_range(268, 372), Rng.randf_range(110, 280))
		_corpses.append({"name": who, "pos": p, "raise": who != "skeleton_warrior" and i % 2 == 0})
	for i in 7:
		var p := Vector2(Rng.randf_range(290, 345), Rng.randf_range(130, 250))
		_numbers.append({"pos": p, "value": Rng.randi_range(2, 9), "age": Rng.randf_range(0, 1.2)})
	for i in 10:
		var from := Vector2(Rng.randf_range(455, 515), Rng.randf_range(125, 255))
		var to := Vector2(Rng.randf_range(230, 290), Rng.randf_range(125, 255))
		if i % 2 == 0:
			var tmp := from - Vector2(300, 0)
			to = Vector2(Rng.randf_range(335, 380), Rng.randf_range(125, 255))
			from = tmp
		_arrows.append({"from": from, "to": to, "t": Rng.randf_range(0, 1)})
	for i in 26:
		var p := Vector2(Rng.randf_range(450, 530), Rng.randf_range(135, 205))
		_motes.append({"pos": p, "age": Rng.randf_range(0, 2)})


func _block(name: String, area: Rect2, count: int) -> void:
	for i in count:
		var p := area.position + Vector2(Rng.randf() * area.size.x, Rng.randf() * area.size.y)
		_units.append({"name": name, "pos": p.floor(), "phase": Rng.randf_range(0, TAU)})


func _make_ground() -> ImageTexture:
	var img := Image.create(int(BASE.x), int(BASE.y), false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.018
	var moss := FastNoiseLite.new()
	moss.seed = 23
	moss.frequency = 0.03
	for y in int(BASE.y):
		for x in int(BASE.x):
			var n := noise.get_noise_2d(x, y)
			var c := GROUND
			if n < -0.2:
				c = GROUND_DARK
			elif n > 0.45:
				c = GROUND_LIGHT
			var m := moss.get_noise_2d(x, y)
			if m > 0.5:
				c = MOSS_LIGHT if m > 0.62 else MOSS
			c = c.lerp(NIGHT, 0.22)  # dusk: the whole field sits a step darker than the units
			var edge := minf(minf(x, BASE.x - x) / 90.0, minf(y, BASE.y - y) / 55.0)
			if edge < 1.0:
				c = c.lerp(NIGHT, (1.0 - edge) * 0.8)
			img.set_pixel(x, y, c)
	for i in 180:
		var px := Rng.randi_range(4, int(BASE.x) - 5)
		var py := Rng.randi_range(4, int(BASE.y) - 5)
		img.set_pixel(px, py, GROUND_LIGHT.lightened(0.08))
		img.set_pixel(px + 1, py + 1, GROUND_DARK.darkened(0.15))
	return ImageTexture.create_from_image(img)


func _make_soft_circle() -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var d := Vector2(x - s / 2.0 + 0.5, y - s / 2.0 + 0.5).length() / (s / 2.0)
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	return ImageTexture.create_from_image(img)


# ---------- drawing ----------


func _sprite(name: String, col: int, pos: Vector2, alpha := 1.0) -> void:
	var row: int = int(_rows[name])
	var src := Rect2(col * FRAME, row * FRAME, FRAME, FRAME)
	var dst := Rect2(pos - Vector2(FRAME * 0.5, FRAME), Vector2(FRAME, FRAME))
	draw_texture_rect_region(_atlas, dst, src, Color(1, 1, 1, alpha))


func _draw() -> void:
	draw_texture(_ground, Vector2.ZERO)
	for c in _corpses:
		_sprite(c["name"], 3, c["pos"])
	for u in _units:
		var phase: float = u["phase"]
		var step := 1 if sin(_time * 7.0 + phase) > 0.0 else 0
		var col := 2 if u.get("attack", false) and step == 1 else step
		var pos: Vector2 = u["pos"]
		draw_rect(Rect2(pos + Vector2(-4, -1), Vector2(8, 2)), Color(NIGHT, 0.55))
		_sprite(u["name"], col, pos - Vector2(0, step))
	for a in _arrows:
		var t: float = a["t"]
		var p: Vector2 = (a["from"] as Vector2).lerp(a["to"], t) - Vector2(0, sin(t * PI) * 30.0)
		var dir: Vector2 = ((a["to"] as Vector2) - (a["from"] as Vector2)).normalized()
		draw_line(p.floor(), (p - dir * 4.0).floor(), BONE.darkened(0.25), 1.0)
	var font: Font = load("res://assets/fonts/PressStart2P.ttf")
	for n in _numbers:
		var age: float = n["age"]
		var p: Vector2 = (n["pos"] as Vector2) - Vector2(0, age * 14.0)
		var a := clampf(1.4 - age, 0.0, 1.0)
		draw_string(
			font, p.floor(), "-%d" % n["value"], HORIZONTAL_ALIGNMENT_LEFT, -1, 6, Color(BONE, a)
		)


func _soft_at(pos: Vector2, radius: float, color: Color) -> void:
	var rect := Rect2(pos - Vector2(radius, radius), Vector2.ONE * radius * 2.0)
	_glow.draw_texture_rect(_soft, rect, false, color)


func _draw_glow() -> void:
	var pulse := 0.85 + 0.15 * sin(_time * 3.0)
	# warm islands of the living
	for t in _torches:
		_soft_at(t + Vector2(0, -8), 38.0, Color(WARM, 0.34 * pulse))
		_soft_at(t + Vector2(2, -14), 5.0, Color(GOLD, 0.9))
	for p in _priests:
		_soft_at(p + Vector2(0, -13), 13.0, Color(GOLD, 0.2))
	# necromancer's power: every undead lights the ground around it a little
	for u in _units:
		if UNDEAD.has(u["name"]):
			_soft_at((u["pos"] as Vector2) + Vector2(0, -5), 11.0, Color(GLOW, 0.15))
	_soft_at(_necro + Vector2(0, -8), 60.0, Color(GLOW, 0.28 * pulse))
	_soft_at(_necro + Vector2(5, -15), 10.0, Color(GLOW, 0.8))
	for g in _ghosts:
		_soft_at(g + Vector2(0, -8), 16.0, Color(GLOW, 0.3))
	for c in _corpses:
		if c["raise"]:
			var tw := 0.5 + 0.5 * sin(_time * 5.0 + (c["pos"] as Vector2).x)
			_soft_at(c["pos"] + Vector2(1, -2), 8.0, Color(GLOW, 0.35 * tw))
	# miasma cloud over the human archers
	var centre := Vector2(490, 172)
	for i in 7:
		var ang := float(i) / 7.0 * TAU + _time * 0.4
		var off := Vector2(cos(ang) * 32.0, sin(ang) * 15.0)
		_soft_at(centre + off, 28.0 + 4.0 * sin(_time * 2.0 + i), Color(GLOW, 0.22))
	_soft_at(centre, 46.0, Color(GLOW, 0.22 * pulse))
	for m in _motes:
		var age: float = m["age"]
		var p: Vector2 = (m["pos"] as Vector2) - Vector2(0, age * 10.0)
		_glow.draw_rect(Rect2(p.floor(), Vector2.ONE), Color(GLOW, clampf(1.0 - age * 0.5, 0, 1)))
