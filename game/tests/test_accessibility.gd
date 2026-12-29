extends GutTest
## Preferences change presentation, while typed input, results and timing still use the engine.

const Schema = preload("res://engine/save_schema.gd")
const Presentation = preload("res://ui/accessibility.gd")
const FakeTracker = preload("res://tests/helpers/fake_tracker.gd")
const MenuScene = preload("res://skins/menu/main_menu.tscn")


class ProfileStub:
	extends Node
	var values: Dictionary = {}

	func get_settings() -> Dictionary:
		return values.duplicate(true)

	func get_settings_error() -> String:
		return ""


var _old_profile: Node
var _old_tracker: Node
var _profile: Node
var _tracker: Node
var _view: Control


func before_each() -> void:
	Game.end_session("quit")
	_old_profile = Game._profile
	_profile = ProfileStub.new()
	_profile.values = Schema.SETTINGS.duplicate()
	_profile.values.merge(
		{"text_scale": 1.5, "reduce_motion": true, "colorblind_palette": true}, true
	)
	Game._profile = _profile
	_old_tracker = ChallengeManager._tracker_client
	_tracker = FakeTracker.new()
	ChallengeManager._tracker_client = _tracker
	ChallengeManager.set_process(false)
	Clock.set_fake_time(100)
	watch_signals(EventBus)


func after_each() -> void:
	if is_instance_valid(_view):
		_view.free()
	Game.end_session("quit")
	Game._profile = _old_profile
	_profile.free()
	ChallengeManager._tracker_client = _old_tracker
	_tracker.free()
	ChallengeManager.set_process(true)
	Clock.clear_fake_time()


func test_large_menu_and_store_keep_keyboard_controls_reachable_and_restore_size() -> void:
	_view = MenuScene.instantiate()
	add_child(_view)
	await get_tree().process_frame
	assert_true(_view.get_node("%TitleScreen").get_parent() is ScrollContainer)
	assert_eq(_view.get_node("%SettingsButton").get_theme_font_size("font_size"), 30)
	_view.get_node("%PlayButton").pressed.emit()
	assert_true(_view.get_node("%QbButton").has_focus())
	_view.get_node("%StoreButton").pressed.emit()
	assert_eq(_view.get_node("%LockerRoom").get_node("%Grid").columns, 2)
	_view.get_node("%LockerRoom").close()
	_profile.values["text_scale"] = 1.0
	EventBus.settings_changed.emit(_profile.values)
	await get_tree().process_frame
	assert_eq(_view.get_node("%SettingsButton").get_theme_font_size("font_size"), 20)
	assert_eq(_view.get_node("%LockerRoom").get_node("%Grid").columns, 4)
	assert_false(_view.get_node("%TitleScreen").get_parent() is ScrollContainer)
	assert_true(_view.get_node("%LockerRoom").has_node("Stage/Body/PreviewPanel"))
	assert_eq(_view.get_node("%PlayButton/Gradient").size, _view.get_node("%PlayButton").size)
	assert_signal_not_emitted(EventBus, "session_started")


func test_reduced_menu_stops_backgrounds_and_uses_instant_pointer_navigation() -> void:
	_view = MenuScene.instantiate()
	add_child(_view)
	var backdrop: Control = _view.get_node("%Backdrop")
	var before: float = backdrop.elapsed
	backdrop._process(10.0)
	assert_eq(backdrop.elapsed, before)
	var cursor: Control = _view.get_node("%MenuCursor")
	cursor.pointer_activation = true
	_view.get_node("%PlayButton").pressed.emit()
	assert_true(_view.get_node("%ModesScreen").visible)
	assert_false(cursor.busy)
	assert_eq(cursor._particles.size(), 0)


func test_both_modes_keep_symbols_timer_and_success_with_reduced_motion() -> void:
	for mode: String in ["qb", "wizard"]:
		_view = load("res://skins/%s/%s_main.tscn" % [mode, mode]).instantiate()
		add_child(_view)
		Game.skip_study()
		var challenge: Dictionary = ChallengeManager.get_challenge()
		var slots: Control = _view.get_node("%LetterSlots")
		Game.submit_typed_letter("Z" if not str(challenge["word"]).begins_with("Z") else "A")
		assert_null(slots._shake)
		assert_eq(slots._slots[0].get_node("Mark").text, char(10007))
		for letter: String in str(challenge["word"]):
			Game.submit_typed_letter(letter)
		assert_eq(slots._slots[0].get_node("Mark").text, char(10003))
		var outcome: Control = _view.get_node("%OutcomeView")
		assert_false(outcome._confetti.emitting)
		assert_eq(outcome.get_node("%Center").modulate.a, 1.0)
		assert_eq(outcome._tweens.size(), 0)
		assert_eq(outcome.get_node("%Icon").text, char(10003))
		Game.next_challenge()
		Game.skip_study()
		Game.give_up()
		assert_eq(outcome.get_node("%Icon").text, char(10007))
		assert_false(outcome._confetti.emitting)
		assert_eq(outcome._tweens.size(), 0)
		_view.free()
		await get_tree().process_frame


func test_timer_palette_has_three_states_without_changing_deadlines() -> void:
	var timer: ProgressBar = load("res://ui/timer_bar.tscn").instantiate()
	add_child_autofree(timer)
	Presentation.apply_node(timer, _profile.values)
	timer.set_ratio(0.8)
	assert_eq(timer._fill.bg_color, Presentation.GOOD)
	timer.set_ratio(0.1)
	assert_eq(timer._fill.bg_color, Presentation.BAD)
	assert_eq(timer.value, 0.1)


func test_debug_daily_listener_survives_entering_and_leaving_large_text_scroll() -> void:
	_view = load("res://skins/debug/debug_main.tscn").instantiate()
	add_child(_view)
	var controls: Node = _view.get_node("MarginReadingScroll/Margin/Rows/DailyControls")
	assert_true(EventBus.streak_updated.is_connected(controls._streak_updated))
	_profile.values["text_scale"] = 1.0
	EventBus.settings_changed.emit(_profile.values)
	assert_true(_view.has_node("Margin/Rows/DailyControls"))
	assert_true(EventBus.streak_updated.is_connected(controls._streak_updated))
	EventBus.streak_updated.emit(1, 0)
	await get_tree().process_frame
