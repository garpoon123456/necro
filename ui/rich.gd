class_name Rich
extends RefCounted
## PT-24 (#99): text that reads at a glance. Each trait has its colour — health, damage, armour,
## mana, souls, gold, fear, the army's limit — and a number next to a trait word takes its
## colour («Урон 6», «+25% душ»). «[+…]» is good for us (green), «[-…]» bad for us (red):
## «[+наш удар ×1.8]», «[-их конница бьёт по нам +25%]». Words wrap to a width; "\n" breaks.

const GOOD := Color("#8fdc7a")
const BAD := Color("#ef6a5e")
const HEALTH := Color("#ff8a8a")
const DAMAGE := Color("#f0a050")
const ARMOR := Color("#a9c1d9")
const MANA := Color("#6fb8ff")
const SOULS := Color("#c49cff")
const GOLD := Color("#e8c15a")
const FEAR := Color("#d58ad8")
const LIMIT := Color("#4ff0d0")
## A trait word: its lower-case start → the colour. Checked in order, the first match wins.
const STEMS := [
	["здоров", HEALTH],
	["лечи", HEALTH],
	["исцел", HEALTH],
	["урон", DAMAGE],
	["удар", DAMAGE],
	["бьёт", DAMAGE],
	["бьют", DAMAGE],
	["брон", ARMOR],
	["перезаряд", MANA],
	["душ", SOULS],
	["золот", GOLD],
	["страх", FEAR],
	["пуга", FEAR],
	["жут", FEAR],
	["ужас", FEAR],
	["храбр", FEAR],
	["бегут", FEAR],
	["бегств", FEAR],
	["паник", FEAR],
	["лимит", LIMIT],
	["мест", LIMIT],
]
const MANA_WORDS := ["мана", "маны", "ману", "маной", "мане"]
## Short words a number looks past for its trait: «+10 к лимиту», «с 50% здоровья».
const SKIP := ["к", "на", "от", "за", "с", "до", "по", "в"]
const PUNCT := ",.:;!?()«»—·"


## Draws `text` with its baseline at `at` (as draw_string); returns the height it took.
## align: HORIZONTAL_ALIGNMENT_LEFT or _CENTER within `width`.
static func draw(
	ci: CanvasItem,
	font: Font,
	at: Vector2,
	text: String,
	width: float,
	size: int,
	base: Color,
	align := HORIZONTAL_ALIGNMENT_LEFT,
) -> float:
	var lh := line_h(font, size)
	var lines := _lay(font, text, width, size, base)
	for n in lines.size():
		var line: Array = lines[n]
		var x := at.x
		if align == HORIZONTAL_ALIGNMENT_CENTER:
			x += (width - _line_w(line)) * 0.5
		for w in line:
			if w[1] != null:
				ci.draw_string(font, Vector2(x, at.y + n * lh), w[0], 0, -1, size, w[1])
			x += float(w[2])
	return lines.size() * lh


## How tall `text` lays out in `width`.
static func height(font: Font, text: String, width: float, size: int) -> float:
	return _lay(font, text, width, size, Color.WHITE).size() * line_h(font, size)


## The widest line of `text` unwrapped (the brackets don't count).
static func width(font: Font, text: String, size: int) -> float:
	var w := 0.0
	for line in _lay(font, text, 1e9, size, Color.WHITE):
		w = maxf(w, _line_w(line))
	return w


static func line_h(font: Font, size: int) -> float:
	return font.get_height(size) + 2.0


## Lines of words: [text, colour (null — a space), advance].
static func _lay(font: Font, text: String, width: float, size: int, base: Color) -> Array:
	var lines: Array = []
	for para in text.split("\n"):
		var words := _colour(_words(para), base)
		var line: Array = []
		var x := 0.0
		var space := font.get_string_size(" ", 0, -1, size).x
		for w in words:
			var ww := font.get_string_size(str(w[0]), 0, -1, size).x
			if x > 0.0 and x + ww > width and str(w[0]) != "":
				while not line.is_empty() and line.back()[1] == null:
					line.pop_back()
				lines.append(line)
				line = []
				x = 0.0
			if str(w[0]) == "":  # a space between words (runs of spaces kept)
				if x > 0.0:
					line.append([" ", null, space])
					x += space
				continue
			line.append([w[0], w[1], ww])
			x += ww
		lines.append(line)
	return lines


static func _line_w(line: Array) -> float:
	var w := 0.0
	for t in line:
		w += float(t[2])
	return w


## The paragraph as tokens: [word, forced colour or null]; "" between words is a space.
## «[+…]» and «[-…]» force their words green or red; the brackets go.
static func _words(para: String) -> Array:
	var out: Array = []
	var forced: Variant = null
	var i := 0
	var word := ""
	while i < para.length():
		var ch := para[i]
		if ch == "[" and i + 1 < para.length() and para[i + 1] in ["+", "-"]:
			forced = GOOD if para[i + 1] == "+" else BAD
			i += 2
			continue
		if ch == "]" and forced != null:
			if word != "":
				out.append([word, forced])
				word = ""
			forced = null
			i += 1
			continue
		if ch == " ":
			if word != "":
				out.append([word, forced])
				word = ""
			out.append(["", null])
		else:
			word += ch
		i += 1
	if word != "":
		out.append([word, forced])
	return out


## Each word's colour: forced, its trait's, a number's trait (the nearest trait word before it,
## else after it, looking past other numbers and short words) or the base.
static func _colour(tokens: Array, base: Color) -> Array:
	var words: Array = []
	for t in tokens:
		if str(t[0]) != "":
			words.append(t)
	var traits: Array = []
	for w in words:
		traits.append(_trait(str(w[0])))
	var out: Array = []
	var k := 0
	for t in tokens:
		if str(t[0]) == "":
			out.append(["", null])
			continue
		var c: Variant = t[1]
		if c == null:
			c = traits[k]
		if c == null and _is_num(str(t[0])):
			c = _near(words, traits, k)
		out.append([t[0], c if c != null else base])
		k += 1
	return out


## PT-33: a number never looks across a comma or a full stop — «мест +8, мана +10» (the +8 was
## painted as mana).
static func _near(words: Array, traits: Array, k: int) -> Variant:
	for step in [-1, 1]:
		var j: int = k + step
		if step == 1 and _ends_clause(str(words[k][0])):
			continue
		while j >= 0 and j < words.size():
			if step == -1 and _ends_clause(str(words[j][0])):
				break
			if traits[j] != null:
				return traits[j]
			var w := _bare(str(words[j][0]))
			if not (_is_num(w) or w in SKIP or w == "/"):
				break
			if step == 1 and _ends_clause(str(words[j][0])):
				break
			j += step
	return null


static func _ends_clause(word: String) -> bool:
	return word != "" and ",;.!?".contains(word[word.length() - 1])


static func _trait(word: String) -> Variant:
	var w := _bare(word)
	if w in MANA_WORDS:
		return MANA
	for s in STEMS:
		if w.begins_with(str(s[0])):
			return s[1]
	return null


static func _bare(word: String) -> String:
	var w := word.to_lower()
	while w != "" and PUNCT.contains(w[0]):
		w = w.substr(1)
	while w != "" and PUNCT.contains(w[w.length() - 1]):
		w = w.substr(0, w.length() - 1)
	return w


static func _is_num(word: String) -> bool:
	for ch in word:
		if ch in "0123456789×":
			return true
	return false
