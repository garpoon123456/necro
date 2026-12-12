extends GutTest
## PT-33 (#152, #153): stable difficulty — a garrison's power is set by its place on the map (the
## capital no longer grows, the kingdom no longer answers), it grows toward the capital, the
## levels scale it, the king stays one, a crowd above head_cap comes as fewer veterans.


func _kingdom() -> Kingdom:
	var cfg: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://data/balance/kingdom.json")
	)
	var k := Kingdom.new()
	k.generate(cfg, 7)
	return k


func test_power_follows_the_map_not_the_turns() -> void:
	var k := _kingdom()
	var before := k.power(k.capital)
	k.turn = 20
	assert_eq(k.power(k.capital), before, "the capital no longer grows with the turns")
	assert_eq(int(k.garrison(k.capital)["king"]), 1)
	var by_col := {}
	for id in k.regions.size():
		if k.regions[id]["type"] == "battle":
			by_col[int(k.regions[id]["col"])] = k.power(id)
	var cols := by_col.keys()
	cols.sort()
	assert_lt(int(by_col[cols[0]]), int(by_col[cols[-1]]) / 3, "far stronger near the capital")
	var p: Dictionary = k.cfg["power"]
	var expect := float(p["army"]) * pow(1.0 + float(p["growth"]), int(cols[0]) - 1)
	assert_almost_eq(float(by_col[cols[0]]), expect * float(p["first"]), expect * 0.15)
	assert_gt(k.power(k.capital), int(by_col[cols[-1]]), "the capital is the strongest")


func test_difficulty_levels() -> void:
	var power := {}
	for lv in ["easy", "medium", "hard"]:
		var k := _kingdom()
		k.level = lv
		var n := 0
		for id in k.regions.size():
			if k.regions[id]["type"] == "battle":
				n += k.power(id)
		power[lv] = n
		assert_eq(int(k.garrison(k.capital)["king"]), 1, "one king on every level")
	assert_lt(power["easy"], power["medium"])
	assert_lt(power["medium"], power["hard"])
	var k := _kingdom()
	k.level = "hard"
	var again := Kingdom.new()
	again.load_save(k.cfg, k.to_save())
	assert_eq(again.level, "hard")
	assert_eq(again.power(again.capital), k.power(k.capital))


## PT-31 (#142): a crowd above head_cap comes as head_cap tougher men.
func test_a_big_crowd_comes_as_fewer_veterans() -> void:
	var k := _kingdom()
	k.capital_mul = 2.0  # within crowd_max: 480 heads come as 240
	var cap := int(k.cfg["crowd"]["head_cap"])
	assert_lte(k.defenders(k.capital), cap + 8, "the capital's heads stay near the cap")
	assert_gt(k.veteran(k.capital), 1.0, "the crowd made them tougher")
	assert_eq(int(k.garrison(k.capital)["king"]), 1)
