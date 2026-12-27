extends GutTest
## Drive the real progression rules with a fake clock and a socket-free tracker.

const Manager = preload("res://engine/challenge_manager.gd")
const FakeTracker = preload("res://tests/helpers/fake_tracker.gd")

var _cm: Node
var _tracker: Node


func before_each() -> void:
	Economy.from_dict({})
	Store.from_dict({})
	Clock.set_fake_time(100.0)
	WordBank.reset_progress()
	WordBank.set_seed(53)
	Difficulty.set_seed(53)
	_tracker = autofree(FakeTracker.new())
	_cm = autofree(Manager.new(_tracker))
	watch_signals(EventBus)


func after_each() -> void:
	Clock.clear_fake_time()


func _prime() -> void:
	for pack: Dictionary in Config.get_word_packs():
		for entry: Dictionary in pack["words"]:
			WordBank.introduce(entry["id"])


func _start(level: String) -> void:
	_cm.start_session(level.get_slice(".", 0))
	_cm.start_level(level)
	_cm.skip_study()


func _wait(seconds: float) -> void:
	Clock.advance(seconds)
	_cm.tick()


func _finish_word() -> void:
	var challenge: Dictionary = _cm.get_challenge()
	for letter: String in str(challenge["word"]):
		if challenge["direction"] == "sign_it":
			_cm.on_signed_letter(letter)
		else:
			_cm.submit_typed_letter(letter)


func test_fresh_sessions_limit_intro_words_and_reuse_learning_next_level() -> void:
	_start("qb.group_1.1")
	assert_eq(_cm.get_challenge()["level_size"], 3)
	for _i: int in range(3):
		_cm.skip_study()
		_finish_word()
		_cm.next_challenge()
	assert_signal_emitted_with_parameters(
		EventBus, "level_completed", ["qb.group_1.1", 3, 70, true]
	)
	_cm.start_level("qb.group_1.2")
	assert_eq(_cm.get_challenge()["level_size"], 4)
	WordBank.reset_progress()
	_start("wizard.group_1.1")
	assert_eq(_cm.get_challenge()["level_size"], 2)


func test_rewards_pay_once_per_result_and_session_changes_keep_the_wallet() -> void:
	_start("qb.group_1.1")
	_cm.give_up()
	assert_eq(Economy.get_balance(), 0)
	_cm.retry()
	for _i: int in range(3):
		_cm.skip_study()
		_finish_word()
		assert_eq(get_signal_parameters(EventBus, "challenge_succeeded")[1]["coins"], 15)
		_finish_word()
		_cm.next_challenge()
	assert_eq(Economy.get_balance(), 70)
	_cm.next_challenge()
	_cm.retry()
	assert_eq(Economy.get_balance(), 70)
	assert_eq(Economy.get_total_stars("qb"), 3)
	_cm.end_session("quit")
	_cm.start_session("wizard")
	assert_eq(Game.get_coin_balance(), 70)
	assert_eq(Game.get_store_state("wizard")["balance"], 70)


func test_adjustment_affects_next_attempt_and_resets_at_group_boundary() -> void:
	_prime()
	_start("qb.group_1.1")
	_cm.give_up()
	_cm.retry()
	_cm.skip_study()
	_cm.give_up()
	assert_eq(_cm.get_challenge()["live_seconds"], 12.0, "The completed clock is unchanged")
	_cm.retry()
	assert_almost_eq(_cm.get_challenge()["live_seconds"], 13.8, 0.0001)
	_cm.skip_study()
	_finish_word()
	_cm.start_level("qb.group_1.2")
	assert_almost_eq(_cm.get_challenge()["live_seconds"], 11.5, 0.0001)
	_cm.skip_study()
	_cm.give_up()
	_cm.start_level("qb.group_2.1")
	assert_eq(_cm.get_challenge()["live_seconds"], 10.0)


func test_retry_replaces_the_slot_grade_instead_of_adding_star_results() -> void:
	_prime()
	_start("qb.group_1.1")
	for _i: int in range(5):
		_cm.give_up()
		_cm.retry()
		_cm.skip_study()
	_finish_word()
	_cm.next_challenge()
	for _i: int in range(3):
		_cm.skip_study()
		_finish_word()
		_cm.next_challenge()
	assert_signal_emitted_with_parameters(
		EventBus, "level_completed", ["qb.group_1.1", 3, 85, true]
	)
	assert_signal_emit_count(EventBus, "level_completed", 1)
	_cm.next_challenge()
	assert_signal_emit_count(EventBus, "level_completed", 1)


func test_declined_failures_lower_stars_against_actual_level_size() -> void:
	_prime()
	_start("qb.group_1.1")
	_cm.give_up()
	_cm.next_challenge()
	for _i: int in range(3):
		_cm.skip_study()
		_finish_word()
		_cm.next_challenge()
	assert_signal_emitted_with_parameters(
		EventBus, "level_completed", ["qb.group_1.1", 2, 45, false]
	)


func test_fade_deadline_freezes_on_pause_and_emits_hidden_once() -> void:
	_start("qb.group_3.3")
	assert_eq(_cm.get_challenge()["bubble_style"], "fade")
	_wait(2.0)
	assert_signal_not_emitted(EventBus, "bubble_style_changed")
	_cm.set_paused(true)
	_wait(100.0)
	assert_signal_not_emitted(EventBus, "bubble_style_changed")
	_cm.set_paused(false)
	_wait(0.5)
	assert_signal_emitted_with_parameters(
		EventBus, "bubble_style_changed", [_cm.get_challenge()["id"], "hidden"]
	)
	_wait(1.0)
	assert_signal_emit_count(EventBus, "bubble_style_changed", 1)
	assert_eq(_cm.get_state(), "live", "Recall continues after the bubble disappears")


func test_flash_hides_at_its_configured_deadline_but_wizard_stays() -> void:
	_start("qb.group_4.2")
	_wait(0.79)
	assert_signal_not_emitted(EventBus, "bubble_style_changed")
	_wait(0.02)
	assert_signal_emit_count(EventBus, "bubble_style_changed", 1)
	_start("wizard.group_4.2")
	assert_eq(_cm.get_challenge()["bubble_style"], "stay")
	assert_eq(_cm.get_challenge()["bubble_seconds"], 0.0)
	_wait(10.0)
	assert_signal_emit_count(EventBus, "bubble_style_changed", 1)


func test_audible_changes_once_resets_prefix_and_keeps_remaining_time() -> void:
	_prime()
	_tracker.status = "connected"
	_start("qb.group_4.3")
	# Exercise tracker re-arming independent of the mixed-direction draw.
	_cm.get_challenge()["direction"] = "sign_it"
	var original: String = _cm.get_challenge()["word"]
	_cm.on_signed_letter(original[0])
	_cm.set_paused(true)
	_wait(100.0)
	assert_signal_not_emitted(EventBus, "word_changed")
	_cm.set_paused(false)
	_wait(4.5)
	var changed: String = _cm.get_challenge()["word"]
	assert_ne(changed, original)
	assert_signal_emit_count(EventBus, "word_changed", 1)
	assert_signal_emitted_with_parameters(
		EventBus, "timer_ticked", [_cm.get_challenge()["id"], 0.5]
	)
	assert_eq(_tracker.sent.back()["letters"], changed)
	_cm.on_signed_letter(changed[0])
	assert_signal_emitted_with_parameters(
		EventBus, "letter_accepted", [_cm.get_challenge()["id"], changed[0], 0], 1
	)
	_wait(0.81)
	assert_eq(get_signal_parameters(EventBus, "bubble_style_changed")[1], "hidden")
	_cm.give_up()
	_cm.retry()
	_cm.skip_study()
	_wait(4.5)
	assert_eq(_cm.get_challenge()["word"], changed)
	assert_signal_emit_count(EventBus, "word_changed", 1)


func test_audible_fires_before_input_even_without_a_frame_tick() -> void:
	_prime()
	_start("qb.group_4.3")
	Clock.advance(4.5)
	_cm.submit_typed_letter("Q")
	assert_signal_emit_count(EventBus, "word_changed", 1)
	assert_eq(_cm.get_state(), "live")


func test_audible_skips_when_no_familiar_alternate_fits() -> void:
	_start("qb.group_4.3")
	var original: String = _cm.get_challenge()["word"]
	_wait(4.5)
	assert_eq(_cm.get_challenge()["word"], original)
	assert_signal_not_emitted(EventBus, "word_changed")
	assert_eq(WordBank.get_progress()["words"].size(), 1, "No new word slipped past the cap")


func test_timeout_wins_over_an_unprocessed_audible() -> void:
	_prime()
	_start("qb.group_4.3")
	_wait(9.0)
	assert_eq(_cm.get_state(), "retry_offered")
	assert_signal_not_emitted(EventBus, "word_changed")


func test_review_flag_matches_the_selected_words_due_state() -> void:
	_prime()
	_cm.start_session("qb")
	_cm.start_level("qb.group_1.1")
	assert_true(_cm.get_challenge()["is_review"])
	assert_true(WordBank.is_due(_cm.get_challenge()["word_id"]))


func test_full_seasons_complete_in_both_modes_with_unique_targets() -> void:
	for mode: String in ["qb", "wizard"]:
		WordBank.reset_progress()
		_cm.start_session(mode)
		for level_id: String in Difficulty.get_level_ids(mode):
			_cm.start_level(level_id)
			var targets: PackedStringArray = []
			var count: int = int(_cm.get_challenge()["level_size"])
			for _i: int in range(count):
				_cm.skip_study()
				var challenge: Dictionary = _cm.get_challenge()
				assert_false(targets.has(challenge["word_id"]), level_id)
				targets.append(challenge["word_id"])
				if challenge["twist"] == "audible":
					_wait(float(challenge["live_seconds"]) * 0.5)
					if challenge["word_id"] != targets[-1]:
						assert_false(targets.has(challenge["word_id"]), "Audible repeated a target")
						targets.append(challenge["word_id"])
				_finish_word()
				assert_eq(_cm.get_state(), "reward", level_id)
				_cm.next_challenge()
			assert_eq(_cm.get_state(), "level_done", level_id)
	assert_signal_emit_count(EventBus, "level_completed", 32)
