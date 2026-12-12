extends "res://scenes/gyms/act_gym.gd"
## PT-24 (#99): the second lesson, after the battle one — the map, one battle
## and the hiring screen of a real run on a fixed kingdom; every step waits for the player.
## Steps: content/tutorial/map.json + hire.json. The player's save and unlocks stay untouched.
## Back to the menu at the end (menu_requested).

const MAP_PATH := "res://content/tutorial/map.json"
const HIRE_PATH := "res://content/tutorial/hire.json"

var _cfg: Dictionary
var _steps: Array = []
var _at := 0
var _clicked := false
var _flash := 0.0  ## the panel blinks when the player clicks where the lesson does not go yet
var _won_once := false
var _lost := false
var _lesson: Control


func _ready() -> void:
	_cfg = JSON.parse_string(FileAccess.get_file_as_string(MAP_PATH))
	_steps = (_cfg["steps"] as Array).duplicate()
	_steps.append_array(JSON.parse_string(FileAccess.get_file_as_string(HIRE_PATH))["steps"])
	game = true
	abilities_on = true
	spells_on = true
	super()
	var layer := CanvasLayer.new()
	layer.layer = 5  # over the map and the screens, under the game's menu
	add_child(layer)
	_lesson = Control.new()
	_lesson.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lesson.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lesson.draw.connect(_draw_panel)
	layer.add_child(_lesson)
	Metrics.log_event("tutorial run start")


## The same kingdom every time.
func _ensure_run() -> void:
	var fresh := run == null
	super()
	if fresh:
		_run_seed = int(_cfg["seed"])


## The first battles are a lesson's: their garrisons are smaller (the map shows the real number).
func _new_kingdom() -> void:
	super()
	for id in kingdom.regions.size():
		var r: Dictionary = kingdom.regions[id]
		if kingdom.can_attack(id) and r["type"] == "battle":
			var g: Dictionary = r["garrison"]
			for k in g:
				g[k] = maxi(1, int(round(int(g[k]) * float(_cfg["garrison_mul"]))))


func _show_intro() -> void:
	pass  # the opening cutscene belongs to the real run


func _save() -> void:
	pass  # the player's saved run stays as it is


func unlock(_when: String) -> void:
	pass  # a lesson opens nothing between runs


func _teach() -> void:
	pass  # the lesson's panel teaches here, not the hints


func _start_kit() -> void:
	run.kit = "base"


## Only a battle, and only on its step.
func _pick(id: int) -> void:
	if id < 0:
		return
	if _wait() != "battle" or str(kingdom.regions[id]["type"]) != "battle":
		Sfx.play("deny", -8.0)
		_flash = 0.6
		return
	super(id)


func _after_battle(winner: int) -> void:
	if winner == 1:  # no obituary and no end card: the lesson's last word
		_lost = true
		_at = _steps.size() - 1
		Metrics.log_event("tutorial run: battle lost")
		return
	super(winner)


func _step_of(wait: String) -> int:
	for i in _steps.size():
		if str(_steps[i]["wait"]) == wait:
			return i
	return _steps.size()


func _wait() -> String:
	return str(_steps[_at]["wait"]) if _at < _steps.size() else ""


## Something else asks for the player now (a pick, a dialog): the lesson waits under it.
func _busy() -> bool:
	return _dialog.visible or _cut.visible or _reward.visible


func _unhandled_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	var key := e as InputEventKey
	var go := mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	go = go or key != null and key.pressed and not key.echo and key.physical_keycode == KEY_ENTER
	if go and not _busy() and _wait() in ["click", "done"]:
		_clicked = true
		get_viewport().set_input_as_handled()
		return
	super(e)


func _process(delta: float) -> void:
	super(delta)
	_flash = maxf(0.0, _flash - delta)
	if _lesson != null:
		_lesson.queue_redraw()
	if _at >= _steps.size() or _busy():
		_clicked = false
		return
	if _won_once and _map.visible and _at < _step_of("map"):  # «Дальше» before the steps
		_at = _step_of("map")
	var done := false
	match _wait():
		"click":
			done = _clicked
		"battle":
			done = _target >= 0 and not _map.visible
		"won":
			done = _screen.visible
			_won_once = _won_once or done
		"hire":
			done = not run.bought.is_empty()
		"map":
			done = _map.visible
		"done":
			if _clicked:
				Metrics.log_event("tutorial run done")
				menu_requested.emit()
	_clicked = false
	if done:
		_at += 1
		Sfx.play("level", -6.0)


## The lesson's panel: over the map's top, under the pick's cards, under the hiring box.
func _draw_panel() -> void:
	if _at >= _steps.size() or _busy():
		return
	var text := str(_cfg["lost"]) if _lost else str(_steps[_at]["text"])
	var h := Rich.height(_font, text, 384.0, 6)
	var y := 300.0 - h - 22.0  # in battle: over the spells, the chips at the top stay seen
	var x := 120.0
	if _before_start():
		x = 232.0  # PT-27: right of the undead's blocks, over the placement's panel
	if _reward.visible:
		y = 246.0
	elif _screen.visible:
		y = 290.0
	elif _map.visible:
		y = 40.0
	var r := Rect2(x, y, 400, 22.0 + h)
	var edge := GOLD if fmod(_flash, 0.2) > 0.1 else GLOW
	_lesson.draw_rect(r.grow(1), edge)
	Frame.fill(_lesson, r, "parchment")  # PT-26 (#109): a lesson is a note
	var head := "Урок: карта и найм · шаг %d из %d" % [_at + 1, _steps.size()]
	_line(r.position + Vector2(8, 5), head, GLOW)
	if _wait() in ["click", "done"]:
		var more := "ЛКМ или Enter — дальше" if _wait() == "click" else "ЛКМ или Enter — в меню"
		var mw := _font.get_string_size(more, HORIZONTAL_ALIGNMENT_LEFT, -1, 5).x
		_line(Vector2(r.end.x - 8.0 - mw, r.position.y + 5.0), more, BONE_DIM)
	Rich.draw(_lesson, _font, r.position + Vector2(8, 22), text, 384.0, 6, BONE)
	if not _lost:
		_draw_focus(_steps[_at], r)


## PT-25 (#103): what the step wants — framed, ringed or pointed at, and the key to press.
func _draw_focus(s: Dictionary, panel: Rect2) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var key := str(s.get("key", ""))
	match str(s.get("focus", "")):
		"army":
			Focus.ring(_lesson, _map.screen_center(kingdom.here), 14.0, t)
		"targets", "battle_targets":
			var battles := str(s["focus"]) == "battle_targets"
			for id in kingdom.regions.size():
				var type := str(kingdom.regions[id]["type"])
				if kingdom.can_attack(id) and (not battles or type == "battle"):
					Focus.ring(_lesson, _map.screen_center(id), 15.0, t)
		"legend":
			Focus.frames(_lesson, [Rect2(4, 326, 632, 19)], t)
		"status":
			Focus.frames(_lesson, [Rect2(6, 4, 628, 13)], t)
		"cards":
			var rects: Array = []
			for i in _reward.cards.size():
				rects.append(_reward.card_rect(i))
			Focus.frames(_lesson, rects, t)
		"battle":
			if _before_start():
				Focus.frames(_lesson, placement_rects(), t)
				key = "Пробел"
			elif sim.winner < 0:
				var c := _humans_center()
				if c != Vector2.INF:
					Focus.ring(_lesson, c, 30.0, t)
				key = "ЛКМ"
		"souls":
			Focus.frames(_lesson, [Rect2(126, 79, 388, 12)], t)
		"rows":
			var rects: Array = []
			for i in run.known.size():
				rects.append(_screen.row_rect(i))
			Focus.frames(_lesson, rects, t)
		"army_line":
			Focus.frames(_lesson, [Rect2(126, 93, 388, 20)], t)
		"next":
			Focus.frames(_lesson, [_screen.next_rect()], t)
	if key != "":
		var y := panel.end.y + 5.0
		if y + 16.0 > 316.0:  # no room under the panel: over it
			y = panel.position.y - 21.0
		Focus.keycap(_lesson, _font, Vector2(320, y), key, t)


func _humans_center() -> Vector2:
	var sum := Vector2.ZERO
	var n := 0
	for i in sim.pos.size():
		if sim.side[i] == 1 and sim.state[i] <= BattleSim.State.ROUT:
			sum += sim.pos[i]
			n += 1
	return sum / n - Vector2(0, 8) if n > 0 else Vector2.INF


func _line(p: Vector2, s: String, c: Color) -> void:
	_lesson.draw_string(_font, p + Vector2(0, 5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, c)
