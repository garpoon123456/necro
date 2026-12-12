class_name SaveGame
## The run in progress, saved on the map after every move (a roguelike: one run, gone at its end).
## The schema version is in the file: a save of another version is dropped, not half-read.

const PATH := "user://run.json"
## 3: the forward-only map and battle variety of PT-15 (an older save would rebuild another land)
const VERSION := 10  # PT-27: the map's rhythm, no decrees (an older save rebuilds another land)


static func exists(path := PATH) -> bool:
	return not read(path).is_empty()


static func write(data: Dictionary, path := PATH) -> void:
	data["version"] = VERSION
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))


## The saved run, or {} when there is none or it is of another version.
static func read(path := PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary or int((d as Dictionary).get("version", 0)) != VERSION:
		return {}
	return d


static func clear(path := PATH) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
