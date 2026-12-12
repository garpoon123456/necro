extends "res://scenes/gyms/run_gym.gd"
## M05 map gym: the act as a kingdom map (data/balance/kingdom.json). The army goes to a region
## next to where it stands: a battle — with the M04 harvest after it — or a stub (event, shop,
## camp until M07).
## The capital grows every turn; taking it wins the act. R — a new run.
## Arguments as in the run gym, plus --route=rush|grow:K for the --autorun bot: straight for
## the capital, or the K easiest battles first.

const KINGDOM_PATH := "res://data/balance/kingdom.json"

var kingdom: Kingdom
var difficulty := "medium"  ## PT-26 (#108): set by the game before _ready, or --difficulty=
var _kcfg: Dictionary
var _map: KingdomMap
var _target := -1
var _route := "rush"
var _grow := 3
var _map_t := 0.0  ## the bot's pause on the map


func _ready() -> void:
	_kcfg = JSON.parse_string(FileAccess.get_file_as_string(KINGDOM_PATH))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--route="):
			var r := a.trim_prefix("--route=")
			_route = "grow" if r.begins_with("grow") else "rush"
			if r.contains(":"):
				_grow = int(r.get_slice(":", 1))
		elif a.begins_with("--difficulty="):
			difficulty = a.trim_prefix("--difficulty=")
	super()
	_map = KingdomMap.new()
	_bar.get_parent().add_child(_map)
	_new_kingdom()


func _new_kingdom() -> void:
	kingdom = Kingdom.new()
	kingdom.generate(_kcfg, _run_seed)
	kingdom.level = difficulty
	_target = -1
	_show_map()
	var open: Array[String] = []  # where the first targets are — scripted captures click there
	for id in kingdom.regions.size():
		if kingdom.can_attack(id):
			var at: Vector2 = kingdom.regions[id]["at"] * float(_kcfg["cell_px"])
			open.append("%s %s" % [kingdom.regions[id]["type"], at.round()])
	Metrics.log_event("targets: %s" % ", ".join(open))
	(
		Metrics
		. log_event(
			(
				"kingdom: capital %d steps away, %d defenders; route %s"
				% [
					kingdom.steps_to_capital(kingdom.start),
					kingdom.defenders(kingdom.capital),
					_route + (":%d" % _grow if _route == "grow" else ""),
				]
			)
		)
	)


func _show_map() -> void:
	running = false
	_map.open(kingdom)
	_map_t = 0.8


func _new_run() -> void:
	super()
	_new_kingdom()


func _army() -> Dictionary:
	_ensure_run()
	var humans := {}
	var field := {}
	if kingdom != null and _target >= 0:
		humans = kingdom.garrison(_target)
		field = Terrain.field(str(kingdom.regions[_target]["terrain"]))  # PT-14: land → formation
		field.merge(kingdom.battle_extras(_target))  # PT-15: weather, feature, goal
	return {"undead": run.undead_army(), "humans": humans, "field": field}


## A move: a battle starts (paused, Space), a stub region is taken at once.
func _pick(id: int) -> void:
	if not kingdom.can_attack(id):
		if id >= 0:
			Sfx.play("deny", -8.0)  # not a neighbour, or ours already
		return
	Sfx.play("drum", -6.0)
	var r: Dictionary = kingdom.regions[id]
	Metrics.log_event(
		(
			"turn %d: %s «%s», %d defenders"
			% [kingdom.turn + 1, r["type"], r["name"], kingdom.defenders(id)]
		)
	)
	if kingdom.is_battle(id):
		_target = id
		run.place = str(r["name"])
		_map.visible = false
		_restart()
		running = _autorun
		return
	var msg := ""
	match r["type"]:
		"event":
			run.souls += int(_kcfg["event_souls"])
			msg = "%s: +%d душ (события — позже)" % [r["name"], int(_kcfg["event_souls"])]
		"shop":
			msg = "Лавка Хорста пока закрыта (позже)"
		"camp":
			msg = "%s: армия отдыхает (лагерь — позже)" % r["name"]
	_take(id)
	_map.toast(msg)


func _take(id: int) -> void:
	var from := kingdom.here
	kingdom.conquer(id)
	_map.spread(id, from)


func _last_battle() -> bool:
	return _target == kingdom.capital


func _next() -> void:
	Metrics.log_event("bought %s, souls left %d" % [JSON.stringify(run.bought), run.souls])
	run.next_battle()
	_screen.visible = false
	var was := _target
	_target = -1
	if was == kingdom.capital:
		kingdom.conquer(was)
		_over = "Акт пройден"
		Metrics.log_event(
			(
				"act won on turn %d: army %d / %d, souls %d"
				% [kingdom.turn, run.size(), run.limit, run.souls]
			)
		)
		_finish()
		return
	_show_map()
	_take(was)


func _after_battle(winner: int) -> void:
	if winner == 1:
		Metrics.log_event("lost on turn %d" % (kingdom.turn + 1))
	super(winner)


func _physics_process(delta: float) -> void:
	super(delta)
	if _autorun and _map.visible and _over == "":
		_map_t -= delta
		if _map_t <= 0.0:
			_map_t = 0.8
			_pick(_bot_pick())


## Measuring bot on the map: «grow» takes the easiest battles for its first K turns, then like
## «rush» it heads for the capital (fewest steps left, then fewest defenders).
func _bot_pick() -> int:
	var best := -1
	var best_k := INF
	var growing := _route == "grow" and kingdom.turn < _grow
	for id in kingdom.regions.size():
		if not kingdom.can_attack(id):
			continue
		var k := float(kingdom.steps_to_capital(id) * 1000 + kingdom.defenders(id))
		if growing:
			k = float(kingdom.defenders(id)) if kingdom.is_battle(id) else 500.0
			if id == kingdom.capital:
				k = 1e9
		if k < best_k:
			best_k = k
			best = id
	return best


func _process(delta: float) -> void:
	super(delta)
	if _map == null or kingdom == null or run == null:
		return
	_map.status = (
		"Ход %d   Армия %d / %d   Души %d   Столица: %d защитников, мощь %d"
		% [
			kingdom.turn + 1,
			run.size(),
			run.limit,
			run.souls,
			kingdom.defenders(kingdom.capital),
			kingdom.power(kingdom.capital),
		]
	)


func _unhandled_input(e: InputEvent) -> void:
	if _map.visible:
		if e is InputEventMouseButton and e.pressed:
			var mb := e as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				_map.dismiss_toast()
				_pick(_map.region_at_px(mb.position))
		elif e is InputEventKey and e.pressed and not e.echo:
			if (e as InputEventKey).physical_keycode == KEY_R and not game:
				_new_run()
		return
	super(e)


# ---------------------------------------------------------------- HUD


func _run_line() -> String:
	return "Ход %d  Армия %d/%d  Души %d" % [kingdom.turn + 1, run.size(), run.limit, run.souls]


## PT-22 (#92): the card before a battle — the place, its general, the task; the land and the
## weather go to the chips.
func _start_card() -> Dictionary:
	if _target < 0:
		return super()
	var r: Dictionary = kingdom.regions[_target]
	var kinds := {"battle": "бой", "elite": "элита", "capital": "столица"}
	var c := {
		"kicker": "Ход %d · %s" % [kingdom.turn + 1, kinds.get(r["type"], "бой")],
		"title": str(r["name"]),
		"notes": [],
	}
	if r.has("general"):
		var g: Dictionary = kingdom.cfg["generals"][r["general"]]
		c["general"] = "Ведёт: %s — %s" % [g["title"], g["hint"]]
	var x := kingdom.battle_extras(_target)
	if x.has("goal"):
		c["goal"] = "Задание: %s%s" % [x["goal"]["title"], Kingdom.goal_prize(x["goal"])]
		c["goal_short"] = "Цель: %s" % x["goal"]["title"]
	return c


func _field_chips() -> Array:
	if _target < 0 or kingdom == null or _map.visible:
		return []
	var out := [[Terrain.line(str(kingdom.regions[_target]["terrain"])), BONE]]
	var x := kingdom.battle_extras(_target)
	if x.has("weather"):
		out.append(["%s — %s" % [x["weather"]["title"], x["weather"]["hint"]], GLOW])
	if x.has("feature"):
		out.append(["%s — %s" % [x["feature"]["title"], x["feature"]["hint"]], GOLD])
	var comp: Dictionary = kingdom.cfg.get("companies", {}).get(
		kingdom.regions[_target].get("company", ""), {}
	)
	if not comp.is_empty():
		out.append([str(comp["title"]), WARM])
	return out


func _start_lines() -> Array:
	if _target < 0:
		return ["Карта"]
	var lines := [
		"Ход %d: %s" % [kingdom.turn + 1, run.title()],
		"Местность: " + Terrain.line(str(kingdom.regions[_target]["terrain"])),
	]
	lines.append_array(kingdom.battle_lines(_target))
	(
		lines
		. append_array(
			[
				(
					"Армия %d / %d   защитников %d"
					% [run.size(), run.limit, kingdom.defenders(_target)]
				),
				"Пробел — начать бой · F — ×2",
			]
		)
	)
	return lines


func _result() -> void:
	if _over == "":
		return
	var lines := [_over]
	if _over == "Акт пройден":
		lines.append("Столица взята на ходу %d" % kingdom.turn)
		lines.append("Армия %d / %d, души %d" % [run.size(), run.limit, run.souls])
	else:
		lines.append("Забег окончен на ходу %d" % (kingdom.turn + 1))
	lines.append("R — новый забег")
	_centre_box(lines)


## PT-15: the battle's goal (and the wagon) — what it asks and whether it is done yet.
## [{text, done, gold, souls}]
func _goals() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if kingdom == null or _target < 0 or sim == null:
		return out
	var x := kingdom.battle_extras(_target)
	if x.has("feature") and x["feature"]["id"] == "wagon":
		var f: Dictionary = x["feature"]
		out.append({"text": "обоз", "done": sim.wagon_taken, "gold": int(f["gold"]), "souls": 0})
	if x.has("goal"):
		var g: Dictionary = x["goal"]
		var done := false
		var text := str(g["title"])
		match g["id"]:
			"captain":
				done = sim.captain_down
			"fast":
				done = sim.winner == 0 and _clock() <= float(g["time"])
				text = "победа за %d с (идёт %d)" % [int(g["time"]), int(_clock())]
			"few":
				done = sim.winner == 0 and sim.killed[0] <= int(g["max_lost"])
				text = "потерять не больше %d (потеряно %d)" % [int(g["max_lost"]), sim.killed[0]]
		var gold := int(g.get("gold", 0))
		out.append({"text": text, "done": done, "gold": gold, "souls": int(g.get("souls", 0))})
	return out


func _draw_hud() -> void:
	super()
	if sim == null or _map.visible or sim.winner >= 0 or _before_start():
		return  # PT-28 (#124): before the battle the plaque at the top tells the goal
	var y := 27.0
	for g in _goals():
		var line := ("Цель выполнена: " if g["done"] else "Цель: ") + str(g["text"])
		var w := _font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 5).x
		_panel(Rect2(6, y, w + 10, 12))
		_text(Vector2(11, y + 3), line, 5, GLOW if g["done"] else GOLD)
		y += 13.0
