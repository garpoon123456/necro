class_name UnitInfo
extends RefCounted
## PT-12: what the player reads about units, spells, the lightning and relics. Card text is
## built from the data with the numbers the battle really uses (health × hp_mul, damage ×
## damage_mul, upgraded spells) and drawn as a small card on any CanvasItem.
## Texts: content/units/info.json.

const BONE := Color("#d1ba8c")
const BONE_DIM := Color("#9c8763")
const GLOW := Color("#4ff0d0")
const GOLD := Color("#e8c15a")
const EDGE := Color("#1a1b26")
const WIDTH := 210.0
## Seconds in the data are sim seconds; a card shows the player's (PT-20: `pace` sim steps a tick).
const TIME_KEYS: Array[String] = ["period", "delay", "dur", "duration", "cooldown", "tick", "time"]

static var roster: Dictionary  ## PT-20: the roster with the run's upgrades; units.json until set
static var necro_ups := ""  ## PT-34: the necromancer's own upgrades taken, a line for his card
static var _info: Dictionary
static var _roster: Dictionary
static var _font: Font


static func _load() -> void:
	if _info.is_empty():
		_info = JSON.parse_string(FileAccess.get_file_as_string("res://content/units/info.json"))
		_roster = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance/units.json"))
		_font = load("res://assets/fonts/PressStart2P.ttf")


## PT-23 (#95): a type's row in units.png with its upgrades showing («kind@1…3»).
static func sprite_row(rows: Dictionary, kind: String, tiers: Dictionary) -> int:
	var t := mini(int(tiers.get(kind, 0)), 3)
	return int(rows.get("%s@%d" % [kind, t], rows.get(kind, 0)))


static func unit_name(kind: String) -> String:
	_load()
	return str(_info["names"].get(kind, kind))


## A unit kind's card; `hp_now` ≥ 0 adds its current health (a unit on the field).
static func unit_card(kind: String, tuning: BattleTuning, hp_now := -1.0) -> Dictionary:
	_load()
	var d: Dictionary = (roster if not roster.is_empty() else _roster)["units"][kind]
	var role := str(d["role"])
	var lines: Array[String] = [str(_info["roles"].get(role, role))]
	var hp := float(d["hp"]) * tuning.hp_mul
	var health := "Здоровье %d" % int(round(hp))
	if hp_now >= 0.0:
		health = "Здоровье %d / %d" % [int(ceil(hp_now)), int(round(hp))]
	lines.append("%s   Броня %d" % [health, int(d["armor"])])
	var reach := "ближний"
	match role:
		"ranged":
			reach = "%d" % int(tuning.archer_range)
		"caster", "support":
			reach = "%d" % int(d["range"])
	var dmg := float(d["damage"]) * tuning.damage_mul
	var period := float(d["period"]) / tuning.pace
	lines.append("Урон %s раз в %s с   Дальность %s" % [_num(dmg), _num(period), reach])
	if int(d["side"]) == 1:
		lines.append(
			"Храбрость %d   за тело душ: %s" % [int(d["courage"]), _num(float(d["cost"]) * 0.25)]
		)
	elif kind != "necromancer":
		var extra := "   Жуть %s" % _num(float(d["terror"])) if float(d["terror"]) > 0.0 else ""
		if int(d.get("places", 1)) > 1:  # PT-28 (#122): a strong one takes more of the limit
			extra += "   Мест в армии: %d" % int(d["places"])
		lines.append("Цена %d душ%s" % [int(d["cost"]), extra])
	var ab: Dictionary = d.get("ability", {})
	if not ab.is_empty() and _info["abilities"].has(ab["id"]):
		var a: Dictionary = _info["abilities"][ab["id"]]
		var abp := ab.duplicate()
		abp["damage_total"] = float(ab.get("damage", 0.0)) * tuning.hp_mul  # in base-HP units
		lines.append("%s: %s" % [a["title"], _fill(str(a["text"]), abp, tuning.pace)])
	if kind == "necromancer":
		lines.append(str(_info["necromancer"]))
		if necro_ups != "":
			lines.append(necro_ups)
	var title := unit_name(kind)
	if kind != "necromancer":  # PT-33 (#153): its power, upgrades and veterans in
		title += " · мощь %d" % roundi(UnitPower.of(kind, d))
	return {"title": title, "lines": lines, "c": GLOW if int(d["side"]) == 0 else BONE}


## A spell's card from the spells config in use (upgrades included).
static func spell_card(id: String, spells: Dictionary, tuning: BattleTuning) -> Dictionary:
	_load()
	var s: Dictionary = spells[id]
	var params := s.duplicate()
	params["dps_total"] = float(s.get("dps", 0.0)) * tuning.hp_mul * tuning.pace
	params["damage_total"] = float(s.get("damage", 0.0)) * tuning.hp_mul
	params["heal_total"] = float(s.get("heal", 0.0)) * tuning.hp_mul  # PT-34: «Иссушение»
	if s.has("unit"):
		params["unit_name"] = unit_name(str(s["unit"])).to_lower()
	var cd := float(s["cooldown"]) / tuning.pace
	var lines: Array[String] = [
		_fill(str(_info["spells"][id]), params, tuning.pace),
		"Мана %d · перезарядка %s с" % [int(s["cost"]), _num(cd)],
	]
	var key := int(s.get("key", 0))  # PT-33: the slot's key; a spell not learned has none
	var title := "%d · %s" % [key, s["title"]] if key > 0 else str(s["title"])
	return {"title": title, "lines": lines, "c": GLOW}


static func lightning_card(tuning: BattleTuning) -> Dictionary:
	_load()
	var l: Dictionary = _info["lightning"]
	var params := {
		"radius": tuning.lightning_radius,
		"damage": tuning.lightning_damage * tuning.hp_mul,
		"cooldown": tuning.lightning_cooldown,
	}
	var text := _fill(str(l["text"]), params, tuning.pace)
	return {"title": str(l["title"]), "lines": [text], "c": GLOW}


static func relic_card(rewards: RunRewards, id: String) -> Dictionary:
	var r := rewards.relic(id)
	var tier := Rarity.of({"kind": "relic", "id": id}, rewards.cfg)  # PT-33: its rarity, a word
	var word := str(Rarity.WORD["relic"][tier]).capitalize()
	return {"title": str(r["title"]), "lines": ["%s. %s" % [word, r["text"]]], "c": GOLD}


static func _fill(text: String, params: Dictionary, pace := 1) -> String:
	var p := {}
	for k in params:
		if typeof(params[k]) in [TYPE_INT, TYPE_FLOAT]:
			var v := float(params[k])
			p[k] = _num(v / pace if k in TIME_KEYS else v)
		elif typeof(params[k]) == TYPE_STRING:  # PT-22: «{unit_name}» and the like
			p[k] = params[k]
	for k in ["hp", "heal", "share"]:
		if params.has(k):
			p[k + "_pct"] = "%d" % int(round(float(params[k]) * 100.0))
	return text.format(p)


## A number as a card shows it: «2», «1.5», «0.35».
static func num(v: float) -> String:
	return _num(v)


static func _num(v: float) -> String:
	if is_equal_approx(v, round(v)):
		return "%d" % int(v)
	return "%.1f" % v if is_equal_approx(v * 10.0, round(v * 10.0)) else "%.2f" % v


## Draws a card near `at`, kept on the 640×360 screen. PT-28 (#124): `up` — `at` is its bottom
## left (a tip over what it tells about); card "fit" — no wider than its text.
static func draw_card(ci: CanvasItem, at: Vector2, card: Dictionary, up := false) -> void:
	_load()
	var lines: Array = card["lines"]
	var w := WIDTH
	if card.get("fit", false):
		w = _font.get_string_size(str(card["title"]), 0, -1, 6).x
		for l in lines:
			w = maxf(w, Rich.width(_font, str(l), 5) + 1.0)
		w = minf(w, WIDTH)
	var heights: Array[float] = []
	var h := 18.0
	for l in lines:
		var lh := Rich.height(_font, str(l), w, 5)
		heights.append(lh)
		h += lh + 3.0
	var box := Rect2(at, Vector2(w + 14.0, h + 4.0))
	if up:
		box.position.y -= box.size.y
	box.position.x = clampf(box.position.x, 4.0, 636.0 - box.size.x)
	box.position.y = clampf(box.position.y, 4.0, 356.0 - box.size.y)
	var c: Color = card.get("c", BONE)
	Frame.chip(ci, box)  # PT-26 (#109)
	ci.draw_rect(box.grow(-1), Color(c, 0.6), false, 1.0)
	ci.draw_string(_font, box.position + Vector2(7, 12), str(card["title"]), 0, -1, 6, c)
	var y := box.position.y + 20.0
	for i in lines.size():
		Rich.draw(ci, _font, Vector2(box.position.x + 7, y + 5), str(lines[i]), w, 5, BONE)
		y += heights[i] + 3.0
