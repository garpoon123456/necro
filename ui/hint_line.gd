class_name HintLine
extends Control
## Phase 7: one teaching line at a time (content/tutorial/act1.json) — a glowing panel that
## fades in and stays until the player closes it (a click on it, the «x») or does what it says.

const GLOW := Color("#4ff0d0")
const BONE := Color("#d1ba8c")
const SIZE := 6

var text := ""
var y := 30.0
var _on := false
var _a := 0.0
var _font: Font


func _ready() -> void:
	_font = load("res://assets/fonts/PressStart2P.ttf")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_text(p_text: String, at_y: float) -> void:
	text = p_text
	_on = true
	y = at_y
	Sfx.play("page", -8.0)


func close() -> void:
	_on = false


func showing() -> bool:
	return _on


func hit(at: Vector2) -> bool:
	return _on and _rect().grow(2).has_point(at)


func _rect() -> Rect2:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x + 30.0
	return Rect2(roundf(320.0 - w * 0.5), y, w, 16.0)


func _process(delta: float) -> void:
	_a = move_toward(_a, 1.0 if _on else 0.0, delta * 4.0)
	queue_redraw()


func _draw() -> void:
	if _a <= 0.0 or text == "":
		return
	var r := _rect()
	draw_rect(r.grow(1), Color(GLOW, _a))
	Frame.fill(self, r, "stone", 0.95 * _a)  # PT-26 (#109)
	draw_string(
		_font,
		r.position + Vector2(8, 11),
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		SIZE,
		Color(BONE, _a)
	)
	draw_string(
		_font, r.end - Vector2(13, 5), "x", HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, Color(GLOW, _a)
	)
