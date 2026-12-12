extends GutTest
## PT-22 (#91): the army's shape pays — a legion (half of one type) and a menagerie (many types).

const CFG := {
	"legion": {"share": 0.5, "hp": 1.2, "damage": 1.2},
	"menagerie": {"min": 3, "steps": [{"kinds": 4, "damage": 1.1}, {"kinds": 6, "damage": 1.2}]},
}


func test_a_legion_and_a_menagerie() -> void:
	var legion := ArmyBonus.active({"skeleton_warrior": 20, "zombie": 5}, CFG)
	assert_eq(legion.size(), 1)
	assert_eq(legion[0]["kind"], "skeleton_warrior")
	var mixed := ArmyBonus.active({"a": 3, "b": 3, "c": 4, "d": 3, "e": 1}, CFG)
	assert_eq(mixed.size(), 1, "four types of 3+ — a menagerie, no legion")
	assert_almost_eq(float(mixed[0]["damage"]), 1.1, 0.001)
	var roster := {
		"units":
		{"skeleton_warrior": {"hp": 10.0, "damage": 3.0}, "zombie": {"hp": 26.0, "damage": 3.0}}
	}
	ArmyBonus.apply(roster, {"skeleton_warrior": 20, "zombie": 5}, CFG)
	assert_almost_eq(float(roster["units"]["skeleton_warrior"]["hp"]), 12.0, 0.01)
	assert_almost_eq(
		float(roster["units"]["zombie"]["damage"]), 3.0, 0.01, "the legion is one type"
	)
