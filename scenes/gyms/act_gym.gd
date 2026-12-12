extends "res://scenes/gyms/events_gym.gd"
## M08/M09 act gym: the whole act — cutscene CS01 (the chancellery refuses), the map, battles,
## rewards, places, CS02 at the gate (the king's third letter), the king himself in the capital
## battle, CS03 on the throne (the stamp «ОДОБРЕНО») and the run's results; an obituary on a loss;
## «Новый забег» starts over.
## Cutscenes: content/cutscenes/act1.json; cards: content/story/act1.json.
## Arguments as in the events gym; the --autorun bot skips cutscenes and clicks through cards.
## Looks without playing: --demo=cs01|cs02|cs03|letter|win|lose|king.
## --replay=<path to battle_NN.json> (decision #75): a battle the player fought, again from the
## run as it was at its start and the player's moves; at its end says whether it came out the same.
## In the game (scenes/main.tscn, game = true) the run is saved after every move; `resume` set
## before it enters the tree continues a saved run; the end card also offers the main menu.

signal menu_requested

const STORY_PATH := "res://content/story/act1.json"
const CUTS_PATH := "res://content/cutscenes/act1.json"
const INK := Color("#a8323a")
const HINTS_PATH := "res://content/tutorial/act1.json"
const BATTLE_HINTS: Array[String] = ["bolt", "mana", "card"]

var resume := {}  ## a saved run to continue (SaveGame.read()), set by the game before _ready
var _story: Dictionary
var _cuts: Dictionary
var _cut: Cutscene
var _after_cut := ""  ## what comes after the cutscene playing: intro | capital | won
var _card := ""  ## the story card open: letter | end
var _letter_done := false
var _cut_id := ""  ## the cutscene playing (its music)
var _won := false  ## the end card is a victory
var _hints: Dictionary
var _tutor: HintLine
var _tutor_id := ""


func _ready() -> void:
	_story = JSON.parse_string(FileAccess.get_file_as_string(STORY_PATH))
	_cuts = JSON.parse_string(FileAccess.get_file_as_string(CUTS_PATH))
	super()
	_cut = Cutscene.new()
	_bar.get_parent().add_child(_cut)
	_cut.finished.connect(_on_cut_done)
	_hints = JSON.parse_string(FileAccess.get_file_as_string(HINTS_PATH))["hints"]
	_tutor = HintLine.new()
	_bar.get_parent().add_child(_tutor)
	if game:  # PT-28: no key-hint line — the lessons teach the keys (the map's: map.json)
		_map.keys = ""
	var replay := _replay_arg()
	if replay != null:
		resume = replay.start["save"]
	if resume.is_empty():
		_show_intro()
	else:
		_load(resume)
	if replay != null:
		_replay_battle(replay)
	for a in OS.get_cmdline_user_args():
		match a:
			"--demo=cs02", "--demo=cs03":
				_play(a.trim_prefix("--demo="), "")
			"--demo=letter":
				_cut.visible = false
				var c: Dictionary = _story["letter"]
				_card = "letter"
				_story_card("letter", str(c["text"]), str(c["choice"]), str(c["hint"]))
			"--demo=win", "--demo=lose":
				_cut.visible = false
				_show_end(a == "--demo=win")
			"--demo=king":
				_cut.visible = false
				_letter_done = true
				_target = kingdom.capital
				run.place = str(kingdom.regions[_target]["name"])
				_map.visible = false
				_restart()
				running = true


func _new_run() -> void:
	super()
	_letter_done = false
	_show_intro()


## «Продолжить»: the saved run on its map, without the opening cutscene.
func _load(d: Dictionary) -> void:
	_run_seed = int(d["seed"])
	run.load_save(d["run"])
	rewards.load_save(d["rewards"])
	kingdom = Kingdom.new()  # a new object: the map bakes its land again
	kingdom.load_save(_kcfg, d["kingdom"])
	events.setup(_ecfg, run, rewards, kingdom)
	events.load_save(d["events"])
	_rng.seed = _run_seed + 101
	_letter_done = bool(d["letter"])
	_target = -1
	_show_map()
	_map.toast("Поход продолжается")
	Metrics.log_event("continue a saved run: turn %d" % (kingdom.turn + 1))


func _save() -> void:
	if not game or _over != "":
		return
	SaveGame.write(_save_dict())


func _save_dict() -> Dictionary:
	return {
		"seed": _run_seed,
		"run": run.to_save(),
		"rewards": rewards.to_save(),
		"kingdom": kingdom.to_save(),
		"events": events.to_save(),
		"letter": _letter_done,
	}


## The battle's record starts from the run as it is now and the region fought for.
func _record_start() -> Dictionary:
	return {"save": _save_dict(), "target": _target}


func _replay_arg() -> BattleRecord:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--replay="):
			var path := a.trim_prefix("--replay=")
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if d is Dictionary:
				return BattleRecord.from_dict(d)
			push_error("no battle record at %s" % path)
	return null


func _replay_battle(r: BattleRecord) -> void:
	_cut.visible = false
	_target = int(r.start["target"])
	run.place = str(kingdom.regions[_target]["name"])
	_map.visible = false
	_replay = true
	record = r
	_restart()
	running = true
	Metrics.log_event("replay of «%s», %d moves" % [run.place, r.moves.size()])


## Every move ends here (a battle won, a place visited): the checkpoint.
func _take(id: int) -> void:
	super(id)
	_save()


func _play(id: String, after: String) -> void:
	_cut_id = id
	_after_cut = after
	_cut.play(_cuts[id])
	if _autorun:
		_cut.skip()


func _on_cut_done() -> void:
	match _after_cut:
		"intro":
			_map.toast(str(_story["intro"]["hint"]))
			_save()
		"capital":
			_letter_done = true
			_pick(kingdom.capital)
		"won":
			_show_end(true)


func _show_intro() -> void:
	_play("cs01", "intro")


func _story_card(key: String, text: String, choice: String, hint: String) -> void:
	var c: Dictionary = _story[key]
	_mode = "story"
	_dialog.open(str(c["title"]), text, [{"label": choice, "hint": hint, "ok": true}])
	_dialog.stamp = str(c.get("stamp", ""))
	_dialog.stamp_color = INK
	_dialog_t = 0.4


## Before the capital: CS02 at the gate, the king's third letter.
func _pick(id: int) -> void:
	if id >= 0 and id == kingdom.capital and kingdom.can_attack(id) and not _letter_done:
		_play("cs02", "capital")
		return
	super(id)


func _bot_pick() -> int:
	return -1 if _cut.visible else super()


func _calm() -> bool:
	return not _cut.visible and super()


func _choose(i: int) -> void:
	if _mode != "story":
		super(i)
		return
	_dialog.visible = false
	_mode = ""
	match _card:
		"letter":
			_letter_done = true
			_pick(kingdom.capital)
		"end":
			if i == 1:
				menu_requested.emit()
				return
			_new_run()


## After the capital there is nothing left to hire for: straight on to the throne.
func _open_screen() -> void:
	if _target == kingdom.capital:
		_next()
		return
	super()


func _next() -> void:
	var was_capital := _target == kingdom.capital
	super()
	if was_capital and _over == "Акт пройден":
		_play("cs03", "won")


func _after_battle(winner: int) -> void:
	super(winner)
	if winner == 1:
		_show_end(false)


## The last card of a run: the stamp on the throne, or an obituary.
func _show_end(won: bool) -> void:
	var stats := (
		"ходов %d · армия %d · душ %d · золота %d · реликвий %d · побед %d"
		% [
			kingdom.turn,
			run.size(),
			run.souls,
			rewards.gold,
			rewards.relics.size(),
			rewards.wins,
		]
	)
	unlock("run_done")  # PT-24 (M10)
	unlock("won" if won else "lost")
	if not opened_now.is_empty():
		stats += "\nОткрыто для новых походов: " + ", ".join(opened_now)
	var text := str(_story["victory"]["text"])
	if not won:
		var lines: Array = _story["obituaries"]
		text = str(lines[_rng.randi_range(0, lines.size() - 1)]).format({"turn": kingdom.turn + 1})
		if sim != null:  # PT-29 (#129): what went wrong in the last battle
			var mana := spells.mana if spells != null else -1.0
			var why := LossReport.why(sim, _formations["names"], mana)
			text += "\n\n[-Почему не вышло:]\n" + "\n".join(why)
	_card = "end"
	_won = won
	_story_card("victory" if won else "defeat", text, "Новый забег", stats)
	if game:
		SaveGame.clear()  # the run is over: nothing to continue
		_dialog.choices.append({"label": "В главное меню", "hint": "", "ok": true})


func _result() -> void:
	if _card == "end" and _dialog.visible or _cut.visible:
		return  # the end card or the cutscene tells it
	super()


## A click on a hint closes it (and does nothing else).
func _input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb != null and mb.pressed and _tutor != null and _tutor.hit(mb.position):
		_tutor.close()
		Sfx.play("click", -6.0)
		get_viewport().set_input_as_handled()
		return
	super(e)


func _unhandled_input(e: InputEvent) -> void:
	if _cut.visible:  # a click or a key goes on, Esc skips the whole scene (PT-14)
		var key := e as InputEventKey
		if key != null and key.pressed and not key.echo:
			if key.physical_keycode == KEY_ESCAPE:
				_cut.skip()
			else:
				_cut.advance()
			get_viewport().set_input_as_handled()  # Esc skips here, not pauses
		elif e is InputEventMouseButton and e.pressed:
			_cut.advance()
		return
	super(e)


func _process(delta: float) -> void:
	super(delta)
	_tutor.visible = not looking()  # PT-26: the look shows the field alone
	if game:
		Music.play(_music_now())
		_teach()


## The music follows what is on screen: the gate cutscene and the capital — the king's theme;
## the obituary — silence.
func _music_now() -> String:
	var place := "battle"
	if _cut.visible:
		place = "boss" if _cut_id == "cs02" else "menu"
	elif _card == "end" and _dialog.visible:
		place = "menu" if _won else ""
	elif _dialog.visible and _mode in ["event", "shop", "camp", "forge"]:
		place = "rest"  # PT-22: a quiet tune at a place
	elif _map.visible or _screen.visible or _reward.visible:
		place = "map"
	elif _target == kingdom.capital:
		place = "boss"
	elif _target >= 0 and kingdom.regions[_target]["type"] == "elite":
		place = "elite"  # the general's own theme
	return place


## Teaching through play (game only): the first hint whose moment has come and that this player
## has not seen yet; it closes early once done or when its screen is gone.
func _teach() -> void:
	if not Settings.hints_on:
		if _tutor.showing():
			_tutor.close()
		return
	if _tutor.showing():
		if _hint_over():
			_tutor.close()
		return
	for id in _hints_due():
		if Settings.hints_seen.has(id):
			continue
		Settings.hints_seen.append(id)
		Settings.save()
		_tutor_id = id
		var h: Dictionary = _hints[id]
		var y := 46.0 if id in BATTLE_HINTS else (34.0 if id == "harvest" else 326.0)
		if id in ["ritual", "formation", "split"]:
			y = 316.0  # right over the row under the field (PT-28 #124: the bribe, «Запугать» in it)
		_tutor.show_text(str(h["text"]), y)
		Metrics.log_event("hint: %s" % id)
		return


func _hints_due() -> Array[String]:
	if _cut.visible or _dialog.visible or _reward.visible:
		return []
	if _screen.visible:
		return ["harvest"]
	if _map.visible:
		return ["map"] if kingdom.turn >= 1 else []
	if _before_start():  # PT-25: the row before a battle, once a bribe or a fright is in reach
		var due: Array[String] = ["formation"]
		if Settings.hints_seen.has("formation"):  # PT-29 (#127): splitting comes after placing
			due.append("split")
		for rt in _rituals():
			if bool(rt["ok"]) and str(rt["id"]) in ["bribe", "scare"]:
				due.append("ritual")
				break
		return due
	if not running or sim.winner >= 0:
		return []
	var due: Array[String] = []
	if _clock() > 1.5:
		due.append("bolt")
	if spells != null and not spells.known.is_empty():  # the first spell known can be cast
		var cost := float(spells.spells[spells.known[0]]["cost"])
		if spells.mana >= cost:
			due.append("mana")
	if _clock() > 20.0 and Settings.hints_seen.has("mana"):  # mana matters more: it goes first
		due.append("card")
	return due


func _hint_over() -> bool:
	var over := false
	match _tutor_id:
		"formation":
			over = not _before_start() or placed > 0
		"split":
			over = not _before_start() or _placing_ui.layout.keys().any(func(k): return "#" in k)
		"ritual":
			over = not _before_start() or run.bribe or run.scare
		"bolt":
			over = _bolt_cd > 0.0 or sim.winner >= 0
		"mana":
			var cast := 0
			if spells != null:
				for id in spells.casts:
					cast += int(spells.casts[id])
			over = spells == null or cast > 0 or sim.winner >= 0
		"card":
			over = sim.winner >= 0
		"harvest":
			over = not _screen.visible
		"map":
			over = not _map.visible or _dialog.visible
	return over
