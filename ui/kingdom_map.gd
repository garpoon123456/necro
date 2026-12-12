class_name KingdomMap
extends Control
## M05 act map screen, v2 (PT-14): a long strip that scrolls (the wheel, A/D or ←/→, dragging with
## the right button, the screen's edges; the view follows the army). The land is baked once per
## kingdom into a picture — fields, woods, meadows, hills, houses, rivers with bridges, a mountain
## ridge with its pass, gorges; our regions get a teal stain; roads run along the ways between
## regions; the necromancer's figure stands where his army is. Every place has its own badge,
## and the legend at the bottom says what each one means. Reads a Kingdom; the owner turns clicks
## into moves (region_at_px) and sets `status`.

const BONE := Color("#d1ba8c")
const BONE_DIM := Color("#9c8763")
const GLOW := Color("#4ff0d0")
const WARM := Color("#e0873a")
const GOLD := Color("#e8c15a")
const EDGE := Color("#1a1b26")
const STAIN := Color("#1d5a55")
const BORDER := Color("#23242f")
const ROAD := Color("#7d6a4f")
const ROAD_EDGE := Color("#3e3a33")
## per land: base, light, dark
const LAND := {
	"field": [Color("#646755"), Color("#717360"), Color("#57594a")],
	"forest": [Color("#46523f"), Color("#5a684e"), Color("#2c3729")],
	"meadow": [Color("#5a614f"), Color("#93906c"), Color("#4e5545")],
	"hills": [Color("#5e5b56"), Color("#706c66"), Color("#48453f")],
}
const WATER := [Color("#2e4a58"), Color("#40687a")]
const ROCK := [Color("#59554f"), Color("#6e6a63"), Color("#46423d"), Color("#c9c6bd")]
const RAVINE := [Color("#1c1b1f"), Color("#3a3530")]
const SPREAD_TIME := 0.6
const MARCH_TIME := 0.5
const KIND_ORDER: Array[String] = [
	"militia", "archer", "crossbowman", "footman", "halberdier", "horseman", "knight", "priest"
]
const VIEW := Vector2(640, 360)
const LEGEND: Array[Array] = [
	["battle", "бой"],
	["elite", "элита"],
	["event", "событие"],
	["shop", "лавка"],
	["camp", "лагерь"],
	["crypt", "склеп: нежить"],
	["forge", "кузня: улучшения"],
	["treasure", "перевал: реликвия"],
	["capital", "столица"],
]

var kingdom: Kingdom
var status := ""  ## the top line, from the owner
var army_power := 0  ## PT-33 (#153): the army's power, from the owner — the cards compare it
var keys := "ЛКМ — пойти по дороге   колесо или A/D — листать   I — справочник   R — новый забег"
var hover := -1
var still := false  ## something lies over the map (a pick, a dialog): no hover card
var scroll := 0.0  ## how far right the view is, in screen pixels
var _scroll_to := 0.0
var _drag := false
var _px := 2
var _base: ImageTexture
var _masks: Array[ImageTexture] = []
var _roads: Array[PackedVector2Array] = []
var _road_ends: Array[Vector2i] = []
var _baked: Kingdom
var _font: Font
var _atlas: Texture2D
var _rows: Dictionary
var _places: Texture2D  ## PT-22: the place icons
var _place_rows: Dictionary
var _t := 0.0
var _spread_id := -1
var _spread_t := 1.0
var _from := -1  ## where the figure marches from
var _march_t := 1.0
var _toast := ""
var _toast_t := 0.0


func _ready() -> void:
	_font = load("res://assets/fonts/PressStart2P.ttf")
	_atlas = load("res://assets/sprites/units.png")
	var meta: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://assets/sprites/units.json")
	)
	_rows = meta["rows"]
	_places = load("res://assets/sprites/places.png")
	var pm: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://assets/sprites/places.json")
	)
	_place_rows = pm["rows"]
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func open(k: Kingdom) -> void:
	kingdom = k
	_px = int(k.cfg["cell_px"])
	if _baked != k:
		_bake()
		_baked = k
		_spread_t = 1.0
		_march_t = 1.0
		scroll = _focus(k.here)
	_scroll_to = _focus(k.here)
	visible = true


## A region just taken: the stain creeps over it and the figure marches in from `from`.
func spread(id: int, from: int) -> void:
	_spread_id = id
	_spread_t = 0.0
	_from = from
	_march_t = 0.0
	_scroll_to = _focus(id)


func toast(text: String) -> void:
	_toast = text
	_toast_t = 1.0  # stays until dismiss_toast(): the next click on the map (PT-14)


func dismiss_toast() -> void:
	_toast_t = 0.0


## The region under a point of the screen (the view's scroll counted in).
func region_at_px(p: Vector2) -> int:
	if kingdom == null:
		return -1
	return kingdom.region_at(Vector2i(int(p.x + scroll) / _px, int(p.y) / _px))


## PT-25: a region's centre on the screen, the scroll counted in (the lesson points at it).
func screen_center(id: int) -> Vector2:
	return _center(id) - Vector2(roundf(scroll), 0.0)


func _max_scroll() -> float:
	return maxf(0.0, kingdom.w * _px - VIEW.x)


## The scroll that puts a region a third of the way into the view.
func _focus(id: int) -> float:
	return clampf(_center(id).x - VIEW.x * 0.35, 0.0, _max_scroll())


func _input(e: InputEvent) -> void:
	if not visible or kingdom == null:
		return
	var mb := e as InputEventMouseButton
	if mb != null:
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_scroll_to = clampf(_scroll_to + 60.0, 0.0, _max_scroll())
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_scroll_to = clampf(_scroll_to - 60.0, 0.0, _max_scroll())
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_drag = mb.pressed
		return
	var mm := e as InputEventMouseMotion
	if mm != null and _drag:
		_scroll_to = clampf(_scroll_to - mm.relative.x, 0.0, _max_scroll())
		scroll = _scroll_to


func _process(delta: float) -> void:
	if not visible or kingdom == null:
		return
	_t += delta
	_spread_t = minf(1.0, _spread_t + delta / SPREAD_TIME)
	_march_t = minf(1.0, _march_t + delta / MARCH_TIME)
	var pan := 0.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		pan += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		pan -= 1.0
	var m := get_local_mouse_position()
	if Rect2(Vector2.ZERO, VIEW).has_point(m) and m.y > 20.0 and m.y < 320.0:
		if m.x < 10.0:
			pan -= 1.0
		elif m.x > VIEW.x - 10.0:
			pan += 1.0
	if pan != 0.0:
		_scroll_to = clampf(_scroll_to + pan * 420.0 * delta, 0.0, _max_scroll())
	scroll = lerpf(scroll, _scroll_to, minf(1.0, delta * 8.0))
	hover = region_at_px(m) if m.y > 18.0 and m.y < 318.0 and not still else -1
	queue_redraw()


# ---------------------------------------------------------------- baking the land


func _bake() -> void:
	var w := kingdom.w
	var h := kingdom.h
	var cells := kingdom.cells
	var rng := RandomNumberGenerator.new()
	rng.seed = kingdom.seed_used
	var n := kingdom.regions.size()
	var furrow := PackedInt32Array()
	for id in n:
		furrow.append(rng.randi_range(0, 1))
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var masks: Array[Image] = []
	for id in n:
		masks.append(Image.create(w, h, false, Image.FORMAT_RGBA8))
	var inner: Array[PackedInt32Array] = []  # cells away from borders, for decorations
	inner.resize(n)
	for y in h:
		for x in w:
			var i := y * w + x
			var id := cells[i]
			if id < 0:
				img.set_pixel(x, y, _barrier(id, x, y, cells, w, h))
				continue
			var edge := (x + 1 < w and cells[i + 1] != id) or (y + 1 < h and cells[i + w] != id)
			if edge and (x + 1 >= w or cells[i + 1] >= 0) and (y + 1 >= h or cells[i + w] >= 0):
				img.set_pixel(x, y, BORDER)
				continue
			var land: String = kingdom.regions[id]["land"]
			img.set_pixel(x, y, _ground(land, furrow[id], x, y))
			masks[id].set_pixel(x, y, Color.WHITE)
			if x > 1 and y > 3 and x < w - 2 and y < h - 1:
				inner[id].append(i)
	_peaks(img, rng)
	for id in n:
		_decorate(img, id, str(kingdom.regions[id]["land"]), inner[id], rng)
	_base = ImageTexture.create_from_image(img)
	_masks.clear()
	for m in masks:
		_masks.append(ImageTexture.create_from_image(m))
	_bake_roads(rng)


## Rivers ripple, bridges are planks, the ridge is rock, gorges are dark cracks.
func _barrier(v: int, x: int, y: int, cells: PackedInt32Array, w: int, h: int) -> Color:
	var hsh := ((x * 73856093) ^ (y * 19349663)) & 0xffff
	var c := BORDER
	match v:
		Kingdom.WATER:
			c = WATER[1] if (x + y * 2) % 9 == 0 and hsh % 3 == 0 else WATER[0]
		Kingdom.BRIDGE:
			var water_above := y > 0 and cells[(y - 1) * w + x] == Kingdom.WATER
			var water_below := y + 1 < h and cells[(y + 1) * w + x] == Kingdom.WATER
			c = ROAD if x % 2 == 0 else ROAD.darkened(0.15)  # the planks
			if water_above or water_below:
				c = ROAD_EDGE  # the rails
		Kingdom.ROCK:
			c = ROCK[2] if hsh % 7 == 0 else (ROCK[1] if hsh % 13 == 0 else ROCK[0])
		Kingdom.RAVINE:
			c = RAVINE[0] if hsh % 5 != 0 else RAVINE[1]
	return c


## Little peaks over the ridge: a lit and a shaded side, snow on the top.
func _peaks(img: Image, rng: RandomNumberGenerator) -> void:
	for k in 900:
		var x := rng.randi_range(2, kingdom.w - 4)
		var y := rng.randi_range(5, kingdom.h - 2)
		if kingdom.barrier_at(Vector2i(x, y)) != Kingdom.ROCK:
			continue
		if kingdom.barrier_at(Vector2i(x - 3, y)) != Kingdom.ROCK:
			continue
		if kingdom.barrier_at(Vector2i(x + 3, y)) != Kingdom.ROCK:
			continue
		var s := rng.randi_range(3, 5)
		for dy in s:
			for dx in range(-dy, dy + 1):
				var c: Color = ROCK[1] if dx < 0 else ROCK[2]
				if dy <= 1:
					c = ROCK[3]
				img.set_pixel(x + dx, y - s + dy, c)


## The ground of one cell: 0 base, 1 light, 2 dark shade of the land's palette.
func _ground(l: String, f: int, x: int, y: int) -> Color:
	var hsh := ((x * 73856093) ^ (y * 19349663)) & 0xffff
	var shade := 0
	match l:
		"field":  # furrows
			var k := (x + y) if f == 0 else (x - y + 1000)
			shade = 1 if k % 3 == 0 else (2 if k % 3 == 1 and hsh % 5 == 0 else 0)
		"meadow":  # grass tufts and a few flowers
			shade = 1 if hsh % 41 == 0 else (2 if hsh % 6 == 0 else 0)
		"hills":  # contour bands
			var band := (y + int(sin(x * 0.18) * 3.0)) % 7
			shade = 1 if band == 0 else (2 if band == 1 else 0)
		"forest":
			shade = 2 if hsh % 9 == 0 else 0
	return LAND[l][shade]


## Trees in woods (and a few elsewhere), houses round the settlements, graves at the start.
func _decorate(
	img: Image, id: int, l: String, inner: PackedInt32Array, rng: RandomNumberGenerator
) -> void:
	if inner.is_empty():
		return
	var w := kingdom.w
	var center: Vector2 = kingdom.regions[id]["at"]
	var trees := inner.size() / 14 if l == "forest" else inner.size() / 260
	for k in trees:
		var c := inner[rng.randi_range(0, inner.size() - 1)]
		var p := Vector2i(c % w, c / w)
		if Vector2(p).distance_to(center) > 9.0 and _fits(id, p, Vector2i(3, 4)):
			_tree(img, p, l)
	var t: String = kingdom.regions[id]["type"]
	var houses := {"battle": 3, "elite": 2, "capital": 7, "camp": 0, "event": 0, "shop": 1}
	for k in int(houses.get(t, 0)):
		for attempt in 8:
			var off := Vector2(rng.randf_range(-16, 16), rng.randf_range(-12, 12))
			if off.length() < 10.0:
				continue
			var p := Vector2i(center + off)
			if _fits(id, p, Vector2i(6, 5)):
				_house(img, p, GOLD.darkened(0.3) if t == "capital" else Color("#7a4a34"))
				break
	if t in ["elite", "capital"]:
		for k in 4 if t == "capital" else 1:
			var off := Vector2.from_angle(k * TAU / 4.0 + 0.6) * 13.0
			var p := Vector2i(center + off)
			if _fits(id, p, Vector2i(4, 8)):
				_tower(img, p)
	_details(img, id, l, t, inner, rng)
	if t == "start":
		for k in 6:
			var c := inner[rng.randi_range(0, inner.size() - 1)]
			var p := Vector2i(c % w, c / w)
			if Vector2(p).distance_to(center) > 8.0 and _fits(id, p, Vector2i(2, 3)):
				img.fill_rect(Rect2i(p + Vector2i(0, -2), Vector2i(2, 3)), Color("#8a8a92"))
				img.set_pixel(p.x, p.y - 2, Color("#a4a4ac"))


## PT-22 (#90): more to look at — windmills and haystacks in fields, sheep and ponds on meadows,
## rocks on hills, graves round a crypt, tents at a camp, a chimney at a forge.
func _details(
	img: Image, id: int, l: String, t: String, inner: PackedInt32Array, rng: RandomNumberGenerator
) -> void:
	var w := kingdom.w
	var center: Vector2 = kingdom.regions[id]["at"]
	var spot := func(size: Vector2i, near := 0.0) -> Vector2i:
		for attempt in 10:
			var c := inner[rng.randi_range(0, inner.size() - 1)]
			var p := Vector2i(c % w, c / w)
			if near > 0.0:
				p = Vector2i(
					center + Vector2(rng.randf_range(-near, near), rng.randf_range(-near, near))
				)
			if Vector2(p).distance_to(center) > 9.0 and _fits(id, p, size):
				return p
		return Vector2i(-1, -1)
	match l:
		"field":
			if rng.randf() < 0.6:
				_put(img, spot.call(Vector2i(5, 8)), "windmill")
			for k in 2:
				_put(img, spot.call(Vector2i(3, 3)), "hay")
		"meadow":
			for k in rng.randi_range(2, 4):
				_put(img, spot.call(Vector2i(2, 2)), "sheep")
			if rng.randf() < 0.4:
				_put(img, spot.call(Vector2i(6, 3)), "pond")
		"hills":
			for k in 3:
				_put(img, spot.call(Vector2i(3, 2)), "rock")
	match t:
		"crypt":
			for k in 4:
				_put(img, spot.call(Vector2i(2, 3), 14.0), "grave")
		"camp":
			for k in 2:
				_put(img, spot.call(Vector2i(5, 4), 14.0), "tent")
		"forge":
			_put(img, spot.call(Vector2i(4, 7), 12.0), "chimney")


func _put(img: Image, p: Vector2i, what: String) -> void:
	if p.x < 1 or p.y < 9 or p.x > img.get_width() - 8 or p.y >= img.get_height():
		return  # PT-30: a windmill at the top edge wrote off the image (seeds 21, 42)
	match what:
		"windmill":
			img.fill_rect(Rect2i(p.x, p.y - 5, 3, 6), Color("#a39272"))
			img.set_pixel(p.x + 1, p.y, Color("#3b3128"))
			for k in 3:
				img.set_pixel(p.x - 1 + k * 2, p.y - 8 + k, Color("#e6e0d0"))
				img.set_pixel(p.x + 3 - k * 2, p.y - 8 + k, Color("#e6e0d0"))
		"hay":
			img.fill_rect(Rect2i(p.x, p.y - 2, 3, 2), Color("#c9a85a"))
			img.set_pixel(p.x + 1, p.y - 3, Color("#d8bc70"))
		"sheep":
			img.fill_rect(Rect2i(p.x, p.y - 1, 2, 1), Color("#e6e0d0"))
			img.set_pixel(p.x + 2, p.y - 1, Color("#3b3128"))
		"pond":
			img.fill_rect(Rect2i(p.x, p.y - 2, 6, 2), WATER[0])
			img.fill_rect(Rect2i(p.x + 1, p.y - 3, 4, 1), WATER[1])
		"rock":
			img.fill_rect(Rect2i(p.x, p.y - 1, 3, 2), ROCK[0])
			img.set_pixel(p.x + 1, p.y - 2, ROCK[1])
		"grave":
			img.fill_rect(Rect2i(p.x, p.y - 2, 2, 3), Color("#8a8a92"))
			img.set_pixel(p.x, p.y - 3, Color("#a4a4ac"))
		"tent":
			for k in 4:
				img.fill_rect(Rect2i(p.x + 2 - k / 2, p.y - 3 + k, 1 + k, 1), Color("#b98a3e"))
			img.set_pixel(p.x + 2, p.y, Color("#3b3128"))
		"chimney":
			img.fill_rect(Rect2i(p.x, p.y - 5, 3, 6), Color("#5d5d66"))
			img.set_pixel(p.x + 1, p.y - 6, Color("#e0873a"))
			img.set_pixel(p.x + 2, p.y - 8, Color("#8a8a92"))
			img.set_pixel(p.x + 1, p.y - 9, Color("#8a8a92"))


## Whether a w×h patch with its bottom-left at p lies wholly inside region id.
func _fits(id: int, p: Vector2i, size: Vector2i) -> bool:
	for dy in size.y:
		for dx in size.x:
			if kingdom.region_at(p + Vector2i(dx - 1, -dy)) != id:
				return false
	return true


func _tree(img: Image, p: Vector2i, l: String) -> void:
	var pal: Array = LAND["forest"]
	var dark: Color = pal[2] if l == "forest" else Color("#3a4634")
	img.fill_rect(Rect2i(p.x - 1, p.y - 3, 3, 2), dark)
	img.set_pixel(p.x, p.y - 4, dark)
	img.set_pixel(p.x, p.y - 3, pal[1])
	img.set_pixel(p.x, p.y, Color("#3b3128"))
	img.set_pixel(p.x, p.y - 1, Color("#3b3128"))


func _house(img: Image, p: Vector2i, roof: Color) -> void:
	img.fill_rect(Rect2i(p.x - 1, p.y - 4, 5, 2), roof)
	img.fill_rect(Rect2i(p.x, p.y - 5, 3, 1), roof.darkened(0.2))
	img.fill_rect(Rect2i(p.x - 1, p.y - 2, 5, 3), Color("#a39272"))
	img.set_pixel(p.x + 1, p.y, Color("#3b3128"))
	img.set_pixel(p.x + 1, p.y - 1, Color("#3b3128"))


func _tower(img: Image, p: Vector2i) -> void:
	img.fill_rect(Rect2i(p.x - 1, p.y - 6, 4, 7), Color("#8a8580"))
	img.fill_rect(Rect2i(p.x - 1, p.y - 7, 1, 1), Color("#8a8580"))
	img.fill_rect(Rect2i(p.x + 2, p.y - 7, 1, 1), Color("#8a8580"))
	img.fill_rect(Rect2i(p.x, p.y - 4, 2, 2), Color("#3b3128"))


## Roads along the ways between regions: a gentle curve; across a river or through the pass
## nearly straight, so it meets its bridge.
func _bake_roads(rng: RandomNumberGenerator) -> void:
	_roads.clear()
	_road_ends.clear()
	for a in kingdom.regions.size():
		for b in kingdom.regions[a]["near"]:
			if b < a:
				continue
			var pts := PackedVector2Array([_center(a)])
			for g in kingdom.gaps_between(a, b):  # over the bridge, through the pass
				pts.append(g * _px)
			pts.append(_center(b))
			var line := PackedVector2Array()
			for i in pts.size() - 1:
				var p := pts[i]
				var q := pts[i + 1]
				var mid := (p + q) * 0.5 + (q - p).orthogonal() * rng.randf_range(-0.12, 0.12)
				for k in 13:
					if k == 12 and i < pts.size() - 2:
						continue
					var s := k / 12.0
					line.append(p.lerp(mid, s).lerp(mid.lerp(q, s), s).round())
			_roads.append(line)
			_road_ends.append(Vector2i(a, b))


# ---------------------------------------------------------------- drawing


func _center(id: int) -> Vector2:
	return (kingdom.regions[id]["at"] as Vector2) * _px


func _text(p: Vector2, s: String, size: int, c: Color) -> void:
	draw_string(_font, p + Vector2(0, size), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


func _text_w(s: String, size: int) -> float:
	return _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func _draw() -> void:
	if kingdom == null or _base == null:
		return
	draw_rect(Rect2(Vector2.ZERO, VIEW), EDGE)
	draw_set_transform(Vector2(-roundf(scroll), 0.0))
	var full := Rect2(0, 0, kingdom.w * _px, kingdom.h * _px)
	draw_texture_rect(_base, full, false)
	for id in kingdom.regions.size():
		if not kingdom.regions[id]["owned"]:
			continue
		var a := 0.58
		if id == _spread_id:
			a *= _spread_t
		draw_texture_rect(_masks[id], full, false, Color(STAIN, a))
		draw_texture_rect(_masks[id], full, false, Color(GLOW, 0.05 + 0.03 * sin(_t * 2.0 + id)))
	if kingdom.can_attack(hover):
		draw_texture_rect(_masks[hover], full, false, Color(1, 1, 1, 0.1))
	_draw_roads()
	if _spread_t < 1.0:
		var r := 8.0 + 46.0 * _spread_t
		draw_arc(_center(_spread_id), r, 0.0, TAU, 32, Color(GLOW, 1.0 - _spread_t), 2.0)
	for id in kingdom.regions.size():
		_draw_region(id)
	_draw_figure()
	draw_set_transform(Vector2.ZERO)
	_draw_edges()
	_panel(Rect2(6, 4, 628, 13))
	_text(Vector2(11, 7), status, 5, BONE)
	_draw_legend()
	if keys != "":
		_text(Vector2(8, 350), keys, 5, BONE_DIM)
	if hover >= 0:
		_card(hover)
	if _toast_t > 0.0:
		var tw := _text_w(_toast, 6)
		var box := Rect2(320 - tw * 0.5 - 8, 22, tw + 16, 14)
		_panel(box)
		_text(box.position + Vector2(8, 4), _toast, 6, GLOW)


func _panel(r: Rect2) -> void:
	Frame.chip(self, r, "parchment")  # PT-26 (#109): the map is parchment


## Chevrons at the sides while more of the map lies that way.
func _draw_edges() -> void:
	var a := 0.55 + 0.35 * sin(_t * 3.0)
	if scroll > 2.0:
		var p := Vector2(6, 170)
		draw_colored_polygon(
			PackedVector2Array([p + Vector2(6, -8), p, p + Vector2(6, 8)]), Color(BONE, a)
		)
	if scroll < _max_scroll() - 2.0:
		var p := Vector2(634, 170)
		draw_colored_polygon(
			PackedVector2Array([p + Vector2(-6, -8), p, p + Vector2(-6, 8)]), Color(BONE, a)
		)


## What the badges mean, along the bottom.
func _draw_legend() -> void:
	var x := 8.0
	var widths: Array[float] = []
	var total := 0.0
	for e in LEGEND:
		var wd := 14.0 + _text_w(str(e[1]), 5) + 10.0
		widths.append(wd)
		total += wd
	_panel(Rect2(4, 326, total + 8, 19))
	for i in LEGEND.size():
		_badge(str(LEGEND[i][0]), Vector2(x + 7, 336), 1.0, 0.6)
		_text(Vector2(x + 16, 333), str(LEGEND[i][1]), 5, BONE)
		x += widths[i]


func _draw_roads() -> void:
	for k in _roads.size():
		draw_polyline(_roads[k], ROAD_EDGE, 3.0)
	for k in _roads.size():
		draw_polyline(_roads[k], ROAD, 1.0)
	for k in _roads.size():  # the roads the army can take now glow
		var e := _road_ends[k]
		var open := (
			(e.x == kingdom.here and kingdom.can_attack(e.y))
			or (e.y == kingdom.here and kingdom.can_attack(e.x))
		)
		if open:
			draw_polyline(_roads[k], Color(GLOW, 0.5 + 0.3 * sin(_t * 4.0)), 1.0)


func _draw_region(id: int) -> void:
	var r: Dictionary = kingdom.regions[id]
	var p := _center(id).round()
	var owned: bool = r["owned"]
	var open := kingdom.can_attack(id)
	if open:  # a target: a soft pulsing ring
		var a := 0.5 + 0.35 * sin(_t * 4.0 + id)
		draw_arc(p, 15.0, 0.0, TAU, 24, Color(GLOW, a), 1.0)
	var behind := not owned and kingdom.behind(id)
	_badge(str(r["type"]), p, 0.55 if owned else (0.35 if behind else 1.0), 1.0)
	if behind:
		return
	if owned or not kingdom.is_battle(id):
		return
	var n := "%d" % kingdom.defenders(id)
	var c := GOLD if r["type"] == "capital" else WARM
	var tp := p + Vector2(-_text_w(n, 5) * 0.5, 12)
	draw_rect(Rect2(tp - Vector2(1, 1), Vector2(_text_w(n, 5) + 2, 7)), Color(EDGE, 0.7))
	_text(tp, n, 5, c if open else Color(c, 0.7))


## The necromancer's figure where the army stands, marching in after a conquest.
func _draw_figure() -> void:
	var to := _center(kingdom.here) + Vector2(-15, 6)
	var at := to
	if _march_t < 1.0 and _from >= 0:
		var s := _march_t * _march_t * (3.0 - 2.0 * _march_t)
		at = (_center(_from) + Vector2(-15, 6)).lerp(to, s) - Vector2(0, sin(s * PI) * 6.0)
	at = at.round()
	draw_rect(Rect2(at + Vector2(-4, -1), Vector2(8, 2)), Color(EDGE, 0.6))
	var src := Rect2(0, int(_rows.get("necromancer", 0)) * 16, 16, 16)
	draw_texture_rect_region(_atlas, Rect2(at - Vector2(8, 16), Vector2(16, 16)), src)
	draw_rect(Rect2(at + Vector2(4, -15), Vector2(2, 2)), Color(GLOW, 0.6 + 0.4 * sin(_t * 3.0)))


## A place's picture (PT-22, #90: assets/sprites/places.png, art/sprites/make_places.py) over a
## soft shadow, two frames — a fire flickers, a crypt glows, sparks fly. `s` scales it (the legend
## draws them smaller), `a` fades it (owned, or behind the army).
func _badge(t: String, p: Vector2, a: float, s: float) -> void:
	if not _place_rows.has(t):
		return
	var size := 24.0 * s
	draw_circle(p + Vector2(0, 8) * s, 9.0 * s, Color(EDGE, 0.35 * a))
	var frame := int(_t * 2.0 + p.x * 0.01) % 2
	var src := Rect2(frame * 24, int(_place_rows[t]) * 24, 24, 24)
	var dst := Rect2((p - Vector2(size, size) * 0.5).round(), Vector2(size, size))
	draw_texture_rect_region(_places, dst, src, Color(1, 1, 1, a))


## The card under the mouse: name, kind of place, its land and formation, who defends it.
func _card(id: int) -> void:
	var r: Dictionary = kingdom.regions[id]
	var t := str(r["type"])
	var lines: Array[String] = [str(r["name"]), str(kingdom.cfg["titles"][t])]
	var land := ""
	var extra: Array[String] = []
	if kingdom.is_battle(id):
		land = "Местность: " + Terrain.line(str(r["terrain"]))
		extra = kingdom.battle_lines(id)
		if army_power > 0 and not r["owned"]:  # PT-33 (#153): how it weighs against the army
			extra.push_front("Мощь %d против вашей %d" % [kingdom.power(id), army_power])
	var g := kingdom.garrison(id) if kingdom.is_battle(id) else {}
	var shown: Array[String] = []
	for k in KIND_ORDER:
		if int(g.get(k, 0)) > 0:
			shown.append(k)
	var note := ""
	if r["owned"]:
		note = "Ваша земля"
	elif kingdom.behind(id):
		note = "Позади: назад пути нет"
	elif not kingdom.can_attack(id):
		note = "Далеко: идти можно только по дороге от армии"
	var w := maxf(_text_w(lines[0], 6), _text_w(lines[1], 5))
	w = maxf(w, _text_w(land, 5))
	for e in extra:
		w = maxf(w, _text_w(e, 5))
	w = maxf(w, shown.size() * 26.0)
	w = maxf(w, _text_w(note, 5)) + 16.0
	var hgt := 30.0 + (10.0 if land != "" else 0.0) + extra.size() * 9.0
	hgt += (24.0 if not shown.is_empty() else 0.0) + (10.0 if note != "" else 0.0)
	var at := get_local_mouse_position() + Vector2(12, 10)
	at.x = minf(at.x, 640.0 - w - 4.0)
	at.y = minf(at.y, 360.0 - hgt - 4.0)
	var box := Rect2(at, Vector2(w, hgt))
	Frame.panel(self, box, "parchment")
	_text(at + Vector2(8, 6), lines[0], 6, BONE)
	_text(at + Vector2(8, 17), lines[1], 5, GOLD if t in ["capital", "treasure"] else BONE_DIM)
	var y := at.y + 28.0
	if land != "":
		_text(Vector2(at.x + 8, y), land, 5, GLOW)
		y += 10.0
	for e in extra:
		var ec := GOLD if e.begins_with("Цель") else BONE
		if e.begins_with("Мощь"):  # PT-33: warm when it outweighs the army, red at half again
			var ratio := float(kingdom.power(id)) / maxf(1.0, float(army_power))
			ec = GLOW if ratio <= 1.0 else (WARM if ratio <= 1.5 else Color("#ef6a5e"))
		_text(Vector2(at.x + 8, y), e, 5, ec)
		y += 9.0
	for i in shown.size():
		var k := shown[i]
		var src := Rect2(0, int(_rows.get(k, 0)) * 16, 16, 16)
		var x := at.x + 8.0 + i * 26.0
		draw_texture_rect_region(_atlas, Rect2(Vector2(x, y).round(), Vector2(16, 16)), src)
		var cnt := "%d" % int(g[k])
		_text(Vector2(x + 15, y + 9), cnt, 5, GOLD if k == "priest" else BONE)
	if note != "":
		_text(Vector2(at.x + 8, box.end.y - 10), note, 5, BONE_DIM)
