extends Control
## The Wizard skin. Turns EventBus signals into spells and the player's input into Game calls.
##
## This controller and the Wizard shop use EventBus and Game. Other views only expose
## methods and button signals. See docs/ARCHITECTURE.md, "Skins".

const MENU_SCENE: String = "res://skins/menu/main_menu.tscn"
const DEBUG_SCENE: String = "res://skins/debug/debug_main.tscn"
const MODE: String = "wizard"
const SIGN_IT: String = "sign_it"
const Style = preload("res://skins/wizard/scripts/wizard_style.gd")
## How long a spell celebration stays up before the next spellbook starts by itself.
const AUTO_NEXT_SECONDS: float = 2.0

var _path: int = 1
var _level_ids: PackedStringArray = []
var _group_number: int = 1
var _path_in_group: int = 1
var _is_boss: bool = false
var _is_daily: bool = false
var _path_points: int = 0
var _challenge: Dictionary = {}
var _auto_next_pending: bool = false
# Each celebration gets a new number, so an old timer can never skip a later wave.
var _auto_next_token: int = 0
var _paused: bool = false
var _path_done: bool = false
var _engine_signals: Dictionary = {}
var _accepted: String = ""
var _live: bool = false

@onready var _path_view: Node2D = %Path
@onready var _bubble: PanelContainer = %MemoryBubble
@onready var _slots: HBoxContainer = %LetterSlots
@onready var _timer: ProgressBar = %WaveTimer
@onready var _hud: Control = %Hud
@onready var _spellbook: Control = %Spellbook
@onready var _outcome: Control = %OutcomeView
@onready var _pause_overlay: Control = %PauseOverlay
@onready var _shop: Control = %WizardShop
@onready var _locker: Control = %LockerRoom
@onready var _coins: HBoxContainer = %CoinCounter


func _ready() -> void:
	preload("res://skins/menu/accessibility.gd").attach(self)
	resized.connect(_resize_stage)
	_resize_stage()
	_hud.configure(Game.get_scoring_rules())
	_outcome.configure(Game.get_scoring_rules())
	Style.primary(%ResumeButton)
	_connect_views()
	_engine_signals = {
		EventBus.level_started: _on_level_started,
		EventBus.coins_changed: _on_coins_changed,
		EventBus.item_equipped: _on_item_equipped,
		EventBus.challenge_created: _on_challenge_created,
		EventBus.challenge_direction_changed: _on_challenge_direction_changed,
		EventBus.study_started: _on_study_started,
		EventBus.live_started: _on_live_started,
		EventBus.timer_ticked: _on_timer_ticked,
		EventBus.bubble_style_changed: _on_bubble_style_changed,
		EventBus.word_changed: _on_word_changed,
		EventBus.letter_accepted: _on_letter_accepted,
		EventBus.letter_rejected: _on_letter_rejected,
		EventBus.letter_removed: _on_letter_removed,
		EventBus.challenge_succeeded: _on_challenge_succeeded,
		EventBus.challenge_failed: _on_challenge_failed,
		EventBus.retry_offered: _on_retry_offered,
		EventBus.level_completed: _on_level_completed,
		EventBus.paused_changed: _on_paused_changed,
		EventBus.tracker_status_changed: _on_tracker_status_changed,
		EventBus.sign_it_unavailable: _on_sign_it_unavailable,
	}
	for engine_signal: Signal in _engine_signals:
		engine_signal.connect(_engine_signals[engine_signal])
	_on_tracker_status_changed(Game.get_tracker_status())
	Game.start_session(MODE)
	_level_ids = Game.get_level_ids(MODE)
	_coins.set_amount(Game.get_coin_balance())
	_apply_equipment()
	if not Game.start_daily(MODE):
		_start_path(1)


func _exit_tree() -> void:
	for engine_signal: Signal in _engine_signals:
		if engine_signal.is_connected(_engine_signals[engine_signal]):
			engine_signal.disconnect(_engine_signals[engine_signal])
	# A pause must not stick around after we leave.
	Game.set_paused(false)


func _connect_views() -> void:
	_shop.set_other_store(_locker)
	_locker.set_other_store(_shop)
	_shop.closed.connect(_store_closed)
	_locker.closed.connect(_store_closed)
	_outcome.store_pressed.connect(_open_store)
	_spellbook.ready_pressed.connect(Game.skip_study)
	_outcome.retry_pressed.connect(_on_retry_pressed)
	_outcome.next_wave_pressed.connect(Game.next_challenge)
	_outcome.next_path_pressed.connect(_on_next_path_pressed)
	_outcome.menu_pressed.connect(_go_to.bind(MENU_SCENE))
	%ResumeButton.pressed.connect(Game.set_paused.bind(false))
	%PauseMenuButton.pressed.connect(_go_to.bind(MENU_SCENE))
	%PauseButton.pressed.connect(Game.set_paused.bind(true))


func _resize_stage() -> void:
	var factor: float = minf(size.x / 1280.0, size.y / 720.0)
	%Stage.scale = Vector2.ONE * factor
	%Stage.position = (size - Vector2(1280, 720) * factor) / 2.0


func _unhandled_input(event: InputEvent) -> void:
	if _shop.visible or _locker.visible:
		return
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	var left_click: bool = (
		mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT
	)
	if left_click and _auto_next_pending:
		_auto_next()
		return
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	# Get the viewport now: F9 changes scene, which takes this node out of the tree at once.
	var viewport: Viewport = get_viewport()
	if _handle_key(key):
		viewport.set_input_as_handled()


# Returns true if the key did something.
func _handle_key(key: InputEventKey) -> bool:
	if _paused and key.keycode != KEY_ESCAPE and key.keycode != KEY_F9:
		return true
	match key.keycode:
		KEY_ESCAPE:
			Game.set_paused(not _paused)
		KEY_F9:
			_go_to(DEBUG_SCENE)
		KEY_BACKSPACE:
			Game.delete_typed_letter()
		KEY_SPACE, KEY_ENTER:
			_on_continue_key()
		_:
			return _handle_letter(key)
	return true


func _handle_letter(key: InputEventKey) -> bool:
	var typed: String = char(key.unicode).to_upper() if key.unicode > 0 else ""
	if typed.length() != 1 or typed < "A" or typed > "Z":
		return false
	# R retries after a missed spell; during a wave every letter is part of the word.
	if typed == "R" and _outcome.is_offering_retry():
		_on_retry_pressed()
	elif typed == "S" and _path_done:
		_open_store()
	else:
		Game.submit_typed_letter(typed)
	return true


# Space and Enter: close the spellbook, skip the celebration, or move on.
func _on_continue_key() -> void:
	if _spellbook.visible:
		Game.skip_study()
	elif _auto_next_pending:
		_auto_next()
	elif _path_done:
		_on_next_path_pressed()
	elif _outcome.visible:
		Game.next_challenge()


func _start_path(path_index: int) -> void:
	_path = path_index
	_path_done = false
	Game.start_level(_level_ids[path_index - 1])


func _on_next_path_pressed() -> void:
	if _is_daily:
		_go_to(MENU_SCENE)
		return
	if _path < _level_ids.size():
		_start_path(_path + 1)
	else:
		_go_to(MENU_SCENE)


func _on_retry_pressed() -> void:
	if _path_done and _is_daily:
		_go_to(MENU_SCENE)
	elif _path_done:
		_start_path(_path)
	else:
		Game.retry()


func _apply_equipment() -> void:
	var equipped: Dictionary = Game.get_store_state(MODE)["equipped"]
	_path_view.set_equipment(equipped)


func _on_coins_changed(balance: int, _delta: int, _reason: String) -> void:
	_coins.set_amount(balance, true)


func _on_item_equipped(_slot: String, item_id: String) -> void:
	if item_id.begins_with("wizard."):
		_apply_equipment()


func _go_to(scene_path: String) -> void:
	Game.end_session("quit")
	get_tree().change_scene_to_file(scene_path)


func _auto_next() -> void:
	if not _auto_next_pending or _paused:
		return
	_auto_next_pending = false
	Game.next_challenge()


# While paused, the celebration waits for Space or a click instead.
func _on_auto_next_timeout(token: int) -> void:
	if token != _auto_next_token or not _auto_next_pending:
		return
	if _paused:
		_outcome.wait_for_continue()
	else:
		_auto_next()


# Engine signals


func _on_level_started(level_id: String, level_index: int, is_boss: bool) -> void:
	_is_daily = level_id.get_slice(".", 1) == "daily"
	_path = level_index + 1
	_group_number = level_id.get_slice(".", 1).trim_prefix("group_").to_int()
	_path_in_group = level_id.get_slice(".", 2).to_int()
	_is_boss = is_boss
	_path_view.set_boss(is_boss)
	_path_points = 0
	_hud.reset_path()
	_outcome.reset_path()


func _on_challenge_created(challenge: Dictionary) -> void:
	_challenge = challenge
	if challenge["direction"] == SIGN_IT:
		%FallbackBanner.hide()
	_refresh_direction()


func _on_study_started(_challenge_id: String, seconds: float) -> void:
	_outcome.set_challenge(_challenge)
	_hud.set_wave(
		_group_number,
		_path_in_group,
		int(_challenge["index_in_level"]) + 1,
		int(_challenge["level_size"])
	)
	if _is_daily:
		_hud.set_daily(Game.get_daily_state(MODE)["active_date"])
	_live = false
	_accepted = ""
	_refresh_accepted()
	_auto_next_pending = false
	_outcome.hide_view()
	_bubble.hide_bubble()
	_slots.visible = false
	_timer.visible = false
	%InputPanel.hide()
	%TimerPanel.hide()
	_path_view.reset_path()
	_spellbook.show_spellbook(
		_challenge["word"], seconds, _is_boss and int(_challenge["index_in_level"]) == 0
	)


func _on_live_started(_challenge_id: String, _seconds: float, bubble_style: String) -> void:
	_live = true
	_spellbook.hide_view()
	_path_view.start_live()
	_hud.start_timer(_seconds)
	%InputPanel.show()
	var word: String = _challenge["word"]
	if _challenge["direction"] == SIGN_IT:
		_bubble.show_word(word)
	else:
		_bubble.show_signs(word)
	_bubble.set_style(bubble_style, _challenge["bubble_seconds"])
	_slots.setup(word.length())
	_slots.visible = true
	_timer.set_ratio(1.0)
	_timer.visible = true


func _on_timer_ticked(_challenge_id: String, remaining_ratio: float) -> void:
	_timer.set_ratio(remaining_ratio)
	_hud.set_timer(remaining_ratio)
	_path_view.set_approach(1.0 - remaining_ratio)


func _on_bubble_style_changed(_challenge_id: String, bubble_style: String) -> void:
	_bubble.set_style(bubble_style, _challenge["bubble_seconds"])
	if bubble_style == "hidden":
		_path_view.hide_spell_change()


func _on_word_changed(_challenge_id: String, new_word: String) -> void:
	_challenge["word"] = new_word
	_outcome.set_challenge(_challenge)
	_accepted = ""
	_refresh_accepted()
	_slots.setup(new_word.length())
	if _challenge["direction"] == SIGN_IT:
		_bubble.show_word(new_word)
	else:
		_bubble.show_signs(new_word)
	_path_view.spell_changed(new_word)


func _on_letter_accepted(_challenge_id: String, letter: String, index: int) -> void:
	_slots.set_letter(index, letter)
	_accepted += letter
	_refresh_accepted()


func _on_letter_rejected(_challenge_id: String, _letter: String, index: int) -> void:
	_slots.reject(index)


func _on_letter_removed(_challenge_id: String, index: int) -> void:
	_slots.clear_from(index)
	_accepted = _accepted.left(index)
	_refresh_accepted()


func _on_challenge_succeeded(_challenge_id: String, result: Dictionary) -> void:
	_live = false
	var fast: bool = result["grade"] == "fast"
	_bubble.hide_bubble()
	_path_view.hide_spell_change()
	_timer.visible = false
	_path_view.cast(fast)
	_path_points += int(result["points"])
	_hud.set_points(_path_points)
	_hud.mark_result(str(result["grade"]))
	_hud.set_combo(int(result["combo"]))
	%TimerPanel.hide()
	_outcome.show_success(result)
	_auto_next_pending = true
	_auto_next_token += 1
	var timer: SceneTreeTimer = get_tree().create_timer(AUTO_NEXT_SECONDS)
	timer.timeout.connect(_on_auto_next_timeout.bind(_auto_next_token))


func _on_challenge_failed(
	_challenge_id: String, reason: String, letters_correct: int, letters_total: int
) -> void:
	_live = false
	_bubble.hide_bubble()
	_path_view.hide_spell_change()
	_timer.visible = false
	_path_view.bonk()
	_hud.mark_result("fail")
	_hud.set_combo(0)
	%TimerPanel.hide()
	_outcome.show_fail(reason, letters_correct, letters_total)


func _on_retry_offered(_challenge_id: String) -> void:
	_outcome.offer_retry()


func _on_level_completed(_level_id: String, stars: int, coins: int, perfect: bool) -> void:
	_auto_next_pending = false
	_path_done = true
	_hud.set_combo(0)
	_slots.visible = false
	%InputPanel.hide()
	_outcome.show_path_done(
		_path_points, not _is_daily and _path < _level_ids.size(), stars, coins, perfect
	)
	if _is_daily:
		_outcome.show_daily_done(Game.get_daily_state(MODE))


func _on_paused_changed(paused: bool) -> void:
	_paused = paused
	_pause_overlay.visible = paused
	_spellbook.set_paused(paused)
	_bubble.set_paused(paused)
	_path_view.set_paused(paused)
	_outcome.set_paused(paused)
	if paused:
		%ResumeButton.grab_focus()
	else:
		get_viewport().gui_release_focus()


func _on_challenge_direction_changed(challenge_id: String, direction: String) -> void:
	if challenge_id != _challenge.get("id", ""):
		return
	_challenge["direction"] = direction
	_refresh_direction()
	_on_sign_it_unavailable("disconnected")
	if _live:
		# Replace the contents only. Keep the current fade and the accepted letter slots.
		_bubble.replace_with_signs(_challenge["word"])
		_bubble.set_paused(_paused)


func _on_tracker_status_changed(status: String) -> void:
	match status:
		"connected":
			%TrackerStatus.text = "Camera: tracker connected"
			%TrackerIcon.modulate = Style.good(self)
		"no_hand":
			%TrackerStatus.text = "Camera: no hand detected"
			%TrackerIcon.modulate = Color(1, 0.87, 0.5)
		_:
			%TrackerStatus.text = "Camera: tracker disconnected"
			%TrackerIcon.modulate = Color(0.7, 0.7, 0.7)


func _on_sign_it_unavailable(_reason: String) -> void:
	%FallbackBanner.text = "Camera unavailable. You can keep playing by typing."
	if get_meta("text_scale", 1.0) > 1.0:
		%FallbackBanner.text = "Camera unavailable. Read it: type to continue."
	%FallbackBanner.show()


func _refresh_direction() -> void:
	var signing: bool = _challenge.get("direction") == SIGN_IT
	%DirectionLabel.text = "SIGN IT: sign the word" if signing else "READ IT: type the word"
	%InputHint.text = (
		"Sign each letter to the camera. Hold it steady until accepted."
		if signing
		else "Type each letter in order. Backspace to correct."
	)
	if signing and get_meta("text_scale", 1.0) > 1.0:
		%InputHint.text = "Sign each letter. Hold it steady until accepted."
	_spellbook.set_challenge(_challenge)


func _refresh_accepted() -> void:
	var count: int = str(_challenge.get("word", "")).length()
	%AcceptedLetters.text = (
		"Letters: " + _accepted + "_".repeat(maxi(0, count - _accepted.length()))
	)


func _open_store() -> void:
	if _path_done:
		_shop.open()


func _store_closed() -> void:
	_outcome.get_node("%StoreButton").grab_focus()
