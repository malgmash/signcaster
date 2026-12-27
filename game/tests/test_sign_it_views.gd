extends GutTest
## Mount the real skins and check visible state during input, fallback and session cleanup.

const QbScene: PackedScene = preload("res://skins/qb/qb_main.tscn")
const DebugScene: PackedScene = preload("res://skins/debug/debug_main.tscn")
const BubbleScene: PackedScene = preload("res://ui/memory_bubble.tscn")
const FakeTracker = preload("res://tests/helpers/fake_tracker.gd")

var _tracker: Node
var _view: Control
var _original_tracker: Node


func before_each() -> void:
	Clock.set_fake_time(100.0)
	WordBank.set_seed(7)
	_tracker = FakeTracker.new()
	_tracker.status = "connected"
	_original_tracker = ChallengeManager._tracker_client
	ChallengeManager._tracker_client = _tracker
	ChallengeManager.set_process(false)
	TrackerClient.set_process(false)
	watch_signals(EventBus)


func after_each() -> void:
	Game.end_session("quit")
	if is_instance_valid(_view):
		_view.free()
	# Widgets queue old cards and slots for deletion; let the frame flush those nodes.
	await get_tree().process_frame
	await get_tree().process_frame
	ChallengeManager._tracker_client = _original_tracker
	_tracker.free()
	ChallengeManager.set_process(true)
	TrackerClient.set_process(true)
	Clock.clear_fake_time()


func _mount(scene: PackedScene) -> void:
	_view = scene.instantiate()
	add_child(_view)


func _sign_play() -> void:
	Game.skip_study()
	Game.give_up()
	Game.next_challenge()
	Game.skip_study()


func test_qb_fallback_changes_bubble_and_keeps_slots_and_timer() -> void:
	_mount(QbScene)
	_sign_play()
	var challenge: Dictionary = ChallengeManager.get_challenge()
	var word: String = challenge["word"]
	var bubble: Control = _view.get_node("%MemoryBubble")
	assert_true(bubble.get_node("Content/Word").visible)
	assert_eq(bubble.get_node("Content/Word").text, word)
	assert_string_contains(_view.get_node("%DirectionLabel").text, "SIGN IT")
	ChallengeManager.on_signed_letter(word[0])
	Clock.advance(3.0)
	_tracker.status = "disconnected"
	ChallengeManager.tick()
	assert_false(bubble.get_node("Content/Word").visible)
	assert_true(bubble.get_node("Content/Signs").visible)
	assert_eq(_view.get_node("%LetterSlots").get_child(0).text, word[0])
	assert_eq(_view.get_node("%PocketTimer").value, 0.75)
	assert_true(_view.get_node("%FallbackBanner").visible)
	assert_string_contains(_view.get_node("%DirectionLabel").text, "READ IT")
	for letter: String in word.substr(1):
		Game.submit_typed_letter(letter)
	assert_eq(ChallengeManager.get_state(), "reward")
	assert_string_contains(_view.get_node("%AcceptedLetters").text, word)


func test_qb_fallback_while_paused_keeps_the_bubble_hidden() -> void:
	_mount(QbScene)
	_sign_play()
	Game.set_paused(true)
	_tracker.status = "disconnected"
	ChallengeManager.tick()
	assert_false(_view.get_node("%MemoryBubble").visible)
	assert_true(_view.get_node("%PauseOverlay").visible)
	Game.set_paused(false)
	assert_true(_view.get_node("%MemoryBubble").visible)


func test_debug_skin_shows_word_for_signing_and_cards_after_fallback() -> void:
	_mount(DebugScene)
	Game.start_session("qb")
	Game.start_level("qb.group_1.1")
	_sign_play()
	var word: String = ChallengeManager.get_challenge()["word"]
	assert_eq(_view.get_node("%WordLabel").text, word)
	assert_false(_view.get_node("%Cards").visible)
	ChallengeManager.on_signed_letter(word[0])
	_tracker.status = "disconnected"
	ChallengeManager.tick()
	assert_eq(_view.get_node("%WordLabel").text, "?".repeat(word.length()))
	assert_true(_view.get_node("%Cards").visible)
	assert_true(_view.get_node("%FallbackBanner").visible)
	assert_string_starts_with(_view.get_node("%TypedLabel").text, word[0])


func test_fallback_replaces_bubble_contents_without_resetting_fade() -> void:
	_mount(BubbleScene)
	_view.show_word("CAT")
	_view.set_style("fade")
	_view.modulate.a = 0.4
	var fade: Tween = _view._tween
	_view.replace_with_signs("CAT")
	assert_almost_eq(_view.modulate.a, 0.4, 0.00001)
	assert_same(_view._tween, fade)


func test_game_end_session_clears_a_live_challenge_without_awarding_a_result() -> void:
	_mount(QbScene)
	_sign_play()
	clear_signal_watcher()
	watch_signals(EventBus)
	Game.end_session("quit")
	assert_eq(ChallengeManager.get_state(), "idle")
	assert_eq(_tracker.sent.back(), {"type": "idle"})
	assert_signal_emitted_with_parameters(EventBus, "session_ended", ["quit"])
	assert_signal_not_emitted(EventBus, "challenge_failed")
	assert_signal_not_emitted(EventBus, "challenge_succeeded")
