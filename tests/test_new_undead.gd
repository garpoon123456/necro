extends GutTest
## PT-20 (#76): the new undead fight with their own abilities — the ghoul's frenzy, the banshee's
## wail, the bone mage's grave fire; the abomination's cleave hurts more than its target.


func _sim(undead: Dictionary, humans := {"militia": 40, "archer": 10, "footman": 10}) -> BattleSim:
	var army := {"undead": undead, "humans": humans}
	var sim := BattleSim.new()
	sim.abilities_on = true
	sim.setup(
		JSON.parse_string(FileAccess.get_file_as_string("res://data/balance/units.json")),
		army,
		load("res://data/tuning/battle.tres"),
		5
	)
	return sim


func test_the_new_abilities_fire() -> void:
	var sim := _sim(
		{"necromancer": 1, "ghoul": 20, "banshee": 6, "bone_mage": 10, "skeleton_warrior": 20}
	)
	for t in 60 * 60:
		sim.step(1.0 / 60.0)
		if sim.winner >= 0:
			break
	for id in ["frenzy", "wail", "firebomb"]:
		assert_gt(int(sim.ability_counts.get(id, 0)), 0, "%s fired" % id)


func test_cleave_hurts_more_than_the_target() -> void:
	var sim := _sim({"necromancer": 1, "abomination": 6})
	var hurt := {}
	sim.unit_hit.connect(func(id: int, _dmg: float) -> void: hurt[id] = true)
	var swings := 0
	for t in 60 * 40:
		sim.step(1.0 / 60.0)
		for i in sim.pos.size():
			if sim.side[i] == 0 and sim.attacked_at[i] == sim.time:
				swings += 1
		if swings >= 6:
			break
	var humans_hit := hurt.keys().filter(func(id: int) -> bool: return sim.side[id] == 1).size()
	assert_gt(humans_hit, swings / 2, "a swing hits more than one")


## PT-31 (#144): a crossbow bolt goes through the bone knights' armour; a halberd sweeps on.
func test_the_crossbow_pierces_and_the_halberd_sweeps() -> void:
	var sim := _sim({"necromancer": 1, "bone_knight": 30}, {"crossbowman": 6, "halberdier": 8})
	var full := (
		float(sim.defs[sim.kind_names.find("crossbowman")]["damage"]) * sim.tuning.damage_mul
	)
	var seen := {"best": 0.0}
	sim.unit_hit.connect(
		func(id: int, dmg: float) -> void:
			if sim.side[id] == 0:
				seen["best"] = maxf(seen["best"], dmg)
				seen[id] = true
	)
	for t in 60 * 20:
		sim.step(1.0 / 60.0)
	assert_gte(seen["best"], full - 0.01, "a bolt hit a bone knight in full")
	assert_gt(seen.size() - 1, 8, "the halberds' sweeps reached more knights than they are")
