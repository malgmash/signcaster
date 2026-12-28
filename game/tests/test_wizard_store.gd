extends GutTest
## Exercise the real shop against rewards, inventory, mode tabs and equipped visuals.

const WizardScene: PackedScene = preload("res://skins/wizard/wizard_main.tscn")
const Appearance = preload("res://skins/wizard/scripts/wizard_appearance.gd")
const FakeTracker = preload("res://tests/helpers/fake_tracker.gd")

var _shop: Control
var _outcome: Control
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
	_shop = _view.get_node("%WizardShop")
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


func _open_store() -> void:
	_outcome.get_node("%StoreButton").pressed.emit()
	assert_true(_shop.visible)


func test_earn_preview_buy_equip_and_next_path_use_the_galaxy_robe() -> void:
	for path: int in range(4):
		_finish_path()
		if path < 3:
			_outcome.get_node("%NextPathButton").pressed.emit()
	assert_eq(Game.get_coin_balance(), 340)
	_open_store()
	var card: Control = _shop._cards["wizard.robe.galaxy"]
	card._button.mouse_entered.emit()
	assert_same(_shop.get_node("%Preview")._player.body.texture, Appearance.GALAXY)
	assert_same(_view.get_node("%Path")._wizard.body.texture, Appearance.BODY)
	assert_false(Store.is_owned("wizard.robe.galaxy"))
	card._button.pressed.emit()
	assert_eq(Game.get_coin_balance(), 340)
	assert_eq(card._price.text, "Tap again to buy")
	card._button.pressed.emit()
	assert_eq(Game.get_coin_balance(), 40)
	assert_eq(Store.get_equipped("wizard", "robe"), "wizard.robe.starter")
	card._button.pressed.emit()
	assert_eq(Store.get_equipped("wizard", "robe"), "wizard.robe.galaxy")
	assert_same(_view.get_node("%Path")._wizard.body.texture, Appearance.GALAXY)
	_shop.close()
	assert_true(_outcome.get_node("%StoreButton").has_focus())
	_outcome.get_node("%NextPathButton").pressed.emit()
	assert_eq(Game.get_debug_state()["level_id"], "wizard.group_2.1")
	assert_same(_view.get_node("%Path")._wizard.body.texture, Appearance.GALAXY)
	assert_eq(Game.get_coin_balance(), 40)


func test_locked_dragon_and_unaffordable_robe_explain_without_charging() -> void:
	_finish_path()
	_open_store()
	_shop._cards["wizard.robe.galaxy"]._button.pressed.emit()
	assert_string_contains(_shop.get_node("%Feedback").text, "245 more coins")
	_shop._cards["wizard.pet.baby_dragon"]._button.pressed.emit()
	assert_string_contains(_shop.get_node("%Feedback").text, "24 Wizard stars")
	assert_string_contains(_shop.get_node("%Feedback").text, "You have 3")
	assert_string_contains(_shop.get_node("%Description").text, "Dragon art pending")
	assert_true(_shop.get_node("%Preview")._player.pet.visible)
	assert_false(_view.get_node("%Path")._wizard.pet.visible)
	assert_eq(Game.get_coin_balance(), 55)
	assert_false(Store.is_owned("wizard.pet.baby_dragon"))


func test_mode_switch_cancels_confirmation_and_preserves_session_and_shared_wallet() -> void:
	_finish_path()
	Economy.add_coins(300, "test_fixture")
	_open_store()
	var card: Control = _shop._cards["wizard.hat.moon"]
	card._button.pressed.emit()
	_shop.get_node("%QbTab").pressed.emit()
	var locker: Control = _view.get_node("%LockerRoom")
	assert_false(_shop.visible)
	assert_true(locker.visible)
	assert_eq(locker.get_node("%Coins").get_amount(), 355)
	assert_eq(locker.get_node("%Stars").text, "0 QB stars")
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	_view._unhandled_input(key)
	assert_eq(ChallengeManager.get_state(), "level_done")
	locker.get_node("%WizardTab").pressed.emit()
	assert_true(_shop.visible)
	assert_false(locker.visible)
	assert_eq(_shop.get_node("%Stars").text, "3 Wizard stars")
	card._button.pressed.emit()
	assert_eq(Game.get_coin_balance(), 355, "Changing tabs cancels the earlier confirmation")
	card._button.pressed.emit()
	assert_eq(Game.get_coin_balance(), 155)
	assert_eq(locker.get_node("%Coins").get_amount(), 155)
	key.keycode = KEY_ESCAPE
	_shop._unhandled_key_input(key)
	assert_false(_shop.visible)
	assert_eq(ChallengeManager.get_state(), "level_done")
	assert_true(_outcome.get_node("%StoreButton").has_focus())


func test_all_six_slots_change_visuals_without_changing_challenge_or_difficulty() -> void:
	var items: Array[String] = [
		"wizard.robe.galaxy",
		"wizard.hat.moon",
		"wizard.wand.crystal",
		"wizard.spell_color.rainbow",
		"wizard.pet.baby_dragon",
		"wizard.boots.sparkle"
	]
	Store.from_dict({"owned_items": items})
	Game.skip_study()
	Clock.advance(2.0)
	ChallengeManager.tick()
	var challenge: Dictionary = ChallengeManager.get_challenge().duplicate(true)
	var difficulty: Dictionary = Config.get_difficulty().duplicate(true)
	var ratio: float = _view.get_node("%WaveTimer").value
	for item_id: String in items:
		Game.equip_item(item_id)
	var path: Node2D = _view.get_node("%Path")
	assert_same(path._wizard.body.texture, Appearance.GALAXY)
	assert_same(path._wizard.hat.texture, Appearance.MOON)
	assert_same(path._wizard.wand.texture, Appearance.CRYSTAL)
	assert_same(path._wizard.tip.texture, Appearance.CRYSTAL_TIP)
	assert_same(path._wizard.boots.texture, Appearance.SPARKLE_BOOTS)
	assert_true(path._wizard.pet.visible)
	assert_eq(path._spell.color, Appearance.RAINBOW[0])
	assert_eq(path._sparkles.color_ramp.colors, Appearance.RAINBOW)
	assert_eq(ChallengeManager.get_challenge(), challenge)
	assert_eq(Config.get_difficulty(), difficulty)
	assert_eq(_view.get_node("%WaveTimer").value, ratio)
	assert_eq(Game.get_coin_balance(), 0)
	Game.set_paused(true)
	assert_true(path._wizard._paused)
	Game.set_paused(false)
	assert_false(path._wizard._paused)


func test_filters_and_reopening_cancel_purchase_confirmation() -> void:
	_finish_path()
	Economy.add_coins(200, "test_fixture")
	_open_store()
	assert_eq(_shop._cards.size(), 12)
	assert_eq(_shop._filters.size(), 7)
	var card: Control = _shop._cards["wizard.boots.sparkle"]
	card._button.pressed.emit()
	_shop._filters["hat"].pressed.emit()
	_shop._filters["boots"].pressed.emit()
	var visible_cards: int = 0
	for candidate: Control in _shop._cards.values():
		if candidate.visible:
			visible_cards += 1
			assert_eq(candidate._item["slot"], "boots")
	assert_eq(visible_cards, 2)
	card._button.pressed.emit()
	assert_eq(Game.get_coin_balance(), 255)
	_shop.close()
	_open_store()
	card._button.pressed.emit()
	assert_eq(Game.get_coin_balance(), 255)
	card._button.pressed.emit()
	assert_eq(Game.get_coin_balance(), 105)
	assert_eq(Store.get_equipped("wizard", "boots"), "wizard.boots.starter")


func test_wizard_star_unlock_refreshes_without_using_qb_stars() -> void:
	_finish_path()
	var levels: Dictionary = {}
	for id: String in Game.get_level_ids("qb").slice(0, 8):
		levels[id] = {"best_stars": 3}
	Economy.from_dict({"wallet": {"coins": 1000}, "levels": levels})
	_open_store()
	var dragon: Control = _shop._cards["wizard.pet.baby_dragon"]
	dragon._button.pressed.emit()
	assert_false(Store.is_owned("wizard.pet.baby_dragon"))
	assert_eq(Game.get_coin_balance(), 1000)
	for id: String in Game.get_level_ids("wizard").slice(0, 8):
		levels[id] = {"best_stars": 3}
	Economy.from_dict({"wallet": {"coins": 1000}, "levels": levels})
	EventBus.stars_changed.emit("wizard.group_2.4", 3)
	assert_true(dragon._item["unlocked"])
	assert_eq(_shop.get_node("%Stars").text, "24 Wizard stars")
	dragon._button.pressed.emit()
	assert_eq(Game.get_coin_balance(), 1000)
	dragon._button.pressed.emit()
	assert_eq(Game.get_coin_balance(), 200)
	assert_eq(Store.get_equipped("wizard", "pet"), "wizard.pet.none")
	dragon._button.pressed.emit()
	assert_true(_view.get_node("%Path")._wizard.pet.visible)
