extends Node
## Saves and loads everything the games need to remember.
## The file lives in Godot's private "user://" folder, so it works on Windows and Android.

const SAVE_PATH: String = "user://christmas_arcade_save.json"

var data: Dictionary = {}


func _ready() -> void:
	load_data()


func _defaults() -> Dictionary:
	return {
		"settings": {"music_on": true, "sfx_on": true},
		"penguin": {"high_score": 0, "best_distance": 0, "games_played": 0},
		"jigsaw": {"placed": [], "loose": {}, "elapsed": 0.0, "completed": false, "best_time": 0.0},
		"hunt": {"found": [], "elapsed": 0.0, "completed": false, "best_time": 0.0},
	}


func load_data() -> void:
	data = _defaults()
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		_merge(data, parsed)


func _merge(target: Dictionary, source: Dictionary) -> void:
	for key in source.keys():
		if target.has(key) and typeof(target[key]) == TYPE_DICTIONARY and typeof(source[key]) == TYPE_DICTIONARY:
			_merge(target[key], source[key])
		else:
			target[key] = source[key]


func save_data() -> void:
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Could not write save file.")
		return
	file.store_string(JSON.stringify(data))
	file.close()


func get_value(section: String, key: String, default_value: Variant = null) -> Variant:
	if data.has(section) and typeof(data[section]) == TYPE_DICTIONARY and data[section].has(key):
		return data[section][key]
	return default_value


func set_value(section: String, key: String, value: Variant, save_now: bool = true) -> void:
	if not data.has(section):
		data[section] = {}
	data[section][key] = value
	if save_now:
		save_data()
