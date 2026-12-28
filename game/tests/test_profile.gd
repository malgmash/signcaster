extends GutTest
## Saving is driven by completed operations, and restoring never rewards a player twice.

const Profile = preload("res://engine/profile.gd")
const Storage = preload("res://engine/save_system.gd")
const Files = preload("res://tests/helpers/failing_save_file.gd")
const FakeTracker = preload("res://tests/helpers/fake_tracker.gd")


class PreferencesStub:
	extends RefCounted

	func apply(_settings: Dictionary, _loading: bool = false) -> String:
		return ""


var _folder: String
var _path: String
var _profile: Node
var _save: Node
var _files: RefCounted
var _old_tracker: Node
var _tracker: Node


func before_each() -> void:
	_folder = "user://profile-tests-%d" % get_instance_id()
	DirAccess.make_dir_recursive_absolute(_folder)
	_path = _folder.path_join("save.json")
	_files = Files.new()
	_save = Storage.new(_path, _files)
	add_child(_save)
	_profile = Profile.new(PreferencesStub.new())
	add_child(_profile)
	_profile.open(_save)
	_old_tracker = ChallengeManager._tracker_client
	_tracker = FakeTracker.new()
	ChallengeManager._tracker_client = _tracker
	ChallengeManager.set_process(false)
	Clock.set_fake_time(100)
	watch_signals(EventBus)


func after_each() -> void:
	Game.end_session("quit")
	_profile.free()
	_save.free()
	ChallengeManager._tracker_client = _old_tracker
	_tracker.free()
	ChallengeManager.set_process(true)
	Clock.clear_fake_time()
	Clock.clear_fake_calendar()
	DailyChallenge.from_dict({})
	for file: String in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(file))
	DirAccess.remove_absolute(_folder)


func test_settings_change_while_live_waits_for_a_safe_moment() -> void:
	Game.start_session("qb")
	Game.start_level(Game.get_level_ids("qb")[0])
	Game.skip_study()
	_profile.set_settings({"text_scale": 1.5})
	await get_tree().process_frame
	assert_eq(_files.writes, 0)
	Game.set_paused(true)
	_profile.flush()
	assert_eq(_files.writes, 0, "Paused live challenges also cannot save")
	Game.end_session("quit")
	await get_tree().process_frame
	assert_eq(_files.writes, 1)
	assert_eq(_save.get_data()["settings"]["text_scale"], 1.5)


func test_purchase_and_equipment_round_trip_with_exact_balance() -> void:
	Economy.add_coins(1000, "fixture")
	Store.buy("wizard.robe.galaxy")
	await get_tree().process_frame
	assert_eq(_files.writes, 1)
	Store.equip("wizard.robe.galaxy")
	await get_tree().process_frame
	assert_eq(_files.writes, 2)
	var saved: Dictionary = _save.get_data()
	Economy.from_dict({})
	Store.from_dict({})
	_profile.free()
	_profile = Profile.new(PreferencesStub.new())
	add_child(_profile)
	_profile.open(_save)
	assert_eq(Economy.get_balance(), 700)
	assert_eq(Store.get_equipped("wizard", "robe"), "wizard.robe.galaxy")
	assert_eq(Economy.to_dict()["wallet"], saved["wallet"])
	assert_signal_emit_count(EventBus, "item_purchased", 1)
	assert_signal_emit_count(EventBus, "item_equipped", 1)


func test_completed_level_saves_final_rewards_and_word_progress() -> void:
	Game.start_session("wizard")
	var level_id: String = Game.get_level_ids("wizard")[0]
	Game.start_level(level_id)
	var size: int = ChallengeManager.get_challenge()["level_size"]
	for _index: int in range(size):
		Game.skip_study()
		for letter: String in str(ChallengeManager.get_challenge()["word"]):
			Game.submit_typed_letter(letter)
		Game.next_challenge()
	await get_tree().process_frame
	assert_eq(_files.writes, 1)
	assert_eq(_save.get_data()["wallet"]["coins"], 55)
	assert_eq(_save.get_data()["levels"][level_id]["best_stars"], 3)
	assert_eq(_save.get_data()["words"], WordBank.get_progress()["words"])
	assert_eq(_save.get_data()["session_count"], 1)


func test_quit_flushes_even_when_no_deferred_frame_remains() -> void:
	Economy.add_coins(70, "fixture")
	Game.end_session("exit")
	_profile.save_on_exit()
	assert_eq(_files.writes, 1)
	assert_eq(_save.get_data()["wallet"]["coins"], 70)


func test_daily_claim_and_bonus_persist_in_the_same_completed_level_save() -> void:
	Clock.set_fake_calendar(Clock.day_number("2026-12-20") * Clock.SECONDS_PER_DAY)
	Game.request_daily("wizard")
	Game.start_session("wizard")
	assert_true(Game.start_daily("wizard"))
	var size: int = ChallengeManager.get_challenge()["level_size"]
	for _index: int in range(size):
		Game.skip_study()
		for letter: String in str(ChallengeManager.get_challenge()["word"]):
			Game.submit_typed_letter(letter)
		Game.next_challenge()
	await get_tree().process_frame
	assert_eq(_files.writes, 1)
	assert_eq(_save.get_data()["wallet"]["coins"], 75)
	assert_eq(_save.get_data()["daily"]["last_completed_date"], "2026-12-20")
	assert_eq(_save.get_data()["streak"]["days"], 1)
	assert_eq(_save.get_data()["levels"], {})
	_profile.free()
	_profile = Profile.new(PreferencesStub.new())
	add_child(_profile)
	_profile.open(_save)
	assert_eq(Economy.get_balance(), 75)
	assert_false(Game.request_daily("qb"))
