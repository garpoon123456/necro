extends Node
## The game: the title and main menu → the act (scenes/gyms/act_gym.tscn as is, in game mode)
## ⇄ pause (Esc, or the window losing focus) → the act's own end card → a new run or the menu.
## «Продолжить поход» — the run saved on the map (SaveGame).
## Playtest (decision #75): the journal of this launch (Metrics), F8 — a mark: a screenshot of the
## moment into the journal's folder, for the agent to look at after the playtest.

const ACT := preload("res://scenes/gyms/act_gym.tscn")
const TUTORIAL := preload("res://scenes/tutorial.tscn")
const TUTORIAL_RUN := preload("res://scenes/tutorial_run.tscn")  ## PT-24: the map and hiring

var act: Node
var _menu: GameMenu
var _mark: Label  ## «Отметка N» after F8, fades out
var _f8 := false  ## F8 held in the last frame
var _codex: Codex  ## PT-24 (M20): the bestiary from the main menu


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	TuningPanel.set_process_input(false)  # the gyms' panel is not part of the game
	var layer := CanvasLayer.new()
	layer.layer = 90  # over the act's own screens
	add_child(layer)
	_menu = GameMenu.new()
	layer.add_child(_menu)
	_menu.chosen.connect(_on_chosen)
	_mark = Label.new()
	_mark.add_theme_font_override("font", load("res://assets/fonts/PressStart2P.ttf"))
	_mark.add_theme_font_size_override("font_size", 8)
	_mark.add_theme_color_override("font_color", Color("#4ff0d0"))
	_mark.add_theme_color_override("font_outline_color", Color("#1a1b26"))
	_mark.add_theme_constant_override("outline_size", 4)
	_mark.position = Vector2(8, 4)
	_mark.modulate.a = 0.0
	layer.add_child(_mark)
	_codex = Codex.new()
	layer.add_child(_codex)
	if not OS.get_cmdline_args().has("res://tools/capture.gd"):  # a capture is not a playtest
		Metrics.open_journal()
	_title()


func _title() -> void:
	_drop_act()
	_menu.can_continue = SaveGame.exists()
	_menu.show_screen("title")
	Music.play("menu")


func _start(resume: Dictionary) -> void:
	_drop_act()
	act = ACT.instantiate()
	act.process_mode = Node.PROCESS_MODE_PAUSABLE
	act.set("game", true)
	act.set("resume", resume)
	act.set("difficulty", Settings.difficulty)  # PT-26 (#108): a new run's; a saved run keeps its
	act.connect("menu_requested", _title)
	add_child(act)
	move_child(act, 0)
	_menu.close()


func _lesson(scene: PackedScene, after: Callable) -> void:
	_drop_act()
	act = scene.instantiate()
	act.process_mode = Node.PROCESS_MODE_PAUSABLE
	act.connect("menu_requested", after)
	add_child(act)
	move_child(act, 0)
	_menu.close()


func _lesson_run() -> void:
	_lesson(TUTORIAL_RUN, _title)


func _drop_act() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0  # a battle may have left ×2 on
	if act != null:
		act.queue_free()
		act = null


func _pause() -> void:
	if act == null or _menu.visible:
		return
	Metrics.log_event("pause menu")
	get_tree().paused = true
	_menu.show_screen("pause")


func _on_chosen(id: String) -> void:
	match id:
		"new", "restart":
			_start({})
		"continue":
			_start(SaveGame.read())
		"tutorial":  # PT-20: the lesson battle, then (PT-24) the map and hiring, then the title
			_lesson(TUTORIAL, _lesson_run)
		"bestiary":  # PT-24 (M20): what was met so far and the unlocks between runs
			_codex.tuning = load("res://data/tuning/battle.tres")
			var cfg: Dictionary = JSON.parse_string(
				FileAccess.get_file_as_string("res://data/balance/spells.json")
			)
			_codex.spells = cfg["spells"]
			_codex.rewards = null
			_codex.locked = true
			_codex.seen = MetaSave.list("seen")
			_codex.unlocks = JSON.parse_string(
				FileAccess.get_file_as_string("res://data/balance/unlocks.json")
			)
			_codex.opened = MetaSave.list("unlocks")
			_codex.visible = true
			_menu.close()
			Sfx.play("page", -4.0)
			Metrics.log_event("bestiary open")
		"resume":
			_menu.close()
			get_tree().paused = false
		"menu":
			_title()
		"quit":
			Metrics.log_event("quit from the menu")
			get_tree().quit()


## F8 anywhere (the menu, a pause, a battle, a dialog): the screen as it is now goes into the
## playtest folder. Polled, not an input event: the menus and the act take their keys first.
func _process(_delta: float) -> void:
	var down := Input.is_physical_key_pressed(KEY_F8)
	if down and not _f8:
		_take_mark()
	_f8 = down


func _take_mark() -> void:
	var path := Metrics.next_file("mark", "png")
	if path == "":
		return
	get_viewport().get_texture().get_image().save_png(path)
	Metrics.log_event("F8 %s" % path.get_file())
	Sfx.play("click", -6.0)
	_mark.text = "Отметка %s сохранена" % path.get_file().get_basename().trim_prefix("mark_")
	_mark.modulate.a = 1.0
	var t := create_tween()
	t.tween_interval(1.2)
	t.tween_property(_mark, "modulate:a", 0.0, 0.6)


func _input(e: InputEvent) -> void:
	if _codex == null or not _codex.visible:
		return
	var key := e as InputEventKey
	if key != null and key.pressed and not key.echo:
		if key.physical_keycode in [KEY_ESCAPE, KEY_I, KEY_ENTER]:
			_codex.visible = false
			_title()
	elif e is InputEventMouseButton and e.pressed:
		_codex.click((e as InputEventMouseButton).position)
	get_viewport().set_input_as_handled()


func _unhandled_input(e: InputEvent) -> void:
	var key := e as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_ESCAPE:
		_pause()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_pause()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		Metrics.log_event("window closed")
