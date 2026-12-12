extends GutTest
## Phase 7: a saved run comes back exactly — army, souls, gold, relics, the land and what was taken.

const PATH := "user://test_run.json"


func _json(p: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(p))


func after_each() -> void:
	SaveGame.clear(PATH)


func test_run_round_trip() -> void:
	var roster := _json("res://data/balance/units.json")
	var run := ArmyRun.new()
	run.setup(_json("res://data/balance/run.json"), roster)
	var rewards := RunRewards.new()
	rewards.setup(_json("res://data/balance/rewards.json"), run)
	var kcfg := _json("res://data/balance/kingdom.json")
	var kingdom := Kingdom.new()
	kingdom.generate(kcfg, 1234567)
	var events := RunEvents.new()
	events.setup(_json("res://content/events/act1.json"), run, rewards, kingdom)
	# a run some moves in
	run.army["skeleton_warrior"] = 37
	run.souls = 19
	rewards.take({"kind": "unit", "id": "zombie"})
	rewards.take({"kind": "relic", "id": "skull"})
	rewards.take({"kind": "relic", "id": "cup"})
	rewards.take({"kind": "learn", "id": "raise"})
	rewards.take({"kind": "learn", "id": "miasma"})
	rewards.take({"kind": "spell", "id": "raise", "opt": "raise_rows"})
	rewards.gold = 85
	rewards.wins = 3
	rewards.grow()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var seen := str(events.next_event(rng)["id"])
	for id in kingdom.regions.size():
		if kingdom.can_attack(id):
			kingdom.conquer(id)
			break
	kingdom.capital_mul = 0.85
	SaveGame.write(
		{
			"run": run.to_save(),
			"rewards": rewards.to_save(),
			"kingdom": kingdom.to_save(),
			"events": events.to_save()
		},
		PATH
	)

	var d := SaveGame.read(PATH)
	assert_false(d.is_empty(), "the save reads back")
	var run2 := ArmyRun.new()
	run2.setup(_json("res://data/balance/run.json"), roster)
	var rewards2 := RunRewards.new()
	rewards2.setup(_json("res://data/balance/rewards.json"), run2)
	run2.load_save(d["run"])
	rewards2.load_save(d["rewards"])
	var kingdom2 := Kingdom.new()
	kingdom2.load_save(kcfg, d["kingdom"])
	var events2 := RunEvents.new()
	events2.setup(_json("res://content/events/act1.json"), run2, rewards2, kingdom2)
	events2.load_save(d["events"])

	assert_eq(run2.army, run.army)
	assert_eq(run2.size(), run.size())
	assert_eq(run2.souls, 19)
	assert_eq(run2.limit, run.limit, "skull and the growth are in the limit")
	assert_eq(run2.souls_mul, run.souls_mul, "the cup")
	assert_true(run2.known.has("zombie"))
	assert_eq(rewards2.gold, 85)
	assert_eq(rewards2.mana_bonus, rewards.mana_bonus, "the events' growth")
	assert_eq(rewards2.relics, rewards.relics)
	assert_eq(rewards2.spell_path, rewards.spell_path, "the spells' trees")
	assert_eq(rewards2.spells, rewards.spells, "the known spells")
	assert_eq(kingdom2.here, kingdom.here)
	assert_eq(kingdom2.turn, 1)
	assert_eq(kingdom2.capital, kingdom.capital, "the same land from the seed")
	assert_eq(kingdom2.defenders(kingdom2.capital), kingdom.defenders(kingdom.capital))
	for id in kingdom.regions.size():
		assert_eq(kingdom2.regions[id]["owned"], kingdom.regions[id]["owned"])
		assert_eq(kingdom2.regions[id]["name"], kingdom.regions[id]["name"])
	rng.seed = 5
	assert_ne(str(events2.next_event(rng)["id"]), seen, "a met event does not come again")


func test_other_version_is_dropped() -> void:
	SaveGame.write({"run": {}}, PATH)
	assert_true(SaveGame.exists(PATH))
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": SaveGame.VERSION + 1, "run": {}}))
	f.close()
	assert_true(SaveGame.read(PATH).is_empty(), "a save of another version is not half-read")
	SaveGame.clear(PATH)
	assert_false(SaveGame.exists(PATH))
