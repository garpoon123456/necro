extends GutTest
## PT-27 (decision #115): the player places the undead by hand and the formation is read from how
## they stand — each formation's template («Как советуют») reads as itself and keeps the army on
## the field, «Каре» waits for the enemy and lets go once read as another, the placement is kept
## in the run's save.

const ARMY := {
	"undead":
	{
		"necromancer": 1,
		"skeleton_warrior": 60,
		"skeleton_archer": 20,
		"zombie": 10,
		"bone_rider": 8,
		"bone_knight": 6,
		"ghost": 6,
	},
	"humans": {"militia": 30, "archer": 10, "footman": 8, "horseman": 4},
}

## The start kits (PT-27 #116): a small army makes every formation too.
const KITS := [
	{"necromancer": 1, "skeleton_warrior": 14, "skeleton_archer": 2, "zombie": 7},
	{"necromancer": 1, "skeleton_warrior": 24, "skeleton_archer": 6},
	{"necromancer": 1, "skeleton_warrior": 12, "skeleton_archer": 14},
]

var _all: Dictionary
var _roster: Dictionary
var _tuning: BattleTuning


func before_all() -> void:
	_all = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance/formations.json"))
	_roster = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance/units.json"))
	_tuning = load("res://data/tuning/battle.tres")


func _layout(id: String, undead: Dictionary = ARMY["undead"]) -> Dictionary:
	var counts := {}
	for n in undead:
		counts[n] = int(round(float(undead[n]) * _tuning.undead_count_mul))
	return ArmyLayout.template(_all[id]["template"], counts, _roster)


func _sim(layout: Dictionary, undead: Dictionary = ARMY["undead"]) -> BattleSim:
	var army := ARMY.duplicate(true)
	army["undead"] = undead.duplicate()
	army["layout"] = layout
	army["formations"] = _all
	var sim := BattleSim.new()
	sim.setup(_roster, army, _tuning, 11)
	return sim


func test_every_template_reads_as_itself_on_the_field() -> void:
	for id in ["wall", "wedge", "envelop", "square"]:
		var sim := _sim(_layout(id))
		assert_eq(sim.undead_formation, id, "%s reads as %s" % [id, sim.form_scores])
		assert_gt(sim.form_strength, 0.6, "%s: kept well (%s)" % [id, sim.form_scores])
		var seen := {}
		for i in sim.pos.size():
			if sim.side[i] != 0:
				continue
			var p := sim.pos[i]
			assert_true(BattleSim.ARENA.grow(1).has_point(p), "%s: unit %d on the field" % [id, i])
			var spot := Vector2i((p / 2.0).round())
			assert_false(seen.has(spot), "%s: two units on one spot %s" % [id, p])
			seen[spot] = true


func test_a_start_kit_makes_every_formation() -> void:
	for kit in KITS:
		for id in ["wall", "wedge", "envelop", "square"]:
			var sim := _sim(_layout(id, kit), kit)
			assert_eq(sim.undead_formation, id, "%s: %s reads as %s" % [kit, id, sim.form_scores])
			assert_gt(sim.form_strength, 0.6, "%s: %s kept well" % [kit, id])


func test_square_waits_and_lets_go_when_read_as_another() -> void:
	var sim := _sim(_layout("square"))
	var start := sim.pos.duplicate()
	for t in 60:  # a second: the humans are far, the square does not move
		sim.step(1.0 / 60.0)
	var moved := 0.0
	for i in sim.pos.size():
		if sim.side[i] == 0:
			moved = maxf(moved, sim.pos[i].distance_to(start[i]))
	assert_lt(moved, 4.0, "the square waits for the enemy")
	var again := _sim(_layout("square"))
	UndeadFormations.stand(again, {"layout": _layout("wall"), "formations": _all})
	assert_eq(again.undead_formation, "wall")
	for i in again.pos.size():
		if again.side[i] == 0:
			assert_eq(again.hold_until[i], -1.0, "unit %d no longer holds" % i)


func test_a_new_kind_joins_and_a_gone_one_leaves() -> void:
	var mine := {"zombie": {"x": 150.0, "y": 90.0, "f": 21.0, "b": 0.0}}
	mine["ghost"] = {"x": 100.0, "y": 200.0, "f": 14.0, "b": 0.0}
	var fresh := _layout("wall")
	fresh.erase("ghost")
	var out := ArmyLayout.fit(mine, fresh)
	assert_eq(out["zombie"], mine["zombie"], "the player's block stays")
	assert_false(out.has("ghost"), "a kind gone from the army is dropped")
	assert_eq(out["skeleton_warrior"], fresh["skeleton_warrior"], "a new kind takes the template")


func test_the_placement_lives_in_the_run_save() -> void:
	var run := ArmyRun.new()
	run.layout = {"zombie": {"x": 200.0, "y": 120.0, "f": 35.0, "b": -0.5}}
	var again := ArmyRun.new()
	again.load_save(JSON.parse_string(JSON.stringify(run.to_save())))
	assert_eq(again.layout, run.layout)


## PT-29 (#127): a block split in two holds every unit once, the halves stand apart, a drop joins
## them again, and a split block lives through the next battle's fit.
func test_a_split_block_holds_every_unit_and_joins_back() -> void:
	var lay := _layout("wall")
	var heads := {}
	for n in ARMY["undead"]:
		heads[n] = int(round(float(ARMY["undead"][n]) * _tuning.undead_count_mul))
	var key := "skeleton_warrior"
	var k2 := ArmyLayout.split(lay, key, int(ArmyLayout.block_counts(lay, heads)[key]))
	var c := ArmyLayout.block_counts(lay, heads)
	assert_eq(int(c[key]) + int(c[k2]), int(heads[key]), "no unit lost or doubled")
	assert_almost_eq(float(c[key]), float(c[k2]), 1.0, "halves")
	var sim := _sim(lay)
	var spots := {}
	for i in sim.pos.size():
		if sim.side[i] == 0 and i != sim.necro_id:
			var spot := Vector2i((sim.pos[i] / 2.0).round())
			assert_false(spots.has(spot), "two units on one spot %s" % sim.pos[i])
			spots[spot] = true
	assert_false(_box(lay[key], int(c[key])).intersects(_box(lay[k2], int(c[k2]))), "apart")
	assert_true(ArmyLayout.fit(lay, _layout("wall")).has(k2), "kept for the next battle")
	ArmyLayout.merge(lay, k2, key, c)
	assert_false(lay.has(k2), "joined")
	assert_eq(int(ArmyLayout.block_counts(lay, heads)[key]), int(heads[key]))


## PT-30: a block of 20 three rows deep split 13 and 7 — every shape halves evenly.
func test_a_block_splits_in_equal_halves() -> void:
	for shape in [[20, 2], [20, 1], [20, 3], [7, 6], [9, 8], [12, 0]]:
		var lay := {"x": {"x": 200.0, "y": 150.0, "f": shape[1] * ArmyLayout.GAP, "b": 0.0}}
		var k2 := ArmyLayout.split(lay, "x", shape[0])
		var c := ArmyLayout.block_counts(lay, {"x": shape[0]})
		assert_eq(int(c[k2]), shape[0] / 2, "%s: the new half" % [shape])
		assert_eq(int(c["x"]), shape[0] - shape[0] / 2, "%s: the old half" % [shape])
		var apart := not _box(lay["x"], int(c["x"])).intersects(_box(lay[k2], int(c[k2])), true)
		assert_true(apart, "%s: the halves stand apart" % [shape])


## The rectangle a block's units stand in.
func _box(blk: Dictionary, n: int) -> Rect2:
	var spots := ArmyLayout.slots(blk, n)
	var r := Rect2(spots[0], Vector2.ZERO)
	for p in spots:
		r = r.expand(p)
	return r
