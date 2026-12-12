class_name LossReport
extends RefCounted
## PT-29 (#129): a lost battle says why — the armies as they stood, who killed the most of ours,
## the mana left unspent. Lines for the defeat card.


## `names` — formations.json names (the humans in the plural); `mana_left` — -1: no spells.
static func why(sim: BattleSim, names: Dictionary, mana_left: float) -> Array[String]:
	var n := [0, 0]
	for i in sim.army_size:
		if i != sim.necro_id:
			n[sim.side[i]] += 1
	var out: Array[String] = ["Нежити на поле %d против %d людей" % [n[0], n[1]]]
	var kinds := sim.deaths_by.keys()
	kinds.sort_custom(func(a, b) -> bool: return int(sim.deaths_by[a]) > int(sim.deaths_by[b]))
	var top: Array[String] = []
	for k in kinds.slice(0, 2):
		var name := str(names.get(k, UnitInfo.unit_name(k)))
		top.append("%s %d" % [name, int(sim.deaths_by[k])])
	if not top.is_empty():
		out.append("Больше всех ваших убили: " + " · ".join(top))
	if mana_left >= 40.0:
		out.append("Маны осталось %d — заклинания ждали" % int(mana_left))
	return out
