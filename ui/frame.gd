class_name Frame
extends RefCounted
## PT-26 (#109): the game's frames — «кость и камень» (the user: the interface was monotonous
## and dull). A panel is a fill of its place's material, a bevel and a rim of bone with knuckles;
## ornate ones get skulls in the corners (1) and candles on the top corners (2). Each screen has
## its accent: the battle — stone, the map — parchment, the shop — wood, crypts and the hiring —
## grave marble. The fills are 64×64 tiles made once from a fixed seed; the rest is a few rects.

const EDGE := Color("#1a1b26")
const BONE := Color("#d1ba8c")
const BONE_MID := Color("#a8926a")
const BONE_DARK := Color("#5e5040")
const SHADOW := Color(0.0, 0.0, 0.0, 0.35)
const TILE := 64
const FILLS := {
	"stone": [Color("#2b2d3c"), Color("#22242f"), Color("#353849")],
	"parchment": [Color("#3d3426"), Color("#30291e"), Color("#4b4130")],
	"wood": [Color("#3a2b1f"), Color("#291e15"), Color("#4a3829")],
	"marble": [Color("#30323d"), Color("#24252e"), Color("#474a58")],
}
const SKULL: Array[String] = [
	"..xxxxx..",
	".xxxxxxx.",
	"xxxxxxxxx",
	"xx..x..xx",
	"xx..x..xx",
	"xxxx.xxxx",
	".xx.x.xx.",
	"..x.x.x..",
]

static var _tiles := {}  ## style → ImageTexture
static var _skull: ImageTexture


## A panel of `style` (stone | parchment | wood | marble); `ornate` 1 — skulls in the corners,
## 2 — and candles on the top ones; `a` — the whole panel's opacity (a fade).
static func panel(ci: CanvasItem, r: Rect2, style := "stone", ornate := 0, a := 1.0) -> void:
	ci.draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(SHADOW, SHADOW.a * a))
	ci.draw_rect(r.grow(1), Color(EDGE, a))
	fill(ci, r, style, a)
	rim(ci, r, Color(BONE_MID, a))
	if ornate >= 1:
		for k in 4:
			var at := Vector2(
				r.position.x if k % 2 == 0 else r.end.x, r.position.y if k < 2 else r.end.y
			)
			skull(ci, at, a)
	if ornate >= 2:
		candle(ci, r.position + Vector2(10, 0), a)
		candle(ci, Vector2(r.end.x - 10, r.position.y), a)


## A small panel (a chip of the HUD, a tooltip): the fill and a thin bone rim, no ornaments.
static func chip(ci: CanvasItem, r: Rect2, style := "stone", a := 1.0) -> void:
	ci.draw_rect(r.grow(1), Color(EDGE, a))
	fill(ci, r, style, a)
	ci.draw_rect(r, Color(BONE_DARK, a), false, 1.0)


## A button: the fill a shade lighter, its rim — `accent` when on, bone when hovered, dark else.
static func button(
	ci: CanvasItem, r: Rect2, on: bool, hover: bool, accent: Color, style := "stone", a := 1.0
) -> void:
	ci.draw_rect(r.grow(1), Color(EDGE, a))
	fill(ci, r, style, a)
	ci.draw_rect(r, Color(1, 1, 1, (0.08 if hover or on else 0.03) * a))
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color(1, 1, 1, 0.08 * a))
	ci.draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), Color(0, 0, 0, 0.3 * a))
	var c := accent if on else (BONE_MID if hover else BONE_DARK)
	ci.draw_rect(r, Color(c, a), false, 1.0)
	if on:  # the chosen one: a second, inner line of its colour
		ci.draw_rect(r.grow(-2), Color(accent, 0.35 * a), false, 1.0)


## The material, tiled from the rect's corner.
static func fill(ci: CanvasItem, r: Rect2, style := "stone", a := 1.0) -> void:
	var tex := _tile(style)
	var mod := Color(1, 1, 1, a)
	var y := 0.0
	while y < r.size.y:
		var h := minf(TILE, r.size.y - y)
		var x := 0.0
		while x < r.size.x:
			var w := minf(TILE, r.size.x - x)
			var dst := Rect2(r.position + Vector2(x, y), Vector2(w, h))
			ci.draw_texture_rect_region(tex, dst, Rect2(0, 0, w, h), mod)
			x += TILE
		y += TILE


## A bevel and a rim of bone: a lit top and left, a dark bottom and right, knuckles every 12 px.
static func rim(ci: CanvasItem, r: Rect2, c: Color) -> void:
	var a := c.a
	ci.draw_rect(
		Rect2(r.position + Vector2(1, 1), Vector2(r.size.x - 2, 1)), Color(1, 1, 1, 0.07 * a)
	)
	ci.draw_rect(
		Rect2(r.position + Vector2(1, 1), Vector2(1, r.size.y - 2)), Color(1, 1, 1, 0.05 * a)
	)
	ci.draw_rect(Rect2(r.position.x + 1, r.end.y - 2, r.size.x - 2, 1), Color(0, 0, 0, 0.25 * a))
	ci.draw_rect(r, c, false, 1.0)
	var knuckle := Color(BONE, a)
	var x := r.position.x + 8.0
	while x < r.end.x - 8.0:
		ci.draw_rect(Rect2(x, r.position.y - 1, 2, 3), knuckle)
		ci.draw_rect(Rect2(x, r.end.y - 2, 2, 3), Color(BONE_MID, a))
		x += 12.0
	var y := r.position.y + 8.0
	while y < r.end.y - 8.0:
		ci.draw_rect(Rect2(r.position.x - 1, y, 3, 2), knuckle)
		ci.draw_rect(Rect2(r.end.x - 2, y, 3, 2), Color(BONE_MID, a))
		y += 12.0


## A skull of bone centred on `at` (a panel's corner).
static func skull(ci: CanvasItem, at: Vector2, a := 1.0) -> void:
	if _skull == null:
		var img := Image.create(9, 8, false, Image.FORMAT_RGBA8)
		for y in SKULL.size():
			for x in SKULL[y].length():
				if SKULL[y][x] == "x":
					img.set_pixel(x, y, BONE if x < 6 and y < 6 else BONE_MID)
				elif y in [3, 4] and x in [2, 3, 5, 6]:
					img.set_pixel(x, y, EDGE)  # the eyes
		_skull = ImageTexture.create_from_image(img)
	var p := (at - Vector2(4, 4)).round()
	ci.draw_rect(Rect2(p + Vector2(-1, -1), Vector2(11, 10)), Color(EDGE, 0.8 * a))
	ci.draw_texture(_skull, p, Color(1, 1, 1, a))


## A candle standing on `at` (a panel's top edge): wax, a wick, a flickering flame and its glow.
static func candle(ci: CanvasItem, at: Vector2, a := 1.0) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var p := at.round()
	var flick := 0.5 + 0.5 * sin(t * 9.0 + p.x) * sin(t * 5.3 + p.x * 0.7)
	ci.draw_circle(p + Vector2(0, -10), 5.0 + flick, Color(1.0, 0.75, 0.35, 0.10 * a))
	ci.draw_rect(Rect2(p + Vector2(-3, -1), Vector2(6, 2)), Color(BONE_DARK, a))
	ci.draw_rect(Rect2(p + Vector2(-2, -7), Vector2(4, 6)), Color("#e6dcc0", a))
	ci.draw_rect(Rect2(p + Vector2(1, -7), Vector2(1, 6)), Color(BONE_MID, a))
	ci.draw_rect(Rect2(p + Vector2(-1, -5), Vector2(1, 3)), Color(BONE_MID, a))  # a drip
	ci.draw_rect(Rect2(p + Vector2(0, -8), Vector2(1, 1)), Color(EDGE, a))
	var tall := 3.0 + roundf(flick)
	ci.draw_rect(Rect2(p + Vector2(-1, -8 - tall), Vector2(2, tall)), Color("#f0b060", a))
	ci.draw_rect(Rect2(p + Vector2(0, -9 - tall), Vector2(1, tall)), Color("#ffe9a8", a))


## The 64×64 tile of a material, made once.
static func _tile(style: String) -> ImageTexture:
	if _tiles.has(style):
		return _tiles[style]
	var cs: Array = FILLS.get(style, FILLS["stone"])
	var img := Image.create(TILE, TILE, false, Image.FORMAT_RGBA8)
	img.fill(cs[0])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(style)
	match style:
		"parchment":
			_parchment(img, rng, cs)
		"wood":
			_wood(img, rng, cs)
		"marble":
			_marble(img, rng, cs)
		_:
			_stone(img, rng, cs)
	_tiles[style] = ImageTexture.create_from_image(img)
	return _tiles[style]


## Bricks of dark stone: rows of 8 px, joints offset, each block its own shade, grit and a crack.
static func _stone(img: Image, rng: RandomNumberGenerator, cs: Array) -> void:
	img.fill((cs[1] as Color).darkened(0.15))  # the mortar
	for row in TILE / 8:
		var off := 0 if row % 2 == 0 else 10
		var x := -off
		while x < TILE:
			var w := rng.randi_range(14, 22)
			var shade: Color = (cs[0] as Color).lerp(cs[2], rng.randf_range(0.0, 0.35))
			for yy in 7:
				for xx in w - 1:
					var px := posmod(x + xx, TILE)
					var c := shade
					var n := rng.randf()
					if n < 0.07:
						c = c.lerp(cs[1], 0.6)
					elif n < 0.12:
						c = c.lerp(cs[2], 0.5)
					img.set_pixel(px, row * 8 + yy, c)
			x += w
	for k in 3:  # cracks
		var p := Vector2i(rng.randi_range(0, TILE - 1), rng.randi_range(0, TILE - 1))
		for s in rng.randi_range(4, 9):
			img.set_pixel(posmod(p.x, TILE), posmod(p.y, TILE), cs[1])
			p += Vector2i(rng.randi_range(0, 1), 1 if rng.randf() < 0.6 else 0)


## Old dark parchment: soft blotches, short fibres, foxing spots.
static func _parchment(img: Image, rng: RandomNumberGenerator, cs: Array) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.09
	for y in TILE:
		for x in TILE:
			var v := _wrap_noise(noise, x, y)
			var c: Color = (cs[0] as Color).lerp(cs[2] if v > 0.0 else cs[1], absf(v) * 1.3)
			img.set_pixel(x, y, c)
	for k in 70:  # fibres
		var p := Vector2i(rng.randi_range(0, TILE - 1), rng.randi_range(0, TILE - 1))
		for s in rng.randi_range(2, 5):
			var at := Vector2i(posmod(p.x + s, TILE), p.y)
			img.set_pixel(at.x, at.y, img.get_pixelv(at).lerp(cs[2], 0.5))
	for k in 6:  # foxing
		var p := Vector2i(rng.randi_range(0, TILE - 1), rng.randi_range(0, TILE - 1))
		img.set_pixelv(p, (cs[1] as Color).darkened(0.2))


## Dark planks across: wavy grain, a seam between planks (no nails: they read as dots in the text).
static func _wood(img: Image, rng: RandomNumberGenerator, cs: Array) -> void:
	for plank in TILE / 16:
		var shade: Color = (cs[0] as Color).lerp(cs[2], rng.randf_range(0.0, 0.3))
		var phase := rng.randf_range(0.0, TAU)
		for y in 16:
			for x in TILE:
				var g := sin(x * 0.19 + phase + y * 0.8) + sin(x * 0.07 + y * 0.35 + phase * 2.0)
				var c := shade.lerp(cs[1], 0.45) if g > 1.3 else shade
				if g < -1.5:
					c = shade.lerp(cs[2], 0.4)
				img.set_pixel(x, plank * 16 + y, c)
		for x in TILE:
			img.set_pixel(x, plank * 16 + 15, (cs[1] as Color).darkened(0.35))


## Grave marble: cold mottling and thin veins that wander across.
static func _marble(img: Image, rng: RandomNumberGenerator, cs: Array) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.06
	for y in TILE:
		for x in TILE:
			var v := _wrap_noise(noise, x, y)
			img.set_pixel(x, y, (cs[0] as Color).lerp(cs[1], clampf(-v, 0.0, 1.0) * 0.8))
	for k in 4:  # veins
		var p := Vector2(rng.randi_range(0, TILE - 1), rng.randi_range(0, TILE - 1))
		var dir := Vector2.RIGHT.rotated(rng.randf_range(-0.8, 0.8))
		for s in 90:
			var at := Vector2i(posmod(int(p.x), TILE), posmod(int(p.y), TILE))
			img.set_pixelv(at, (cs[2] as Color).lerp(cs[0], 0.25 if k % 2 == 0 else 0.55))
			dir = dir.rotated(rng.randf_range(-0.35, 0.35))
			p += dir


## Noise that wraps at the tile's edges (the tiles meet without a seam).
static func _wrap_noise(noise: FastNoiseLite, x: int, y: int) -> float:
	var fx := float(x) / TILE
	var fy := float(y) / TILE
	var a := noise.get_noise_2d(x, y) * (1.0 - fx) * (1.0 - fy)
	a += noise.get_noise_2d(x - TILE, y) * fx * (1.0 - fy)
	a += noise.get_noise_2d(x, y - TILE) * (1.0 - fx) * fy
	return a + noise.get_noise_2d(x - TILE, y - TILE) * fx * fy
