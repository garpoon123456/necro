class_name SpellBar
extends Control
## M03 HUD: mana bar and the spell slots (PT-34: six) (key, icon, cost, cooldown), plus the aiming
## circle of the armed spell under the mouse. Holds which spell is armed; casting itself is
## the owner's call (it reads `armed` on a click). Reads NecroSpells, never changes it.

const BONE := Color("#d1ba8c")
const BONE_DIM := Color("#9c8763")
const GLOW := Color("#4ff0d0")
const EDGE := Color("#1a1b26")
const SLOT := Vector2(58, 34)

var spells: NecroSpells
var armed := ""
var _font: Font


func _ready() -> void:
	_font = load("res://assets/fonts/PressStart2P.ttf")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


## Keys 1–6 (the slots, PT-33: in the order learned): arm that spell, or disarm it if it is
## already armed; false if it is not known.
func toggle(id: String) -> bool:
	if spells == null or not spells.known.has(id):
		return false
	armed = "" if armed == id else id
	return true


func disarm() -> void:
	armed = ""


func _text(p: Vector2, s: String, size: int, c: Color) -> void:
	draw_string(_font, p + Vector2(0, size), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


## PT-25: a spell's slot on the screen (the lesson points at it).
func slot_rect(i: int) -> Rect2:
	var n := NecroSpells.SLOTS
	var x0 := 320.0 - (n * (SLOT.x + 4.0) - 4.0) * 0.5
	return Rect2(x0 + i * (SLOT.x + 4.0), 352.0 - SLOT.y, SLOT.x, SLOT.y)


func _draw() -> void:
	if spells == null:
		return
	var n := NecroSpells.SLOTS
	var x0 := 320.0 - (n * (SLOT.x + 4.0) - 4.0) * 0.5
	var y0 := 352.0 - SLOT.y
	# mana bar above the slots
	var bar := Rect2(x0, y0 - 9.0, n * (SLOT.x + 4.0) - 4.0, 5.0)
	draw_rect(bar, EDGE)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * spells.mana / spells.mana_max, 5.0)), GLOW)
	_text(bar.position + Vector2(bar.size.x + 4.0, -1.0), "%d" % int(spells.mana), 5, GLOW)
	for i in n:
		var id := spells.in_slot(i)  # PT-33: the spells fill the slots in the order learned
		var r := Rect2(x0 + i * (SLOT.x + 4.0), y0, SLOT.x, SLOT.y)
		var on := r.has_point(get_local_mouse_position())
		Frame.button(self, r, armed == id and id != "", on, GLOW)
		if id == "":  # a free slot: the next spell learned goes here
			draw_rect(r.grow(-1), Color(EDGE, 0.6))
			_text(r.position + Vector2(3, 3), str(i + 1), 5, Color(BONE_DIM, 0.5))
			continue
		var s: Dictionary = spells.spells[id]
		var ok := spells.ready_to_cast(id)
		_icon(id, r.position + Vector2(SLOT.x * 0.5 - 8.0, 6.0), 1.0 if ok else 0.4)
		_text(r.position + Vector2(3, 3), str(i + 1), 5, BONE_DIM)
		var cost := "%d" % int(s["cost"])
		var cost_c := GLOW if spells.mana >= float(s["cost"]) else BONE_DIM
		_text(r.position + Vector2(SLOT.x - 4.0 - cost.length() * 5.0, 3), cost, 5, cost_c)
		_text(r.position + Vector2(4, SLOT.y - 9.0), str(s["title"]), 5, BONE if ok else BONE_DIM)
		var left := float(spells.cd[id]) / float(s["cooldown"])
		if left > 0.0:  # cooldown sweep from the top
			draw_rect(
				Rect2(r.position + Vector2.ONE, Vector2(SLOT.x - 2.0, (SLOT.y - 2.0) * left)),
				Color(EDGE, 0.7)
			)
	var mouse := get_local_mouse_position()
	for i in n:
		var slot := Rect2(x0 + i * (SLOT.x + 4.0), y0, SLOT.x, SLOT.y)
		if slot.has_point(mouse) and spells.in_slot(i) != "":  # PT-12: its numbers
			var card := UnitInfo.spell_card(spells.in_slot(i), spells.spells, spells.sim.tuning)
			UnitInfo.draw_card(self, Vector2(slot.position.x - 60.0, y0 - 80.0), card)
	if armed != "":
		var m := get_local_mouse_position()
		var rad := float(spells.spells[armed]["radius"])
		var c := Color(GLOW, 0.9) if spells.ready_to_cast(armed) else Color(BONE_DIM, 0.6)
		draw_arc(m, rad, 0.0, TAU, 32, c, 1.0)
		draw_arc(m, rad - 2.0, 0.0, TAU, 32, Color(c, 0.3), 1.0)
		_text(m + Vector2(rad + 3.0, -4.0), str(spells.spells[armed]["title"]), 5, c)


## 16×16 pixel icons, the same as on the look-dev HUD.
func _icon(id: String, p: Vector2, a: float) -> void:
	match id:
		"raise":
			draw_rect(Rect2(p + Vector2(4, 3), Vector2(8, 7)), Color(BONE, a))
			draw_rect(Rect2(p + Vector2(6, 6), Vector2(1, 1)), Color(GLOW, a))
			draw_rect(Rect2(p + Vector2(9, 6), Vector2(1, 1)), Color(GLOW, a))
			draw_rect(Rect2(p + Vector2(5, 10), Vector2(6, 2)), Color(BONE_DIM, a))
			draw_rect(Rect2(p + Vector2(2, 13), Vector2(12, 1)), Color(GLOW, a))
		"shield":
			draw_rect(Rect2(p + Vector2(3, 2), Vector2(10, 9)), Color(BONE, a))
			draw_rect(Rect2(p + Vector2(5, 11), Vector2(6, 2)), Color(BONE, a))
			draw_rect(Rect2(p + Vector2(7, 4), Vector2(2, 6)), Color(BONE_DIM, a))
		"miasma":
			draw_rect(Rect2(p + Vector2(2, 6), Vector2(12, 5)), Color(GLOW, 0.6 * a))
			draw_rect(Rect2(p + Vector2(5, 3), Vector2(6, 3)), Color(GLOW, 0.6 * a))
			draw_rect(Rect2(p + Vector2(4, 12), Vector2(1, 1)), Color(GLOW, a))
			draw_rect(Rect2(p + Vector2(9, 13), Vector2(1, 1)), Color(GLOW, a))
		"corpse_blast":  # a body bursting: bone shards and a flash
			draw_rect(Rect2(p + Vector2(3, 11), Vector2(10, 2)), Color(BONE_DIM, a))
			draw_rect(Rect2(p + Vector2(6, 6), Vector2(4, 4)), Color(GLOW, a))
			for v in [Vector2(2, 4), Vector2(13, 4), Vector2(4, 1), Vector2(11, 1), Vector2(8, 2)]:
				draw_rect(Rect2(p + v, Vector2(1, 2)), Color(BONE, a))
		"terror":  # a screaming skull
			draw_rect(Rect2(p + Vector2(4, 2), Vector2(8, 8)), Color(BONE, a))
			draw_rect(Rect2(p + Vector2(5, 5), Vector2(2, 2)), Color(EDGE, a))
			draw_rect(Rect2(p + Vector2(9, 5), Vector2(2, 2)), Color(EDGE, a))
			draw_rect(Rect2(p + Vector2(7, 9), Vector2(2, 4)), Color(EDGE, a))
			draw_rect(Rect2(p + Vector2(2, 12), Vector2(1, 1)), Color(GLOW, a))
			draw_rect(Rect2(p + Vector2(13, 12), Vector2(1, 1)), Color(GLOW, a))
		_:  # PT-34: the newer spells use the cards' glyphs
			Glyphs.draw(self, id, p, 1.0, a)
