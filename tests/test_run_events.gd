extends GutTest
## M07: event effects change the run exactly as written on the button.

const RUN_CFG := {
	"soul_yield": 0.5,
	"limit_start": 30,
	"limit_per_win": 0,
	"start_army": {"skeleton_warrior": 20},
	"known": ["skeleton_warrior"],
	"battles": [{"title": "a", "humans": {}}],
}
const ROSTER := {"units": {"skeleton_warrior": {"cost": 1}, "zombie": {"cost": 3}}}
const REWARDS := {
	"start_known": ["skeleton_warrior"],
	"unlock": ["zombie"],
	"relics":
	{
		"ring": {"title": "Перстень", "text": "", "gold_mul": 1.5},
		"bill": {"title": "Вексель", "text": "", "price_mul": 0.65},
	},
	"spell_tree": {},
	"gold": {"battle": 10, "elite": 40, "per_defenders": 3},
	"level": {"wins": 2, "limit": 10, "mana": 10},
}


func _events() -> RunEvents:
	var run := ArmyRun.new()
	run.setup(RUN_CFG, ROSTER)
	var rewards := RunRewards.new()
	rewards.setup(REWARDS, run)
	var e := RunEvents.new()
	e.setup({"events": [], "shop": {}}, run, rewards, Kingdom.new())
	return e


func test_gold_souls_units_and_the_limit() -> void:
	var e := _events()
	var rng := RandomNumberGenerator.new()
	e.rewards.gold = 25
	assert_false(e.can({"need": {"gold": 30}}), "30 gold is needed, 25 is there")
	assert_true(e.can({"need": {"units": {"skeleton_warrior": 5}}}))
	e.apply({"gold": -10, "souls": 12, "add": {"skeleton_warrior": 15}}, rng)
	assert_eq(e.rewards.gold, 15)
	assert_eq(e.run.souls, 12)
	assert_eq(int(e.run.army["skeleton_warrior"]), 30, "only up to the limit of 30")
	e.apply({"lose": {"skeleton_warrior": 8}, "capital": 0.1}, rng)
	assert_eq(int(e.run.army["skeleton_warrior"]), 22)
	e.apply({"join": {"skeleton_warrior": 6}}, rng)
	assert_eq(int(e.run.army["skeleton_warrior"]), 28)
	assert_eq(e.run.limit, 36, "newcomers bring their own room")
	assert_almost_eq(e.kingdom.capital_mul, 1.1, 0.0001)


func test_random_rewards_and_chance() -> void:
	var e := _events()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	e.apply({"unlock": "random"}, rng)
	assert_true(e.run.known.has("zombie"))
	var said := e.apply({"unlock": "random"}, rng)
	assert_eq(said, "+15 душ", "nothing left to unlock — souls instead")
	e.apply(
		{"chance": {"p": 1.0, "win": {"gold": 7}, "lose": {}, "win_text": "w", "lose_text": "l"}},
		rng
	)
	assert_eq(e.rewards.gold, 7)


func test_horsts_bill_cuts_prices() -> void:
	var e := _events()
	e.cfg = {
		"events": [],
		"shop": {"relics": 1, "relic_price": 100, "souls": {"price": 30, "souls": 12}},
	}
	var rng := RandomNumberGenerator.new()
	var full := e.shop_goods(rng)
	e.rewards.take({"kind": "relic", "id": "bill"})
	var cheap := e.shop_goods(rng)
	assert_eq(int(full[0]["price"]), 100, "a relic at full price")
	assert_eq(int(cheap[0]["price"]), 65)
	assert_eq(int(cheap[1]["price"]), 20, "30 × 0.65 → 19.5, rounded")
	for g in full:
		assert_ne(g["kind"], "unit", "new undead come from crypts, not the shop (#68)")


## PT-22 (#88): an event's upgrade is a known type's next one, free; nothing left — gold instead.
func test_an_event_upgrade_is_free() -> void:
	var e := _events()
	e.rewards.cfg = e.rewards.cfg.duplicate(true)
	e.rewards.cfg["unit_ups"] = {
		"skeleton_warrior": [{"title": "Кости", "text": "", "price": 30, "hp": 1.3}]
	}
	e.rewards.gold = 0
	var rng := RandomNumberGenerator.new()
	var said := e.apply({"upgrade": "random"}, rng)
	assert_eq(int(e.rewards.unit_ups.get("skeleton_warrior", 0)), 1, "upgraded")
	assert_eq(e.rewards.gold, 0, "for free")
	assert_true(said.contains("Кости"))
	e.apply({"upgrade": "random"}, rng)
	assert_eq(e.rewards.gold, 30, "nothing left to upgrade: gold")
