extends Node2D
## Battle gym (M01 autobattle, M16 abilities, M03 spells). Space — fight/pause, R — restart,
## 8/9 — armies A/B, 1–6 — arm a spell (M03), LMB — cast the armed spell or the lightning,
## RMB/Esc — disarm, T — slow motion ×0.25, Tab — tuning, O — debug overlay, P — save tuning.
## Arguments after `--`: --autostart, --overlay, --army=B, --speed=4 (time scale for measuring),
## --autobolt (a bot clicks lightning at the human front whenever it is ready — for measuring),
## --abilities=on|off, --spells=on|off, --known=a,b (the spells in slots), --autospell (a bot
## casts spells when ready — for measuring).
## --report (headless measuring: print the battle's numbers and quit at its end),
## --tune=name=value (try a tuning value without saving it), --formation=wedge (how the undead
## stand until placed by hand; auto — the scouts' advice every battle),
## --humans=militia:40,archer:10 (the humans, in a gym). PT-27 (#115): before the start the player
## places the undead by hand (ui/army_placement.gd); the formation is read from how they stand.
## B — unit abilities on/off (M16), restarts the fight.
## Decision #75: in the game every battle is recorded (BattleRecord) into the playtest folder;
## the act gym replays one with --replay=<battle_NN.json>.

const TUNING_PATH := "res://data/tuning/battle.tres"
const BONE := Color("#d1ba8c")
const BONE_DIM := Color("#9c8763")
const GLOW := Color("#4ff0d0")
const PANEL := Color("#2b2d3c")
const EDGE := Color("#1a1b26")
const GOLD := Color("#e8c15a")
const WARM := Color("#e0873a")
## PT-27: ×2's extra sim steps only while a tick has room (µs) — a huge battle slows toward ×1
## instead of stuttering (the steps are the same, so a battle and its replay end the same)
const FAST_BUDGET_US := 9000

## M16: unit abilities. Off in the M01 gym, on in abilities_gym.tscn.
@export var abilities_on := false
## M03: necromancer spells and mana. On in spells_gym.tscn.
@export var spells_on := false

var tuning: BattleTuning
var sim: BattleSim
var spells: NecroSpells
var army_id := "A"
var running := false
var overlay := false
var game := false  ## the real game (scenes/main.tscn): gym keys off, the run is saved
var formation := "wall"  ## --formation=: the template a kind not placed yet takes (formations.json)
var layout := {}  ## PT-27 (#115): the undead's blocks as the player placed them (ArmyLayout)
var placed := 0  ## PT-27: changes to the placement before this battle (the lesson waits for one)
var record: BattleRecord  ## the battle being recorded (the game) or replayed (--replay)
var _roster: Dictionary
var _armies: Dictionary
var _view: BattleView
var _hud: Control
var _font: Font
var _sim_ms := 0.0
var _worst_ms := 0.0
var _worst_timer := 0.0
var _worst_shown := 0.0
var _bolt_cd := 0.0
var _base_speed := 1.0
var _autobolt := false
var _autospell := false
var _bot_t := 0.0
var _spell_cfg: Dictionary
var _bar: SpellBar
var _report := false
var _perf := -1  ## PT-27 --perf: the wall clock of the last frame (µs); -1 — off
var _codex: Codex
var _fast := false  ## PT-12: F — the battle at ×2 (twice the sim steps a tick)
var _land := ""
var _extras := {}
var _codex_was_running := false
var _prev := PackedVector2Array()
var _shove := 0.0
var _shove_n := 0
var _formations: Dictionary
var _placing_ui := ArmyPlacement.new()  ## PT-27: the blocks before a battle, the panel under them
var _scout := {}  ## PT-20 (#83): the humans of the battle set up, for the scouts
var _look := false  ## PT-26: «Осмотр строя» — the panels before the battle step aside (V)
var _fast_rect := Rect2()  ## PT-28: the «×2» button by the clock as last drawn
var _tip := {}  ## PT-28 (#124): the card the mouse brought up at the top (the plaque, a chip)
var _mouse := Vector2(-99, -99)  ## in game pixels, from its last motion (a capture's moves too)
var _tip_at := Vector2.ZERO
var _advice := {}  ## the scouts' advice: {id, why}
var _auto_form := false  ## --formation=auto: take the advice every battle (the measuring bots)
var _humans := {}  ## --humans=: the humans of a gym battle
var _replay := false
var _went := false  ## the battle has taken its first step
var _bot_rng := RandomNumberGenerator.new()  ## the bots' own: the battle's rng stays the player's


func _ready() -> void:
	tuning = load(TUNING_PATH)
	_roster = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance/units.json"))
	_armies = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance/armies.json"))
	_font = load("res://assets/fonts/PressStart2P.ttf")
	_spell_cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance/spells.json"))
	_formations = JSON.parse_string(
		FileAccess.get_file_as_string("res://data/balance/formations.json")
	)
	for a in OS.get_cmdline_user_args():
		if a == "--formation=auto":
			_auto_form = true
		elif a.begins_with("--formation="):
			formation = a.trim_prefix("--formation=")
		elif a.begins_with("--humans="):
			for kv in a.trim_prefix("--humans=").split(","):
				_humans[kv.get_slice(":", 0)] = int(kv.get_slice(":", 1))
		if a == "--autostart":
			running = true
		elif a == "--overlay":
			overlay = true
		elif a.begins_with("--army="):
			army_id = a.trim_prefix("--army=")
		elif a.begins_with("--land="):
			_land = a.trim_prefix("--land=")
		elif a.begins_with("--weather=") or a.begins_with("--feature=") or a.begins_with("--goal="):
			var kv := a.trim_prefix("--").split("=")
			var table: String = {"weather": "weather", "feature": "features", "goal": "goals"}[kv[0]]
			var k: Dictionary = JSON.parse_string(
				FileAccess.get_file_as_string("res://data/balance/kingdom.json")
			)
			var e: Dictionary = (k[table][kv[1]] as Dictionary).duplicate()
			e["id"] = kv[1]
			_extras[kv[0]] = e
		elif a.begins_with("--abilities="):
			abilities_on = a.trim_prefix("--abilities=") == "on"
		elif a.begins_with("--spells="):
			spells_on = a.trim_prefix("--spells=") == "on"
		elif a.begins_with("--known="):  # PT-33: --known=terror,raise — known, in slot order
			_spell_cfg["known"] = Array(a.trim_prefix("--known=").split(","))
		elif a == "--autospell":
			_autospell = true
		elif a == "--autobolt":
			_autobolt = true
		elif a == "--report":
			_report = true
		elif a == "--perf":  # PT-27: a big battle's cost once a second (a headless replay too)
			_perf = 0
		elif a.begins_with("--tune="):  # --tune=planted_push=0.5: try a value without saving it
			var kv := a.trim_prefix("--tune=").split("=")
			tuning.set(kv[0], float(kv[1]))
		elif a.begins_with("--speed="):
			_base_speed = float(a.trim_prefix("--speed="))
			Engine.time_scale = _base_speed
	_view = BattleView.new()
	add_child(_view)
	var layer := CanvasLayer.new()
	add_child(layer)
	_hud = Control.new()
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.draw.connect(_draw_hud)
	layer.add_child(_hud)
	_bar = SpellBar.new()
	layer.add_child(_bar)
	_codex = Codex.new()
	_codex.z_index = 50  # over the map, dialogs and cutscenes the run gyms add later
	layer.add_child(_codex)
	if not game:  # the tuning panel (Tab) is the gyms' tool
		TuningPanel.bind(tuning, "M01")
	_restart()


func _restart() -> void:
	if not _replay:
		record = null
	_went = false
	sim = BattleSim.new()
	sim.abilities_on = abilities_on
	var army := _army()
	if not army.has("field") and (_land != "" or not _extras.is_empty()):
		army["field"] = Terrain.field(_land)  # --land=forest: try a land's field in a gym
		army["field"].merge(_extras)  # --weather=night --feature=chapel --goal=captain
	if not _humans.is_empty():
		army = army.duplicate()
		army["humans"] = _humans.duplicate()
	_scout = army.get("humans", {})
	_advice = UndeadFormations.advise(_scout, _formations)
	army["layout"] = _lay_out(army)
	army["formations"] = _formations
	sim.setup(_unit_roster(), army, tuning, _battle_seed())
	sim.battle_ended.connect(_on_ended)
	_bot_rng.seed = sim.rng.seed
	_view.tiers = _unit_tiers()
	_view.bind(sim)
	_bolt_cd = 0.0
	spells = null
	if spells_on:
		spells = NecroSpells.new()
		spells.setup(sim, _spell_config())
		_view.bind_spells(spells)
		spells.cast.connect(_on_cast)
	_bar.spells = spells
	_bar.disarm()
	_prev = PackedVector2Array()
	_shove = 0.0
	_shove_n = 0
	_after_setup()
	if game:  # PT-24 (M20): every kind on the field goes into the bestiary
		var here := []
		for i in sim.pos.size():
			here.append(sim.kind_names[sim.kind[i]])
		var met := MetaSave.add_many("seen", here)
		if not met.is_empty():
			Metrics.log_event("bestiary: %s" % ", ".join(met))
	Metrics.units = sim.pos.size()
	Metrics.log_event("battle start army %s: %d units" % [army_id, sim.pos.size()])


func _speed() -> float:
	return _base_speed


## The battle's clock as the player sees it: the sim runs `pace` steps a tick (PT-20, #81).
func _clock() -> float:
	return sim.time / float(tuning.pace)


## PT-20 (#81): `pace` sim steps a physics tick, ×2 more with F — faster, each step as short.
func _steps_per_tick() -> int:
	return tuning.pace * (2 if _fast else 1)


## PT-27 (#115): how the player placed the undead; the run gym keeps it in the run.
func _current_layout() -> Dictionary:
	return layout


func _set_layout(l: Dictionary) -> void:
	layout = l


## The blocks for this battle: the player's kept, a kind new to them where the template puts it
## (--formation=, the wall at first); the bots (--formation=auto) take the scouts' advice.
func _lay_out(army: Dictionary) -> Dictionary:
	var counts := {}
	var undead: Dictionary = army["undead"]
	for n in undead:
		counts[n] = int(round(float(undead[n]) * tuning.undead_count_mul))
	var id := str(_advice["id"]) if _auto_form else formation
	var fresh := ArmyLayout.template(_formations[id]["template"], counts, _unit_roster())
	var lay := fresh if _auto_form else ArmyLayout.fit(_current_layout(), fresh)
	_placing_ui.layout = lay
	_placing_ui.kinds = counts
	_placing_ui.recount()
	_placing_ui.settle()
	_set_layout(lay)
	return lay


## «Как советуют»: the blocks as the scouts' advice lays them out (the same battle, set up again).
func _take_advice() -> void:
	var t: Dictionary = _formations[str(_advice["id"])]["template"]
	_set_layout(ArmyLayout.template(t, _placing_ui.kinds, _unit_roster()))
	_placed("advice")


## A change to the placement is over: the battle is set up again with it.
func _placed(how: String) -> void:
	placed += 1
	Sfx.play("drum", -10.0)
	_restart()
	var pct := roundi(sim.form_strength * 100.0)
	Metrics.log_event("placed (%s): %s %d%%" % [how, sim.undead_formation, pct])


## What the lessons light before a battle: the blocks and «Как советуют».
func placement_rects() -> Array:
	var out: Array = [_placing_ui.advise_rect]
	for k in _placing_ui.layout:
		out.append(ArmyLayout.frame(_placing_ui.layout[k], int(_placing_ui.counts.get(k, 0))))
	return out


func _before_start() -> bool:
	return sim != null and not running and sim.time == 0.0


## The armies of the next battle. The run gym (M04) brings its own.
func _army() -> Dictionary:
	return _armies[army_id]


## PT-23: the types' upgrades bought (their sprites show them); the rewards gym has them.
func _unit_tiers() -> Dictionary:
	return {}


## PT-24 (M17, M19): the preparation on offer before a battle — the soul rituals and the bribe:
## {id, short, title, text, price (text), pc (its colour), ok, on}; the rewards gym has them
## (it has the souls and the gold), a plain gym none.
func _rituals() -> Array:
	return []


func _pick_ritual(_id: String) -> void:
	pass


## PT-22: the army's bonuses (a legion, a menagerie) for the panel before a battle.
func _army_lines() -> Array[String]:
	return []


## The units' numbers for the next battle; the rewards gym upgrades them (PT-20).
func _unit_roster() -> Dictionary:
	return _roster


## The spells' numbers for the next battle; the rewards gym (M06) upgrades them.
func _spell_config() -> Dictionary:
	return _spell_cfg


## A fresh battle is set up; the rewards gym (M06) puts its relics to work here.
func _after_setup() -> void:
	pass


## -1: the battle draws its seed from Rng; the run gym gives each battle its own.
func _battle_seed() -> int:
	return -1


func _on_ended(winner: int) -> void:
	var who := "нежить" if winner == 0 else "люди"
	Sfx.play("win" if winner == 0 else "toll", -2.0)
	Metrics.completed = true
	Metrics.log_event(
		(
			"battle end %.1fs winner %s; undead lost %d, humans dead %d, routed %d, escaped %d"
			% [_clock(), who, sim.killed[0], sim.killed[1], sim.routed, sim.escaped]
		)
	)
	var priests := 0
	var priests_fell := 0
	for i in sim.pos.size():
		if sim.kind_names[sim.kind[i]] == "priest":
			priests += 1
			priests_fell += 1 if sim.state[i] == BattleSim.State.DEAD else 0
	if priests > 0:
		Metrics.log_event("priests fell %d of %d" % [priests_fell, priests])
	Metrics.log_event("our dead by %s" % JSON.stringify(sim.deaths_by))  # PT-29 (#129)
	if abilities_on:
		Metrics.log_event("abilities %s" % JSON.stringify(sim.ability_counts))
	if spells != null:
		Metrics.log_event(
			"spells %s, mana left %d" % [JSON.stringify(spells.casts), int(spells.mana)]
		)
	var shove := _shove / maxf(1.0, _shove_n) / (1.0 / Engine.physics_ticks_per_second)
	Metrics.log_event("standing fighters drift %.1f px/s" % shove)
	if record != null:
		_record_done(winner)
	_after_battle(winner)


## What happens once the battle is over; the run gym (M04) goes on to the harvest.
func _after_battle(_winner: int) -> void:
	if _report:  # headless measuring: print the numbers and quit
		for ev in Metrics.events:
			print(ev)
		get_tree().quit()


func _physics_process(delta: float) -> void:
	if not running:
		return
	if not _went:
		_went = true
		_on_go()
	var t0 := Time.get_ticks_usec()
	for k in _steps_per_tick():
		if k >= tuning.pace and not _report:  # ×2's extra steps, while there is room
			var spent := Time.get_ticks_usec() - t0
			if spent + spent / k > FAST_BUDGET_US:
				break
		_step(delta)
	_sim_ms = lerpf(_sim_ms, (Time.get_ticks_usec() - t0) / 1000.0, 0.1)
	_track_drift()


## One sim step: a replay's moves due now (or the recording of its length), the bots, the
## lightning's charge, the spells, the battle.
func _step(delta: float) -> void:
	if record != null and _replay:
		for m in record.due():
			_replay_move(m)
		delta = record.step_dt()
	elif record != null:
		record.step_len(delta)
	# the bots act first, where a player's input comes: before the step (a replay needs it so)
	if _autobolt and _bolt_cd <= 0.0:
		_bot_strike()
	_bolt_cd = maxf(0.0, _bolt_cd - delta)
	if spells != null:
		_bot_t -= delta
		if _autospell and _bot_t <= 0.0:
			_bot_t = 0.5
			_bot_spells()
		spells.step(delta)
	sim.step(delta)
	if record != null:
		record.steps += 1


## Measuring aid (PT-06): how fast units standing in a fight get shoved along by the crowd.
func _track_drift() -> void:
	if sim.winner >= 0:
		return
	if _prev.size() == sim.pos.size():
		for i in sim.pos.size():
			if sim.state[i] <= BattleSim.State.ADVANCE and sim.moving[i] == 0:
				_shove += sim.pos[i].distance_to(_prev[i])
				_shove_n += 1
	_prev = sim.pos.duplicate()


func _process(delta: float) -> void:
	var frame_ms := delta * 1000.0
	if _perf >= 0:  # the wall clock, not the fixed delta
		var now := Time.get_ticks_usec()
		frame_ms = (now - _perf) / 1000.0 if _perf > 0 else frame_ms
		_perf = now
	_worst_ms = maxf(_worst_ms, frame_ms)
	_worst_timer += delta
	if _worst_timer >= 1.0:
		_worst_shown = _worst_ms
		if _perf >= 0 and sim != null:
			var on := sim.count(0, [0, 1, 2]) + sim.count(1, [0, 1, 2])
			print(
				(
					"perf t %.0f on %d slots %d sim %.2f ms worst %.1f ms killed %s routed %d"
					% [sim.time, on, sim.pos.size(), _sim_ms, _worst_ms, sim.killed, sim.routed]
				)
			)
		_worst_ms = 0.0
		_worst_timer = 0.0
	_bar.visible = sim != null and not _before_start()
	_hud.queue_redraw()


## PT-12: I opens the handbook over everything (the battle waits); it takes the input while open.
func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_mouse = get_canvas_transform().affine_inverse() * (e as InputEventMouseMotion).position
	var key := e as InputEventKey
	var pressed_key := key != null and key.pressed and not key.echo
	if pressed_key and key.physical_keycode == KEY_I:
		_toggle_codex()
		get_viewport().set_input_as_handled()
		return
	if not _codex.visible:
		return
	if pressed_key and key.physical_keycode == KEY_ESCAPE:
		_toggle_codex()
	elif e is InputEventMouseButton and e.pressed:
		_codex.click((e as InputEventMouseButton).position)
	get_viewport().set_input_as_handled()


func _toggle_codex() -> void:
	if _codex.visible:
		_codex.visible = false
		running = _codex_was_running
		return
	Sfx.play("page", -4.0)
	Metrics.log_event("handbook open")
	_codex.tuning = tuning
	_codex.spells = _spell_config()["spells"]
	_codex.rewards = _codex_rewards()
	_codex.locked = game  # PT-24 (M20): the bestiary opens as the player meets the units
	_codex.seen = MetaSave.list("seen") if game else []
	_codex_was_running = running
	running = false
	_codex.visible = true


## The run's relics for the handbook; the rewards gym (M06) has them.
func _codex_rewards() -> RunRewards:
	return null


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouse and _before_start() and _placing(e as InputEventMouse):
		return
	if e is InputEventMouseButton and e.pressed:
		var mb := e as InputEventMouseButton
		# the event's own position (not the cursor's), so scripted clicks land too
		var at := get_canvas_transform().affine_inverse() * mb.position
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_bar.disarm()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if _fast_rect.has_point(at) and not _before_start():
				_toggle_fast()
			elif _bar.armed != "":
				_cast(_bar.armed, at)
			else:
				_lightning(at)
		return
	if not (e is InputEventKey) or not e.pressed or e.echo:
		return
	var key := (e as InputEventKey).physical_keycode
	if game and key in [KEY_R, KEY_8, KEY_9, KEY_B, KEY_T, KEY_O]:
		return
	if key in [KEY_R, KEY_8, KEY_9, KEY_B]:
		Metrics.log_event("key %s at %.1fs" % [OS.get_keycode_string(key), _clock()])
	match key:
		KEY_SPACE:
			running = not running
			Sfx.play("drum" if running and sim.time < 0.1 else "click", -2.0)
			if sim.time > 0.0 and sim.winner < 0:
				Metrics.log_event("%s at %.1fs" % ["go on" if running else "pause", _clock()])
		KEY_V:
			if _before_start():
				set_look(not _look)
		KEY_F:
			_toggle_fast()
		KEY_R:
			_restart()
		KEY_8:
			army_id = "A"
			_restart()
		KEY_9:
			army_id = "B"
			_restart()
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6:  # PT-34: six slots
			var ok := spells != null and _bar.toggle(spells.in_slot(key - KEY_1))
			Sfx.play("click" if ok else "deny", -4.0)
		KEY_ESCAPE:  # disarms a spell; otherwise the game's pause gets it
			if _bar.armed != "":
				_bar.disarm()
				get_viewport().set_input_as_handled()
		KEY_T:
			var slow := _base_speed * 0.25
			Engine.time_scale = slow if Engine.time_scale > slow else _speed()
		KEY_O:
			overlay = not overlay
		KEY_B:
			abilities_on = not abilities_on
			_restart()


## PT-27 (#115): before the start the mouse places the undead — a block follows it at once, the
## battle is set up again once it is let go; a click on the look (PT-26), «Как советуют» or the
## preparation row (PT-24) goes there. True — taken.
func _placing(e: InputEventMouse) -> bool:
	var mb := e as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		if _click_before_start(mb.position):
			return true
	if looking():
		return false
	match _placing_ui.input(e, get_canvas_transform().affine_inverse() * e.position):
		ArmyPlacement.NONE:
			return false
		ArmyPlacement.MOVED:
			UndeadFormations.stand(sim, {"layout": _placing_ui.layout, "formations": _formations})
		ArmyPlacement.DONE:
			_placed("hand")
	return true


func _click_before_start(at: Vector2) -> bool:
	if looking() or _placing_ui.look_rect.has_point(at):
		set_look(not looking())
		return true
	if _placing_ui.go_rect.has_point(at):  # PT-28 (#124): as Space — the lessons gate it too
		_press_space.call_deferred()
		return true
	if _placing_ui.advise_rect.has_point(at):
		_take_advice()
		return true
	for k in _placing_ui.ritual_rects.size():
		if _placing_ui.ritual_rects[k].has_point(at):
			_pick_ritual(_placing_ui.ritual_ids[k])
			return true
	return false


func _press_space() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.physical_keycode = KEY_SPACE
	key.pressed = true
	Input.parse_input_event(key)
	var up := key.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)


func _toggle_fast() -> void:
	Sfx.play("click", -4.0)
	_fast = not _fast
	Metrics.log_event("speed x%d at %.1fs" % [2 if _fast else 1, _clock()])


func _lightning(at: Vector2) -> void:
	if not running or _bolt_cd > 0.0 or sim.winner >= 0:
		if running and _bolt_cd > 0.0:
			Sfx.play("deny", -10.0)  # not charged yet
		return
	var hits := sim.strike(at, tuning.lightning_radius, tuning.lightning_damage)
	_bolt_cd = tuning.lightning_cooldown
	if record != null and not _replay:
		record.add(["bolt", at.x, at.y])
	Metrics.score += hits


func _on_cast(id: String, at: Vector2, count: int) -> void:
	Metrics.log_event("cast %s at %.1fs (%d)" % [id, _clock(), count])
	if record != null and not _replay:
		record.add(["cast", id, at.x, at.y])


func _cast(id: String, at: Vector2) -> void:
	if not running or spells == null:
		return
	if spells.ready_to_cast(id):
		spells.cast_at(id, at)
		_bar.disarm()


## Measuring aid: cast the spells in turn (the least-cast one next, saving mana for it),
## at the best of sampled spots — raise on corpse piles, shield on the undead front,
## miasma on the human crowd.
func _bot_spells() -> void:
	if spells.known.is_empty():
		return
	var id: String = spells.known[0]
	for other in spells.known:
		if int(spells.casts[other]) < int(spells.casts[id]):
			id = other
	if not spells.ready_to_cast(id):
		return  # save mana for the spell whose turn it is
	var side := 0 if id in ["shield", "rage"] else 1
	var dead := id in ["raise", "corpse_blast"]
	var pts := PackedVector2Array()
	for i in sim.pos.size():
		if sim.side[i] != side or i == sim.necro_id:
			continue
		var st := sim.state[i]
		if dead and st == BattleSim.State.DEAD or not dead and st <= BattleSim.State.ADVANCE:
			pts.append(sim.pos[i])
	if pts.size() >= 3:
		spells.cast_at(id, spells.best_spot(id, pts, side, dead))


## Measuring aid: strike a priest once it is in the fight — undead near enough to banish, when a
## player notices it (PT-09) — otherwise one of the five front-most fighting humans.
func _bot_strike() -> void:
	var front: Array[int] = []
	for i in sim.pos.size():
		if sim.side[i] == 1 and sim.state[i] == BattleSim.State.ADVANCE:
			var priest := sim.kind_names[sim.kind[i]] == "priest"
			if priest and not sim._enemies_near(i, 30.0).is_empty():
				_lightning(sim.pos[i])
				return
			front.append(i)
	if front.is_empty():
		return
	front.sort_custom(func(a: int, b: int) -> bool: return sim.pos[a].x < sim.pos[b].x)
	var pick := front[_bot_rng.randi_range(0, mini(4, front.size() - 1))]
	_lightning(sim.pos[pick])


# ---------------------------------------------------------------- record and replay (#75)


## The battle takes its first step (Space, or a bot): into the journal; the recording starts.
func _on_go() -> void:
	_look = false
	var n := [0, 0]
	for i in sim.pos.size():
		n[sim.side[i]] += 1
	var form := "%s %d%%" % [sim.undead_formation, roundi(sim.form_strength * 100.0)]
	Metrics.log_event("battle go: formation %s, undead %d vs humans %d" % [form, n[0], n[1]])
	if _replay or Metrics.journal_dir == "":
		return
	var start := _record_start()
	if not start.is_empty():
		record = BattleRecord.new()
		record.start = start


## What the battle needs to be set up again; the act gym gives its run. {} — nothing to record.
func _record_start() -> Dictionary:
	return {}


func _record_done(winner: int) -> void:
	var res := {
		"winner": winner,
		"time": snappedf(sim.time, 0.1),
		"undead_lost": sim.killed[0],
		"humans_dead": sim.killed[1],
	}
	if not _replay:
		record.result = res
		var path := Metrics.next_file("battle", "json")
		record.save(path)
		Metrics.log_event("battle recorded: %s (%d moves)" % [path.get_file(), record.moves.size()])
	else:
		var same := true
		for k in res:
			same = same and is_equal_approx(float(res[k]), float(record.result.get(k, -1)))
		print(
			(
				"replay %s: played %s, replayed %s"
				% ["SAME" if same else "DIFFERS", record.result, res]
			)
		)
		Metrics.log_event("replay %s" % ("same" if same else "differs"))
		if _report or DisplayServer.get_name() == "headless":
			get_tree().quit.call_deferred()
	record = null


func _replay_move(m: Array) -> void:
	match str(m[1]):
		"bolt":
			_lightning(Vector2(m[2], m[3]))
		"cast":
			_cast(str(m[2]), Vector2(m[3], m[4]))


# ---------------------------------------------------------------- HUD


func _text(p: Vector2, s: String, size: int, c: Color) -> void:
	_hud.draw_string(_font, p + Vector2(0, size), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


func _panel(r: Rect2) -> void:
	Frame.chip(_hud, r)  # PT-26 (#109): stone and bone


func _draw_hud() -> void:
	if sim == null:
		return
	_tip = {}
	if not _before_start():  # PT-28 (#124): before it the plaque at the top tells the numbers
		_draw_battle_bar()
	if not looking():
		_draw_field_chips()
	_draw_hover_card()
	if not _before_start():  # before it the placement's panel stands there (PT-27)
		_draw_lightning_ui()
	_draw_abilities_ui()
	if looking():
		var form := str(_formations[sim.undead_formation]["title"])
		var names := ["Ваш строй: %s %d%%" % [form, roundi(sim.form_strength * 100.0)], "Люди"]
		if not _scout.is_empty():
			names[1] = "Люди: " + UndeadFormations.scout_line(_scout, _formations)
		BattleLook.draw(_hud, _font, sim, names)
	elif not running and sim.time == 0.0:
		_placing_ui.draw_blocks(_hud, _font)
		_draw_start_card(_start_card())
		_placing_ui.draw_panel(_hud, _font, sim, [_formations, _advice, _rituals()], _mouse)
	elif sim.winner >= 0:
		_result()
	elif not running:
		_centre_box(["Пауза", "Пробел — продолжить"])
	if overlay:
		var o := (
			"fps %d  худший кадр %.1f мс  симуляция %.2f мс  юнитов %d  seed %d"
			% [Engine.get_frames_per_second(), _worst_shown, _sim_ms, sim.pos.size(), Rng.gen.seed]
		)
		_text(Vector2(8, 36), o, 5, GLOW)
	if not _tip.is_empty():
		_tip["fit"] = true
		UnitInfo.draw_card(_hud, _tip_at, _tip)


## In a battle: who still fights at the top left, the clock and «×2» at the right, the king's (or
## the general's) health between them. PT-28 (#124): the key hints gone — «×2» is a button.
func _draw_battle_bar() -> void:
	var fighting := [BattleSim.State.ADVANCE, BattleSim.State.FLANK]
	var undead := sim.count(0, fighting)
	var humans := sim.count(1, fighting)
	var fleeing := sim.count(1, [BattleSim.State.ROUT])
	_panel(Rect2(6, 6, 300, 18))
	var line := (
		"Нежить %d   Люди %d   бегут %d   сбежали %d" % [undead, humans, fleeing, sim.escaped]
	)
	_text(Vector2(11, 11), line, 6, BONE)
	_panel(Rect2(584, 6, 50, 18))
	_text(Vector2(590, 11), "%5.1f с" % _clock(), 6, BONE_DIM)
	_fast_rect = Rect2(560, 7, 20, 16)
	var over := _fast_rect.has_point(_mouse)
	Frame.button(_hud, _fast_rect, _fast, over, GLOW)
	_text(_fast_rect.position + Vector2(4, 4), "×2", 6, GLOW if _fast or over else BONE_DIM)
	if over:
		_tip = {"title": "Ускорить бой", "lines": ["Клавиша F"], "c": GLOW}
		_tip_at = _fast_rect.position + Vector2(-60, 20)
	_draw_king_bar()


func _start_lines() -> Array:
	return ["Состав %s" % army_id, _armies[army_id]["title"], "Пробел — начать бой"]


## PT-22 (#92): the card before a battle says only who stands against whom and what to do —
## {kicker, title, general, goal, notes}; the land and the weather are chips on the side.
func _start_card() -> Dictionary:
	var lines := _start_lines()
	return {"kicker": "", "title": str(lines[0]), "notes": lines.slice(1, lines.size() - 1)}


## The side chips of the field (the land, the weather, a feature): [[text, colour]].
func _field_chips() -> Array:
	return []


## PT-28 (#124): a small plaque at the top (ui/battle_plaque.gd), the rest in its card.
func _draw_start_card(c: Dictionary) -> void:
	var n := [0, 0]
	for i in sim.pos.size():
		n[sim.side[i]] += 1
	var what := [c, n, _start_details(c), UnitPower.sides(sim)]  # PT-33: the powers too
	var card := BattlePlaque.draw(_hud, _font, what, _mouse)
	if not card.is_empty():
		_tip = card
		_tip_at = card["at"]


## What the plaque's card tells: the general, the goal with its prize, what was prepared, the
## scouts, the army's bonuses.
func _start_details(c: Dictionary) -> Array:
	var lines: Array = []
	for l in [c.get("general", ""), c.get("goal", "")] + c.get("notes", []):
		if str(l) != "":
			lines.append(str(l))
	if not _scout.is_empty():  # PT-20: who stands in front
		lines.append("Разведка: " + UndeadFormations.scout_line(_scout, _formations))
	var bonus := _army_lines()
	if not bonus.is_empty():
		lines.append(" · ".join(bonus))
	return lines


func _w(s: String, size: int) -> float:
	return _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## PT-26: «Осмотр строя» — the panels step aside, both sides framed (ui/battle_look.gd).
func set_look(on: bool) -> void:
	_look = on
	Sfx.play("page" if on else "click", -8.0)
	Metrics.log_event("look %s" % ("on" if on else "off"))


func looking() -> bool:
	return _look and _before_start()


## The chips at the top right, under the run's line: always there in a battle, never in the way.
## PT-28 (#124): a chip says what it is («Болото»), what it does shows in its card on hover.
func _draw_field_chips() -> void:
	var y := 42.0
	var m := _mouse
	var chips := _field_chips()
	for chip in chips:
		var all := str(chip[0]).split(" — ", true, 1)
		var s := all[0]
		var w := _w(s, 5)
		var r := Rect2(634 - w - 10, y, w + 10, 12)
		_panel(r)
		_text(Vector2(634 - w - 5, y + 3), s, 5, chip[1])
		if all.size() > 1 and r.has_point(m):
			_tip = {"title": s, "lines": [all[1]], "c": chip[1]}
			_tip_at = Vector2(640.0, 44.0 + chips.size() * 13.0)  # under the chips, at the right
		y += 13.0


## M08: the king's health across the top while he stands; PT-22 — or the elite's general's.
func _draw_king_bar() -> void:
	var k := sim.king_id
	var title := "Король Бенедикт III"
	if k < 0:
		k = general_id()
		title = "Генерал: " + UnitInfo.unit_name(sim.kind_names[sim.kind[k]]) if k >= 0 else ""
	if k < 0 or sim.state[k] > BattleSim.State.ROUT:
		return
	var r := Rect2(312, 6, 242, 18)
	_panel(r)
	_text(r.position + Vector2(6, 3), title, 5, Color("#e8c15a"))
	var full := sim.k_hp[sim.kind[k]] * tuning.hp_mul
	var bar := Rect2(r.position + Vector2(6, 11), Vector2(r.size.x - 12, 3))
	_hud.draw_rect(bar, EDGE)
	var left := clampf(sim.hp[k] / full, 0.0, 1.0)
	_hud.draw_rect(Rect2(bar.position, Vector2(bar.size.x * left, 3)), Color("#e8c15a"))


## PT-22: the elite's general on the field, -1 — none.
func general_id() -> int:
	return sim.general_id


## M16: whether abilities are on and how often they fired this battle, per side.
func _draw_abilities_ui() -> void:
	if game:
		return  # a gym's counter, not part of the game
	var line := "Способности: выкл (B)"
	if abilities_on:
		line = (
			"Способности (B): нежить %d  люди %d"
			% [int(sim.ability_counts_side[0]), int(sim.ability_counts_side[1])]
		)
	_text(Vector2(8, 26), line, 5, GLOW if abilities_on else BONE_DIM)


## Lightning readiness: a bar at the bottom left and a reticle under the mouse.
## PT-12: what is under the mouse — the lightning panel, or a unit when the battle is paused or
## not started yet (or Shift is held): its card with health, damage, ability.
func _draw_hover_card() -> void:
	var m := _mouse
	if Rect2(6, 322, 96, 20).has_point(m) and not _before_start():
		UnitInfo.draw_card(_hud, m + Vector2(8, -96), UnitInfo.lightning_card(tuning))
		return
	if (
		_bar.armed != ""
		or (running and not Input.is_key_pressed(KEY_SHIFT))
		or _placing_ui.hovering() and _before_start()
	):
		return
	if _before_start() and m.y > ArmyPlacement.PANEL.position.y:
		return
	var best := -1
	var best_d := 64.0  # within 8 px of the unit's middle
	for i in sim.pos.size():
		if sim.state[i] <= BattleSim.State.ROUT:
			var d := m.distance_squared_to(sim.pos[i] + Vector2(0, -6))
			if d < best_d:
				best_d = d
				best = i
	if best >= 0:
		var card := UnitInfo.unit_card(sim.kind_names[sim.kind[best]], tuning, sim.hp[best])
		UnitInfo.draw_card(_hud, m + Vector2(12, 8), card)


func _draw_lightning_ui() -> void:
	var ready := 1.0 - _bolt_cd / maxf(0.01, tuning.lightning_cooldown)
	_panel(Rect2(6, 322, 96, 20))
	_text(Vector2(11, 326), "Молния", 5, BONE)
	_hud.draw_rect(Rect2(11, 334, 86, 4), EDGE)
	_hud.draw_rect(Rect2(11, 334, 86 * ready, 4), GLOW if ready >= 1.0 else BONE_DIM)
	if running and sim.winner < 0 and _bar.armed == "":
		var m := _mouse
		var c := Color(GLOW, 0.8) if ready >= 1.0 else Color(BONE_DIM, 0.5)
		_hud.draw_arc(m, tuning.lightning_radius, 0.0, TAU, 24, c, 1.0)
		_hud.draw_rect(Rect2(m - Vector2(0.5, 0.5), Vector2.ONE), c)


func _centre_box(lines: Array, top := 150.0) -> void:
	var w := 0.0
	for l in lines:
		w = maxf(w, _font.get_string_size(str(l), HORIZONTAL_ALIGNMENT_LEFT, -1, 6).x)
	var r := Rect2(320 - w / 2 - 10, top, w + 20, lines.size() * 12 + 12)
	Frame.panel(_hud, r, "stone", 1)
	for i in lines.size():
		var lw := _font.get_string_size(str(lines[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, 6).x
		_text(Vector2(320 - lw / 2, r.position.y + 8 + i * 12), str(lines[i]), 6, BONE)


func _result() -> void:
	var title := "Победа нежити" if sim.winner == 0 else "Некромант пал"
	var undead_total := sim.count(0, [0, 1, 2, 3, 4])
	_centre_box(
		[
			title,
			"Время боя: %.1f с" % _clock(),
			"Потери нежити: %d из %d" % [sim.killed[0], undead_total],
			"Людей убито: %d" % sim.killed[1],
			"Бежали: %d, спаслись: %d" % [sim.routed, sim.escaped],
			"R — заново, 8/9 — другой состав",
		]
	)
