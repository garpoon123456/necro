class_name MetaSave
## PT-24 (M10, M20): what stays between runs — the unlocks opened and the bestiary's kinds seen.
## Its own file: a run's save comes and goes, this one only grows.

const PATH := "user://meta.json"


static func read(path := PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


static func write(d: Dictionary, path := PATH) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d))


## The ids in a list of the file ("unlocks", "seen").
static func list(key: String, path := PATH) -> Array[String]:
	var out: Array[String] = []
	for id in read(path).get(key, []):
		out.append(str(id))
	return out


## Adds the ids not in the list `key` yet (one write); returns those new ones.
static func add_many(key: String, ids: Array, path := PATH) -> Array[String]:
	var d := read(path)
	var l: Array = d.get(key, [])
	var new: Array[String] = []
	for id in ids:
		if not l.has(str(id)) and not new.has(str(id)):
			new.append(str(id))
	if not new.is_empty():
		l.append_array(new)
		d[key] = l
		write(d, path)
	return new


## Adds `id` to the list `key`; true when it was not there yet.
static func add(key: String, id: String, path := PATH) -> bool:
	var d := read(path)
	var l: Array = d.get(key, [])
	if l.has(id):
		return false
	l.append(id)
	d[key] = l
	write(d, path)
	return true
