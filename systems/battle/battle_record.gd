class_name BattleRecord
extends RefCounted
## A battle the player fought, for a replay (decision #75). The battle is deterministic: the same
## start (the run saved at the moment the battle began, its seed) and the same player's moves on
## the same physics steps give the same battle. Moves: [step, "dt", delta] — the step length from
## then on (×2 changes it), [step, "cast", id, x, y], [step, "bolt", x, y]. A move on step n came
## before the n-th step of the sim, as the player's input comes before the physics.

var start := {}  ## what the game needs to set the battle up again (the act gym's own)
var moves: Array = []
var result := {}  ## how it ended, to check a replay against
var steps := 0  ## sim steps taken so far
var _dt := -1.0
var _next := 0  ## replaying: the first move not applied yet


func add(move: Array) -> void:
	moves.append([steps] + move)


## Recording: the length of the step about to be taken (kept only when it changes).
func step_len(delta: float) -> void:
	if not is_equal_approx(delta, _dt):
		_dt = delta
		add(["dt", delta])


## Replaying: the moves due before the next step; the step's length is in step_dt().
func due() -> Array:
	var out := []
	while _next < moves.size() and int(moves[_next][0]) <= steps:
		var m: Array = moves[_next]
		_next += 1
		if m[1] == "dt":
			_dt = float(m[2])
		else:
			out.append(m)
	return out


func step_dt() -> float:
	return _dt


func to_dict() -> Dictionary:
	return {"start": start, "moves": moves, "result": result, "steps": steps}


static func from_dict(d: Dictionary) -> BattleRecord:
	var r := BattleRecord.new()
	r.start = d["start"]
	r.moves = d["moves"]
	r.result = d.get("result", {})
	return r


func save(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(to_dict(), "", false, true))  # full precision: the same steps
