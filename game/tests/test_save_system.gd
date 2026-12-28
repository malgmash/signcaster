extends GutTest
## Real-file transactions, corruption handling and forward-compatible migration.

const Storage = preload("res://engine/save_system.gd")
const Files = preload("res://tests/helpers/failing_save_file.gd")
const Schema = preload("res://engine/save_schema.gd")

var _folder: String
var _path: String
var _files: RefCounted
var _save: Node


func before_each() -> void:
	_folder = "user://save-tests-%d" % get_instance_id()
	DirAccess.make_dir_recursive_absolute(_folder)
	_path = _folder.path_join("save.json")
	_files = Files.new()
	_save = Storage.new(_path, _files)
	add_child(_save)
	watch_signals(EventBus)


func after_each() -> void:
	_save.free()
	for file: String in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(file))
	DirAccess.remove_absolute(_folder)


func _put(data: Dictionary) -> void:
	_files.write_text(_path, JSON.stringify(data))


func test_scripts_never_open_the_players_profile_automatically() -> void:
	assert_null(Game._profile)
	assert_false(SaveSystem.get_status()["loaded"])


func test_missing_save_starts_fresh_without_writing() -> void:
	_save.load_save()
	assert_eq(_save.get_data()["wallet"]["coins"], 0)
	assert_eq(_files.writes, 0)
	assert_false(_files.exists(_path))
	assert_signal_not_emitted(EventBus, "save_reset")


func test_v1_migrates_and_preserves_unknown_nested_fields() -> void:
	var source: Dictionary = {
		"version": 1,
		"future": {"nested": [1, 2]},
		"wallet": {"coins": 99, "future": true},
		"settings": {"mirror_hands": true, "future": ["keep"]},
	}
	_put(source)
	_save.load_save()
	var loaded: Dictionary = _save.get_data()
	assert_eq(loaded["version"], 2)
	assert_eq(loaded["daily"], {})
	assert_eq(loaded["wallet"], {"coins": 99.0, "future": true})
	assert_eq(loaded["settings"]["future"], ["keep"])
	_save.save_now()
	_save.load_save()
	assert_eq(
		JSON.parse_string(JSON.stringify(_save.get_data())),
		JSON.parse_string(JSON.stringify(loaded))
	)
	loaded["future"]["nested"].append(3)
	assert_eq(_save.get_data()["future"]["nested"], [1.0, 2.0])


func test_successive_saves_replace_a_complete_file() -> void:
	_save.load_save()
	_save.save_now()
	_save.update_data({"wallet": {"coins": 250}})
	_save.save_now()
	_save.load_save()
	assert_eq(int(_save.get_data()["wallet"]["coins"]), 250)
	assert_false(_files.exists(_path + ".previous"))
	assert_false(_files.exists(_path + ".tmp"))
	assert_signal_emit_count(EventBus, "save_completed", 2)


func test_partial_write_leaves_previous_file_byte_for_byte() -> void:
	_put({"version": 1, "wallet": {"coins": 90}})
	var original: String = FileAccess.get_file_as_string(_path)
	_save.load_save()
	_files.fail_write = true
	_save.update_data({"wallet": {"coins": 100}})
	_save.save_now()
	assert_eq(FileAccess.get_file_as_string(_path), original)
	assert_true(_save.get_status()["write_failed"])
	assert_signal_emitted_with_parameters(EventBus, "save_failed", ["write_failed"])
	_files.fail_write = false
	_save.save_now()
	assert_false(_save.get_status()["write_failed"])
	assert_eq(int(JSON.parse_string(FileAccess.get_file_as_string(_path))["wallet"]["coins"]), 100)


func test_failed_commit_restores_the_previous_file() -> void:
	_put({"version": 1, "wallet": {"coins": 90}})
	var original: String = FileAccess.get_file_as_string(_path)
	_save.load_save()
	_files.fail_commit = true
	_save.save_now()
	assert_eq(FileAccess.get_file_as_string(_path), original)
	assert_signal_not_emitted(EventBus, "save_completed")


func test_failed_rollback_is_recovered_on_next_open() -> void:
	_put({"version": 1, "wallet": {"coins": 90}})
	_save.load_save()
	_files.fail_commit = true
	_files.fail_restore = true
	_save.update_data({"wallet": {"coins": 100}})
	_save.save_now()
	assert_true(_files.exists(_path + ".previous"))
	_files.fail_restore = false
	_save.load_save()
	assert_eq(int(_save.get_data()["wallet"]["coins"]), 90)
	assert_signal_not_emitted(EventBus, "save_reset")


func test_failed_backup_keeps_previous_save() -> void:
	_put({"version": 1})
	var original: String = FileAccess.get_file_as_string(_path)
	_save.load_save()
	_files.fail_backup = true
	_save.save_now()
	assert_eq(FileAccess.get_file_as_string(_path), original)
	assert_signal_not_emitted(EventBus, "save_completed")


func test_interrupted_swap_recovers_old_save_and_ignores_partial_temp() -> void:
	_put({"version": 1, "wallet": {"coins": 31}})
	_files.move(_path, _path + ".previous")
	_files.write_text(_path + ".tmp", "broken")
	_save.load_save()
	assert_eq(int(_save.get_data()["wallet"]["coins"]), 31)
	assert_false(_save.get_status()["read_only"])


func test_corrupt_save_is_quarantined_without_overwriting_older_bad_file() -> void:
	_files.write_text(_folder.path_join("save.bad.json"), "earlier")
	_files.write_text(_path, "not JSON")
	_save.load_save()
	assert_eq(FileAccess.get_file_as_string(_folder.path_join("save.bad.json")), "earlier")
	assert_eq(FileAccess.get_file_as_string(_folder.path_join("save.bad.1.json")), "not JSON")
	assert_eq(_save.get_data()["wallet"]["coins"], 0)
	assert_signal_emitted_with_parameters(EventBus, "save_reset", ["unreadable"])
	assert_false(_save.get_status()["message"].is_empty())


func test_valid_json_with_wrong_root_is_corrupt() -> void:
	_files.write_text(_path, "[1, 2]")
	_save.load_save()
	assert_true(_files.exists(_folder.path_join("save.bad.json")))


func test_unreadable_file_is_preserved() -> void:
	_put({"version": 1})
	_files.fail_read = true
	_save.load_save()
	assert_true(_files.exists(_folder.path_join("save.bad.json")))
	assert_signal_emitted(EventBus, "save_reset")


func test_newer_version_is_never_replaced_or_quarantined() -> void:
	_put({"version": 99, "future": [1, 2, 3]})
	var original: String = FileAccess.get_file_as_string(_path)
	_save.load_save()
	_save.save_now()
	assert_true(_save.get_status()["read_only"])
	assert_eq(FileAccess.get_file_as_string(_path), original)
	assert_signal_not_emitted(EventBus, "save_reset")


func test_malformed_settings_are_normalized_without_losing_extra_keys() -> void:
	var settings: Dictionary = (
		Schema
		. settings(
			{
				"mirror_hands": "yes",
				"tracker_port": true,
				"text_scale": -1,
				"sfx_volume": 2,
				"music_volume": 0.4,
				"extra": {"keep": true},
			}
		)
	)
	assert_eq(settings["mirror_hands"], false)
	assert_eq(settings["tracker_port"], 47800)
	assert_eq(settings["text_scale"], 1.0)
	assert_eq(settings["sfx_volume"], 0.8)
	assert_eq(settings["music_volume"], 0.4)
	assert_eq(settings["extra"], {"keep": true})
