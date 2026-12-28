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
	Economy.from_dict({})
	Store.from_dict({})
	WordBank.reset_progress()
	for pack: Dictionary in Config.get_word_packs():
		for entry: Dictionary in pack["words"]:
			WordBank.introduce(entry["id"])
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
	Game.start_level("qb.group_2.3")
	ChallengeManager.get_challenge()["live_seconds"] = 12.0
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
	_view.set_style("fade", 2.5)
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


func test_qb_boss_intro_hud_and_stars_follow_the_selected_level() -> void:
	_mount(QbScene)
	Game.skip_study()
	Game.give_up()
	Game.start_level("qb.group_2.4")
	assert_eq(_view.get_node("%HuddleView/PlayCard/Rows/Header").text, "Two-minute drill!")
	assert_string_contains(_view.get_node("%Hud/DriveLabel").text, "DRIVE 4")
	assert_string_contains(_view.get_node("%Hud/DriveLabel").text, "PLAY 1 OF 6")
	for _i: int in range(6):
		Game.skip_study()
		Game.give_up()
		Game.next_challenge()
	assert_string_contains(_view.get_node("%OutcomeView").get_node("%Detail").text, "1 / 3 stars")
	_view._on_next_drive_pressed()
	assert_eq(Game.get_debug_state()["level_id"], "qb.group_3.1")
	assert_eq(_view.get_node("%HuddleView/PlayCard/Rows/Header").text, "HUDDLE")


func test_qb_audible_replaces_slots_shouts_and_hides_on_the_engine_deadline() -> void:
	_mount(QbScene)
	Game.skip_study()
	Game.give_up()
	Game.start_level("qb.group_4.3")
	Game.skip_study()
	var original: String = ChallengeManager.get_challenge()["word"]
	if ChallengeManager.get_challenge()["direction"] == "sign_it":
		ChallengeManager.on_signed_letter(original[0])
	else:
		Game.submit_typed_letter(original[0])
	Clock.advance(4.5)
	ChallengeManager.tick()
	var changed: String = ChallengeManager.get_challenge()["word"]
	var field: Node2D = _view.get_node("%Field")
	assert_ne(changed, original)
	assert_string_contains(field._shout.text, changed)
	assert_true(field._point.visible)
	for slot: Label in _view.get_node("%LetterSlots").get_children():
		assert_eq(slot.text, "")
	assert_eq(_view.get_node("%PocketTimer").value, 0.5)
	Game.set_paused(true)
	assert_false(field._shout.visible)
	Clock.advance(50.0)
	ChallengeManager.tick()
	Game.set_paused(false)
	assert_true(field._shout.visible)
	Clock.advance(0.81)
	ChallengeManager.tick()
	assert_false(field._shout.visible)
	assert_false(_view.get_node("%MemoryBubble").visible)


func test_debug_f10_overlay_and_level_picker_cover_all_sixteen_levels() -> void:
	_mount(DebugScene)
	assert_eq(_view.get_node("%LevelPicker").max_value, 16.0)
	Game.start_session("qb")
	Game.start_level("qb.group_4.2")
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_F10
	key.pressed = true
	_view._unhandled_input(key)
	assert_true(_view.get_node("%ProgressionPanel").visible)
	var text: String = _view.get_node("%ProgressionText").text
	assert_string_contains(text, "Tier: t14")
	assert_string_contains(text, "Live timer: 9.00 s")
	assert_string_contains(text, "Next timer factor: 1.00")
	assert_string_contains(text, "starter.blue: 1")
	_view._unhandled_input(key)
	assert_false(_view.get_node("%ProgressionPanel").visible)


func test_debug_fallback_does_not_reveal_a_flash_that_already_expired() -> void:
	_mount(DebugScene)
	Game.start_session("qb")
	Game.start_level("qb.group_4.2")
	ChallengeManager.get_challenge()["direction"] = "sign_it"
	Game.skip_study()
	Clock.advance(0.81)
	ChallengeManager.tick()
	_tracker.status = "disconnected"
	ChallengeManager.tick()
	assert_false(_view.get_node("%Cards").visible)
	assert_false(_view.get_node("%WordLabel").visible)


func test_qb_navigates_the_whole_season_through_next_drive() -> void:
	_mount(QbScene)
	var levels: PackedStringArray = Game.get_level_ids("qb")
	for i: int in range(levels.size()):
		assert_eq(Game.get_debug_state()["level_id"], levels[i])
		var size: int = ChallengeManager.get_challenge()["level_size"]
		for _play: int in range(size):
			Game.skip_study()
			Game.give_up()
			Game.next_challenge()
		if i < levels.size() - 1:
			_view._on_next_drive_pressed()
	assert_eq(ChallengeManager.get_state(), "level_done")
	assert_false(_view.get_node("%OutcomeView").get_node("%NextDriveButton").visible)


func test_qb_timer_rush_and_pause_follow_engine_time() -> void:
	_mount(QbScene)
	Game.skip_study()
	var seconds: float = ChallengeManager.get_challenge()["live_seconds"]
	Clock.advance(seconds / 4.0)
	ChallengeManager.tick()
	assert_eq(_view.get_node("%SecondsLabel").text, "%.1f s" % (seconds * 0.75))
	assert_almost_eq(_view.get_node("%Field")._rush, 0.25, 0.001)
	Game.set_paused(true)
	Clock.advance(50.0)
	ChallengeManager.tick()
	assert_almost_eq(_view.get_node("%Field")._rush, 0.25, 0.001)
	Game.set_paused(false)
	Clock.advance(seconds / 4.0)
	ChallengeManager.tick()
	assert_almost_eq(_view.get_node("%Field")._rush, 0.5, 0.001)
	assert_eq(_view.get_node("%PocketTimer").value, 0.5)


func test_qb_markers_replace_failed_retry_and_use_actual_boss_size() -> void:
	_mount(QbScene)
	Game.skip_study()
	Game.give_up()
	Game.start_level("qb.group_2.4")
	var dots: HBoxContainer = _view.get_node("%Hud/Dots")
	assert_eq(dots.get_child_count(), 6)
	Game.skip_study()
	Game.give_up()
	assert_eq(dots.get_child(0).text, char(10007))
	Game.set_paused(true)
	var retry: InputEventKey = InputEventKey.new()
	retry.keycode = KEY_R
	retry.unicode = 82
	_view._handle_key(retry)
	assert_eq(dots.get_child(0).text, char(10007), "Pause must block retry navigation")
	Game.set_paused(false)
	Game.retry()
	assert_eq(dots.get_child_count(), 6)
	assert_eq(dots.get_child(0).text, "1")
	Game.skip_study()
	var challenge: Dictionary = ChallengeManager.get_challenge()
	for letter: String in challenge["word"]:
		if challenge["direction"] == "sign_it":
			ChallengeManager.on_signed_letter(letter)
		else:
			Game.submit_typed_letter(letter)
	assert_eq(dots.get_child(0).text, char(10003))
	assert_eq(dots.get_child_count(), 6)
	_view._auto_next()
	assert_eq(dots.get_child(0).text, char(10003))
	assert_eq(dots.get_child(1).text, "2")


func test_qb_long_word_fits_stage_and_read_it_never_labels_signs() -> void:
	_mount(QbScene)
	var huddle: Control = _view.get_node("%HuddleView")
	huddle.show_huddle("NOTEBOOK", 6.0)
	await get_tree().process_frame
	await get_tree().process_frame
	var signs: HBoxContainer = huddle.get_node("%Signs")
	assert_eq(signs.get_child_count(), 8)
	assert_lt(signs.get_child(7).get_rect().end.x, signs.size.x + 1.0)
	var bubble: Control = _view.get_node("%MemoryBubble")
	bubble.show_signs("NOTEBOOK")
	await get_tree().process_frame
	for card: Control in bubble.get_node("Content/Signs").get_children():
		assert_eq(card.get_node("Corner").text, "")
	assert_lte(bubble.size.x, 640.0)
	_view.size = Vector2(1280, 900)
	_view._resize_stage()
	assert_eq(_view.get_node("%Stage").position, Vector2(0, 90))
	_view.size = Vector2(960, 540)
	_view._resize_stage()
	assert_eq(_view.get_node("%Stage").scale, Vector2(0.75, 0.75))
