class_name ArmyBonus
extends RefCounted
## PT-22 (decision #91): the army's shape pays off — «Легион»: one type makes up at least `share`
## of the army, it gets stronger; «Зверинец»: many types of at least `min` each, all hit harder.
## Builds: a horde of one kind or a varied host, not only the spells. Numbers:
## data/balance/rewards.json army_bonus.


## The bonuses of an army now: [{id, kind?, hp?, damage, text}].
static func active(army: Dictionary, cfg: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var total := 0
	var top := ""
	var kinds := 0
	var mc: Dictionary = cfg["menagerie"]
	for k in army:
		var n := int(army[k])
		total += n
		if top == "" or n > int(army[top]):
			top = k
		if n >= int(mc["min"]):
			kinds += 1
	var lg: Dictionary = cfg["legion"]
	if total > 0 and float(army[top]) / total >= float(lg["share"]):
		var name := str(HarvestScreen.NAMES.get(top, top))
		var pct := int(round((float(lg["damage"]) - 1.0) * 100.0))
		(
			out
			. append(
				{
					"id": "legion",
					"kind": top,
					"hp": float(lg["hp"]),
					"damage": float(lg["damage"]),
					"text": "[+Легион (%s): их здоровье и урон +%d%%]" % [name, pct],
				}
			)
		)
	var best := {}
	for step in mc["steps"]:
		if kinds >= int(step["kinds"]):
			best = step
	if not best.is_empty():
		var pct := int(round((float(best["damage"]) - 1.0) * 100.0))
		(
			out
			. append(
				{
					"id": "menagerie",
					"damage": float(best["damage"]),
					"text": "[+Зверинец (%d видов): урон всей нежити +%d%%]" % [kinds, pct],
				}
			)
		)
	return out


## The bonuses into a battle's roster (a copy the caller owns).
static func apply(roster: Dictionary, army: Dictionary, cfg: Dictionary) -> void:
	var units: Dictionary = roster["units"]
	for b in active(army, cfg):
		for k in [b["kind"]] if b.has("kind") else army.keys():
			if not units.has(k):
				continue
			var d: Dictionary = units[k]
			d["hp"] = float(d["hp"]) * float(b.get("hp", 1.0))
			d["damage"] = float(d["damage"]) * float(b["damage"])
