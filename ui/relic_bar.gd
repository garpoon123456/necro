class_name RelicBar
extends Control
## PT-12: the relics the run has, as icons at the top right; the one under the mouse shows its
## name and rule. The owner sets `rewards` and `top` (where the row sits on this screen).

const EDGE := Color("#1a1b26")
const GOLD := Color("#e8c15a")
const STEP := 18.0

var rewards: RunRewards
var top := 20.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func icon_rect(i: int) -> Rect2:
	var n := rewards.relics.size()
	return Rect2(Vector2(634.0 - (n - i) * STEP, top), Vector2(16, 16))


func _draw() -> void:
	if rewards == null or rewards.relics.is_empty():
		return
	var n := rewards.relics.size()
	var back := Rect2(Vector2(634.0 - n * STEP - 3.0, top - 2.0), Vector2(n * STEP + 3.0, 20))
	Frame.chip(self, back)  # PT-26 (#109)
	var mouse := get_local_mouse_position()
	var hover := -1
	for i in n:
		var r := icon_rect(i)
		Glyphs.draw(self, rewards.relics[i], r.position, 1.0, 1.0)
		var tier := Rarity.of({"kind": "relic", "id": rewards.relics[i]}, rewards.cfg)
		for k in Rarity.TIERS.find(tier) + 1:  # PT-33: a dot a rarity step under the icon
			draw_rect(Rect2(r.position + Vector2(4 + k * 3, 17), Vector2(2, 1)), Rarity.GEM)
		if r.grow(1).has_point(mouse):
			hover = i
	if hover >= 0:
		draw_rect(icon_rect(hover).grow(1), GOLD, false, 1.0)
		var card := UnitInfo.relic_card(rewards, rewards.relics[hover])
		UnitInfo.draw_card(self, Vector2(mouse.x - 120.0, top + 22.0), card)
