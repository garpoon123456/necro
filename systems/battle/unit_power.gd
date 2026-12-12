class_name UnitPower
extends RefCounted
## PT-33 (#153): a unit's power — one number the player sees (the unit's card, the hiring screen,
## the map, the battle's plaque: «мощь 340 против 520») and the kingdom's garrisons are laid out
## by. By the square law two armies of equal power fight even: a unit's power is
## √(health × damage a second) against a typical foe (its armour, its blow — a hit never takes
## less than 1), × its role's and its kind's share (abilities, the humans' flight). The numbers:
## data/balance/units.json «power»; upgrades and veterans raise it through the roster given.

const UNITS := "res://data/balance/units.json"
const TUNING := "res://data/tuning/battle.tres"

static var _roster := {}
static var _dmul := 0.0


static func _load() -> void:
	if _roster.is_empty():
		_roster = JSON.parse_string(FileAccess.get_file_as_string(UNITS))
		_dmul = float((load(TUNING) as BattleTuning).damage_mul)


## The power of one unit of `kind` with the numbers `d` (a roster's entry, upgrades included).
static func of(kind: String, d: Dictionary) -> float:
	_load()
	var c: Dictionary = _roster["power"]
	var s := clampi(int(d.get("side", 0)), 0, 1)
	var blow := float(c["ref_hit"][s])  # the foe's blow this unit takes
	var taken := maxf(1.0, blow - float(d.get("armor", 0.0)))
	var hit := maxf(1.0, float(d["damage"]) * _dmul - float(c["ref_armor"][s]))
	var hp := float(d["hp"]) * blow / taken
	var p := sqrt(hp * hit / maxf(0.1, float(d["period"])))
	p *= float(c["role"].get(str(d["role"]), 1.0)) * float(c["side"][s])
	return p * float(c["kind"].get(kind, 1.0)) * float(c["scale"])


## The power of an army: kind → heads, by `roster` (the game's units when none is given); the
## necromancer and the king are not counted (no army is won or lost by them).
static func army(counts: Dictionary, roster := {}) -> int:
	_load()
	var units: Dictionary = (roster if not roster.is_empty() else _roster)["units"]
	var total := 0.0
	for k in counts:
		if k in ["necromancer", "king"] or not units.has(k):
			continue
		total += of(str(k), units[k]) * int(counts[k])
	return roundi(total)


## The power each side has on the field now: [undead, humans] — the living, the necromancer and
## the king aside (the battle's plaque).
static func sides(sim: BattleSim) -> Array[int]:
	var p := [0.0, 0.0]
	for i in sim.pos.size():
		var k: String = sim.kind_names[sim.kind[i]]
		var ok := sim.state[i] == BattleSim.State.ADVANCE or sim.state[i] == BattleSim.State.FLANK
		if ok and i != sim.necro_id and k != "king":
			p[sim.side[i]] += of(k, sim.defs[sim.kind[i]])
	return [roundi(p[0]), roundi(p[1])]


## The game's own units (units.json), not upgraded.
static func roster() -> Dictionary:
	_load()
	return _roster


## One unit's power as the cards show it.
static func shown(kind: String, roster := {}) -> int:
	_load()
	var units: Dictionary = (roster if not roster.is_empty() else _roster)["units"]
	return roundi(of(kind, units[kind])) if units.has(kind) else 0
