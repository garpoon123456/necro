extends Control
## HUD mock for the look-dev: region and army counts, target priorities,
## necromancer health and mana, three spells. No logic.
## Font: Press Start 2P (approved on the look-dev board, 2026-11-29).
## Panel sizes follow the text, so the layout survives a font or size change.

const PANEL := Color("#2b2d3c")
const PANEL_EDGE := Color("#1a1b26")
const BONE := Color("#d1ba8c")
const BONE_DIM := Color("#9c8763")
const GLOW := Color("#4ff0d0")
const HP := Color("#c8553d")
const PRIORITIES: Array[String] = ["Ближайший", "Лучники", "Тяжёлые", "Конница", "Маги"]
const SPELLS: Array[String] = ["Поднятие", "Щит", "Миазмы"]
const FONT_PATH := "res://assets/fonts/PressStart2P.ttf"

var _font: FontFile
var _big := 6
var _small := 5
var _time := 0.0


func _ready() -> void:
	_font = load(FONT_PATH)
	_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	_font.hinting = TextServer.HINTING_NONE
	_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	_font.oversampling = 3.0
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _panel(rect: Rect2) -> void:
	draw_rect(rect, PANEL_EDGE)
	draw_rect(rect.grow(-1), PANEL)


func _w(text: String, size: int) -> float:
	return _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## Text whose top-left corner is at `pos` (baseline worked out from the font).
func _text(pos: Vector2, text: String, size: int, color: Color) -> void:
	var base := pos + Vector2(0, _font.get_ascent(size))
	draw_string(_font, base.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _draw() -> void:
	var line := _font.get_height(_big)
	var pad := 5.0
	var bar_h := line + pad * 2.0
	# top-left: where we are
	var place := "Пригорье · бой 3 из 12"
	_panel(Rect2(6, 6, _w(place, _big) + pad * 2.0, bar_h))
	_text(Vector2(6 + pad, 6 + pad), place, _big, BONE)
	# top-right: army counts
	var undead := "Нежить 152"
	var humans := "Люди 104"
	var rw := _w(undead, _big) + _w(humans, _big) + pad * 4.0
	_panel(Rect2(634 - rw, 6, rw, bar_h))
	_text(Vector2(634 - rw + pad, 6 + pad), undead, _big, BONE)
	_text(Vector2(634 - pad - _w(humans, _big), 6 + pad), humans, _big, BONE_DIM)
	# second row, centred: target priority for the whole army
	var widths: Array[float] = []
	var total := 0.0
	for p in PRIORITIES:
		widths.append(_w(p, _small) + pad * 2.0)
		total += widths[-1] + 3.0
	var x := 320.0 - (total - 3.0) * 0.5
	var y := 10.0 + bar_h
	_text(Vector2(x, y), "Цель армии:", _small, BONE_DIM)
	y += _font.get_height(_small) + 3.0
	var btn_h := _font.get_height(_small) + pad * 1.6
	for i in PRIORITIES.size():
		var r := Rect2(x, y, widths[i], btn_h)
		if i == 1:
			draw_rect(r, PANEL_EDGE)
			draw_rect(r.grow(-1), BONE)
			_text(Vector2(x + pad, y + pad * 0.8), PRIORITIES[i], _small, PANEL)
		else:
			_panel(r)
			_text(Vector2(x + pad, y + pad * 0.8), PRIORITIES[i], _small, BONE_DIM)
		x += widths[i] + 3.0
	_draw_bottom(pad)


func _draw_bottom(pad: float) -> void:
	# bottom-left: necromancer health and mana
	var small_h := _font.get_height(_small)
	var hero := "Мортимер · ур. 3"
	var bar_w := 110.0
	var tail := maxf(_w("42/60", _small), _w("мана", _small))
	var lw := maxf(_w(hero, _big), bar_w + 6.0 + tail)
	var h := _font.get_height(_big) + small_h * 2.0 + pad * 3.0
	var top := 354.0 - h
	_panel(Rect2(6, top, lw + pad * 2.0, h))
	_text(Vector2(6 + pad, top + pad), hero, _big, BONE)
	var by := top + pad * 1.5 + _font.get_height(_big)
	draw_rect(Rect2(6 + pad, by + small_h * 0.3, bar_w, 4), PANEL_EDGE)
	draw_rect(Rect2(6 + pad, by + small_h * 0.3, bar_w * 0.7, 4), HP)
	_text(Vector2(12 + pad + bar_w, by), "42/60", _small, BONE_DIM)
	by += small_h + 2.0
	var mana := 0.55 + 0.05 * sin(_time * 2.0)
	draw_rect(Rect2(6 + pad, by + small_h * 0.3, bar_w, 4), PANEL_EDGE)
	draw_rect(Rect2(6 + pad, by + small_h * 0.3, bar_w * mana, 4), GLOW)
	_text(Vector2(12 + pad + bar_w, by), "мана", _small, BONE_DIM)
	# bottom-centre: spells with hotkeys, mana cost and one cooldown
	var slot_w := 58.0
	for s in SPELLS:
		slot_w = maxf(slot_w, _w(s, _small) + pad * 2.0)
	var slot_h := 20.0 + small_h * 2.0 + pad
	var sx := 320.0 - slot_w * 1.5 - 4.0
	for i in SPELLS.size():
		var r := Rect2(sx + i * (slot_w + 4.0), 354.0 - slot_h, slot_w, slot_h)
		_panel(r)
		_spell_icon(i, r.position + Vector2(slot_w * 0.5 - 8.0, small_h * 0.5 + 2.0))
		_text(r.position + Vector2(4, 3), str(i + 1), _small, BONE_DIM)
		_text(r.position + Vector2(pad, slot_h - small_h - 4.0), SPELLS[i], _small, BONE)
		if i == 1:
			var cd := Rect2(r.position + Vector2(1, 1), Vector2(slot_w - 2.0, (slot_h - 2.0) * 0.6))
			draw_rect(cd, Color(PANEL_EDGE, 0.7))
		else:
			var cost := "%d" % [30, 0, 45][i]
			_text(r.position + Vector2(slot_w - 4.0 - _w(cost, _small), 3), cost, _small, GLOW)


func _spell_icon(i: int, p: Vector2) -> void:
	# 16x16 pixel icons: raised skull, bone shield, miasma cloud
	match i:
		0:
			draw_rect(Rect2(p + Vector2(4, 3), Vector2(8, 7)), BONE)
			draw_rect(Rect2(p + Vector2(6, 6), Vector2(1, 1)), GLOW)
			draw_rect(Rect2(p + Vector2(9, 6), Vector2(1, 1)), GLOW)
			draw_rect(Rect2(p + Vector2(5, 10), Vector2(6, 2)), BONE_DIM)
			draw_rect(Rect2(p + Vector2(2, 13), Vector2(12, 1)), GLOW)
		1:
			draw_rect(Rect2(p + Vector2(3, 2), Vector2(10, 9)), BONE)
			draw_rect(Rect2(p + Vector2(5, 11), Vector2(6, 2)), BONE)
			draw_rect(Rect2(p + Vector2(7, 4), Vector2(2, 6)), BONE_DIM)
		2:
			draw_rect(Rect2(p + Vector2(2, 6), Vector2(12, 5)), Color(GLOW, 0.6))
			draw_rect(Rect2(p + Vector2(5, 3), Vector2(6, 3)), Color(GLOW, 0.6))
			draw_rect(Rect2(p + Vector2(4, 12), Vector2(1, 1)), GLOW)
			draw_rect(Rect2(p + Vector2(9, 13), Vector2(1, 1)), GLOW)
