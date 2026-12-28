extends GutTest
## Daily entry and result screens exercise the actual QB and Wizard views.

const FakeTracker = preload("res://tests/helpers/fake_tracker.gd")

var _view: Control
var _tracker: Node
var _old_tracker: Node


func before_each() -> void:
	Game.end_session("test")
	DailyChallenge.from_dict({})
	Economy.from_dict({})
	Store.from_dict({})
	WordBank.reset_progress()
	Clock.set_fake_time(100)
	Clock.set_fake_calendar(Clock.day_number("2026-12-20") * Clock.SECONDS_PER_DAY)
	_old_tracker = ChallengeManager._tracker_client
	_tracker = FakeTracker.new()
	ChallengeManager._tracker_client = _tracker
	ChallengeManager.set_process(false)


func after_each() -> void:
	Game.end_session("test")
	if is_instance_valid(_view):
		_view.free()
	await get_tree().process_frame
	DailyChallenge.from_dict({})
	ChallengeManager._tracker_client = _old_tracker
	_tracker.free()
	ChallengeManager.set_process(true)
	Clock.clear_fake_time()
	Clock.clear_fake_calendar()


func _play(mode: String) -> void:
	assert_true(Game.request_daily(mode))
	_view = load("res://skins/%s/%s_main.tscn" % [mode, mode]).instantiate()
	add_child(_view)
	assert_true(_view._is_daily)
	var count: int = ChallengeManager.get_challenge()["level_size"]
	assert_true(_view.get_node("%Hud/ModeLabel").text.contains("DAILY 2026-12-20"))
	for _index: int in range(count):
		Game.skip_study()
		for letter: String in str(ChallengeManager.get_challenge()["word"]):
			Game.submit_typed_letter(letter)
		Game.next_challenge()
	var outcome: Control = _view.get_node("%OutcomeView")
	assert_eq(outcome.get_node("%Banner").text, "DAILY COMPLETE")
	assert_false(outcome.get_node("%RetryButton").visible)
	assert_true(outcome.get_node("%MenuButton").has_focus())
	assert_true(outcome.get_node("%Hint").text.contains("+20 coins"))
	assert_eq(Economy.get_total_stars(mode), 0)
	assert_eq(Game.get_daily_state(mode)["days"], 1)


func test_qb_daily_results_and_reward() -> void:
	_play("qb")
	assert_eq(Economy.get_balance(), 90)
	assert_false(_view.get_node("%OutcomeView").get_node("%NextDriveButton").visible)


func test_wizard_daily_results_and_reward() -> void:
	_play("wizard")
	assert_eq(Economy.get_balance(), 75)
	assert_false(_view.get_node("%OutcomeView").get_node("%NextPathButton").visible)


func test_menu_updates_both_modes_when_the_calendar_rolls_over() -> void:
	DailyChallenge.prepare("qb")
	DailyChallenge.complete()
	_view = load("res://skins/menu/main_menu.tscn").instantiate()
	add_child(_view)
	assert_true(_view.get_node("%QbDailyButton").disabled)
	assert_true(_view.get_node("%WizardDailyButton").disabled)
	assert_true(_view.get_node("%DailyStreak").text.contains("streak: 1"))
	Clock.set_fake_calendar(Clock.day_number("2026-12-21") * Clock.SECONDS_PER_DAY)
	_view._refresh_daily()
	assert_false(_view.get_node("%QbDailyButton").disabled)
	assert_false(_view.get_node("%WizardDailyButton").disabled)
	assert_eq(WordBank.get_progress()["session_count"], 0)
