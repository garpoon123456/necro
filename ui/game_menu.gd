class_name GameMenu
extends Control
## Phase 7: the game's own screens over everything — the title with the main menu, pause,
## settings and credits, in the game's pixel style. Mouse, or ↑↓ + Enter, Esc — back;
## ←→ change a setting. Settings are kept at once (Settings autoload); the rest goes to the
## owner through `chosen`: new, continue, quit, resume, restart, menu. PT-26 (#108): «Новый поход»
## asks the difficulty first (Settings.difficulty — the last one picked), then sends new.

signal chosen(id: String)

const BONE := Color("#d1ba8c")
const BONE_DIM := Color("#9c8763")
const GOLD := Color("#e8c15a")
const GLOW := Color("#4ff0d0")
const EDGE := Color("#1a1b26")
const SKY_TOP := Color("#0c0d15")
const SKY_LOW := Color("#262838")
const LAND := Color("#14151d")
const ITEM_H := 16.0
const PANEL_W := 236.0
const MARCH: Array[String] = [
	"skeleton_archer",
	"skeleton_warrior",
	"zombie",
	"skeleton_warrior",
	"bone_knight",
	"skeleton_warrior",
	"bone_rider",
	"skeleton_archer",
	"ghost",
	"skeleton_warrior",
	"ghoul",
	"abomination",
	"bone_mage",
]
const CREDITS: Array[String] = [
	"Идея, вкус и плейтесты — автор игры",
	"Дизайн, код, пиксель-арт, звук и тексты —",
	"студия агентов studioigor (Claude)",
	"",
	"Шрифт Press Start 2P — CodeMan38, SIL OFL 1.1",
	"Движок Godot Engine — MIT",
	"Звуки — процедурный синтез",
	"",
	"Музыка — Kevin MacLeod (incompetech.com):",
	"«Danse Macabre», «Netherworld Shanty», «Five Armies»,",
	"«Hall of the Mountain King», «Crusade», «Volatile Reaction»,",
	"«Curse of the Scarab», «Unholy Knight», «Teller of the Tales»,",
	"«Midnight Tale», «Prelude and Action», «Heroic Age»,",
	"«Myst on the Moor», «Village Consort», «Rites», «Black Vortex»,",
	"«Ossuary 5 - Rest».",
	"Лицензия Creative Commons: By Attribution 4.0",
	"creativecommons.org/licenses/by/4.0/",
]

var screen := ""  ## title | pause | settings | credits | difficulty
var levels: Dictionary = {}  ## kingdom.json difficulty: order and each level's title and text
var can_continue := false
var _back := ""  ## where settings and credits return to
var _sel := 0
var _font: Font
var _atlas: Texture2D
var _rows: Dictionary
var _t := 0.0


func _ready() -> void:
	_font = load("res://assets/fonts/PressStart2P.ttf")
	_atlas = load("res://assets/sprites/units.png")
	var meta: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://assets/sprites/units.json")
	)
	_rows = meta["rows"]
	var k: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://data/balance/kingdom.json")
	)
	levels = k["difficulty"]
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func show_screen(id: String) -> void:
	if id in ["settings", "credits", "difficulty"]:
		_back = screen
	screen = id
	_sel = 0
	if id == "difficulty":
		_sel = maxi(0, (levels["order"] as Array).find(Settings.difficulty))
	visible = true


func close() -> void:
	visible = false
	screen = ""


func _items() -> Array[Array]:
	match screen:
		"title":
			var out: Array[Array] = [["new", "Новый поход"]]
			if can_continue:
				out = [["continue", "Продолжить поход"], ["new", "Новый поход"]]
			(
				out
				. append_array(
					[
						["tutorial", "Обучение"],
						["bestiary", "Бестиарий"],
						["settings", "Настройки"],
						["credits", "Авторы"],
						["quit", "Выход"],
					]
				)
			)
			return out
		"pause":
			return [
				["resume", "Продолжить"],
				["settings", "Настройки"],
				["restart", "Начать поход заново"],
				["menu", "В главное меню"],
			]
		"difficulty":
			var out: Array[Array] = []
			for l in levels["order"]:
				out.append([str(l), str(levels[l]["title"])])
			out.append(["back", "Назад"])
			return out
		"settings":
			return [
				["music", "Музыка"],
				["sound", "Звуки"],
				["fullscreen", "Экран"],
				["hints", "Подсказки"],
				["back", "Назад"],
			]
	return [["back", "Назад"]]


# ---------------------------------------------------------------- input


func _input(e: InputEvent) -> void:
	if not visible:
		return
	var n := _items().size()
	if e is InputEventMouseMotion:
		var i := _item_at((e as InputEventMouseMotion).position)
		if i >= 0 and i != _sel:
			_sel = i
			Sfx.play("click", -8.0)
		return
	if e is InputEventMouseButton and e.pressed:
		var mb := e as InputEventMouseButton
		var i := _item_at(mb.position)
		if i >= 0 and mb.button_index == MOUSE_BUTTON_LEFT:
			_sel = i
			var x := mb.position.x - _value_x()  # the value's «<» lowers, the rest raises
			_activate(i, -1 if x >= 0.0 and x < 22.0 else 1)
		get_viewport().set_input_as_handled()
		return
	var key := e as InputEventKey
	if key == null or not key.pressed:
		return
	match key.physical_keycode:
		KEY_UP, KEY_W:
			_sel = (_sel + n - 1) % n
			Sfx.play("click", -8.0)
		KEY_DOWN, KEY_S:
			_sel = (_sel + 1) % n
			Sfx.play("click", -8.0)
		KEY_LEFT, KEY_A:
			_change(_items()[_sel][0], -1)
		KEY_RIGHT, KEY_D:
			_change(_items()[_sel][0], 1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if not key.echo:
				_activate(_sel, 1)
		KEY_ESCAPE:
			if not key.echo:
				_escape()
	get_viewport().set_input_as_handled()


## An item picked; a setting moves by `step` (Enter and clicks raise, «<» lowers).
func _activate(i: int, step: int) -> void:
	var id: String = _items()[i][0]
	if id in ["music", "sound", "fullscreen", "hints"]:
		_change(id, step)
		return
	Sfx.play("bones", -6.0)
	if screen == "difficulty" and id != "back":
		Settings.difficulty = id
		Settings.save()
		chosen.emit("new")
		return
	match id:
		"new":
			show_screen("difficulty")
		"settings", "credits":
			show_screen(id)
		"back":
			_escape()
		_:
			chosen.emit(id)


func _escape() -> void:
	match screen:
		"settings", "credits", "difficulty":
			screen = _back
			_sel = 0
			Sfx.play("page", -6.0)
		"pause":
			chosen.emit("resume")


func _change(id: String, step: int) -> void:
	match id:
		"music":
			Settings.music = clampf(snappedf(Settings.music + step * 0.1, 0.1), 0.0, 1.0)
		"sound":
			Settings.sound = clampf(snappedf(Settings.sound + step * 0.1, 0.1), 0.0, 1.0)
		"fullscreen":
			Settings.fullscreen = not Settings.fullscreen
		"hints":  # PT-20: the first run's hints on or off; on again — they all come back
			Settings.hints_on = not Settings.hints_on
			if Settings.hints_on:
				Settings.hints_seen.clear()
		_:
			return
	Settings.apply()
	Settings.save()
	Sfx.play("click", -4.0)


# ---------------------------------------------------------------- layout


func _origin() -> Vector2:
	if screen == "title":
		return Vector2(56, 150)
	var h := _items().size() * ITEM_H
	if screen == "credits":
		h += CREDITS.size() * 11.0 + 8.0
	if screen == "difficulty":
		h += 30.0
	return Vector2(320.0 - _pw() * 0.5 + 20.0, 180.0 - (h + 34.0) * 0.5 + 30.0)


func _item_rect(i: int) -> Rect2:
	var o := _origin()
	if screen == "credits":
		o.y += CREDITS.size() * 11.0 + 8.0
	var w := 170.0 if screen == "title" else _pw() - 40.0
	return Rect2(o.x - 6, o.y + i * ITEM_H - 4, w, ITEM_H)


## The panel is wider for the credits' long lines.
func _pw() -> float:
	return PANEL_W + 64.0 if screen == "credits" else PANEL_W


func _item_at(at: Vector2) -> int:
	for i in _items().size():
		if _item_rect(i).has_point(at):
			return i
	return -1


func _value_x() -> float:
	return _origin().x + 104.0


# ---------------------------------------------------------------- drawing


func _process(delta: float) -> void:
	if visible:
		_t += delta
		queue_redraw()


func _draw() -> void:
	if screen == "title" or _back == "title" and screen in ["settings", "credits", "difficulty"]:
		_draw_night()
	else:
		draw_rect(Rect2(0, 0, 640, 360), Color(0.03, 0.03, 0.06, 0.72))
	if screen == "title":
		_draw_title()
	else:
		_draw_panel()
	_draw_items()


## The title's picture: night over Светлодол, the capital on the hill, the army marching to it.
func _draw_night() -> void:
	for i in 24:
		var y := i * 12.0
		draw_rect(Rect2(0, y, 640, 12), SKY_TOP.lerp(SKY_LOW, i / 23.0))
	for i in 40:  # stars: fixed spots, a slow twinkle
		var p := Vector2(fmod(i * 157.3, 640.0), fmod(i * 61.7, 200.0))
		var a := 0.35 + 0.35 * sin(_t * 1.3 + i)
		draw_rect(Rect2(p, Vector2(1, 1)), Color(BONE, a))
	draw_circle(Vector2(560, 64), 20.0, BONE.darkened(0.1))
	draw_circle(Vector2(552, 58), 20.0, SKY_TOP.lerp(SKY_LOW, 4.0 / 23.0))  # crescent: that row's sky
	# the capital far away on its hill
	draw_colored_polygon(
		PackedVector2Array(
			[Vector2(380, 290), Vector2(520, 226), Vector2(640, 250), Vector2(640, 290)]
		),
		Color("#1b1c26")
	)
	for t in [[500, 196, 14, 36], [520, 210, 30, 22], [554, 190, 12, 42], [574, 214, 22, 18]]:
		draw_rect(Rect2(t[0], t[1], t[2], t[3]), Color("#101119"))
	draw_rect(Rect2(503, 190, 8, 6), Color("#101119"))
	draw_rect(Rect2(556, 184, 8, 6), Color("#101119"))
	for w in [Vector2(506, 204), Vector2(558, 200), Vector2(530, 216), Vector2(580, 222)]:
		draw_rect(Rect2(w, Vector2(2, 3)), Color(GOLD, 0.55 + 0.25 * sin(_t * 2.0 + w.x)))
	# the land and the graves
	draw_rect(Rect2(0, 290, 640, 70), LAND)
	for g in [24, 92, 176, 248, 330, 410]:
		var y := 292.0 + float(g % 7)
		draw_rect(Rect2(g, y - 9, 7, 10), Color("#2a2c38"))
		draw_rect(Rect2(g + 2, y - 12, 3, 3), Color("#2a2c38"))
	# the army marches to the right, the necromancer leads
	var step := int(_t * 4.0) % 2
	var x0 := fmod(_t * 10.0, 32.0)
	for i in MARCH.size():
		var x := 60.0 + i * 26.0 + x0 - 32.0
		_sprite(MARCH[i], Vector2(x, 300 - 32 + (i % 2) * 6), 2.0, (step + i) % 2)
	_sprite("necromancer", Vector2(60.0 + MARCH.size() * 26.0 + x0 - 8.0, 254), 3.0, step)


func _sprite(id: String, at: Vector2, scale: float, frame: int) -> void:
	var src := Rect2(frame * 16, int(_rows.get(id, 0)) * 16, 16, 16)
	draw_texture_rect_region(_atlas, Rect2(at.round(), Vector2(16, 16) * scale), src)


func _draw_title() -> void:
	_text(Vector2(44, 44), "НЕКРОМАНТ", 24, EDGE)
	_text(Vector2(40, 40), "НЕКРОМАНТ", 24, GOLD)
	_text(Vector2(42, 78), "Мортимеру отказали в лицензии.", 6, BONE)
	_text(Vector2(42, 90), "Он заберёт её сам — вместе с троном.", 6, BONE)
	_text(Vector2(8, 349), "мышь или стрелки и Enter", 5, BONE_DIM)
	_text(Vector2(560, 349), "акт I", 5, BONE_DIM)


func _draw_panel() -> void:
	var first := _item_rect(0)
	var last := _item_rect(_items().size() - 1)
	var top := first.position.y - 30.0
	if screen == "credits":
		top -= CREDITS.size() * 11.0 + 8.0
	var more := 30.0 if screen == "difficulty" else 0.0  # the level's text under the items
	var b := Rect2(320.0 - _pw() * 0.5, top, _pw(), last.end.y - top + 10.0 + more)
	Frame.panel(self, b, "stone", 2)  # PT-26 (#109): bone, skulls and candles
	var title: String = (
		{"pause": "Пауза", "settings": "Настройки", "credits": "Авторы", "difficulty": "Сложность"}
		. get(screen, "")
	)
	_text(Vector2(b.position.x + 14, b.position.y + 10), title, 8, GOLD)
	if screen == "difficulty" and _sel < (levels["order"] as Array).size():
		var text := str(levels[levels["order"][_sel]]["text"])
		var y := last.end.y + 6.0
		for line in _wrap(text, b.size.x - 28.0, 5):
			_text(Vector2(b.position.x + 14, y), line, 5, BONE_DIM)
			y += 9.0
	if screen == "credits":
		for i in CREDITS.size():
			var y := b.position.y + 30 + i * 11.0
			_text(Vector2(b.position.x + 14, y), CREDITS[i], 5, BONE)


func _draw_items() -> void:
	var items := _items()
	var mouse := get_local_mouse_position()
	for i in items.size():
		var r := _item_rect(i)
		var on := i == _sel
		var id: String = items[i][0]
		var c := GOLD if on else BONE
		if on:
			draw_rect(Rect2(r.position + Vector2(8, 1), r.size - Vector2(8, 2)), Color(GOLD, 0.07))
			var m := r.position + Vector2(0, 4)
			draw_colored_polygon(
				PackedVector2Array([m, m + Vector2(4, 4), m + Vector2(0, 8)]),
				GLOW if r.has_point(mouse) else GOLD
			)
		var size := 8 if screen == "title" else 6
		_text(r.position + Vector2(10, 4), str(items[i][1]), size, c)
		var v := _value(id)
		if v != "":
			_text(Vector2(_value_x(), r.position.y + 4), v, 6, c)


func _value(id: String) -> String:
	match id:
		"music":
			return _bar(Settings.music)
		"sound":
			return _bar(Settings.sound)
		"fullscreen":
			return "< полный >" if Settings.fullscreen else "<  окно  >"
		"hints":
			return "<   вкл   >" if Settings.hints_on else "<  выкл  >"
	return ""


func _bar(v: float) -> String:
	return "< %3d%% >" % int(round(v * 100.0))


## Words into lines no wider than `w` at `size`.
func _wrap(s: String, w: float, size: int) -> Array[String]:
	var out: Array[String] = [""]
	for word in s.split(" "):
		var next := (out[-1] + " " + word).strip_edges()
		if _font.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > w and out[-1] != "":
			out.append(word)
		else:
			out[-1] = next
	return out


func _text(p: Vector2, s: String, size: int, c: Color) -> void:
	draw_string(_font, p + Vector2(0, size), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
