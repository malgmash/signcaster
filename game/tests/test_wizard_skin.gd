extends GutTest
## Mount the real Wizard skin against deterministic engine time and tracker state.

const WizardScene: PackedScene = preload("res://skins/wizard/wizard_main.tscn")
const FakeTracker = preload("res://tests/helpers/fake_tracker.gd")

var _view: Control
var _tracker: Node
var _original_tracker: Node


func before_each() -> void:
	Economy.from_dict({})
	Store.from_dict({})
	WordBank.reset_progress()
	WordBank.set_seed(53)
	Difficulty.set_seed(53)
	Clock.set_fake_time(100.0)
	_tracker = FakeTracker.new()
	_tracker.status = "disconnected"
	_original_tracker = ChallengeManager._tracker_client
	ChallengeManager._tracker_client = _tracker
	ChallengeManager.set_process(false)
	TrackerClient.set_process(false)
	_view = WizardScene.instantiate()
	add_child(_view)


func after_each() -> void:
	Game.end_session("quit")
	_view.free()
	await get_tree().process_frame
	await get_tree().process_frame
	ChallengeManager._tracker_client = _original_tracker
	_tracker.free()
	ChallengeManager.set_process(true)
	TrackerClient.set_process(true)
	Clock.clear_fake_time()


func _finish_wave() -> void:
	Game.skip_study()
	for letter: String in ChallengeManager.get_challenge()["word"]:
		Game.submit_typed_letter(letter)
	_view._auto_next()


func _finish_path() -> void:
	var count: int = int(ChallengeManager.get_challenge()["level_size"])
	for _wave: int in range(count):
		_finish_wave()


func _introduce_words() -> void:
	for pack: Dictionary in Config.get_word_packs():
		for entry: Dictionary in pack["words"]:
			WordBank.introduce(entry["id"])


func test_spellbook_is_untimed_and_first_path_has_two_unique_kid_safe_words() -> void:
	var challenge: Dictionary = ChallengeManager.get_challenge()
	assert_eq(challenge["level_size"], 2)
	assert_eq(challenge["study_seconds"], 0.0)
	assert_eq(challenge["bubble_style"], "stay")
	assert_almost_eq(challenge["live_seconds"], 19.2, 0.001)
	Clock.advance(600.0)
	ChallengeManager.tick()
	assert_eq(ChallengeManager.get_state(), "study")
	assert_true(_view.get_node("%Spellbook").visible)
	assert_false(_view.get_node("%TimerPanel").visible)
	var first: String = challenge["word_id"]
	_finish_wave()
	assert_ne(ChallengeManager.get_challenge()["word_id"], first)
	for pack: Dictionary in Config.get_word_packs():
		for entry: Dictionary in pack["words"]:
			if entry["id"] in [first, ChallengeManager.get_challenge()["word_id"]]:
				assert_true(entry["kid_safe"])
				assert_eq(str(entry["word"]).length(), 3)


func test_live_timer_moves_monster_and_pause_freezes_study_and_live_views() -> void:
	Game.set_paused(true)
	assert_false(_view.get_node("%Spellbook").get_node("%Book").visible)
	Game.set_paused(false)
	_view.get_node("%Spellbook").get_node("%ReadyButton").pressed.emit()
	assert_eq(ChallengeManager.get_state(), "live")
	var path: Node2D = _view.get_node("%Path")
	var bubble: Control = _view.get_node("%MemoryBubble")
	Clock.advance(4.8)
	ChallengeManager.tick()
	assert_almost_eq(path._approach, 0.25, 0.0001)
	assert_almost_eq(_view.get_node("%WaveTimer").value, 0.75, 0.0001)
	assert_true(bubble.visible)
	for card: Control in bubble.get_node("Content/Signs").get_children():
		assert_false(card.show_letter, "Read it never displays the answer captions")
	Game.set_paused(true)
	var position_before: Vector2 = path._monster.position
	Clock.advance(100.0)
	ChallengeManager.tick()
	path._process(4.0)
	assert_eq(path._monster.position, position_before)
	assert_false(bubble.visible)
	assert_true(_view.get_node("%PauseOverlay").visible)
	Game.set_paused(false)
	assert_true(bubble.visible)
	assert_true(path._backdrop.is_processing())


func test_retry_replaces_failed_slot_and_path_rewards_are_not_paid_twice() -> void:
	Game.skip_study()
	var word: String = ChallengeManager.get_challenge()["word"]
	for letter: String in word.left(word.length() - 1):
		Game.submit_typed_letter(letter)
	Game.give_up()
	var outcome: Control = _view.get_node("%OutcomeView")
	assert_eq(outcome.get_node("%NearMiss").text, "1 letter away!")
	assert_eq(Game.get_coin_balance(), 0)
	outcome.get_node("%RetryButton").pressed.emit()
	assert_eq(ChallengeManager.get_challenge()["word"], word)
	assert_eq(ChallengeManager.get_challenge()["index_in_level"], 0)
	_finish_path()
	assert_eq(ChallengeManager.get_state(), "level_done")
	assert_eq(outcome.get_node("%PathWords").get_child_count(), 2)
	assert_eq(Game.get_coin_balance(), 55)
	assert_eq(outcome.get_node("%EarnedCoins").get_amount(), 55)
	assert_eq(Game.get_store_state("wizard")["stars"], 3)
	assert_eq(Game.get_store_state("qb")["stars"], 0)
	_view._auto_next()
	assert_eq(Game.get_coin_balance(), 55)
	outcome.get_node("%RetryButton").pressed.emit()
	assert_eq(ChallengeManager.get_state(), "study")
	assert_eq(_view.get_node("%Hud/ComboLabel").text, "COMBO x1.0")


func test_boss_is_an_engine_level_with_six_waves() -> void:
	_introduce_words()
	Game.skip_study()
	Game.give_up()
	Game.start_level("wizard.group_1.4")
	assert_true(_view._is_boss)
	assert_true(_view.get_node("%Path")._boss)
	assert_eq(_view.get_node("%Path")._monster.size, Vector2(208, 208))
	assert_eq(_view.get_node("%Spellbook").get_node("%WaveLabel").text, "BOSS PATH!")
	assert_eq(ChallengeManager.get_challenge()["level_size"], 6)
	_finish_path()
	assert_eq(_view.get_node("%OutcomeView").get_node("%PathWords").get_child_count(), 6)
	assert_eq(Game.get_coin_balance(), 115)
	_view.get_node("%OutcomeView").get_node("%NextPathButton").pressed.emit()
	assert_false(_view._is_boss)
	assert_eq(Game.get_debug_state()["level_id"], "wizard.group_2.1")
	assert_eq(_view.get_node("%Path")._monster.size, Vector2(160, 160))


func test_tracker_disconnect_during_paused_signing_keeps_letters_and_timer() -> void:
	_introduce_words()
	_tracker.status = "connected"
	Game.skip_study()
	Game.give_up()
	Game.start_level("wizard.group_2.3")
	Game.skip_study()
	var word: String = ChallengeManager.get_challenge()["word"]
	var bubble: Control = _view.get_node("%MemoryBubble")
	assert_true(bubble.get_node("Content/Word").visible)
	ChallengeManager.on_signed_letter(word[0])
	Clock.advance(2.0)
	ChallengeManager.tick()
	var ratio: float = _view.get_node("%WaveTimer").value
	Game.set_paused(true)
	_tracker.status = "disconnected"
	ChallengeManager.tick()
	assert_false(bubble.visible)
	assert_true(bubble.get_node("Content/Signs").visible)
	assert_eq(_view.get_node("%LetterSlots").get_child(0).text, word[0])
	assert_eq(_view.get_node("%WaveTimer").value, ratio)
	Game.set_paused(false)
	for letter: String in word.substr(1):
		Game.submit_typed_letter(letter)
	assert_eq(ChallengeManager.get_state(), "reward")


func test_paused_celebration_waits_for_continue_and_stale_timer_cannot_skip() -> void:
	Game.skip_study()
	for letter: String in ChallengeManager.get_challenge()["word"]:
		Game.submit_typed_letter(letter)
	var token: int = _view._auto_next_token
	Game.set_paused(true)
	_view._on_auto_next_timeout(token)
	assert_eq(ChallengeManager.get_state(), "reward")
	assert_eq(_view.get_node("%Path")._sparkles.speed_scale, 0.0)
	Game.set_paused(false)
	_view._auto_next()
	_view._on_auto_next_timeout(token)
	assert_eq(ChallengeManager.get_state(), "study")
	assert_eq(ChallengeManager.get_challenge()["index_in_level"], 1)
