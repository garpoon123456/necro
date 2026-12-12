class_name Glyphs
extends RefCounted
## Pixel pictures of relics and spells (16×16, drawn at `zoom`) on any CanvasItem — the elite's
## cards, the relic bar and the hints use the same ones.

const BONE := Color("#d1ba8c")
const BONE_DIM := Color("#9c8763")
const GLOW := Color("#4ff0d0")
const GOLD := Color("#e8c15a")
const EDGE := Color("#1a1b26")


static func draw(ci: CanvasItem, id: String, p: Vector2, zoom: float, a: float) -> void:
	ci.draw_set_transform(p, 0.0, Vector2(zoom, zoom))
	var g := Color(GOLD, a)
	var b := Color(BONE, a)
	var t := Color(GLOW, a)
	var d := Color(EDGE, a)
	match id:
		"skull":
			ci.draw_rect(Rect2(4, 3, 8, 7), b)
			ci.draw_rect(Rect2(5, 10, 6, 2), b)
			ci.draw_rect(Rect2(5, 5, 2, 2), d)
			ci.draw_rect(Rect2(9, 5, 2, 2), d)
			ci.draw_rect(Rect2(3, 1, 10, 1), g)
		"cup":
			ci.draw_rect(Rect2(3, 3, 10, 5), g)
			ci.draw_rect(Rect2(5, 8, 6, 2), g)
			ci.draw_rect(Rect2(7, 10, 2, 3), g)
			ci.draw_rect(Rect2(5, 13, 6, 1), g)
			ci.draw_rect(Rect2(5, 4, 6, 2), t)
		"ring":
			ci.draw_arc(Vector2(8, 9), 5.0, 0.0, TAU, 16, g, 2.0)
			ci.draw_rect(Rect2(7, 2, 3, 2), t)
		"chain":
			ci.draw_polyline(
				PackedVector2Array([Vector2(3, 2), Vector2(9, 7), Vector2(6, 8), Vector2(13, 14)]),
				t,
				2.0
			)
		"horn":
			ci.draw_arc(Vector2(8, 12), 6.0, PI, TAU * 0.92, 10, b, 3.0)
			ci.draw_rect(Rect2(12, 4, 3, 3), g)
		"blood":
			ci.draw_rect(Rect2(6, 4, 4, 2), Color("#a8323a", a))
			ci.draw_rect(Rect2(5, 6, 6, 5), Color("#a8323a", a))
			ci.draw_rect(Rect2(6, 11, 4, 2), Color("#a8323a", a))
			ci.draw_rect(Rect2(7, 2, 2, 2), Color("#a8323a", a))
		"candle":
			ci.draw_rect(Rect2(6, 6, 4, 8), Color("#3a3a46", a))
			ci.draw_rect(Rect2(7, 3, 2, 3), g)
			ci.draw_rect(Rect2(7, 2, 1, 1), t)
		"cloak":
			ci.draw_colored_polygon(
				PackedVector2Array([Vector2(8, 2), Vector2(13, 14), Vector2(3, 14)]),
				Color("#4a3f5c", a)
			)
			ci.draw_rect(Rect2(7, 2, 2, 2), b)
		"nail":
			ci.draw_rect(Rect2(4, 2, 8, 2), Color("#8a8a92", a))
			ci.draw_rect(Rect2(7, 4, 2, 8), Color("#8a8a92", a))
			ci.draw_rect(Rect2(7, 12, 2, 2), Color("#5a5a62", a))
			ci.draw_rect(Rect2(9, 7, 3, 1), Color("#a8323a", a))
		"bell":
			ci.draw_colored_polygon(
				PackedVector2Array(
					[Vector2(8, 2), Vector2(12, 6), Vector2(13, 12), Vector2(3, 12), Vector2(4, 6)]
				),
				g
			)
			ci.draw_rect(Rect2(7, 12, 2, 2), b)
			ci.draw_rect(Rect2(2, 12, 12, 1), Color(GOLD.darkened(0.4), a))
		"bill":
			ci.draw_rect(Rect2(3, 3, 10, 11), b)
			ci.draw_rect(Rect2(5, 5, 6, 1), Color(BONE_DIM.darkened(0.3), a))
			ci.draw_rect(Rect2(5, 7, 6, 1), Color(BONE_DIM.darkened(0.3), a))
			ci.draw_rect(Rect2(8, 10, 4, 3), Color("#a8323a", a))
		"crown":
			ci.draw_colored_polygon(
				PackedVector2Array(
					[
						Vector2(2, 12),
						Vector2(2, 5),
						Vector2(5, 8),
						Vector2(8, 3),
						Vector2(11, 8),
						Vector2(14, 5),
						Vector2(14, 12)
					]
				),
				Color("#9a6a3a", a)
			)
			ci.draw_rect(Rect2(7, 9, 2, 2), Color("#a8323a", a))
		"hourglass":
			ci.draw_rect(Rect2(3, 2, 10, 1), b)
			ci.draw_rect(Rect2(3, 13, 10, 1), b)
			ci.draw_colored_polygon(
				PackedVector2Array([Vector2(4, 3), Vector2(12, 3), Vector2(8, 8)]), t
			)
			ci.draw_colored_polygon(
				PackedVector2Array([Vector2(8, 8), Vector2(12, 13), Vector2(4, 13)]),
				Color(GLOW, 0.4 * a)
			)
		"banner":  # a tattered standard on a pole
			ci.draw_rect(Rect2(3, 1, 1, 14), Color("#6b4a2f", a))
			ci.draw_rect(Rect2(4, 2, 9, 6), Color("#4a3f5c", a))
			ci.draw_rect(Rect2(6, 8, 2, 2), Color("#4a3f5c", a))
			ci.draw_rect(Rect2(10, 8, 2, 3), Color("#4a3f5c", a))
			ci.draw_rect(Rect2(7, 4, 2, 2), t)
		"standard":  # a black standard with a skull and a gold finial
			ci.draw_rect(Rect2(7, 1, 2, 14), Color("#6b4a2f", a))
			ci.draw_rect(Rect2(3, 3, 10, 7), Color("#1a1b26", a))
			ci.draw_rect(Rect2(6, 4, 4, 3), b)
			ci.draw_rect(Rect2(7, 1, 2, 1), g)
		"fang":
			ci.draw_colored_polygon(
				PackedVector2Array([Vector2(5, 2), Vector2(11, 2), Vector2(8, 14)]), b
			)
			ci.draw_rect(Rect2(6, 3, 4, 1), Color("#a8323a", a))
		"heart":
			ci.draw_rect(Rect2(3, 4, 4, 6), Color("#a8323a", a))
			ci.draw_rect(Rect2(9, 4, 4, 6), Color("#a8323a", a))
			ci.draw_rect(Rect2(5, 9, 6, 3), Color("#a8323a", a))
			ci.draw_rect(Rect2(7, 12, 2, 2), Color("#a8323a", a))
			ci.draw_rect(Rect2(8, 4, 1, 8), d)
			ci.draw_rect(Rect2(7, 6, 3, 1), d)
		"tome":
			ci.draw_rect(Rect2(3, 3, 10, 11), Color("#3a3a46", a))
			ci.draw_rect(Rect2(4, 4, 8, 9), Color("#5a5048", a))
			ci.draw_rect(Rect2(7, 6, 2, 3), t)
			ci.draw_rect(Rect2(6, 9, 4, 1), t)
		"shroud":
			ci.draw_colored_polygon(
				PackedVector2Array([Vector2(8, 1), Vector2(13, 14), Vector2(3, 14)]),
				Color(BONE, 0.7 * a)
			)
			ci.draw_rect(Rect2(6, 5, 1, 1), t)
			ci.draw_rect(Rect2(9, 5, 1, 1), t)
			ci.draw_rect(Rect2(7, 8, 2, 2), d)
		"fat":  # a pot of corpse fat over a flame
			ci.draw_rect(Rect2(3, 5, 10, 7), Color("#5a5048", a))
			ci.draw_rect(Rect2(4, 4, 8, 2), Color("#e0c890", a))
			ci.draw_rect(Rect2(5, 12, 2, 3), Color("#e0873a", a))
			ci.draw_rect(Rect2(9, 12, 2, 3), Color("#e0873a", a))
		"ledger":
			ci.draw_rect(Rect2(3, 2, 10, 12), Color("#6b4a2f", a))
			ci.draw_rect(Rect2(5, 4, 6, 1), g)
			ci.draw_rect(Rect2(5, 7, 6, 1), b)
			ci.draw_rect(Rect2(5, 10, 4, 1), b)
		"corpse_blast":
			ci.draw_rect(Rect2(3, 11, 10, 2), Color(BONE_DIM, a))
			ci.draw_rect(Rect2(6, 6, 4, 4), t)
			ci.draw_rect(Rect2(2, 4, 1, 2), b)
			ci.draw_rect(Rect2(13, 4, 1, 2), b)
			ci.draw_rect(Rect2(8, 1, 1, 2), b)
		"terror":
			ci.draw_rect(Rect2(4, 2, 8, 8), b)
			ci.draw_rect(Rect2(5, 5, 2, 2), d)
			ci.draw_rect(Rect2(9, 5, 2, 2), d)
			ci.draw_rect(Rect2(7, 9, 2, 4), d)
		"raise":
			ci.draw_rect(Rect2(4, 3, 8, 7), b)
			ci.draw_rect(Rect2(6, 6, 1, 1), t)
			ci.draw_rect(Rect2(9, 6, 1, 1), t)
			ci.draw_rect(Rect2(2, 13, 12, 1), t)
		"shield":
			ci.draw_rect(Rect2(3, 2, 10, 9), b)
			ci.draw_rect(Rect2(5, 11, 6, 2), b)
			ci.draw_rect(Rect2(7, 4, 2, 6), Color(BONE_DIM, a))
		"miasma":
			ci.draw_rect(Rect2(2, 6, 12, 5), Color(GLOW, 0.6 * a))
			ci.draw_rect(Rect2(5, 3, 6, 3), Color(GLOW, 0.6 * a))
			ci.draw_rect(Rect2(4, 12, 1, 1), t)
		"glue":  # PT-30: a pot of hoof glue, a bone stuck in it
			ci.draw_rect(Rect2(3, 7, 10, 7), Color("#6b4a2f", a))
			ci.draw_rect(Rect2(4, 6, 8, 2), Color("#c9a85a", a))
			ci.draw_rect(Rect2(9, 1, 2, 7), b)
			ci.draw_rect(Rect2(8, 1, 4, 1), b)
		"quiver":  # a quiver of ribs, arrows in it
			ci.draw_rect(Rect2(5, 5, 6, 10), Color("#5a5048", a))
			for k in 3:
				ci.draw_rect(Rect2(5, 7 + k * 3, 6, 1), b)
				ci.draw_rect(Rect2(6 + k * 2, 1, 1, 4), Color(BONE_DIM, a))
				ci.draw_rect(Rect2(5 + k * 2, 1, 3, 1), t)
		"flask":  # a stoppered flask of marsh gas
			ci.draw_rect(Rect2(7, 1, 2, 2), Color("#6b4a2f", a))
			ci.draw_rect(Rect2(6, 3, 4, 3), Color(BONE_DIM, a))
			ci.draw_rect(Rect2(3, 6, 10, 8), Color("#2f4a3a", a))
			ci.draw_rect(Rect2(4, 8, 8, 5), Color(GLOW, 0.7 * a))
			ci.draw_rect(Rect2(6, 9, 1, 1), Color(1, 1, 1, a))
		"mask":  # a death mask, its mouth open
			ci.draw_rect(Rect2(4, 2, 8, 11), Color("#e6e0d0", a))
			ci.draw_rect(Rect2(5, 5, 2, 2), d)
			ci.draw_rect(Rect2(9, 5, 2, 2), d)
			ci.draw_rect(Rect2(7, 9, 2, 3), d)
			ci.draw_rect(Rect2(3, 2, 10, 1), Color(BONE_DIM, a))
		"mana":  # PT-30: a win's mana card — a flask of blue light
			ci.draw_rect(Rect2(6, 1, 4, 2), Color(BONE_DIM, a))
			ci.draw_rect(Rect2(7, 3, 2, 3), Color("#8aa0c8", a))
			ci.draw_rect(Rect2(4, 6, 8, 8), Color("#2a3a78", a))
			ci.draw_rect(Rect2(5, 8, 6, 5), Color("#6a8cff", a))
			ci.draw_rect(Rect2(6, 9, 2, 2), Color("#cfe0ff", a))
		"coins":  # a win's gold card — a stack of coins
			for k in 4:
				ci.draw_rect(Rect2(3 + (k % 2), 12 - k * 3, 9, 2), Color("#f2d24a", a))
				ci.draw_rect(Rect2(3 + (k % 2), 14 - k * 3, 9, 1), Color("#a07a20", a))
			ci.draw_rect(Rect2(11, 5, 3, 3), Color("#f2d24a", a))
		"anvil":  # a win's upgrade card — the forge's anvil
			ci.draw_rect(Rect2(2, 4, 12, 3), Color("#8a8a92", a))
			ci.draw_rect(Rect2(0, 4, 3, 2), Color("#8a8a92", a))
			ci.draw_rect(Rect2(5, 7, 6, 3), Color("#5c5c66", a))
			ci.draw_rect(Rect2(3, 10, 10, 3), Color("#5c5c66", a))
			ci.draw_rect(Rect2(3, 4, 10, 1), Color("#e0873a", a))
		"rage":  # PT-34: three red claw marks over a bone
			ci.draw_rect(Rect2(2, 12, 12, 2), Color(BONE_DIM, a))
			for k in 3:
				ci.draw_line(
					Vector2(4 + k * 4, 2), Vector2(2 + k * 4, 10), Color("#d0383c", a), 2.0
				)
		"grasp":  # a bone hand out of the grave's earth
			ci.draw_rect(Rect2(1, 12, 14, 3), Color("#4a3a2c", a))
			ci.draw_rect(Rect2(5, 8, 6, 4), b)
			for k in 4:
				ci.draw_rect(Rect2(5 + k * 2 - (1 if k == 0 else 0), 3 + absi(k - 2), 1, 5), b)
			ci.draw_rect(Rect2(6, 13, 4, 1), t)
		"drain":  # a red drop drawn into a teal swirl
			ci.draw_rect(Rect2(3, 3, 3, 4), Color("#a8323a", a))
			ci.draw_rect(Rect2(4, 2, 1, 1), Color("#a8323a", a))
			ci.draw_arc(Vector2(10, 10), 3.5, 0.0, TAU * 0.8, 10, t, 1.5)
			ci.draw_line(Vector2(6, 7), Vector2(9, 9), Color("#a8323a", a), 1.0)
		"totem":  # a pole with red marks and a skull on top
			ci.draw_rect(Rect2(7, 5, 3, 10), Color("#6b4a2f", a))
			ci.draw_rect(Rect2(7, 8, 3, 1), Color("#d0383c", a))
			ci.draw_rect(Rect2(7, 11, 3, 1), Color("#d0383c", a))
			ci.draw_rect(Rect2(5, 1, 7, 5), b)
			ci.draw_rect(Rect2(6, 3, 1, 1), d)
			ci.draw_rect(Rect2(10, 3, 1, 1), d)
		"root":  # a twisted grave root
			var rc := Color("#6b4a2f", a)
			ci.draw_polyline(
				PackedVector2Array([Vector2(8, 1), Vector2(6, 5), Vector2(9, 9), Vector2(5, 14)]),
				rc,
				2.0
			)
			ci.draw_line(Vector2(8, 8), Vector2(13, 12), rc, 1.0)
			ci.draw_line(Vector2(6, 5), Vector2(2, 7), rc, 1.0)
			ci.draw_rect(Rect2(12, 12, 2, 2), b)
		"leech":  # a dried leech, its mouth red
			ci.draw_rect(Rect2(3, 7, 10, 4), Color("#3e4a2c", a))
			ci.draw_rect(Rect2(4, 6, 7, 1), Color("#56603a", a))
			ci.draw_rect(Rect2(12, 8, 2, 2), Color("#a8323a", a))
			ci.draw_rect(Rect2(2, 8, 1, 2), Color("#3e4a2c", a))
		"rat":  # a grey plague rat
			ci.draw_rect(Rect2(4, 7, 8, 5), Color("#7a7480", a))
			ci.draw_rect(Rect2(11, 6, 3, 4), Color("#7a7480", a))
			ci.draw_rect(Rect2(12, 7, 1, 1), t)
			ci.draw_rect(Rect2(13, 5, 1, 1), Color("#b89aa0", a))
			ci.draw_line(Vector2(4, 10), Vector2(1, 13), Color("#b89aa0", a), 1.0)
			ci.draw_rect(Rect2(5, 12, 1, 2), Color("#7a7480", a))
			ci.draw_rect(Rect2(10, 12, 1, 2), Color("#7a7480", a))
		"seal":  # a wax seal of the abyss
			ci.draw_circle(Vector2(8, 8), 6.0, Color("#6e1f2a", a))
			ci.draw_arc(Vector2(8, 8), 4.0, 0.0, TAU, 12, t, 1.0)
			ci.draw_rect(Rect2(7, 5, 2, 6), t)
		"bolt":  # PT-34: the necromancer's lightning
			ci.draw_polyline(
				PackedVector2Array([Vector2(10, 1), Vector2(5, 8), Vector2(9, 8), Vector2(4, 15)]),
				t,
				2.0
			)
			ci.draw_rect(Rect2(8, 7, 1, 1), Color(1, 1, 1, a))
		"staff":  # the necromancer's staff, a teal orb on it
			ci.draw_line(Vector2(4, 15), Vector2(10, 5), Color("#6b4a2f", a), 2.0)
			ci.draw_rect(Rect2(9, 1, 5, 5), b)
			ci.draw_rect(Rect2(10, 2, 3, 3), t)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
