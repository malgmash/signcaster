extends GutTest
## Exercise the actual store buttons, rewards and equipped visuals together.

const QbScene: PackedScene = preload("res://skins/qb/qb_main.tscn")
const FakeTracker = preload("res://tests/helpers/fake_tracker.gd")
const Appearance = preload("res://skins/qb/scripts/qb_appearance.gd")

var _view: Control
var _tracker: Node
var _original_tracker: Node
var _locker: Control
var _outcome: Control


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
	_view = QbScene.instantiate()
	add_child(_view)
	_locker = _view.get_node("%LockerRoom")
	_outcome = _view.get_node("%OutcomeView")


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


func _finish_drive() -> void:
	var count: int = ChallengeManager.get_challenge()["level_size"]
	for _play: int in range(count):
		Game.skip_study()
		var word: String = ChallengeManager.get_challenge()["word"]
		for letter: String in word:
			Game.submit_typed_letter(letter)
		_view._auto_next()
	assert_eq(ChallengeManager.get_state(), "level_done")


func _open_store() -> void:
	_outcome.get_node("%StoreButton").pressed.emit()
	assert_true(_locker.visible)


func test_earn_buy_equip_next_drive_uses_the_purchased_jersey() -> void:
	for drive: int in range(4):
		_finish_drive()
		if drive < 3:
			_outcome.get_node("%NextDriveButton").pressed.emit()
	assert_eq(Game.get_coin_balance(), 355)
	assert_eq(_view.get_node("%CoinCounter").get_amount(), 355)
	assert_eq(_outcome.get_node("%EarnedCoins").get_amount(), 115)
	_open_store()
	var card: Control = _locker._cards["qb.jersey.retro"]
	card._button.mouse_entered.emit()
	assert_false(Store.is_owned("qb.jersey.retro"), "Preview never buys the selected item")
	assert_eq(_locker.get_node("%Preview")._player.jersey_color, Appearance.RETRO)
	card._button.pressed.emit()
	assert_eq(Game.get_coin_balance(), 355, "The first click only asks to confirm")
	assert_false(Store.is_owned("qb.jersey.retro"))
	assert_eq(card._price.text, "Tap again to buy")
	card._button.pressed.emit()
	assert_eq(Game.get_coin_balance(), 55)
	assert_eq(Store.get_equipped("qb", "jersey"), "qb.jersey.home", "Buying does not equip")
	card._button.pressed.emit()
	assert_eq(Store.get_equipped("qb", "jersey"), "qb.jersey.retro")
	assert_string_contains(card._price.text, "Equipped")
	assert_eq(_view.get_node("%Field")._qb.jersey_color, Appearance.RETRO)
	_locker.get_node("%BackButton").pressed.emit()
	assert_false(_locker.visible)
	assert_eq(ChallengeManager.get_state(), "level_done")
	_outcome.get_node("%NextDriveButton").pressed.emit()
	assert_eq(Game.get_debug_state()["level_id"], "qb.group_2.1")
	assert_eq(_view.get_node("%Field")._qb.jersey_color, Appearance.RETRO)
	assert_eq(Game.get_coin_balance(), 55, "Opening and closing the store never pays again")


func test_locked_and_unaffordable_items_explain_why_without_charging() -> void:
	_finish_drive()
	_open_store()
	_locker._cards["qb.jersey.retro"]._button.pressed.emit()
	assert_string_contains(_locker.get_node("%Feedback").text, "230 more coins")
	_locker._cards["qb.stadium.night"]._button.pressed.emit()
	assert_string_contains(_locker.get_node("%Feedback").text, "30 QB stars")
	assert_string_contains(_locker.get_node("%Feedback").text, "You have 3")
	assert_eq(Game.get_coin_balance(), 70)
	assert_false(Store.is_owned("qb.stadium.night"))
	assert_eq(Store.get_equipped("qb", "stadium"), "qb.stadium.day")


func test_store_filters_and_keys_preserve_the_completed_drive() -> void:
	_finish_drive()
	var key: InputEventKey = InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_S
	key.unicode = 83
	_view._unhandled_input(key)
	assert_true(_locker.visible)
	_locker._filters["jersey"].pressed.emit()
	var visible_cards: int = 0
	for card: Control in _locker._cards.values():
		if card.visible:
			visible_cards += 1
			assert_eq(card._item["slot"], "jersey")
	assert_eq(visible_cards, 2)
	key.keycode = KEY_SPACE
	_view._unhandled_input(key)
	assert_eq(ChallengeManager.get_state(), "level_done")
	assert_eq(Game.get_coin_balance(), 70)
	key.keycode = KEY_ESCAPE
	_locker._unhandled_key_input(key)
	assert_false(_locker.visible)
	assert_false(_view._paused)
	assert_true(_outcome.visible)


func test_replaying_a_completed_drive_earns_again_without_inflating_stars() -> void:
	_finish_drive()
	assert_eq(Game.get_coin_balance(), 70)
	assert_string_contains(_outcome.get_node("%RetryButton").text, "Replay drive")
	_outcome.get_node("%RetryButton").pressed.emit()
	assert_eq(Game.get_debug_state()["level_id"], "qb.group_1.1")
	assert_eq(ChallengeManager.get_state(), "study")
	assert_false(_outcome.visible)
	assert_eq(Game.get_coin_balance(), 70)
	_finish_drive()
	assert_eq(Game.get_coin_balance(), 155)
	assert_eq(Game.get_store_state("qb")["stars"], 3)


func test_failed_play_retry_still_retries_the_same_slot() -> void:
	Game.skip_study()
	var word: String = ChallengeManager.get_challenge()["word"]
	Game.give_up()
	assert_string_contains(_outcome.get_node("%RetryButton").text, "Retry (R)")
	assert_false(_outcome.get_node("%StoreButton").visible)
	_outcome.get_node("%RetryButton").pressed.emit()
	assert_eq(ChallengeManager.get_state(), "study")
	assert_eq(ChallengeManager.get_challenge()["word"], word)
	assert_eq(ChallengeManager.get_challenge()["index_in_level"], 0)
	assert_eq(Game.get_coin_balance(), 0)


func test_result_cards_report_rewards_and_retry_summary_uses_final_attempt() -> void:
	Game.skip_study()
	var word: String = ChallengeManager.get_challenge()["word"]
	for letter: String in word.left(word.length() - 1):
		Game.submit_typed_letter(letter)
	Game.give_up()
	assert_eq(_outcome.get_node("%NearMiss").text, "1 letter away!")
	assert_eq(_outcome.get_node("%WordRow").get_child_count(), word.length())
	assert_eq(_outcome.get_node("%WordRow").get_child(word.length() - 1).text, word[-1])
	assert_eq(Game.get_coin_balance(), 0)
	Game.retry()
	Game.skip_study()
	for letter: String in word:
		Game.submit_typed_letter(letter)
	assert_eq(Game.get_coin_balance(), 15)
	var stats: HFlowContainer = _outcome.get_node("%Stats")
	assert_eq(stats.get_child(0).text, "+200 PTS")
	assert_eq(stats.get_child(1).text, "+15 COINS")
	assert_eq(stats.get_child(2).text, "COMBO x1.0")
	assert_eq(_view.get_node("%Hud/ComboLabel").text, "NEXT PLAY x1.1")
	assert_eq(stats.get_child(3).text, "100% of the clock left")
	_view._auto_next()
	for _play: int in range(2):
		Game.skip_study()
		for letter: String in ChallengeManager.get_challenge()["word"]:
			Game.submit_typed_letter(letter)
		_view._auto_next()
	assert_eq(Game.get_coin_balance(), 70)
	assert_eq(_outcome.get_node("%EarnedCoins").get_amount(), 70)
	assert_eq(_outcome.get_node("%DriveWords").get_child_count(), 3)
	assert_string_starts_with(_outcome.get_node("%DriveWords").get_child(0).text, char(10003))
	assert_string_contains(_outcome.get_node("%DriveWords").get_child(0).text, word)
	assert_string_contains(_outcome.get_node("%Detail").text, "3 / 3 stars")
	assert_eq(Game.get_store_state("qb")["stars"], 3)


func test_slow_result_shows_entering_combo_then_next_play_resets() -> void:
	var stats: HFlowContainer = _outcome.get_node("%Stats")
	var expected_points: Array[int] = [200, 138, 200]
	var expected_applied: Array[String] = ["COMBO x1.0", "COMBO x1.1", "COMBO x1.0"]
	var expected_next: Array[String] = ["NEXT PLAY x1.1", "NEXT PLAY x1.0", "NEXT PLAY x1.1"]
	for play: int in range(3):
		Game.skip_study()
		if play == 1:
			Clock.advance(float(ChallengeManager.get_challenge()["live_seconds"]) * 0.75)
		for letter: String in ChallengeManager.get_challenge()["word"]:
			Game.submit_typed_letter(letter)
		assert_eq(stats.get_child(0).text, "+%d PTS" % expected_points[play])
		assert_eq(stats.get_child(2).text, expected_applied[play])
		assert_eq(_view.get_node("%Hud/ComboLabel").text, expected_next[play])
		_view._auto_next()
	assert_eq(_view.get_node("%Hud/ComboLabel").text, "NEXT PLAY x1.0")
	_outcome.get_node("%NextDriveButton").pressed.emit()
	assert_eq(_view.get_node("%Hud/ComboLabel").text, "COMBO x1.0")
	Game.skip_study()
	for letter: String in ChallengeManager.get_challenge()["word"]:
		Game.submit_typed_letter(letter)
	assert_eq(stats.get_child(0).text, "+200 PTS")
	assert_eq(stats.get_child(2).text, "COMBO x1.0")


func test_pause_conceals_study_and_blocks_success_auto_advance() -> void:
	var huddle: Control = _view.get_node("%HuddleView")
	Game.set_paused(true)
	assert_false(huddle.get_node("PlayCard").visible)
	assert_true(_view.get_node("%ResumeButton").has_focus())
	Game.set_paused(false)
	assert_true(huddle.get_node("PlayCard").visible)
	Game.skip_study()
	for letter: String in ChallengeManager.get_challenge()["word"]:
		Game.submit_typed_letter(letter)
	Game.set_paused(true)
	_view._on_auto_next_timeout(_view._auto_next_token)
	assert_eq(ChallengeManager.get_state(), "reward")
	assert_string_starts_with(_outcome.get_node("%Hint").text, "Press Enter or Space")
	assert_eq(_outcome.modulate.a, 0.0)
	assert_eq(Game.get_coin_balance(), 15)
	Game.set_paused(false)
	assert_eq(_outcome.modulate.a, 1.0)
	_view._auto_next()
	assert_eq(ChallengeManager.get_challenge()["index_in_level"], 1)
	assert_eq(Game.get_coin_balance(), 15)


func test_every_equipped_slot_changes_only_appearance_and_survives_sessions() -> void:
	var items: Array[String] = [
		"qb.helmet.gold",
		"qb.jersey.retro",
		"qb.cleats.lightning",
		"qb.stadium.night",
		"qb.celebration.victory_dance",
		"qb.football.glow"
	]
	Store.from_dict({"owned_items": items})
	var challenge: Dictionary = ChallengeManager.get_challenge().duplicate(true)
	var difficulty: Dictionary = Config.get_difficulty().duplicate(true)
	var field: Node2D = _view.get_node("%Field")
	for item_id: String in items:
		Game.equip_item(item_id)
	assert_eq(field._qb._helmet.texture, field._qb.GOLD)
	assert_eq(field._qb.jersey_color, Appearance.RETRO)

	assert_eq(field._qb._cleats.texture, field._qb.LIGHTNING)
	assert_eq(field._equipped["stadium"], "qb.stadium.night")
	assert_eq(field._equipped["celebration"], "qb.celebration.victory_dance")
	assert_eq(field._ball.self_modulate, Appearance.GLOW)
	assert_eq(field._backdrop.modulate, Color(0.62, 0.73, 1.0))
	assert_eq(ChallengeManager.get_challenge(), challenge)
	assert_eq(Config.get_difficulty(), difficulty)
	Game.end_session("quit")
	Game.start_session("qb")
	Game.start_level("qb.group_1.1")
	assert_eq(Store.get_equipped("qb", "jersey"), "qb.jersey.retro")
	assert_eq(field._qb.jersey_color, Appearance.RETRO)


func test_debug_store_shows_transactions_and_separate_mode_stars() -> void:
	_finish_drive()
	_view.free()
	_view = load("res://skins/debug/debug_main.tscn").instantiate()
	add_child(_view)
	var panel: VBoxContainer = _view.get_node("%StoreDebug")
	assert_string_contains(panel._wallet.text, "70 coins | 3 qb stars")
	for index: int in range(panel._items.size()):
		if panel._items[index]["id"] == "qb.jersey.retro":
			panel._picker.select(index)
	panel.get_child(2).get_child(0).pressed.emit()
	assert_string_contains(panel._result.text, "not_enough_coins")
	_view.get_node("%ModePicker").select(1)
	_view.get_node("%ModePicker").item_selected.emit(1)
	assert_string_contains(panel._wallet.text, "70 coins | 0 wizard stars")
	Economy.add_coins(100, "test_reward")
	assert_string_contains(panel._wallet.text, "170 coins")
	assert_string_contains(panel._result.text, "test_reward")


func test_purchase_confirmation_resets_after_filter_changes_and_reopening() -> void:
	_finish_drive()
	Economy.add_coins(100, "test_fixture")
	_open_store()
	var card: Control = _locker._cards["qb.football.glow"]
	card._button.pressed.emit()
	assert_eq(Game.get_coin_balance(), 170)
	assert_false(Store.is_owned("qb.football.glow"))
	_locker._filters["jersey"].pressed.emit()
	_locker._filters["football"].pressed.emit()
	card._button.pressed.emit()
	assert_eq(Game.get_coin_balance(), 170, "Changing category cancels confirmation")
	_locker.close()
	_open_store()
	card._button.pressed.emit()
	assert_eq(Game.get_coin_balance(), 170, "Reopening requires fresh confirmation")
	card._button.pressed.emit()
	assert_eq(Game.get_coin_balance(), 20)
	assert_true(Store.is_owned("qb.football.glow"))
	assert_eq(Store.get_equipped("qb", "football"), "qb.football.classic")
	card._button.pressed.emit()
	assert_eq(Store.get_equipped("qb", "football"), "qb.football.glow")
	assert_eq(Game.get_coin_balance(), 20)


func test_wizard_tab_from_qb_returns_to_the_same_completed_drive() -> void:
	_finish_drive()
	_open_store()
	_locker.get_node("%WizardTab").pressed.emit()
	var shop: Control = _view.get_node("%WizardShop")
	assert_true(shop.visible)
	assert_false(_locker.visible)
	assert_eq(shop.get_node("%Coins").get_amount(), 70)
	assert_eq(shop.get_node("%Stars").text, "0 Wizard stars")
	var key: InputEventKey = InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_SPACE
	_view._unhandled_input(key)
	assert_eq(ChallengeManager.get_state(), "level_done")
	shop.close()
	assert_true(_outcome.visible)
	assert_true(_outcome.get_node("%StoreButton").has_focus())
	assert_eq(Game.get_coin_balance(), 70)
