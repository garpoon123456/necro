class_name RewardScreen
extends Control
## M06: the elite's pick — three cards (a new undead type, a relic, a spell upgrade); a click
## takes one, the chosen card flares and the others fade. The owner gives the cards and reads
## `click`; RunRewards gives titles and rule lines.
## PT-25 (#103): the cards wake up for GUARD seconds and take a click only once the button was let
## go after that — the clicks of the lightning at the battle's end never pick a card.
## PT-30 (#131): a win's cards of five kinds; each kind has its own colour — a band with its name
## over the card, a tint, a rim — and its own picture, so what a card is reads at a glance.
## PT-33: a relic's or a type's card tells its rarity — gems at the top right (one, two, three;
## a legendary's shimmer) and the word under the name.
## PT-34: «Некромант» — his own upgrade (violet; his figure and the upgrade's sign), rarity too.

const BONE := Color("#d1ba8c")
const BONE_DIM := Color("#9c8763")
const GLOW := Color("#4ff0d0")
const GOLD := Color("#e8c15a")
const CARD := Vector2(150, 132)
const GUARD := 0.9
const EDGE := Color("#1a1b26")
const KIND_C := {
	"unit": BONE,
	"relic": GOLD,
	"spell": GLOW,
	"learn": GLOW,
	"kit": BONE,
	"limit": Color("#d0583c"),
	"mana": Color("#6a8cff"),
	"gold": Color("#f2d24a"),
	"up": Color("#e0873a"),
	"necro": Color("#b07ce8"),
}
const KIND_T := {
	"unit": "Новый тип нежити",
	"relic": "Реликвия",
	"spell": "Улучшение заклинания",
	"learn": "Новое заклинание",
	"kit": "Стартовый отряд",
	"limit": "Армия",
	"mana": "Мана",
	"gold": "Золото",
	"up": "Кузня",
	"necro": "Некромант",
}

var heading := "Награда элиты"  ## the line over the cards (the pass has its own)
var rewards: RunRewards
var cards: Array[Dictionary] = []
var taken := -1
var _font: Font
var _atlas: Texture2D
var _rows: Dictionary
var _t := 0.0
var _taken_t := 0.0
var _armed := false  ## the button was up after the guard: a click now is meant for the cards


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


func open(p_rewards: RunRewards, p_cards: Array[Dictionary], p_title := "Награда элиты") -> void:
	heading = p_title
	rewards = p_rewards
	cards = p_cards
	taken = -1
	_t = 0.0
	_armed = false
	visible = true


## How long ago a card was taken (the owner waits for the flare), or -1.
func since_taken() -> float:
	return _t - _taken_t if taken >= 0 else -1.0


func card_rect(i: int) -> Rect2:
	var total := cards.size() * CARD.x + (cards.size() - 1) * 12.0
	return Rect2(Vector2(320.0 - total * 0.5 + i * (CARD.x + 12.0), 104), CARD)


func click(at: Vector2) -> int:
	if taken >= 0 or not _armed:
		return -1
	for i in cards.size():
		if card_rect(i).has_point(at):
			taken = i
			_taken_t = _t
			Sfx.play("rise")
			return i
	return -1


func _process(delta: float) -> void:
	if visible:
		_t += delta
		if _t >= GUARD and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_armed = true
		queue_redraw()


func _text_c(cx: float, y: float, s: String, size: int, c: Color) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(_font, Vector2(cx - w * 0.5, y + size), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


func _draw() -> void:
	if rewards == null:
		return
	draw_rect(Rect2(0, 0, 640, 360), Color(0.05, 0.05, 0.08, 0.72))
	_text_c(320, 78, heading, 6, GOLD)
	_text_c(320, 90, "выберите одно", 5, BONE_DIM)
	var mouse := get_local_mouse_position()
	for i in cards.size():
		_card(i, card_rect(i), card_rect(i).has_point(mouse) and taken < 0 and _armed)
	var wake := clampf(_t / GUARD, 0.0, 1.0)
	if not _armed:  # the cards are still waking up: dim, and the hint waits
		for i in cards.size():
			draw_rect(card_rect(i).grow(2), Color(0.05, 0.05, 0.08, 0.7 * (1.0 - wake) + 0.15))
	_text_c(320, 246, "ЛКМ — взять", 5, BONE_DIM if _armed else Color(BONE_DIM, 0.35))


func _card(i: int, r: Rect2, hover: bool) -> void:
	var card := cards[i]
	var kind := str(card["kind"])
	var c: Color = KIND_C[kind]
	var fade := 1.0
	if taken >= 0 and taken != i:
		fade = maxf(0.25, 1.0 - since_taken() * 2.0)
	if taken == i:  # the chosen one flares
		var f := maxf(0.0, 1.0 - since_taken() * 1.5)
		draw_rect(r.grow(2 + f * 4.0), Color(c, 0.5 * f))
	if hover:
		r = Rect2(r.position - Vector2(0, 3), r.size)
	Frame.panel(self, r, "marble", 0, fade)  # PT-26 (#109): a gift from the grave (skulls would meet)
	draw_rect(r.grow(-1), Color(c, 0.12 * fade))  # PT-30: the kind's tint, band and rim
	var band := Rect2(r.position + Vector2(2, 2), Vector2(r.size.x - 4, 13))
	draw_rect(band, Color(c, 0.85 * fade))
	draw_rect(r.grow(-1), Color(c, (1.0 if hover or taken == i else 0.6) * fade), false, 1.0)
	var cx := r.position.x + r.size.x * 0.5
	_text_c(cx, band.position.y + 4, str(KIND_T[kind]), 5, Color(EDGE, fade))
	_icon(card, Vector2(cx - 16, r.position.y + 22), fade)
	var tier := Rarity.of(card, rewards.cfg)  # PT-33: a relic's or a type's rarity — its gems
	if tier != "":
		var glow := 0.5 + 0.5 * sin(_t * 3.0) if tier == "legendary" else 0.0
		Rarity.gems(self, Vector2(r.end.x - 14.0, r.position.y + 24.0), tier, fade, glow)
		_text_c(cx, r.position.y + 71, str(Rarity.WORD[kind][tier]), 5, Color(BONE_DIM, fade))
	var name := rewards.title(card)  # PT-34: a long name («Поднятие: Мёртвые лучники») goes smaller
	var size := 6 if _font.get_string_size(name, 0, -1, 6).x <= r.size.x - 8 else 5
	_text_c(cx, r.position.y + 62, name, size, Color(c, fade))
	var y := r.position.y + 84
	for para in rewards.text(card).split("\n"):  # paragraph by paragraph: lines never overlap
		var w := r.size.x - 16
		var at := Vector2(r.position.x + 8, y)
		y += Rich.draw(self, _font, at, para, w, 5, Color(BONE, fade), HORIZONTAL_ALIGNMENT_CENTER)
		y += 3.0


## A 32×32 picture: the unit's sprite at 2×, or a pixel glyph for a relic or a spell.
func _icon(card: Dictionary, p: Vector2, a: float) -> void:
	var id := str(card["id"])
	match str(card["kind"]):
		"unit", "kit", "up":  # PT-24: a kit shows its leading type; an upgrade — its type, an anvil
			id = str(card.get("icon", id))
			var src := Rect2(0, int(_rows.get(id, 0)) * 16, 16, 16)
			draw_texture_rect_region(_atlas, Rect2(p, Vector2(32, 32)), src, Color(1, 1, 1, a))
			if card["kind"] == "up":
				Glyphs.draw(self, "anvil", p + Vector2(22, 18), 1.0, a)
		"limit":  # a file of warriors: more of them
			var src := Rect2(0, int(_rows.get("skeleton_warrior", 0)) * 16, 16, 16)
			for k in 3:
				var at := p + Vector2(-14 + k * 14, 8 - (k % 2) * 4)
				draw_texture_rect_region(_atlas, Rect2(at, Vector2(24, 24)), src, Color(1, 1, 1, a))
		"necro":  # PT-34: the necromancer, the upgrade's sign by him
			var src := Rect2(0, int(_rows.get("necromancer", 0)) * 16, 16, 16)
			draw_texture_rect_region(_atlas, Rect2(p, Vector2(32, 32)), src, Color(1, 1, 1, a))
			var g := str(rewards.necro.up(id).get("glyph", "staff"))
			Glyphs.draw(self, g, p + Vector2(22, 16), 1.0, a)
		"mana", "gold":
			Glyphs.draw(self, "mana" if card["kind"] == "mana" else "coins", p, 2.0, a)
		_:
			Glyphs.draw(self, id, p, 2.0, a)
