extends CanvasLayer
## Live tuning panel for gyms (Tab). Sliders are built from a Resource's @export_range
## properties and write straight into that instance — the mechanic reads it every tick.
## P dumps the values to .studioigor/captures/tuning/<id>-<time>.json; the agent carries
## them into data/ by hand. Debug builds only.

var target: Resource
var mech_id := ""
var _panel: PanelContainer
var _box: VBoxContainer


func _ready() -> void:
	layer = 100
	visible = false
	if not OS.is_debug_build():
		set_process_input(false)


func bind(res: Resource, id: String) -> void:
	target = res
	mech_id = id
	if _panel != null:
		_panel.queue_free()
	_panel = PanelContainer.new()
	_panel.position = Vector2(468, 4)
	_panel.custom_minimum_size = Vector2(168, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#1a1b26e0")
	style.set_content_margin_all(4)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(160, 344)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(scroll)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 0)
	scroll.add_child(_box)
	var title := Label.new()
	title.text = "%s — Tab закрыть, P сохранить" % id
	title.add_theme_font_size_override("font_size", 7)
	_box.add_child(title)
	for p in res.get_property_list():
		if p["hint"] != PROPERTY_HINT_RANGE:
			continue
		var r: PackedStringArray = (p["hint_string"] as String).split(",")
		var n: String = p["name"]
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 7)
		var s := HSlider.new()
		s.min_value = float(r[0])
		s.max_value = float(r[1])
		s.step = float(r[2]) if r.size() > 2 else 0.01
		s.value = res.get(n)
		s.custom_minimum_size = Vector2(150, 8)
		s.focus_mode = Control.FOCUS_NONE
		l.text = "%s = %s" % [n, s.value]
		s.value_changed.connect(func(v: float) -> void: _on_slider(n, v, l))
		_box.add_child(l)
		_box.add_child(s)


func _on_slider(n: String, v: float, l: Label) -> void:
	target.set(n, v)
	l.text = "%s = %s" % [n, v]


func _input(e: InputEvent) -> void:  # not _unhandled: Tab would be eaten by GUI focus
	if target == null or not (e is InputEventKey) or not e.pressed or e.echo:
		return
	var key := (e as InputEventKey).physical_keycode
	if key == KEY_TAB:
		visible = not visible
		get_viewport().set_input_as_handled()
	elif key == KEY_P:
		_dump()


func _dump() -> void:
	var d := {}
	for p in target.get_property_list():
		if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			d[p["name"]] = target.get(p["name"])
	var dir := ProjectSettings.globalize_path("res://.studioigor/captures/tuning")
	DirAccess.make_dir_recursive_absolute(dir)
	var path := "%s/%s-%d.json" % [dir, mech_id, int(Time.get_unix_time_from_system())]
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(d, "  "))
	print("TUNING ", JSON.stringify(d))
