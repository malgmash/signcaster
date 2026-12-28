extends Node
## Loads the JSON content in res://content and hands it out through typed getters.
##
## scripts/validate_content.py checks the shape of every file. Config only checks that each
## file exists, parses, and has a version this code understands (docs/DATA_FORMATS.md).
## Treat the returned dictionaries as read-only.

const CONTENT_DIR: String = "res://content"
const SUPPORTED_VERSION: int = 1
const DIFFICULTY_VERSION: int = 2
const MODES: PackedStringArray = ["qb", "wizard"]

var _difficulty: Dictionary = {}
var _scoring: Dictionary = {}
var _economy: Dictionary = {}
var _tracker: Dictionary = {}
var _daily: Dictionary = {}
var _catalogs: Dictionary = {}
var _word_packs: Array[Dictionary] = []
var _load_errors: PackedStringArray = []


func _ready() -> void:
	load_from(CONTENT_DIR)


## Loads every content file under [param content_dir]. Returns true if nothing went wrong.
func load_from(content_dir: String) -> bool:
	_load_errors.clear()
	_difficulty = _load_json(content_dir.path_join("config/difficulty.json"), DIFFICULTY_VERSION)
	if not _difficulty.is_empty() and int(_difficulty["version"]) == 1:
		_migrate_difficulty()
	_scoring = _load_json(content_dir.path_join("config/scoring.json"))
	_economy = _load_json(content_dir.path_join("config/economy.json"))
	_tracker = _load_json(content_dir.path_join("config/tracker.json"))
	_daily = _load_json(content_dir.path_join("config/daily.json"))
	_catalogs = {}
	for mode: String in MODES:
		_catalogs[mode] = _load_json(content_dir.path_join("store/%s_catalog.json" % mode))
	_word_packs = _load_word_packs(content_dir.path_join("word_packs"))
	return _load_errors.is_empty()


## The difficulty config: modes, tiers, groups, adaptive and review settings.
func get_difficulty() -> Dictionary:
	return _difficulty


## The scoring config: thresholds, points and star rules.
func get_scoring() -> Dictionary:
	return _scoring


## The economy config: coin rewards and streak freezes.
func get_economy() -> Dictionary:
	return _economy


## Daily length and the existing beginner rules used by each mode.
func get_daily() -> Dictionary:
	return _daily


## The tracker config: how strict letter recognition is (sent to the tracker in config).
func get_tracker() -> Dictionary:
	return _tracker


## Every word pack, sorted by file name.
func get_word_packs() -> Array[Dictionary]:
	return _word_packs


## The store catalog for [param mode] ("qb" or "wizard"), or an empty dictionary.
func get_store_catalog(mode: String) -> Dictionary:
	return _catalogs.get(mode, {})


## Problems found by the last load. Empty means all content loaded.
func get_load_errors() -> PackedStringArray:
	return _load_errors.duplicate()


func _load_word_packs(folder: String) -> Array[Dictionary]:
	var packs: Array[Dictionary] = []
	if not DirAccess.dir_exists_absolute(folder):
		_report("%s is missing" % folder)
		return packs
	var files: PackedStringArray = DirAccess.get_files_at(folder)
	files.sort()
	for file_name: String in files:
		if file_name.get_extension() != "json":
			continue
		var pack: Dictionary = _load_json(folder.path_join(file_name))
		if not pack.is_empty():
			packs.append(pack)
	if packs.is_empty():
		_report("%s has no word packs" % folder)
	return packs


func _load_json(path: String, supported: int = SUPPORTED_VERSION) -> Dictionary:
	if not FileAccess.file_exists(path):
		_report("%s is missing" % path)
		return {}
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		var line: int = json.get_error_line()
		_report("%s is not valid JSON (line %d: %s)" % [path, line, json.get_error_message()])
		return {}
	if not json.data is Dictionary:
		_report("%s must contain a JSON object" % path)
		return {}
	var data: Dictionary = json.data
	var version: Variant = data.get("version")
	if (
		not (version is float or version is int)
		or version != int(version)
		or version < 1
		or version > supported
	):
		_report("%s has version %s, expected 1 to %d" % [path, str(version), supported])
		return {}
	return data


func _migrate_difficulty() -> void:
	# Version 1 used these timings in the bubble widget. Preserve that behavior on load.
	_difficulty["version"] = DIFFICULTY_VERSION
	_difficulty["presentation"] = {
		"fade_seconds": 2.5, "flash_seconds": 0.8, "audible_at_ratio": 0.5
	}
	for settings: Dictionary in _difficulty.get("modes", {}).values():
		settings["keep_bubble"] = false


func _report(message: String) -> void:
	_load_errors.append(message)
	push_error("Config: %s" % message)
