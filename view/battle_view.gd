class_name BattleView
extends Node2D
## Draws a BattleSim and adds juice: hit flash, bone/dust bursts, screen shake on heavy deaths,
## arrows in flight, teal glow of the undead, warm torches, shouts of fleeing humans.
## Reads the sim, never changes it.

const FRAME := 16
const BONE := Color("#d1ba8c")
const GLOW := Color("#4ff0d0")
const WARM := Color("#e0873a")
const GOLD := Color("#e8c15a")
const NIGHT := Color("#2b2d3c")
const DUST := Color("#6b6e76")
const FLASH := Color(2.2, 2.2, 2.0)
const RAGE := Color("#d0383c")  ## PT-34: «Ярость» and «Иссушение»
const HEAVY: Array[String] = ["knight", "horseman", "bone_knight", "bone_rider", "zombie"]
const TELLS := {
	"reassemble": "Пересборка!",
	"bite": "Укус!",
	"roar": "Рёв!",
	"banish": "Изгнание!",
	"volley": "Залп!",
	"recharge": "Натиск!",
	"chill": "Холод!",
	"crowd": "Толпой!",
	"fire_arrow": "Огонь!",
	"shields": "Щиты!",
	"challenge": "Вызов!",
	"decree": "Указ короля!",
	"grave": "Из могилы!",
	"loot": "Обоз наш!",
	"frenzy": "Бешенство!",
	"wail": "Вопль!",
	"firebomb": "Могильный огонь!",
	"undying": "Восстал!",
}
const ABILITY_SFX := {
	"grave": "rise",
	"loot": "coin",
	"reassemble": "rise",
	"bite": "rise",
	"roar": "roar",
	"banish": "holy",
	"volley": "bow",
	"recharge": "thud",
	"chill": "rise",
	"crowd": "rout",
	"fire_arrow": "bow",
	"shields": "hit",
	"challenge": "roar",
	"decree": "holy",
	"frenzy": "bones",
	"wail": "rout",
	"firebomb": "hiss",
}
const TELL_SIZE := 6
## frequent abilities show only a small ring — names and light are kept for the big moments (PT-05)
const QUIET: Array[String] = ["volley", "fire_arrow", "shields", "recharge", "crowd", "frenzy"]
const TELL_GAP := 2.5  ## seconds between two names of the same ability
const CAST_SFX := {
	"raise": "rise",
	"shield": "bones",
	"miasma": "hiss",
	"corpse_blast": "thud",
	"terror": "toll",
	"rage": "roar",
	"grasp": "rise",
	"drain": "hiss",
}

var sim: BattleSim
var spells: NecroSpells  ## M03, may be null
var shake := 0.0
var tiers := {}  ## PT-23 (#95): type → upgrades bought; the sprite shows them («kind@tier»)
var _atlas: Texture2D
var _rows: Dictionary = {}
var _row_of_kind := PackedInt32Array()
var _looks: Array[PackedInt32Array] = []  ## PT-30 (#135): a human kind's rows — its looks
var _ground: ImageTexture
var _ground_land := ""
var _soft: ImageTexture
var _font: Font
var _glow: Node2D
var _flash := PackedFloat32Array()
var _torch := PackedByteArray()
var _glow_of_kind := PackedInt32Array()  ## PT-27: 1 necromancer, 2 ghost, 3 priest, 0 the rest
var _bits: Array[Dictionary] = []  ## burst particles
var _bolts: Array[Dictionary] = []  ## necromancer's lightning strikes
var _barks: Array[Dictionary] = []
var _rings: Array[Dictionary] = []  ## M16 ability effects
var _tells: Array[Dictionary] = []  ## M16 ability names floating over units
var _motes: Array[Dictionary] = []  ## M04 souls flying from the bodies to the counter
var _last_tell := {}
var _lines: Array = []
var _say: Dictionary = {}  ## M09 barks by trigger (content/barks/battle.json)
var _said := {}  ## trigger → time it last spoke
var _time := 0.0
var _ground_seed := -1
var _life: FieldLife  ## PT-24 (#99): crows, smoke, motes, clouds — the field lives


func _ready() -> void:
	_atlas = load("res://assets/sprites/units.png")
	var meta: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://assets/sprites/units.json")
	)
	_rows = meta["rows"]
	_ground = Ground.make()
	_soft = Ground.soft_circle()
	_font = load("res://assets/fonts/PressStart2P.ttf")
	var barks: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://content/barks/rout.json")
	)
	_lines = barks["lines"]
	_say = JSON.parse_string(FileAccess.get_file_as_string("res://content/barks/battle.json"))
	_glow = Node2D.new()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = mat
	_glow.draw.connect(_draw_glow)
	add_child(_glow)


func bind(p_sim: BattleSim) -> void:
	sim = p_sim
	var gs := int(sim.rng.seed % 9973)  # PT-24: every battle its own field
	if sim.terrain != _ground_land or gs != _ground_seed:  # PT-14: the region's land
		_ground_land = sim.terrain
		_ground_seed = gs
		_ground = Ground.make(gs, _ground_land, sim.water, sim.ford_gap)
	_life = FieldLife.new()
	_life.setup(sim, gs)
	_row_of_kind.resize(sim.kind_names.size())
	_glow_of_kind.resize(sim.kind_names.size())
	_looks.clear()
	for k in sim.kind_names.size():
		_row_of_kind[k] = UnitInfo.sprite_row(_rows, sim.kind_names[k], tiers)
		var looks := PackedInt32Array([_row_of_kind[k]])
		while _rows.has("%s~%d" % [sim.kind_names[k], looks.size()]):
			looks.append(int(_rows["%s~%d" % [sim.kind_names[k], looks.size()]]))
		_looks.append(looks)
		_glow_of_kind[k] = maxi(0, ["", "necromancer", "ghost", "priest"].find(sim.kind_names[k]))
	_flash.resize(sim.pos.size())
	_flash.fill(0.0)
	_torch.resize(sim.pos.size())
	for i in sim.pos.size():
		var militia := sim.kind_names[sim.kind[i]] == "militia"
		_torch[i] = 1 if militia and Rng.randi_range(0, 4) == 0 else 0
	_bits.clear()
	_barks.clear()
	_said.clear()
	if sim.necro_id >= 0:  # the necromancer opens the battle with a line, a moment in
		_say_line(sim.necro_id, "start", -0.8)
	shake = 0.0
	sim.unit_hit.connect(_on_hit)
	sim.unit_died.connect(_on_died)
	sim.unit_routed.connect(_on_routed)
	sim.shot_fired.connect(_on_shot)
	sim.lightning_struck.connect(_on_lightning)
	sim.ability_used.connect(_on_ability)
	sim.shield_broken.connect(_on_shield_broken)
	spells = null
	_bolts.clear()
	_rings.clear()
	_tells.clear()
	_last_tell.clear()
	_motes.clear()


func _process(delta: float) -> void:
	_time += delta
	_grow()
	_age_list(_rings, delta)
	_age_list(_tells, delta)
	for i in _flash.size():
		if _flash[i] > 0.0:
			_flash[i] -= delta
	var k := 0
	while k < _bits.size():
		var b := _bits[k]
		b["age"] = float(b["age"]) + delta
		b["pos"] = (b["pos"] as Vector2) + (b["vel"] as Vector2) * delta
		b["vel"] = (b["vel"] as Vector2) * 0.9
		if float(b["age"]) > float(b["life"]):
			_bits.remove_at(k)
		else:
			k += 1
	k = 0
	while k < _barks.size():
		_barks[k]["age"] = float(_barks[k]["age"]) + delta
		if float(_barks[k]["age"]) > 2.2:
			_barks.remove_at(k)
		else:
			k += 1
	k = 0
	while k < _bolts.size():
		_bolts[k]["age"] = float(_bolts[k]["age"]) + delta
		if float(_bolts[k]["age"]) > 0.35:
			_bolts.remove_at(k)
		else:
			k += 1
	if _life != null and sim != null:
		_life.update(delta, sim)
	for m in _motes:
		m["age"] = float(m["age"]) + delta
	_motes = _motes.filter(func(m: Dictionary) -> bool: return float(m["age"]) < 1.4)
	shake = maxf(0.0, shake - delta)
	position = Vector2.ZERO
	if shake > 0.0:
		position = Vector2(Rng.randf_range(-2, 2), Rng.randf_range(-2, 2)).round()
	queue_redraw()
	_glow.queue_redraw()


# ---------------------------------------------------------------- juice from sim events


func _on_hit(id: int, _damage: float) -> void:
	_grow()
	_flash[id] = 0.05
	Sfx.play("hit")


func _on_died(id: int) -> void:
	_grow()
	var undead := sim.side[id] == 0
	var holy := undead and sim.banished[id] == 1  # gone for good: a golden burst
	var c := GOLD if holy else (BONE if undead else DUST)
	for n in 6:
		var v := Vector2.from_angle(Rng.randf_range(0, TAU)) * Rng.randf_range(10, 34)
		var bit := {"pos": sim.pos[id] + Vector2(0, -5), "vel": v, "age": 0.0}
		bit["life"] = 0.45
		bit["c"] = c
		_bits.append(bit)
	Sfx.play("holy" if holy else ("bones" if undead else "thud"))
	if HEAVY.has(sim.kind_names[sim.kind[id]]):
		shake = 0.1


func _on_routed(id: int) -> void:
	Sfx.play("rout", -4.0)
	if Rng.randi_range(0, 99) < 14:
		var line: String = _lines[Rng.randi_range(0, _lines.size() - 1)]
		_barks.append({"id": id, "text": line, "age": 0.0, "c": BONE})


## M09: a unit says a line for a trigger — by its chance, not sooner than its gap since the last.
func _say_line(id: int, trigger: String, age := 0.0) -> void:
	if not _say.has(trigger) or id < 0:
		return
	var t: Dictionary = _say[trigger]
	if Rng.randf() > float(t["chance"]):
		return
	if _time - float(_said.get(trigger, -999.0)) < float(t["gap"]):
		return
	_said[trigger] = _time
	var lines: Array = t["lines"]
	var c: Color = {"glow": GLOW, "gold": GOLD}.get(str(t["color"]), BONE)
	_barks.append(
		{"id": id, "text": str(lines[Rng.randi_range(0, lines.size() - 1)]), "age": age, "c": c}
	)


func _on_shot(_from: Vector2, _to: Vector2, shot_kind: String) -> void:
	if shot_kind == "arrow":
		Sfx.play("bow", -8.0)


## Units can appear mid-battle (a bitten human rises) — and their signals can arrive in the
## same physics tick, before _process runs. Every handler grows the per-unit arrays first.
func _grow() -> void:
	if sim == null or _flash.size() >= sim.pos.size():
		return
	var old := _flash.size()
	_flash.resize(sim.pos.size())
	_torch.resize(sim.pos.size())
	for i in range(old, sim.pos.size()):
		_flash[i] = 0.0
		_torch[i] = 0


func bind_spells(p_spells: NecroSpells) -> void:
	spells = p_spells
	spells.cast.connect(_on_cast)
	spells.raised.connect(_on_raised)


func _on_cast(spell: String, at: Vector2, _count: int) -> void:
	var r := float(spells.spells[spell]["radius"])
	var c := BONE if spell in ["shield", "terror", "grasp"] else GLOW
	if spell in ["rage", "drain"]:
		c = RAGE
	var ring := {"at": at, "r": r, "c": c, "age": 0.0, "life": 0.9}
	ring["pillar"] = spell != "miasma"
	_rings.append(ring)
	if spell in ["drain", "grasp"]:  # PT-34: blood drawn up, earth thrown up
		for n in 12:
			var from := at + Vector2.from_angle(Rng.randf_range(0, TAU)) * Rng.randf_range(0, r)
			var bit := {"pos": from, "vel": Vector2(Rng.randf_range(-4, 4), -22), "age": 0.0}
			bit["life"] = 0.7
			bit["c"] = RAGE if spell == "drain" else BONE
			_bits.append(bit)
	shake = maxf(shake, 0.06)
	Sfx.play(CAST_SFX.get(spell, "zap"))
	_say_line(sim.necro_id, "cast")


func _on_raised(id: int) -> void:
	_grow()
	_flash[id] = 0.2
	var ring := {"at": sim.pos[id] + Vector2(0, -4), "r": 8.0, "c": GLOW, "age": 0.0, "life": 0.7}
	ring["pillar"] = true
	_rings.append(ring)


func _on_shield_broken(id: int) -> void:
	_grow()
	for n in 4:
		var v := Vector2.from_angle(Rng.randf_range(PI, TAU)) * Rng.randf_range(12, 26)
		var bit := {"pos": sim.pos[id] + Vector2(0, -7), "vel": v, "age": 0.0}
		bit["life"] = 0.35
		bit["c"] = BONE
		_bits.append(bit)
	Sfx.play("hit", 2.0)


func _age_list(list: Array[Dictionary], delta: float) -> void:
	var k := 0
	while k < list.size():
		list[k]["age"] = float(list[k]["age"]) + delta
		if float(list[k]["age"]) > float(list[k]["life"]):
			list.remove_at(k)
		else:
			k += 1


func _on_ability(id: int, ability: String, at: Vector2) -> void:
	_grow()
	_say_line(id, ability)
	# colour says whose power it is: teal — the necromancer's undead, warm — the living,
	# gold — holy light, bone — the knight's roar
	var c := GLOW if sim.side[id] == 0 else WARM
	if ability == "banish":
		c = GOLD
	elif ability == "roar":
		c = BONE
	var radius := 12.0
	var ab: Dictionary = sim.k_ability[sim.kind[id]]
	if ab.has("radius"):
		radius = float(ab["radius"])
	var quiet := QUIET.has(ability)
	if quiet:
		radius = 6.0
	var ring := {"at": at + Vector2(0, -4), "r": radius, "c": c, "age": 0.0, "life": 0.8}
	ring["pillar"] = not quiet
	_rings.append(ring)
	if quiet:
		Sfx.play(ABILITY_SFX.get(ability, "hit"), -9.0)
		return
	_flash[id] = 0.15
	for n in 7:
		var v := Vector2(Rng.randf_range(-14, 14), Rng.randf_range(-36, -12))
		var bit := {"pos": at + Vector2(0, -4), "vel": v, "age": 0.0}
		bit["life"] = 0.6
		bit["c"] = c
		_bits.append(bit)
	# a name over the unit, at most one per ability a second so a big fight stays readable
	if _time - float(_last_tell.get(ability, -10.0)) >= TELL_GAP:
		_last_tell[ability] = _time
		_tells.append(
			{"id": id, "text": TELLS.get(ability, ability), "c": c, "age": 0.0, "life": 1.3}
		)
	Sfx.play(ABILITY_SFX.get(ability, "hit"), -3.0)


func _on_lightning(from: Vector2, at: Vector2, hits: int) -> void:
	_say_line(sim.necro_id, "lightning")
	# a jagged path, fixed at the moment of the strike
	var path := PackedVector2Array([from])
	var steps := 7
	for s in range(1, steps):
		var p := from.lerp(at, float(s) / steps)
		p += (at - from).orthogonal().normalized() * Rng.randf_range(-7.0, 7.0)
		path.append(p)
	path.append(at)
	_bolts.append({"path": path, "at": at, "age": 0.0})
	for n in 8:
		var v := Vector2.from_angle(Rng.randf_range(0, TAU)) * Rng.randf_range(20, 50)
		var bit := {"pos": at, "vel": v, "age": 0.0}
		bit["life"] = 0.35
		bit["c"] = GLOW
		_bits.append(bit)
	shake = maxf(shake, 0.06 + 0.02 * mini(hits, 4))
	Sfx.play("zap")


## M04 harvest: every human body flashes and sends a soul to `to`; units raised in the battle
## crumble (their ids, already taken off the field by the caller) and send one too; our fallen
## in `risen` (already standing again) get up in a pillar of light.
func harvest(to: Vector2, crumbled: Array[int], risen: Array[int]) -> void:
	for id in risen:
		_flash[id] = 0.2
		var ring := {"at": sim.pos[id] + Vector2(0, -4), "r": 8.0, "c": GLOW, "age": 0.0}
		ring["life"] = 0.9
		ring["pillar"] = true
		_rings.append(ring)
	var from := PackedVector2Array()
	for i in sim.pos.size():
		if sim.side[i] == 1 and sim.state[i] == BattleSim.State.DEAD:
			from.append(sim.pos[i])
	for id in crumbled:
		from.append(sim.pos[id])
		for n in 6:
			var v := Vector2.from_angle(Rng.randf_range(0, TAU)) * Rng.randf_range(10, 30)
			var bit := {"pos": sim.pos[id] + Vector2(0, -5), "vel": v, "age": 0.0}
			bit["life"] = 0.5
			bit["c"] = BONE
			_bits.append(bit)
	for k in from.size():
		var delay := Rng.randf_range(0.0, 0.35)
		var mote := {"from": from[k] + Vector2(0, -2), "to": to, "age": -delay}
		mote["lift"] = Rng.randf_range(20.0, 50.0)
		_motes.append(mote)
	Sfx.play("rise")


func _mote_pos(m: Dictionary) -> Vector2:
	var t := clampf(float(m["age"]) / 0.9, 0.0, 1.0)
	var e := t * t * (3.0 - 2.0 * t)
	var a: Vector2 = m["from"]
	var b: Vector2 = m["to"]
	return a.lerp(b, e) - Vector2(0, sin(t * PI) * float(m["lift"]))


# ---------------------------------------------------------------- drawing


## `i` — the unit (≥ 0): a human of a kind with several looks wears its own one.
func _sprite(k: int, col: int, p: Vector2, modulate_c := Color.WHITE, i := -1) -> void:
	var row := _row_of_kind[k]
	if i >= 0 and _looks[k].size() > 1:
		row = _looks[k][(i * 7 + i / 3) % _looks[k].size()]
	var src := Rect2(col * FRAME, row * FRAME, FRAME, FRAME)
	var dst := Rect2((p - Vector2(FRAME * 0.5, FRAME)).round(), Vector2(FRAME, FRAME))
	draw_texture_rect_region(_atlas, dst, src, modulate_c)


func _draw() -> void:
	draw_texture(_ground, Vector2.ZERO)
	if sim == null:
		return
	var n := sim.pos.size()
	_draw_feature()
	# corpses first, they lie under everyone
	for i in n:
		if sim.state[i] == BattleSim.State.DEAD:
			_sprite(sim.kind[i], 3, sim.pos[i] + Vector2(0, 4))
	_life.draw_ground(self)
	# the living, sorted by y so the lower ones overlap the upper ones
	var order := _living_by_y()
	for i in order:
		var p := sim.pos[i]
		var k := sim.kind[i]
		var col := 0
		var period := float(sim.defs[k]["period"])
		if sim.time - sim.attacked_at[i] < minf(0.18, period * 0.5):
			col = 2
		elif sim.moving[i] == 1:
			col = 1 if fmod(_time * 6.0 + i * 0.37, 1.0) > 0.5 else 0
		draw_rect(Rect2((p + Vector2(-4, -1)).round(), Vector2(8, 2)), Color(NIGHT, 0.5))
		var bob := Vector2(0, 1) if col == 1 else Vector2.ZERO
		_sprite(k, col, p - bob, FLASH if _flash[i] > 0.0 else Color.WHITE, i)
		if i == sim.captain_id and sim.state[i] <= BattleSim.State.ROUT:  # the standard
			var top := (p - bob + Vector2(3, -24)).round()
			draw_line(top, top + Vector2(0, 12), BONE.darkened(0.3), 1.0)
			draw_rect(Rect2(top + Vector2(1, 0), Vector2(6, 4)), Color("#a8323a"))
			draw_rect(Rect2(top + Vector2(1, 4), Vector2(6, 1)), GOLD)
	for s in sim.shots:
		var t := float(s["t"]) / float(s["dur"])
		var a: Vector2 = s["from"]
		var b: Vector2 = s["to"]
		var arc := sin(t * PI) * minf(26.0, a.distance_to(b) * 0.22)
		var p := a.lerp(b, t) - Vector2(0, arc + 6.0)
		var dir := (b - a).normalized()
		if s["kind"] == "fire":
			draw_line(p.round(), (p - dir * 5.0).round(), WARM, 2.0)
		elif s["kind"] == "arrow":
			draw_line(p.round(), (p - dir * 4.0).round(), BONE.darkened(0.2), 1.0)
		else:
			var c := GLOW if s["kind"] == "bolt" else GOLD
			draw_rect(Rect2(p.round() - Vector2.ONE, Vector2(2, 2)), c)
	_life.draw_air(self, _soft)
	for b in _bits:
		var a := 1.0 - float(b["age"]) / float(b["life"])
		draw_rect(Rect2((b["pos"] as Vector2).round(), Vector2.ONE), Color(b["c"], a))
	for bolt in _bolts:
		var age: float = bolt["age"]
		if age < 0.16:
			draw_polyline(bolt["path"], Color(GLOW, 1.0 - age * 4.0), 2.0)
			draw_polyline(bolt["path"], Color(0.92, 1.0, 0.97, 1.0 - age * 5.0), 1.0)
		var ring := 4.0 + age * 40.0
		draw_arc(bolt["at"], ring, 0.0, TAU, 20, Color(GLOW, 0.8 - age * 2.2), 1.0)
	for i in sim.pos.size():  # bone shields: an arc over every shielded undead
		if sim.state[i] > 2:
			continue
		if sim.side[i] == 0 and sim.time < sim.shield_until[i]:
			for h in clampi(sim.shield_hits[i], 1, 3):  # PT-30: an arc for each hit it still takes
				var at := sim.pos[i] + Vector2(0, -7)
				draw_arc(at, 5.0 + h * 1.5, PI, TAU, 10, Color(BONE, 0.9 - h * 0.2), 1.0)
		if sim.side[i] == 0 and sim.time < sim.dmg_buff_until[i] and sim.dmg_buff[i] > 1.0:
			var top := (sim.pos[i] + Vector2(-2, -12)).round()  # PT-34: rage — a red mark
			draw_rect(Rect2(top, Vector2(5, 1)), RAGE)
			draw_rect(Rect2(top + Vector2(2, -1), Vector2(1, 3)), RAGE)
		elif sim.side[i] == 1 and sim.time < sim.root_until[i]:  # PT-34: hands hold the feet
			var foot := (sim.pos[i] + Vector2(-4, 2)).round()
			draw_rect(Rect2(foot + Vector2(0, 2), Vector2(9, 2)), Color("#3a2c22"))
			for k in 4:
				draw_rect(Rect2(foot + Vector2(k * 2 + 1, -1 + (k % 2)), Vector2(1, 3)), BONE)
	if spells != null:
		for cloud in spells.clouds:
			var at: Vector2 = cloud["at"]
			var r := float(cloud["r"])
			for k in 14:  # rising motes inside the cloud
				var ph := fmod(_time * 0.7 + k * 0.137, 1.0)
				var ang := k * 2.399
				var p := at + Vector2(cos(ang), sin(ang) * 0.6) * r * fmod(k * 0.31, 1.0)
				p.y -= ph * 10.0
				draw_rect(Rect2(p.round(), Vector2.ONE), Color(GLOW, 1.0 - ph))
	for ring in _rings:
		var t := float(ring["age"]) / float(ring["life"])
		var r := 3.0 + float(ring["r"]) * t
		draw_arc(ring["at"], r, 0.0, TAU, 28, Color(ring["c"], 0.95 * (1.0 - t)), 2.0)
	for tell in _tells:
		var id: int = tell["id"]
		var a := clampf(1.3 - float(tell["age"]) * 1.3, 0.0, 1.0)
		var p := sim.pos[id] + Vector2(-20, -22 - float(tell["age"]) * 6.0)
		var shadow := Color(0.10, 0.11, 0.15, a * 0.9)  # keeps the name readable over glow
		for o in [Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
			draw_string(
				_font, p.round() + o, tell["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, TELL_SIZE, shadow
			)
		draw_string(
			_font,
			p.round(),
			tell["text"],
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			TELL_SIZE,
			Color(tell["c"], a)
		)
	for m in _motes:
		if float(m["age"]) >= 0.0 and float(m["age"]) < 0.9:
			draw_rect(Rect2(_mote_pos(m).round(), Vector2(2, 2)), GLOW)
	for bark in _barks:  # centred over the speaker, kept on screen, with a shadow to read on glow
		var age := float(bark["age"])
		if age < 0.0:
			continue
		var id: int = bark["id"]
		var text: String = bark["text"]
		var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 5).x
		var p := sim.pos[id] + Vector2(-w * 0.5, -20 - age * 4.0)
		p.x = clampf(p.x, 4.0, 636.0 - w)
		var a := clampf(2.2 - age, 0.0, 1.0)
		var c: Color = bark.get("c", BONE)
		draw_string(_font, p.round() + Vector2(1, 1), text, 0, -1, 5, Color(0.1, 0.11, 0.15, a))
		draw_string(_font, p.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, Color(c, a))
	_draw_weather()


## PT-15: the field's feature under the fight — a chapel in its holy ring, graves, the wagon.
func _draw_feature() -> void:
	if sim.feature.is_empty():
		return
	var at: Vector2 = (sim.feature["at"] as Vector2).round()
	var r := float(sim.feature["r"])
	match sim.feature["id"]:
		"chapel":
			draw_arc(at, r, 0.0, TAU, 40, Color(GOLD, 0.25 + 0.1 * sin(_time * 2.0)), 1.0)
			draw_rect(Rect2(at + Vector2(-7, -8), Vector2(14, 10)), Color("#8a857c"))
			draw_colored_polygon(
				PackedVector2Array(
					[at + Vector2(-9, -8), at + Vector2(0, -15), at + Vector2(9, -8)]
				),
				Color("#7a3a32")
			)
			draw_rect(Rect2(at + Vector2(-1, -22), Vector2(2, 7)), GOLD)
			draw_rect(Rect2(at + Vector2(-3, -20), Vector2(6, 2)), GOLD)
			draw_rect(Rect2(at + Vector2(-2, -4), Vector2(4, 6)), Color("#3b3128"))
		"graves":
			for k in 7:
				var p := (
					at + Vector2(cos(k * 2.4), sin(k * 2.4) * 0.6) * r * fmod(k * 0.37 + 0.3, 1.0)
				)
				p = p.round()
				draw_rect(Rect2(p + Vector2(-2, -6), Vector2(5, 7)), Color("#8a8a92"))
				draw_rect(Rect2(p + Vector2(-1, -7), Vector2(3, 1)), Color("#a4a4ac"))
				draw_rect(Rect2(p + Vector2(-3, 1), Vector2(7, 1)), Color("#3b3128"))
			draw_arc(at, r, 0.0, TAU, 32, Color(GLOW, 0.15 + 0.08 * sin(_time * 1.5)), 1.0)
		"wagon":
			var c := Color(1, 1, 1, 0.45) if sim.wagon_taken else Color.WHITE
			draw_rect(Rect2(at + Vector2(-9, -9), Vector2(18, 5)), Color(Color("#d8cbb0"), c.a))
			draw_rect(Rect2(at + Vector2(-9, -4), Vector2(18, 4)), Color(Color("#7a5a36"), c.a))
			draw_circle(at + Vector2(-6, 1), 2.5, Color(Color("#3b3128"), c.a))
			draw_circle(at + Vector2(6, 1), 2.5, Color(Color("#3b3128"), c.a))
			if not sim.wagon_taken:
				draw_arc(at, r, 0.0, TAU, 28, Color(GOLD, 0.35 + 0.25 * sin(_time * 4.0)), 1.0)


## PT-15: night darkens, rain streaks down, fog drifts — over the fight, under the HUD.
func _draw_weather() -> void:
	if sim.courage_mul < 1.0:  # night
		draw_rect(Rect2(0, 0, 640, 360), Color(0.03, 0.04, 0.12, 0.38))
	if sim.ranged_mul < 1.0:  # rain
		for k in 140:
			var x := fmod(k * 53.7 + _time * 120.0, 680.0) - 20.0
			var y := fmod(k * 97.3 + _time * 420.0, 400.0) - 20.0
			draw_line(Vector2(x, y), Vector2(x - 2, y + 7), Color(0.72, 0.8, 0.92, 0.3), 1.0)
	if sim.range_mul < 1.0:  # fog
		draw_rect(Rect2(0, 0, 640, 360), Color(0.7, 0.72, 0.76, 0.12))
		for k in 14:
			var x := fmod(k * 131.0 + _time * 6.0, 760.0) - 60.0
			var y := 60.0 + fmod(k * 71.0, 240.0)
			var r := 70.0 + 20.0 * (k % 3)
			draw_texture_rect(
				_soft,
				Rect2(Vector2(x - r, y - r * 0.5), Vector2(r * 2.0, r)),
				false,
				Color(0.8, 0.82, 0.86, 0.42)
			)


## PT-27: sorted as plain numbers (y, then id) — a script callback per comparison lagged at 400.
func _living_by_y() -> PackedInt32Array:
	var keys := PackedInt64Array()
	for i in sim.pos.size():
		if sim.state[i] <= BattleSim.State.ROUT:
			keys.append((int(sim.pos[i].y * 1024.0) << 16) | i)
	keys.sort()
	var out := PackedInt32Array()
	out.resize(keys.size())
	for k in keys.size():
		out[k] = keys[k] & 0xFFFF
	return out


func _soft_at(p: Vector2, r: float, c: Color) -> void:
	_glow.draw_texture_rect(_soft, Rect2(p - Vector2(r, r), Vector2.ONE * r * 2.0), false, c)


func _draw_glow() -> void:
	if sim == null:
		return
	var pulse := 0.85 + 0.15 * sin(_time * 3.0)
	_life.draw_glow(_glow, _soft)
	if spells != null:
		for cloud in spells.clouds:
			var at: Vector2 = cloud["at"]
			var r := float(cloud["r"])
			var fade := clampf(float(cloud["left"]), 0.0, 1.0)
			for i in 6:
				var ang := float(i) / 6.0 * TAU + _time * 0.5
				var off := Vector2(cos(ang) * r * 0.55, sin(ang) * r * 0.3)
				_soft_at(at + off, r * 0.7, Color(GLOW, 0.16 * fade))
			_soft_at(at, r, Color(GLOW, 0.2 * fade * pulse))
	for ring in _rings:
		var f := 1.0 - float(ring["age"]) / float(ring["life"])
		var rc: Color = ring["c"]
		_soft_at(ring["at"], float(ring["r"]) + 6.0, Color(rc, 0.3 * f))
		if not ring.get("pillar", false):
			continue
		# a short pillar of light over the unit — the first thing the eye catches
		for k in 4:
			_soft_at(ring["at"] + Vector2(0, -6.0 - k * 7.0), 7.0, Color(rc, 0.4 * f))
	for m in _motes:
		var age := float(m["age"])
		if age < 0.0:
			_soft_at(m["from"], 7.0, Color(GLOW, 0.35))  # the body flashes before its soul leaves
		elif age < 0.9:
			_soft_at(_mote_pos(m), 6.0, Color(GLOW, 0.5))
		elif age < 1.4:
			_soft_at(m["to"], 10.0, Color(GLOW, 0.6 * (1.4 - age)))
	for bolt in _bolts:
		var fade := 1.0 - float(bolt["age"]) / 0.35
		_soft_at(bolt["at"], 30.0, Color(GLOW, 0.7 * fade))
		var path: PackedVector2Array = bolt["path"]
		for p in path:
			_soft_at(p, 8.0, Color(GLOW, 0.35 * fade))
	for i in sim.pos.size():
		var st := sim.state[i]
		if st > BattleSim.State.DEAD:  # escaped or a used-up corpse
			continue
		var p := sim.pos[i]
		var look := _glow_of_kind[sim.kind[i]]
		if st == BattleSim.State.DEAD:
			if sim.side[i] == 1:  # raisable corpses shimmer
				var tw := 0.5 + 0.5 * sin(_time * 4.0 + p.x)
				_soft_at(p + Vector2(0, 1), 6.0, Color(GLOW, 0.22 * tw))
			continue
		if sim.side[i] == 0:
			if look == 1:
				_soft_at(p + Vector2(0, -8), 56.0, Color(GLOW, 0.26 * pulse))
				_soft_at(p + Vector2(5, -15), 9.0, Color(GLOW, 0.8))
			elif look == 2:
				_soft_at(p + Vector2(0, -8), 16.0, Color(GLOW, 0.3))
			else:
				_soft_at(p + Vector2(0, -5), 11.0, Color(GLOW, 0.15))
		elif _torch[i] == 1:
			_soft_at(p + Vector2(0, -8), 34.0, Color(WARM, 0.3 * pulse))
			_soft_at(p + Vector2(2, -14), 4.0, Color(GOLD, 0.9))
		elif look == 3:
			_soft_at(p + Vector2(0, -13), 13.0, Color(GOLD, 0.2))
