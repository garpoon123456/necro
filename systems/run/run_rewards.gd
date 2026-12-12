class_name RunRewards
extends RefCounted
## M06: what a run earns besides souls — gold, necromancer levels, spells, relics and new undead
## types. PT-17 (decisions #67–#69): the first spell is picked at the start, a new spell or an
## upgrade every level.spell_every levels; an elite gives 1 of 3 relics; a crypt 1 of 2 new types.
## PT-20 (#78): a spell grows along its tree (spell_tree) — levels 2 and 4 are a choice of two.
## Changes the ArmyRun it is given (known types, limit, souls multiplier); battle-side effects of
## relics are applied by the gym. PT-20 (#77): the undead types' upgrades, bought for gold after a
## battle (unit_ups), go into the roster of every battle (unit_roster). Numbers:
## data/balance/rewards.json. PT-30 (#131): no levels any more — a win brings a pick of three cards
## of different kinds at random (offer_win): the army's places, start mana, a spell, gold, a type's
## upgrade. PT-33: the relics and the types have a rarity (Rarity) — picks roll it first.
## PT-34 (the user): the gold card gave way to the necromancer's own upgrades (NecroUps); a spell
## comes as a pair — a new one or the next step of a known one, pick which.

const WIN_TEXT := {"limit": "в армии", "mana": "в начале каждого боя", "gold": "на кузню и лавку"}

var cfg: Dictionary
var run: ArmyRun
var gold := 0
var gold_gain := 0  ## the last battle's gold, for the screen
var gold_mul := 1.0  ## PT-26 (#108): the difficulty's gold ×, set by the gym from the kingdom
var mana_mul := 1.0  ## PT-28: the difficulty's mana regen × (easy's magic carries the capital)
var wins := 0
var mana_bonus := 0  ## PT-30 (#131): the start mana the wins' cards (and the events) gave
var relics: Array[String] = []
var spells: Array[String] = []  ## the spells the necromancer knows (PT-17)
var spell_path := {}  ## PT-20: spell → the options taken along its tree, in order
var unit_ups := {}  ## PT-20: type → upgrades bought (0…3)
var necro := NecroUps.new()  ## PT-34: the necromancer's own upgrades


func setup(p_cfg: Dictionary, p_run: ArmyRun) -> void:
	cfg = p_cfg
	run = p_run
	necro.setup(cfg.get("necro", {"ups": {}, "max": {}, "chance": {}}))
	run.known.clear()
	for n in cfg["start_known"]:
		run.known.append(str(n))


func has(id: String) -> bool:
	return relics.has(id)


func relic(id: String) -> Dictionary:
	return cfg["relics"][id]


## After a won battle: gold, win.auto_limit places (the pick of three cards the gym opens —
## offer_win).
func award(defenders: int, elite: bool) -> void:
	var g: Dictionary = cfg["gold"]
	var base := int(g["elite"] if elite else g["battle"])
	var mul := (float(relic("ring")["gold_mul"]) if has("ring") else 1.0) * gold_mul
	gold_gain = int(round((base + defenders / int(g["per_defenders"])) * mul))
	gold += gold_gain
	wins += 1
	run.limit += int(cfg["win"].get("auto_limit", 0))  # PT-31 (#138): the limit grows anyway


## An event's gift (it was a level): the places and the mana of both cards at once.
func grow() -> void:
	run.limit += int(cfg["win"]["limit"])
	mana_bonus += int(cfg["win"]["mana"])


## PT-30 (#131): a win's pick — `n` cards of different kinds at random: the army's places, start
## mana (while below win.mana_most), the spells (PT-34: a pair — a new one and the next step of a
## known one), the necromancer's upgrade (PT-34: it was gold), the next upgrade of a type in the
## army (free).
func offer_win(rng: RandomNumberGenerator, n: int, all_spells: Array) -> Array[Dictionary]:
	var w: Dictionary = cfg["win"]
	var pool: Array = [[{"kind": "limit", "id": "limit", "n": int(w["limit"])}]]
	if mana_bonus < int(w["mana_most"]):
		pool.append([{"kind": "mana", "id": "mana", "n": int(w["mana"])}])
	var sp := offer_spells(rng, 2, all_spells)
	if not sp.is_empty():
		pool.append(sp)
	var nu := necro.offer(rng)
	if not nu.is_empty():
		pool.append([nu])
	var ups := run.known.filter(
		func(k): return int(run.army.get(k, 0)) > 0 and not up_next(k).is_empty()
	)
	if not ups.is_empty():
		pool.append([{"kind": "up", "id": str(ups[rng.randi_range(0, ups.size() - 1)])}])
	var out: Array[Dictionary] = []
	while out.size() < n and not pool.is_empty():
		var e: Array = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		while out.size() + e.size() > n and not out.is_empty():
			out.pop_back()  # the spells' pair stays whole: it pushes out a single card
		out.append_array(e)
	return out


## Spell cards, `n` at most: a spell not known yet (kind «learn», while a slot is free) and the
## next step of a known one's tree (kind «spell», `opt` — the option; both branches of a branching
## step while there is room). At the start nothing is known: only «learn».
func offer_spells(rng: RandomNumberGenerator, n: int, all_spells: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var fresh := all_spells.filter(func(s): return not spells.has(s))
	if not fresh.is_empty() and spells.size() < NecroSpells.SLOTS:
		out.append({"kind": "learn", "id": str(fresh[rng.randi_range(0, fresh.size() - 1)])})
	var grown := spells.filter(func(s): return not next_tier(s).is_empty())
	while out.size() < n and not grown.is_empty():
		var s: String = grown.pop_at(rng.randi_range(0, grown.size() - 1))
		var opts := next_tier(s).duplicate()
		while out.size() < n and not opts.is_empty():
			var o: Dictionary = opts.pop_at(rng.randi_range(0, opts.size() - 1))
			out.append({"kind": "spell", "id": s, "opt": str(o["id"])})
	return out.slice(0, n)


## The options of a known spell's next step: two at a branching step, one, or none — fully grown.
func next_tier(id: String) -> Array:
	var tiers: Array = cfg["spell_tree"].get(id, [])
	var n := (spell_path.get(id, []) as Array).size()
	return tiers[n] if n < tiers.size() else []


func _option(id: String, opt: String) -> Dictionary:
	for tier in cfg["spell_tree"][id]:
		for o in tier:
			if o["id"] == opt:
				return o
	return {}


## A crypt (decision #68): `n` undead types not known yet, to choose one.
func offer_units(rng: RandomNumberGenerator, n: int) -> Array[Dictionary]:
	var units := (cfg["unlock"] as Array).filter(func(u): return not run.known.has(u))
	var out: Array[Dictionary] = []
	while out.size() < n and not units.is_empty():
		var i := _rare_pick(rng, units, "unit", "crypt")
		out.append({"kind": "unit", "id": str(units[i])})
		units.remove_at(i)
	return out


## Three cards of any kind (events reward through it): a new type, a relic, an upgrade of a known
## spell — from what is left; when a kind runs out, more relics, then upgrades, fill the three.
func offer(rng: RandomNumberGenerator) -> Array[Dictionary]:
	var units := (cfg["unlock"] as Array).filter(func(n): return not run.known.has(n))
	var rel := (cfg["relics"] as Dictionary).keys().filter(
		func(r): return not relics.has(r) and _useful(r)
	)
	var sp := spells.filter(func(s): return not next_tier(s).is_empty())
	var out: Array[Dictionary] = []
	var pick := func(pool: Array, kind: String) -> void:
		if not pool.is_empty():
			var i := (
				rng.randi_range(0, pool.size() - 1)
				if kind == "spell"
				else _rare_pick(rng, pool, kind, "chance")
			)
			out.append({"kind": kind, "id": str(pool[i])})
			pool.remove_at(i)
	pick.call(units, "unit")
	pick.call(rel, "relic")
	pick.call(sp, "spell")
	while out.size() < 3 and not rel.is_empty():
		pick.call(rel, "relic")
	while out.size() < 3 and not sp.is_empty():
		pick.call(sp, "spell")
	for c in out:  # a step of the tree: one of its options at random
		if c["kind"] == "spell":
			var tier := next_tier(str(c["id"]))
			c["opt"] = str(tier[rng.randi_range(0, tier.size() - 1)]["id"])
	return out


## The pass (PT-14, decision #61): `n` relics not yet held, to choose one; `source` — whose odds of
## the rarities (an elite's are better).
func offer_relics(rng: RandomNumberGenerator, n: int, source := "chance") -> Array[Dictionary]:
	var rel := (cfg["relics"] as Dictionary).keys().filter(
		func(r): return not relics.has(r) and _useful(r)
	)
	var out: Array[Dictionary] = []
	while out.size() < n and not rel.is_empty():
		var i := _rare_pick(rng, rel, "relic", source)
		out.append({"kind": "relic", "id": str(rel[i])})
		rel.remove_at(i)
	return out


func take(card: Dictionary) -> void:
	var id := str(card["id"])
	match card["kind"]:
		"unit":
			run.known.append(id)
			run.army[id] = int(run.army.get(id, 0))
		"relic":
			relics.append(id)
			if id == "skull":
				run.limit += int(relic(id)["limit"])
			elif id == "cup":
				run.souls_mul = float(relic(id)["souls_mul"])
		"spell":
			if not spell_path.has(id):
				spell_path[id] = []
			(spell_path[id] as Array).append(str(card["opt"]))
		"learn":
			spells.append(id)
		"limit":
			run.limit += int(card["n"])
		"mana":
			mana_bonus += int(card["n"])
		"gold":
			gold += int(card["n"])
		"up":
			upgrade(id, true)
		"necro":
			necro.take(id)


## A card's name; a spell card brings its own (the gym knows the spells' numbers).
func title(card: Dictionary) -> String:
	if card.has("title"):
		return str(card["title"])
	var id := str(card["id"])
	var n := int(card.get("n", 0))
	var out := ""
	match card["kind"]:
		"unit":
			out = str(HarvestScreen.NAMES.get(id, id))
		"relic":
			out = str(relic(id)["title"])
		"limit", "mana", "gold":  # PT-30 (#131): a win's cards
			out = {"limit": "+%d мест", "mana": "+%d маны", "gold": "+%d золота"}[card["kind"]] % n
		"up":
			out = str(up_next(id).get("title", ""))
		"necro":  # PT-34
			out = str(necro.up(id)["title"])
		_:
			out = str(_option(id, str(card["opt"]))["title"])
	return out


func text(card: Dictionary) -> String:
	if card.has("text"):
		return str(card["text"])
	var id := str(card["id"])
	var out := ""
	match card["kind"]:
		"unit":
			out = "Новая нежить в найме: %d душ за бойца" % run.cost(id)
		"relic":
			out = str(relic(id)["text"])
		"limit", "mana", "gold":
			out = WIN_TEXT[card["kind"]]
		"up":
			out = "%s: %s" % [HarvestScreen.NAMES.get(id, id), up_next(id).get("text", "")]
		"necro":  # PT-34
			out = necro.text(id)
		_:
			out = str(_option(id, str(card["opt"]))["text"])
	return out


## The next upgrade of a type: {title, text, price, …}, or {} — none left (or none at all).
func up_next(kind: String) -> Dictionary:
	var tiers: Array = cfg["unit_ups"].get(kind, [])
	var n := int(unit_ups.get(kind, 0))
	if n >= tiers.size():
		return {}
	var up: Dictionary = (tiers[n] as Dictionary).duplicate()
	if has("ledger"):  # Хорст's ledger: the upgrades cheaper
		up["price"] = int(round(float(up["price"]) * float(relic("ledger")["up_price_mul"])))
	return up


## Buys the next upgrade if there is one and the gold is enough (`free` — an event gives it).
func upgrade(kind: String, free := false) -> bool:
	var up := up_next(kind)
	if up.is_empty() or not free and gold < int(up["price"]):
		return false
	if not free:
		gold -= int(up["price"])
	unit_ups[kind] = int(unit_ups.get(kind, 0)) + 1
	return true


## The roster a battle uses: every type with the upgrades bought (health, damage, speed ×, armor +,
## the ability's numbers set anew).
func unit_roster(base: Dictionary) -> Dictionary:
	var r: Dictionary = base.duplicate(true)
	for kind in unit_ups:
		var d: Dictionary = r["units"][kind]
		var tiers: Array = cfg["unit_ups"][kind]
		for i in int(unit_ups[kind]):
			var up: Dictionary = tiers[i]
			for k in ["hp", "damage", "speed", "terror"]:
				if up.has(k):
					d[k] = float(d[k]) * float(up[k])
			d["armor"] = float(d["armor"]) + float(up.get("armor", 0))
			var ab: Dictionary = up.get("ability", {})
			for k in ab:
				d["ability"][k] = ab[k]
	for id in relics:  # PT-20 (#84): the relics of a type
		var rel := relic(id)
		if not rel.has("unit"):
			continue
		var u: Dictionary = r["units"][rel["unit"]]
		var mul: Dictionary = rel.get("mul", {})
		for k in mul:
			u[k] = float(u[k]) * float(mul[k])
		var amul: Dictionary = rel.get("ability_mul", {})
		for k in amul:
			u["ability"][k] = float(u["ability"][k]) * float(amul[k])
		var add: Dictionary = rel.get("ability_add", {})
		for k in add:
			u["ability"][k] = float(u["ability"][k]) + float(add[k])
	if cfg.has("army_bonus"):  # PT-22: the army's shape — a legion, a menagerie
		ArmyBonus.apply(r, run.army, cfg["army_bonus"])
	necro.roster(r)  # PT-34: the necromancer's own upgrades
	return r


## Which of `pool` (ids of `kind`) a pick takes: the rarity first, by the odds of `source`.
func _rare_pick(rng: RandomNumberGenerator, pool: Array, kind: String, source: String) -> int:
	var r: Dictionary = cfg.get("rarity", {})
	var tiers := pool.map(func(id): return Rarity.of({"kind": kind, "id": id}, cfg))
	return Rarity.pick(rng, tiers, r.get(source, r.get("chance", {})))


## A relic worth offering: one for a type or a spell only once the run has it (PT-20).
func _useful(id: String) -> bool:
	var rel := relic(id)
	if rel.has("unit") and not run.known.has(str(rel["unit"])):
		return false
	return not rel.has("spell") or spells.has(str(rel["spell"]))


## The spells config for the next battle: the known spells, upgrades, the blood cup, start mana
## from the wins' cards.
func spell_config(base: Dictionary) -> Dictionary:
	var c: Dictionary = base.duplicate(true)
	c["known"] = spells.duplicate()
	for s in c["spells"]:  # PT-33: a spell sits in the slot it was learned into (0 — not known)
		c["spells"][s]["key"] = spells.find(s) + 1
	for s in spell_path:
		for opt in spell_path[s]:
			var up := _option(s, str(opt))
			var fixed: Dictionary = up.get("set", {})
			for k in fixed:
				c["spells"][s][k] = fixed[k]
			var mul: Dictionary = up.get("mul", {})
			for k in mul:
				c["spells"][s][k] = float(c["spells"][s][k]) * float(mul[k])
	necro.spell_config(c)  # PT-34: the necromancer's own upgrades
	var mana: Dictionary = c["mana"]
	mana["start"] = minf(float(mana.get("max", 100.0)), float(mana["start"]) + mana_bonus)
	if has("hourglass"):
		for s in c["spells"]:
			var sp: Dictionary = c["spells"][s]
			sp["cooldown"] = float(sp["cooldown"]) * float(relic("hourglass")["cooldown_mul"])
			if sp.has("cost"):  # PT-30: mana is what holds spells back now — the hourglass saves it
				sp["cost"] = roundf(
					float(sp["cost"]) * float(relic("hourglass").get("cost_mul", 1.0))
				)
	for id in relics:  # PT-20 (#84): the relics of a spell
		var rel := relic(id)
		if rel.has("spell") and c["spells"].has(rel["spell"]):
			var smul: Dictionary = rel.get("spell_mul", {})
			for k in smul:
				c["spells"][rel["spell"]][k] = float(c["spells"][rel["spell"]][k]) * float(smul[k])
	mana["regen"] = float(mana["regen"]) * mana_mul
	if has("blood"):  # PT-28 (#123): «Чаша крови» — the mana fills faster
		mana["regen"] = float(mana["regen"]) * float(relic("blood")["regen_mul"])
	return c


func to_save() -> Dictionary:
	return {
		"gold": gold,
		"wins": wins,
		"mana_bonus": mana_bonus,
		"relics": relics.duplicate(),
		"spell_path": spell_path.duplicate(true),
		"spells": spells.duplicate(),
		"unit_ups": unit_ups.duplicate(),
		"necro": necro.to_save(),
	}


func load_save(d: Dictionary) -> void:
	gold = int(d["gold"])
	wins = int(d["wins"])
	mana_bonus = int(d.get("mana_bonus", (int(d.get("level", 1)) - 1) * 4))  # a save from levels
	relics.clear()
	for r in d["relics"]:
		relics.append(str(r))
	spell_path.clear()
	var path: Dictionary = d.get("spell_path", {})
	for s in path:
		spell_path[str(s)] = []
		for o in path[s]:
			(spell_path[str(s)] as Array).append(str(o))
	spells.clear()
	for s in d["spells"]:
		spells.append(str(s))
	unit_ups.clear()
	var u: Dictionary = d.get("unit_ups", {})
	for k in u:
		unit_ups[str(k)] = int(u[k])
	necro.load_save(d.get("necro", {}))
