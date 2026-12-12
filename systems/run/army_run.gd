class_name ArmyRun
extends RefCounted
## M04: the army between battles. After a win our fallen get up (except those banished by
## priests), the bodies of fallen humans give souls (soul_yield × the human's cost), and souls
## buy more undead at their cost up to the army limit. Souls carry over (PT-08). PT-28 (#122): the
## limit counts places — a strong unit takes several (units.json places).
## Numbers: data/balance/run.json; costs: data/balance/units.json.

var cfg: Dictionary
var army := {}  ## kind name → count (without the necromancer)
var souls := 0
var limit := 30
var places_bought := 0  ## PT-31 (#138): place lots bought for souls this run (the price grows)
var battle := 0  ## index into cfg.battles
var known: Array[String] = []
var bought := {}  ## bought on the current after-battle screen — only these can be taken back
## the last harvest, for the screen
var bodies := 0
var gain := 0
var lost := 0  ## banished by priests — gone for good
var risen := 0  ## fallen that got up again
var place := ""  ## where the next battle is (M05 map); "" — the gym run's own list
var souls_mul := 1.0  ## M06 «Кубок душ»
var layout := {}  ## PT-27 (#115): the undead's blocks as placed (ArmyLayout), kept for next battle
var bribe := false  ## PT-24 (M19): the next battle's garrison is bought off in part
var scare := false  ## PT-25 (#102): the next battle's militia are scared off in part
var challenge := false  ## PT-24 (M18): the elite general's challenge is taken for the next battle
var kit := ""  ## PT-24 (M10): the starting army picked, "" — not yet (the run's very start)
var _cost := {}
var _places := {}


func setup(p_cfg: Dictionary, roster: Dictionary) -> void:
	cfg = p_cfg
	var units: Dictionary = roster["units"]
	for n in units:
		_cost[n] = int(units[n]["cost"])
		_places[n] = int(units[n].get("places", 1))
	for n in cfg["known"]:
		known.append(str(n))
	for n in known:
		army[n] = 0
	var start: Dictionary = cfg["start_army"]
	for n in start:
		army[n] = int(start[n])
	limit = int(cfg["limit_start"])


## The places the army takes of its limit (PT-28: a strong unit takes more than one).
func size() -> int:
	var total := 0
	for n in army:
		total += int(army[n]) * places(n)
	return total


## How many undead there are, heads not places.
func heads() -> int:
	var total := 0
	for n in army:
		total += int(army[n])
	return total


func places(kind_name: String) -> int:
	return int(_places.get(kind_name, 1))


## How many of a kind still fit in the limit.
func room_for(kind_name: String) -> int:
	return maxi(0, limit - size()) / places(kind_name)


func cost(kind_name: String) -> int:
	return int(_cost.get(kind_name, 0))


func title() -> String:
	return place if place != "" else str(cfg["battles"][battle]["title"])


func battles() -> int:
	return (cfg["battles"] as Array).size()


## Armies for BattleSim.setup: our undead with the necromancer, and this battle's humans.
func battle_army() -> Dictionary:
	return {"undead": undead_army(), "humans": cfg["battles"][battle]["humans"]}


## Our side of a battle: the army and the necromancer.
func undead_army() -> Dictionary:
	var undead := {"necromancer": 1}
	for n in army:
		undead[n] = army[n]
	return undead


## After a won battle. Our fallen get up again — all but those a priest's holy light finished
## (gone for good, PT-08). Units that rose during the battle (bite, «Поднятие») crumble back into
## the bodies they came from, and those bodies count for souls too.
## Returns {"crumbled": ids, "risen": ids} for the view.
func harvest(sim: BattleSim) -> Dictionary:
	var now := {}
	for n in army:
		now[n] = 0
	var value := 0
	var crumbled: Array[int] = []
	var up: Array[int] = []
	bodies = 0
	lost = 0
	for i in sim.pos.size():
		var st := sim.state[i]
		if sim.side[i] == 1:
			if st == BattleSim.State.DEAD:
				bodies += 1
				value += cost(sim.kind_names[sim.kind[i]])
			continue
		if i == sim.necro_id:
			continue
		if i < sim.army_size:  # PT-22 (#91): the banished get up too — no loss for good
			if st == BattleSim.State.DEAD:
				up.append(i)
			var n := sim.kind_names[sim.kind[i]]
			now[n] = int(now.get(n, 0)) + 1
		elif st <= BattleSim.State.ROUT and sim.origin[i] >= 0:
			bodies += 1
			value += cost(sim.kind_names[sim.kind[sim.origin[i]]])
			crumbled.append(i)
	army = now
	risen = up.size()
	gain = floori(value * float(cfg["soul_yield"]) * souls_mul)
	souls += gain
	limit += int(cfg["limit_per_win"])
	bought.clear()
	return {"crumbled": crumbled, "risen": up}


func can_buy(kind_name: String) -> bool:
	return known.has(kind_name) and souls >= cost(kind_name) and room_for(kind_name) > 0


func buy(kind_name: String) -> bool:
	if not can_buy(kind_name):
		return false
	souls -= cost(kind_name)
	army[kind_name] = int(army.get(kind_name, 0)) + 1
	bought[kind_name] = int(bought.get(kind_name, 0)) + 1
	return true


## PT-31 (#138): the next lot of places for souls — its price, and buying it (`back` — sell the
## last one bought back, if the army still fits).
func place_price() -> int:
	var c: Dictionary = cfg.get("places", {"n": 5, "price": 30, "step": 15})
	return int(c["price"]) + int(c["step"]) * places_bought


func buy_places(back := false) -> bool:
	var n := int(cfg.get("places", {"n": 5})["n"])
	if back:
		if places_bought <= 0 or size() > limit - n:
			return false
		places_bought -= 1
		souls += place_price()
		limit -= n
		return true
	if souls < place_price():
		return false
	souls -= place_price()
	places_bought += 1
	limit += n
	return true


## Take back a unit bought on this screen (right click).
func unbuy(kind_name: String) -> bool:
	if int(bought.get(kind_name, 0)) <= 0:
		return false
	souls += cost(kind_name)
	army[kind_name] = int(army[kind_name]) - 1
	bought[kind_name] = int(bought[kind_name]) - 1
	return true


## Close the after-battle screen. Souls carry over in full — events and the shop want them.
func next_battle() -> void:
	battle += 1
	bought.clear()


## What lasts between moves, for the save file (the after-battle numbers start fresh).
func to_save() -> Dictionary:
	return {
		"army": army.duplicate(),
		"souls": souls,
		"limit": limit,
		"places_bought": places_bought,
		"battle": battle,
		"known": known.duplicate(),
		"souls_mul": souls_mul,
		"layout": layout.duplicate(true),
		"bribe": bribe,
		"scare": scare,
		"challenge": challenge,
		"kit": kit,
	}


func load_save(d: Dictionary) -> void:
	army.clear()
	var a: Dictionary = d["army"]
	for k in a:
		army[str(k)] = int(a[k])
	souls = int(d["souls"])
	limit = int(d["limit"])
	places_bought = int(d.get("places_bought", 0))
	battle = int(d["battle"])
	known.clear()
	for k in d["known"]:
		known.append(str(k))
	souls_mul = float(d["souls_mul"])
	layout = (d.get("layout", {}) as Dictionary).duplicate(true)
	bribe = bool(d.get("bribe", false))
	scare = bool(d.get("scare", false))
	challenge = bool(d.get("challenge", false))
	kit = str(d.get("kit", "base"))
