class_name GroundEdges
## PT-25 (the user: «по краям карты боя можно добавить реки, леса и т.д.»): one thing of the land
## along the top edge of the battlefield and one along the bottom (data/tuning/ground_edges.json):
## a river, a copse, a hedge with fields beyond, an orchard, a pond, a rocky ridge, the town's
## roofs, a canal. Outside the arena, where nobody walks; drawn into the ground (view/ground.gd).

const CFG_PATH := "res://data/tuning/ground_edges.json"
const TOP_LINE := 38  ## the arena starts at y 40 (BattleSim.ARENA)
const BOTTOM_LINE := 305  ## and ends at y 302
const REED := Color("#7a8a4a")
const REED_TIP := Color("#a88a44")
const PAD := Color("#4f6b3a")
const BUSH := [Color("#33452b"), Color("#4a6238")]
const CROWN := [Color("#2c3b25"), Color("#3f5233"), Color("#56703f"), Color("#6c8a4e")]
const PINE := [Color("#22302a"), Color("#33473a"), Color("#456049")]
const ROCK := [Color("#4e483e"), Color("#6e675a"), Color("#857d6c"), Color("#9a917c")]
const TILES := [Color("#7a3a2a"), Color("#6a4a3a"), Color("#4a4f5a"), Color("#8a5a3a")]
const STRIPS := [
	Color("#7f7752"), Color("#6b7f57"), Color("#8a7a4a"), Color("#5c6b44"), Color("#76704a")
]
const FRUIT := [Color("#b0403a"), Color("#d8a83a")]
const PLANK := Color("#7a5a36")
const POST := Color("#4a3422")
const PLASTER := Color("#a8987c")
const TIMBER := Color("#4a3a2a")
const WINDOW := Color("#e8c15a")
const EAVE := Color("#2a2420")

static var _shade := 0.3


static func draw(img: Image, rng: RandomNumberGenerator, land: String, water: Rect2) -> void:
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CFG_PATH))
	_shade = float(cfg.get("shade", 0.3))
	var opts: Dictionary = cfg.get(land, {})
	var first := ""
	for top: bool in [true, false]:
		var list: Array = opts.get("top" if top else "bottom", [""])
		var kind := str(list[rng.randi_range(0, list.size() - 1)])
		if kind == first and kind != "" and list.size() > 1:  # the two edges differ
			kind = str(list[(list.find(kind) + 1) % list.size()])
		if top:
			first = kind
		match kind:
			"river", "canal":
				_river(img, rng, top, water, kind == "canal")
			"copse":
				_copse(img, rng, top, water)
			"hedge", "orchard":
				_farm(img, rng, top, water, kind == "orchard")
			"pond":
				_pond(img, rng, top)
			"ridge":
				_ridge(img, rng, top)
			"roofs":
				_roofs(img, rng, top)


## A winding river along the edge (or the capital's straight canal in stone banks): reeds on its
## banks, lily pads, a footbridge where the eye looks.
static func _river(
	img: Image, rng: RandomNumberGenerator, top: bool, water: Rect2, canal: bool
) -> void:
	var base := rng.randf_range(16.0, 22.0) if top else rng.randf_range(328.0, 336.0)
	var half0 := rng.randf_range(5.0, 7.5)
	var amp := 0.0 if canal else rng.randf_range(3.0, 6.0)
	var ph := rng.randf() * TAU
	var mid := PackedFloat32Array()
	var half := PackedFloat32Array()
	for x in Ground.SIZE.x:
		mid.append(base + (sin(x / 64.0 + ph) + 0.3 * sin(x / 21.0 + ph * 2.0)) * amp)
		half.append(half0 + (0.0 if canal else sin(x / 33.0 + ph) * 1.5))
		if _wet(x, water, 1):
			continue  # the ford's river: the two waters meet
		for y in range(int(mid[x] - half[x]) - 3, int(mid[x] + half[x]) + 4):
			var d := absf(y - mid[x])
			var c := Ground.WATER
			if d > half[x] + 1.0:
				c = Ground.STONE.darkened(0.3) if canal else Ground.MUD.darkened(0.2)
			elif d > half[x] - 1.0:
				c = Ground.MUD
				if canal:
					c = Ground.STONE if (x + (y % 2) * 3) % 6 else Ground.STONE.darkened(0.3)
			elif d > half[x] - 2.5:
				c = Ground.SHALLOW
			elif (x + y * 7) % 23 < 3 and (y - int(mid[x])) % 3 == 0:
				c = Ground.WATER_LIGHT  # ripples
			_px(img, x, y, c)
	if canal:
		return
	var side := 1.0 if top else -1.0  # towards the field
	for k in 80:  # reeds on both banks, more on the near one
		var x := rng.randi_range(0, Ground.SIZE.x - 1)
		if not _wet(x, water, 4):
			var s := side if k % 3 else -side
			var y := int(mid[x] + (half[x] + 1.5) * s) + (2 if s > 0 else 0)
			_reed(img, x, y, rng.randi_range(3, 6))
	for k in 14:  # lily pads, a few in flower
		var x := rng.randi_range(4, Ground.SIZE.x - 5)
		if _wet(x, water, 4):
			continue
		var y := int(mid[x] + rng.randf_range(-half[x] + 2.5, half[x] - 2.5))
		_px(img, x, y, PAD)
		_px(img, x + 1, y, PAD)
		_px(img, x, y - 1, PAD.lightened(0.15))
		if k % 4 == 0:
			_px(img, x + 1, y - 1, Color("#e6e0d0"))
	var bx := rng.randi_range(190, 430) if top else rng.randi_range(500, 600)
	if _wet(bx, water, 50):
		bx = 470
	for y in range(int(mid[bx] - half[bx]) - 3, int(mid[bx] + half[bx]) + 4):  # a footbridge
		for dx in 6:
			var c := PLANK if y % 2 == 0 else PLANK.darkened(0.15)
			_px(img, bx + dx, y, POST if dx == 0 or dx == 5 else c)
		_dim(img, bx + 6, y, 0.3)


## Copses of broadleaf trees along the edge, bushes at their feet on the field's side.
static func _copse(img: Image, rng: RandomNumberGenerator, top: bool, water: Rect2) -> void:
	var trees: Array[Vector3i] = []
	for g in 4:
		var cx := rng.randi_range(190, 430) if g == 0 else rng.randi_range(10, Ground.SIZE.x - 10)
		if not top and g < 2:  # under the spell bar only the corners show
			cx = rng.randi_range(20, 150) if g == 0 else rng.randi_range(490, 620)
		var spread := rng.randi_range(28, 56)
		for k in rng.randi_range(12, 20):
			var x := cx + rng.randi_range(-spread, spread)
			if _wet(x, water, 8):
				continue
			var y := rng.randi_range(4, TOP_LINE) if top else rng.randi_range(BOTTOM_LINE + 14, 372)
			trees.append(Vector3i(x, y, rng.randi_range(5, 9)))
		for k in 6:  # bushes in front (a negative size: a bush)
			var x := cx + rng.randi_range(-spread - 6, spread + 6)
			if not _wet(x, water, 5):
				var y := (
					TOP_LINE + rng.randi_range(0, 3)
					if top
					else BOTTOM_LINE + rng.randi_range(-2, 2)
				)
				trees.append(Vector3i(x, y, -rng.randi_range(2, 4)))
	_trees(img, trees)


## Farmland beyond the field: the strips of other fields behind a hedgerow with a gate and a track
## — or an orchard, rows of fruit trees behind a wattle fence.
static func _farm(
	img: Image, rng: RandomNumberGenerator, top: bool, water: Rect2, orchard: bool
) -> void:
	var line := TOP_LINE if top else BOTTOM_LINE
	var ys := range(0, line - 1) if top else range(line + 2, Ground.SIZE.y)
	var gate := rng.randi_range(200, 420) if top else rng.randi_range(500, 600)
	if not orchard:
		var x := 0
		while x < Ground.SIZE.x:
			var w := rng.randi_range(44, 110)
			var c: Color = STRIPS[rng.randi_range(0, STRIPS.size() - 1)]
			var furrows := rng.randf() < 0.6
			for px in range(x, mini(x + w, Ground.SIZE.x)):
				if _wet(px, water, 3):
					continue
				for py: int in ys:
					var cc := c
					if px == x:
						cc = c.darkened(0.3)  # where two strips meet
					elif furrows and (py + px / 30) % 4 == 0:
						cc = c.darkened(0.16)
					elif _hash(px, py) % 19 == 0:
						cc = c.lightened(0.12)
					_px(img, px, py, cc)
			x += w
		for py: int in ys:  # a track from the gate out between the fields
			var tx := gate + int(sin(py / 9.0) * 3.0)
			for dx in range(-1, 2):
				_px(img, tx + dx, py, Ground.MUD if dx == 0 or py % 3 else Ground.MUD.darkened(0.2))
	else:
		var trees: Array[Vector3i] = []
		for row in 3:
			var y := 12 + row * 13 if top else line + 18 + row * 13
			for x in range(rng.randi_range(2, 12) + (row % 2) * 7, Ground.SIZE.x, 15):
				if not _wet(x, water, 6):
					trees.append(Vector3i(x, y, 4))
		_trees(img, trees)
		for t in trees:  # the fruit
			for f in 3:
				var at := Vector2i(t.x + rng.randi_range(-3, 3), t.y - 6 + rng.randi_range(-3, 3))
				_px(img, at.x, at.y, FRUIT[f % 2])
	for x in range(0, Ground.SIZE.x, 2):
		if _wet(x, water, 3) or absi(x - gate) < 6:
			continue
		if orchard:  # a wattle fence
			_px(img, x, line, PLANK.darkened(0.1))
			_px(img, x + 1, line + (x / 2) % 2, PLANK.darkened(0.3))
			if x % 10 == 0:
				for dy in 4:
					_px(img, x, line + 1 - dy, POST)
		else:  # the hedgerow
			_bush(img, x, line + int(sin(x * 0.7)), 2 + _hash(x, line) % 2)
	for dy in 5:  # the gate: two posts and the bars
		_px(img, gate - 6, line + 1 - dy, POST)
		_px(img, gate + 6, line + 1 - dy, POST)
	for dx in range(-5, 6):
		_px(img, gate + dx, line - 1, PLANK)
		_px(img, gate + dx, line - 3, PLANK)


## A pond by the edge: shallows, the sky in it, reeds round it, lily pads.
static func _pond(img: Image, rng: RandomNumberGenerator, top: bool) -> void:
	var c := Vector2(rng.randi_range(190, 420), rng.randi_range(17, 21))
	if not top:
		var cx := rng.randi_range(40, 130) if rng.randf() < 0.5 else rng.randi_range(510, 600)
		c = Vector2(cx, rng.randi_range(326, 334))
	var rx := rng.randf_range(30.0, 46.0)
	var ry := rng.randf_range(11.0, 15.0)
	for y in range(int(c.y - ry) - 3, int(c.y + ry) + 4):
		for x in range(int(c.x - rx) - 4, int(c.x + rx) + 5):
			var a := atan2(y - c.y, x - c.x)
			var e := Vector2((x - c.x) / rx, (y - c.y) / ry).length()
			var d := e / (1.0 + 0.08 * sin(a * 5.0 + c.x))
			if d > 1.12:
				continue
			var col := Ground.WATER
			if d > 1.0:
				col = Ground.MUD
			elif d > 0.84:
				col = Ground.SHALLOW
			elif (x + y * 7) % 23 < 3 and y % 3 == 0:
				col = Ground.WATER_LIGHT
			elif x - c.x + (y - c.y) * 2.0 < -rx * 0.4 and d < 0.7:
				col = Ground.WATER.lerp(Ground.WATER_LIGHT, 0.35)  # the sky in it
			_px(img, x, y, col)
	for k in 30:  # reeds round it
		var a := rng.randf() * TAU
		var p := c + Vector2(cos(a) * rx, sin(a) * ry) * rng.randf_range(1.0, 1.15)
		_reed(img, int(p.x), int(p.y), rng.randi_range(3, 6))
	for k in 7:
		var p := c + Vector2(rng.randf_range(-0.6, 0.6) * rx, rng.randf_range(-0.5, 0.5) * ry)
		_px(img, int(p.x), int(p.y), PAD)
		_px(img, int(p.x) + 1, int(p.y), PAD.lightened(0.15))


## A rocky ridge along the edge: a jumble of boulders lit from the upper left with dark cracks
## between them, scree at its foot, pines among the rocks.
static func _ridge(img: Image, rng: RandomNumberGenerator, top: bool) -> void:
	var base := rng.randf_range(24.0, 30.0) if top else rng.randf_range(316.0, 322.0)
	var ph := rng.randf() * TAU
	var rim := PackedInt32Array()
	for x in Ground.SIZE.x:
		var r := int(base + sin(x / 47.0 + ph) * 4.0 + sin(x / 13.0 + ph * 3.0) * 1.5)
		rim.append(r)
		var ys := range(0, r) if top else range(r, Ground.SIZE.y)
		for y: int in ys:  # the cracks between the boulders
			_px(img, x, y, ROCK[0].darkened(0.25 if _hash(x, y) % 5 else 0.4))
	var rocks: Array[Vector3i] = []
	for k in 170:
		var x := rng.randi_range(-4, Ground.SIZE.x + 3)
		var at := rim[clampi(x, 0, Ground.SIZE.x - 1)]
		var y := rng.randi_range(-4, at) if top else rng.randi_range(at + 2, Ground.SIZE.y + 4)
		rocks.append(Vector3i(x, y, rng.randi_range(3, 8)))
	for k in rng.randi_range(8, 13):  # pines among the rocks (a negative size: a pine)
		var x := rng.randi_range(6, Ground.SIZE.x - 6)
		var y := rng.randi_range(8, rim[x] - 2) if top else rng.randi_range(rim[x] + 14, 368)
		rocks.append(Vector3i(x, y, -rng.randi_range(9, 14)))
	rocks.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.y < b.y)
	for b in rocks:
		if b.z > 0:
			_boulder(img, b.x, b.y, b.z)
		else:
			_pine(img, b.x, b.y, -b.z)
	for k in 40:  # scree at the foot, on the field's side
		var x := rng.randi_range(0, Ground.SIZE.x - 1)
		var y := rim[x] + rng.randi_range(4, 12) if top else rim[x] - rng.randi_range(3, 9)
		_stone(img, x, y, rng.randi_range(0, 2))


## A boulder: lit from the upper left, a dark crack across it, its shadow to the lower right.
static func _boulder(img: Image, x: int, y: int, r: int) -> void:
	var ry := maxi(2, r * 4 / 5)
	for dy in range(-ry, ry + 2):
		for dx in range(-r, r + 2):
			var e := float(dx * dx) / (r * r) + float(dy * dy) / (ry * ry)
			if e > 1.0:
				if (
					float((dx - 1) * (dx - 1)) / (r * r) + float((dy - 1) * (dy - 1)) / (ry * ry)
					<= 1.0
				):
					_dim(img, x + dx, y + dy, 0.35)  # its shadow
				continue
			var h := _hash(x + dx, y + dy)
			var s := float(dx + dy) / r
			var tone := 1
			if s < -0.8:
				tone = 3
			elif s < -0.1:
				tone = 2 if h % 7 else 1
			elif s > 0.7 or e > 0.85 and dx + dy > 0:
				tone = 0
			if dx == (dy * 2 + r) % (r + 1) - r / 2 and absi(dy) < ry - 1:
				tone = 0  # a crack
			_px(img, x + dx, y + dy, ROCK[tone])


## The town's houses along the edge. At the top their fronts face the square: a tiled roof with a
## ridge and a chimney, a plastered wall with a door and lit windows; at the bottom their backs.
static func _roofs(img: Image, rng: RandomNumberGenerator, top: bool) -> void:
	var x := rng.randi_range(-12, 0)
	while x < Ground.SIZE.x:
		var w := rng.randi_range(22, 40)
		var gap := rng.randi_range(2, 5)
		var tile: Color = TILES[rng.randi_range(0, TILES.size() - 1)]
		var eave := rng.randi_range(24, 29) if top else rng.randi_range(312, 318)
		var ridge := eave - rng.randi_range(11, 16) if top else eave + rng.randi_range(12, 18)
		for px in range(x, x + w):
			var ys := range(0, eave + 8) if top else range(eave, Ground.SIZE.y)
			for py: int in ys:
				_px(img, px, py, _roof_px(tile, px - x, py, w, eave, ridge, top))
		for px in range(x + w, x + w + gap):  # an alley
			for py in range(0, 38) if top else range(308, Ground.SIZE.y):
				_px(img, px, py, Color("#2e2d33") if (px + py) % 4 else Color("#3a3940"))
		if top:
			var door := x + rng.randi_range(4, w - 7)
			for dy in 5:
				for dx in 3:
					_px(img, door + dx, eave + 7 - dy, Color("#3b2a1e"))
			for wx in range(x + 3, x + w - 3, 8):
				if absi(wx - door) > 4:
					var lit := rng.randf() < 0.6
					for dy in 2:
						for dx in 2:
							_px(img, wx + dx, eave + 2 + dy, WINDOW if lit else Color("#2a2a33"))
		var ch := x + rng.randi_range(3, w - 6)  # a chimney by the ridge
		var cy := ridge - 5 if top else ridge + 2
		for dy in 4:
			for dx in 3:
				var c := Ground.STONE if dx < 2 else Ground.STONE.darkened(0.3)
				_px(img, ch + dx, cy + dy, EAVE if dy == 0 and dx == 1 else c)
		x += w + gap


static func _roof_px(
	tile: Color, rx: int, py: int, w: int, eave: int, ridge: int, top: bool
) -> Color:
	if py == eave:
		return EAVE
	if py == ridge:
		return tile.lightened(0.25)
	var c := tile
	if top:
		if py > eave:  # the wall under the eave, timber at its corners and floor
			return TIMBER if rx == 0 or rx == w - 1 or py == eave + 7 else PLASTER
		if py < ridge:
			c = tile.darkened(0.3)  # the far slope
	elif py < ridge:
		c = tile.darkened(0.15)  # the near slope, away from the sun
	if absi(py - ridge) % 3 == 0:
		c = c.darkened(0.2)  # tile rows
	elif (rx + (absi(py - ridge) / 3) % 2 * 2) % 4 == 0:
		c = c.darkened(0.08)
	return c


# ---------------------------------------------------------------- pieces


## Trees (a positive size) and bushes (negative) drawn far to near, their shadows first.
static func _trees(img: Image, trees: Array[Vector3i]) -> void:
	trees.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.y < b.y)
	for t in trees:
		if t.z > 0:
			_shadow(img, t.x + t.z / 2, t.y - t.z / 2, t.z)
	for t in trees:
		if t.z > 0:
			_crown(img, t.x, t.y, t.z)
		else:
			_bush(img, t.x, t.y, -t.z)


## A broadleaf tree standing at (x, y): a round crown lit from the upper left, a short trunk.
static func _crown(img: Image, x: int, y: int, r: int) -> void:
	_px(img, x, y, Ground.TRUNK)
	_px(img, x, y - 1, Ground.TRUNK)
	_px(img, x + 1, y, Ground.TRUNK.darkened(0.3))
	var cy := y - r - 2
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var d2 := dx * dx + dy * dy
			if d2 > r * r:
				continue
			var h := _hash(x + dx, cy + dy)
			if d2 > (r - 1) * (r - 1) and h % 3 == 0:
				continue  # a ragged edge of leaves
			var s := float(dx + dy) / r
			var tone := 1
			if s < -0.75:
				tone = 3 if h % 4 else 2
			elif s < -0.15:
				tone = 2 if h % 5 else 1
			elif s > 0.55 or h % 9 == 0:
				tone = 0
			_px(img, x + dx, cy + dy, CROWN[tone])


static func _pine(img: Image, x: int, y: int, h: int) -> void:
	_shadow(img, x + 3, y - 2, maxi(3, h / 3))
	_px(img, x, y, Ground.TRUNK)
	_px(img, x, y - 1, Ground.TRUNK)
	for i in h:  # from the tip down, in tiers
		var w := maxi(0, int(i * 0.45) - (1 if i % 4 == 3 else 0))
		for dx in range(-w, w + 1):
			var tone := 1
			if dx < 0 and dx > -w:
				tone = 2
			elif dx > 0:
				tone = 0
			_px(img, x + dx, y - 2 - h + i, PINE[tone])


static func _bush(img: Image, x: int, y: int, r: int) -> void:
	for dy in range(-r, r + 1):
		for dx in range(-r - 1, r + 2):
			if dx * dx * 0.7 + dy * dy > r * r:
				continue
			var lit := dx + dy < -r / 2 or _hash(x + dx, y + dy) % 6 == 0
			_px(img, x + dx, y + dy, BUSH[1] if lit else BUSH[0])


static func _reed(img: Image, x: int, y: int, tall: int) -> void:
	for d in tall:
		_px(img, x + (d % 2), y - d, REED if d < tall - 1 else REED_TIP)


static func _stone(img: Image, x: int, y: int, r: int) -> void:
	for dy in range(-r, r + 1):
		for dx in range(-r - 1, r + 2):
			if dx * dx + dy * dy * 2 <= r * r + 1:
				_px(img, x + dx, y + dy, ROCK[2] if dx + dy < 0 else ROCK[0])


## A soft dark ellipse on the ground (the sun is low in the upper left).
static func _shadow(img: Image, cx: int, cy: int, r: int) -> void:
	var ry := maxi(2, r * 3 / 5)
	for dy in range(-ry, ry + 1):
		for dx in range(-r, r + 1):
			var e := float(dx * dx) / (r * r) + float(dy * dy) / (ry * ry)
			if e <= 1.0:
				_dim(img, cx + dx, cy + dy, 0.28 * (1.0 - e * 0.5))


## The ford's river crosses the edges too: nothing else goes there.
static func _wet(x: int, water: Rect2, pad: int) -> bool:
	return water.size.x > 0.0 and x >= water.position.x - pad and x <= water.end.x + pad


static func _hash(x: int, y: int) -> int:
	return ((x * 73856093) ^ (y * 19349663)) & 0xffff


## A pixel of the edges, in the dusk: a little darker towards the frame.
static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < Ground.SIZE.x and y < Ground.SIZE.y:
		var k := Ground.LIT_MIX + Ground.vig(x, y) * _shade
		img.set_pixel(x, y, c.lerp(Ground.NIGHT, k))


static func _dim(img: Image, x: int, y: int, k: float) -> void:
	if x >= 0 and y >= 0 and x < Ground.SIZE.x and y < Ground.SIZE.y:
		img.set_pixel(x, y, img.get_pixel(x, y).lerp(Ground.NIGHT, k))
