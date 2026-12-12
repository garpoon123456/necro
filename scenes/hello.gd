extends Node2D
## Hello scene: proves the setup works (window, input, drawing, metrics, capture).
## A necromancer walks with the arrow keys on the dusk field; skeletons wander around him.
## All skeletons are drawn in one _draw call — an early look at drawing many units.

const BASE := Vector2(640, 360)
const GROUND := Color("#4e515a")
const SHADOW := Color("#2b2d3c")
const BONE := Color("#d1ba8c")
const GLOW := Color("#4ff0d0")
const OUTLINE := Color("#1a1b26")
const ROBE := Color("#3b3550")

@export var skeleton_count := 300
@export var hero_speed := 70.0
@export var skeleton_speed := 18.0

var hero := BASE * 0.5
var _pos := PackedVector2Array()
var _target := PackedVector2Array()
var _phase := PackedFloat32Array()
var _time := 0.0
var _glow: Node2D


func _ready() -> void:
	for i in skeleton_count:
		var p := Vector2(Rng.randf_range(16.0, BASE.x - 16.0), Rng.randf_range(16.0, BASE.y - 16.0))
		_pos.append(p)
		_target.append(p)
		_phase.append(Rng.randf_range(0.0, TAU))
	Metrics.units = skeleton_count
	_glow = Node2D.new()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = mat
	_glow.draw.connect(_draw_glow)
	add_child(_glow)


func _physics_process(delta: float) -> void:
	_time += delta
	var dir := Input.get_vector(&"ui_left", &"ui_right", &"ui_up", &"ui_down")
	hero = (hero + dir * hero_speed * delta).clamp(Vector2(8, 8), BASE - Vector2(8, 8))
	for i in _pos.size():
		if _pos[i].distance_squared_to(_target[i]) < 4.0:
			var around := hero + Vector2(Rng.randf_range(-90.0, 90.0), Rng.randf_range(-60.0, 60.0))
			_target[i] = around.clamp(Vector2(8, 8), BASE - Vector2(8, 8))
		_pos[i] = _pos[i].move_toward(_target[i], skeleton_speed * delta)
	if _time > 1.0 and not Metrics.completed:
		Metrics.completed = true
		Metrics.log_event("hello scene ran 1 s")


func _process(_delta: float) -> void:
	queue_redraw()
	_glow.queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, BASE), GROUND)
	for i in _pos.size():
		var bob := 1.0 if sin(_time * 8.0 + _phase[i]) > 0.0 else 0.0
		var p := _pos[i].floor() - Vector2(0, bob)
		draw_rect(Rect2(p + Vector2(-2, 1), Vector2(5, 2)), SHADOW)
		draw_rect(Rect2(p + Vector2(-2, -6), Vector2(5, 7)), OUTLINE)
		draw_rect(Rect2(p + Vector2(-1, -5), Vector2(3, 5)), BONE)
		draw_rect(Rect2(p + Vector2(0, -4), Vector2(1, 1)), GLOW)
	var h := hero.floor()
	draw_rect(Rect2(h + Vector2(-4, 2), Vector2(9, 3)), SHADOW)
	draw_rect(Rect2(h + Vector2(-4, -12), Vector2(9, 14)), OUTLINE)
	draw_rect(Rect2(h + Vector2(-3, -11), Vector2(7, 12)), ROBE)
	draw_rect(Rect2(h + Vector2(-1, -9), Vector2(1, 1)), GLOW)
	draw_rect(Rect2(h + Vector2(1, -9), Vector2(1, 1)), GLOW)
	var font := ThemeDB.fallback_font
	var info := (
		"fps %d   скелетов %d   стрелки — идти" % [Engine.get_frames_per_second(), _pos.size()]
	)
	draw_string(font, Vector2(6, 14), info, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, BONE)


func _draw_glow() -> void:
	_glow.draw_circle(hero.floor() + Vector2(0, -6), 22.0, Color(GLOW, 0.10))
	_glow.draw_circle(hero.floor() + Vector2(0, -6), 11.0, Color(GLOW, 0.14))
