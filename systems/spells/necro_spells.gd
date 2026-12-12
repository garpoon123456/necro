class_name NecroSpells
extends RefCounted
## M03: the necromancer's spells (PT-20 #78: five — corpse blast and terror added). PT-28 (#123):
## mana fills by itself, `regen` a second of the battle's clock (deaths give none — killing for
## mana snowballed). Works on a BattleSim; draws nothing — the view reads `clouds`, `mana`, `cd`.
## PT-34 (the user): eight — «Ярость», «Хватка мертвецов», «Иссушение» added; the necromancer has
## SLOTS slots, so a run knows six at most.

signal cast(spell: String, at: Vector2, count: int)
signal raised(id: int)

const ORDER: Array[String] = [
	"raise", "shield", "miasma", "corpse_blast", "terror", "rage", "grasp", "drain"
]
const SLOTS := 6

var sim: BattleSim
var spells: Dictionary = {}
var known: Array[String] = []  ## PT-17: only these can be cast (all, outside a run)
var mana := 0.0
var mana_max := 100.0
var cd := {}
var clouds: Array[Dictionary] = []  ## {at, r, left, tick}
var casts := {}
var free := 0  ## PT-34 «Печать бездны»: casts that cost no mana
var _regen := 3.0  ## mana a second of the clock the player sees


func setup(p_sim: BattleSim, cfg: Dictionary) -> void:
	sim = p_sim
	spells = cfg["spells"]
	var m: Dictionary = cfg["mana"]
	mana = float(m["start"])
	mana_max = float(m["max"])
	_regen = float(m["regen"])
	known.clear()
	for id in cfg.get("known", ORDER.slice(0, SLOTS)):
		known.append(str(id))
	for id in ORDER:
		cd[id] = 0.0
		casts[id] = 0
	for id in spells:  # PT-33: a spell sits in the slot it was learned into: key = slot (0 — none)
		spells[id]["key"] = known.find(id) + 1


## PT-33: the spell in slot `i` (key i + 1) — the spells fill the slots in the order learned.
func in_slot(i: int) -> String:
	return known[i] if i >= 0 and i < known.size() else ""


func step(dt: float) -> void:
	mana = minf(mana_max, mana + _regen * dt / float(sim.tuning.pace))
	for id in ORDER:
		cd[id] = maxf(0.0, float(cd[id]) - dt)
	var dps := float(spells["miasma"]["dps"]) * sim.tuning.hp_mul
	var k := 0
	while k < clouds.size():
		var c := clouds[k]
		c["left"] = float(c["left"]) - dt
		c["tick"] = float(c["tick"]) - dt
		if float(c["tick"]) <= 0.0:
			c["tick"] = float(spells["miasma"]["tick"])
			for j in _in_circle(c["at"], float(c["r"]), 1, false):
				sim.hurt(j, dps * float(spells["miasma"]["tick"]), sim.necro_id)
		if float(c["left"]) <= 0.0:
			clouds.remove_at(k)
		else:
			k += 1


func ready_to_cast(id: String) -> bool:
	if not known.has(id):
		return false
	var s: Dictionary = spells[id]
	var alive := sim.necro_id >= 0 and sim.state[sim.necro_id] <= BattleSim.State.ROUT
	var paid := free > 0 or mana >= float(s["cost"])
	return alive and sim.winner < 0 and paid and float(cd[id]) <= 0.0


## Cast at a point. Returns how many units it touched; 0 for «raise» means nothing to raise —
## then no mana is spent.
func cast_at(id: String, at: Vector2) -> int:
	if not ready_to_cast(id):
		return 0
	var s: Dictionary = spells[id]
	var count := _effect(id, at, s)
	if count < 0:
		return 0  # nothing to act on (no bodies, nobody in the circle): no mana spent
	if free > 0:
		free -= 1
	else:
		mana -= float(s["cost"])
	cd[id] = float(s["cooldown"])
	casts[id] = int(casts[id]) + 1
	cast.emit(id, at, count)
	return count


## What a spell does at a point: how many it touched, -1 — nothing to act on.
func _effect(id: String, at: Vector2, s: Dictionary) -> int:
	var r := float(s["radius"])
	var count := 0
	match id:
		"raise":
			for c in _in_circle(at, r, 1, true).slice(0, int(s["max"])):
				sim.state[c] = BattleSim.State.CONSUMED
				var z := sim.spawn(str(s["unit"]), 0, sim.pos[c], c)
				sim.reassembled[z] = 1  # raised for one battle, they don't get up twice
				raised.emit(z)
				count += 1
		"shield":
			for j in _in_circle(at, r, 0, false):
				sim.shield_until[j] = sim.time + float(s["duration"])
				sim.shield_hits[j] = int(s.get("hits", 1))  # PT-30: it was one hit — too weak
				count += 1
		"miasma":
			clouds.append({"at": at, "r": r, "left": float(s["duration"]), "tick": 0.0})
			count = _in_circle(at, r, 1, false).size()
		"corpse_blast":
			count = _blast(at, s)  # -1: no bodies, nothing burns
		"terror":
			for j in _in_circle(at, r, 1, false):
				if sim.state[j] != BattleSim.State.ROUT:
					sim.fear[j] += float(s["fear"])
				count += 1
		"rage":  # PT-34: the undead in the circle hit harder for a while
			for j in _in_circle(at, r, 0, false):
				sim.dmg_buff[j] = float(s["mul"])
				sim.dmg_buff_until[j] = sim.time + float(s["duration"])
				count += 1
		"grasp":  # PT-34: hands from the ground hold the humans in place and claw them
			for j in _in_circle(at, r, 1, false):
				sim.root_until[j] = sim.time + float(s["duration"])
				sim.hurt(j, float(s["damage"]) * sim.tuning.hp_mul, sim.necro_id)
				count += 1
		"drain":
			count = _drain(at, s)
	if count == 0 and id in ["raise", "terror", "grasp", "drain"]:
		count = -1
	return count


## Corpse blast: up to `max` human bodies in the circle burst — the living around each are hurt;
## the bodies are gone. Returns the hurt (a human hit by two blasts counts twice), -1 — no bodies.
func _blast(at: Vector2, s: Dictionary) -> int:
	var bodies := _in_circle(at, float(s["radius"]), 1, true).slice(0, int(s["max"]))
	if bodies.is_empty():
		return -1
	var hits := 0
	var dmg := float(s["damage"]) * sim.tuning.hp_mul
	for b in bodies:
		sim.state[b] = BattleSim.State.CONSUMED
		for j in _in_circle(sim.pos[b], float(s["blast"]), 1, false):
			sim.hurt(j, dmg, sim.necro_id)
			hits += 1
	return hits


## PT-34 «Иссушение»: the humans in the circle lose health, the undead in it heal. Returns the hurt.
func _drain(at: Vector2, s: Dictionary) -> int:
	var prey := _in_circle(at, float(s["radius"]), 1, false)
	for j in prey:
		sim.hurt(j, float(s["damage"]) * sim.tuning.hp_mul, sim.necro_id)
	if prey.is_empty():
		return 0
	for j in _in_circle(at, float(s["radius"]), 0, false):
		var most := sim.k_hp[sim.kind[j]] * sim.tuning.hp_mul
		sim.hp[j] = minf(most, sim.hp[j] + float(s["heal"]) * sim.tuning.hp_mul)
	return prey.size()


## Units of a side inside a circle: alive ones, or corpses (`dead` = true) of that side.
func _in_circle(at: Vector2, r: float, side: int, dead: bool) -> Array[int]:
	var out: Array[int] = []
	var r2 := r * r
	for j in sim.pos.size():
		if sim.side[j] != side or at.distance_squared_to(sim.pos[j]) > r2:
			continue
		var st := sim.state[j]
		if dead and st == BattleSim.State.DEAD or not dead and st <= BattleSim.State.ROUT:
			if j != sim.necro_id:
				out.append(j)
	return out


## Best spot for a measuring bot: the given points scored by how many units of `side`
## (or corpses) lie within the spell's radius.
func best_spot(id: String, candidates: PackedVector2Array, side: int, dead: bool) -> Vector2:
	var best := Vector2.ZERO
	var best_n := -1
	for p in candidates:
		var n := _in_circle(p, float(spells[id]["radius"]), side, dead).size()
		if n > best_n:
			best_n = n
			best = p
	return best
