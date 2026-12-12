extends "res://scenes/gyms/battle_gym.gd"
## PT-20 (decision #82): «Обучение» from the main menu — one small battle taught step by step:
## look around, the scouts and the formation, Space, the lightning, two spells, the pause card,
## the win. Every step waits for the player to do it (a click goes on where there is nothing to
## do). Steps: content/tutorial/battle.json. At the end menu_requested: the game goes on to the
## second lesson, the map and hiring (scenes/tutorial_run.tscn).

signal menu_requested

const STEPS_PATH := "res://content/tutorial/battle.json"

var _steps: Array = []
var _at := 0
var _bolts := 0
var _clicked := false
var _paused_once := false
var _cfg: Dictionary
var _flash := 0.0  ## PT-21: the step's panel blinks when the player jumps ahead of it


func _ready() -> void:
	_cfg = JSON.parse_string(FileAccess.get_file_as_string(STEPS_PATH))
	_steps = _cfg["steps"]
	game = true
	abilities_on = true
	spells_on = true
	super()
	tuning = tuning.duplicate()  # the lesson runs at a calm pace, the game's tuning stays
	tuning.pace = int(_cfg["pace"])
	_restart()
	Music.play("battle")
	Metrics.log_event("tutorial start")


func _army() -> Dictionary:
	return (_cfg["army"] as Dictionary).duplicate(true)


func _spell_config() -> Dictionary:
	var c: Dictionary = _spell_cfg.duplicate(true)
	c["known"] = _cfg["spells"]
	c["mana"]["start"] = float(_cfg["mana"])
	return c


func _lightning(at: Vector2) -> void:
	var was := _bolt_cd
	super(at)
	if _bolt_cd > was:
		_bolts += 1


func _after_battle(_winner: int) -> void:
	while _at < _steps.size() - 1:  # the battle is over: straight to the last word
		_at += 1
	Metrics.log_event("tutorial battle over")


func _unhandled_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	var key := e as InputEventKey
	var go := mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	go = go or key != null and key.pressed and not key.echo and key.physical_keycode == KEY_ENTER
	if go and _wait() in ["click", "done"]:
		_clicked = true
		get_viewport().set_input_as_handled()
		return
	var space := key != null and key.pressed and not key.echo and key.physical_keycode == KEY_SPACE
	if space and _before_start() and _at < _step_of("start"):  # PT-21: the lesson goes first
		Sfx.play("deny", -6.0)
		_flash = 0.6
		get_viewport().set_input_as_handled()
		return
	if space and sim.time > 0.0:
		_paused_once = _paused_once or running  # Space now pauses: the card step
	super(e)


func _step_of(wait: String) -> int:
	for i in _steps.size():
		if str(_steps[i]["wait"]) == wait:
			return i
	return _steps.size()


func _wait() -> String:
	return str(_steps[_at]["wait"]) if _at < _steps.size() else ""


func _process(delta: float) -> void:
	super(delta)
	_flash = maxf(0.0, _flash - delta)
	if _at >= _steps.size():
		return
	if sim.time > 0.0 and _at <= _step_of("start"):  # the battle runs: the steps before it are past
		_at = _step_of("start") + 1
		return
	var done := false
	match _wait():
		"click":
			done = _clicked
		"formation":
			done = placed > 0
		"start":
			done = running and sim.time > 0.0
		"bolts":
			done = _bolts >= int(_steps[_at].get("n", 3))
		"cast":
			var id := str(_steps[_at]["spell"])
			done = spells != null and int(spells.casts.get(id, 0)) > 0
		"pause":
			done = _paused_once and running
		"done":
			if _clicked:
				Metrics.log_event("tutorial done")
				menu_requested.emit()
	_clicked = false
	if done:
		_at += 1
		Sfx.play("level", -6.0)


## The lesson's panel over the field: the step and what to do now.
func _draw_hud() -> void:
	super()
	if _at >= _steps.size():
		return
	var s: Dictionary = _steps[_at]
	var text := str(s["text"])
	var h := Rich.height(_font, text, 384.0, 6)
	var r := Rect2(120, 30, 400, 22.0 + h)
	var edge := GOLD if fmod(_flash, 0.2) > 0.1 else GLOW
	_hud.draw_rect(r.grow(1), edge)
	Frame.fill(_hud, r, "parchment")  # PT-26 (#109): a lesson is a note
	var head := "Обучение · шаг %d из %d" % [_at + 1, _steps.size()]
	_text(r.position + Vector2(8, 5), head, 5, GLOW)
	if _wait() in ["click", "done"]:
		var more := "ЛКМ или Enter — дальше" if _wait() == "click" else "ЛКМ или Enter — дальше"
		var mw := _font.get_string_size(more, HORIZONTAL_ALIGNMENT_LEFT, -1, 5).x
		_text(Vector2(r.end.x - 8.0 - mw, r.position.y + 5.0), more, 5, BONE_DIM)
	Rich.draw(_hud, _font, r.position + Vector2(8, 22), text, 384.0, 6, BONE)
	_draw_focus(s, r)


## PT-25 (#103): what the step wants — framed, ringed or pointed at, and the key to press.
func _draw_focus(s: Dictionary, panel: Rect2) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var focus := str(s.get("focus", ""))
	if focus == "necro" and sim.necro_id >= 0:
		Focus.ring(_hud, sim.pos[sim.necro_id] - Vector2(0, 8), 13.0, t)
	elif focus == "formations" and _before_start():
		Focus.frames(_hud, placement_rects(), t)
	elif focus == "enemies":
		var c := crowd(1, panel.grow(34.0))
		if c != Vector2.INF:
			Focus.ring(_hud, c, 30.0, t)
	elif focus.begins_with("spell:"):
		var i := spells.known.find(focus.trim_prefix("spell:")) if spells != null else -1
		if i >= 0:
			Focus.frames(_hud, [_bar.slot_rect(i)], t)
	if s.has("key"):
		Focus.keycap(_hud, _font, Vector2(320, panel.end.y + 5.0), str(s["key"]), t)


## PT-27: where a side's living units crowd thickest (the user: the ring «ни на что не
## показывает» — the middle of two groups is empty ground), clear of `avoid` (the lesson's panel)
## when a crowd stands elsewhere; INF — nobody left.
func crowd(side: int, avoid: Rect2) -> Vector2:
	var ids: Array[int] = []
	for i in sim.pos.size():
		if sim.side[i] == side and sim.state[i] <= BattleSim.State.ROUT and i != sim.necro_id:
			ids.append(i)
	var best := Vector2.INF
	var most := -1
	for i in ids:
		var sum := Vector2.ZERO
		var n := 0
		for j in ids:
			if sim.pos[i].distance_squared_to(sim.pos[j]) < 900.0:  # within 30 px
				sum += sim.pos[j]
				n += 1
		var c := sum / n - Vector2(0, 8)
		var score := n - (1000 if avoid.has_point(c) else 0)
		if score > most:
			most = score
			best = c
	return best


## The start box is the lesson's: only the placement's panel under it.
func _start_lines() -> Array:
	return ["Учебный бой", "Пробел — начать бой"]
