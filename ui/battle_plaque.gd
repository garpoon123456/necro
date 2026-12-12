class_name BattlePlaque
extends RefCounted
## PT-28 (#124): the plaque at the top before a battle — the place, how many stand against how
## many, the goal; the rest (the general, the prize, the scouts, what was prepared, the army's
## bonuses) in its card while the mouse is on it. PT-33 (#153): under it the two powers as a bar.

const BONE_DIM := Color("#9c8763")
const GLOW := Color("#4ff0d0")
const GOLD := Color("#e8c15a")
const WARM := Color("#e0873a")

static var _figures: Texture2D
static var _rows: Dictionary


## Draws the plaque: `what` = [the card {title, kicker, goal_short}, [undead, humans], the lines
## of its card, the powers [undead, humans] (optional)]; returns that card {title, lines, c, at}
## while the mouse `m` is on it, else {}.
static func draw(ci: CanvasItem, font: Font, what: Array, m: Vector2) -> Dictionary:
	var c: Dictionary = what[0]
	var n: Array = what[1]
	var details: Array = what[2]
	if _figures == null:
		_figures = load("res://assets/sprites/units.png")
		var rows := FileAccess.get_file_as_string("res://assets/sprites/units.json")
		_rows = JSON.parse_string(rows)["rows"]
	var title := str(c["title"])
	var parts := [[title, 6, GOLD], ["·", 6, BONE_DIM], [16.0], ["%d" % n[0], 6, GLOW]]
	parts.append_array([["против", 5, BONE_DIM], ["%d" % n[1], 6, WARM], [-16.0]])
	var goal := str(c.get("goal_short", ""))
	if goal != "":
		parts.append_array([["·", 6, BONE_DIM], [goal, 5, GOLD]])
	var w := 10.0
	for p in parts:
		w += (absf(p[0]) if p.size() == 1 else _w(font, str(p[0]), int(p[1]))) + 5.0
	var r := Rect2(roundf(320.0 - w * 0.5), 3, roundf(w), 22)
	Frame.panel(ci, r, "stone", 0)
	var x := r.position.x + 7.0
	for p in parts:
		if p.size() == 1:  # a side's figure, the humans' facing left
			var src := Rect2(
				0, int(_rows.get("skeleton_warrior" if p[0] > 0.0 else "militia", 0)) * 16, 16, 16
			)
			var dst := Rect2(x, r.position.y + 3.0, 16, 16)
			if p[0] < 0.0:
				dst = Rect2(x, r.position.y + 3.0, -16, 16)  # flipped in place
			ci.draw_texture_rect_region(_figures, dst, src)
			x += 21.0
			continue
		var size := int(p[1])
		var at := Vector2(x, r.position.y + (14.0 if size == 6 else 13.5))
		ci.draw_string(font, at, str(p[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, size, p[2])
		x += _w(font, str(p[0]), size) + 5.0
	if what.size() > 3:
		_power_bar(
			ci, font, Rect2(r.position.x + 6.0, r.end.y + 1.0, r.size.x - 12.0, 9.0), what[3]
		)
	if not r.has_point(m) or details.is_empty():
		return {}
	var head := str(c.get("kicker", ""))
	var card := {"title": head if head != "" else title, "lines": details, "c": GOLD}
	card["at"] = Vector2(r.position.x, r.end.y + 3.0)
	return card


## The undead's share of the two powers from the left (teal), the humans' from the right (warm),
## «мощь 340 : 520» over it.
static func _power_bar(ci: CanvasItem, font: Font, r: Rect2, p: Array) -> void:
	var total := maxf(1.0, float(p[0]) + float(p[1]))
	var cut := roundf(r.size.x * float(p[0]) / total)
	ci.draw_rect(r.grow(1.0), Color("#1a1b26"))
	ci.draw_rect(Rect2(r.position, Vector2(cut, r.size.y)), Color(GLOW, 0.55))
	ci.draw_rect(
		Rect2(r.position + Vector2(cut, 0), Vector2(r.size.x - cut, r.size.y)), Color(WARM, 0.55)
	)
	var s := "мощь %d : %d" % [p[0], p[1]]
	var at := Vector2(r.get_center().x - _w(font, s, 5) * 0.5, r.position.y + 7.0)
	ci.draw_string(font, at + Vector2(1, 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, Color("#1a1b26"))
	ci.draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, Color("#f4ead2"))


static func _w(font: Font, s: String, size: int) -> float:
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
