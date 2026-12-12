class_name BattleLook
extends RefCounted
## PT-26: «Осмотр строя» (the user: «из-за интерфейса не видно как стоят воины») — before a
## battle the card and the formation panel step aside (V or the card's button, battle_gym.gd):
## each side framed by corner brackets with a label — ours with the formation, theirs with the
## scouts' count — and a line of what the keys do.

const BONE := Color("#d1ba8c")
const GLOW := Color("#4ff0d0")
const WARM := Color("#e0873a")


## `names` — [ours, theirs]: the labels over the two sides.
static func draw(hud: Control, font: Font, sim: BattleSim, names: Array) -> void:
	for side in 2:
		var box := Rect2()
		var n := 0
		for i in sim.pos.size():
			if sim.side[i] == side and sim.state[i] <= BattleSim.State.ROUT and i != sim.necro_id:
				var r := Rect2(sim.pos[i] + Vector2(-6, -15), Vector2(12, 18))
				box = r if n == 0 else box.merge(r)
				n += 1
		if n == 0:
			continue
		box = box.grow(3)
		var c := GLOW if side == 0 else WARM
		_brackets(hud, box, c)
		var s := "%s · %d" % [names[side], n]
		var w := Rich.width(font, s, 5) + 10.0
		var x := clampf(box.get_center().x - w * 0.5, 4.0, 636.0 - w)
		var y := box.position.y - 13.0 if box.position.y > 44.0 else box.end.y + 2.0
		_panel(hud, Rect2(x, y, w, 11))
		Rich.draw(hud, font, Vector2(x + 5, y + 8), s, w, 5, c)
	var line := "Осмотр строя · Пробел — в бой · V или клик — назад к расстановке"
	var lw := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 5).x
	_panel(hud, Rect2(320.0 - lw * 0.5 - 6.0, 27, lw + 12.0, 11))
	hud.draw_string(
		font, Vector2(320.0 - lw * 0.5, 35), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, BONE
	)


## Corner brackets around a side: a frame that does not hide the men inside.
static func _brackets(hud: Control, r: Rect2, c: Color) -> void:
	var arm := minf(8.0, minf(r.size.x, r.size.y) * 0.4)
	for k in 4:
		var at := Vector2(
			r.position.x if k % 2 == 0 else r.end.x, r.position.y if k < 2 else r.end.y
		)
		hud.draw_line(at, at + Vector2(arm if k % 2 == 0 else -arm, 0), c, 1.0)
		hud.draw_line(at, at + Vector2(0, arm if k < 2 else -arm), c, 1.0)
	hud.draw_rect(r, Color(c, 0.06))


static func _panel(hud: Control, r: Rect2) -> void:
	Frame.chip(hud, r)
