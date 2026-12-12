class_name Ground
## Dusk battlefield texture per ART_BIBLE: the ground pulled towards #2b2d3c, darker patches, a
## dark vignette at the edges. PT-14: the field looks like the region's land — a meadow in tufts
## and flowers, a ploughed field, woods with trees along the edges, hills with a hill on the
## humans' side, a river with a ford, the capital's cobbles and wall. "" — the old plain field.
## PT-15 («не хватает деталей или цвета»): the lands are lighter and warmer than the gyms' field,
## and each has its things — flowers and bushes, haystacks and a cart, stumps and logs, boulders
## and a ruined wall, reeds and a boat, barrels, a well and banners — mostly along the edges, so
## the middle stays clear for the fight.
## PT-24 (#99, «поля сражений выглядят по прежнему пусто»): a road crosses the field, tufts of
## grass and old scorched patches fill the middle; each battle has its own seed (BattleView).
## PT-25: the edges get the land's things — view/ground_edges.gd.

const SIZE := Vector2i(640, 360)
const GROUND := Color("#4e515a")
const GROUND_DARK := Color("#43464f")
const GROUND_LIGHT := Color("#5a5d66")
const NIGHT := Color("#2b2d3c")
const MOSS := Color("#284935")
const MOSS_LIGHT := Color("#33503e")
## per land: base, dark, light
const LAND := {
	"meadow": [Color("#596b4b"), Color("#4c5c40"), Color("#6b7f57")],
	"field": [Color("#6d6646"), Color("#5c563b"), Color("#7f7752")],
	"forest": [Color("#44573f"), Color("#384a34"), Color("#52674b")],
	"hills": [Color("#635b4d"), Color("#544d41"), Color("#736a5a")],
	"ford": [Color("#596b4b"), Color("#4c5c40"), Color("#6b7f57")],
	"capital": [Color("#57565e"), Color("#47464e"), Color("#66656d")],
}
const LIT_MIX := 0.1  ## the lands' dusk is lighter than the gyms' (0.22)
const WARM := Color("#e0a060")
const WATER := Color("#2e4a58")
const WATER_LIGHT := Color("#40687a")
const SHALLOW := Color("#3d6070")
const MUD := Color("#4a4436")
const STONE := Color("#77786f")
const LEAF_DARK := Color("#26321f")
const LEAF := Color("#3b4a32")
const TRUNK := Color("#3b3128")


static func make(noise_seed := 11, land := "", water := Rect2(), ford := Rect2()) -> ImageTexture:
	var img := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = noise_seed
	noise.frequency = 0.018
	var moss := FastNoiseLite.new()
	moss.seed = noise_seed + 12
	moss.frequency = 0.03
	var pal: Array = LAND.get(land, [GROUND, GROUND_DARK, GROUND_LIGHT])
	var hill := Vector3.ZERO
	if land == "hills":  # the same hill the archers stand on (data/balance/terrain.json)
		var h: Array = Terrain.field("hills").get("hill", [478, 172, 46])
		hill = Vector3(float(h[0]), float(h[1]), float(h[2]))
	var river := water  # PT-25: the ford's river runs on past the arena to the frame
	if water.size.x > 0.0:
		river = Rect2(water.position.x, 0.0, water.size.x, SIZE.y)
	for y in SIZE.y:
		for x in SIZE.x:
			var n := noise.get_noise_2d(x, y)
			var c: Color = pal[0]
			if n < (-0.2 if land == "" else -0.34):
				c = pal[1]
			elif n > 0.45:
				c = pal[2]
			c = _texture(land, pal, c, x, y, moss.get_noise_2d(x, y), hill)
			if river.has_point(Vector2(x, y)):
				c = _water(x, y, water, ford, noise.get_noise_2d(x * 3, y))
			if land == "":
				c = c.lerp(NIGHT, 0.22)
			else:  # a warm low sun from the upper left
				c = c.lerp(NIGHT, LIT_MIX).lerp(WARM, 0.07 * (1.0 - (x + y) / 1000.0))
			c = c.lerp(NIGHT, vig(x, y) * (0.8 if land == "" else 0.55))
			img.set_pixel(x, y, c)
	var rng := RandomNumberGenerator.new()
	rng.seed = noise_seed
	for i in 180:
		var px := rng.randi_range(4, SIZE.x - 5)
		var py := rng.randi_range(4, SIZE.y - 5)
		if water.has_point(Vector2(px, py)):
			continue
		img.set_pixel(px, py, (pal[2] as Color).lightened(0.08).lerp(NIGHT, 0.2))
		img.set_pixel(px + 1, py + 1, (pal[1] as Color).darkened(0.15))
	if land != "":
		_tufts(img, rng, pal, water)
		_scorch(img, rng, water)
		if land not in ["capital", "ford"]:
			_trail(img, rng, pal)
		GroundEdges.draw(img, rng, land, water)  # PT-25: rivers, copses, hedges… at the edges
	match land:
		"meadow":
			_meadow(img, rng)
		"field":
			_field(img, rng)
		"forest":
			_woods(img, rng)
			_forest_floor(img, rng)
		"hills":
			_hills(img, rng)
		"ford":
			_meadow(img, rng)
			_banks(img, rng, water)
		"capital":
			_wall(img)
			_town(img, rng)
	if land != "":
		_remnants(img, rng, land)
	return ImageTexture.create_from_image(img)


## The dusk at the frame: 0 in the middle, 1 at the very edge.
static func vig(x: float, y: float) -> float:
	return clampf(1.0 - minf(minf(x, SIZE.x - x) / 90.0, minf(y, SIZE.y - y) / 55.0), 0.0, 1.0)


# ---------------------------------------------------------------- PT-22: more to look at


## The traces of old wars on every field (bones, a sword in the ground, arrows, grave crosses, a
## rusty helm, stumps) and one or two things of the land's own (stones and a well on a meadow, a
## scarecrow in a field, mushrooms and a log in a forest, cairns and a dead tree on hills, reeds
## and a boat at a ford, barrels and crates in the capital).
static func _remnants(img: Image, rng: RandomNumberGenerator, land: String) -> void:
	var bone := Color("#c9b48a")
	var steel := Color("#8f99a8")
	var wood := Color("#6b4a2f")
	for k in 26:
		var at := _spot(rng, 0.25)
		match k % 6:
			0:  # a scatter of bones
				for b in 4:
					var o := Vector2i(rng.randi_range(-4, 4), rng.randi_range(-2, 2))
					_px(img, at.x + o.x, at.y + o.y, bone)
					_px(img, at.x + o.x + 1, at.y + o.y, bone.darkened(0.25))
			1:  # a sword stuck in the ground
				for dy in 7:
					_px(img, at.x, at.y - dy, steel if dy > 1 else steel.darkened(0.3))
				_px(img, at.x - 1, at.y - 5, wood)
				_px(img, at.x + 1, at.y - 5, wood)
			2:  # arrows
				for a in 3:
					var ax := at.x + a * 3
					for dy in 4:
						_px(img, ax + (dy if a == 1 else 0) / 2, at.y - dy, wood)
					_px(img, ax, at.y - 4, Color("#d8d0b8"))
			3:  # a leaning grave cross
				for dy in 6:
					_px(img, at.x + (1 if dy > 3 else 0), at.y - dy, wood.darkened(0.2))
				for dx in range(-2, 3):
					_px(img, at.x + dx + 1, at.y - 4, wood.darkened(0.2))
			4:  # a rusty helm
				_blob(img, at, 2, Color("#6a5a4a"), Color("#8a7a62"))
				_px(img, at.x + 1, at.y, Color("#2a2420"))
			5:  # a stump
				_blob(img, at, 2, wood.darkened(0.3), wood)
				_px(img, at.x, at.y - 1, Color("#a88a64"))
	match land:
		"meadow":
			for k in 3:  # standing stones
				var at := _spot(rng, 0.0)
				for dy in 7:
					for dx in 3:
						_px(
							img,
							at.x + dx,
							at.y - dy,
							Color("#8a8a92") if dx < 2 else Color("#5d5d66")
						)
			_well(img, _spot(rng, 0.0))
		"field":
			_scarecrow(img, _spot(rng, 0.0))
		"forest":
			for k in 10:  # mushrooms
				var at := _spot(rng, 0.2)
				_px(img, at.x, at.y, Color("#d8d0b8"))
				_px(img, at.x - 1, at.y - 1, Color("#b0403a"))
				_px(img, at.x, at.y - 1, Color("#c85a4a"))
				_px(img, at.x + 1, at.y - 1, Color("#b0403a"))
			var trunk := _spot(rng, 0.0)
			for dx in 14:
				_px(img, trunk.x + dx, trunk.y, wood)
				_px(img, trunk.x + dx, trunk.y + 1, wood.darkened(0.3))
		"hills":
			for k in 4:  # cairns
				var at := _spot(rng, 0.1)
				_blob(img, at, 2, Color("#5d5d66"), Color("#8a8a92"))
				_blob(img, at + Vector2i(0, -3), 1, Color("#5d5d66"), Color("#9a9aa2"))
			_dead_tree(img, _spot(rng, 0.0))
		"ford":
			for k in 14:  # reeds by the water
				var at := _spot(rng, 0.0)
				for dy in 5:
					_px(img, at.x + (dy % 2), at.y - dy, Color("#7a8a4a"))
				_px(img, at.x, at.y - 5, Color("#6a4a2a"))
		"capital":
			for k in 6:  # barrels and crates in the streets
				var at := _spot(rng, 0.0)
				if k % 2 == 0:
					_blob(img, at, 2, Color("#5a4026"), Color("#7a5a36"))
				else:
					for dy in 4:
						for dx in 4:
							_px(
								img,
								at.x + dx,
								at.y - dy,
								Color("#7a5a36") if dy % 3 else Color("#5a4026")
							)


## Tufts of grass all over the middle: a lit blade or two over a dark root.
static func _tufts(img: Image, rng: RandomNumberGenerator, pal: Array, water: Rect2) -> void:
	var lit: Color = (pal[2] as Color).lightened(0.07)
	var dark: Color = (pal[1] as Color).darkened(0.14)
	for k in 360:
		var x := rng.randi_range(92, 548)
		var y := rng.randi_range(58, 302)
		if water.has_point(Vector2(x, y)):
			continue
		_px(img, x, y, dark)
		_px(img, x + 1, y, dark)
		_px(img, x, y - 1, lit)
		if k % 2 == 0:
			_px(img, x - 1, y - 2, lit)
		if k % 3 == 0:
			_px(img, x + 1, y - 2, lit.darkened(0.12))


## A dirt road across the field with wheel ruts, fading out towards the edges.
static func _trail(img: Image, rng: RandomNumberGenerator, pal: Array) -> void:
	var y0 := rng.randf_range(110.0, 250.0)
	var amp := rng.randf_range(8.0, 26.0)
	var ph := rng.randf() * TAU
	var mud: Color = (pal[1] as Color).lerp(MUD, 0.5)
	var rut := mud.darkened(0.2)
	for x in range(70, 571):
		var fade := clampf(minf(x - 70, 570 - x) / 50.0, 0.0, 1.0)
		var yc := int(round(y0 + sin(x / 85.0 + ph) * amp))
		for dy in range(-3, 4):
			if rng.randf() > fade or absi(dy) == 3 and rng.randf() < 0.5:
				continue  # a ragged edge, a road that thins out into the grass
			var c := rut if absi(dy) == 2 else mud
			if rng.randf() < 0.07:
				c = mud.lightened(0.12)  # a pebble
			_px(img, x, yc + dy, c)


## Old fires: dark scorched patches with ash in the middle of the field.
static func _scorch(img: Image, rng: RandomNumberGenerator, water: Rect2) -> void:
	var ash := Color("#2a2622")
	for k in rng.randi_range(3, 5):
		var at := Vector2i(rng.randi_range(130, 510), rng.randi_range(90, 270))
		if water.has_point(Vector2(at)):
			continue
		var r := rng.randi_range(4, 8)
		for dy in range(-r, r + 1):
			for dx in range(-r * 3 / 2, r * 3 / 2 + 1):
				var d := (dx * dx) / 2.25 + dy * dy
				var x := at.x + dx
				var y := at.y + dy
				if d > r * r or x < 0 or y < 0 or x >= SIZE.x or y >= SIZE.y:
					continue
				if rng.randf() < 1.0 - d / (r * r) * 0.7:
					var c := img.get_pixel(x, y).lerp(ash, 0.5 * (1.0 - d / (r * r)) + 0.15)
					img.set_pixel(x, y, c)
		for k2 in 4:  # ash and a charred stick
			_px(img, at.x + rng.randi_range(-r, r), at.y + rng.randi_range(-2, 2), STONE)
		_px(img, at.x - 1, at.y, TRUNK.darkened(0.4))
		_px(img, at.x, at.y, TRUNK.darkened(0.4))


static func _well(img: Image, at: Vector2i) -> void:
	for dx in range(-3, 4):
		for dy in 3:
			_px(img, at.x + dx, at.y - dy, Color("#8a8a92") if dy < 2 else Color("#5d5d66"))
	for dy in range(3, 8):
		_px(img, at.x - 3, at.y - dy, Color("#6b4a2f"))
		_px(img, at.x + 3, at.y - dy, Color("#6b4a2f"))
	for dx in range(-4, 5):
		_px(img, at.x + dx, at.y - 8, Color("#7a3a2a"))


static func _scarecrow(img: Image, at: Vector2i) -> void:
	for dy in 10:
		_px(img, at.x, at.y - dy, Color("#6b4a2f"))
	for dx in range(-4, 5):
		_px(img, at.x + dx, at.y - 7, Color("#6b4a2f"))
	_blob(img, at + Vector2i(0, -11), 1, Color("#c9a85a"), Color("#d8bc70"))
	for dy in 3:
		for dx in range(-2, 3):
			_px(img, at.x + dx, at.y - 6 + dy, Color("#7a3a2a"))


static func _dead_tree(img: Image, at: Vector2i) -> void:
	var c := Color("#4a3a2a")
	for dy in 12:
		_px(img, at.x, at.y - dy, c)
	for k in 4:
		_px(img, at.x - 1 - k, at.y - 8 - k, c)
		_px(img, at.x + 1 + k, at.y - 6 - k, c)


# ---------------------------------------------------------------- things on the field


## A spot for a thing: mostly the top and bottom bands, rarely the middle.
static func _spot(rng: RandomNumberGenerator, middle := 0.15) -> Vector2i:
	if rng.randf() < middle:
		return Vector2i(rng.randi_range(110, 530), rng.randi_range(90, 260))
	var top := rng.randf() < 0.5
	var y := rng.randi_range(44, 78) if top else rng.randi_range(262, 300)
	return Vector2i(rng.randi_range(16, 624), y)


static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < SIZE.x and y < SIZE.y:
		img.set_pixel(x, y, c.lerp(NIGHT, LIT_MIX))


static func _blob(img: Image, at: Vector2i, r: int, dark: Color, lit: Color) -> void:
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dy * dy <= r * r:
				_px(img, at.x + dx, at.y + dy, lit if dx + dy < -r / 2 else dark)


static func _meadow(img: Image, rng: RandomNumberGenerator) -> void:
	var petals := [Color("#d8c86a"), Color("#e6e0d0"), Color("#c98aa0"), Color("#9ab0d8")]
	for k in 60:  # flower patches
		var at := _spot(rng, 0.35)
		var c: Color = petals[rng.randi_range(0, petals.size() - 1)]
		for f in rng.randi_range(3, 7):
			_px(img, at.x + rng.randi_range(-5, 5), at.y + rng.randi_range(-3, 3), c)
	for k in 14:  # bushes
		var at := _spot(rng, 0.05)
		_blob(img, at, rng.randi_range(3, 5), Color("#3d5233"), Color("#58714a"))
	for k in 8:
		_rock(img, _spot(rng, 0.2), rng.randi_range(1, 3))


static func _field(img: Image, rng: RandomNumberGenerator) -> void:
	for k in 7:  # haystacks
		var at := _spot(rng, 0.1)
		for dy in 7:
			var hw := 6 - absi(dy - 3) / 2 if dy > 2 else dy + 2
			for dx in range(-hw, hw + 1):
				var c := Color("#c9a85a") if dx < 0 else Color("#a88a44")
				if (dx + dy) % 3 == 0:
					c = Color("#d8bc70")
				_px(img, at.x + dx, at.y - 7 + dy, c)
	_cart(img, Vector2i(rng.randi_range(470, 600), rng.randi_range(56, 70)))
	for x in range(30, 610, 3):  # a fence along the bottom
		if x % 30 < 24:
			_px(img, x, 294, Color("#6a5236"))
			if x % 9 == 0:
				for dy in 4:
					_px(img, x, 291 + dy, Color("#5a4428"))
	var y := 48
	for x in range(120, 260):  # a cart track
		y += rng.randi_range(-1, 1) if x % 7 == 0 else 0
		_px(img, x, clampi(y, 44, 60), Color("#5a5236"))


static func _cart(img: Image, at: Vector2i) -> void:
	for dx in range(-7, 8):
		for dy in 3:
			_px(img, at.x + dx, at.y - 4 + dy, Color("#7a5a36") if dy < 2 else Color("#5a4026"))
	for wx in [-5, 5]:
		_blob(img, at + Vector2i(wx, 0), 2, Color("#3b3128"), Color("#5a4a36"))
	for dx in range(-6, 7):
		_px(img, at.x + dx, at.y - 6, Color("#c9a85a"))  # its load of hay


static func _forest_floor(img: Image, rng: RandomNumberGenerator) -> void:
	for k in 12:  # stumps
		var at := _spot(rng, 0.15)
		_blob(img, at, 2, Color("#5a4632"), Color("#8a7050"))
		_px(img, at.x, at.y, Color("#3b3128"))
	for k in 6:  # fallen logs
		var at := _spot(rng, 0.1)
		for dx in rng.randi_range(8, 14):
			_px(img, at.x + dx, at.y, Color("#6a5238"))
			_px(img, at.x + dx, at.y + 1, Color("#4a3826"))
	for k in 30:  # mushrooms and ferns
		var at := _spot(rng, 0.3)
		if k % 3 == 0:
			_px(img, at.x, at.y, Color("#b0463c"))
			_px(img, at.x, at.y + 1, Color("#d8cbb0"))
		else:
			for d in 3:
				_px(img, at.x - d, at.y - d, Color("#5f7a48"))
				_px(img, at.x + d, at.y - d, Color("#5f7a48"))


static func _hills(img: Image, rng: RandomNumberGenerator) -> void:
	for k in 18:
		_rock(img, _spot(rng, 0.2), rng.randi_range(2, 5))
	var at := Vector2i(rng.randi_range(60, 200), rng.randi_range(272, 290))  # a ruined wall
	for dx in 28:
		var hgt := 4 + (dx * 7 % 5) if dx % 9 < 6 else 1
		for dy in hgt:
			var c := Color("#8a857c") if (dx / 4 + dy / 2) % 2 == 0 else Color("#77726a")
			_px(img, at.x + dx, at.y - dy, c)


static func _rock(img: Image, at: Vector2i, r: int) -> void:
	_blob(img, at, r, Color("#6e6a62"), Color("#8f8a80"))
	_px(img, at.x + r / 2, at.y + r / 2, Color("#4e4a44"))


## Reeds on both banks of the river, a boat pulled up on the near bank.
static func _banks(img: Image, rng: RandomNumberGenerator, water: Rect2) -> void:
	if water.size.x <= 0.0:
		return
	for k in 90:
		var left := k % 2 == 0
		var x := int(water.end.x) + rng.randi_range(0, 5)
		if left:
			x = int(water.position.x) - rng.randi_range(1, 6)
		var y := rng.randi_range(int(water.position.y), int(water.end.y))
		var tall := rng.randi_range(3, 6)
		for d in tall:
			_px(img, x, y - d, Color("#7a8a4a") if d < tall - 1 else Color("#a88a44"))
	var boat := Vector2i(int(water.position.x) - 14, 250)
	for dx in range(-6, 7):
		for dy in 3 - absi(dx) / 3:
			_px(img, boat.x + dx, boat.y + dy, Color("#6a4a30") if dy == 0 else Color("#4a3422"))


static func _town(img: Image, rng: RandomNumberGenerator) -> void:
	for k in 10:  # barrels and crates
		var at := _spot(rng, 0.05)
		if k % 2 == 0:
			_blob(img, at, 2, Color("#6a4a30"), Color("#8a6640"))
			_px(img, at.x, at.y, Color("#3b3128"))
		else:
			for dx in 5:
				for dy in 4:
					var c := Color("#7a5a36") if (dx + dy) % 4 else Color("#5a4026")
					_px(img, at.x + dx, at.y + dy, c)
	var well := Vector2i(rng.randi_range(80, 160), rng.randi_range(270, 290))
	_blob(img, well, 4, Color("#6e6a62"), Color("#8f8a80"))
	_blob(img, well, 2, Color("#1c2a33"), Color("#1c2a33"))
	for y in range(70, 300, 46):  # the king's banners on the wall
		for dy in 12:
			for dx in 5:
				_px(img, 608 + dx, y + dy, Color("#a8323a") if dy < 10 else Color("#e8c15a"))


## The land's own pattern on top of the noise patches.
static func _texture(
	land: String, pal: Array, c: Color, x: int, y: int, m: float, hill: Vector3
) -> Color:
	var hsh := ((x * 73856093) ^ (y * 19349663)) & 0xffff
	match land:
		"":
			if m > 0.5:
				return MOSS_LIGHT if m > 0.62 else MOSS
		"meadow", "ford":
			if hsh % 23 == 0:
				return (pal[2] as Color).lightened(0.12)  # tufts
			if hsh % 997 == 0:
				return Color("#a89a5c") if hsh % 2 == 0 else Color("#8a6a7a")  # flowers
		"field":
			var row := (y + int(sin(x * 0.05) * 2.0)) % 6
			if row == 0:
				return pal[1]
			if row == 1 and hsh % 3 == 0:
				return (pal[2] as Color).lightened(0.05)  # stubble
		"forest":
			if m > 0.45:
				return MOSS_LIGHT.darkened(0.15) if m > 0.6 else MOSS.darkened(0.1)
			if hsh % 61 == 0:
				return Color("#5a4a32")  # fallen leaves
		"hills":
			var d := Vector2(x - hill.x, (y - hill.y) * 1.6).length() / hill.z
			if d < 1.0:
				c = (pal[2] as Color).lightened(0.12 * (1.0 - d))  # the hill rises
				if abs(fmod(d * 4.0, 1.0) - 0.5) < 0.06:
					return pal[1] as Color  # its contour rings
				return c
			var band := (y + int(sin(x * 0.04) * 6.0)) % 14
			if band == 0:
				return pal[1]
			if hsh % 211 == 0:
				return STONE.darkened(0.2)
		"capital":
			var row := y / 5
			var col := (x + (4 if row % 2 == 1 else 0)) / 8
			if y % 5 == 0 or (x + (4 if row % 2 == 1 else 0)) % 8 == 0:
				return pal[1]  # mortar
			if (row * 7 + col * 13) % 5 == 0:
				return pal[2]
	return c


static func _water(x: int, y: int, water: Rect2, ford: Rect2, n: float) -> Color:
	var bank := minf(x - water.position.x, water.end.x - x)
	if bank < 2.0:
		return MUD
	if ford.has_point(Vector2(x, y)):
		var hsh := ((x * 73856093) ^ (y * 19349663)) & 0xffff
		return STONE if hsh % 4 == 0 else SHALLOW  # the ford: stones in shallow water
	if abs(n) < 0.04 or (y + x / 3) % 11 == 0 and n > 0.2:
		return WATER_LIGHT  # ripples
	return WATER


## Trees along the top and bottom edges of a forest field, bushes just inside.
static func _woods(img: Image, rng: RandomNumberGenerator) -> void:
	for k in 70:
		var top := k % 2 == 0
		var x := rng.randi_range(0, SIZE.x - 1)
		var y := rng.randi_range(14, 44) if top else rng.randi_range(298, 338)
		_tree(img, x, y, rng.randi_range(5, 9))
	for k in 46:  # the wood's edge reaches into the field: it reads as a forest, not a lawn
		var top := k % 2 == 0
		var x := rng.randi_range(10, SIZE.x - 10)
		var y := rng.randi_range(48, 64) if top else rng.randi_range(284, 300)
		_tree(img, x, y, rng.randi_range(3, 6))


static func _tree(img: Image, x: int, y: int, r: int) -> void:
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var px := x + dx
			var py := y + dy - r
			if px < 0 or py < 0 or px >= SIZE.x or py >= SIZE.y or dx * dx + dy * dy > r * r:
				continue
			var lit := dx + dy < -r / 2
			img.set_pixel(px, py, (LEAF if lit else LEAF_DARK).lerp(NIGHT, 0.25))
	for t in 3:  # the trunk: x is on the image (PT-28: x = 640 spilled errors)
		if x >= 0 and x < SIZE.x and y + t < SIZE.y:
			img.set_pixel(x, y + t, TRUNK)


## The capital's wall along the right edge, crenellated.
static func _wall(img: Image) -> void:
	for y in range(30, 320):
		for x in range(606, 640):
			var c := Color("#6a6870") if (y / 6 + x / 10) % 2 == 0 else Color("#5f5d66")
			if (y % 6 == 0) or (x + (5 if (y / 6) % 2 == 1 else 0)) % 10 == 0:
				c = Color("#45434b")
			img.set_pixel(x, y, c.lerp(NIGHT, 0.3))
		if y % 12 < 6:
			for x in range(600, 606):
				img.set_pixel(x, y, Color("#6a6870").lerp(NIGHT, 0.35))


static func soft_circle(size := 64) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var d := Vector2(x - size / 2.0 + 0.5, y - size / 2.0 + 0.5).length() / (size / 2.0)
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	return ImageTexture.create_from_image(img)
