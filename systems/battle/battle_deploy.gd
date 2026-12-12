class_name BattleDeploy
extends RefCounted
## Where the armies stand before a battle: the ranks one behind another, the cavalry on the flanks
## (PT-06), the humans' formation by the land (PT-14), the field's feature. Out of BattleSim
## (PT-32) to give the battle's own code room. PT-34: every kind spreads over the whole line.


static func deploy(sim: BattleSim, counts: Dictionary, s: int, mul: float) -> void:
	# ranks 0 front … 2 back, placed one behind another; cavalry splits to the flanks;
	# the caster stands alone in the rear
	var front_x := 225.0 if s == 0 else 415.0
	var dir := -1.0 if s == 0 else 1.0  ## towards own rear
	var per_col := 24
	var depth := 0.0
	for rank in 4:
		var rank_cols := 0
		for n in counts:
			var k := sim.kind_names.find(n)
			if k < 0 or int(sim.defs[k]["rank"]) != rank:
				continue
			var d := sim.defs[k]
			var n_units := int(round(float(counts[n]) * (1.0 if n == "necromancer" else mul)))
			if d["role"] == "caster":
				var id := sim._add(k, s, Vector2(64.0 if s == 0 else 576.0, 180.0))
				if s == 0:
					sim.necro_id = id
				elif n == "king":  # PT-23: not any human caster (the inquisitor is a general)
					sim.king_id = id
			elif d["role"] == "cavalry":
				deploy_cavalry(sim, k, s, n_units, front_x, dir)
			else:
				for i in n_units:
					var col := rank_cols + i / per_col
					var row := i % per_col
					# PT-34: a short column (ten priests) spreads over the whole line, not its top
					var in_col := mini(per_col, n_units - (i / per_col) * per_col)
					var x := front_x + dir * (depth + col * 7.0)
					var y := 180.0 + ((row + 0.5) / in_col - 0.5) * per_col * 7.0
					y += 3.5 if col % 2 == 1 else 0.0
					var jitter := Vector2(sim.rng.randf_range(-1, 1), sim.rng.randf_range(-1, 1))
					sim._add(k, s, Vector2(x, y) + jitter)
				rank_cols += int(ceil(n_units / float(per_col)))
		if rank_cols > 0:
			depth += rank_cols * 7.0 + 10.0


static func deploy_cavalry(
	sim: BattleSim, k: int, s: int, n_units: int, front_x: float, dir: float
) -> void:
	# the flanks run along the top and bottom of the arena, in sight (PT-06)
	for i in n_units:
		var top := i % 2 == 0
		var col := i / 2 / 6
		var row := i / 2 % 6
		var a := BattleSim.ARENA
		var y := a.position.y + 8.0 + row * 7.0 if top else a.end.y - 8.0 - row * 7.0
		var id := sim._add(k, s, Vector2(front_x + dir * (20.0 + col * 8.0), y))
		sim.state[id] = BattleSim.State.FLANK
		var wy := BattleSim.ARENA.position.y + 14.0 if top else BattleSim.ARENA.end.y - 14.0
		sim.waypoint[id] = Vector2(320.0 - dir * 70.0, wy)


## PT-14: the humans' formation by the region's land — it moves the units deploy placed.
## Roles: 0 melee, 1 ranged, 2 cavalry, 3 caster, 4 support.
static func form(sim: BattleSim, f: Dictionary) -> void:
	var back := float(f.get("back", 0.0))
	match sim.formation:
		"line":  # the cavalry joins the ranks at the rear instead of riding to the wings
			var n := 0
			for i in sim.pos.size():
				if sim.side[i] == 1 and sim.k_role[sim.kind[i]] == 2:
					sim.state[i] = BattleSim.State.ADVANCE
					sim.pos[i] = Vector2(552.0 - (n / 12) * 7.0, 141.0 + (n % 12) * 7.0)
					n += 1
		"ambush":  # a share of the foot waits in the woods on both flanks, close to the undead
			var share := float(f.get("share", 0.4))
			var acc := 0.0
			var placed := [0, 0]
			for i in sim.pos.size():
				if sim.side[i] != 1 or i == sim.king_id:
					continue
				if sim.k_role[sim.kind[i]] != 0:
					sim.pos[i].x += back
					continue
				acc += share
				if acc < 1.0:
					sim.pos[i].x += back
					continue
				acc -= 1.0
				var g := 0 if placed[0] <= placed[1] else 1
				var c: int = placed[g]
				placed[g] = c + 1
				var y := BattleSim.ARENA.position.y + 9.0 + (c % 4) * 7.0
				if g == 1:
					y = BattleSim.ARENA.end.y - 9.0 - (c % 4) * 7.0
				sim.pos[i] = Vector2(286.0 + (c / 4) * 7.0 + sim.rng.randf_range(-1, 1), y)
		"heights":  # the archers in a disc on the hill, the foot in front of it
			var hill: Array = f.get("hill", [478, 172, 46])
			var top := Vector2(float(hill[0]), float(hill[1]))
			var n := 0
			for i in sim.pos.size():
				if sim.side[i] == 1 and sim.k_role[sim.kind[i]] == 1:
					sim.pos[i] = top + Vector2.from_angle(n * 2.39996) * sqrt(float(n)) * 5.5
					n += 1
		"ford":  # everyone stands back behind the river
			for i in sim.pos.size():
				if sim.side[i] == 1 and i != sim.king_id and sim.k_role[sim.kind[i]] != 2:
					sim.pos[i].x += back


## The feature's spot: the chapel on the humans' side, the graves mid-field, the wagon at the rear.
static func place_feature(sim: BattleSim) -> void:
	match sim.feature.get("id", ""):
		"chapel":
			sim.feature["at"] = Vector2(
				sim.rng.randf_range(400, 470), sim.rng.randf_range(100, 250)
			)
		"graves":
			sim.feature["at"] = Vector2(sim.rng.randf_range(270, 330), sim.rng.randf_range(90, 260))
		"wagon":
			sim.feature["at"] = Vector2(sim.rng.randf_range(545, 590), sim.rng.randf_range(80, 270))
