extends "res://scenes/gyms/battle_gym.gd"
## M04 run gym: the battles of data/balance/run.json in a row with one army. After a win our
## fallen get up (except those banished by priests), the bodies give souls and the «После боя»
## screen buys more undead.
## Enter / «Дальше» — next battle (it waits for Space), R — a new run.
## Arguments as in the battle gym, plus --autorun (a bot buys and goes on — for measuring;
## with --report the run's numbers are printed when it ends).

const RUN_PATH := "res://data/balance/run.json"
const OPEN_DELAY := 1.0  ## the souls fly first, then the screen opens
## measuring bot: what it buys, in turn, while souls and the limit allow
const BOT_ORDER: Array[String] = [
	"skeleton_warrior",
	"skeleton_warrior",
	"skeleton_archer",
	"zombie",
	"skeleton_warrior",
	"skeleton_archer",
	"bone_rider",
	"bone_knight",
	"skeleton_warrior",
	"ghost",
	"ghoul",
	"bone_mage",
	"skeleton_warrior",
	"banshee",
	"abomination",
]

var run: ArmyRun
var _run_cfg: Dictionary
var _screen: HarvestScreen
var _open_t := -1.0
var _over := ""  ## why the run ended, "" while it goes on
var _autorun := false
var _bot_buys := BOT_ORDER  ## --buy=legion: the measuring bot hires skeleton warriors only (PT-22)
var _shop_t := 0.0
var _run_seed := 0  ## drawn once per run: every battle of the run is the same for one --seed


func _ready() -> void:
	_run_cfg = JSON.parse_string(FileAccess.get_file_as_string(RUN_PATH))
	_autorun = OS.get_cmdline_user_args().has("--autorun")
	if OS.get_cmdline_user_args().has("--buy=legion"):
		_bot_buys = ["skeleton_warrior"]
	super()
	_screen = HarvestScreen.new()
	_screen.tuning = tuning
	_bar.get_parent().add_child(_screen)
	Metrics.log_event("run start: army %d / %d" % [run.size(), run.limit])


func _army() -> Dictionary:
	_ensure_run()
	return run.battle_army()


func _ensure_run() -> void:
	if run == null:
		run = ArmyRun.new()
		run.setup(_run_cfg, _roster)
		_run_seed = Rng.gen.randi()


## PT-27 (#115): the undead's placement lives in the run (saved with it, kept for the next battle).
func _current_layout() -> Dictionary:
	return run.layout if run != null else layout


func _set_layout(l: Dictionary) -> void:
	super(l)
	if run != null:
		run.layout = l


func _battle_seed() -> int:
	return (_run_seed + run.battle * 7919) & 0x7fffffff


func _new_run() -> void:
	run = null
	_over = ""
	_open_t = -1.0
	_screen.visible = false
	_restart()
	running = false
	Metrics.log_event("run start: army %d / %d" % [run.size(), run.limit])


func _after_battle(winner: int) -> void:
	if winner == 1:
		var necro_fell := sim.state[sim.necro_id] > BattleSim.State.ROUT
		_over = "Некромант пал" if necro_fell else "Нежить кончилась"
		Metrics.log_event("run lost at battle %d of %d" % [run.battle + 1, run.battles()])
		_finish()
		return
	var h := run.harvest(sim)
	for id in h["crumbled"]:  # raised in this battle: back to the bodies they came from
		sim.state[id] = BattleSim.State.CONSUMED
	for id in h["risen"]:  # our fallen stand up again
		sim.state[id] = BattleSim.State.ADVANCE
		sim.hp[id] = sim.k_hp[sim.kind[id]] * tuning.hp_mul
	_view.harvest(HarvestScreen.SOUL_AT, h["crumbled"], h["risen"])
	Metrics.log_event(
		(
			"harvest: bodies %d, souls +%d → %d, risen %d, banished %d, army %d / %d"
			% [run.bodies, run.gain, run.souls, run.risen, run.lost, run.size(), run.limit]
		)
	)
	_open_t = OPEN_DELAY


func _physics_process(delta: float) -> void:
	super(delta)
	if _open_t > 0.0:
		_open_t -= delta
		if _open_t <= 0.0:
			_open_screen()
			_shop_t = 1.0
	if _autorun and _screen.visible:
		_shop_t -= delta
		if _shop_t <= 0.0:
			_bot_shop()
			_next()


## The souls fly in, then this opens; the rewards gym (M06) puts the elite's pick first.
func _open_screen() -> void:
	_screen.open(run, _last_battle())


func _last_battle() -> bool:
	return run.battle + 1 >= run.battles()


func _next() -> void:
	Metrics.log_event("bought %s, souls left %d" % [JSON.stringify(run.bought), run.souls])
	run.next_battle()
	_screen.visible = false
	if run.battle >= run.battles():
		run.battle = run.battles() - 1  # stays on the last one for the HUD
		_over = "Акт пройден"
		Metrics.log_event("run won: army %d / %d, souls %d" % [run.size(), run.limit, run.souls])
		_finish()
		return
	_restart()
	running = _autorun  # the player looks at the formation first and starts with Space (PT-13)


func _finish() -> void:
	if _report:
		for ev in Metrics.events:
			print(ev)
		get_tree().quit()


## Measuring aid: buy in a fixed rotation while souls and the limit allow.
func _bot_shop() -> void:
	var k := 0
	var misses := 0
	while misses < _bot_buys.size():
		misses = 0 if run.buy(_bot_buys[k % _bot_buys.size()]) else misses + 1
		k += 1
		if misses >= _bot_buys.size() and run.souls >= run.place_price() * 2:
			misses = 0 if run.buy_places() else misses  # PT-31: a full army buys places


func _unhandled_input(e: InputEvent) -> void:
	if _screen.visible:
		if e is InputEventMouseButton and e.pressed:
			var mb := e as InputEventMouseButton
			var what := _screen.click(mb.position, mb.button_index == MOUSE_BUTTON_RIGHT)
			Metrics.log_event("screen click %s → %s" % [mb.position.round(), what])
			if what == "next":
				Sfx.play("click", -4.0)
				_next()
		elif e is InputEventKey and e.pressed and not e.echo:
			if (e as InputEventKey).physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
				Sfx.play("click", -4.0)
				_next()
		return
	if e is InputEventKey and e.pressed and not e.echo:
		var key := (e as InputEventKey).physical_keycode
		if key == KEY_R and not game:
			_new_run()
			return
		if key in [KEY_8, KEY_9, KEY_B]:  # the run brings its own armies
			return
	super(e)


# ---------------------------------------------------------------- HUD


func _run_line() -> String:
	return (
		"Бой %d/%d  Армия %d/%d  Души %d"
		% [run.battle + 1, run.battles(), run.size(), run.limit, run.souls]
	)


func _start_lines() -> Array:
	return [
		"Бой %d из %d: %s" % [run.battle + 1, run.battles(), run.title()],
		"Армия %d / %d   души %d" % [run.size(), run.limit, run.souls],
		"Пробел — начать бой · F — ×2",
	]


func _result() -> void:
	if _over == "":
		return  # a win: the harvest and the screen tell it
	var lines := [_over]
	if _over == "Акт пройден":
		lines.append("Армия %d / %d, души %d" % [run.size(), run.limit, run.souls])
	else:
		lines.append("Забег окончен: бой %d из %d" % [run.battle + 1, run.battles()])
	lines.append("R — новый забег")
	_centre_box(lines)


func _draw_hud() -> void:
	super()
	if sim == null or run == null or _before_start():
		return  # PT-28 (#124): before the battle only the plaque at the top
	var line := _run_line()
	var w := _font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 5).x
	_panel(Rect2(634 - w - 10, 26, w + 10, 12))
	_text(Vector2(634 - w - 5, 29), line, 5, GLOW)
