class_name Cutscene
extends Control
## M09: a small cutscene player — a backdrop drawn in code, actors as unit sprites at 2×, steps
## from content/cutscenes/act1.json (move, say, stamp, shake, wait); lines type out letter by
## letter in a bubble over the speaker. PT-14: a line stays until the player clicks (advance());
## Esc skips the whole scene (skip()); `finished` fires at the end.

signal finished

const BONE := Color("#d1ba8c")
const BONE_DIM := Color("#9c8763")
const GLOW := Color("#4ff0d0")
const WARM := Color("#e0873a")
const GOLD := Color("#e8c15a")
const EDGE := Color("#1a1b26")
const INK := Color("#a8323a")
const TYPE_SPEED := 38.0  ## letters per second
const VOICE := {"necromancer": GLOW, "king": GOLD, "clerk": BONE, "footman": BONE}

var _scene: Dictionary
var _actors := {}  ## id → {kind, at, from, to, t, dur}
var _step := -1
var _step_t := 0.0
var _ending := false
var _say_who := ""
var _say_text := ""
var _say_t := 0.0
var _stamps: Array[Dictionary] = []
var _shake := 0.0
var _t := 0.0
var _font: Font
var _atlas: Texture2D
var _rows: Dictionary


func _ready() -> void:
	_font = load("res://assets/fonts/PressStart2P.ttf")
	_atlas = load("res://assets/sprites/units.png")
	var meta: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://assets/sprites/units.json")
	)
	_rows = meta["rows"]
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func play(scene: Dictionary) -> void:
	_scene = scene
	_actors.clear()
	for id in scene["actors"]:
		var a: Dictionary = scene["actors"][id]
		var at := Vector2(float(a["at"][0]), float(a["at"][1]))
		_actors[id] = {"kind": str(a["kind"]), "at": at, "from": at, "to": at, "t": 1.0, "dur": 1.0}
	_step = -1
	_ending = false
	_stamps.clear()
	_say_who = ""
	_shake = 0.0
	_t = 0.0
	visible = true
	_next_step()


func skip() -> void:
	if visible:
		visible = false
		finished.emit()


## A click or a key: a line still typing shows whole, a whole line gives way to the next step,
## a move or a pause is hurried on.
func advance() -> void:
	if not visible:
		return
	if _ending:
		skip()
		return
	if _say_who != "":
		if _say_t * TYPE_SPEED < _say_text.length():
			_say_t = _say_text.length() / TYPE_SPEED
			return
		Sfx.play("click", -8.0)
		_next_step()
		return
	_step_t = 0.0


func _next_step() -> void:
	_step += 1
	_say_who = ""
	var steps: Array = _scene["steps"]
	if _step >= steps.size():
		_ending = true
		_step_t = 0.8
		return
	var s: Dictionary = steps[_step]
	if s.has("move"):
		var a: Dictionary = _actors[s["move"]]
		a["from"] = a["at"]
		a["to"] = Vector2(float(s["to"][0]), float(s["to"][1]))
		a["dur"] = float(s["time"])
		a["t"] = 0.0
		_step_t = float(s["time"])
	elif s.has("say"):
		_say_who = str(s["say"])
		_say_text = str(s["text"])
		_say_t = 0.0
		_step_t = 0.0  # the line waits for the player: advance()
	elif s.has("stamp"):
		_stamps.append({"text": str(s["stamp"]), "at": Vector2(s["at"][0], s["at"][1]), "t": 0.0})
		_step_t = 0.5
		_shake = 0.2
		Sfx.play("stamp")
	elif s.has("shake"):
		_shake = float(s["shake"])
		_step_t = float(s["shake"]) + 0.2
		Sfx.play("bones")
	elif s.has("wait"):
		_step_t = float(s["wait"])


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_say_t += delta
	_shake = maxf(0.0, _shake - delta)
	for id in _actors:
		var a: Dictionary = _actors[id]
		if float(a["t"]) < 1.0:
			a["t"] = minf(1.0, float(a["t"]) + delta / float(a["dur"]))
			a["at"] = (a["from"] as Vector2).lerp(a["to"], float(a["t"]))
	for st in _stamps:
		st["t"] = float(st["t"]) + delta
	if _say_who != "" and not _ending:
		queue_redraw()  # a line waits for the player's click
		return
	_step_t -= delta
	if _step_t <= 0.0:
		if _ending:
			skip()
			return
		_next_step()
	queue_redraw()


# ---------------------------------------------------------------- drawing


func _draw() -> void:
	if _scene.is_empty():
		return
	var off := Vector2.ZERO
	if _shake > 0.0:
		off = Vector2(sin(_t * 90.0) * 2.0, cos(_t * 70.0) * 2.0).round()
	draw_set_transform(off, 0.0, Vector2.ONE)
	var bg := str(_scene["bg"])
	call("_bg_" + bg, false)
	var order: Array = _actors.keys()
	order.sort_custom(
		func(x, y): return (_actors[x]["at"] as Vector2).y < (_actors[y]["at"] as Vector2).y
	)
	for id in order:
		_actor(_actors[id])
	call("_bg_" + bg, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _say_who != "" and _actors.has(_say_who):
		_bubble(_actors[_say_who])
	for st in _stamps:
		_stamp(st)
	_text(Vector2(434, 350), "клик или пробел — дальше · Esc — пропустить", 5, BONE_DIM)


func _actor(a: Dictionary) -> void:
	var at: Vector2 = a["at"]
	var walking := float(a["t"]) < 1.0
	var col := (1 if fmod(_t * 5.0, 1.0) > 0.5 else 0) if walking else 0
	var src := Rect2(col * 16, int(_rows.get(a["kind"], 0)) * 16, 16, 16)
	draw_rect(Rect2(at + Vector2(-13, -2), Vector2(26, 4)), Color(EDGE, 0.5))
	var bob := -3.0 if col == 1 else 0.0
	draw_texture_rect_region(
		_atlas, Rect2((at + Vector2(-24, -48 + bob)).round(), Vector2(48, 48)), src
	)


func _bubble(a: Dictionary) -> void:
	var shown := _say_text.substr(0, int(_say_t * TYPE_SPEED))
	var width := 250.0
	var size := _font.get_multiline_string_size(_say_text, HORIZONTAL_ALIGNMENT_LEFT, width, 6)
	var at: Vector2 = a["at"]
	var box := Rect2(at.x - size.x * 0.5 - 7, at.y - 58 - size.y - 12, size.x + 14, size.y + 12)
	box.position.x = clampf(box.position.x, 4.0, 636.0 - box.size.x)
	box.position.y = maxf(box.position.y, 4.0)
	var c: Color = VOICE.get(a["kind"], BONE)
	Frame.chip(self, box, "parchment")  # PT-26 (#109): a speech on old paper
	draw_rect(box.grow(-1), Color(c, 0.7), false, 1.0)
	var tip := Vector2(clampf(at.x, box.position.x + 8, box.end.x - 8), box.end.y)
	draw_colored_polygon(
		PackedVector2Array([tip + Vector2(-4, -1), tip + Vector2(4, -1), tip + Vector2(0, 6)]), c
	)
	draw_multiline_string(
		_font, box.position + Vector2(7, 11), shown, HORIZONTAL_ALIGNMENT_LEFT, width, 6, -1, c
	)
	if shown.length() >= _say_text.length() and fmod(_t, 1.0) < 0.6:  # typed out: «click on»
		var m := box.end + Vector2(-8, -6)
		draw_colored_polygon(PackedVector2Array([m, m + Vector2(4, 0), m + Vector2(2, 3)]), c)


func _stamp(st: Dictionary) -> void:
	var land := clampf(float(st["t"]) * 4.0, 0.0, 1.0)
	var zoom := 3.0 - 1.8 * land
	var size := 16
	var text: String = st["text"]
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_set_transform(st["at"], -0.15, Vector2(zoom, zoom) * 0.8)
	var c := Color(INK, 0.9 * land)
	draw_rect(Rect2(Vector2(-w * 0.5 - 6, -5), Vector2(w + 12, size + 10)), c, false, 2.0)
	draw_string(_font, Vector2(-w * 0.5, size), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _text(p: Vector2, s: String, size: int, c: Color) -> void:
	draw_string(_font, p + Vector2(0, size), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


# ---------------------------------------------------------------- backdrops (front = after actors)


func _bg_chancellery(front: bool) -> void:
	if front:  # the counter in front of the clerk, with paper stacks
		draw_rect(Rect2(372, 214, 156, 48), Color("#6b4a2f"))
		draw_rect(Rect2(372, 214, 156, 4), Color("#8a6640"))
		for k in 7:
			draw_rect(Rect2(376 + k * 22, 222, 1, 38), Color("#4a3220"))
		for k in 3:
			draw_rect(Rect2(380 + k * 9, 206 - k * 2, 14, 8 + k * 2), BONE.darkened(0.1 * k))
		draw_rect(Rect2(490, 208, 18, 6), Color("#3b3128"))
		return
	draw_rect(Rect2(0, 0, 640, 360), Color("#34333f"))
	for row in 22:  # bricks
		var y := row * 12
		draw_rect(Rect2(0, y, 640, 1), Color("#2a2934"))
		for k in 17:
			draw_rect(Rect2(k * 40 + (20 if row % 2 == 1 else 0), y, 1, 12), Color("#2a2934"))
	draw_rect(Rect2(0, 262, 640, 98), Color("#2b2d3c"))
	for k in 8:
		draw_rect(Rect2(0, 270 + k * 12, 640, 1), Color("#24262f"))
	draw_rect(Rect2(372, 110, 156, 104), Color("#1f1e28"))  # the window
	draw_rect(Rect2(368, 106, 164, 4), Color("#6b4a2f"))
	draw_rect(Rect2(368, 106, 4, 110), Color("#6b4a2f"))
	draw_rect(Rect2(528, 106, 4, 110), Color("#6b4a2f"))
	draw_rect(Rect2(392, 80, 116, 20), EDGE)  # the plaque
	draw_rect(Rect2(393, 81, 114, 18), Color("#3b3550"))
	_text(Vector2(404, 87), "КАНЦЕЛЯРИЯ", 6, GOLD)
	draw_rect(Rect2(120, 150, 70, 90), Color("#e8e2d4").darkened(0.35))  # a notice on the wall
	_text(Vector2(128, 158), "УКАЗ", 5, Color("#3b3128"))
	for k in 6:
		draw_rect(Rect2(128, 172 + k * 9, 52 - (k % 3) * 9, 2), Color("#5b5152"))


func _bg_gate(front: bool) -> void:
	if front:
		return
	for k in 18:  # dusk sky
		draw_rect(Rect2(0, k * 9, 640, 9), Color("#1f2030").lerp(Color("#4e4a5a"), k / 17.0))
	draw_rect(Rect2(0, 162, 300, 124), Color("#4a5546"))  # far fields on the way here
	for k in 9:
		draw_rect(Rect2(0, 170 + k * 13, 300, 2), Color("#56604f"))
	for k in 7:  # a few distant trees
		draw_rect(Rect2(20 + k * 40, 158 - (k % 3) * 3, 10, 8), Color("#2f3a2c"))
	draw_colored_polygon(
		PackedVector2Array(
			[Vector2(0, 250), Vector2(300, 270), Vector2(300, 286), Vector2(0, 286)]
		),
		Color("#57595f")
	)
	draw_rect(Rect2(300, 150, 340, 136), Color("#5e5b56"))  # the wall
	for k in 18:
		draw_rect(Rect2(300 + k * 20, 140, 12, 10), Color("#5e5b56"))
	for row in 11:
		draw_rect(Rect2(300, 160 + row * 12, 340, 1), Color("#4a4743"))
	draw_rect(Rect2(430, 196, 80, 90), EDGE)  # the gate
	draw_circle(Vector2(470, 196), 40.0, EDGE)
	for k in 6:
		draw_rect(Rect2(436 + k * 13, 170, 2, 116), Color("#4a4743"))
	for x in [360, 590]:  # banners
		draw_rect(Rect2(x, 168, 18, 40), WARM.darkened(0.2))
		draw_rect(Rect2(x + 6, 176, 6, 6), GOLD)
	draw_rect(Rect2(0, 286, 640, 74), Color("#4e515a"))
	draw_rect(Rect2(0, 286, 640, 2), Color("#3b3e46"))
	draw_colored_polygon(
		PackedVector2Array(
			[Vector2(430, 286), Vector2(510, 286), Vector2(560, 360), Vector2(380, 360)]
		),
		Color("#57595f")
	)


func _bg_throne(front: bool) -> void:
	if front:
		return
	draw_rect(Rect2(0, 0, 640, 360), Color("#26262f"))
	for x in [90, 190, 450, 550]:  # pillars with torches
		draw_rect(Rect2(x - 14, 40, 28, 320), Color("#34333f"))
		draw_rect(Rect2(x - 16, 40, 32, 8), Color("#3e3d4a"))
		draw_circle(Vector2(x, 120), 14.0 + sin(_t * 6.0 + x) * 1.5, Color(WARM, 0.25))
		draw_rect(Rect2(x - 2, 118, 4, 8), WARM)
	draw_colored_polygon(
		PackedVector2Array(
			[Vector2(296, 200), Vector2(344, 200), Vector2(380, 360), Vector2(260, 360)]
		),
		Color("#7a3122")
	)
	draw_rect(Rect2(296, 200, 48, 2), GOLD)
	draw_rect(Rect2(298, 120, 44, 80), GOLD.darkened(0.25))  # the throne
	draw_rect(Rect2(304, 128, 32, 60), Color("#7a3122"))
	for k in 3:
		draw_rect(Rect2(300 + k * 18, 112, 6, 10), GOLD)
	draw_rect(Rect2(292, 184, 56, 14), GOLD.darkened(0.3))
