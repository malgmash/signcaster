extends GutTest
## Real preference persistence and audio routing, with a deterministic tracker substitute.

const Profile = preload("res://engine/profile.gd")
const Preferences = preload("res://engine/preferences.gd")
const Schema = preload("res://engine/save_schema.gd")
const Storage = preload("res://engine/save_system.gd")
const Files = preload("res://tests/helpers/failing_save_file.gd")
const SettingsScene = preload("res://skins/menu/settings_menu.tscn")


class TrackerStub:
	extends Node
	var accepted: bool = true
	var port: int = 0
	var mirror: bool = false

	func apply_settings(next_port: int, next_mirror: bool) -> bool:
		if not accepted:
			return false
		port = next_port
		mirror = next_mirror
		return true


var _folder: String
var _profile: Node
var _save: Node
var _files: RefCounted
var _tracker: Node
var _preferences: RefCounted
var _audio: Dictionary = {}
var _previous_profile: Node


func before_each() -> void:
	Game.end_session("quit")
	for bus: String in ["SFX", "Music"]:
		var index: int = AudioServer.get_bus_index(bus)
		_audio[index] = [AudioServer.get_bus_volume_db(index), AudioServer.is_bus_mute(index)]
	_folder = "user://settings-tests-%d" % get_instance_id()
	DirAccess.make_dir_recursive_absolute(_folder)
	_files = Files.new()
	_save = Storage.new(_folder.path_join("save.json"), _files)
	add_child(_save)
	_tracker = TrackerStub.new()
	_preferences = Preferences.new(_tracker)
	_profile = Profile.new(_preferences)
	add_child(_profile)
	_profile.open(_save)
	_previous_profile = Game._profile
	Game._profile = _profile
	watch_signals(EventBus)


func after_each() -> void:
	Game.end_session("quit")
	Game._profile = _previous_profile
	_profile.free()
	_save.free()
	_tracker.free()
	for index: int in _audio:
		AudioServer.set_bus_volume_db(index, _audio[index][0])
		AudioServer.set_bus_mute(index, _audio[index][1])
	for file: String in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(file))
	DirAccess.remove_absolute(_folder)


func test_settings_round_trip_applies_mirror_port_and_both_audio_buses() -> void:
	var changed: Dictionary = {
		"mirror_hands": true,
		"tracker_port": 49020,
		"sfx_volume": 0.0,
		"music_volume": 0.25,
		"text_scale": 1.5,
		"colorblind_palette": true,
		"reduce_motion": true,
	}
	assert_true(Game.set_settings(changed))
	await get_tree().process_frame
	assert_eq(_files.writes, 1)
	assert_eq(_tracker.port, 49020)
	assert_true(_tracker.mirror)
	assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")))
	assert_almost_eq(
		AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")), linear_to_db(0.25), 0.001
	)
	_profile.free()
	_profile = Profile.new(_preferences)
	add_child(_profile)
	_profile.open(_save)
	Game._profile = _profile
	for key: String in changed:
		assert_eq(Game.get_settings()[key], changed[key])
	assert_signal_emit_count(EventBus, "settings_changed", 1)
	assert_true(Game.set_settings({"sfx_volume": 0.5}))
	assert_false(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")))


func test_invalid_edits_change_nothing_and_do_not_save() -> void:
	var original: Dictionary = Game.get_settings()
	var invalid: Array[Dictionary] = [
		{"tracker_port": 47801},
		{"tracker_port": 49000.5},
		{"tracker_port": 1023},
		{"tracker_port": 65536},
		{"tracker_port": true},
		{"mirror_hands": 1},
		{"sfx_volume": -0.1},
		{"music_volume": 1.1},
		{"music_volume": NAN},
		{"text_scale": "large"},
		{"text_scale": true},
		{"colorblind_palette": "yes"},
		{"reduce_motion": 1},
		{"future_key": false},
	]
	for change: Dictionary in invalid:
		assert_false(Game.set_settings(change))
		assert_eq(Game.get_settings(), original)
	await get_tree().process_frame
	assert_eq(_files.writes, 0)
	assert_signal_not_emitted(EventBus, "settings_changed")


func test_occupied_port_rejects_entire_edit_without_muting_audio_or_saving() -> void:
	var original: Dictionary = Game.get_settings()
	_tracker.accepted = false
	assert_false(
		Game.set_settings({"tracker_port": 49100, "mirror_hands": true, "music_volume": 0.0})
	)
	assert_eq(Game.get_settings(), original)
	assert_false(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")))
	assert_string_contains(Game.get_settings_error(), "49100")
	await get_tree().process_frame
	assert_eq(_files.writes, 0)
	_tracker.accepted = true
	assert_true(Game.set_settings({"tracker_port": 49100}))
	assert_eq(Game.get_settings_error(), "")


func test_saved_unknown_fields_survive_and_startup_bind_failure_keeps_saved_port() -> void:
	_save.update_data(
		{"settings": {"future": {"option": true}, "tracker_port": 49050, "music_volume": 0.0}}
	)
	_save.save_now()
	_tracker.accepted = false
	_profile.free()
	_profile = Profile.new(_preferences)
	add_child(_profile)
	_profile.open(_save)
	Game._profile = _profile
	assert_eq(Game.get_settings()["tracker_port"], 49050)
	assert_string_contains(Game.get_settings_error(), "49050")
	assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")))
	_tracker.accepted = true
	assert_true(Game.set_settings({"sfx_volume": 0.1}))
	_profile.flush()
	assert_eq(_save.get_data()["settings"]["future"], {"option": true})


func test_tracker_settings_cannot_interrupt_a_study_or_live_challenge() -> void:
	Game.start_session("qb")
	Game.start_level(Game.get_level_ids("qb")[0])
	assert_false(Game.set_settings({"mirror_hands": true}))
	Game.skip_study()
	assert_false(Game.set_settings({"tracker_port": 49099}))
	assert_true(Game.set_settings({"sfx_volume": 0.0}))
	await get_tree().process_frame
	assert_eq(_files.writes, 0)
	Game.end_session("quit")
	await get_tree().process_frame
	assert_eq(_files.writes, 1)


func test_settings_controls_apply_and_report_disk_failures_honestly() -> void:
	var view: Control = SettingsScene.instantiate()
	add_child(view)
	view.open()
	view._mirror.button_pressed = true
	view._sfx.value = 0
	view.get_node("%Apply").pressed.emit()
	await get_tree().process_frame
	assert_eq(view.get_node("%Message").text, "Settings saved.")
	assert_true(Game.get_settings()["mirror_hands"])
	_files.fail_write = true
	view._music.value = 0
	view.get_node("%Apply").pressed.emit()
	await get_tree().process_frame
	assert_string_contains(view.get_node("%Message").text, "could not save")
	view.free()
