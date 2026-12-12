extends GutTest
## Decision #75: a recorded battle, saved and read back, replays the same — the same seed, the same
## lightning strikes on the same steps, a step length change (×2) — or the player's replay lies.

const ARMY := {
	"undead": {"necromancer": 1, "skeleton_warrior": 40, "skeleton_archer": 12, "zombie": 6},
	"humans": {"militia": 30, "archer": 10, "footman": 6},
}


func _sim() -> BattleSim:
	var sim := BattleSim.new()
	sim.setup(
		JSON.parse_string(FileAccess.get_file_as_string("res://data/balance/units.json")),
		ARMY.duplicate(true),
		load("res://data/tuning/battle.tres"),
		23
	)
	return sim


func _fight(sim: BattleSim, rec: BattleRecord, replay: bool) -> void:
	for t in 1800:  # up to 30 s of a battle at 60 steps a second
		var dt := 1.0 / 60.0 if t < 900 else 2.0 / 60.0  # ×2 halfway
		if replay:
			for m in rec.due():
				sim.strike(Vector2(m[2], m[3]), 30.0, 40.0)
			dt = rec.step_dt()
		else:
			rec.step_len(dt)
			if t % 240 == 120:  # the player strikes the human front now and then
				var at := Vector2(420.0 - t * 0.05, 180.0 + (t % 7) * 9.0)
				sim.strike(at, 30.0, 40.0)
				rec.add(["bolt", at.x, at.y])
		sim.step(dt)
		rec.steps += 1
		if sim.winner >= 0:
			return


func test_a_saved_record_replays_the_same_battle() -> void:
	var played := _sim()
	var rec := BattleRecord.new()
	_fight(played, rec, false)
	var text := JSON.stringify(rec.to_dict(), "", false, true)
	var again := _sim()
	_fight(again, BattleRecord.from_dict(JSON.parse_string(text)), true)
	assert_eq(again.time, played.time, "the same length")
	assert_eq(again.killed, played.killed, "the same dead")
	assert_eq(again.pos, played.pos, "everyone where they were")
