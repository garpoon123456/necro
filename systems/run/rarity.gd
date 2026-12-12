class_name Rarity
extends RefCounted
## After PT-32 (the user): undead types and relics are common, rare or legendary. A pick rolls the
## rarity first (rewards.json rarity: chance, an elite's own, a crypt's own) among those still on
## offer, then one of that rarity; Хорст's price goes by it. The cards, the relic row, the hire
## screen and the codex show it as gems — one, two, three (PT-33: colours were mistaken for the
## cards' kinds — the rare blue for mana, the legendary orange for the forge).
## PT-34: epic between rare and legendary (four gems for a legendary); the necromancer's upgrades.

const TIERS: Array[String] = ["common", "rare", "epic", "legendary"]
const GEM := Color("#efe3c4")
const EDGE := Color("#1a1b26")
const WORD := {
	"relic":
	{
		"common": "обычная",
		"rare": "редкая",
		"epic": "эпическая",
		"legendary": "легендарная",
	},
	"unit":
	{
		"common": "обычный",
		"rare": "редкий",
		"epic": "эпический",
		"legendary": "легендарный",
	},
	"necro":
	{
		"common": "обычное",
		"rare": "редкое",
		"epic": "эпическое",
		"legendary": "легендарное",
	},
}
const PATH := "res://data/balance/rewards.json"

static var _file := {}


## A relic's or an undead type's rarity ("" for any other card); `cfg` — the rewards config (the
## game's file when none is given).
static func of(card: Dictionary, cfg := {}) -> String:
	if cfg.is_empty():
		if _file.is_empty():
			_file = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		cfg = _file
	var id := str(card.get("id", ""))
	match str(card.get("kind", "")):
		"relic":
			return str((cfg["relics"] as Dictionary).get(id, {}).get("rarity", "common"))
		"unit":
			return str(cfg.get("rarity", {}).get("units", {}).get(id, "common"))
		"necro":
			return str(cfg["necro"]["ups"].get(id, {}).get("rarity", "common"))
	return ""


## The rarity's gems centred at `at` (1 to 4; nothing for ""): pixel diamonds, `glow` — a
## legendary one's shimmer (0…1).
static func gems(ci: CanvasItem, at: Vector2, tier: String, a := 1.0, glow := 0.0) -> void:
	var n := TIERS.find(tier) + 1
	for k in n:
		var c := (at + Vector2((k - (n - 1) * 0.5) * 7.0, 0.0)).round()
		ci.draw_rect(Rect2(c - Vector2(2, 3), Vector2(5, 7)), Color(EDGE, 0.8 * a))
		ci.draw_rect(Rect2(c - Vector2(3, 2), Vector2(7, 5)), Color(EDGE, 0.8 * a))
		ci.draw_rect(Rect2(c - Vector2(1, 2), Vector2(3, 5)), Color(GEM, a))
		ci.draw_rect(Rect2(c - Vector2(2, 1), Vector2(5, 3)), Color(GEM, a))
		ci.draw_rect(
			Rect2(c - Vector2(1, 1), Vector2(1, 1)), Color(1, 1, 1, a * (0.5 + glow * 0.5))
		)
		if glow > 0.0:
			ci.draw_rect(Rect2(c - Vector2(4, 4), Vector2(9, 9)), Color(GEM, 0.18 * glow * a))


## Which of the offered goes: a rarity by `chance` among the rarities `tiers` (one per item) has,
## then one item of it, evenly.
static func pick(rng: RandomNumberGenerator, tiers: Array, chance: Dictionary) -> int:
	var weight := {}
	var total := 0.0
	for t in TIERS:
		if tiers.has(t):
			weight[t] = maxf(0.0, float(chance.get(t, 1.0)))
			total += float(weight[t])
	if total <= 0.0:
		return rng.randi_range(0, tiers.size() - 1)
	var roll := rng.randf() * total
	var tier := ""
	for t in weight:
		tier = t
		roll -= float(weight[t])
		if roll < 0.0:
			break
	var idx: Array[int] = []
	for i in tiers.size():
		if tiers[i] == tier:
			idx.append(i)
	return idx[rng.randi_range(0, idx.size() - 1)]
