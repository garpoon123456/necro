extends "res://scenes/gyms/rewards_gym.gd"
## M07 events gym: the act with its places alive — events «?» with a choice, Хорст's shop for
## gold, the camp (content/events/act1.json). Everything else as in the rewards gym.
## Arguments as in the rewards gym; the --autorun bot takes an event's first choice it can, buys
## the first goods it can afford and leaves, and takes the camp's first choice.
## --demo=event|shop|camp opens that dialog at once, to look at it.

const EVENTS_PATH := "res://content/events/act1.json"

var events: RunEvents
var _ecfg: Dictionary
var _dialog: DialogScreen
var _place := -1  ## the region whose dialog is open
var _mode := ""  ## event | shop | camp
var _event: Dictionary
var _goods: Array[Dictionary] = []
var _bought: Array[int] = []
var _rng := RandomNumberGenerator.new()
var _dialog_t := 0.0
var _unit_atlas_rows: Dictionary  ## units.json rows: the forge's pictures


func _ready() -> void:
	_ecfg = JSON.parse_string(FileAccess.get_file_as_string(EVENTS_PATH))
	super()
	_dialog = DialogScreen.new()
	_dialog.icons = load("res://assets/sprites/units.png")
	_bar.get_parent().add_child(_dialog)
	_unit_atlas_rows = (
		JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/units.json"))["rows"]
	)
	for a in OS.get_cmdline_user_args():
		for t in ["event", "shop", "camp", "forge"]:
			if a == "--demo=" + t:
				for id in kingdom.regions.size():
					if kingdom.regions[id]["type"] == t:
						rewards.gold = 140
						rewards.unit_ups = {"skeleton_warrior": 2}  # the forge shows a tier 3 next
						_open_place(id)
						break


func _new_kingdom() -> void:
	super()
	events = RunEvents.new()
	events.setup(_ecfg, run, rewards, kingdom)
	_rng.seed = _run_seed + 101


func _pick(id: int) -> void:
	if kingdom.can_attack(id) and kingdom.regions[id]["type"] in ["treasure", "crypt"]:
		var crypt: bool = kingdom.regions[id]["type"] == "crypt"
		Metrics.log_event(
			(
				"turn %d: %s «%s»"
				% [kingdom.turn + 1, "crypt" if crypt else "the pass", kingdom.regions[id]["name"]]
			)
		)
		Sfx.play("rise" if crypt else "level", -6.0)
		_open_pick("crypt" if crypt else "pass", id)
		return
	if kingdom.can_attack(id) and kingdom.regions[id]["type"] in ["event", "shop", "camp", "forge"]:
		Metrics.log_event(
			(
				"turn %d: %s «%s», 0 defenders"
				% [kingdom.turn + 1, kingdom.regions[id]["type"], kingdom.regions[id]["name"]]
			)
		)
		_open_place(id)
		return
	super(id)


func _open_place(id: int) -> void:
	_place = id
	_mode = str(kingdom.regions[id]["type"])
	var place := str(kingdom.regions[id]["name"])
	match _mode:
		"event":
			_event = events.next_event(_rng)
			var e_choices := _list(_event["choices"])
			_dialog.open(
				str(_event["title"]), str(_event["text"]), e_choices, _event["id"], "event"
			)
		"shop":
			_goods = events.shop_goods(_rng)
			_bought.clear()
			_dialog.open(place, str(_ecfg["shop"]["text"]), _shop_choices(), "shop", "shop")
		"camp":
			_dialog.open(
				place, str(_ecfg["camp"]["text"]), _list(_ecfg["camp"]["choices"]), "camp", "camp"
			)
		"forge":  # PT-22 (#88): the undead's upgrades for gold
			_dialog.open(place, str(_ecfg["forge"]["text"]), _forge_choices(), "forge", "forge")
	_dialog_t = 0.8


func _list(choices: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var lv: Dictionary = rewards.cfg["win"]  # PT-23: the numbers from the data, never stale
	var nums := {"level_limit": int(lv["limit"]), "level_mana": int(lv["mana"])}
	for c in choices:
		var hint := str(c["hint"]).format(nums)
		out.append({"label": c["label"], "hint": hint, "ok": events.can(c)})
	return out


func _shop_choices() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in _goods.size():
		var g := _goods[i]
		var name := "Мешок душ" if g["kind"] == "souls" else rewards.title(g)
		var hint := "+%d душ" % int(g["souls"]) if g["kind"] == "souls" else rewards.text(g)
		if g["kind"] == "relic":  # PT-33: the rarity sets the price
			var tier: String = Rarity.WORD["relic"][Rarity.of(g, rewards.cfg)]
			hint = "%s%s. %s" % [tier.left(1).to_upper(), tier.substr(1), hint]
		var sold := _bought.has(i)
		(
			out
			. append(
				{
					"label":
					"%s — %d золота%s" % [name, int(g["price"]), " (куплено)" if sold else ""],
					"hint": hint,
					"ok": not sold and rewards.gold >= int(g["price"]),
				}
			)
		)
	out.append({"label": "Уйти", "hint": "золота: %d" % rewards.gold, "ok": true})
	return out


## The forge's rows: every known type's next upgrade and its price, then «Уйти».
func _forge_choices() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for kind in _forge_kinds():
		var up := rewards.up_next(kind)
		var n := int(rewards.unit_ups.get(kind, 0)) + 1
		var total := (rewards.cfg["unit_ups"][kind] as Array).size()
		(
			out
			. append(
				{
					"label":
					(
						"%s: %s — %d золота"
						% [HarvestScreen.NAMES.get(kind, kind), up["title"], up["price"]]
					),
					"hint": "%s · ступень %d из %d" % [up["text"], n, total],
					"ok": rewards.gold >= int(up["price"]),
					"icon": _forge_icons(kind, n),
				}
			)
		)
	out.append({"label": "Уйти", "hint": "золота: %d" % rewards.gold, "ok": true})
	return out


## The forge row's pictures: the type as it is now and after this upgrade (PT-23).
func _forge_icons(kind: String, n: int) -> Array:
	var now := UnitInfo.sprite_row(_unit_atlas_rows, kind, rewards.unit_ups)
	return [now, UnitInfo.sprite_row(_unit_atlas_rows, kind, {kind: n})]


func _forge_kinds() -> Array:
	return run.known.filter(func(k): return not rewards.up_next(k).is_empty())


func _choose(i: int) -> void:
	match _mode:
		"event":
			_close(events.apply(_event["choices"][i]["effect"], _rng))
		"camp":
			var effect: Dictionary = _ecfg["camp"]["choices"][i]["effect"]
			if effect.has("recruit"):  # PT-20 (#85): the pick of a new type, as in a crypt
				_dialog.visible = false
				Metrics.log_event("camp: recruit")
				_open_pick("camp", _place)
				_place = -1
				return
			_close(events.apply(effect, _rng))
		"forge":
			var kinds := _forge_kinds()
			if i >= kinds.size():
				_close("Кузнец: «Приходите ещё — с костями и золотом»")
				return
			var title := str(rewards.up_next(kinds[i])["title"])
			if rewards.upgrade(kinds[i]):
				Sfx.play("level", -4.0)
				Metrics.log_event("forge: %s %s" % [kinds[i], title])
				_dialog.choices = _forge_choices()
				_dialog.note = "Готово: %s" % title
		"shop":
			if i >= _goods.size():
				_close("Хорст: «Заходите ещё. Или вас занесут»")
				return
			var said := events.buy(_goods[i])
			if said != "":
				Sfx.play("coin", -4.0)
				_bought.append(i)
				Metrics.log_event("shop: bought %s" % said)
				_dialog.choices = _shop_choices()
				_dialog.note = "Куплено: " + said


func _close(line: String) -> void:
	_dialog.visible = false
	Metrics.log_event("%s: %s" % [_mode, line])
	_take(_place)
	_map.toast(line)
	_place = -1


func _bot_pick() -> int:
	return -1 if _dialog.visible else super()


func _calm() -> bool:
	return not _dialog.visible and super()


func _physics_process(delta: float) -> void:
	super(delta)
	if _autorun and _dialog.visible:
		_dialog_t -= delta
		if _dialog_t <= 0.0:
			_dialog_t = 0.5
			_choose(_bot_choice())


## Measuring bot: the first choice it can take; in the shop the first goods it can afford, then out.
func _bot_choice() -> int:
	for i in _dialog.choices.size():
		if bool(_dialog.choices[i]["ok"]):
			return i
	return _dialog.choices.size() - 1


func _new_run() -> void:
	_dialog.visible = false
	super()


func _unhandled_input(e: InputEvent) -> void:
	if _dialog.visible:
		if e is InputEventMouseButton and e.pressed:
			var mb := e as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				var i := _dialog.click(mb.position)
				if i >= 0:
					_choose(i)
		return
	super(e)
