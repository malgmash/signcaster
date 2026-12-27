# gdlint: disable=max-public-methods
extends GutTest
## M6 input, tracker activity and fallback, with a fake clock and no sockets or camera.

const ChallengeManagerScript = preload("res://engine/challenge_manager.gd")
const FakeTracker = preload("res://tests/helpers/fake_tracker.gd")
const LEVEL: String = "qb.group_2.3"

var _cm: Node
var _tracker: Node


func before_each() -> void:
	Economy.from_dict({})
	Store.from_dict({})
	WordBank.reset_progress()
	for pack: Dictionary in Config.get_word_packs():
		for entry: Dictionary in pack["words"]:
			WordBank.introduce(entry["id"])
	Clock.set_fake_time(100.0)
	WordBank.set_seed(7)
	_tracker = autofree(FakeTracker.new())
	_cm = autofree(ChallengeManagerScript.new(_tracker))
	watch_signals(EventBus)


func after_each() -> void:
	Clock.clear_fake_time()


func _sign_study() -> void:
	_tracker.status = "connected"
	_cm.start_session("qb")
	_cm.start_level(LEVEL)
	# Isolate tracker timing checks from tier balancing.
	_cm.get_challenge()["live_seconds"] = 12.0
	clear_signal_watcher()
	watch_signals(EventBus)


func _sign_live() -> void:
	_sign_study()
	_cm.skip_study()


func _word() -> String:
	return _cm.get_challenge()["word"]


func _id() -> String:
	return _cm.get_challenge()["id"]


func _sign(text: String) -> void:
	for letter: String in text:
		_cm.on_signed_letter(letter)


func _type(text: String) -> void:
	for letter: String in text:
		_cm.submit_typed_letter(letter)


func _wait(seconds: float) -> void:
	Clock.advance(seconds)
	_cm.tick()


func test_sign_tier_stays_signing_and_retry_keeps_the_slot() -> void:
	_tracker.status = "connected"
	_cm.start_session("qb")
	_cm.start_level(LEVEL)
	for direction: String in ["sign_it", "sign_it", "sign_it", "sign_it"]:
		assert_eq(_cm.get_challenge()["direction"], direction)
		_cm.skip_study()
		_cm.give_up()
		_cm.retry()
		assert_eq(_cm.get_challenge()["direction"], direction)
		_cm.skip_study()
		_cm.give_up()
		_cm.next_challenge()
	assert_eq(_cm.get_state(), "level_done")


func test_signing_only_accepts_the_next_letter_and_succeeds() -> void:
	_sign_live()
	_cm.on_signed_letter("Q" if _word()[0] != "Q" else "Z")
	_cm.on_signed_letter("")
	_cm.on_signed_letter(_word())
	assert_signal_not_emitted(EventBus, "letter_accepted")
	assert_signal_not_emitted(EventBus, "letter_rejected")
	_sign(_word())
	assert_signal_emit_count(EventBus, "letter_accepted", _word().length())
	assert_signal_emitted_with_parameters(EventBus, "letter_accepted", [_id(), _word()[0], 0], 0)
	assert_signal_emit_count(EventBus, "challenge_succeeded", 1)
	assert_eq(_cm.get_state(), "reward")
	assert_eq(_tracker.sent.back(), {"type": "idle"})
	_sign(_word())
	assert_signal_emit_count(EventBus, "challenge_succeeded", 1)


func test_typing_and_backspace_cannot_change_sign_it_progress() -> void:
	_sign_live()
	_type(_word())
	assert_signal_not_emitted(EventBus, "letter_accepted")
	_sign(_word()[0])
	_cm.delete_typed_letter()
	assert_signal_not_emitted(EventBus, "letter_removed")
	_sign(_word().substr(1))
	assert_signal_emitted(EventBus, "challenge_succeeded")


func test_study_ignores_signs_and_live_sends_expect() -> void:
	_sign_study()
	assert_eq(_tracker.sent.back(), {"type": "idle"})
	_sign(_word())
	assert_signal_not_emitted(EventBus, "letter_accepted")
	_cm.skip_study()
	assert_eq(_tracker.sent.back(), {"type": "expect", "challenge_id": _id(), "letters": _word()})


func test_signs_are_ignored_in_read_it() -> void:
	_tracker.status = "connected"
	_cm.start_session("qb")
	_cm.start_level("qb.group_1.1")
	_cm.skip_study()
	assert_eq(_tracker.sent.back(), {"type": "idle"})
	_sign(_word())
	assert_signal_not_emitted(EventBus, "letter_accepted")
	_type(_word())
	assert_signal_emitted(EventBus, "challenge_succeeded")


func test_pause_idles_and_resume_rearms_without_losing_progress() -> void:
	_sign_live()
	_sign(_word()[0])
	_wait(3.0)
	_cm.set_paused(true)
	assert_eq(_tracker.sent.back(), {"type": "idle"})
	_wait(100.0)
	_sign(_word().substr(1))
	assert_signal_emit_count(EventBus, "letter_accepted", 1)
	_cm.set_paused(false)
	assert_eq(_tracker.sent.back()["type"], "expect")
	_wait(3.0)
	_sign(_word().substr(1))
	var result: Dictionary = get_signal_parameters(EventBus, "challenge_succeeded")[1]
	assert_eq(result["remaining_ratio"], 0.5)


func test_signed_letter_at_exact_deadline_fails_and_idles() -> void:
	_sign_live()
	Clock.advance(float(_cm.get_challenge()["live_seconds"]))
	_sign(_word())
	assert_signal_not_emitted(EventBus, "challenge_succeeded")
	assert_signal_emitted_with_parameters(
		EventBus, "challenge_failed", [_id(), "timeout", 0, _word().length()]
	)
	assert_eq(_tracker.sent.back(), {"type": "idle"})


func test_give_up_retry_resets_input_and_sends_a_fresh_expect() -> void:
	_sign_live()
	var first_id: String = _id()
	var first_word: String = _word()
	_sign(_word()[0])
	_cm.give_up()
	assert_eq(_tracker.sent.back(), {"type": "idle"})
	_cm.retry()
	assert_eq(_id(), first_id)
	assert_eq(_word(), first_word)
	assert_eq(_tracker.sent.back(), {"type": "idle"})
	_cm.skip_study()
	assert_eq(_tracker.sent.back()["type"], "expect")
	_sign(_word())
	assert_signal_emitted(EventBus, "challenge_succeeded")


func test_live_fallback_keeps_clock_word_id_and_accepted_prefix() -> void:
	_sign_live()
	var word: String = _word()
	var challenge_id: String = _id()
	_sign(word[0])
	_wait(3.0)
	_tracker.status = "disconnected"
	_cm.tick()
	assert_eq(_word(), word)
	assert_eq(_id(), challenge_id)
	assert_eq(_cm.get_challenge()["direction"], "read_it")
	assert_signal_emit_count(EventBus, "challenge_created", 0)
	assert_signal_emitted_with_parameters(
		EventBus, "challenge_direction_changed", [challenge_id, "read_it"]
	)
	assert_signal_emitted_with_parameters(EventBus, "timer_ticked", [challenge_id, 0.75])
	assert_eq(_tracker.sent.back(), {"type": "idle"})
	_type(word.substr(1))
	assert_signal_emitted(EventBus, "challenge_succeeded")
	assert_signal_emit_count(EventBus, "letter_accepted", word.length())


func test_study_fallback_does_not_restart_study_clock() -> void:
	_sign_study()
	_wait(4.0)
	_tracker.status = "disconnected"
	_cm.tick()
	assert_eq(_cm.get_state(), "study")
	assert_eq(_cm.get_challenge()["direction"], "read_it")
	_wait(2.0)
	assert_eq(_cm.get_state(), "live")
	assert_eq(_tracker.sent.back(), {"type": "idle"})


func test_disconnect_just_before_snap_falls_back_without_a_tick() -> void:
	_sign_study()
	_tracker.status = "disconnected"
	_cm.skip_study()
	assert_eq(_cm.get_challenge()["direction"], "read_it")
	assert_eq(_tracker.sent.back(), {"type": "idle"})


func test_paused_fallback_preserves_pause_time_and_letters() -> void:
	_sign_live()
	_sign(_word()[0])
	_wait(3.0)
	_cm.set_paused(true)
	_tracker.status = "disconnected"
	_wait(100.0)
	assert_eq(_cm.get_challenge()["direction"], "read_it")
	assert_true(_cm.is_paused())
	_type(_word().substr(1))
	assert_signal_emit_count(EventBus, "letter_accepted", 1)
	_cm.set_paused(false)
	_wait(3.0)
	_type(_word().substr(1))
	var result: Dictionary = get_signal_parameters(EventBus, "challenge_succeeded")[1]
	assert_eq(result["remaining_ratio"], 0.5)


func test_no_hand_is_connected_and_never_triggers_fallback() -> void:
	_sign_live()
	_tracker.status = "no_hand"
	_cm.tick()
	assert_eq(_cm.get_challenge()["direction"], "sign_it")
	assert_signal_not_emitted(EventBus, "sign_it_unavailable")


func test_reconnect_enables_future_slots_without_changing_the_current_one() -> void:
	_sign_live()
	_tracker.status = "disconnected"
	_cm.tick()
	_tracker.status = "connected"
	_cm.tick()
	assert_eq(_cm.get_challenge()["direction"], "read_it")
	assert_eq(_tracker.sent.back(), {"type": "idle"})
	_sign(_word())
	assert_signal_not_emitted(EventBus, "letter_accepted")
	_type(_word())
	_cm.next_challenge()
	assert_eq(_cm.get_challenge()["direction"], "sign_it")


func test_unavailable_notice_is_once_per_session() -> void:
	for _session: int in range(2):
		_cm.start_session("qb")
		_cm.start_level(LEVEL)
		for _play: int in range(4):
			assert_eq(_cm.get_challenge()["direction"], "read_it")
			_cm.skip_study()
			_cm.give_up()
			_cm.next_challenge()
		assert_signal_emit_count(EventBus, "sign_it_unavailable", _session + 1)


func test_each_live_fallback_is_announced_even_after_the_session_notice() -> void:
	_sign_live()
	_tracker.status = "disconnected"
	_cm.tick()
	_type(_word())
	_tracker.status = "connected"
	_cm.next_challenge()
	_cm.skip_study()
	_cm.give_up()
	_cm.next_challenge()
	_cm.skip_study()
	_tracker.status = "disconnected"
	_cm.tick()
	assert_signal_emit_count(EventBus, "sign_it_unavailable", 1)
	assert_signal_emit_count(EventBus, "challenge_direction_changed", 2)


func test_end_session_stops_input_timer_and_tracker_without_grading() -> void:
	_sign_live()
	var word: String = _word()
	_cm.set_paused(true)
	_cm.end_session("quit")
	assert_eq(_cm.get_state(), "idle")
	assert_eq(_cm.get_challenge(), {})
	assert_false(_cm.is_paused())
	assert_eq(_tracker.sent.back(), {"type": "idle"})
	_sign(word)
	_wait(100.0)
	assert_signal_not_emitted(EventBus, "challenge_succeeded")
	assert_signal_not_emitted(EventBus, "challenge_failed")
	assert_signal_emitted_with_parameters(EventBus, "session_ended", ["quit"])
	_cm.end_session("exit")
	assert_signal_emit_count(EventBus, "session_ended", 1)
	_cm.start_session("qb")
	_cm.start_level("qb.group_1.1")
	assert_eq(_cm.get_challenge()["direction"], "read_it")


func test_a_delivered_repeat_is_accepted_as_a_separate_letter() -> void:
	_sign_live()
	_cm.get_challenge()["word"] = "MOON"
	_sign("MOON")
	assert_signal_emit_count(EventBus, "letter_accepted", 4)
	assert_signal_emitted(EventBus, "challenge_succeeded")
