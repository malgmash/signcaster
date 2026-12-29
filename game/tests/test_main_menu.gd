extends GutTest
## The actual menu must browse and shop without starting or advancing a game session.

const MenuScene: PackedScene = preload("res://skins/menu/main_menu.tscn")


class MenuSpy:
	extends "res://skins/menu/main_menu.gd"
	var destination: String = ""
	var detach_on_navigation: bool = false

	func _go_to(scene_path: String) -> void:
		destination = scene_path
		if detach_on_navigation:
			get_parent().remove_child(self)


var _view: Control
var _mouse_mode: Input.MouseMode


func before_each() -> void:
	Game.end_session("quit")
	Economy.from_dict({})
	Store.from_dict({})
	_mouse_mode = Input.mouse_mode
	watch_signals(EventBus)
	_view = MenuScene.instantiate()
	_view.set_script(MenuSpy)
	add_child(_view)


func after_each() -> void:
	_view.free()
	await get_tree().process_frame
	await get_tree().process_frame
	Input.mouse_mode = _mouse_mode


func _key(code: Key) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.pressed = true
	_view._unhandled_key_input(event)


func test_play_and_back_restore_focus_without_starting_a_session() -> void:
	assert_true(_view.get_node("%PlayButton").has_focus())
	assert_false(_view.get_node("%ModesScreen").visible)
	_view.get_node("%PlayButton").pressed.emit()
	assert_true(_view.get_node("%ModesScreen").visible)
	assert_false(_view.get_node("%TitleScreen").visible)
	assert_true(_view.get_node("%QbButton").has_focus())
	_key(KEY_ESCAPE)
	assert_true(_view.get_node("%TitleScreen").visible)
	assert_true(_view.get_node("%PlayButton").has_focus())
	assert_signal_not_emitted(EventBus, "session_started")
	assert_signal_not_emitted(EventBus, "challenge_created")


func test_mode_shortcuts_only_start_available_modes_from_mode_selection() -> void:
	_key(KEY_1)
	assert_eq(_view.destination, "")
	_view.get_node("%PlayButton").pressed.emit()
	_key(KEY_2)
	assert_eq(_view.destination, "res://skins/wizard/wizard_main.tscn")
	_key(KEY_1)
	assert_eq(_view.destination, "res://skins/qb/qb_main.tscn")
	_view.destination = ""
	_view.get_node("%QbButton").pressed.emit()
	assert_eq(_view.destination, "res://skins/qb/qb_main.tscn")
	_key(KEY_F9)
	assert_eq(_view.destination, "res://skins/debug/debug_main.tscn")


func test_menu_store_purchase_updates_wallet_and_returns_to_modes() -> void:
	Economy.add_coins(355, "test_fixture")
	_view.get_node("%PlayButton").pressed.emit()
	_view.get_node("%WalletButton").pressed.emit()
	var locker: Control = _view.get_node("%LockerRoom")
	assert_true(locker.visible)
	assert_false(_view.get_node("%Presentation").visible)
	var card: Control = locker._cards["qb.jersey.retro"]
	card._button.pressed.emit()
	assert_eq(Game.get_coin_balance(), 355)
	card._button.pressed.emit()
	assert_eq(Game.get_coin_balance(), 55)
	assert_eq(_view.get_node("%Coins").get_amount(), 55)
	assert_eq(Store.get_equipped("qb", "jersey"), "qb.jersey.home")
	card._button.pressed.emit()
	assert_eq(Store.get_equipped("qb", "jersey"), "qb.jersey.retro")
	locker.close()
	assert_true(_view.get_node("%ModesScreen").is_visible_in_tree())
	assert_true(_view.get_node("%StoreButton").has_focus())
	assert_eq(Game.get_coin_balance(), 55)
	assert_signal_not_emitted(EventBus, "session_started")
	assert_signal_not_emitted(EventBus, "level_started")


func test_qb_shortcut_handles_immediate_scene_detachment() -> void:
	_view.get_node("%PlayButton").pressed.emit()
	_view.detach_on_navigation = true
	_key(KEY_1)
	assert_false(_view.is_inside_tree())
	assert_eq(_view.destination, "res://skins/qb/qb_main.tscn")


func test_store_isolates_mode_shortcuts_and_keeps_its_own_escape_action() -> void:
	_view.get_node("%PlayButton").pressed.emit()
	_key(KEY_S)
	var locker: Control = _view.get_node("%LockerRoom")
	for key: Key in [KEY_1, KEY_F9, KEY_ESCAPE, KEY_S]:
		_key(key)
	assert_true(locker.visible)
	assert_eq(_view.destination, "")
	var escape: InputEventKey = InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	locker._unhandled_key_input(escape)
	assert_false(locker.visible)
	assert_true(_view.get_node("%ModesScreen").visible)
	assert_true(_view.get_node("%StoreButton").has_focus())


func test_unavailable_features_are_disabled_and_wallet_art_does_not_block_clicks() -> void:
	assert_true(_view.get_node("%LearnButton").disabled)
	assert_false(_view.get_node("%SettingsButton").disabled)
	for decoration: Control in _view.get_node("%Coins").get_children():
		assert_eq(decoration.mouse_filter, Control.MOUSE_FILTER_IGNORE)


func test_settings_browsing_isolates_shortcuts_discards_edits_and_restores_focus() -> void:
	_key(KEY_DOWN)
	assert_true(_view.get_node("%SettingsButton").has_focus())
	_view.get_node("%SettingsButton").pressed.emit()
	var settings: Control = _view.get_node("%SettingsMenu")
	assert_true(settings.visible)
	assert_true(settings._text_size.has_focus())
	settings._mirror.button_pressed = not Game.get_settings()["mirror_hands"]
	for code: Key in [KEY_F9, KEY_1, KEY_2, KEY_S, KEY_ESCAPE]:
		_key(code)
	assert_eq(_view.destination, "")
	assert_true(settings.visible)
	settings.close()
	assert_true(_view.get_node("%SettingsButton").has_focus())
	assert_true(_view.get_node("%Presentation").visible)
	settings.open()
	assert_eq(settings._mirror.button_pressed, Game.get_settings()["mirror_hands"])
	assert_signal_not_emitted(EventBus, "session_started")


func test_freeing_menu_disconnects_events_and_restores_system_cursor() -> void:
	var cursor: Control = _view.get_node("%MenuCursor")
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	cursor._input(motion)
	assert_true(cursor._wand_visible)
	# The headless display driver always reports a visible system cursor.
	if DisplayServer.get_name() != "headless":
		assert_eq(Input.mouse_mode, Input.MOUSE_MODE_HIDDEN)
	_view.free()
	assert_eq(Input.mouse_mode, _mouse_mode)
	Economy.add_coins(10, "test_fixture")
	_view = MenuScene.instantiate()
	_view.set_script(MenuSpy)
	add_child(_view)
	assert_eq(_view.get_node("%Coins").get_amount(), 10)
	assert_signal_not_emitted(EventBus, "session_started")


func test_wizard_button_and_arrow_focus_use_the_available_mode() -> void:
	_view.get_node("%PlayButton").pressed.emit()
	assert_false(_view.get_node("%WizardButton").disabled)
	_key(KEY_RIGHT)
	assert_true(_view.get_node("%WizardButton").has_focus())
	_key(KEY_LEFT)
	assert_true(_view.get_node("%QbButton").has_focus())
	_view.get_node("%WizardButton").pressed.emit()
	assert_eq(_view.destination, "res://skins/wizard/wizard_main.tscn")
	assert_signal_not_emitted(EventBus, "session_started")


func test_wizard_shop_from_menu_updates_characters_without_starting_a_session() -> void:
	Economy.add_coins(400, "test_fixture")
	_view.get_node("%PlayButton").pressed.emit()
	_key(KEY_S)
	var locker: Control = _view.get_node("%LockerRoom")
	locker.get_node("%WizardTab").pressed.emit()
	var shop: Control = _view.get_node("%WizardShop")
	assert_true(shop.visible)
	assert_false(locker.visible)
	for code: Key in [KEY_1, KEY_2, KEY_F9, KEY_ESCAPE, KEY_S]:
		_key(code)
	assert_true(shop.visible)
	assert_eq(_view.destination, "")
	var card: Control = shop._cards["wizard.robe.galaxy"]
	card._button.pressed.emit()
	card._button.pressed.emit()
	card._button.pressed.emit()
	assert_eq(Game.get_coin_balance(), 100)
	assert_eq(_view.get_node("%Coins").get_amount(), 100)
	var rig: Control = _view.get_node("%WizardButton/Characters")
	assert_eq(rig._wizard_art.equipment["robe"], "wizard.robe.galaxy")
	rig = _view.get_node("%TitleScreen/Characters")
	assert_eq(rig._wizard_art.equipment["robe"], "wizard.robe.galaxy")
	shop.close()
	assert_true(_view.get_node("%ModesScreen").is_visible_in_tree())
	assert_true(_view.get_node("%StoreButton").has_focus())
	assert_signal_not_emitted(EventBus, "session_started")
	assert_signal_not_emitted(EventBus, "level_started")
