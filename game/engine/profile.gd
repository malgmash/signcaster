extends Node
## Restores state owners and schedules saves only at the documented safe moments.

const Schema = preload("res://engine/save_schema.gd")
const Preferences = preload("res://engine/preferences.gd")

var _storage: Node
var _settings: Dictionary = Schema.SETTINGS.duplicate(true)
var _pending: bool = false
var _signals: Dictionary = {}
var _preferences: RefCounted
var _settings_error: String = ""


func _init(preferences: RefCounted = null) -> void:
	_preferences = preferences if preferences != null else Preferences.new(TrackerClient)


## Opens a profile after all autoloads are ready. Tests supply storage in a temporary folder.
func open(storage: Node) -> void:
	_storage = storage
	_storage.load_save()
	var data: Dictionary = _storage.get_data()
	Economy.from_dict(data)
	Store.from_dict(data)
	WordBank.restore_progress(data)
	DailyChallenge.from_dict(data)
	_settings = Schema.settings(data.get("settings"))
	_settings_error = _preferences.apply(_settings, true)
	_signals = {
		EventBus.level_completed: _level_completed,
		EventBus.item_purchased: _item_purchased,
		EventBus.item_equipped: _item_equipped,
		EventBus.session_ended: _session_ended,
	}
	for event: Signal in _signals:
		event.connect(_signals[event])


func _exit_tree() -> void:
	for event: Signal in _signals:
		if event.is_connected(_signals[event]):
			event.disconnect(_signals[event])


## A detached settings snapshot, including preserved future fields.
func get_settings() -> Dictionary:
	return _settings.duplicate(true)


## The latest settings failure, also retained for screens opened after startup.
func get_settings_error() -> String:
	return _settings_error


## Validates and applies an edit atomically, then queues a safe save.
func set_settings(changes: Dictionary) -> bool:
	if not Schema.valid_changes(changes):
		return _reject_settings("Settings contain an invalid value. Check the port and ranges.")
	var candidate: Dictionary = _settings.duplicate(true)
	for key: String in Schema.SETTINGS:
		if changes.has(key):
			candidate[key] = changes[key]
	var network_changed: bool = (
		candidate["tracker_port"] != _settings["tracker_port"]
		or candidate["mirror_hands"] != _settings["mirror_hands"]
	)
	if network_changed and ChallengeManager.get_state() in ["study", "live"]:
		return _reject_settings("Return to the menu before changing tracker settings.")
	var error: String = _preferences.apply(candidate)
	if not error.is_empty():
		return _reject_settings(error)
	_settings_error = ""
	_settings = Schema.settings(candidate)
	EventBus.settings_changed.emit(get_settings())
	_request_save()
	return true


func _reject_settings(reason: String) -> bool:
	_settings_error = reason
	EventBus.settings_failed.emit(reason)
	return false


## Stages the latest state after all reward listeners have finished.
func flush() -> void:
	if _storage == null or not _pending or ChallengeManager.get_state() == "live":
		return
	_pending = false
	var data: Dictionary = Economy.to_dict()
	data.merge(Store.to_dict(), true)
	data.merge(WordBank.get_progress(), true)
	data.merge(DailyChallenge.to_dict(), true)
	data["settings"] = get_settings()
	_storage.update_data(data)
	_storage.save_now()


## Commits final progress after Game has stopped the current challenge on exit.
func save_on_exit() -> void:
	_pending = true
	flush()


func _request_save() -> void:
	_pending = true
	flush.call_deferred()


func _level_completed(_id: String, _stars: int, _coins: int, _perfect: bool) -> void:
	_request_save()


func _item_purchased(_id: String) -> void:
	_request_save()


func _item_equipped(_slot: String, _id: String) -> void:
	_request_save()


func _session_ended(_reason: String) -> void:
	_request_save()
