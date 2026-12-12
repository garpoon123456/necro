class_name HarvestScreen
extends Control
## M04 «После боя»: bodies → souls, the army against its limit, and the undead to buy.
## LMB on a row — buy one, RMB — take back one bought here; «Дальше» or Enter — next battle.
## PT-20 (#77): the gold button on a row's right buys the type's next upgrade (RunRewards).
## Reads and changes an ArmyRun; the owner decides what «next» does.
## PT-25 (#103): no clicks for GUARD seconds after it opens and until the button is let go —
## the battle's last lightning clicks buy nothing.
## PT-31 (#138): the button by the army's line buys places for souls (RMB — back, this screen).

const BONE := Color("#d1ba8c")
const BONE_DIM := Color("#9c8763")
const GLOW := Color("#4ff0d0")
const GOLD := Color("#e8c15a")
const EDGE := Color("#1a1b26")
const BOX := Rect2(120, 58, 400, 226)
const ROW_H := 26.0
const SOUL_AT := Vector2(452, 85)  ## where souls fly to: the total, top right of BOX
const NAMES := {
	"skeleton_warrior": "Скелет-воин",
	"skeleton_archer": "Скелет-лучник",
	"zombie": "Зомби",
	"bone_rider": "Костяной всадник",
	"bone_knight": "Костяной рыцарь",
	"ghost": "Призрак",
	"ghoul": "Гуль",
	"banshee": "Банши",
	"abomination": "Поганище",
	"bone_mage": "Костяной маг",
}
const FILL_DELAY := 0.0  ## the screen opens as the sparks arrive
const FILL_TIME := 0.8
const GUARD := 0.6

var run: ArmyRun
var rewards: RunRewards  ## PT-20: the gold and the types' upgrades (null in the M04 gym)
var tiers := {}  ## PT-23: type → upgrades bought, for the sprites
var extra := ""  ## one more line under the army: the owner's news (M06 gold, a new level)
var tuning: BattleTuning  ## PT-12: for the unit cards (health and damage as in battle)
var _font: Font
var _atlas: Texture2D
var _rows: Dictionary
var _t := 0.0
var _last := false
var _armed := false
var _pop := {}  ## kind → time of the last purchase, for a small bounce
var _places_now := 0  ## place lots bought on this screen (only they can be sold back)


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


## `last` — this was the act's last battle: the button says so.
func open(p_run: ArmyRun, last := false) -> void:
	run = p_run
	_last = last
	_t = 0.0
	_armed = false
	_pop.clear()
	_places_now = 0
	visible = true


func _process(delta: float) -> void:
	if visible:
		_t += delta
		if _t >= GUARD and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_armed = true
		queue_redraw()


## Two columns of hiring rows (six undead types fit, M06).
func row_rect(i: int) -> Rect2:
	var col_w := (BOX.size.x - 20.0) * 0.5
	var at := BOX.position + Vector2(8 + (i % 2) * (col_w + 4.0), 58 + (i / 2) * ROW_H)
	return Rect2(at, Vector2(col_w, ROW_H - 3))


## The upgrade button on a row: its right half's lower line.
func up_rect(i: int) -> Rect2:
	var r := row_rect(i)
	return Rect2(r.end.x - 62.0, r.position.y + 11.0, 58.0, 10.0)


func next_rect() -> Rect2:
	return Rect2(BOX.end - Vector2(128, 24), Vector2(120, 16))


func places_rect() -> Rect2:
	return Rect2(BOX.end.x - 132.0, BOX.position.y + 36.0, 124.0, 12.0)


## A click on the screen: "next", the kind bought or taken back, or "".
func click(at: Vector2, right: bool) -> String:
	if not _armed or next_rect().has_point(at):
		return "next" if _armed else ""
	if places_rect().has_point(at):
		return _click_places(right)
	for i in run.known.size():
		if rewards != null and not right and up_rect(i).has_point(at):
			var kind := run.known[i]
			if rewards.upgrade(kind):
				Sfx.play("level", -4.0)
				_pop[kind] = _t
				return "up " + kind
			Sfx.play("deny", -8.0)
			return ""
		if row_rect(i).has_point(at):
			var n := run.known[i]
			var ok := run.unbuy(n) if right else run.buy(n)
			if ok:
				Sfx.play("thud" if right else "bones")
				_pop[n] = _t
				return n
	return ""


## PT-31 (#138): left buys places for souls, right sells back a lot bought on this screen.
func _click_places(right: bool) -> String:
	if right and _places_now > 0 and run.buy_places(true):
		_places_now -= 1
		Sfx.play("thud")
		return "places back"
	if not right and run.buy_places():
		_places_now += 1
		Sfx.play("bones")
		return "places"
	Sfx.play("deny", -8.0)
	return ""


func _text(p: Vector2, s: String, size: int, c: Color) -> void:
	draw_string(_font, p + Vector2(0, size), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


func _text_w(s: String, size: int) -> float:
	return _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func _draw() -> void:
	if run == null:
		return
	Frame.panel(self, BOX, "marble", 1)  # PT-26 (#109): the hiring is grave marble
	var x := BOX.position.x + 10.0
	var y := BOX.position.y + 8.0
	_text(Vector2(x, y), "После боя: %s" % run.title(), 6, BONE)
	# souls count up while the sparks fly in
	var fill := clampf((_t - FILL_DELAY) / FILL_TIME, 0.0, 1.0)
	var shown := run.souls - int(round(run.gain * (1.0 - fill)))
	_text(Vector2(x, y + 16), "Тела %d   души +%d" % [run.bodies, run.gain], 5, BONE)
	var total := "%d" % shown
	var tw := _text_w(total, 6)
	_text(SOUL_AT - Vector2(tw * 0.5, 3), total, 6, GLOW)
	_soul_icon(SOUL_AT + Vector2(tw * 0.5 + 4.0, -1.0), 1.0)
	var roster := UnitPower.roster()  # PT-33 (#153): the army's power, upgrades counted
	if rewards != null:
		roster = rewards.unit_roster(roster)
	var power := "Мощь армии %d" % UnitPower.army(run.army, roster)
	_text(Vector2(x + 150.0, y + 16), power, 5, Color("#f4ead2"))
	var army_line := "Армия %d / %d" % [run.size(), run.limit]
	_text(Vector2(x, y + 30), army_line, 5, BONE)
	var info := "  встали %d" % run.risen
	var grew := int(run.cfg["limit_per_win"])  # PT-31 (#138): the win's own places too
	grew += int(rewards.cfg["win"].get("auto_limit", 0)) if rewards != null else 0
	if grew > 0:
		info += " · лимит +%d" % grew
	var ix := x + _text_w(army_line, 5)
	_text(Vector2(ix, y + 30), info, 5, BONE_DIM)
	if run.lost > 0:  # banished by priests — the only real loss, in holy gold
		_text(Vector2(ix + _text_w(info, 5), y + 30), " · изгнано %d" % run.lost, 5, GOLD)
	if rewards != null:
		var g := "Золото %d" % rewards.gold
		_text(Vector2(BOX.end.x - 140.0 - _text_w(g, 5), y + 30), g, 5, GOLD)
	_places_button()
	if extra != "":
		_text(Vector2(x, y + 40), extra, 5, GOLD)
	for i in run.known.size():
		_row(i, run.known[i])
	var note := "Души — новые бойцы; золото — улучшить вид (кнопка справа в строке)"
	if rewards == null:
		note = "Души — новые бойцы и места в армии"
	_text(Vector2(x, BOX.end.y - 40), note, 5, BONE_DIM)
	_text(Vector2(x, BOX.end.y - 19), "ЛКМ +1   ПКМ -1", 5, BONE_DIM)
	var mouse := get_local_mouse_position()
	for i in run.known.size():
		if rewards != null and up_rect(i).has_point(mouse):
			var at := Vector2(BOX.end.x + 4.0, row_rect(i).position.y - 20.0)
			UnitInfo.draw_card(self, at, _up_card(run.known[i]))
		elif tuning != null and row_rect(i).has_point(mouse):
			var card := UnitInfo.unit_card(run.known[i], tuning)
			UnitInfo.draw_card(self, Vector2(BOX.end.x + 4.0, row_rect(i).position.y - 20.0), card)
	var nr := next_rect()
	Frame.button(self, nr, true, nr.has_point(get_local_mouse_position()), GLOW, "marble")
	var label := "Завершить акт" if _last else "Дальше  Enter"
	_text(nr.position + Vector2((nr.size.x - _text_w(label, 5)) * 0.5, 5), label, 5, GLOW)


func _row(i: int, n: String) -> void:
	var r := row_rect(i)
	var ok := run.can_buy(n)
	var hover := r.has_point(get_local_mouse_position())
	draw_rect(r, Color(GLOW, 0.12) if hover and ok else Color(EDGE, 0.6))
	var bounce := 0.0
	if _pop.has(n):
		bounce = maxf(0.0, 1.0 - (_t - float(_pop[n])) * 6.0) * 2.0
	var src := Rect2(0, UnitInfo.sprite_row(_rows, n, tiers) * 16, 16, 16)
	var dst := Rect2((r.position + Vector2(4, 4 - bounce)).round(), Vector2(16, 16))
	draw_texture_rect_region(_atlas, dst, src)
	var c := BONE if ok else BONE_DIM
	_text(r.position + Vector2(26, 4), str(NAMES.get(n, n)), 5, c)
	var tier := Rarity.of({"kind": "unit", "id": n})  # PT-33: the rarity's gems after the name
	var gx := r.position.x + 26.0 + _text_w(str(NAMES.get(n, n)), 5) + 6.0
	gx += (Rarity.TIERS.find(tier)) * 3.5
	Rarity.gems(self, Vector2(gx, r.position.y + 6.0), tier, 1.0 if ok else 0.5)
	var cost := "%d" % run.cost(n)
	var cost_c := GLOW if run.souls >= run.cost(n) else BONE_DIM
	_text(r.position + Vector2(26, 13), cost, 5, cost_c)
	_soul_icon(r.position + Vector2(26 + _text_w(cost, 5) + 3.0, 15), 1.0 if ok else 0.5)
	var places := run.places(n)
	if places > 1:  # PT-28 (#122): a pip per place it takes in the army
		var px := r.position.x + 26.0 + _text_w(cost, 5) + 14.0
		for k in places:
			draw_rect(Rect2(px + k * 4.0, r.position.y + 14.0, 3.0, 4.0), Color(c, 0.8))
	var have := "×%d" % int(run.army.get(n, 0))
	var got := int(run.bought.get(n, 0))
	if got > 0:
		have += " (+%d)" % got
	_text(
		r.position + Vector2(r.size.x - 6 - _text_w(have, 5), 4), have, 5, BONE if got else BONE_DIM
	)
	if rewards != null:
		_up_button(i, n)


## PT-31 (#138): «+5 мест · 30» and a soul — the army's limit for souls.
func _places_button() -> void:
	var b := places_rect()
	var price := run.place_price()
	var ok := run.souls >= price
	var hover := b.has_point(get_local_mouse_position())
	Frame.button(self, b, ok, hover, GLOW, "marble", 1.0 if ok else 0.6)
	var n := int(run.cfg.get("places", {"n": 5})["n"])
	var label := "+%d мест · %d" % [n, price]
	var lx := b.position.x + (b.size.x - _text_w(label, 5) - 6.0) * 0.5
	_text(Vector2(lx, b.position.y + 3), label, 5, GLOW if ok else BONE_DIM)
	_soul_icon(Vector2(lx + _text_w(label, 5) + 3.0, b.position.y + 5), 1.0 if ok else 0.5)


## The gold button: a pip per upgrade (gold — bought) and the next one's price.
func _up_button(i: int, n: String) -> void:
	var b := up_rect(i)
	var tiers: Array = rewards.cfg["unit_ups"].get(n, [])
	if tiers.is_empty():
		return
	var lv := int(rewards.unit_ups.get(n, 0))
	var up := rewards.up_next(n)
	var ok := not up.is_empty() and rewards.gold >= int(up["price"])
	var hover := b.has_point(get_local_mouse_position())
	draw_rect(b, Color(GOLD, 0.25) if hover and ok else Color(EDGE, 0.8))
	for k in tiers.size():
		var pip := Rect2(b.position + Vector2(3 + k * 5, 3), Vector2(3, 4))
		draw_rect(pip, GOLD if k < lv else Color(BONE_DIM, 0.5))
	var label := "%d з" % int(up["price"]) if not up.is_empty() else "всё"
	var c := GOLD if ok else BONE_DIM
	_text(Vector2(b.end.x - 3 - _text_w(label, 5), b.position.y + 2), label, 5, c)


func _up_card(n: String) -> Dictionary:
	var up := rewards.up_next(n)
	var lv := int(rewards.unit_ups.get(n, 0))
	if up.is_empty():
		return {"title": str(NAMES.get(n, n)), "lines": ["Все улучшения куплены"], "c": GOLD}
	var lines: Array[String] = [
		str(up["text"]), "Цена %d золота (есть %d)" % [int(up["price"]), rewards.gold]
	]
	var title := (
		"%s: %s (%d/%d)"
		% [NAMES.get(n, n), up["title"], lv + 1, (rewards.cfg["unit_ups"][n] as Array).size()]
	)
	return {"title": title, "lines": lines, "c": GOLD}


## A small teal soul: a diamond of pixels.
func _soul_icon(p: Vector2, a: float) -> void:
	var c := Color(GLOW, a)
	draw_rect(Rect2(p + Vector2(1, 0), Vector2(1, 1)), c)
	draw_rect(Rect2(p + Vector2(0, 1), Vector2(3, 1)), c)
	draw_rect(Rect2(p + Vector2(1, 2), Vector2(1, 1)), c)
