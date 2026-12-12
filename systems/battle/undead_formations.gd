class_name UndeadFormations
extends RefCounted
## PT-19 (decisions #73, #74): the undead's formation. PT-20 (#83): each has its effect in the
## battle (damage_mul, the humans' fear) and the scouts advise one against the humans in front
## (advise). PT-27 (#115): the player places the units by hand (ArmyLayout) and the formation is
## read from how they stand — its effect as strong as they keep it. Numbers:
## data/balance/formations.json.

const ROLES: Array[String] = ["melee", "ranged", "cavalry", "caster", "support"]


## The undead stand as `army` lays them (layout: {kind: block}), and the formation they make
## works at the strength they make it with (sim.form_scores — how near each one they stand).
static func stand(sim: BattleSim, army: Dictionary) -> void:
	ArmyLayout.apply(sim, army.get("layout", {}))
	var all: Dictionary = army.get("formations", {})
	if all.is_empty():
		return
	var r := ArmyLayout.read(sim, all["placement"]["read"])
	sim.form_scores = r["scores"]
	var spec: Dictionary = (all[r["id"]] as Dictionary).duplicate()
	spec["id"] = r["id"]
	apply(sim, spec, float(r["score"]))


## A formation's effect at `strength` 0…1: every × goes that far from 1 to its value; «Каре» holds
## its ground as long × strength.
static func apply(sim: BattleSim, spec: Dictionary, strength := 1.0) -> void:
	sim.undead_formation = str(spec.get("id", "wall"))
	sim.form_strength = strength
	sim.form_effect = _at(spec.get("effect", {}), strength)
	sim.fear_mul = float(sim.form_effect.get("fear_mul", 1.0))
	var hold := -1.0  # read again as the player drags: another formation lets go
	if sim.undead_formation == "square":
		hold = float(spec["hold_time"]) * strength
		sim.hold_r = float(spec["hold_r"])
	for i in sim.pos.size():
		if sim.side[i] == 0:
			sim.hold_until[i] = hold


## The effect with each × (charge.mul too) moved from 1 toward its value by `k`; times stay.
static func _at(e: Dictionary, k: float) -> Dictionary:
	var out := e.duplicate(true)
	for key in out:
		var v = out[key]
		if v is Dictionary:
			for sub in v:
				if sub != "time":
					v[sub] = 1.0 + (float(v[sub]) - 1.0) * k
		else:
			out[key] = 1.0 + (float(v) - 1.0) * k
	return out


## PT-20 (#83): × a blow from `src` to `t` under the undead's formation — what they deal (and the
## charge: the first `time` s after the first melee blow lands), what they take from each role.
static func damage_mul(sim: BattleSim, t: int, src: int) -> float:
	var e := sim.form_effect
	if e.is_empty() or src < 0:
		return 1.0
	if sim.side[src] == 0:
		var m := float(e.get("dealt", 1.0))
		var charge: Dictionary = e.get("charge", {})
		if not charge.is_empty() and sim.k_role[sim.kind[src]] in [0, 2]:
			if sim.contact_at < 0.0:
				sim.contact_at = sim.time
			if sim.time < sim.contact_at + float(charge["time"]):
				m *= float(charge["mul"])
		return m
	if sim.side[t] != 0:
		return 1.0
	var taken: Dictionary = e.get("taken", {})
	return float(taken.get(ROLES[sim.k_role[sim.kind[src]]], 1.0))


## The scouts' word on the humans in front: {id, why} — the first rule of formations.json advice
## whose kinds make up at least its share of the humans' worth.
static func advise(humans: Dictionary, all: Dictionary) -> Dictionary:
	var worth: Dictionary = all["worth"]
	var total := 0.0
	for k in humans:
		total += float(humans[k]) * float(worth.get(k, 1))
	if total > 0.0:
		for rule in all["advice"]:
			var part := 0.0
			for k in rule["kinds"]:
				part += float(humans.get(k, 0)) * float(worth.get(k, 1))
			if part / total >= float(rule["share"]):
				return rule
	return all["advice_else"]


## «ополченцы 25 · лучники 9 · …» — the humans in front, the most first.
static func scout_line(humans: Dictionary, all: Dictionary) -> String:
	var kinds := humans.keys()
	kinds.sort_custom(func(a: String, b: String) -> bool: return int(humans[a]) > int(humans[b]))
	var parts: Array[String] = []
	for k in kinds:
		if int(humans[k]) > 0:
			parts.append("%s\u00a0%d" % [all["names"].get(k, k), int(humans[k])])  # no break inside
	return " · ".join(parts)
