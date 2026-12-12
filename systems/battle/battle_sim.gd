class_name BattleSim
extends RefCounted
## M01 autobattle: undead (side 0) vs humans (side 1) with role formations and human panic.
## Data-oriented: one entry per unit in packed arrays, neighbours via a uniform grid.
## No drawing here — the view reads the arrays and listens to the signals.

signal unit_hit(id: int, damage: float)
signal unit_died(id: int)
signal unit_routed(id: int)
signal shot_fired(from: Vector2, to: Vector2, kind: String)
signal lightning_struck(from: Vector2, at: Vector2, hits: int)
signal ability_used(id: int, ability: String, at: Vector2)
signal shield_broken(id: int)
signal battle_ended(winner: int)

## states up to ROUT are alive; CONSUMED = a corpse used up (a zombie rose from it)
enum State { FLANK, ADVANCE, ROUT, DEAD, ESCAPED, CONSUMED }
enum Role { MELEE, RANGED, CAVALRY, CASTER, SUPPORT }

const FIELD := Rect2(0, 0, 640, 360)
## where the fighting happens: the part of the screen between the HUD bars — nobody who is still
## fighting leaves it, so every unit stays in sight and under the spells (PT-06)
const ARENA := Rect2(12, 40, 616, 262)
const CELL := 16.0
const BODY := 3.5  ## half of the spacing two units keep between them
const SHOT_SPEED := 170.0
const NEAR := 24.0  ## radius for terror and priest aura
const ENGAGE := 28.0  ## a flanking rider turns to fight an enemy this close
const CHASE := 16.0  ## fleeing humans are only hit when this close — nobody runs after them (PT-04)
const SLACK := 2.0  ## PT-27: how far a unit strays from its grid cell within one step
const RINGS := 2  ## PT-27: grid rings searched for the nearest enemy before the whole field

var tuning: BattleTuning
## the battle's own random stream, seeded from Rng once: sound and effects draw from Rng at
## wall-clock moments, so sharing it made the same seed give a different battle
var rng := RandomNumberGenerator.new()
var defs: Array[Dictionary] = []  ## per kind index
var kind_names: Array[String] = []
var heal_amount := 2.0
var heal_period := 2.0
var courage_aura := 3.0
## per-kind stats copied out of the dictionaries for the hot loops
var k_role := PackedInt32Array()
var k_hp := PackedFloat32Array()
var k_armor := PackedFloat32Array()
var k_terror := PackedFloat32Array()
var k_courage := PackedFloat32Array()
var k_ability: Array[Dictionary] = []  ## M16: {"id": …, params} or {}
var k_speed := PackedFloat64Array()  ## PT-27: read every step — no Dictionary lookups there
var k_tick := PackedByteArray()  ## 1 — the kind's ability is looked at every step
var abilities_on := true

var pos := PackedVector2Array()
var hp := PackedFloat32Array()
var kind := PackedInt32Array()
var side := PackedInt32Array()
var state := PackedInt32Array()
var target := PackedInt32Array()
var cooldown := PackedFloat32Array()
var retarget := PackedFloat32Array()
var heal_cd := PackedFloat32Array()
var fear := PackedFloat32Array()
var charged := PackedByteArray()
var waypoint := PackedVector2Array()
var moving := PackedByteArray()  ## for the view: walking or standing
var attacked_at := PackedFloat32Array()  ## time of the last attack, for the view
var ability_cd := PackedFloat32Array()
var dmg_buff := PackedFloat32Array()  ## damage multiplier while time < dmg_buff_until
var dmg_buff_until := PackedFloat32Array()
var shaken_until := PackedFloat32Array()  ## PT-21: a roar or a wail last shook this unit until
var armor_buff := PackedFloat32Array()
var armor_buff_until := PackedFloat32Array()
var shield_until := PackedFloat32Array()  ## M03 bone shield: absorbs hits until then
var shield_hits := PackedInt32Array()  ## PT-30: the hits it still takes (0 — one)
var next_shot_mul := PackedFloat32Array()  ## the archer's fire arrow: the next shot only
var reassembled := PackedByteArray()
## M04: the human body a unit was raised from in this battle (bite, «Поднятие»), else -1
var origin := PackedInt32Array()
## PT-08: undead finished by a priest's «Изгнание» — they don't get up, not even after the battle
var banished := PackedByteArray()
## PT-19 «Каре»: a unit stands its ground until then, unless an enemy comes within hold_r
var hold_until := PackedFloat32Array()
## PT-34: «Хватка мертвецов» holds a human in place until then
var root_until := PackedFloat32Array()
## PT-34: who dealt the last blow (-1 unknown) — the necromancer's kills feed his upgrades
var killer := PackedInt32Array()

var time := 0.0
var winner := -1
var necro_id := -1
var king_id := -1  ## M08: the king in the capital; the battle is won only when he falls
var general_id := -1  ## PT-23: an elite's general — never runs, the battle is won when he falls
var terrain := ""  ## PT-14: the region's land (data/balance/terrain.json), "" in the gyms
var formation := "wings"  ## the humans' formation for that land
var undead_formation := "wall"  ## PT-27 (#115): read from how the player placed the undead
var form_strength := 1.0  ## …how well they keep it, 0…1 (its effect that strong)
var form_scores := {}  ## …and how near each formation they stand
var hold_r := 0.0  ## «Каре»: how near an enemy must come before a holding unit moves
var form_effect := {}  ## PT-20 (#83): the formation's effect (UndeadFormations.damage_mul)
var fear_mul := 1.0  ## PT-20: × the fear the humans gain (Охват)
var contact_at := -1.0  ## when the first undead melee blow landed (Клин's charge)
var blast_at := Vector2.ZERO  ## PT-20: where the bone mage's last grave fire burst (for the view)
var water := Rect2()  ## a river across the field: crossed slowly…
var ford_gap := Rect2()  ## …except at the ford
var water_slow := 1.0
## PT-15 (decision #64): the battle's weather, feature and goal (from the region)
var courage_mul := 1.0  ## night: the humans' courage
var ranged_mul := 1.0  ## rain: arrows hit softer
var range_mul := 1.0  ## fog: everyone who shoots, shoots closer
var feature := {}  ## chapel | graves | wagon: {id, at, r, …}
var wagon_taken := false
var captain_id := -1  ## goal «captain»: the standard-bearer
var captain_down := false
var necro_splash := Vector2.ZERO  ## PT-34: the necromancer's shot bursts — x radius, y share
var necro_lives := 0  ## PT-34 «Вечный»: he gets up this many times, at half health
var shots: Array[Dictionary] = []
var killed := [0, 0]  ## dead per side
var deaths_by := {}  ## PT-29 (#129): our dead by the kind that killed them (a lost battle says why)
var routed := 0
var escaped := 0
var humans_start := 0
var army_size := 0  ## units placed at deployment; ids from here on rose during the battle
var ability_counts := {}  ## M16: how many times each ability fired
var ability_counts_side := [0, 0]
var banish_mul := 1.0  ## M06 «Чёрная свеча»: «Изгнание» comes this many times slower
var _holy := false  ## damage being dealt now is a priest's «Изгнание»
var _rises: Array[Dictionary] = []  ## undead getting up later: reassembled skeletons, bitten humans
var _captain_fear := 0.0
var _grave_t := 0.0
var _graves_risen := 0

var _cols := 0
var _rows := 0
var _cell_start := PackedInt32Array()
var _cell_items := PackedInt32Array()
var _cell_of := PackedInt32Array()
var _src_start := PackedInt32Array()  ## PT-27: the same grid holding only who moves a human's
var _src_items := PackedInt32Array()  ## heart (frightening undead, supports) — for _morale
var _src_near := PackedByteArray()  ## 1 — a cell with one of them in the 3×3 around it
var _is_src := PackedByteArray()
var _undead_on := PackedInt32Array()  ## PT-27: who stands on each side at the step's start
var _humans_on := PackedInt32Array()


## `p_seed` — the battle's own seed (a run gives one per battle); -1 draws it from Rng.
func setup(roster: Dictionary, army: Dictionary, p_tuning: BattleTuning, p_seed := -1) -> void:
	tuning = p_tuning
	rng.seed = Rng.gen.randi() if p_seed < 0 else p_seed
	var units: Dictionary = roster["units"]
	var roles := ["melee", "ranged", "cavalry", "caster", "support"]
	for n in units:
		var d: Dictionary = units[n]
		kind_names.append(n)
		defs.append(d)
		k_role.append(maxi(0, roles.find(d["role"])))
		k_hp.append(float(d["hp"]))
		k_armor.append(float(d["armor"]))
		k_terror.append(float(d["terror"]))
		k_courage.append(float(d["courage"]))
		k_ability.append(d.get("ability", {}))
		k_speed.append(float(d["speed"]))
		var ab_id := str((d.get("ability", {}) as Dictionary).get("id", ""))
		# these answer a death or a blow, not the clock
		k_tick.append(0 if ab_id in ["", "reassemble", "bite", "frenzy", "cleave", "pierce"] else 1)
	heal_amount = float(roster.get("priest_heal", 2))
	heal_period = float(roster.get("priest_heal_period", 2.0))
	courage_aura = float(roster.get("priest_courage_aura", 3))
	_cols = int(ceil(FIELD.size.x / CELL)) + 2
	_rows = int(ceil(FIELD.size.y / CELL))
	var f: Dictionary = army.get("field", {})
	terrain = str(f.get("terrain", ""))
	formation = str(f.get("formation", "wings"))
	if f.has("water"):
		water = _rect(f["water"])
		ford_gap = _rect(f["ford"])
		water_slow = float(f["slow"])
	var weather: Dictionary = f.get("weather", {})
	courage_mul = float(weather.get("courage_mul", 1.0))
	ranged_mul = float(weather.get("ranged_mul", 1.0))
	range_mul = float(weather.get("range_mul", 1.0))
	feature = (f.get("feature", {}) as Dictionary).duplicate()
	BattleDeploy.deploy(self, army["undead"], 0, tuning.undead_count_mul)
	BattleDeploy.deploy(self, army["humans"], 1, tuning.human_count_mul)
	BattleDeploy.form(self, f)
	UndeadFormations.stand(self, army)
	BattleDeploy.place_feature(self)
	var goal: Dictionary = f.get("goal", {})
	if goal.get("id", "") == "captain":
		_pick_captain(float(goal["fear"]))
	humans_start = count(1, [State.FLANK, State.ADVANCE])
	army_size = pos.size()


## The standard-bearer: a footman or a knight in the middle of the line (anyone, if none).
func _pick_captain(fear_on_fall: float) -> void:
	_captain_fear = fear_on_fall
	var best_d := INF
	for i in pos.size():
		if side[i] != 1 or i == king_id:
			continue
		var d := absf(pos[i].y - 172.0)
		if not kind_names[kind[i]] in ["footman", "knight"]:
			d += 1000.0
		if d < best_d:
			best_d = d
			captain_id = i


func _rect(a: Array) -> Rect2:
	return Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3]))


func _add(k: int, s: int, p: Vector2) -> int:
	pos.append(p)
	hp.append(_max_hp(k))
	kind.append(k)
	side.append(s)
	state.append(State.ADVANCE)
	target.append(-1)
	cooldown.append(rng.randf_range(0.0, float(defs[k]["period"])))
	retarget.append(rng.randf_range(0.0, 0.5))
	heal_cd.append(heal_period)
	fear.append(0.0)
	charged.append(0)
	waypoint.append(p)
	moving.append(0)
	attacked_at.append(-10.0)
	var ab: Dictionary = k_ability[k]
	ability_cd.append(rng.randf_range(1.0, float(ab.get("period", 1.0))))
	reassembled.append(0)
	dmg_buff.append(1.0)
	dmg_buff_until.append(-1.0)
	shaken_until.append(-1.0)
	armor_buff.append(0.0)
	armor_buff_until.append(-1.0)
	next_shot_mul.append(1.0)
	shield_until.append(-1.0)
	shield_hits.append(0)
	origin.append(-1)
	banished.append(0)
	hold_until.append(-1.0)
	root_until.append(-1.0)
	killer.append(-1)
	if kind_names[k].begins_with("gen_"):  # PT-23: an elite's general
		general_id = pos.size() - 1
	return pos.size() - 1


# ---------------------------------------------------------------- tick


func step(dt: float) -> void:
	if winner >= 0:
		_update_shots(dt)
		_move_fleeing_only(dt)
		return
	time += dt
	_process_rises()
	_feature_tick(dt)
	_build_grid()
	for i in pos.size():
		var st := state[i]
		if st >= State.DEAD:
			continue
		var d := defs[kind[i]]
		cooldown[i] -= dt
		if side[i] == 1:
			_morale(i, d, dt)
		if state[i] == State.ROUT:
			_flee(i, d, dt)
			continue
		if abilities_on and k_tick[kind[i]] == 1:
			ability_cd[i] -= dt
			if ability_cd[i] <= 0.0:
				_ability_tick(i)
		retarget[i] -= dt
		# a target stays worth it while alive — and, if it is running away, only while it is close
		var t := target[i]
		var lost := t < 0 or state[t] > State.ROUT
		lost = lost or state[t] == State.ROUT and pos[i].distance_squared_to(pos[t]) > CHASE * CHASE
		if lost or retarget[i] <= 0.0:
			target[i] = _find_target(i)
			retarget[i] = tuning.retarget_period
		_act(i, d, dt)
	_update_shots(dt)
	_check_end()


## Chapel: holy ground burns the undead in it. Graves: a skeleton gets up now and then.
## Wagon: the first undead to reach it loots it.
func _feature_tick(dt: float) -> void:
	if feature.is_empty():
		return
	var at: Vector2 = feature["at"]
	var r := float(feature["r"])
	match feature["id"]:
		"chapel":
			var burn := float(feature["dps"]) * dt
			for i in pos.size():
				if side[i] == 0 and state[i] < State.DEAD and i != necro_id:
					if pos[i].distance_squared_to(at) <= r * r:
						hp[i] -= burn
						if hp[i] <= 0.0:
							_die(i)
		"graves":
			if _graves_risen >= int(feature["max"]):
				return
			_grave_t += dt
			if _grave_t >= float(feature["every"]):
				_grave_t = 0.0
				var p := at + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * r * 0.8
				var z := spawn("skeleton_warrior", 0, p)
				reassembled[z] = 1
				_graves_risen += 1
				ability_used.emit(z, "grave", p)
		"wagon":
			if wagon_taken:
				return
			for i in pos.size():
				if side[i] == 0 and state[i] < State.DEAD and i != necro_id:
					if pos[i].distance_squared_to(at) <= r * r:
						wagon_taken = true
						ability_used.emit(i, "loot", at)
						return


func _alive(t: int) -> bool:
	return t >= 0 and state[t] <= State.ROUT


## The nearest enemy (a rider counts archers at half the distance); a runaway only within CHASE.
## PT-27: the grid rings around first — in the melee the enemy is a cell or two away — and the
## whole enemy side only when the rings do not settle it.
func _find_target(i: int) -> int:
	var w := 0.25 if k_role[kind[i]] == Role.CAVALRY else 1.0  # cavalry hunts archers first
	var lat := 1.0 if k_role[kind[i]] == Role.CAVALRY else tuning.lateral  # PT-32: the one ahead
	var me := pos[i]
	var foe := 1 - side[i]
	var cx := clampi(int(me.x / CELL), 0, _cols - 1)
	var cy := clampi(int(me.y / CELL), 0, _rows - 1)
	var best := -1
	var best_d := INF
	for r in RINGS + 1:
		for y in range(maxi(0, cy - r), mini(_rows, cy + r + 1)):
			var gap := 1 if absi(y - cy) == r else 2 * r  # inside the ring: only its two ends
			for x in range(cx - r, cx + r + 1, gap):
				if x < 0 or x >= _cols:
					continue
				var c := x + y * _cols
				for k in range(_cell_start[c], _cell_start[c + 1]):
					var j := _cell_items[k]
					if side[j] == foe:
						var dd := _target_d(me, j, w, lat)
						if dd < best_d or (dd == best_d and j < best):
							best_d = dd
							best = j
		var safe := r * CELL - SLACK  # whoever is outside these rings stands at least this far
		if safe > 0.0 and best_d < safe * safe * w:
			return best
	best = -1
	best_d = INF
	for j in _humans_on if foe == 1 else _undead_on:
		var dd := _target_d(me, j, w, lat)
		if dd < best_d:
			best_d = dd
			best = j
	return best


## The squared distance to a would-be target `j` (INF — not one), archers × `w`, the sideways
## part × `lat`.
func _target_d(me: Vector2, j: int, w: float, lat: float) -> float:
	var st := state[j]
	if st >= State.DEAD:
		return INF
	var dv := pos[j] - me
	var dd := dv.x * dv.x + dv.y * dv.y * lat
	if st == State.ROUT and dd > CHASE * CHASE:
		return INF
	if w != 1.0 and k_role[kind[j]] == Role.RANGED:
		dd *= w
	return dd


func _reach(d: Dictionary, role: int) -> float:
	match role:
		Role.RANGED:
			return tuning.archer_range * range_mul
		Role.CASTER, Role.SUPPORT:
			return float(d["range"]) * range_mul
	return tuning.melee_reach


func _act(i: int, d: Dictionary, dt: float) -> void:
	var role := k_role[kind[i]]
	var speed := k_speed[kind[i]] * tuning.speed_mul
	var move := Vector2.ZERO
	var t := target[i]
	if state[i] == State.FLANK:
		var to_wp := waypoint[i] - pos[i]
		# riders going round the flank still fight whoever meets them on the way
		var met := t >= 0 and pos[i].distance_squared_to(pos[t]) < ENGAGE * ENGAGE
		if to_wp.length() < 8.0 or met:
			state[i] = State.ADVANCE
		else:
			move = to_wp.normalized() * speed
	elif t >= 0:
		var to := pos[t] - pos[i]
		var dist := to.length()
		var reach := _reach(d, role)
		if dist > reach:
			# the necromancer keeps to the rear instead of walking into the fight
			var home_x := 64.0 if side[i] == 0 else 576.0
			var hold := role == Role.CASTER and absf(pos[i].x - home_x) > 50.0
			hold = hold or (time < hold_until[i] and dist > hold_r)  # «Каре» waits for the enemy
			if not hold:  # PT-32: the foot keep their line until close to the enemy
				var lane := (
					tuning.lane_keep if role != Role.CAVALRY and dist > tuning.engage_r else 1.0
				)
				move = Vector2(to.x, to.y * lane).normalized() * speed
		elif cooldown[i] <= 0.0:
			_attack(i, t, d, dist)
	if role == Role.SUPPORT:
		_heal(i, dt)
	var push := _separation(i) * tuning.separation
	if move == Vector2.ZERO:
		push *= tuning.planted_push  # standing and fighting: the crowd goes round, not through
	if water_slow < 1.0 and water.has_point(pos[i]) and not ford_gap.has_point(pos[i]):
		move *= water_slow  # wading across the river
	if time < root_until[i]:  # PT-34: hands from the ground hold the feet
		move = Vector2.ZERO
	moving[i] = 1 if move != Vector2.ZERO else 0
	pos[i] = (pos[i] + move * dt + push).clamp(ARENA.position, ARENA.end)


func _attack(i: int, t: int, d: Dictionary, _dist: float) -> void:
	cooldown[i] = float(d["period"])
	attacked_at[i] = time
	var dmg := float(d["damage"]) * tuning.damage_mul
	if time < dmg_buff_until[i]:
		dmg *= dmg_buff[i]
	if d["role"] in ["ranged", "caster", "support"]:
		if d["role"] == "ranged":
			dmg *= ranged_mul  # rain
		var shot_kind := "arrow" if d["role"] == "ranged" else ("bolt" if side[i] == 0 else "holy")
		shot_kind = str(d.get("shot", shot_kind))  # PT-31: the banshee's scream flies as a bolt
		if abilities_on and _ab_id(kind[i]) == "pierce":  # PT-31: a crossbow bolt pierces armour
			dmg += k_armor[kind[t]]
		if next_shot_mul[i] != 1.0:
			dmg *= next_shot_mul[i]
			next_shot_mul[i] = 1.0
			shot_kind = "fire"
		_shoot(i, t, dmg, shot_kind)
		return
	if d["role"] == "cavalry" and charged[i] == 0:
		dmg *= tuning.charge_bonus
		charged[i] = 1
	_damage(t, dmg, i)
	if abilities_on and _ab_id(kind[i]) == "cleave":
		UnitAbilities.cleave(self, i, t, dmg, k_ability[kind[i]])


func _shoot(i: int, t: int, dmg: float, shot_kind: String) -> void:
	var dur := pos[i].distance_to(pos[t]) / SHOT_SPEED + 0.05
	var shot := {"from": pos[i], "to": pos[t], "t": 0.0, "dur": dur, "target": t, "dmg": dmg}
	shot.merge({"kind": shot_kind, "src": i})
	shots.append(shot)
	shot_fired.emit(pos[i], pos[t], shot_kind)


## `src` — who dealt it (-1 unknown): the zombie bite needs the killer.
func _damage(t: int, dmg: float, src := -1) -> void:
	if not _alive(t):
		return
	if time < shield_until[t]:  # the bone shield takes this hit whole
		shield_hits[t] -= 1
		if shield_hits[t] <= 0:
			shield_until[t] = -1.0
			shield_broken.emit(t)
		return
	var armor := k_armor[kind[t]] + (armor_buff[t] if time < armor_buff_until[t] else 0.0)
	if src >= 0 and not form_effect.is_empty():
		dmg *= UndeadFormations.damage_mul(self, t, src)
	var real := maxf(1.0, dmg - armor)
	hp[t] -= real
	unit_hit.emit(t, real)
	if hp[t] <= 0.0 and t == necro_id and necro_lives > 0:  # PT-34 «Вечный»
		necro_lives -= 1
		hp[t] = _max_hp(kind[t]) * 0.5
		ability_used.emit(t, "undying", pos[t])
	elif hp[t] <= 0.0:
		_die(t, src)


func _die(t: int, src := -1) -> void:
	state[t] = State.DEAD
	killed[side[t]] += 1
	killer[t] = src
	if side[t] == 0 and src >= 0:
		deaths_by[kind_names[kind[src]]] = int(deaths_by.get(kind_names[kind[src]], 0)) + 1
	if side[t] == 0 and _holy:
		banished[t] = 1
	unit_died.emit(t)
	if t == captain_id:  # the standard falls: the whole line flinches
		captain_down = true
		_spread_fear(pos[t], _captain_fear, 9999.0)
	if t == necro_id:
		return
	if side[t] == 1:
		_spread_fear(pos[t], tuning.fear_per_death, tuning.fear_radius)
	if abilities_on:
		_on_death_abilities(t, src)


func _heal(i: int, dt: float) -> void:
	heal_cd[i] -= dt
	if heal_cd[i] > 0.0:
		return
	heal_cd[i] = heal_period
	var best := -1
	var worst := 1.0
	for j in _neighbours(pos[i]):
		if side[j] != 1 or not _alive(j) or state[j] == State.ROUT:
			continue
		if k_role[kind[j]] == Role.SUPPORT:
			continue  # priests don't heal priests: two of them outhealed the lightning (PT-09)
		var ratio := hp[j] / _max_hp(kind[j])
		if ratio < worst and pos[i].distance_to(pos[j]) < 40.0:
			worst = ratio
			best = j
	if best >= 0:
		hp[best] = minf(_max_hp(kind[best]), hp[best] + heal_amount * tuning.hp_mul)


func _max_hp(k: int) -> float:
	return k_hp[k] * tuning.hp_mul


## Public entry points for other systems (M03 spells): put a new unit on the field, hurt a unit.
## `from_corpse` — the body it rose from (M04 gives that body back after the battle).
func spawn(kind_name: String, s: int, p: Vector2, from_corpse := -1) -> int:
	var id := _add(kind_names.find(kind_name), s, p)
	origin[id] = from_corpse
	return id


func hurt(t: int, dmg: float, src := -1) -> void:
	_damage(t, dmg, src)


## The necromancer's lightning (click): hits every enemy of the undead in a small circle.
## `damage` is in base-HP units (scaled by hp_mul like health), so it keeps killing a
## militiaman in one strike however long battles are tuned. Returns how many were hit.
## Cooldown lives with the caller (the gym / M03 later).
func strike(at: Vector2, radius: float, damage: float) -> int:
	if winner >= 0 or not _alive(necro_id):
		return 0
	var hits := 0
	var r2 := radius * radius
	for j in pos.size():
		if side[j] == 1 and _alive(j) and at.distance_squared_to(pos[j]) <= r2:
			_damage(j, damage * tuning.hp_mul, necro_id)
			hits += 1
	lightning_struck.emit(pos[necro_id] + Vector2(5, -15), at, hits)
	return hits


# ---------------------------------------------------------------- M16 unit abilities


func _ab_id(k: int) -> String:
	return str(k_ability[k].get("id", ""))


## Death triggers: a skeleton warrior re-assembles once; a human killed by a zombie rises as one.
func _on_death_abilities(t: int, src: int) -> void:
	var ab := k_ability[kind[t]]
	if _ab_id(kind[t]) == "reassemble" and reassembled[t] == 0 and banished[t] == 0:
		_rises.append({"at": time + float(ab.get("delay", 3.0)), "type": "reassemble", "id": t})
	if side[t] == 1 and src >= 0 and src < pos.size() and _ab_id(kind[src]) == "bite":
		var bite := k_ability[kind[src]]
		_rises.append({"at": time + float(bite.get("delay", 2.0)), "type": "bite", "id": t})
	if side[t] == 1 and src >= 0 and src < pos.size() and _ab_id(kind[src]) == "frenzy":
		UnitAbilities.frenzy(self, src, k_ability[kind[src]])


func _process_rises() -> void:
	var k := 0
	while k < _rises.size():
		var r := _rises[k]
		if float(r["at"]) > time:
			k += 1
			continue
		_rises.remove_at(k)
		var id: int = r["id"]
		if state[id] != State.DEAD:
			continue
		if r["type"] == "reassemble":
			state[id] = State.ADVANCE
			hp[id] = _max_hp(kind[id]) * float(k_ability[kind[id]].get("hp", 0.5))
			reassembled[id] = 1
			killed[0] -= 1
			_used(id, "reassemble")
		else:
			var zk := kind_names.find("zombie")
			state[id] = State.CONSUMED
			var z := _add(zk, 0, pos[id])
			origin[z] = id
			hp[z] = _max_hp(zk) * float(k_ability[zk].get("hp", 0.6))
			_used(z, "bite")


## Timer triggers. Each ability fires when its timer is up AND its condition holds;
## otherwise it looks again in 0.5 s. One ability per unit kind (data/balance/units.json).
func _ability_tick(i: int) -> void:
	var ab := k_ability[kind[i]]
	var id := _ab_id(kind[i])
	var fired := false
	match id:
		"roar", "banish", "chill", "challenge", "wail":
			fired = UnitAbilities.area(self, i, id, ab)
		"volley":
			fired = UnitAbilities.volley(self, i, ab)
		"firebomb":
			fired = UnitAbilities.firebomb(self, i, ab)
		"recharge":
			if charged[i] == 1 and _alive(target[i]):
				charged[i] = 0
				fired = true
		"crowd":
			fired = UnitAbilities.crowd(self, i, ab)
		"fire_arrow":
			if _alive(target[i]) and pos[i].distance_to(pos[target[i]]) <= tuning.archer_range:
				next_shot_mul[i] = float(ab["mul"])
				fired = true
		"decree":
			fired = UnitAbilities.decree(self, i, ab)
		"aura", "warhorn", "mass_heal":  # PT-22: the generals' gifts
			fired = UnitAbilities.gift(self, i, id, ab)
		"shields":
			if not _enemies_near(i, 12.0).is_empty():
				armor_buff[i] = float(ab["armor"])
				armor_buff_until[i] = time + float(ab["dur"])
				fired = true
	if fired:
		ability_cd[i] = float(ab["period"]) * (banish_mul if id == "banish" else 1.0)
		_used(i, id)
	else:
		ability_cd[i] = 0.5  # condition not met — look again soon


func _enemies_near(i: int, radius: float) -> Array[int]:
	var out: Array[int] = []
	var r2 := radius * radius
	var p := pos[i]
	for j in _humans_on if side[i] == 0 else _undead_on:
		if state[j] <= State.ROUT and p.distance_squared_to(pos[j]) <= r2:
			out.append(j)
	return out


func _used(id: int, ability: String) -> void:
	ability_counts[ability] = int(ability_counts.get(ability, 0)) + 1
	ability_counts_side[side[id]] += 1
	ability_used.emit(id, ability, blast_at if ability in ["firebomb", "wail"] else pos[id])


# ---------------------------------------------------------------- panic


func _morale(i: int, _d: Dictionary, dt: float) -> void:
	fear[i] = maxf(0.0, fear[i] - tuning.fear_decay * dt)
	if state[i] == State.ROUT:
		return
	var courage := k_courage[kind[i]] * courage_mul
	if captain_id >= 0 and not captain_down and i != captain_id:
		if pos[i].distance_squared_to(pos[captain_id]) < 1600.0:
			courage += 2.0  # near the standard
	if general_id >= 0 and _alive(general_id):  # PT-23: the general's presence steadies them
		var ga := tuning.general_aura
		if pos[i].distance_squared_to(pos[general_id]) < ga * ga:
			courage += tuning.general_courage
	var p := pos[i]
	var near2 := NEAR * NEAR
	var terror := 0.0  # PT-21: the undead around add up — to tuning.terror_cap a second
	var cx := clampi(int(p.x / CELL), 0, _cols - 1)
	var cy := clampi(int(p.y / CELL), 0, _rows - 1)
	var y0 := maxi(0, cy - 1)
	var y1 := mini(_rows, cy + 2) if _src_near[cx + cy * _cols] == 1 else y0  # nobody near: skip
	for y in range(y0, y1):
		for x in range(maxi(0, cx - 1), mini(_cols, cx + 2)):
			var c := x + y * _cols
			for k in range(_src_start[c], _src_start[c + 1]):
				var j := _src_items[k]
				if j == i or p.distance_squared_to(pos[j]) > near2:
					continue
				var kj := kind[j]
				if side[j] == 0:
					terror += k_terror[kj]
				elif k_role[kj] == Role.SUPPORT:
					courage += courage_aura
	fear[i] += minf(terror, tuning.terror_cap) * dt * fear_mul
	if fear[i] >= courage:
		_rout(i)


## The king and an elite's general never run: they fight to the end (PT-23).
func _boss(i: int) -> bool:
	return i == king_id or i == general_id


func _rout(i: int) -> void:
	if _boss(i):
		return
	state[i] = State.ROUT
	routed += 1
	unit_routed.emit(i)
	_spread_fear(pos[i], tuning.rout_contagion, tuning.fear_radius)


func _spread_fear(at: Vector2, amount: float, radius: float) -> void:
	var r2 := radius * radius
	for j in pos.size():
		var calm := state[j] == State.ADVANCE or state[j] == State.FLANK
		if side[j] == 1 and calm and at.distance_squared_to(pos[j]) <= r2:
			fear[j] += amount * fear_mul


func _flee(i: int, _d: Dictionary, dt: float) -> void:
	var speed := k_speed[kind[i]] * tuning.speed_mul * tuning.rout_speed_mul
	moving[i] = 1
	pos[i] += Vector2(speed * dt, (pos[i].y - 180.0) * 0.05 * dt)
	pos[i].y = clampf(pos[i].y, ARENA.position.y, ARENA.end.y)  # out only through the rear edge
	if pos[i].x >= FIELD.end.x + 4.0:
		state[i] = State.ESCAPED
		escaped += 1


func _move_fleeing_only(dt: float) -> void:
	for i in pos.size():
		if state[i] == State.ROUT:
			_flee(i, defs[kind[i]], dt)


# ---------------------------------------------------------------- shots and end


func _update_shots(dt: float) -> void:
	var k := 0
	while k < shots.size():
		var s := shots[k]
		s["t"] = float(s["t"]) + dt
		if float(s["t"]) >= float(s["dur"]):
			_damage(int(s["target"]), float(s["dmg"]), int(s.get("src", -1)))
			if int(s.get("src", -1)) == necro_id and necro_splash.x > 0.0:
				_burst(int(s["target"]), float(s["dmg"]) * necro_splash.y)
			shots.remove_at(k)
		else:
			k += 1


## PT-34 «Чёрный огонь»: the necromancer's shot bursts — the humans near its target are hurt too.
func _burst(t: int, dmg: float) -> void:
	var r2 := necro_splash.x * necro_splash.x
	for j in _humans_on:
		if j != t and _alive(j) and pos[j].distance_squared_to(pos[t]) <= r2:
			_damage(j, dmg, necro_id)


func _check_end() -> void:
	var undead_alive := 0
	var humans_fighting := 0
	for i in pos.size():
		if side[i] == 0:
			if _alive(i):
				undead_alive += 1
		elif not _boss(i) and (state[i] == State.ADVANCE or state[i] == State.FLANK):
			humans_fighting += 1
	# the last handful of humans loses heart and runs — the battle ends without a chase (PT-04);
	# the king (M08) never runs, and while he stands the battle goes on
	var collapse := int(ceil(humans_start * tuning.collapse_share))
	if humans_fighting > 0 and humans_fighting <= collapse:
		for i in pos.size():
			var calm := state[i] == State.ADVANCE or state[i] == State.FLANK
			if side[i] == 1 and not _boss(i) and calm:
				_rout(i)
		humans_fighting = 0
	if not _alive(necro_id) or undead_alive == 0:
		winner = 1
	elif humans_fighting == 0 and not _alive(king_id) and not _alive(general_id):
		winner = 0
	if winner >= 0:
		battle_ended.emit(winner)


# ---------------------------------------------------------------- grid


func _build_grid() -> void:
	var n := pos.size()
	var cells := _cols * _rows
	_cell_start.resize(cells + 1)
	_cell_start.fill(0)
	_src_start.resize(cells + 1)
	_src_start.fill(0)
	_src_near.resize(cells)
	_src_near.fill(0)
	_cell_of.resize(n)
	_is_src.resize(n)
	_undead_on.resize(0)
	_humans_on.resize(0)
	for i in n:
		if state[i] >= State.DEAD:
			_cell_of[i] = -1
			continue
		var c := _cell(pos[i])
		_cell_of[i] = c
		_cell_start[c + 1] += 1
		var k := kind[i]
		# who weighs on a human's heart: an undead with terror, or a support (the priest's courage)
		var src := k_terror[k] > 0.0 if side[i] == 0 else k_role[k] == Role.SUPPORT
		_is_src[i] = 1 if src else 0
		if src:
			_src_start[c + 1] += 1
		if side[i] == 0:
			_undead_on.append(i)
		else:
			_humans_on.append(i)
	for c in cells:
		if _src_start[c + 1] > 0:  # still this cell's own count
			_mark_near(c)
		_cell_start[c + 1] += _cell_start[c]
		_src_start[c + 1] += _src_start[c]
	_cell_items.resize(n)
	_src_items.resize(_src_start[cells])
	var fill := _cell_start.duplicate()
	var fill_src := _src_start.duplicate()
	for i in n:
		var c := _cell_of[i]
		if c < 0:
			continue
		_cell_items[fill[c]] = i
		fill[c] += 1
		if _is_src[i] == 1:
			_src_items[fill_src[c]] = i
			fill_src[c] += 1


func _mark_near(c: int) -> void:
	var cx := c % _cols
	var cy := c / _cols
	for y in range(maxi(0, cy - 1), mini(_rows, cy + 2)):
		for x in range(maxi(0, cx - 1), mini(_cols, cx + 2)):
			_src_near[x + y * _cols] = 1


func _cell(p: Vector2) -> int:
	var cx := clampi(int(p.x / CELL), 0, _cols - 1)
	var cy := clampi(int(p.y / CELL), 0, _rows - 1)
	return cx + cy * _cols


## Units in the 3×3 cells around a point (alive ones, but the caller filters further).
func _neighbours(p: Vector2) -> PackedInt32Array:
	var out := PackedInt32Array()
	var cx := clampi(int(p.x / CELL), 0, _cols - 1)
	var cy := clampi(int(p.y / CELL), 0, _rows - 1)
	for y in range(maxi(0, cy - 1), mini(_rows, cy + 2)):
		for x in range(maxi(0, cx - 1), mini(_cols, cx + 2)):
			var c := x + y * _cols
			for k in range(_cell_start[c], _cell_start[c + 1]):
				out.append(_cell_items[k])
	return out


func _separation(i: int) -> Vector2:
	var push := Vector2.ZERO
	var p := pos[i]
	var min_d := BODY * 2.0
	var cx := clampi(int(p.x / CELL), 0, _cols - 1)
	var cy := clampi(int(p.y / CELL), 0, _rows - 1)
	# PT-27: a neighbour cell only when a body in it could touch — the far ones are out of reach
	var near := min_d + SLACK
	var x0 := maxi(0, cx - 1) if p.x - cx * CELL < near else cx
	var x1 := mini(_cols - 1, cx + 1) if (cx + 1) * CELL - p.x < near else cx
	var y0 := maxi(0, cy - 1) if p.y - cy * CELL < near else cy
	var y1 := mini(_rows - 1, cy + 1) if (cy + 1) * CELL - p.y < near else cy
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var c := x + y * _cols
			for k in range(_cell_start[c], _cell_start[c + 1]):
				var j := _cell_items[k]
				if j == i:
					continue
				var dv := p - pos[j]
				var l := dv.length()
				if l < min_d:
					if l < 0.001:
						dv = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))
						l = dv.length()
					push += dv / l * (min_d - l) * 0.5
	return push


# ---------------------------------------------------------------- queries for UI and tests


func count(s: int, states: Array) -> int:
	var mask := 0
	for st in states:
		mask |= 1 << int(st)
	var c := 0
	for i in pos.size():
		if side[i] == s and (mask & (1 << state[i])) != 0:
			c += 1
	return c
