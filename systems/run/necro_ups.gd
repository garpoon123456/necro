class_name NecroUps
extends RefCounted
## PT-34 (the user: «gold is not that important — upgrade the necromancer himself, a build through
## him»): a win's card «Некромант» brings one upgrade of the necromancer — his staff (reach, damage,
## speed, a burst), his health, the lightning, the mana and the spells; common, rare, epic or
## legendary (Rarity), a common one taken up to three times. Numbers: rewards.json necro.
## The run keeps `taken` (id → times); a battle binds the sim for the upgrades that act in it.

var cfg: Dictionary  ## rewards.json necro
var taken := {}
var sim: BattleSim
var spells: NecroSpells
var _queue: Array[int] = []  ## the reaper's dead, to get up after the step


func setup(p_cfg: Dictionary) -> void:
	cfg = p_cfg
	taken.clear()


func up(id: String) -> Dictionary:
	return cfg["ups"][id]


func can_take(id: String) -> bool:
	return int(taken.get(id, 0)) < int(cfg["max"][str(up(id)["rarity"])])


## A win's card: an upgrade not taken to its most, the rarity rolled first; {} — none left.
func offer(rng: RandomNumberGenerator) -> Dictionary:
	var pool := (cfg["ups"] as Dictionary).keys().filter(func(id): return can_take(str(id)))
	if pool.is_empty():
		return {}
	var tiers := pool.map(func(id): return str(up(str(id))["rarity"]))
	return {"kind": "necro", "id": str(pool[Rarity.pick(rng, tiers, cfg["chance"])])}


func take(id: String) -> void:
	taken[id] = int(taken.get(id, 0)) + 1


## The card's rule line; one taken more than once says how far it went.
func text(id: String) -> String:
	var most := int(cfg["max"][str(up(id)["rarity"])])
	var line := str(up(id)["text"])
	if most > 1 and taken.has(id):
		line += "\nУже взято: %d из %d" % [int(taken[id]), most]
	return line


## × of a number over the upgrades taken (`group`: mul, bolt, mana, spells).
func mul(group: String, key: String) -> float:
	var m := 1.0
	for id in taken:
		var g: Dictionary = up(id).get(group, {})
		if g.has(key):
			m *= pow(float(g[key]), int(taken[id]))
	return m


## + of a number over the upgrades taken (`group`: add, mana).
func add(group: String, key: String) -> float:
	var sum := 0.0
	for id in taken:
		sum += float((up(id).get(group, {}) as Dictionary).get(key, 0.0)) * int(taken[id])
	return sum


## The battle's roster: the necromancer's own numbers.
func roster(r: Dictionary) -> void:
	if taken.is_empty() or not r["units"].has("necromancer"):
		return
	var d: Dictionary = r["units"]["necromancer"]
	for k in ["hp", "damage", "period"]:
		d[k] = float(d[k]) * mul("mul", k)
	d["range"] = float(d["range"]) + add("add", "range")
	d["armor"] = float(d["armor"]) + add("add", "armor")


## The battle's spells config: the mana pool and every spell's circle and price.
func spell_config(c: Dictionary) -> void:
	if taken.is_empty():
		return
	var m: Dictionary = c["mana"]
	m["max"] = float(m.get("max", 100.0)) + add("mana", "max")
	m["regen"] = float(m["regen"]) * mul("mana", "regen")
	for s in c["spells"]:
		var sp: Dictionary = c["spells"][s]
		if sp.has("radius"):
			sp["radius"] = float(sp["radius"]) * mul("spells", "radius")
		if sp.has("cost"):
			sp["cost"] = roundf(float(sp["cost"]) * mul("spells", "cost"))


## An upgrade's special number taken (splash, harvest, guard, reaper, lives), or `none`.
func special(key: String, none: Variant = null) -> Variant:
	for id in taken:
		if up(id).has(key):
			return up(id)[key]
	return none


## A battle is set up: the staff's burst, the second life, the guard; the kills are watched.
func bind(p_sim: BattleSim, p_spells: NecroSpells) -> void:
	sim = p_sim
	spells = p_spells
	_queue.clear()
	var burst: Array = special("splash", [])
	if not burst.is_empty():
		sim.necro_splash = Vector2(float(burst[0]), float(burst[1]))
	sim.necro_lives = int(special("lives", 0))
	var home := sim.pos[sim.necro_id]
	var guard := int(special("guard", 0))
	for k in guard:
		var at := home + Vector2.from_angle(TAU * k / guard) * Vector2(16.0, 12.0)
		sim.spawn("skeleton_warrior", 0, at)
	if special("harvest") != null or special("reaper") != null:
		sim.unit_died.connect(_on_died)


func _on_died(id: int) -> void:
	if sim.side[id] != 1 or sim.killer[id] != sim.necro_id:
		return
	if spells != null and special("harvest") != null:
		spells.mana = minf(spells.mana_max, spells.mana + float(special("harvest")))
	if special("reaper") != null:
		_queue.append(id)


## After the battle's step: the reaper's dead get up as skeleton warriors (not inside the step).
func step() -> void:
	for c in _queue:
		if sim.state[c] != BattleSim.State.DEAD:
			continue
		sim.state[c] = BattleSim.State.CONSUMED
		var z := sim.spawn("skeleton_warrior", 0, sim.pos[c], c)
		sim.reassembled[z] = 1  # like «Поднятие»: up for this battle, not twice
		if spells != null:
			spells.raised.emit(z)
	_queue.clear()


## The upgrades taken, a line for his card: «Улучшения: Костяные пальцы ×2, Чёрный огонь».
func summary() -> String:
	var names: Array[String] = []
	for id in taken:
		var n := int(taken[id])
		names.append(str(up(id)["title"]) + (" ×%d" % n if n > 1 else ""))
	return "Улучшения: " + ", ".join(names) if not names.is_empty() else ""


func to_save() -> Dictionary:
	return taken.duplicate()


func load_save(d: Dictionary) -> void:
	taken.clear()
	for k in d:
		taken[str(k)] = int(d[k])
