extends GutTest
## M05 v2 (PT-14): every generated map can be played — all regions reachable, every way to the
## capital goes over the pass, rivers let through only at crossings, the places are there.

const SEEDS := [1, 7, 21, 42, 99, 123456]


func _cfg() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/balance/kingdom.json"))


func _reach(k: Kingdom, from: int, banned: int) -> PackedByteArray:
	var seen := PackedByteArray()
	seen.resize(k.regions.size())
	seen[from] = 1
	var queue := [from]
	while not queue.is_empty():
		var a: int = queue.pop_front()
		for b in k.regions[a]["near"]:
			if b != banned and seen[b] == 0:
				seen[b] = 1
				queue.append(b)
	return seen


func test_maps_are_playable() -> void:
	var cfg := _cfg()
	for s in SEEDS:
		var t0 := Time.get_ticks_msec()
		var k := Kingdom.new()
		k.generate(cfg, s)
		var ms := Time.get_ticks_msec() - t0
		gut.p(
			(
				"seed %d: %d regions, %d to the capital, %d ms"
				% [s, k.regions.size(), k.steps_to_capital(k.start), ms]
			)
		)
		var seen := _reach(k, k.start, -1)
		for i in k.regions.size():
			assert_eq(seen[i], 1, "seed %d: region %d reachable" % [s, i])
		assert_eq(_reach(k, k.start, k.pass_id)[k.capital], 0, "seed %d: no way round the pass" % s)
		assert_eq(k.steps_to_capital(k.start), int(cfg["columns"]) + 1, "seed %d: a long way" % s)
		assert_eq(k.regions[k.pass_id]["type"], "treasure")
		assert_lt(ms, 3000, "seed %d: generation is quick enough" % s)


## PT-16/PT-17 (decisions #66, #70): every random way forward meets each kind of place within its
## bounds (the minimum on every way); a column all of one place is rare — at most two a map (all
## battles may be: they differ in strength, company, weather and goal; PT-26 #105: with no long
## stretch without a battle the places line up in columns a little more often).
func test_every_way_meets_its_places() -> void:
	var cfg := _cfg()
	var bounds: Dictionary = cfg["path"]["counts"]
	var rng := RandomNumberGenerator.new()
	for s in SEEDS:
		var k := Kingdom.new()
		k.generate(cfg, s)
		var seen := {}  # kind → [fewest, most] over the ways walked
		for walk in 300:
			var count := {}
			var at := k.start
			while at != k.capital:
				var ahead: Array[int] = []
				for b in k.regions[at]["near"]:
					if int(k.regions[b]["col"]) > int(k.regions[at]["col"]):
						ahead.append(b)
				at = ahead[rng.randi_range(0, ahead.size() - 1)]
				var t: String = k.regions[at]["type"]
				count[t] = int(count.get(t, 0)) + 1
			for kind in bounds:
				var n := int(count.get(kind, 0))
				assert_between(
					n, int(bounds[kind][0]), int(bounds[kind][1]), "seed %d: %s" % [s, kind]
				)
				var r: Array = seen.get(kind, [n, n])
				seen[kind] = [mini(r[0], n), maxi(r[1], n)]
			assert_eq(int(count.get("treasure", 0)), 1, "seed %d: the pass on every way" % s)
			var calm := 0  # PT-26 (#105): no long stretch without a battle, no event after an event
			var last := ""
			at = k.start
			while at != k.capital:
				var ahead: Array[int] = []
				for b in k.regions[at]["near"]:
					if int(k.regions[b]["col"]) > int(k.regions[at]["col"]):
						ahead.append(b)
				at = ahead[rng.randi_range(0, ahead.size() - 1)]
				calm = 0 if k.is_battle(at) else calm + 1
				assert_lte(calm, int(cfg["path"]["calm_run"]) + 1, "seed %d: a calm stretch" % s)
				var t: String = k.regions[at]["type"]
				# PT-27 (#119): no place of one kind twice running — an elite after an elite neither
				assert_false(t == last and t != "battle", "seed %d: %s twice running" % [s, t])
				last = t
		var mark := {
			"battle": "b", "elite": "E", "event": "?", "shop": "$", "camp": "c", "crypt": "+"
		}
		var cols := ""  # the places column by column, a mark per region
		var flat := 0
		for c in k.columns.size():
			var kinds := {}
			for id in k.columns[c]:
				cols += str(mark.get(k.regions[id]["type"], "|"))
				kinds[k.regions[id]["type"]] = true
			cols += " "
			if c == k._rest_col():  # PT-27: the camp before the capital, on every way
				assert_eq(kinds.keys(), ["camp"], "seed %d: the camp before the capital" % s)
				continue
			if c >= int(cfg["path"]["first_free"]) and k.columns[c].size() > 1 and kinds.size() < 2:
				flat += 0 if kinds.has("battle") else 1
		assert_lte(flat, 2, "seed %d: a column all of one place is rare" % s)
		gut.p("seed %d: %s\n    %s" % [s, seen, cols])


func test_rivers_have_a_ford_per_bridge() -> void:
	var cfg := _cfg()
	for s in SEEDS:
		var k := Kingdom.new()
		k.generate(cfg, s)
		for c in cfg["rivers"]:
			var far := k.columns[int(c) + 1]
			assert_eq(far.size(), int(cfg["river_crossings"]), "seed %d: a ford per bridge" % s)
			for b in far:
				assert_eq(k.regions[b]["terrain"], "ford", "the far bank is a ford")


## PT-15/PT-18 (decision #71): forward only — no side steps, never back; no dead ends on the way.
func test_forward_only_and_no_dead_ends() -> void:
	var cfg := _cfg()
	for s in SEEDS:
		var k := Kingdom.new()
		k.generate(cfg, s)
		for i in k.regions.size():
			if i == k.capital:
				continue
			var ahead := false
			for b in k.regions[i]["near"]:
				ahead = ahead or int(k.regions[b]["col"]) > int(k.regions[i]["col"])
				var side := int(k.regions[b]["col"]) == int(k.regions[i]["col"])
				assert_false(side, "seed %d: no way within a column" % s)
			assert_true(ahead, "seed %d: region %d has a way forward" % [s, i])
		# walk the first way forward to the capital: every step is allowed, none goes back
		var steps := 0
		while k.here != k.capital and steps < 40:
			var next := -1
			for b in k.regions[k.here]["near"]:
				if int(k.regions[b]["col"]) > int(k.regions[k.here]["col"]):
					next = b
					break
			assert_true(k.can_attack(next), "seed %d: forward is open" % s)
			var prev := k.here
			k.conquer(next)
			k.regions[prev]["owned"] = false  # even if it were not ours, the way back is shut
			assert_false(k.can_attack(prev), "seed %d: never back" % s)
			k.regions[prev]["owned"] = true
			steps += 1
		assert_eq(k.here, k.capital, "seed %d: the capital is reached" % s)
		assert_eq(steps, int(cfg["columns"]) + 1, "seed %d: one move per column" % s)
