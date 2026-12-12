class_name DialogScreen
extends Control
## M07: one dialog for events «?», Хорст's shop and the camp — a title, a short scene and 2–5
## choices, each with its cost and gain on the button; greyed when it can't be taken.
## The owner fills it (open) and reads click(); it holds no game state.
## PT-23 (#94): a place's own picture on the left (assets/sprites/scenes.png, art/sprites/
## make_scenes.py) and its own frame — parchment for an event, wood for the shop, fire for the
## camp, steel for the forge.

const BONE := Color("#d1ba8c")
const BONE_DIM := Color("#9c8763")
const GLOW := Color("#4ff0d0")
const GOLD := Color("#e8c15a")
const W := 380.0
const W_PIC := 470.0  ## with a picture
const PIC := Vector2(112, 84)
const BTN_H := 22.0
const STYLES := {
	"event": [Color("#c9b48a"), Color("#e8c15a")],
	"shop": [Color("#8a5a2a"), Color("#e8c15a")],
	"camp": [Color("#e0873a"), Color("#f0b060")],
	"forge": [Color("#9fb4c8"), Color("#cfe0ee")],
}
## PT-26 (#109): each place its material and ornament — [Frame style, ornate]
const MATS := {
	"event": ["parchment", 2],
	"shop": ["wood", 1],
	"camp": ["stone", 2],
	"forge": ["stone", 1],
}

var title := ""
var text := ""
var note := ""  ## a line under the scene: what just happened (shop purchases)
var stamp := ""  ## M08: a big rubber stamp across the corner («ОДОБРЕНО», «ПОХОРОНЕН»)
var stamp_color := Color("#a8323a")
var choices: Array[Dictionary] = []  ## {label, hint, ok, icon?: [from_row, to_row]}
var picture := ""  ## a scene's id, "" — none
var style := ""  ## event | shop | camp | forge, "" — the plain gold frame
var icons: Texture2D  ## PT-23: the units' atlas for the forge's rows (set by the owner)
var _scenes: Texture2D
var _scene_rows: Dictionary
var _font: Font
var _t := 0.0
var _stamped := false


func _ready() -> void:
	_font = load("res://assets/fonts/PressStart2P.ttf")
	_scenes = load("res://assets/sprites/scenes.png")
	_scene_rows = (
		JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/scenes.json"))["rows"]
	)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func open(
	p_title: String, p_text: String, p_choices: Array[Dictionary], p_picture := "", p_style := ""
) -> void:
	title = p_title
	text = p_text
	choices = p_choices
	picture = p_picture if _scene_rows.has(p_picture) else ""
	style = p_style
	note = ""
	stamp = ""
	_t = 0.0
	_stamped = false
	visible = true
	Sfx.play("page", -4.0)


func _w() -> float:
	return W_PIC if picture != "" else W


## The text's left edge and width: right of the picture when there is one.
func _text_area() -> Vector2:
	return Vector2(PIC.x + 20.0, _w() - PIC.x - 30.0) if picture != "" else Vector2(10.0, W - 20.0)


## How tall the top is (the title, the text, the picture, the note) before the buttons.
func _top_h() -> float:
	var ta := _text_area()
	var th := Rich.height(_font, text, ta.y, 5)
	var h := maxf(28.0 + th, 24.0 + PIC.y if picture != "" else 0.0) + 8.0
	return maxf(h, 58.0) + (12.0 if note != "" else 0.0)


func _box() -> Rect2:
	var h := _top_h() + choices.size() * (BTN_H + 4.0) + 6.0
	return Rect2(320.0 - _w() * 0.5, 180.0 - h * 0.5, _w(), h)


func button_rect(i: int) -> Rect2:
	var b := _box()
	var y := b.position.y + _top_h() + i * (BTN_H + 4.0)
	return Rect2(b.position.x + 10, y, _w() - 20, BTN_H)


## The choice under the point, if it can be taken; -1 otherwise.
func click(at: Vector2) -> int:
	for i in choices.size():
		if button_rect(i).has_point(at) and bool(choices[i].get("ok", true)):
			Sfx.play("bones")
			return i
	return -1


func _process(delta: float) -> void:
	if visible:
		_t += delta
		queue_redraw()
		if stamp != "" and not _stamped and _t >= 0.25:  # the stamp lands (see _draw_stamp)
			_stamped = true
			Sfx.play("stamp")


func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0.05, 0.05, 0.08, 0.6))
	var b := _box()
	var st: Array = STYLES.get(style, [GOLD, GOLD])
	var mat: Array = MATS.get(style, ["stone", 1])
	Frame.panel(self, b, str(mat[0]), int(mat[1]))
	draw_rect(b.grow(-3), Color(st[0], 0.45), false, 1.0)  # the place's colour inside the bone
	_text(b.position + Vector2(10, 8), title, 6, st[1])
	var ta := _text_area()
	if picture != "":
		var pr := Rect2(b.position + Vector2(10, 22), PIC)
		draw_rect(pr.grow(1), st[0])
		var src := Rect2(0, int(_scene_rows[picture]) * PIC.y, PIC.x, PIC.y)
		draw_texture_rect_region(_scenes, pr, src)
	Rich.draw(self, _font, b.position + Vector2(ta.x, 28), text, ta.y, 5, BONE)
	if note != "":
		_text(Vector2(b.position.x + ta.x, b.position.y + _top_h() - 14.0), note, 5, GLOW)
	var mouse := get_local_mouse_position()
	for i in choices.size():
		var c := choices[i]
		var r := button_rect(i)
		var ok := bool(c.get("ok", true))
		var hover := ok and r.has_point(mouse)
		Frame.button(self, r, false, hover, GLOW, str(mat[0]))
		var lx := 6.0
		if c.has("icon") and icons != null:  # PT-23: the forge — the unit now → after the upgrade
			lx = _upgrade_icons(r, c["icon"]) + 6.0
		_text(
			r.position + Vector2(lx, 4), str(c["label"]), 5, BONE if ok else BONE_DIM.darkened(0.3)
		)
		var hint := str(c.get("hint", ""))
		if ok:  # PT-24: the traits in their colours
			Rich.draw(self, _font, r.position + Vector2(lx, 18), hint, r.size.x - lx, 5, GLOW)
		else:
			var flat := hint.replace("[+", "").replace("[-", "").replace("]", "")
			_text(r.position + Vector2(lx, 13), flat, 5, BONE_DIM.darkened(0.4))

	if stamp != "":
		_draw_stamp(b)


## A forge row's left: the unit as it is and as it will be, an arrow between. Returns the width.
func _upgrade_icons(r: Rect2, rows: Array) -> float:
	for k in 2:
		var at := r.position + Vector2(3 + k * 26, 3)
		var src := Rect2(0, int(rows[k]) * 16, 16, 16)
		draw_texture_rect_region(icons, Rect2(at, Vector2(16, 16)), src)
	_text(r.position + Vector2(20, 7), ">", 5, GOLD)
	return 46.0


## The stamp lands with a thump: big, tilted, in red ink, over the top right of the box.
func _draw_stamp(b: Rect2) -> void:
	var land := clampf(_t * 4.0, 0.0, 1.0)
	var zoom := 2.2 - 1.2 * land
	var size := 12
	var w := _font.get_string_size(stamp, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := b.position + Vector2(b.size.x - w * 0.5 - 16.0, -2.0)
	draw_set_transform(at, -0.18, Vector2(zoom, zoom))
	var c := Color(stamp_color, 0.85 * land)
	draw_rect(Rect2(Vector2(-w * 0.5 - 5, -4), Vector2(w + 10, size + 8)), c, false, 2.0)
	draw_string(_font, Vector2(-w * 0.5, size), stamp, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _text(p: Vector2, s: String, size: int, c: Color) -> void:
	draw_string(_font, p + Vector2(0, size), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
