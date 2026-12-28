# gdlint: disable=max-public-methods
extends GutTest
## Calendar/streak boundaries and daily rewards use injected time and the real engine.

const FakeTracker = preload("res://tests/helpers/fake_tracker.gd")

var _tracker: Node
var _old_tracker: Node


func before_each() -> void:
	Game.end_session("test")
	DailyChallenge.from_dict({})
	Economy.from_dict({})
	Store.from_dict({})
	WordBank.reset_progress()
	WordBank.set_seed(17)
	Difficulty.set_seed(17)
	Clock.set_fake_time(100)
	_date("2026-12-20")
	_old_tracker = ChallengeManager._tracker_client
	_tracker = FakeTracker.new()
	ChallengeManager._tracker_client = _tracker
	ChallengeManager.set_process(false)
	watch_signals(EventBus)


func after_each() -> void:
	Game.end_session("test")
	DailyChallenge.from_dict({})
	ChallengeManager._tracker_client = _old_tracker
	_tracker.free()
	ChallengeManager.set_process(true)
	Clock.clear_fake_calendar()
	Clock.clear_fake_time()


func _date(date: String) -> void:
	Clock.set_fake_calendar(Clock.day_number(date) * Clock.SECONDS_PER_DAY)


func _streak(days: int, last: String, freezes: int) -> void:
	DailyChallenge.from_dict({"streak": {"days": days, "last_play_date": last, "freezes": freezes}})


func _complete(mode: String = "qb") -> int:
	var definition: Dictionary = DailyChallenge.prepare(mode)
	assert_false(definition.is_empty())
	return DailyChallenge.complete()


func test_first_completion_claims_shared_bonus_once() -> void:
	assert_eq(_complete(), 20)
	assert_eq(DailyChallenge.get_state("qb")["days"], 1)
	assert_false(DailyChallenge.get_state("wizard")["available"])
	assert_eq(DailyChallenge.prepare("wizard"), {})
	assert_eq(DailyChallenge.complete(), 0)
	assert_eq(Economy.get_balance(), 20)
	assert_signal_emit_count(EventBus, "streak_updated", 1)


func test_consecutive_days_cross_year_boundary() -> void:
	_streak(4, "2026-12-31", 0)
	_date("2027-01-01")
	_complete()
	assert_eq(DailyChallenge.get_state("qb")["days"], 5)


func test_one_missed_day_consumes_one_freeze_and_counts_only_played_day() -> void:
	_streak(4, "2026-12-18", 2)
	_complete()
	assert_signal_emitted_with_parameters(EventBus, "streak_updated", [5, 1])


func test_one_missed_day_without_freeze_restarts_without_losses() -> void:
	_streak(4, "2026-12-18", 0)
	Economy.add_coins(500, "fixture")
	Store.buy("wizard.robe.galaxy")
	var owned: Array = Store.to_dict()["owned_items"]
	_complete()
	assert_eq(DailyChallenge.get_state("qb")["days"], 1)
	assert_eq(Economy.get_balance(), 220)
	assert_eq(Store.to_dict()["owned_items"], owned)


func test_two_missed_days_restart_even_with_two_freezes() -> void:
	_streak(4, "2026-12-17", 2)
	_complete()
	assert_signal_emitted_with_parameters(EventBus, "streak_updated", [1, 2])


func test_freezes_are_earned_at_the_configured_interval_and_capped() -> void:
	_streak(6, "2026-12-19", 0)
	_complete()
	assert_signal_emitted_with_parameters(EventBus, "streak_updated", [7, 1])
	_streak(13, "2026-12-19", 2)
	_complete()
	assert_signal_emitted_with_parameters(EventBus, "streak_updated", [14, 2])


func test_freeze_can_be_spent_and_earned_on_the_same_completion() -> void:
	_streak(6, "2026-12-18", 1)
	_complete()
	assert_signal_emitted_with_parameters(EventBus, "streak_updated", [7, 1])


func test_switching_modes_preserves_one_shared_streak() -> void:
	_complete("wizard")
	_date("2026-12-21")
	_complete("qb")
	assert_eq(DailyChallenge.get_state("wizard")["days"], 2)
	assert_eq(Economy.get_balance(), 40)


func test_midnight_completion_belongs_to_the_start_date() -> void:
	DailyChallenge.prepare("wizard")
	_date("2026-12-21")
	DailyChallenge.complete()
	assert_eq(DailyChallenge.to_dict()["streak"]["last_play_date"], "2026-12-20")
	assert_true(DailyChallenge.get_state("qb")["available"])
	_complete()
	assert_eq(DailyChallenge.get_state("qb")["days"], 2)


func test_timezone_midnight_and_backward_date_never_duplicate_a_claim() -> void:
	var instant: int = Clock.day_number("2026-12-20") * Clock.SECONDS_PER_DAY
	Clock.set_fake_calendar(instant, -480)
	assert_eq(Clock.today(), "2026-12-19")
	_complete()
	Clock.set_fake_calendar(instant, 60)
	assert_eq(Clock.today(), "2026-12-20")
	_complete()
	Clock.set_fake_calendar(instant, -480)
	assert_false(DailyChallenge.request("qb"))
	assert_true(DailyChallenge.get_state("qb")["clock_earlier"])
	assert_eq(DailyChallenge.get_state("qb")["days"], 2)
	assert_eq(Economy.get_balance(), 40)


func test_restart_and_v1_migration_preserve_the_claim_and_unknown_fields() -> void:
	_streak(3, "2026-12-19", 1)
	_complete()
	var snapshot: Dictionary = DailyChallenge.to_dict()
	snapshot["daily"]["future"] = {"keep": true}
	snapshot["daily"]["prepared"]["future"] = {"keep": true}
	snapshot["streak"]["future"] = ["keep"]
	DailyChallenge.from_dict(snapshot)
	assert_false(DailyChallenge.get_state("wizard")["available"])
	assert_eq(DailyChallenge.to_dict()["daily"]["future"], {"keep": true})
	assert_eq(DailyChallenge.to_dict()["streak"]["future"], ["keep"])
	_date("2026-12-21")
	DailyChallenge.prepare("wizard")
	assert_eq(DailyChallenge.to_dict()["daily"]["prepared"]["future"], {"keep": true})
	_date("2026-12-20")
	_streak(4, "2026-12-20", 1)
	assert_false(DailyChallenge.get_state("qb")["available"])


func test_abandoning_preserves_the_prepared_words_and_does_not_claim() -> void:
	var first: Dictionary = DailyChallenge.prepare("qb")
	for word: Dictionary in first["words"]:
		WordBank.record_result(word["id"], true)
	DailyChallenge.cancel_active()
	var second: Dictionary = DailyChallenge.prepare("qb")
	assert_eq(first["words"], second["words"])
	assert_true(DailyChallenge.get_state("qb")["available"])
	assert_eq(DailyChallenge.get_state("qb")["days"], 0)


func test_fresh_wizard_respects_two_new_words_and_kid_safety() -> void:
	var definition: Dictionary = DailyChallenge.prepare("wizard")
	assert_eq(definition["words"].size(), 2)
	for word: Dictionary in definition["words"]:
		assert_true(word["kid_safe"])


func test_due_reviews_are_selected_before_familiar_or_new_words() -> void:
	var tier: Dictionary = Difficulty.get_tier("qb.group_1.1")
	var eligible: Array[Dictionary] = WordBank.pick_daily(tier, "qb", 3, 10)
	var progress: Dictionary = {}
	for word: Dictionary in eligible.slice(0, 2):
		progress[word["id"]] = {"box": 1, "last_seen_session": 1, "seen": 1, "correct": 0}
	WordBank.restore_progress({"session_count": 2, "words": progress})
	var chosen: Array[Dictionary] = WordBank.pick_daily(tier, "qb", 3, 23)
	assert_eq(chosen.size(), 3)
	assert_true(WordBank.is_due(chosen[0]["id"]))
	assert_true(WordBank.is_due(chosen[1]["id"]))
	assert_ne(chosen[0]["id"], chosen[1]["id"])


func test_reading_and_requesting_from_menu_never_start_a_session() -> void:
	var count: int = WordBank.get_progress()["session_count"]
	Game.get_daily_state("wizard")
	assert_true(Game.request_daily("wizard"))
	assert_eq(WordBank.get_progress()["session_count"], count)
	assert_signal_not_emitted(EventBus, "session_started")


func test_engine_completes_daily_with_bonus_but_no_progression_stars() -> void:
	assert_true(Game.request_daily("wizard"))
	Game.start_session("wizard")
	assert_true(Game.start_daily("wizard"))
	var count: int = ChallengeManager.get_challenge()["level_size"]
	assert_eq(count, 2)
	for _index: int in range(count):
		Game.skip_study()
		for letter: String in str(ChallengeManager.get_challenge()["word"]):
			Game.submit_typed_letter(letter)
		Game.next_challenge()
	assert_eq(Economy.get_balance(), 75)
	assert_eq(Economy.get_total_stars("wizard"), 0)
	assert_eq(Economy.to_dict()["levels"], {})
	assert_signal_emitted_with_parameters(
		EventBus, "level_completed", ["wizard.daily.2026-12-20", 3, 75, true]
	)
	assert_false(Store.is_unlocked("wizard.pet.baby_dragon"))
	Game.next_challenge()
	assert_eq(Economy.get_balance(), 75)


func test_date_controls_reject_invalid_dates_and_active_play() -> void:
	for date: String in ["2026-02-29", "2026-13-01", "2026-12-32", "hello", "2026-1-1"]:
		assert_false(Game.set_debug_date(date))
	assert_true(Game.set_debug_date("2028-02-29"))
	Game.start_session("qb")
	Game.start_level("qb.group_1.1")
	assert_false(Game.set_debug_date("2028-03-01"))
	Game.skip_study()
	assert_false(Game.set_debug_date(""))
	assert_eq(Clock.now(), 100.0)


func test_finishing_with_misses_still_completes_the_daily() -> void:
	Game.request_daily("wizard")
	Game.start_session("wizard")
	Game.start_daily("wizard")
	var count: int = ChallengeManager.get_challenge()["level_size"]
	for _index: int in range(count):
		Game.skip_study()
		Game.give_up()
		Game.next_challenge()
	assert_eq(Economy.get_balance(), 20)
	assert_eq(DailyChallenge.get_state("qb")["days"], 1)
	assert_signal_emitted_with_parameters(
		EventBus, "level_completed", ["wizard.daily.2026-12-20", 1, 20, false]
	)


func test_saved_daily_with_duplicates_or_too_many_new_wizard_words_is_rebuilt() -> void:
	var first: Dictionary = DailyChallenge.prepare("qb")
	var ids: Array[String] = []
	for word: Dictionary in first["words"]:
		ids.append(word["id"])
	(
		DailyChallenge
		. from_dict(
			{
				"daily":
				{
					"prepared":
					{
						"date": "2026-12-20",
						"mode": "wizard",
						"word_ids": ids,
					}
				}
			}
		)
	)
	assert_eq(DailyChallenge.prepare("wizard")["words"].size(), 2)
	(
		DailyChallenge
		. from_dict(
			{
				"daily":
				{
					"prepared":
					{
						"date": "2026-12-20",
						"mode": "qb",
						"word_ids": [ids[0], ids[0]],
					}
				}
			}
		)
	)
	var rebuilt: Array = DailyChallenge.prepare("qb")["words"]
	assert_eq(rebuilt.size(), 3)
	assert_ne(rebuilt[0]["id"], rebuilt[1]["id"])


func test_daily_cannot_replace_an_active_normal_challenge() -> void:
	Game.start_session("qb")
	Game.start_level("qb.group_1.1")
	var original: Dictionary = ChallengeManager.get_challenge().duplicate(true)
	Game.request_daily("qb")
	assert_false(Game.start_daily("qb"))
	assert_eq(ChallengeManager.get_challenge(), original)
	assert_false(DailyChallenge.get_state("qb")["active"])


func test_starting_a_normal_level_after_a_daily_miss_abandons_the_daily() -> void:
	Game.request_daily("qb")
	Game.start_session("qb")
	Game.start_daily("qb")
	Game.skip_study()
	Game.give_up()
	Game.start_level("qb.group_1.1")
	assert_false(DailyChallenge.get_state("qb")["active"])
	assert_true(DailyChallenge.get_state("qb")["available"])
	assert_eq(DailyChallenge.get_state("qb")["days"], 0)
	assert_eq(Economy.get_balance(), 0)
	assert_eq(ChallengeManager.get_debug_state()["level_id"], "qb.group_1.1")
