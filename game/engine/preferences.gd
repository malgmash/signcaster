extends RefCounted
## Applies validated preferences to runtime services, with an injectable tracker for tests.

var _tracker: Node


func _init(tracker: Node) -> void:
	_tracker = tracker


## Returns an explanation on failure. A rejected port change leaves all preferences intact.
func apply(settings: Dictionary, loading: bool = false) -> String:
	var accepted: bool = _tracker.apply_settings(
		int(settings["tracker_port"]), bool(settings["mirror_hands"])
	)
	if accepted or loading:
		_set_volume("SFX", float(settings["sfx_volume"]))
		_set_volume("Music", float(settings["music_volume"]))
	if not accepted:
		return (
			"Tracker port %d is unavailable. Choose another port; Read it still works."
			% settings["tracker_port"]
		)
	return ""


func _set_volume(bus: String, volume: float) -> void:
	var index: int = AudioServer.get_bus_index(bus)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, is_zero_approx(volume))
	AudioServer.set_bus_volume_db(index, linear_to_db(volume) if volume > 0.0 else 0.0)
