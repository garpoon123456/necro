extends Node
## PT-14 check without a window: every land's battlefield with the armies as deployed (the sim's
## first positions as dots: teal — undead, warm — humans, gold — the king) into one PNG.
## godot --headless --path . res://tools/ground_sheet.tscn --
##     --out=.studioigor/captures/p7/lands.png
## (a scene, not --script: the battle sim needs the autoloads)

const LANDS: Array[String] = ["meadow", "field", "forest", "hills", "ford", "capital"]


func _ready() -> void:
	var out := ".studioigor/captures/p7/lands.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	var roster: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://data/balance/units.json")
	)
	var kcfg: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://data/balance/kingdom.json")
	)
	var tuning: BattleTuning = load("res://data/tuning/battle.tres")
	var sheet := Image.create(640 * 3, 360 * 2, false, Image.FORMAT_RGBA8)
	for i in LANDS.size():
		var land := LANDS[i]
		var humans: Dictionary = (kcfg["tiers"][3] as Dictionary).duplicate()
		if land == "capital":
			humans = (kcfg["capital"] as Dictionary).duplicate()
		var army := {
			"undead":
			{"necromancer": 1, "skeleton_warrior": 40, "skeleton_archer": 14, "bone_rider": 6},
			"humans": humans,
			"field": Terrain.field(land),
		}
		var sim := BattleSim.new()
		sim.setup(roster, army, tuning, 7)
		var tex := Ground.make(11, land, sim.water, sim.ford_gap)
		var img := tex.get_image()
		for u in sim.pos.size():
			var c := Color("#4ff0d0") if sim.side[u] == 0 else Color("#e0873a")
			if u == sim.king_id:
				c = Color("#e8c15a")
			var p := Vector2i(sim.pos[u])
			img.fill_rect(Rect2i(p - Vector2i(1, 1), Vector2i(3, 3)), c)
		sheet.blit_rect(img, Rect2i(0, 0, 640, 360), Vector2i((i % 3) * 640, (i / 3) * 360))
		print("%s: formation %s, %d units" % [land, sim.formation, sim.pos.size()])
	DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path("res://" + out.get_base_dir())
	)
	sheet.save_png("res://" + out)
	print("saved ", out)
	get_tree().quit()
