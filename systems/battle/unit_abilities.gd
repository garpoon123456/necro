class_name UnitAbilities
extends RefCounted
## M16 unit abilities that reach beyond the unit itself, out of BattleSim to keep it short:
## the circles (roar, banish, chill, challenge), the archers' volley, the militia's crowd, the
## king's decree; PT-20 (#76): the bone mage's grave fire, the abomination's cleave, the ghoul's
## frenzy; PT-31: the banshee's wail at a distance. Numbers: data/balance/units.json.


## Abilities that hit every enemy in a circle around the unit.
static func area(sim: BattleSim, i: int, id: String, ab: Dictionary) -> bool:
	if id == "wail":
		return wail(sim, i, ab)
	var victims := sim._enemies_near(i, float(ab["radius"]))
	if id == "banish":
		victims = victims.filter(
			func(j: int) -> bool: return (ab["targets"] as Array).has(sim.kind_names[sim.kind[j]])
		)
	if victims.is_empty():
		return false
	for j in victims:
		match id:
			"roar":
				_shake(sim, j, float(ab["fear"]))
			"banish":
				sim._holy = true
				sim._damage(j, float(ab["damage"]) * sim.tuning.hp_mul, i)
				sim._holy = false
			"chill":
				sim.dmg_buff[j] = float(ab["mul"])
				sim.dmg_buff_until[j] = sim.time + float(ab["dur"])
			"challenge":
				if sim.state[j] <= BattleSim.State.ADVANCE:
					sim.target[j] = i
					sim.retarget[j] = float(ab["dur"])
	return true


## PT-21: a roar's or a wail's fear — once in tuning.shaken_time for a human, so a crowd of bone
## knights roaring in turn does not break an army in seconds.
static func _shake(sim: BattleSim, j: int, amount: float) -> void:
	if sim.time < sim.shaken_until[j]:
		return
	sim.fear[j] += amount * sim.fear_mul
	sim.shaken_until[j] = sim.time + sim.tuning.shaken_time


## PT-31 (#145): the banshee wails from afar, at her target: the humans round it take fright and
## freeze — no blows for `dur` seconds.
static func wail(sim: BattleSim, i: int, ab: Dictionary) -> bool:
	var t := sim.target[i]
	var reach := sim._reach(sim.defs[sim.kind[i]], sim.k_role[sim.kind[i]])
	if (
		not sim._alive(t)
		or sim.side[t] == sim.side[i]
		or sim.pos[i].distance_to(sim.pos[t]) > reach
	):
		return false
	var at := sim.pos[t]
	var r2 := float(ab["radius"]) * float(ab["radius"])
	for j in sim._humans_on:
		if sim.state[j] <= BattleSim.State.ROUT and at.distance_squared_to(sim.pos[j]) <= r2:
			_shake(sim, j, float(ab["fear"]))
			sim.cooldown[j] = maxf(sim.cooldown[j], float(ab["dur"]))
	sim.blast_at = at
	return true


## Skeleton archer: extra arrows at other enemies in range, on top of the normal shot.
static func volley(sim: BattleSim, i: int, ab: Dictionary) -> bool:
	var in_range := sim._enemies_near(i, sim.tuning.archer_range)
	if in_range.is_empty():
		return false
	var dmg := float(sim.defs[sim.kind[i]]["damage"]) * sim.tuning.damage_mul
	for _n in int(ab["extra"]) + 1:
		sim._shoot(i, in_range[sim.rng.randi_range(0, in_range.size() - 1)], dmg, "arrow")
	return true


## Militia: when enough of them stand together, all of them hit harder for a while.
static func crowd(sim: BattleSim, i: int, ab: Dictionary) -> bool:
	var r2 := float(ab["radius"]) * float(ab["radius"])
	var mates: Array[int] = []
	for j in sim._humans_on if sim.side[i] == 1 else sim._undead_on:
		var calm := sim.state[j] == BattleSim.State.ADVANCE or sim.state[j] == BattleSim.State.FLANK
		if sim.kind[j] == sim.kind[i] and calm and sim.pos[i].distance_squared_to(sim.pos[j]) <= r2:
			mates.append(j)
	if mates.size() < int(ab["min"]) or sim._enemies_near(i, 20.0).is_empty():
		return false
	for j in mates:
		sim.dmg_buff[j] = float(ab["mul"])
		sim.dmg_buff_until[j] = sim.time + float(ab["dur"])
		sim.ability_cd[j] = maxf(sim.ability_cd[j], float(ab["period"]))  # one shout for the group
	return true


## M08 the king's decree: humans near him forget their fear and hit harder for a while, and a
## few militia come in from the rear edge by royal order.
static func decree(sim: BattleSim, i: int, ab: Dictionary) -> bool:
	var r2 := float(ab["radius"]) * float(ab["radius"])
	for j in sim.pos.size():
		var calm := sim.state[j] <= BattleSim.State.ADVANCE
		if sim.side[j] == 1 and calm and sim.pos[i].distance_squared_to(sim.pos[j]) <= r2:
			sim.fear[j] = 0.0
			sim.dmg_buff[j] = float(ab["mul"])
			sim.dmg_buff_until[j] = sim.time + float(ab["dur"])
	var more: Dictionary = ab.get("reinforce", {})
	for n in more:
		for k in int(more[n]):
			var y := sim.rng.randf_range(
				BattleSim.ARENA.position.y + 20.0, BattleSim.ARENA.end.y - 20.0
			)
			sim._add(sim.kind_names.find(n), 1, Vector2(BattleSim.ARENA.end.x - 2.0, y))
	return true


## PT-22 (#89) the generals' gifts on their own side around them: the paladin's aura (armour),
## the captain's war horn (the riders charge again), the sister's prayer (a share of health).
static func gift(sim: BattleSim, i: int, id: String, ab: Dictionary) -> bool:
	var r2 := float(ab["radius"]) * float(ab["radius"])
	var any := false
	for j in sim.pos.size():
		if sim.side[j] != sim.side[i] or j == i or not sim._alive(j):
			continue
		if (
			sim.state[j] > BattleSim.State.ADVANCE
			or sim.pos[i].distance_squared_to(sim.pos[j]) > r2
		):
			continue
		match id:
			"aura":
				sim.armor_buff[j] = float(ab["armor"])
				sim.armor_buff_until[j] = sim.time + float(ab["dur"])
				any = true
			"warhorn":
				if sim.k_role[sim.kind[j]] == BattleSim.Role.CAVALRY and sim.charged[j] == 1:
					sim.charged[j] = 0
					any = true
			"mass_heal":
				var full := sim._max_hp(sim.kind[j])
				if sim.hp[j] < full:
					sim.hp[j] = minf(full, sim.hp[j] + full * float(ab["share"]))
					any = true
	return any


## PT-20 the bone mage: grave fire bursts on its target — every human in the radius is hurt.
static func firebomb(sim: BattleSim, i: int, ab: Dictionary) -> bool:
	var t := sim.target[i]
	if not sim._alive(t) or sim.pos[i].distance_to(sim.pos[t]) > sim.tuning.archer_range:
		return false
	var at := sim.pos[t]
	var r2 := float(ab["radius"]) * float(ab["radius"])
	var dmg := float(ab["damage"]) * sim.tuning.hp_mul
	sim.shot_fired.emit(sim.pos[i], at, "fire")
	for j in sim.pos.size():
		if sim.side[j] == 1 and sim._alive(j) and at.distance_squared_to(sim.pos[j]) <= r2:
			sim._damage(j, dmg, i)
	sim.blast_at = at
	return true


## PT-20 the abomination: a blow lands on the target and on up to `n` foes next to it (PT-31: the
## halberdier's sweep too).
static func cleave(sim: BattleSim, i: int, t: int, dmg: float, ab: Dictionary) -> void:
	var r2 := float(ab["radius"]) * float(ab["radius"])
	var left := int(ab["n"])
	for j in sim._neighbours(sim.pos[t]):
		if left <= 0:
			return
		if j != t and sim.side[j] == sim.side[t] and sim._alive(j):
			if sim.pos[t].distance_squared_to(sim.pos[j]) <= r2:
				sim._damage(j, dmg * float(ab["share"]), i)
				left -= 1


## PT-20 the ghoul: a kill heals it and makes it hit harder for a while.
static func frenzy(sim: BattleSim, i: int, ab: Dictionary) -> void:
	if not sim._alive(i):
		return
	var full := sim._max_hp(sim.kind[i])
	sim.hp[i] = minf(full, sim.hp[i] + full * float(ab["heal"]))
	sim.dmg_buff[i] = float(ab["mul"])
	sim.dmg_buff_until[i] = sim.time + float(ab["dur"])
	sim._used(i, "frenzy")
