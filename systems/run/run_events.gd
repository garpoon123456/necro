class_name RunEvents
extends RefCounted
## M07: what events «?», Хорст's shop and the camp do to a run. Choices are effects from a small
## vocabulary written in content/events/act1.json; apply() changes the run and says what happened
## in one line for the toast.

var cfg: Dictionary
var run: ArmyRun
var rewards: RunRewards
var kingdom: Kingdom
var _seen: Array[String] = []


func setup(p_cfg: Dictionary, p_run: ArmyRun, p_rewards: RunRewards, p_kingdom: Kingdom) -> void:
	cfg = p_cfg
	run = p_run
	rewards = p_rewards
	kingdom = p_kingdom


## An event not met yet this run (all met — the pool starts over).
func next_event(rng: RandomNumberGenerator) -> Dictionary:
	var pool: Array = (cfg["events"] as Array).filter(func(e): return not _seen.has(e["id"]))
	if pool.is_empty():
		_seen.clear()
		pool = cfg["events"]
	var e: Dictionary = pool[rng.randi_range(0, pool.size() - 1)]
	_seen.append(str(e["id"]))
	return e


func can(choice: Dictionary) -> bool:
	var need: Dictionary = choice.get("need", {})
	if rewards.gold < int(need.get("gold", 0)) or run.souls < int(need.get("souls", 0)):
		return false
	var units: Dictionary = need.get("units", {})
	for k in units:
		if int(run.army.get(k, 0)) < int(units[k]):
			return false
	return true


## Applies an effect; returns the line to show.
func apply(effect: Dictionary, rng: RandomNumberGenerator) -> String:
	if effect.has("chance"):
		var c: Dictionary = effect["chance"]
		var win := rng.randf() < float(c["p"])
		var said := apply(c["win"] if win else c["lose"], rng)
		return str(c["win_text"] if win else c["lose_text"]) + (" · " + said if said != "" else "")
	var out: Array[String] = []
	if effect.has("souls"):
		run.souls = maxi(0, run.souls + int(effect["souls"]))
		out.append("%+d душ" % int(effect["souls"]))
	if effect.has("gold"):
		rewards.gold = maxi(0, rewards.gold + int(effect["gold"]))
		out.append("%+d золота" % int(effect["gold"]))
	var add: Dictionary = effect.get("add", {})
	for k in add:
		var n := mini(int(add[k]), run.room_for(k))
		run.army[k] = int(run.army.get(k, 0)) + n
		out.append("%s ×%d" % [_name(k), n] if n > 0 else "в армии нет места")
	var join: Dictionary = effect.get("join", {})  # newcomers who bring their own room
	for k in join:
		run.limit += int(join[k]) * run.places(k)
		run.army[k] = int(run.army.get(k, 0)) + int(join[k])
		out.append("%s ×%d сверх лимита" % [_name(k), int(join[k])])
	var lose: Dictionary = effect.get("lose", {})
	for k in lose:
		var n := mini(int(lose[k]), int(run.army.get(k, 0)))
		run.army[k] = int(run.army.get(k, 0)) - n
		out.append("потеряно: %s ×%d" % [_name(k), n])
	if effect.get("relic", "") == "random":
		out.append(_random_card("relic", rng))
	if effect.get("unlock", "") == "random":
		out.append(_random_card("unit", rng))
	if effect.get("spell", "") == "random":
		out.append(_random_card("spell", rng))
	if effect.get("upgrade", "") == "random":  # PT-22 (#88): a known type's next upgrade, free
		out.append(_random_upgrade(rng))
	for n in int(effect.get("level", 0)):  # PT-30 (#131): no levels — the necromancer grows
		rewards.grow()
		out.append(
			(
				"мест +%d, мана в начале боя +%d"
				% [int(rewards.cfg["win"]["limit"]), int(rewards.cfg["win"]["mana"])]
			)
		)
	if effect.has("limit"):
		run.limit += int(effect["limit"])
		out.append("лимит %+d" % int(effect["limit"]))
	if effect.has("capital"):
		kingdom.capital_mul *= 1.0 + float(effect["capital"])
	if effect.has("text"):
		return str(effect["text"])
	return ", ".join(out)


## A random reward of a kind through the elite's machinery; nothing left — souls instead.
func _random_card(kind: String, rng: RandomNumberGenerator) -> String:
	for card in rewards.offer(rng):
		if card["kind"] == kind:
			rewards.take(card)
			return (
				"%s: %s"
				% [
					{"relic": "Реликвия", "unit": "Новая нежить", "spell": "Усиление"}[kind],
					rewards.title(card)
				]
			)
	run.souls += 15
	return "+15 душ"


func _random_upgrade(rng: RandomNumberGenerator) -> String:
	var kinds := run.known.filter(func(k): return not rewards.up_next(k).is_empty())
	if kinds.is_empty():
		rewards.gold += 30
		return "улучшать нечего: +30 золота"
	var kind: String = kinds[rng.randi_range(0, kinds.size() - 1)]
	var title := str(rewards.up_next(kind)["title"])
	rewards.upgrade(kind, true)
	return "Улучшение: %s — %s" % [_name(kind), title]


func _name(kind: String) -> String:
	return str(HarvestScreen.NAMES.get(kind, kind)).to_lower()


## Хорст's goods for this visit: relics not taken, a bag of souls (new undead — in crypts, #68).
func shop_goods(rng: RandomNumberGenerator) -> Array[Dictionary]:
	var s: Dictionary = cfg["shop"]
	var goods: Array[Dictionary] = []
	var by: Dictionary = rewards.cfg.get("rarity", {}).get("price", {})  # PT-33: by rarity
	for c in rewards.offer_relics(rng, int(s["relics"])):  # PT-22: only relics worth having
		c["price"] = _price(float(s["relic_price"]) * float(by.get(Rarity.of(c, rewards.cfg), 1.0)))
		goods.append(c)
	var bag: Dictionary = s["souls"]
	goods.append({"kind": "souls", "souls": int(bag["souls"]), "price": _price(bag["price"])})
	return goods


## Buys one of Хорст's goods; returns the line to show, "" if gold is short.
func buy(good: Dictionary) -> String:
	if rewards.gold < int(good["price"]):
		return ""
	rewards.gold -= int(good["price"])
	if good["kind"] == "souls":
		run.souls += int(good["souls"])
		return "+%d душ" % int(good["souls"])
	rewards.take(good)
	return rewards.title(good)


func to_save() -> Dictionary:
	return {"seen": _seen.duplicate()}


func load_save(d: Dictionary) -> void:
	_seen.clear()
	for s in d["seen"]:
		_seen.append(str(s))


## Horst's price; «Вексель Хорста» takes a share off.
func _price(base: Variant) -> int:
	var mul := float(rewards.relic("bill")["price_mul"]) if rewards.has("bill") else 1.0
	return int(round(float(base) * mul))
