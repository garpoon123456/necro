extends Node
## The game's music: Music.play("map") crossfades to that place's track (data/audio/music.json),
## the same place again changes nothing; Music.stop() fades out. PT-22: a place has a list of
## tracks — each time it comes back, the next one (the battles take turns). Two players on the
## Music bus, so its volume is the player's setting. Plays on through the pause menu.

const PATH := "res://data/audio/music.json"
const SILENT := -60.0

var current := ""  ## the place playing now, "" — silence
var _cfg: Dictionary
var _players: Array[AudioStreamPlayer] = []
var _front := 0
var _tween: Tween
var _turn := {}  ## place → how many times it has played (its next track)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cfg = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.volume_db = SILENT
		add_child(p)
		_players.append(p)


func play(place: String) -> void:
	if place == current:
		return
	if place == "":
		stop()
		return
	var tracks: Dictionary = _cfg["tracks"]
	if not tracks.has(place):
		return
	current = place
	Metrics.log_event("music: %s" % place)
	var t: Dictionary = tracks[place]
	var files: Array = t.get("files", [t.get("file", "")])
	var n := int(_turn.get(place, 0))
	_turn[place] = n + 1
	var stream: AudioStream = load(str(files[n % files.size()]))
	if "loop" in stream:
		stream.set("loop", true)
	var old := _players[_front]
	_front = 1 - _front
	var new := _players[_front]
	new.stream = stream
	new.volume_db = SILENT
	new.play()
	_fade(old, new, float(t.get("volume_db", 0.0)))


func stop() -> void:
	if current == "":
		return
	current = ""
	Metrics.log_event("music: stop")
	_fade(_players[_front], null, 0.0)


func _fade(out: AudioStreamPlayer, into: AudioStreamPlayer, to_db: float) -> void:
	if _tween != null:
		_tween.kill()
	var s := float(_cfg["fade"])
	_tween = create_tween().set_parallel()
	if out.playing:
		_tween.tween_property(out, "volume_db", SILENT, s)
	if into != null:
		_tween.tween_property(into, "volume_db", to_db, s).set_trans(Tween.TRANS_SINE)
	_tween.chain().tween_callback(func() -> void: out.stop())
