class_name Terrain
extends RefCounted
## PT-14: the battlefield of a region's land (data/balance/terrain.json) — its formation and its
## water — as the `field` the battle sim reads from the army dictionary.

const PATH := "res://data/balance/terrain.json"

static var _cfg: Dictionary


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _cfg["terrains"]


## The battle's field for a land ("" — the plain dusk field of the gyms).
static func field(land: String) -> Dictionary:
	var all := cfg()
	if not all.has(land):
		return {}
	var f: Dictionary = (all[land] as Dictionary).duplicate(true)
	f["terrain"] = land
	return f


## «лес — засада с флангов»: for the map card and the battle's opening box.
static func line(land: String) -> String:
	var all := cfg()
	if not all.has(land):
		return ""
	return "%s — %s" % [all[land]["title"], all[land]["hint"]]
