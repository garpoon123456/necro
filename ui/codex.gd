class_name Codex
extends Control
## PT-12: the handbook (key I) — every unit, the necromancer's spells and lightning, the run's
## relics; click (or hover) one to read its card with the battle's real numbers.
## The owner sets tuning, spells (the config in use) and rewards (may be null) before open().
## PT-24 (M20): the bestiary — in the game a unit not met yet is a dark «???» (MetaSave «seen»);
## from the main menu it also shows the unlocks between runs (M10), opened or how to open them.

const BONE := Color("#d1ba8c")
const BONE_DIM := Color("#9c8763")
const GLOW := Color("#4ff0d0")
const GOLD := Color("#e8c15a")
const EDGE := Color("#1a1b26")
const UNDEAD: Array[String] = [
	"necromancer",
	"skeleton_warrior",
	"skeleton_archer",
	"zombie",
	"bone_rider",
	"bone_knight",
	"ghost",
	"ghoul",
	"banshee",
	"abomination",
	"bone_mage",
]
const HUMANS: Array[String] = [
	"militia",
	"archer",
	"crossbowman",
	"footman",
	"halberdier",
	"horseman",
	"knight",
	"priest",
	"king",
	"gen_paladin",
	"gen_inquisitor",
	"gen_captain",
	"gen_archer",
	"gen_baron",
	"gen_sister",
]
const CELL := 40.0

var tuning: BattleTuning
var spells: Dictionary  ## the spells config in use (upgrades included)
var rewards: RunRewards
var selected := {"kind": "unit", "id": "necromancer"}
var locked := false  ## PT-24: the bestiary — units not in `seen` are «???»
var seen: Array[String] = []
var unlocks: Dictionary  ## unlocks.json, from the menu; {} — no unlocks row
var opened: Array[String] = []
var _font: Font
var _atlas: Texture2D
var _rows: Dictionary


func _ready() -> void:
	_font = load("res://assets/fonts/PressStart2P.ttf")
	_atlas = load("res://assets/sprites/units.png")
	var meta: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://assets/sprites/units.json")
	)
	_rows = meta["rows"]
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


## Every entry with its spot: {kind, id, rect}.
func _entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in UNDEAD.size():
		out.append({"kind": "unit", "id": UNDEAD[i], "rect": _cell(i, 0)})
	for i in HUMANS.size():
		out.append({"kind": "unit", "id": HUMANS[i], "rect": _cell(i, 1)})
	out.append({"kind": "lightning", "id": "lightning", "rect": _cell(0, 2)})
	for i in NecroSpells.ORDER.size():
		out.append({"kind": "spell", "id": NecroSpells.ORDER[i], "rect": _cell(i + 1, 2)})
	if rewards != null:
		for i in rewards.relics.size():
			out.append(
				{"kind": "relic", "id": rewards.relics[i], "rect": _cell(i % 13, 3 + i / 13)}
			)
	elif not unlocks.is_empty():
		var order: Array = unlocks["order"]
		for i in order.size():
			out.append({"kind": "unlock", "id": str(order[i]), "rect": _cell(i, 3)})
	return out


func _hidden(e: Dictionary) -> bool:
	var id := str(e["id"])
	return locked and e["kind"] == "unit" and id != "necromancer" and not seen.has(id)


func _cell(col: int, row: int) -> Rect2:
	return Rect2(Vector2(24 + col * (CELL + 4), 60 + row * (CELL + 22)), Vector2(CELL, CELL))


## A click picks the entry under it; true if one was hit.
func click(at: Vector2) -> bool:
	for e in _entries():
		if (e["rect"] as Rect2).has_point(at):
			selected = {"kind": e["kind"], "id": e["id"]}
			Sfx.play("click", -6.0)
			return true
	return false


func _card(e: Dictionary) -> Dictionary:
	if _hidden(e):
		return {
			"title": "???", "lines": ["Ещё не встречен. Встретьте его в бою — и запись откроется."]
		}
	match e["kind"]:
		"unlock":
			var u: Dictionary = unlocks["unlocks"][e["id"]]
			var open := opened.has(str(e["id"]))
			var how := "[+Открыто]" if open else "Как открыть: %s" % u["how"]
			var kind := "Стартовый отряд" if u["kind"] == "kit" else "Дар для новых походов"
			return {
				"title": u["title"],
				"lines": [kind, str(u["text"]), how],
				"c": GOLD if open else BONE_DIM
			}
		"unit":
			return UnitInfo.unit_card(str(e["id"]), tuning)
		"spell":
			return UnitInfo.spell_card(str(e["id"]), spells, tuning)
		"relic":
			return UnitInfo.relic_card(rewards, str(e["id"]))
	return UnitInfo.lightning_card(tuning)


func _draw() -> void:
	if tuning == null:
		return
	draw_rect(Rect2(0, 0, 640, 360), Color(0.06, 0.06, 0.09, 0.92))
	Frame.panel(self, Rect2(12, 8, 616, 344), "parchment", 1)  # PT-26 (#109): an old book
	var head := "Справочник"
	if locked:
		var n := 0
		for u in UNDEAD + HUMANS:
			n += 1 if seen.has(u) or u == "necromancer" else 0
		head = "Бестиарий · открыто %d из %d" % [n, UNDEAD.size() + HUMANS.size()]
	_text(Vector2(24, 20), head, 6, GOLD)
	_text(Vector2(24, 32), "клик или наведение — подробности · I или Esc — закрыть", 5, BONE_DIM)
	var rows := ["Нежить", "Люди", "Некромант", "Реликвии"]
	if rewards == null and not unlocks.is_empty():
		rows[3] = "Открытия между походами · %d из %d" % [opened.size(), unlocks["order"].size()]
	for r in rows.size():
		if r == 3 and (rewards == null or rewards.relics.is_empty()) and unlocks.is_empty():
			continue
		_text(Vector2(24, 50 + r * (CELL + 22)), rows[r], 5, BONE_DIM)
	var mouse := get_local_mouse_position()
	var shown := selected
	for e in _entries():
		var r: Rect2 = e["rect"]
		var on := r.has_point(mouse)
		if on:
			shown = {"kind": e["kind"], "id": e["id"]}
		var pick: bool = e["id"] == selected["id"] and e["kind"] == selected["kind"]
		Frame.button(self, r, pick, on, GOLD)
		var c := r.position + Vector2(4, 4)
		match e["kind"]:
			"unit":
				var src := Rect2(0, int(_rows.get(e["id"], 0)) * 16, 16, 16)
				var tint := Color(0, 0, 0, 0.85) if _hidden(e) else Color.WHITE  # a silhouette
				draw_texture_rect_region(_atlas, Rect2(c, Vector2(32, 32)), src, tint)
				if _hidden(e):
					_text(c + Vector2(12, 11), "?", 8, BONE_DIM)
			"unlock":
				_unlock_icon(e, c)
			"lightning":
				var path := PackedVector2Array(
					[
						c + Vector2(18, 2),
						c + Vector2(10, 14),
						c + Vector2(18, 16),
						c + Vector2(8, 30)
					]
				)
				draw_polyline(path, GLOW, 2.0)
			_:
				Glyphs.draw(self, str(e["id"]), c, 2.0, 1.0)
	for e in _entries():  # PT-33: the rarity's gems over the cells' bottom edge
		var tier := _rarity(e)
		if tier != "":
			Rarity.gems(self, (e["rect"] as Rect2).end - Vector2(CELL * 0.5, 1.0), tier)
	UnitInfo.draw_card(self, Vector2(310, 184), _card(shown))  # PT-24: clear of the rows


## PT-33: an undead type's or a relic's rarity ("" for the rest and for one not met yet).
func _rarity(e: Dictionary) -> String:
	if _hidden(e) or not (e["kind"] == "relic" or e["id"] in UNDEAD):
		return ""
	return Rarity.of(e, rewards.cfg if rewards != null else {})


## An unlock's picture: a kit's leading type or a perk's glyph; dim until it is opened.
func _unlock_icon(e: Dictionary, c: Vector2) -> void:
	var u: Dictionary = unlocks["unlocks"][e["id"]]
	var a := 1.0 if opened.has(str(e["id"])) else 0.3
	if u.has("icon"):
		var src := Rect2(0, int(_rows.get(u["icon"], 0)) * 16, 16, 16)
		draw_texture_rect_region(_atlas, Rect2(c, Vector2(32, 32)), src, Color(1, 1, 1, a))
	else:
		Glyphs.draw(self, str(u.get("glyph", "skull")), c, 2.0, a)


func _text(p: Vector2, s: String, size: int, c: Color) -> void:
	draw_string(_font, p + Vector2(0, size), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
