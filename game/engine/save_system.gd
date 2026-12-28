extends Node
## Loads, migrates and commits progress. Game controls when a write is safe.

const SaveFile = preload("res://engine/save_file.gd")
const Schema = preload("res://engine/save_schema.gd")

var _file: RefCounted
var _path: String
var _data: Dictionary = {}
var _loaded: bool = false
var _read_only: bool = false
var _message: String = ""
var _write_failed: bool = false


func _init(path: String = "user://save.json", file: RefCounted = null) -> void:
	_path = path
	_file = file if file != null else SaveFile.new()


## Reads a supported save or starts fresh; an unreadable original is preserved first.
func load_save() -> void:
	_data = Schema.fresh()
	_loaded = true
	_read_only = false
	_message = ""
	_write_failed = false
	if _file.recover(_path) != OK:
		_block("Progress could not be opened. Your previous save has been kept.")
		return
	if not _file.exists(_path):
		return
	var read: Dictionary = _file.read_text(_path)
	var json: JSON = JSON.new()
	if read["error"] != OK or json.parse(read["text"]) != OK or not json.data is Dictionary:
		_reset_bad_save("unreadable")
		return
	var source: Dictionary = json.data
	var version: int = Schema.whole(source.get("version"))
	if version > Schema.VERSION:
		_block("This save needs a newer Signcaster version. It has been kept unchanged.")
		return
	var migrated: Dictionary = migrate(source)
	if migrated.is_empty():
		_reset_bad_save("invalid_version")
		return
	_data = migrated


## Commits the staged snapshot unless opening the original save failed safely.
func save_now() -> void:
	if not _loaded or _read_only:
		return
	var error: Error = _file.commit(_path, JSON.stringify(_data, "\t") + "\n")
	if error != OK:
		_write_failed = true
		_message = "Progress could not be saved. Keep the game open and try again."
		EventBus.save_failed.emit("write_failed")
		return
	if _write_failed:
		_message = "Progress saved successfully."
	_write_failed = false
	EventBus.save_completed.emit()


## A detached snapshot; callers cannot mutate the pending save through it.
func get_data() -> Dictionary:
	return _data.duplicate(true)


## Stages changed top-level state, retaining fields owned by future versions.
func update_data(snapshot: Dictionary) -> void:
	_data.merge(snapshot.duplicate(true), true)


## Migrate a version 1 file to version 2, including an empty daily state.
func migrate(data: Dictionary) -> Dictionary:
	return Schema.migrate(data)


## Status remains queryable when the menu opens after the initial load events.
func get_status() -> Dictionary:
	return {
		"loaded": _loaded,
		"read_only": _read_only,
		"message": _message,
		"write_failed": _write_failed,
		"path": ProjectSettings.globalize_path(_path),
	}


func _reset_bad_save(reason: String) -> void:
	var bad: String = _path.get_basename() + ".bad.json"
	var suffix: int = 1
	while _file.exists(bad):
		bad = _path.get_basename() + ".bad.%d.json" % suffix
		suffix += 1
	if _file.move(_path, bad) != OK:
		_block("Progress could not be opened. Your original save has been kept.")
		return
	_message = "We could not read your progress. A copy was kept and a fresh game started."
	EventBus.save_reset.emit(reason)


func _block(message: String) -> void:
	_read_only = true
	_message = message
	EventBus.save_failed.emit("load_blocked")
