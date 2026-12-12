class_name ArmyPlacement
extends RefCounted
## PT-27 (#115): before a battle the player places the undead by hand — ArmyLayout's blocks, one a
## kind: drag a block to move it, its top or bottom edge (or the wheel over it) for a wider or a
## narrower front, the knob on its front to bend it (the middle ahead — a wedge, the ends — a
## crescent); PT-29 (#127): a right click halves a block, a block dropped on another of its kind
## joins it. PT-28 (#124): one row under the field — the formations with how near the army stands
## to each, «Как советуют», the preparation (the bribe, «Запугать», a challenge), «Осмотр», «В бой»;
## what a button means shows over it while the mouse is on it.

enum { NONE, TAKEN, MOVED, DONE }

const GLOW := Color("#4ff0d0")
const GOLD := Color("#e8c15a")
const BONE := Color("#d1ba8c")
const BONE_DIM := Color("#9c8763")
const SHADOW := Color(0.08, 0.08, 0.11, 0.85)
const PANEL := Rect2(4, 336, 632, 20)  ## the spells' place: they wait for the battle

var layout := {}  ## block key (a kind, "kind#2" split off it) → block, changed in place
var kinds := {}  ## kind → its units on the field
var counts := {}  ## block key → its units (recount)
var advise_rect := Rect2()  ## «Как советуют» as last drawn
var look_rect := Rect2()  ## «Осмотр»
var go_rect := Rect2()  ## «В бой»
var ritual_rects: Array[Rect2] = []
var ritual_ids: Array[String] = []
var _hover := ""
var _drag := ""
var _mode := ""  ## move | front | bend
var _grab := Vector2.ZERO
var _tip := {}  ## the card of the button under the mouse, drawn over it
var _tip_at := Vector2.ZERO


## A mouse event before the battle: NONE — not the placement's; TAKEN; MOVED — a block changed
## (its units follow it now); DONE — a change is over (the battle is set up again).
func input(e: InputEvent, at: Vector2) -> int:
	if e is InputEventMouseMotion:
		if _drag == "":
			_hover = str(_under(at)[0])
			return NONE
		_pull(at)
		return MOVED
	var mb := e as InputEventMouseButton
	if mb == null:
		return NONE
	if mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		return _wheel(mb, at)
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		return _split(str(_under(at)[0])) if mb.pressed and _drag == "" else NONE
	return _button(mb, at) if mb.button_index == MOUSE_BUTTON_LEFT else NONE


## Each block's units for the kinds' (a split block's "n", the kind's own block the rest).
func recount() -> void:
	counts = ArmyLayout.block_counts(layout, kinds)


## A right click on a block: two of half its units each; DONE — split, else NONE.
func _split(k: String) -> int:
	if k == "":
		return NONE
	var k2 := ArmyLayout.split(layout, k, int(counts.get(k, 0)))
	if k2 == "":
		return NONE
	recount()
	_keep_in(k)
	_keep_in(k2)
	Sfx.play("click", -6.0)
	return DONE


## The wheel over a block: its front a step wider (up) or narrower.
func _wheel(mb: InputEventMouseButton, at: Vector2) -> int:
	var k := str(_under(at)[0])
	if not mb.pressed or k == "":
		return NONE
	var up := mb.button_index == MOUSE_BUTTON_WHEEL_UP
	layout[k]["f"] = float(layout[k]["f"]) + ArmyLayout.GAP * (1.0 if up else -1.0)
	_keep_in(k)
	return DONE


## The left button: a block taken by what is under it (moved, its front, its bend), let go.
func _button(mb: InputEventMouseButton, at: Vector2) -> int:
	if mb.pressed:
		var hit := _under(at)
		if str(hit[0]) == "":
			return NONE
		_drag = str(hit[0])
		_mode = str(hit[1])
		_grab = at - Vector2(float(layout[_drag]["x"]), float(layout[_drag]["y"]))
		return TAKEN
	if _drag == "":
		return NONE
	var onto := str(_under(at, _drag)[0])  # dropped on another block of its kind: they join
	if _mode == "move" and onto != "" and ArmyLayout.kind_of(onto) == ArmyLayout.kind_of(_drag):
		ArmyLayout.merge(layout, _drag, onto, counts)
		recount()
		settle()
	_drag = ""
	_hover = str(_under(at)[0])
	return DONE


func dragging() -> bool:
	return _drag != ""


## The mouse is on one of the blocks (its label tells enough: no unit card over it).
func hovering() -> bool:
	return _hover != "" or _drag != ""


## Every block whole inside the zone (an army grown or shrunk since it was placed).
func settle() -> void:
	for k in layout:
		_keep_in(k)


## [kind, what] under the point: the knob (bend), a block's top or bottom edge (front), its body
## (move); ["", ""] — nothing. `skip` — a block not looked at (the one dragged).
func _under(at: Vector2, skip := "") -> Array:
	for k in layout:
		var n := int(counts.get(k, 0))
		if n <= 0 or k == skip:
			continue
		if at.distance_to(knob(layout[k])) < 5.0:
			return [k, "bend"]
		var r := ArmyLayout.frame(layout[k], n)
		if r.grow(2.0).has_point(at):
			var edge := absf(at.y - r.position.y) < 3.0 or absf(at.y - r.end.y) < 3.0
			return [k, "front" if edge else "move"]
	return ["", ""]


## The bend's knob: just ahead of the middle of the block's front.
static func knob(blk: Dictionary) -> Vector2:
	var f := maxf(float(blk["f"]), ArmyLayout.GAP)
	var mid := float(blk["x"]) - 0.5 * float(blk.get("b", 0.0)) * f * ArmyLayout.BEND
	return Vector2(mid + 8.0, float(blk["y"]))


func _pull(at: Vector2) -> void:
	var blk: Dictionary = layout[_drag]
	match _mode:
		"move":
			blk["x"] = at.x - _grab.x
			blk["y"] = at.y - _grab.y
		"front":
			blk["f"] = snappedf(absf(at.y - float(blk["y"])) * 2.0 - 8.0, ArmyLayout.GAP)
		"bend":
			var f := maxf(float(blk["f"]), ArmyLayout.GAP)
			var b := (float(blk["x"]) - (at.x - 8.0)) / (0.5 * f * ArmyLayout.BEND)
			blk["b"] = 0.0 if absf(b) < 0.12 else clampf(b, -1.0, 1.0)
	_keep_in(_drag)


## The block stays whole inside the zone the undead may stand in.
func _keep_in(k: String) -> void:
	var blk: Dictionary = layout[k]
	var z := ArmyLayout.ZONE
	var most := minf(z.size.y - ArmyLayout.GAP, (int(counts.get(k, 1)) - 1) * ArmyLayout.GAP)
	blk["f"] = clampf(float(blk["f"]), 0.0, maxf(0.0, most))  # no wider than one column of them
	var half := float(blk["f"]) * 0.5
	blk["y"] = clampf(float(blk["y"]), z.position.y + half, z.end.y - half)
	var back := ArmyLayout.depth(int(counts.get(k, 1)), float(blk["f"]))
	blk["x"] = clampf(float(blk["x"]), minf(z.position.x + back, z.end.x), z.end.x)


## The blocks' frames; the one under the mouse lit, with its handles and its name.
func draw_blocks(ci: CanvasItem, font: Font) -> void:
	ci.draw_rect(ArmyLayout.ZONE.grow(3.0), Color(BONE, 0.07), false, 1.0)
	for k in layout:
		var n := int(counts.get(k, 0))
		if n <= 0:
			continue
		var blk: Dictionary = layout[k]
		var r := ArmyLayout.frame(blk, n)
		var on: bool = k == _hover or k == _drag
		ci.draw_rect(r, Color(GLOW, 0.9) if on else Color(BONE, 0.25), false, 1.0)
		if not on:
			continue
		for y in [r.position.y, r.end.y]:  # the front's edges: wider or narrower
			ci.draw_rect(Rect2(r.get_center().x - 6.0, y - 1.0, 12.0, 2.0), GOLD)
		var kp := knob(blk)
		var tri := PackedVector2Array(
			[kp + Vector2(-3, -4), kp + Vector2(3, 0), kp + Vector2(-3, 4)]
		)
		ci.draw_colored_polygon(tri, GOLD)
		var label := "%s · %d" % [UnitInfo.unit_name(ArmyLayout.kind_of(k)), n]
		var at := Vector2(r.position.x, r.position.y - 3.0)
		ci.draw_string(font, at + Vector2(1, 1), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, SHADOW)
		ci.draw_string(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, GLOW)


## The row under the field: the four formations (the one the army makes lit, the advised one
## gold), «Как советуют», the preparation (rituals: {id, short, title, text, price, pc, ok, on}) at
## the right before «Осмотр» and «В бой»; the card of the one under the mouse `m` over it.
## `what` = [formations.json, the scouts' advice {id, why}, the rituals].
func draw_panel(ci: CanvasItem, font: Font, sim: BattleSim, what: Array, m: Vector2) -> void:
	var forms: Dictionary = what[0]
	var advice: Dictionary = what[1]
	var rituals: Array = what[2]
	_tip = {}
	Frame.panel(ci, PANEL, "stone", 0)
	var cur := sim.undead_formation
	var adv := str(advice.get("id", ""))
	var r := Rect2(PANEL.position.x + 6.0, PANEL.position.y + 3.5, 56.0, 13.0)
	for id in forms["order"]:
		var t := (
			"%s %d%%" % [forms[id]["title"], roundi(float(sim.form_scores.get(id, 0.0)) * 100.0)]
		)
		var on: bool = id == cur
		var tc := GLOW if on else (GOLD if id == adv else BONE_DIM)
		if _chip(ci, font, r, t, [on or id == adv, GLOW if on else GOLD, tc], m):
			var lines := [str(forms[id]["hint"])]
			if id == adv:
				lines.append("Разведка советует этот строй")
			_tip = {"title": t, "lines": lines, "c": tc}
		r.position.x += 59.0
	advise_rect = Rect2(r.position, Vector2(70.0, 13.0))
	if _chip(ci, font, advise_rect, "Как советуют", [true, GOLD, BONE], m) and forms.has(adv):
		var why := "Расставить отряды так: %s" % advice.get("why", "")
		_tip = {"title": "Разведка советует: %s" % forms[adv]["title"], "lines": [why], "c": GOLD}
	go_rect = Rect2(PANEL.end.x - 50.0, r.position.y, 44.0, 13.0)
	look_rect = Rect2(go_rect.position.x - 45.0, r.position.y, 40.0, 13.0)
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 250.0)
	if _chip(ci, font, go_rect, "В бой", [true, Color(GLOW, pulse), GLOW], m):
		_tip = {"title": "В бой", "lines": ["Клавиша Пробел; в бою она же — пауза"], "c": GLOW}
	if _chip(ci, font, look_rect, "Осмотр", [false, GLOW, BONE], m):
		var see := "Обе армии без панелей — кто где стоит. Клавиша V"
		_tip = {"title": "Осмотр строя", "lines": [see], "c": GLOW}
	_rituals(ci, font, rituals, m)
	if not _tip.is_empty():
		_tip["fit"] = true
		UnitInfo.draw_card(ci, _tip_at, _tip, true)


## The preparation, right-aligned before «Осмотр»; what the purse covers breathes (PT-25).
func _rituals(ci: CanvasItem, font: Font, rituals: Array, m: Vector2) -> void:
	ritual_rects.clear()
	ritual_ids.clear()
	var x := look_rect.position.x - 8.0
	for k in range(rituals.size() - 1, -1, -1):
		var rt: Dictionary = rituals[k]
		var t := "%s · %s" % [rt["short"], rt["price"]]
		var w := _w(font, t) + 12.0
		x -= w
		var b := Rect2(x, look_rect.position.y, w, 13.0)
		x -= 4.0
		ritual_rects.push_front(b)
		ritual_ids.push_front(str(rt["id"]))
		var on := bool(rt["on"])
		var ok := bool(rt["ok"])
		var tc: Color = rt["pc"] if on or ok else BONE_DIM.darkened(0.3)
		if _chip(ci, font, b, t, [on, rt["pc"], tc], m, ok):
			var tip := {"title": "%s · %s" % [rt["title"], rt["price"]], "lines": [rt["text"]]}
			_tip = tip.merged({"c": rt["pc"]})
		if ok and not on and not b.has_point(m):
			var glow := 0.45 + 0.35 * sin(Time.get_ticks_msec() / 1000.0 * 3.0 + k)
			ci.draw_rect(b, Color(rt["pc"], glow), false, 1.0)


## A button of the row: `look` = [on, accent, text colour]; true — the mouse is on it (its card
## goes over it). `lit` — whether hovering lights it (a ritual the purse can't cover does not).
func _chip(
	ci: CanvasItem, font: Font, r: Rect2, t: String, look: Array, m: Vector2, lit := true
) -> bool:
	var over := r.has_point(m)
	Frame.button(ci, r, bool(look[0]), over and lit, look[1])
	_text(ci, font, r.position + Vector2(roundf((r.size.x - _w(font, t)) * 0.5), 4.0), t, look[2])
	if over:
		_tip_at = Vector2(r.position.x, PANEL.position.y - 3.0)
	return over


static func _w(font: Font, s: String) -> float:
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 5).x


static func _text(ci: CanvasItem, font: Font, at: Vector2, s: String, c: Color) -> void:
	ci.draw_string(font, at + Vector2(0, 5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, c)
