extends Node
## Restores state owners and schedules saves only at the documented safe moments.

const Schema = preload("res://engine/save_schema.gd")

var _storage: Node
var _settings: Dictionary = Schema.SETTINGS.duplicate(true)
var _pending: bool = false
var _signals: Dictionary = {}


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


## A detached settings snapshot; implementing their controls belongs to M11.
func get_settings() -> Dictionary:
	return _settings.duplicate(true)


## Updates valid known settings and queues a safe save, retaining unknown saved settings.
func set_settings(changes: Dictionary) -> void:
	var candidate: Dictionary = _settings.duplicate(true)
	for key: String in Schema.SETTINGS:
		if changes.has(key):
			candidate[key] = changes[key]
	_settings = Schema.settings(candidate)
	_request_save()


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
