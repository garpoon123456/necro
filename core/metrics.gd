extends Node
## Numbers the capture tool writes into metrics.json ("game" section).
## In the game (decision #75) every event also goes to the playtest journal:
## user://playtest/<launch time>/journal.txt, a line per event with the minutes since the launch.
## F8 marks (screenshots) and battle records (battle_NN.json, for a replay) go to the same folder.
## --journal opens it in a gym or a bot run too.

var completed := false
var score := 0
var events: Array[String] = []
var units := 0
var journal_dir := ""  ## the playtest folder of this launch; "" — no journal (gyms, bots, captures)
var _trace := OS.get_cmdline_user_args().has("--trace")  ## print events as they happen
var _journal: FileAccess
var _t0 := 0
var _files := {}  ## kind → how many files of it were written this launch


func _ready() -> void:
	if OS.get_cmdline_user_args().has("--journal"):  # a gym or a bot run with a journal too
		open_journal()


func log_event(text: String) -> void:
	events.append(text)
	if _trace:
		print("[trace] ", text)
	if _journal != null:
		var s := (Time.get_ticks_msec() - _t0) / 1000
		_journal.store_line("%02d:%02d  %s" % [s / 60, s % 60, text])
		_journal.flush()  # a crash or a closed window keeps everything before it


## The game opens the journal at launch; the gyms and the measuring bots never do.
func open_journal() -> void:
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	journal_dir = "user://playtest/" + stamp
	DirAccess.make_dir_recursive_absolute(journal_dir)
	_journal = FileAccess.open(journal_dir.path_join("journal.txt"), FileAccess.WRITE)
	_t0 = Time.get_ticks_msec()
	log_event("launch %s, seed %d" % [Time.get_datetime_string_from_system(), Rng.gen.seed])


## A new file in the playtest folder: mark_01.png, battle_03.json… "" without a journal.
func next_file(kind: String, ext: String) -> String:
	if journal_dir == "":
		return ""
	_files[kind] = int(_files.get(kind, 0)) + 1
	return journal_dir.path_join("%s_%02d.%s" % [kind, _files[kind], ext])


func to_dict() -> Dictionary:
	return {
		"completed": completed,
		"score": score,
		"events": events,
		"units": units,
		"fps": Engine.get_frames_per_second(),
	}
