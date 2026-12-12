class_name MapCalm
extends RefCounted
## PT-26 (#105), PT-27 (#119): the rhythm of the act map, like Slay the Spire's — on every way
## forward no more than path.calm_run places without a battle in a row and no more than
## path.fight_run fights in a row; no place of one kind twice running (an elite after an elite, an
## event after an event…: the user, PT-26: events should not come one after another); the quiet
## places split evenly between the halves before and after the pass (PT-27: they piled up late).
## PT-31 (#146): a fork leads to different places — the user: «слишком одинаковые пути» (55% of
## the forks offered one kind: event or event, shop or shop, battle or battle).
## Kingdom._types weighs it, MapCalm.mend fixes what is left.

## the fights first (Kingdom.is_battle's kinds), then the quiet places
const KINDS: Array[String] = [
	"battle", "elite", "capital", "event", "shop", "camp", "crypt", "forge", "treasure", "start"
]


## How much the ways break the rhythm: a quiet place past path.calm_run in a row or a fight past
## path.fight_run on some way, a place after one of its kind (battles may follow battles), the
## halves apart (_halves). 0 — kept everywhere.
static func flaws(k: Kingdom) -> int:
	var spec: Dictionary = k.cfg["path"]
	var calm_most := int(spec["calm_run"])
	var fight_most := int(spec.get("fight_run", 99))
	var n := k.regions.size()
	var code := PackedInt32Array()  # the place's index in KINDS: up to 2 — a fight
	code.resize(n)
	for i in n:
		code[i] = KINDS.find(str(k.regions[i]["type"]))
	var calm := PackedInt32Array()  # the longest run ending here: of quiet places…
	var fight := PackedInt32Array()  # …or of fights
	calm.resize(n)
	fight.resize(n)
	var out := 0
	for c in range(1, k.columns.size() - 1):
		for id in k.columns[c]:
			var f := code[id] <= 2
			var longest := 0
			for p in k._prev[id]:
				longest = maxi(longest, fight[p] if f else calm[p])
				out += 1 if code[id] == code[p] and code[id] > 0 else 0
			if f:
				fight[id] = longest + 1
				out += 1 if fight[id] > fight_most else 0
			else:
				calm[id] = longest + 1
				out += 1 if calm[id] > calm_most else 0
	return out + _halves(k, code) + twins(k).x


## Forks with no choice — every way on from a region leads to one kind of place (the camps before
## the capital aside): x — of places (a flaw), y — of battles (theirs differ: only weighed).
static func twins(k: Kingdom) -> Vector2i:
	var out := Vector2i.ZERO
	for id in k.regions.size():
		var nx: PackedInt32Array = k._next[id]
		if nx.size() < 2 or int(k.regions[nx[0]]["col"]) == k._rest_col():
			continue
		var first: String = k.regions[nx[0]]["type"]
		var same := true
		for o in nx:
			same = same and k.regions[o]["type"] == first
		if same:
			out += Vector2i(0, 1) if first == "battle" else Vector2i(1, 0)
	return out


## How far past path.halves_gap the quiet places of a way's two halves (before the pass and after
## it, the camp before the capital aside) may part: every first half goes on to every second.
static func _halves(k: Kingdom, code: PackedInt32Array) -> int:
	var mid := int(k.cfg["pass_column"])
	var last := k.columns.size() - 2
	if k._rest_col() == last:
		last -= 1
	var lo := PackedInt32Array()
	var hi := PackedInt32Array()
	lo.resize(code.size())
	hi.resize(code.size())
	var spans: Array[Vector2i] = []
	for half in [Vector2i(1, mid - 1), Vector2i(mid + 1, last)]:
		var span := Vector2i(1 << 20, 0)
		for c in range(half.x, half.y + 1):
			for id in k.columns[c]:
				var mn := 0 if c == half.x else 1 << 20
				var mx := 0
				if c > half.x:
					for p in k._prev[id]:
						mn = mini(mn, lo[p])
						mx = maxi(mx, hi[p])
				var quiet := 1 if code[id] > 2 else 0
				lo[id] = mn + quiet
				hi[id] = mx + quiet
				if c == half.y:
					span = Vector2i(mini(span.x, lo[id]), maxi(span.y, hi[id]))
		spans.append(span)
	var gap := int(k.cfg["path"].get("halves_gap", 99))
	return maxi(0, spans[1].y - spans[0].x - gap) + maxi(0, spans[0].y - spans[1].x - gap)


## Places trade: a calm place with a battle elsewhere, then (what is left) with another kind of
## place (elites stay); kept while the rule breaks less, both columns stay mixed (or all battles)
## and every way in bounds.
static func mend(k: Kingdom, free: Array[int]) -> void:
	var calm: Array[int] = []
	var fights: Array[int] = []
	var others: Array[int] = []
	for c in free:
		for id in k.columns[c]:
			if not k.is_battle(id):
				calm.append(id)
				others.append(id)
			elif k.regions[id]["type"] == "battle":
				fights.append(id)
	_trades(k, calm, fights)
	_trades(k, calm, others)


static func _trades(k: Kingdom, calm: Array[int], with: Array[int]) -> void:
	var now := flaws(k)
	for a in calm:
		for b in with:
			var ka: String = k.regions[a]["type"]
			var kb: String = k.regions[b]["type"]
			if now == 0 or ka == kb or not k._fits(ka, b) or not k._fits(kb, a):
				continue
			k.regions[a]["type"] = kb
			k.regions[b]["type"] = ka
			var after := flaws(k)
			if after < now and _varied(k, a) and _varied(k, b) and k.balanced():
				now = after
				break
			k.regions[a]["type"] = ka
			k.regions[b]["type"] = kb


## The region's column is not all one place (all battles may be: they differ).
static func _varied(k: Kingdom, id: int) -> bool:
	var c := int(k.regions[id]["col"])
	return k._mixed(c) or k.regions[k.columns[c][0]]["type"] == "battle"
