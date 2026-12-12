class_name Focus
## PT-25 (#103): the lessons show what to do (the user: «нужно добавить подсветку того что нужно
## от игрока») — a pulsing light frame around the thing or a ring on the field, a bouncing arrow
## at it, and the key to press as a key cap.

const LIGHT := Color("#fff3c4")
const PANEL := Color("#2b2d3c")
const EDGE := Color("#1a1b26")


static func _pulse(t: float) -> float:
	return 0.5 + 0.5 * sin(t * 6.0)


## Frames around the rects; the arrow points at the first.
static func frames(ci: CanvasItem, rects: Array, t: float) -> void:
	var p := _pulse(t)
	for r in rects:
		var g := (r as Rect2).grow(2.0 + p * 2.0)
		ci.draw_rect(g.grow(1.0), Color(EDGE, 0.6), false, 1.0)
		ci.draw_rect(g, Color(LIGHT, 0.55 + 0.45 * p), false, 1.0)
	if not rects.is_empty():
		var first: Rect2 = rects[0]
		if first.position.y > 26.0:
			arrow(ci, Vector2(first.get_center().x, first.position.y - 5.0), t, true)
		else:
			arrow(ci, Vector2(first.get_center().x, first.end.y + 5.0), t, false)


## A ring on the field (or the map) with the arrow over it.
static func ring(ci: CanvasItem, at: Vector2, r: float, t: float) -> void:
	var p := _pulse(t)
	ci.draw_arc(at, r + 1.0 + p * 3.0, 0.0, TAU, 36, Color(EDGE, 0.6), 1.0)
	ci.draw_arc(at, r + p * 3.0, 0.0, TAU, 36, Color(LIGHT, 0.6 + 0.4 * p), 1.0)
	arrow(ci, at - Vector2(0, r + 4.0), t, true)


## A bouncing arrow whose tip is at `tip`; `down` — it points down at the thing under it.
static func arrow(ci: CanvasItem, tip: Vector2, t: float, down: bool) -> void:
	var s := 1.0 if down else -1.0
	var b := (tip - Vector2(0, s * (2.0 + 3.0 * absf(sin(t * 5.0))))).round()
	var head := PackedVector2Array([b, b + Vector2(-5, -6 * s), b + Vector2(5, -6 * s)])
	var outline := PackedVector2Array(
		[b + Vector2(0, s), b + Vector2(-7, -7 * s), b + Vector2(7, -7 * s)]
	)
	ci.draw_colored_polygon(outline, EDGE)
	ci.draw_colored_polygon(head, LIGHT)
	var stem := Rect2(b + Vector2(-2, -11 * s), Vector2(4, 5 * s)).abs()
	ci.draw_rect(stem.grow(1.0), EDGE)
	ci.draw_rect(stem, LIGHT)


## «Нажмите [key]» centred at `at` (its top).
static func keycap(ci: CanvasItem, font: Font, at: Vector2, key: String, t: float) -> void:
	var lead := "Нажмите"
	var lw := font.get_string_size(lead, HORIZONTAL_ALIGNMENT_LEFT, -1, 5).x
	var kw := font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 6).x + 10.0
	var w := lw + 6.0 + kw
	var x := at.x - w * 0.5
	var box := Rect2(x - 4.0, at.y, w + 8.0, 16.0)
	ci.draw_rect(box, EDGE)
	ci.draw_rect(box.grow(-1.0), PANEL)
	ci.draw_string(font, Vector2(x, at.y + 10.0), lead, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, LIGHT)
	var p := _pulse(t)
	var cap := Rect2(x + lw + 6.0, at.y + 2.0 - p, kw, 12.0)
	ci.draw_rect(Rect2(cap.position + Vector2(0, 2), cap.size), EDGE)
	ci.draw_rect(cap, Color(LIGHT, 0.8 + 0.2 * p))
	ci.draw_string(font, cap.position + Vector2(5, 9), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 6, PANEL)
