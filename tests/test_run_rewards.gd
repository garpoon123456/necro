extends GutTest
## M06 economy: gold per battle, a win's three cards (PT-30), the elite's offer and what a pick
## changes.

const RUN_CFG := {
	"soul_yield": 0.5,
	"limit_start": 30,
	"limit_per_win": 0,
	"start_army": {"skeleton_warrior": 4},
	"known": ["skeleton_warrior", "skeleton_archer", "zombie"],
	"battles": [{"title": "a", "humans": {}}],
}
const ROSTER := {
	"units":
	{
		"skeleton_warrior": {"cost": 1},
		"skeleton_archer": {"cost": 2},
		"zombie": {"cost": 3},
		"ghost": {"cost": 6},
	}
}
const CFG := {
	"start_known": ["skeleton_warrior", "skeleton_archer"],
	"unlock": ["zombie", "ghost"],
	"relics":
	{
		"skull": {"title": "Череп", "text": "", "limit": 10},
		"ring": {"title": "Перстень", "text": "", "gold_mul": 1.5},
		"blood": {"title": "Чаша", "text": "", "regen_mul": 1.3},
		"hourglass": {"title": "Часы", "text": "", "cooldown_mul": 0.65},
	},
	"spell_tree":
	{
		"raise":
		[
			[
				{"id": "rows", "title": "Р", "text": "", "set": {"max": 12}},
				{"id": "arch", "title": "Л", "text": "", "set": {"unit": "skeleton_archer"}},
			],
			[{"id": "fast", "title": "Б", "text": "", "mul": {"cooldown": 0.5}}],
		]
	},
	"gold": {"battle": 10, "elite": 40, "per_defenders": 3},
	"win": {"limit": 8, "mana": 10, "mana_most": 20},
	"necro":
	{
		"chance": {"common": 1.0, "rare": 1.0, "epic": 1.0, "legendary": 1.0},
		"max": {"common": 2, "rare": 1, "epic": 1, "legendary": 1},
		"ups":
		{
			"fingers":
			{
				"title": "П",
				"text": "урон",
				"rarity": "common",
				"mul": {"damage": 1.5},
				"add": {"range": 30},
			},
			"well":
			{
				"title": "К",
				"text": "",
				"rarity": "rare",
				"mana": {"max": 20, "regen": 1.5},
				"spells": {"cost": 0.5},
			},
			"storm":
			{
				"title": "Б",
				"text": "",
				"rarity": "legendary",
				"bolt": {"cooldown": 0.5},
				"lives": 1
			},
		},
	},
	"unit_ups":
	{"skeleton_warrior": [{"title": "Кости", "text": "здоровье", "price": 30, "hp": 1.3}]},
}
const SPELLS := ["raise", "shield", "miasma"]
const SPELLS_JSON := "res://data/balance/spells.json"


func _rewards() -> RunRewards:
	var run := ArmyRun.new()
	run.setup(RUN_CFG, ROSTER)
	var r := RunRewards.new()
	r.setup(CFG, run)
	return r


func test_gold_per_battle() -> void:
	var r := _rewards()
	r.award(27, false)
	assert_eq(r.gold_gain, 19)  # 10 + 27 / 3
	r.award(61, true)
	assert_eq(r.gold_gain, 60)  # 40 + 61 / 3
	assert_eq(r.run.limit, 30, "a win alone grows nothing (PT-30: no levels)")
	r.take({"kind": "relic", "id": "ring"})
	r.award(30, false)
	assert_eq(r.gold_gain, 30)  # (10 + 10) × 1.5
	assert_eq(r.gold, 109)


func test_only_known_types_are_hired_and_a_pick_unlocks() -> void:
	var r := _rewards()
	r.run.souls = 50
	assert_false(r.run.buy("zombie"), "zombie is not known at the start")
	r.take({"kind": "unit", "id": "zombie"})
	assert_true(r.run.buy("zombie"))


func test_offer_skips_what_is_taken_and_fills_three() -> void:
	var r := _rewards()
	r.take({"kind": "unit", "id": "zombie"})
	r.take({"kind": "unit", "id": "ghost"})
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var cards := r.offer(rng)
	assert_eq(cards.size(), 3)
	for c in cards:
		assert_eq(c["kind"], "relic", "no types or upgrades left — relics fill in")
	r.take({"kind": "relic", "id": "skull"})
	assert_eq(r.run.limit, 40)


## PT-30 (#131): a win brings three cards of different kinds; each changes its own thing.
func test_a_win_offers_three_kinds_and_each_card_works() -> void:
	var r := _rewards()
	r.run.army["skeleton_warrior"] = 4
	r.take({"kind": "learn", "id": "raise"})
	var rng := RandomNumberGenerator.new()
	var seen := {}
	for s in 40:
		rng.seed = s
		var cards := r.offer_win(rng, 3, SPELLS)
		assert_eq(cards.size(), 3)
		var kinds := {}
		for c in cards:  # PT-34: a new spell and a step of a known one come as a pair
			var k := str(c["kind"])
			assert_false(kinds.has(k), "kinds differ")
			kinds[k] = true
			seen[k] = true
		assert_eq(kinds.has("learn"), kinds.has("spell"), "the spells' pair stays whole")
	assert_eq(seen.size(), 6, "all kinds come up: limit, mana, learn + spell, necro, up")
	r.take({"kind": "limit", "id": "limit", "n": 8})
	assert_eq(r.run.limit, 38)
	r.take({"kind": "up", "id": "skeleton_warrior"})
	assert_eq(int(r.unit_ups["skeleton_warrior"]), 1, "the upgrade is free")
	assert_eq(r.gold, 0)
	r.take({"kind": "mana", "id": "mana", "n": 10})
	r.take({"kind": "mana", "id": "mana", "n": 10})
	var base := {"mana": {"start": 20, "max": 35, "regen": 2.0}, "spells": {}}
	assert_eq(float(r.spell_config(base)["mana"]["start"]), 35.0, "start mana +20, up to max")
	for s in 20:
		rng.seed = s
		for c in r.offer_win(rng, 3, SPELLS):
			assert_ne(c["kind"], "mana", "no more mana cards past win.mana_most")
			assert_ne(c["kind"], "up", "no upgrade left for the warriors")


func test_spell_config_applies_upgrades_and_blood() -> void:
	var r := _rewards()
	var base := {
		"mana": {"start": 0, "max": 100, "regen": 3.0},
		"spells": {"raise": {"max": 8}},
	}
	r.take({"kind": "spell", "id": "raise", "opt": "rows"})
	r.take({"kind": "relic", "id": "blood"})
	r.mana_bonus = 20
	var c := r.spell_config(base)
	assert_eq(int(c["spells"]["raise"]["max"]), 12)
	assert_eq(float(c["mana"]["start"]), 20.0)
	assert_almost_eq(float(c["mana"]["regen"]), 3.9, 0.001, "«Чаша крови»: the mana fills faster")
	r.mana_mul = 1.5  # the easy level
	assert_almost_eq(float(r.spell_config(base)["mana"]["regen"]), 5.85, 0.001, "easy × the cup")
	assert_eq(int(base["spells"]["raise"]["max"]), 8, "the base config is left alone")


## PT-17 (decision #67): the start offers all spells to learn; then a known one's next step.
func test_spells_learned_then_grown() -> void:
	var r := _rewards()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var first := r.offer_spells(rng, 3, SPELLS)
	assert_eq(first.size(), 1, "PT-34: one new spell to learn")
	assert_eq(first[0]["kind"], "learn", "nothing is known at the start")
	r.take({"kind": "learn", "id": "raise"})
	assert_eq(
		r.spell_config({"mana": {"start": 0, "regen": 3.0}, "spells": {}})["known"], ["raise"]
	)
	var later := r.offer_spells(rng, 3, SPELLS)
	var kinds := {}
	for c in later:
		kinds[c["kind"] + ":" + c["id"]] = true
	assert_true(kinds.has("spell:raise"), "the known spell's upgrade is on offer")
	assert_false(kinds.has("learn:raise"), "a known spell is not learned twice")


func test_hourglass_cuts_spell_cooldowns() -> void:
	var r := _rewards()
	var base := {
		"mana": {"start": 0, "max": 100, "regen": 3.0},
		"spells": {"raise": {"max": 8, "cooldown": 20.0}},
	}
	r.take({"kind": "relic", "id": "hourglass"})
	assert_almost_eq(float(r.spell_config(base)["spells"]["raise"]["cooldown"]), 13.0, 0.001)
	assert_eq(float(base["spells"]["raise"]["cooldown"]), 20.0, "the base config is left alone")


## PT-20 (#77): a type's upgrades cost gold in turn, go into the battle's roster, are saved.
func test_unit_upgrades_cost_gold_and_change_the_roster() -> void:
	var r := _rewards()
	r.cfg = r.cfg.duplicate(true)
	r.cfg["unit_ups"] = {
		"zombie":
		[
			{"title": "a", "text": "", "price": 30, "hp": 1.5},
			{"title": "b", "text": "", "price": 50, "armor": 2, "ability": {"delay": 0.5}},
		]
	}
	var base := {"units": {"zombie": {"hp": 20.0, "armor": 1.0, "ability": {"delay": 2.0}}}}
	assert_false(r.upgrade("zombie"), "no gold, no upgrade")
	r.gold = 100
	assert_true(r.upgrade("zombie"))
	assert_true(r.upgrade("zombie"))
	assert_eq(r.gold, 20, "30 + 50 paid")
	assert_false(r.upgrade("zombie"), "none left")
	assert_true(r.up_next("zombie").is_empty())
	var u: Dictionary = r.unit_roster(base)["units"]["zombie"]
	assert_almost_eq(float(u["hp"]), 30.0, 0.01)
	assert_almost_eq(float(u["armor"]), 3.0, 0.01)
	assert_almost_eq(float(u["ability"]["delay"]), 0.5, 0.01)
	assert_almost_eq(float(base["units"]["zombie"]["hp"]), 20.0, 0.01, "the base roster stays")
	var again := _rewards()
	again.load_save(r.to_save())
	assert_eq(int(again.unit_ups["zombie"]), 2, "saved with the run")


## PT-20 (#78): a known spell's next step is offered — both branches of a choice together; a taken
## branch shuts the other and opens the next step.
func test_spell_tree_branches() -> void:
	var r := _rewards()
	r.take({"kind": "learn", "id": "raise"})
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var opts := []
	for c in r.offer_spells(rng, 3, ["raise"]):
		opts.append(c.get("opt", ""))
	opts.sort()
	assert_eq(opts, ["arch", "rows"], "both branches together")
	r.take({"kind": "spell", "id": "raise", "opt": "arch"})
	assert_eq(r.next_tier("raise").size(), 1, "the next step opens")
	r.take({"kind": "spell", "id": "raise", "opt": "fast"})
	assert_true(r.next_tier("raise").is_empty(), "fully grown")
	var c := r.spell_config(
		{"mana": {"start": 0, "regen": 3.0}, "spells": {"raise": {"cooldown": 10.0}}}
	)
	assert_eq(str(c["spells"]["raise"]["unit"]), "skeleton_archer")
	assert_almost_eq(float(c["spells"]["raise"]["cooldown"]), 5.0, 0.01)
	var again := _rewards()
	again.load_save(r.to_save())
	assert_eq(again.spell_path, r.spell_path, "saved with the run")


## PT-20 (#84): relics of a type or a spell come only once it is held, and change it; the ledger
## makes the upgrades cheaper.
func test_relics_of_types_and_spells() -> void:
	var run := ArmyRun.new()
	run.setup(RUN_CFG, ROSTER)
	var r := RunRewards.new()
	r.setup(
		JSON.parse_string(FileAccess.get_file_as_string("res://data/balance/rewards.json")), run
	)
	var rng := RandomNumberGenerator.new()
	for s in 30:
		rng.seed = s
		for c in r.offer_relics(rng, 3):
			assert_false(
				c["id"] in ["fang", "heart", "tome", "shroud", "fat"], "not held: not offered"
			)
	r.take({"kind": "unit", "id": "abomination"})
	r.take({"kind": "relic", "id": "heart"})
	var base := {"units": {"abomination": {"hp": 70.0, "armor": 2.0, "ability": {"n": 3}}}}
	assert_almost_eq(float(r.unit_roster(base)["units"]["abomination"]["hp"]), 105.0, 0.01)
	var price := int(r.up_next("skeleton_warrior")["price"])
	r.take({"kind": "relic", "id": "ledger"})
	var cheap := float(r.relic("ledger")["up_price_mul"])
	assert_eq(int(r.up_next("skeleton_warrior")["price"]), int(round(price * cheap)))
	r.take({"kind": "learn", "id": "corpse_blast"})
	r.take({"kind": "relic", "id": "fat"})
	var spells := {
		"mana": {"start": 0, "regen": 3.0},
		"spells": {"corpse_blast": {"damage": 2.0, "blast": 10.0}}
	}
	var c := r.spell_config(spells)
	assert_almost_eq(float(c["spells"]["corpse_blast"]["damage"]), 3.0, 0.01)
	assert_almost_eq(float(c["spells"]["corpse_blast"]["blast"]), 13.0, 0.01)


## PT-33: a pick rolls the rarity first — an elite's odds bring more legendaries than a pass's, and
## a pool of one rarity still offers it; a learned spell takes the next free slot.
func test_rarity_odds_and_free_slots() -> void:
	var run := ArmyRun.new()
	run.setup(RUN_CFG, ROSTER)
	var r := RunRewards.new()
	r.setup(
		JSON.parse_string(FileAccess.get_file_as_string("res://data/balance/rewards.json")), run
	)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var got := {"chance": 0, "elite": 0}
	for source in got:
		for k in 400:
			for c in r.offer_relics(rng, 1, source):
				got[source] += 1 if Rarity.of(c, r.cfg) == "legendary" else 0
	assert_gt(got["elite"], got["chance"] * 3 / 2, "an elite offers legendaries more often")
	for id in r.cfg["relics"]:
		if Rarity.of({"kind": "relic", "id": id}, r.cfg) != "legendary":
			r.relics.append(str(id))
	var left := r.offer_relics(rng, 3)
	assert_eq(left.size(), 3, "only legendaries left: they are offered")
	r.take({"kind": "learn", "id": "terror"})
	r.take({"kind": "learn", "id": "raise"})
	var c := r.spell_config(JSON.parse_string(FileAccess.get_file_as_string(SPELLS_JSON)))
	assert_eq(int(c["spells"]["terror"]["key"]), 1, "the first spell learned — slot 1")
	assert_eq(int(c["spells"]["raise"]["key"]), 2)
	assert_eq(int(c["spells"]["shield"]["key"]), 0, "not learned — no slot")


## PT-34: a spell comes as a pair — a new one or the next step of a known one; six slots, then
## only steps.
func test_spell_pair_and_six_slots() -> void:
	var r := _rewards()
	r.take({"kind": "learn", "id": "raise"})
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var pair := r.offer_spells(rng, 2, SPELLS)
	assert_eq(pair.map(func(c): return c["kind"]), ["learn", "spell"])
	for s in ["shield", "miasma", "a", "b", "c"]:
		r.take({"kind": "learn", "id": s})
	assert_eq(r.spells.size(), NecroSpells.SLOTS)
	for c in r.offer_spells(rng, 2, SPELLS + ["d"]):
		assert_eq(c["kind"], "spell", "the slots are full: only steps")


## PT-34: the necromancer's upgrades — a common one up to its most, his numbers, the mana and the
## spells, the lightning; saved with the run.
func test_necro_upgrades_change_him_and_stay_with_the_run() -> void:
	var r := _rewards()
	var rng := RandomNumberGenerator.new()
	var seen := {}
	for s in 60:
		rng.seed = s
		seen[r.necro.offer(rng)["id"]] = true
	assert_eq(seen.size(), 3, "every upgrade comes up")
	r.take({"kind": "necro", "id": "fingers"})
	r.take({"kind": "necro", "id": "fingers"})
	for s in 60:
		rng.seed = s
		assert_ne(r.necro.offer(rng).get("id", ""), "fingers", "taken to its most")
	r.take({"kind": "necro", "id": "well"})
	r.take({"kind": "necro", "id": "storm"})
	var base := {
		"units":
		{"necromancer": {"hp": 60.0, "damage": 4.0, "period": 1.2, "range": 80.0, "armor": 1.0}}
	}
	var d: Dictionary = r.unit_roster(base)["units"]["necromancer"]
	assert_almost_eq(float(d["damage"]), 9.0, 0.01, "×1.5 twice")
	assert_almost_eq(float(d["range"]), 140.0, 0.01, "+30 twice")
	assert_almost_eq(float(base["units"]["necromancer"]["damage"]), 4.0, 0.01, "the base stays")
	var c := (
		r
		. spell_config(
			{
				"mana": {"start": 0, "max": 100, "regen": 2.0},
				"spells": {"raise": {"cost": 40, "radius": 20.0, "cooldown": 10.0}},
			}
		)
	)
	assert_almost_eq(float(c["mana"]["max"]), 120.0, 0.01)
	assert_almost_eq(float(c["mana"]["regen"]), 3.0, 0.01)
	assert_almost_eq(float(c["spells"]["raise"]["cost"]), 20.0, 0.01)
	assert_almost_eq(r.necro.mul("bolt", "cooldown"), 0.5, 0.001)
	assert_eq(int(r.necro.special("lives", 0)), 1)
	var again := _rewards()
	again.load_save(JSON.parse_string(JSON.stringify(r.to_save())))
	assert_eq(again.necro.taken, r.necro.taken, "saved with the run")
