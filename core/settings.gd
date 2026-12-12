extends Node
## The player's settings: music and sound volume (separate buses), fullscreen; and which
## teaching hints this player has already seen (each shows once).
## Kept in user://settings.cfg and applied at launch, so they survive a restart.

const PATH := "user://settings.cfg"

var music := 0.7  ## 0..1
var sound := 0.8  ## 0..1
var fullscreen := false:
	set(v):
		fullscreen = v
		_saved_fullscreen = null
var hints_seen: Array[String] = []
var hints_on := true  ## PT-20: the first run's teaching hints (Настройки → Подсказки)
var difficulty := "medium"  ## PT-26 (#108): the last level picked for a new run
## PT-30: a launch with "-- --windowed" or a tool's (--script: captures) stays in a window; the
## player's own choice is written back as it was unless they switch it in this launch.
var _saved_fullscreen: Variant = null


func _ready() -> void:
	for bus in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	var f := ConfigFile.new()
	if f.load(PATH) == OK:
		music = clampf(float(f.get_value("audio", "music", music)), 0.0, 1.0)
		sound = clampf(float(f.get_value("audio", "sound", sound)), 0.0, 1.0)
		fullscreen = bool(f.get_value("display", "fullscreen", fullscreen))
		hints_on = bool(f.get_value("tutorial", "on", hints_on))
		difficulty = str(f.get_value("run", "difficulty", difficulty))
		for h in f.get_value("tutorial", "seen", []):
			hints_seen.append(str(h))
	if OS.get_cmdline_user_args().has("--windowed") or OS.get_cmdline_args().has("--script"):
		var was := fullscreen
		fullscreen = false
		_saved_fullscreen = was
	apply()


func apply() -> void:
	_volume("Music", music)
	_volume("SFX", sound)
	var mode := DisplayServer.window_get_mode()
	if fullscreen and mode != DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not fullscreen and mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


func save() -> void:
	var f := ConfigFile.new()
	f.set_value("audio", "music", music)
	f.set_value("audio", "sound", sound)
	var full: bool = fullscreen if _saved_fullscreen == null else _saved_fullscreen
	f.set_value("display", "fullscreen", full)
	f.set_value("tutorial", "seen", hints_seen)
	f.set_value("tutorial", "on", hints_on)
	f.set_value("run", "difficulty", difficulty)
	f.save(PATH)


func _volume(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_mute(i, v <= 0.0)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.001)))
