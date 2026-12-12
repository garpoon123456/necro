extends "res://scenes/gyms/map_gym.gd"
## M06 rewards gym: the act map with rewards — gold for every battle; PT-30 (#131): a win's pick of
## three cards of different kinds (places, mana, a spell, gold, an upgrade) instead of the
## necromancer's levels (PT-26 #106: the run starts knowing start_spell), an elite gives
## 1 of 3 relics (new undead types come from crypts, the events gym). Only the skeleton warrior
## and archer are known at the start.
## Arguments as in the map gym, plus for the --autorun bot: --pick=unit|relic|spell|learn (which
## card it prefers) and --elite (it takes an elite whenever one is next to it).
## PT-34: a win's «Некромант» card (it was gold) — his own upgrades (NecroUps): the lightning's
## numbers go into this gym's own copy of the tuning; --demo=necro shows three of them.

const REWARDS_PATH := "res://data/balance/rewards.json"
const FLARE := 0.6  ## the chosen card flares, then the hiring screen opens
const WIN_ORDER := ["limit", "learn", "spell", "up", "mana", "necro"]  ## the bot's way with a win

var rewards: RunRewards
var opened_now: Array[String] = []  ## the unlocks this run opened, for the end card
var _rcfg: Dictionary
var _ritual_cfg: Dictionary  ## data/balance/rituals.json: the bribe and «Запугать» (PT-26 #107)
var _bot_bribe := false  ## --bribe: the measuring bot buys off garrisons it can afford
var _challenge_cfg: Dictionary  ## PT-24 (M18): data/balance/challenges.json
var _bot_challenge := false  ## --challenge: the measuring bot takes every general's challenge
var _unlock_cfg: Dictionary  ## PT-24 (M10): data/balance/unlocks.json
var _reward: RewardScreen
var _pick_pref := "unit"
var _seek_elite := false
var _no_raise := false  ## --no-raise: the measuring bot never takes Raise (PT-22)
var _was_elite := false
var _card_t := 0.0
var _relic_bar: RelicBar
var _nailed := 0  ## «Гвоздь из гроба»: humans fallen this battle
var _nail_queue: Array[int] = []  ## corpses to raise after the sim's step
var _paid := false  ## a won battle's gold still to be rung in on the next screen
var _picks: Array[String] = []  ## picks due after a win, before hiring: win, elite
var _pick_now := ""  ## what the reward screen is for: kit | win | spell | elite | pass | crypt
var _pick_at := -1  ## the place (the pass, a crypt) whose pick is on the screen
var _bolt0 := Vector3.ZERO  ## PT-34: the lightning's own damage, radius, cooldown (the necro ×)


func _ready() -> void:
	_rcfg = JSON.parse_string(FileAccess.get_file_as_string(REWARDS_PATH))
	_ritual_cfg = JSON.parse_string(
		FileAccess.get_file_as_string("res://data/balance/rituals.json")
	)
	_challenge_cfg = JSON.parse_string(
		FileAccess.get_file_as_string("res://data/balance/challenges.json")
	)
	_unlock_cfg = JSON.parse_string(
		FileAccess.get_file_as_string("res://data/balance/unlocks.json")
	)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pick="):
			_pick_pref = a.trim_prefix("--pick=")
		elif a == "--elite":
			_seek_elite = true
		elif a == "--no-raise":
			_no_raise = true
		elif a == "--bribe":
			_bot_bribe = true
		elif a == "--challenge":
			_bot_challenge = true
	super()
	tuning = tuning.duplicate()  # PT-34: the necromancer's upgrades change the lightning's numbers
	_bolt0 = Vector3(tuning.lightning_damage, tuning.lightning_radius, tuning.lightning_cooldown)
	_screen.tuning = tuning
	for a in OS.get_cmdline_user_args():  # --relics=nail,bell: start the run holding them
		if a.begins_with("--relics="):
			for id in a.trim_prefix("--relics=").split(","):
				rewards.take({"kind": "relic", "id": id})
			_restart()
	_relic_bar = RelicBar.new()
	_bar.get_parent().add_child(_relic_bar)
	_reward = RewardScreen.new()
	_bar.get_parent().add_child(_reward)
	for a in OS.get_cmdline_user_args():  # a look at the screens without playing up to an elite
		if a == "--demo=reward":
			var rng := RandomNumberGenerator.new()
			_reward.open(rewards, rewards.offer(rng))
		elif a == "--demo=spells":  # PT-20: a step of a spell's tree with two branches
			rewards.take({"kind": "learn", "id": "miasma"})
			rewards.take({"kind": "learn", "id": "raise"})
			rewards.take({"kind": "spell", "id": "raise", "opt": "raise_rows"})
			_map.visible = false
			_open_pick("spell")
		elif a == "--demo=elite":  # PT-33: an elite's relics, the rarities' better odds
			_map.visible = false
			_open_pick("elite")
		elif a == "--demo=win":  # PT-30 (#131): a win's three cards
			rewards.take({"kind": "learn", "id": "raise"})
			run.army["skeleton_warrior"] = 10
			_map.visible = false
			_open_pick("win")
		elif a == "--demo=necro":  # PT-34: the necromancer's upgrades, three rarities
			var ups: Array[Dictionary] = []
			for id in ["fingers", "splash", "reaper"]:
				ups.append({"kind": "necro", "id": id})
			rewards.necro.take("fingers")
			_map.visible = false
			_reward.open(rewards, ups, "Победа: выберите награду")
		elif a == "--demo=hire":
			for n in _rcfg["unlock"]:
				rewards.take({"kind": "unit", "id": n})
			run.souls = 64
			rewards.gold = 120
			rewards.unit_ups = {"skeleton_warrior": 2, "zombie": 1}
			_screen.extra = "Золото +23"
			_map.visible = false
			_screen.rewards = rewards
			_screen.open(run)


func _ensure_run() -> void:
	var fresh := run == null
	super()
	if fresh:
		run.cfg["limit_per_win"] = 0  # the limit grows with the wins' cards (M06, PT-30)
		rewards = RunRewards.new()
		rewards.setup(_rcfg, run)


func _new_run() -> void:
	opened_now.clear()
	_reward.visible = false
	_picks.clear()
	_pick_now = ""
	_pick_at = -1
	super()


## Opens a pick on the reward screen; with nothing to offer it is settled at once.
func _open_pick(why: String, at := -1) -> void:
	_pick_now = why
	_pick_at = at
	var rng := RandomNumberGenerator.new()
	rng.seed = _battle_seed() + 17 + kingdom.turn * 13 + why.length()
	match why:
		"kit":  # PT-24 (M10): the starting armies opened between runs
			_reward.open(rewards, _kit_cards(), "Начало похода: выберите отряд")
		"spell":
			_reward.open(rewards, _spell_cards(rng), "Новое заклинание или улучшение")
		"win":  # PT-30 (#131): three cards of different kinds instead of a level
			var cards := rewards.offer_win(rng, 3, NecroSpells.ORDER)
			_dress_spells(cards)
			_reward.open(rewards, cards, "Победа: выберите награду")
		"elite":
			var elite := rewards.offer_relics(rng, 3, "elite")  # PT-33: better odds of rarity
			_reward.open(rewards, elite, "Награда элиты: реликвия")
		"pass":
			_reward.open(rewards, rewards.offer_relics(rng, 3), "Перевал: выберите реликвию")
		"crypt":
			_reward.open(rewards, rewards.offer_units(rng, 2), "Склеп: выберите новую нежить")
		"camp":
			_reward.open(
				rewards, rewards.offer_units(rng, 2), "Лагерь, набор: выберите новую нежить"
			)
	_card_t = 1.0
	if _reward.cards.is_empty():
		_reward.visible = false
		_finish_pick({})


## Spell cards with their names and numbers (the gym knows the spells' config).
func _spell_cards(rng: RandomNumberGenerator) -> Array[Dictionary]:
	var cards := rewards.offer_spells(rng, 3, NecroSpells.ORDER)
	_dress_spells(cards)
	return cards


## The spell cards among `cards` get their names and numbers; the others are left as they are.
func _dress_spells(cards: Array[Dictionary]) -> void:
	var cfg := _spell_config()
	for c in cards:
		if not c["kind"] in ["learn", "spell"]:
			continue
		var s: Dictionary = cfg["spells"][c["id"]]
		if c["kind"] == "learn":
			var info := UnitInfo.spell_card(str(c["id"]), cfg["spells"], tuning)
			c["title"] = str(s["title"])
			var slot := rewards.spells.size() + 1  # PT-33: it takes the next free slot
			c["text"] = "%s\nМана %d · клавиша %d" % [info["lines"][0], s["cost"], slot]
		else:  # PT-20: a step of the spell's tree, one of two branches or the only way on
			var branch := (
				" · одна из двух веток" if rewards.next_tier(str(c["id"])).size() > 1 else ""
			)
			c["title"] = "%s: %s" % [s["title"], rewards.title(c)]
			c["text"] = (
				"%s\nУровень %d%s"
				% [
					rewards.text(c),
					(rewards.spell_path.get(c["id"], []) as Array).size() + 2,
					branch
				]
			)


## A pick is made (or there was nothing to pick): the pass and a crypt are taken, after a win
## the next pick or the hiring screen comes.
func _finish_pick(card: Dictionary) -> void:
	var why := _pick_now
	_pick_now = ""
	var what := rewards.title(card) if not card.is_empty() else ""
	Metrics.log_event("%s pick: %s %s" % [why, card.get("kind", "-"), card.get("id", "-")])
	match why:
		"kit":
			_begin_with(str(card.get("id", "base")))
		"pass", "crypt", "camp":
			var at := _pick_at
			_pick_at = -1
			var line := "Перевал взят" + (": " + what if what != "" else "")
			if why == "pass":
				unlock("pass")
			if why == "crypt":
				line = "Склеп: в найме — " + what
				if card.is_empty():
					run.souls += int(_rcfg["crypt_empty_souls"])
					line = "Склеп пуст: +%d душ" % int(_rcfg["crypt_empty_souls"])
			elif why == "camp":  # PT-20 (#85): the new type joins at once, over the limit
				var kind := str(card.get("id", "skeleton_warrior"))
				var n := int(_rcfg["camp_recruit"]) + (0 if not card.is_empty() else 2)
				run.limit += n * run.places(kind)
				run.army[kind] = int(run.army.get(kind, 0)) + n
				line = "Набор: %s ×%d сверх лимита" % [HarvestScreen.NAMES.get(kind, kind), n]
			_take(at)
			_map.toast(line)
		_:
			_open_screen()
			_shop_t = 1.0


## PT-24 (M10): the run's start — the kits opened between runs to pick from (the base one
## alone: no pick); outside the game (gyms, bots) always the base one.
func _start_kit() -> void:
	if game and _kit_cards().size() > 1:
		_open_pick("kit")
	else:
		_begin_with("base")


func _kit_cards() -> Array[Dictionary]:
	var base: Dictionary = _unlock_cfg["base_kit"]
	var out: Array[Dictionary] = [
		{"kind": "kit", "id": "base", "title": base["title"], "text": base["text"]},
	]
	out[0]["icon"] = base["icon"]
	for id in MetaSave.list("unlocks"):
		var u: Dictionary = _unlock_cfg["unlocks"].get(id, {})
		if str(u.get("kind", "")) == "kit":
			out.append(
				{"kind": "kit", "id": id, "title": u["title"], "text": u["text"], "icon": u["icon"]}
			)
	return out


## The run starts with this kit, and the perks opened between runs take effect.
func _begin_with(kit: String) -> void:
	run.kit = kit
	var u: Dictionary = _unlock_cfg["unlocks"].get(kit, {})
	if u.has("army"):
		run.army.clear()
		for k in u["army"]:
			run.army[str(k)] = int(u["army"][k])
		for k in u.get("known", []):
			if not run.known.has(str(k)):
				run.known.append(str(k))
	Metrics.log_event("kit %s" % kit)
	if not game:
		return
	for id in MetaSave.list("unlocks"):
		var p: Dictionary = _unlock_cfg["unlocks"].get(id, {})
		rewards.gold += int(p.get("gold", 0))
		run.souls += int(p.get("souls", 0))


## PT-24 (M10), PT-26 (#106): «Тёмный дар» opened between runs — a relic comes with the first
## elite won (the region not taken yet), no pick: the start has one choice, the kit.
func _gift_due() -> bool:
	var taken := kingdom.regions.any(
		func(r: Dictionary) -> bool: return r["owned"] and r["type"] == "elite"
	)
	return game and not taken and MetaSave.list("unlocks").has("dark_gift")


func _gift_rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = _battle_seed() + 101
	return rng


## PT-24 (M10): something that opens unlocks happened — `when` as in unlocks.json. Only in the
## game: the gyms and the measuring bots never touch the player's file.
func unlock(when: String) -> void:
	if not game:
		return
	for id in _unlock_cfg["order"]:
		var u: Dictionary = _unlock_cfg["unlocks"][id]
		if str(u["when"]) == when and MetaSave.add("unlocks", id):
			opened_now.append(str(u["title"]))
			Sfx.play("level", -4.0)
			_map.toast("Открыто: «%s» — со следующего похода" % u["title"])
			Metrics.log_event("unlock %s" % id)


## Nothing else on the screen asks for the player (a cutscene, a dialog): the run gyms add theirs.
func _calm() -> bool:
	return true


func _spell_config() -> Dictionary:
	return rewards.spell_config(_spell_cfg) if rewards != null else _spell_cfg


func _unit_tiers() -> Dictionary:
	return rewards.unit_ups if rewards != null else {}


func _army_lines() -> Array[String]:
	var out: Array[String] = []
	if rewards != null and _rcfg.has("army_bonus"):
		for b in ArmyBonus.active(run.army, _rcfg["army_bonus"]):
			out.append(str(b["text"]))
	return out


## PT-20: the types' upgrades bought for gold; the unit cards show them too.
func _unit_roster() -> Dictionary:
	var r := rewards.unit_roster(_roster) if rewards != null else _roster
	if kingdom != null and rewards != null:  # PT-25 (#101): veterans when the answer is high
		kingdom.apply_veterans(r, _target)
	UnitInfo.roster = r
	return r


## Relics that act in battle; PT-34: the necromancer's own upgrades.
func _after_setup() -> void:
	if rewards == null:
		return
	var nu := rewards.necro
	tuning.lightning_damage = _bolt0.x * nu.mul("bolt", "damage")
	tuning.lightning_radius = _bolt0.y * nu.mul("bolt", "radius")
	tuning.lightning_cooldown = _bolt0.z * nu.mul("bolt", "cooldown")
	nu.bind(sim, spells)
	UnitInfo.necro_ups = nu.summary()
	if spells != null:
		spells.free = int(rewards.relic("seal")["free"]) if rewards.has("seal") else 0
		if rewards.has("rat"):
			_rat()
	if rewards.has("horn"):
		var until := float(rewards.relic("horn")["shield"])
		for i in sim.pos.size():
			if sim.side[i] == 0 and i != sim.necro_id:
				sim.shield_until[i] = until
				sim.shield_hits[i] = int(rewards.relic("horn")["hits"])
	if rewards.has("candle"):
		sim.banish_mul = float(rewards.relic("candle")["banish_mul"])
	if rewards.has("cloak"):
		sim.hp[sim.necro_id] *= float(rewards.relic("cloak")["hp_mul"])
	if rewards.has("banner") and not sim.form_effect.is_empty():  # PT-20: the formation's strength
		sim.form_effect = _stronger(sim.form_effect, float(rewards.relic("banner")["strength"]))
		sim.fear_mul = float(sim.form_effect.get("fear_mul", 1.0))
	if rewards.has("standard") and sim.undead_formation == str(_advice.get("id", "")):
		sim.form_effect = sim.form_effect.duplicate(true)
		var dealt := float(sim.form_effect.get("dealt", 1.0))
		sim.form_effect["dealt"] = dealt * float(rewards.relic("standard")["dealt"])
	if rewards.has("bell"):
		var share := float(rewards.relic("bell")["fear"])
		for i in sim.pos.size():
			if sim.side[i] == 1 and i != sim.king_id:
				sim.fear[i] = sim.k_courage[sim.kind[i]] * share
	_nailed = 0
	_nail_queue.clear()
	if rewards.has("nail"):
		sim.unit_died.connect(_on_nail_death)
	_challenge_setup()


## PT-34 «Чумная крыса»: a miasma cloud falls on the humans' ranks as the battle starts.
func _rat() -> void:
	var sum := Vector2.ZERO
	var n := 0
	for i in sim.pos.size():
		if sim.side[i] == 1:
			sum += sim.pos[i]
			n += 1
	if n > 0:
		var r := float(spells.spells["miasma"]["radius"]) * 1.3
		var left := float(rewards.relic("rat")["cloud"])
		spells.clouds.append({"at": sum / n, "r": r, "left": left, "tick": 0.0})


## The preparation row before a battle: the general's challenge (an elite), the bribe and
## «Запугать» (an ordinary battle). PT-26 (#107): the soul rituals are gone — the game was too full.
func _rituals() -> Array:
	var out: Array = []
	if rewards == null or not game:
		return out
	var dare := challenge_here()
	if not dare.is_empty():
		var text := (
			"«%s» %s · [+золото ×%s и ещё одна награда]"
			% [dare["line"], dare["rule"], UnitInfo.num(float(_challenge_cfg["gold_mul"]))]
		)
		var e := {"id": "challenge", "short": "Вызов", "title": "Вызов: " + str(dare["title"])}
		e.merge({"text": text, "price": "×2", "pc": Rich.BAD, "on": run.challenge, "ok": true})
		out.append(e)
	var deal := bribe_deal()
	if not deal.is_empty():
		var gold := int(deal["gold"])
		var title := str(_ritual_cfg["bribe"]["title"])
		var why := (
			"[+%d из гарнизона уйдут до боя] · [-тел меньше, указ короля скорее]" % [deal["heads"]]
		)
		if not bool(deal["can"]):
			why = "[-гарнизон элиты и столицы не продаётся]"
		var e := {"id": "bribe", "short": title, "title": title, "text": why}
		e.merge({"price": "%d зол" % gold, "pc": Rich.GOLD, "on": run.bribe})
		e["ok"] = run.bribe or (bool(deal["can"]) and rewards.gold >= gold)
		out.append(e)
	var fright := scare_deal()
	if not fright.is_empty():  # PT-25 (#102): free, with ghosts and banshees
		var sc: Dictionary = _ritual_cfg["scare"]
		var why := "[+%d ополченцев разбегутся до боя] · призраки и банши пугают лагерь ночью"
		why = why % int(fright["heads"])
		if str(kingdom.regions[_target]["type"]) != "battle":
			why = "[-гарнизон элиты и столицы не боится]"
		elif int(fright["heads"]) <= 0:
			why = "[-нужны призраки или банши в армии]"
		var e := {"id": "scare", "short": str(sc["title"]), "title": str(sc["title"])}
		e.merge({"text": why, "price": "даром", "pc": Rich.FEAR, "on": run.scare})
		e["ok"] = run.scare or bool(fright["can"])
		out.append(e)
	return out


## PT-25 (#102): «Запугать» — who runs off before the battle ahead: {cut, heads, can};
## {} when there is no garrison.
func scare_deal() -> Dictionary:
	if kingdom == null or _target < 0 or not kingdom.is_battle(_target):
		return {}
	var sc: Dictionary = _ritual_cfg["scare"]
	var share := 0.0
	for k in sc["per"]:
		share += float(sc["per"][k]) * int(run.army.get(k, 0))
	share = minf(share, float(sc["max"]))
	var garrison := kingdom.garrison(_target)
	var cut := {}
	var heads := 0
	for k in sc["kinds"]:
		var n := int(floor(int(garrison.get(k, 0)) * share))
		if n > 0:
			cut[k] = n
			heads += n
	var can: bool = str(kingdom.regions[_target]["type"]) == "battle" and heads > 0
	return {"cut": cut, "heads": heads, "can": can}


## PT-24 (M19): what buying off the garrison of the battle ahead costs —
## {cut: {kind: n}, heads, gold, can}; {} when there is no garrison.
func bribe_deal() -> Dictionary:
	if kingdom == null or _target < 0 or not kingdom.is_battle(_target):
		return {}
	var b: Dictionary = _ritual_cfg["bribe"]
	var garrison := kingdom.garrison(_target)
	var cut := {}
	var heads := 0
	var gold := 0
	for k in b["price"]:
		var n := int(floor(int(garrison.get(k, 0)) * float(b["share"])))
		if n > 0:
			cut[k] = n
			heads += n
			gold += n * int(b["price"][k])
	var can: bool = str(kingdom.regions[_target]["type"]) == "battle" and heads > 0
	return {"cut": cut, "heads": heads, "gold": gold, "can": can}


## PT-24: the card before a battle tells what was prepared — the challenge taken, the bribe,
## «Запугать».
func _start_card() -> Dictionary:
	var c := super()
	if rewards == null or _target < 0:
		return c
	var notes: Array = c.get("notes", [])
	if run.challenge and not challenge_here().is_empty():
		notes.append("[-Вызов принят: %s]" % challenge_here()["title"])
	if run.bribe:
		notes.append("[+Подкуплено: %d уйдут до боя]" % int(bribe_deal().get("heads", 0)))
	if run.scare:
		notes.append("[+Запуганы: %d разбегутся до боя]" % int(scare_deal().get("heads", 0)))
	var vet := kingdom.veteran(_target)
	if vet > 1.05:  # PT-31 (#142): fewer, tougher men
		notes.append("[-Ветераны: здоровье и урон людей ×%s]" % UnitInfo.num(snappedf(vet, 0.1)))
	c["notes"] = notes
	return c


## PT-24 (M18): the challenge the elite ahead's general throws down — its config with "id";
## {} when the battle ahead is not an elite with a general.
func challenge_here() -> Dictionary:
	if kingdom == null or _target < 0 or rewards == null:
		return {}
	var r: Dictionary = kingdom.regions[_target]
	if str(r["type"]) != "elite" or not r.has("general"):
		return {}
	var id := str(_challenge_cfg["by_general"].get(r["general"], ""))
	if id == "":
		return {}
	var c: Dictionary = (_challenge_cfg["challenges"][id] as Dictionary).duplicate()
	c["id"] = id
	return c


## The challenge taken for the battle ahead has this rule.
func _dared(rule: String) -> bool:
	return run.challenge and challenge_here().has(rule)


func _army() -> Dictionary:
	var a := super()
	if _bot_challenge and not challenge_here().is_empty():
		run.challenge = true
	if run.challenge and _dared("garrison") and a.has("humans"):  # «Подкрепление»
		var more := float(challenge_here()["garrison"])
		var humans: Dictionary = (a["humans"] as Dictionary).duplicate()
		for k in humans:
			if not str(k).begins_with("gen_"):
				humans[k] = int(round(int(humans[k]) * more))
		a["humans"] = humans
	if _bot_bribe and not run.bribe and rewards != null:
		var bot_deal := bribe_deal()
		if not bot_deal.is_empty() and bool(bot_deal["can"]):
			run.bribe = rewards.gold >= int(bot_deal["gold"])
	if run.bribe and a.has("humans"):
		var deal := bribe_deal()
		if not deal.is_empty() and bool(deal["can"]):
			var humans: Dictionary = (a["humans"] as Dictionary).duplicate()
			for k in deal["cut"]:
				humans[k] = maxi(0, int(humans.get(k, 0)) - int(deal["cut"][k]))
			a["humans"] = humans
	if run.scare and a.has("humans"):  # PT-25 (#102)
		var fright := scare_deal()
		if not fright.is_empty() and bool(fright["can"]):
			var humans: Dictionary = (a["humans"] as Dictionary).duplicate()
			for k in fright["cut"]:
				humans[k] = maxi(0, int(humans.get(k, 0)) - int(fright["cut"][k]))
			a["humans"] = humans
	return a


## A button of the preparation row: take it or drop it.
func _pick_ritual(id: String) -> void:
	if id == "bribe":
		_pick_bribe()
		return
	if id == "scare":
		var can := bool(scare_deal().get("can", false))
		if not run.scare and not can:
			Sfx.play("deny", -4.0)
			return
		run.scare = not run.scare
		Sfx.play("rout" if run.scare else "click", -4.0)
		Metrics.log_event("scare %s" % ("on" if run.scare else "off"))
		_restart()
		return
	if id == "challenge":
		run.challenge = not run.challenge
		Sfx.play("drum" if run.challenge else "click", -4.0)
		Metrics.log_event("challenge %s" % ("taken" if run.challenge else "dropped"))
		_restart()


func _pick_bribe() -> void:
	var deal := bribe_deal()
	if run.bribe:
		run.bribe = false
		Sfx.play("click", -6.0)
	elif not deal.is_empty() and bool(deal["can"]) and rewards.gold >= int(deal["gold"]):
		run.bribe = true
		Sfx.play("coin", -4.0)
	else:
		Sfx.play("deny", -4.0)
		return
	Metrics.log_event("bribe %s" % ("on" if run.bribe else "off"))
	_restart()


## The challenge's rule on the battle just set up (after the relics: it overrides them).
func _challenge_setup() -> void:
	if not run.challenge:
		return
	var c := challenge_here()
	if c.has("no_magic"):  # «Без колдовства»: no spells, no lightning
		spells = null
		_bar.spells = null
		_bolt_cd = 1e9
	if c.has("no_tricks"):  # «Без хитростей»: the formation gives nothing
		sim.form_effect = {}
		sim.fear_mul = 1.0
	var g := sim.general_id
	if g >= 0 and c.has("hp"):  # «Генерал в латах»
		sim.hp[g] *= float(c["hp"])
		sim.armor_buff[g] = float(c.get("armor", 0))
		sim.armor_buff_until[g] = 1e9


func _on_go() -> void:
	super()
	if run.bribe and not _replay:
		var deal := bribe_deal()
		rewards.gold = maxi(0, rewards.gold - int(deal.get("gold", 0)))
		var left := "bribe: %d left before the battle, −%d gold"
		Metrics.log_event(left % [int(deal.get("heads", 0)), int(deal.get("gold", 0))])
	if run.scare and not _replay:
		Metrics.log_event("scare: %d ran off before the battle" % int(scare_deal().get("heads", 0)))


## «Знамя легиона»: a formation's strengths grow by `k` (its weaknesses stay as they are).
func _stronger(e: Dictionary, k: float) -> Dictionary:
	var out := e.duplicate(true)
	var taken: Dictionary = out.get("taken", {})
	for role in taken:
		if float(taken[role]) < 1.0:
			taken[role] = maxf(0.05, 1.0 - (1.0 - float(taken[role])) * k)
	if out.has("charge"):
		out["charge"]["mul"] = 1.0 + (float(out["charge"]["mul"]) - 1.0) * k
	if out.has("fear_mul"):
		out["fear_mul"] = 1.0 + (float(out["fear_mul"]) - 1.0) * k
	return out


## «Гвоздь из гроба»: every N-th fallen human gets up as a skeleton (after the step, not inside it).
func _on_nail_death(id: int) -> void:
	if sim.side[id] != 1 or id == sim.king_id:
		return
	_nailed += 1
	if _nailed % int(rewards.relic("nail")["every"]) == 0:
		_nail_queue.append(id)


func _raise_nailed() -> void:
	for c in _nail_queue:
		if sim.state[c] != BattleSim.State.DEAD:
			continue
		sim.state[c] = BattleSim.State.CONSUMED
		var z := sim.spawn("skeleton_warrior", 0, sim.pos[c], c)
		sim.reassembled[z] = 1  # like «Поднятие»: up for this battle, not twice
		if spells != null:
			spells.raised.emit(z)
		Metrics.log_event("nail: a fallen %s gets up" % sim.kind_names[sim.kind[c]])
	_nail_queue.clear()


## «Ржавая корона»: every region taken weakens the capital.
func _take(id: int) -> void:
	super(id)
	if rewards != null and rewards.has("crown"):
		var c := float(rewards.relic("crown")["capital"])
		kingdom.capital_mul = maxf(0.3, kingdom.capital_mul + c)


func _lightning(at: Vector2) -> void:
	var ready := running and _bolt_cd <= 0.0 and sim.winner < 0
	super(at)
	if ready and rewards != null and rewards.has("chain"):
		_chain(at)


## «Цепная молния»: the strike jumps to the nearest humans just outside it, at reduced force.
func _chain(at: Vector2) -> void:
	var c := rewards.relic("chain")
	var r := tuning.lightning_radius
	var near: Array[int] = []
	for i in sim.pos.size():
		var d := at.distance_to(sim.pos[i])
		if sim.side[i] == 1 and sim.state[i] <= BattleSim.State.ROUT and d > r:
			if d <= float(c["range"]):
				near.append(i)
	near.sort_custom(
		func(a: int, b: int) -> bool: return at.distance_to(sim.pos[a]) < at.distance_to(sim.pos[b])
	)
	for k in mini(int(c["jumps"]), near.size()):
		sim.strike(sim.pos[near[k]], r * 0.6, tuning.lightning_damage * float(c["mul"]))


func _after_battle(winner: int) -> void:
	var dared := run.challenge
	# a bribe, a fright and a challenge last one battle
	run.bribe = false
	run.scare = false
	run.challenge = false
	if winner == 0 and rewards != null:
		_was_elite = kingdom.regions[_target]["type"] == "elite"
		rewards.award(kingdom.defenders(_target), _was_elite)
		_paid = true
		var news := "Золото +%d" % rewards.gold_gain
		for g in _goals():  # PT-15: the wagon and the goal pay on a win
			if g["done"]:
				rewards.gold += int(g["gold"])
				run.souls += int(g["souls"])
				news += (
					" · %s: +%s"
					% [
						g["text"],
						("%d золота" % g["gold"]) if g["gold"] > 0 else ("%d душ" % g["souls"])
					]
				)
				Metrics.log_event("goal done: %s" % g["text"])
		var gen := general_id()  # PT-22 (#89): the elite's general fell — his purse is ours
		if gen >= 0 and sim.state[gen] == BattleSim.State.DEAD:
			var purse := int(_kcfg["general_gold"])
			rewards.gold += purse
			news += " · генерал повержен: +%d золота" % purse
			Metrics.log_event("general fell: %s" % sim.kind_names[sim.kind[gen]])
			unlock("general")
		if _was_elite and _gift_due():  # PT-26 (#106): the dark gift — with the first elite
			var gift := rewards.offer_relics(_gift_rng(), 1)
			if not gift.is_empty():
				rewards.take(gift[0])
				news += " · Тёмный дар: %s" % rewards.title(gift[0])
				Metrics.log_event("gift: relic %s" % gift[0]["id"])
		var share := clampf(float(sim.killed[0]) / maxf(1.0, float(run.heads())), 0.0, 1.0)
		Metrics.log_event("lost %d%%, %.0f s" % [int(share * 100.0), _clock()])
		_picks.clear()
		if kingdom.regions[_target]["type"] != "capital":  # the act's last battle needs no pick
			_picks.append("win")
		if _was_elite:
			_picks.append("elite")
		if _was_elite and dared:  # PT-24 (M18): the challenge met — more gold, one more pick
			var extra := int(rewards.gold_gain * (float(_challenge_cfg["gold_mul"]) - 1.0))
			rewards.gold += extra
			rewards.gold_gain += extra
			_picks.append("win")  # PT-31 (#140): a second relic was too much — three cards instead
			news += " · вызов выполнен: ещё награда"
			Metrics.log_event("challenge won: +%d gold, one more pick" % extra)
			unlock("challenge")
		_screen.extra = news
		Metrics.log_event(
			(
				"reward: gold +%d → %d, wins %d, limit %d"
				% [rewards.gold_gain, rewards.gold, rewards.wins, run.limit]
			)
		)
	super(winner)


## The picks a win brought (a spell on its level, an elite's relic) come before the hiring screen.
func _open_screen() -> void:
	_screen.tiers = _unit_tiers()
	if _paid:
		_paid = false
		Sfx.play("coin", -4.0)
	if not _picks.is_empty() and rewards != null:
		_open_pick(_picks.pop_front())
		return
	super()


func _physics_process(delta: float) -> void:
	super(delta)
	if not _nail_queue.is_empty():
		_raise_nailed()
	if rewards != null:
		rewards.necro.step()  # PT-34 «Посох жнеца»: his dead get up after the step
	if not _reward.visible:
		return
	if _reward.taken < 0 and _autorun:
		_card_t -= delta
		if _card_t <= 0.0:
			_reward.click(_reward.card_rect(_bot_card()).get_center())
	if _reward.since_taken() >= FLARE:
		var card := _reward.cards[_reward.taken]
		rewards.take(card)
		_reward.visible = false
		_finish_pick(card)


func _codex_rewards() -> RunRewards:
	return rewards


func _bot_card() -> int:
	var cards := _reward.cards
	for i in cards.size():
		if cards[i]["kind"] == _pick_pref and not (_no_raise and cards[i]["id"] == "raise"):
			return i
	for kind in WIN_ORDER:  # PT-30: a win's cards — the army first, then magic
		for i in cards.size():
			if cards[i]["kind"] == kind and not (_no_raise and cards[i]["id"] == "raise"):
				return i
	for i in cards.size():  # --no-raise: anything but Raise (PT-22, the builds' measuring)
		if not (_no_raise and cards[i]["id"] == "raise"):
			return i
	return 0


func _bot_pick() -> int:
	if _reward.visible:  # a pick is on the screen (the pass): wait for it
		return -1
	if _seek_elite:
		for id in kingdom.regions.size():
			if kingdom.can_attack(id) and kingdom.regions[id]["type"] == "elite":
				return id
	return super()


func _unhandled_input(e: InputEvent) -> void:
	if _reward.visible:
		if e is InputEventMouseButton and e.pressed:
			var mb := e as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				_reward.click(mb.position)
		return
	super(e)


func _process(delta: float) -> void:
	super(delta)
	if _relic_bar != null:
		_relic_bar.rewards = rewards
		_relic_bar.top = 20.0 if _map.visible else 41.0
	if _map == null or kingdom == null or run == null or rewards == null:
		return
	_map.still = _reward.visible or not _calm()
	if run.kit == "" and _map.visible and not _reward.visible and _calm():
		_start_kit()  # PT-24 (M10): the starting army first
	elif rewards.spells.is_empty():  # PT-26 (#106): no pick — the run starts knowing start_spell
		var first := str(_rcfg["start_spell"])
		if _no_raise:  # the measuring bot without Raise starts with the next spell
			first = str(NecroSpells.ORDER[1])
		rewards.take({"kind": "learn", "id": first})
		Metrics.log_event("start spell: %s" % first)
	_map.army_power = UnitPower.army(run.army, rewards.unit_roster(_roster))  # PT-33 (#153)
	_map.status = (
		"Ход %d  Армия %d/%d  Мощь %d  Души %d  Золото %d  Реликвий %d  Столица: мощь %d"
		% [
			kingdom.turn + 1,
			run.size(),
			run.limit,
			_map.army_power,
			run.souls,
			rewards.gold,
			rewards.relics.size(),
			kingdom.power(kingdom.capital),
		]
	)
	rewards.gold_mul = float(kingdom.level_cfg.get("gold", 1.0))  # PT-26 (#108)
	rewards.mana_mul = float(kingdom.level_cfg.get("mana", 1.0))
	_map.status += "  " + str(kingdom.level_cfg.get("title", ""))


func _run_line() -> String:
	if rewards == null:
		return super()
	return (
		"Ход %d  Армия %d/%d  Души %d  Золото %d"
		% [kingdom.turn + 1, run.size(), run.limit, run.souls, rewards.gold]
	)
