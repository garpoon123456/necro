extends GutTest
## M04 economy: bodies → souls, our fallen rise (PT-22: the banished too), buying under the limit,
## souls carry over. A wrong number here silently breaks every run, so it is pinned down.

const CFG := {
	"soul_yield": 0.5,
	"limit_start": 30,
	"limit_per_win": 5,
	"start_army": {"skeleton_warrior": 4},
	"known": ["skeleton_warrior", "zombie"],
	"battles": [{"title": "a", "humans": {}}, {"title": "b", "humans": {}}],
}
const ROSTER := {
	"units":
	{
		"necromancer": {"cost": 0},
		"skeleton_warrior": {"cost": 1},
		"zombie": {"cost": 3, "places": 3},
		"militia": {"cost": 1},
		"archer": {"cost": 2},
		"knight": {"cost": 5},
	}
}


func _run() -> ArmyRun:
	var run := ArmyRun.new()
	run.setup(CFG, ROSTER)
	return run


## A finished battle by hand: [kind, side, state, origin, banished] per unit.
func _sim(units: Array) -> BattleSim:
	var sim := BattleSim.new()
	sim.kind_names.assign(
		["necromancer", "skeleton_warrior", "zombie", "militia", "archer", "knight"]
	)
	for u in units:
		sim.pos.append(Vector2.ZERO)
		sim.kind.append(sim.kind_names.find(u[0]))
		sim.side.append(u[1])
		sim.state.append(u[2])
		sim.origin.append(u[3])
		sim.banished.append(u[4])
	sim.necro_id = 0
	return sim


func test_harvest_raises_our_fallen_and_counts_bodies() -> void:
	var run := _run()
	var dead := BattleSim.State.DEAD
	var alive := BattleSim.State.ADVANCE
	var sim := _sim(
		[
			["necromancer", 0, alive, -1, 0],
			["skeleton_warrior", 0, alive, -1, 0],
			["skeleton_warrior", 0, dead, -1, 0],  # gets up
			["skeleton_warrior", 0, dead, -1, 1],  # banished by a priest: gets up too (PT-22)
			["skeleton_warrior", 0, alive, -1, 0],
			["militia", 1, dead, -1, 0],  # 1
			["archer", 1, dead, -1, 0],  # 2
			["militia", 1, BattleSim.State.ESCAPED, -1, 0],  # got away: nothing
			["knight", 1, BattleSim.State.CONSUMED, -1, 0],  # bitten …
			["zombie", 0, alive, 8, 0],  # … its zombie lived: the knight's body comes back, 5
			["archer", 1, BattleSim.State.CONSUMED, -1, 0],  # raised …
			["skeleton_warrior", 0, dead, 10, 0],  # … that skeleton fell: the body is gone
		]
	)
	sim.army_size = 5
	var h := run.harvest(sim)
	assert_eq(h["crumbled"], [9] as Array[int])
	assert_eq(h["risen"], [2, 3] as Array[int])
	assert_eq(run.bodies, 3)
	assert_eq(run.gain, 4)  # (1 + 2 + 5) × 0.5
	assert_eq(run.souls, 4)
	assert_eq(int(run.army["skeleton_warrior"]), 4)
	assert_eq(run.risen, 2)
	assert_eq(run.lost, 0)
	assert_eq(run.limit, 35)


func test_buy_needs_souls_and_room_and_unbuy_only_this_screen() -> void:
	var run := _run()
	run.souls = 4
	assert_false(run.buy("zombie") and run.buy("zombie"), "second zombie is beyond 4 souls")
	assert_eq(run.souls, 1)
	assert_true(run.unbuy("zombie"))
	assert_false(run.unbuy("zombie"), "nothing more bought here")
	assert_false(run.unbuy("skeleton_warrior"), "the old army can't be sold")
	run.souls = 100
	run.limit = run.size() + 1
	assert_true(run.buy("skeleton_warrior"))
	assert_false(run.buy("skeleton_warrior"), "army is at the limit")


## PT-28 (#122): a strong unit takes several places of the limit.
func test_a_strong_unit_takes_its_places() -> void:
	var run := _run()
	run.souls = 100
	run.limit = run.size() + 5
	assert_eq(run.room_for("zombie"), 1, "5 free places hold one zombie of 3")
	assert_true(run.buy("zombie"))
	assert_eq(run.size(), 4 + 3)
	assert_eq(run.heads(), 5)
	assert_false(run.buy("zombie"), "2 free places: no room for another")
	assert_true(run.buy("skeleton_warrior") and run.buy("skeleton_warrior"))
	assert_false(run.can_buy("skeleton_warrior"), "the limit is full")


func test_souls_carry_over_in_full() -> void:
	var run := _run()
	run.souls = 17
	run.buy("skeleton_warrior")
	run.next_battle()
	assert_eq(run.souls, 16)
	assert_eq(run.battle, 1)
	assert_false(run.unbuy("skeleton_warrior"), "a new screen: last screen's purchases stay")
