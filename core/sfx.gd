extends Node
## The one place all game sounds go through: Sfx.play("hit").
## A small pool of players, slight pitch jitter, and a per-sound rate limit so a
## battle of hundreds doesn't turn into noise.

const DIR := "res://assets/sfx/%s.wav"
const POOL := 12
const MIN_GAP := {
	"hit": 0.045,
	"bow": 0.06,
	"bones": 0.07,
	"thud": 0.08,
	"rout": 0.25,
	"zap": 0.05,
	"rise": 0.12,
	"roar": 0.3,
	"holy": 0.3,
	"click": 0.03,
	"coin": 0.1,
	"drum": 0.3,
	"stamp": 0.2,
	"deny": 0.15,
	"page": 0.1,
	"level": 0.5,
	"win": 0.5,
	"toll": 0.5
}

var muted := false
var _players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _last: Dictionary = {}
var _next := 0


func _ready() -> void:
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		p.bus = "SFX"  # its volume is in the settings
		add_child(p)
		_players.append(p)


func play(sound: String, volume_db := 0.0) -> void:
	if muted:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last.get(sound, -1.0)) < float(MIN_GAP.get(sound, 0.05)):
		return
	_last[sound] = now
	if not _streams.has(sound):
		_streams[sound] = load(DIR % sound)
	var p := _players[_next]
	_next = (_next + 1) % POOL
	p.stream = _streams[sound]
	p.pitch_scale = Rng.randf_range(0.9, 1.12)
	p.volume_db = -6.0 + volume_db
	p.play()
