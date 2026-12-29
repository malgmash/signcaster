extends Control
## Title, mode selection and the two cosmetic stores. Only a game skin starts a session.

const QB_SCENE: String = "res://skins/qb/qb_main.tscn"
const WIZARD_SCENE: String = "res://skins/wizard/wizard_main.tscn"
const DEBUG_SCENE: String = "res://skins/debug/debug_main.tscn"
const STAGE_SIZE: Vector2 = Vector2(1280, 720)

var _screen: String = "title"
var _leaving: bool = false

@onready var _cursor: Control = %MenuCursor
@onready var _wizard_shop: Control = %WizardShop
@onready var _locker: Control = %LockerRoom


func _ready() -> void:
	preload("res://skins/menu/accessibility.gd").attach(self)
	resized.connect(_fit_stage)
	%PlayButton.pressed.connect(_navigate.bind(_show_modes))
	%SettingsButton.pressed.connect(_navigate.bind(_open_settings))
	%SettingsMenu.closed.connect(_settings_closed)
	%LearnButton.focus_mode = Control.FOCUS_NONE
	var title_buttons: Array[Control] = [%PlayButton, %SettingsButton, %QuitButton]
	for index: int in title_buttons.size():
		var button: Control = title_buttons[index]
		button.focus_next = button.get_path_to(title_buttons[(index + 1) % title_buttons.size()])
		button.focus_previous = button.get_path_to(title_buttons[index - 1])
		button.focus_neighbor_bottom = button.focus_next
		button.focus_neighbor_top = button.focus_previous
	%BackButton.pressed.connect(_navigate.bind(_show_title))
	%QbButton.pressed.connect(_navigate.bind(_go_to.bind(QB_SCENE)))
	%WizardButton.pressed.connect(_navigate.bind(_go_to.bind(WIZARD_SCENE)))
	%StoreButton.pressed.connect(_navigate.bind(_open_store))
	%WalletButton.pressed.connect(_navigate.bind(_open_store))
	%QuitButton.pressed.connect(get_tree().quit)
	_locker.closed.connect(_store_closed)
	_wizard_shop.closed.connect(_store_closed)
	_locker.set_other_store(_wizard_shop)
	_wizard_shop.set_other_store(_locker)
	EventBus.coins_changed.connect(_on_coins_changed)
	EventBus.item_equipped.connect(_on_item_equipped)
	%QbDailyButton.pressed.connect(_navigate.bind(_open_daily.bind("qb")))
	%WizardDailyButton.pressed.connect(_navigate.bind(_open_daily.bind("wizard")))
	%DailyRefresh.timeout.connect(_refresh_daily)
	_refresh_daily()
	_refresh_wizard()
	%Coins.set_amount(Game.get_coin_balance())
	for decoration: Control in %Coins.get_children():
		decoration.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fit_stage()
	_show_title()


func _exit_tree() -> void:
	if EventBus.coins_changed.is_connected(_on_coins_changed):
		EventBus.coins_changed.disconnect(_on_coins_changed)
	if EventBus.item_equipped.is_connected(_on_item_equipped):
		EventBus.item_equipped.disconnect(_on_item_equipped)


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if (
		key == null
		or not key.pressed
		or key.echo
		or _leaving
		or _cursor.busy
		or _locker.visible
		or _wizard_shop.visible
		or %SettingsMenu.visible
	):
		return
	if key.keycode == KEY_F9:
		get_viewport().set_input_as_handled()
		_go_to(DEBUG_SCENE)
	elif _screen == "modes":
		_handle_modes_key(key)
	elif key.keycode == KEY_UP or key.keycode == KEY_DOWN:
		get_viewport().set_input_as_handled()
		var buttons: Array[Control] = [%PlayButton, %SettingsButton, %QuitButton]
		var current: int = buttons.find(get_viewport().gui_get_focus_owner())
		var direction: int = 1 if key.keycode == KEY_DOWN else -1
		buttons[posmod(current + direction, buttons.size())].grab_focus()


func _handle_modes_key(key: InputEventKey) -> void:
	if (
		key.keycode
		not in [KEY_ESCAPE, KEY_S, KEY_1, KEY_KP_1, KEY_2, KEY_KP_2, KEY_LEFT, KEY_RIGHT]
	):
		return
	# Changing scenes detaches this menu immediately, so consume the key first.
	get_viewport().set_input_as_handled()
	match key.keycode:
		KEY_ESCAPE:
			_show_title()
		KEY_S:
			_open_store()
		KEY_1, KEY_KP_1:
			_go_to(QB_SCENE)
		KEY_2, KEY_KP_2:
			_go_to(WIZARD_SCENE)
		KEY_LEFT, KEY_RIGHT:
			if %QbButton.has_focus():
				%WizardButton.grab_focus()
			else:
				%QbButton.grab_focus()


func _navigate(action: Callable) -> void:
	if not _leaving:
		_cursor.travel(action)


func _show_title() -> void:
	_screen = "title"
	%TitleScreen.show()
	%ModesScreen.hide()
	%PlayButton.grab_focus()


func _show_modes() -> void:
	_screen = "modes"
	%TitleScreen.hide()
	%ModesScreen.show()
	%QbButton.grab_focus()


func _open_settings() -> void:
	%Presentation.hide()
	%Backdrop.hide()
	%SettingsMenu.open()


func _settings_closed() -> void:
	%Presentation.show()
	%Backdrop.show()
	%SettingsButton.grab_focus()


func _open_store() -> void:
	if _screen != "modes" or _locker.visible or _wizard_shop.visible:
		return
	%Presentation.hide()
	%Backdrop.hide()
	_locker.open()


func _store_closed() -> void:
	%Presentation.show()
	%Backdrop.show()
	%StoreButton.grab_focus()


func _on_coins_changed(balance: int, _delta: int, _reason: String) -> void:
	%Coins.set_amount(balance, %ModesScreen.is_visible_in_tree())


func _on_item_equipped(_slot: String, item_id: String) -> void:
	if item_id.begins_with("wizard."):
		_refresh_wizard()


func _refresh_wizard() -> void:
	var equipped: Dictionary = Game.get_store_state("wizard")["equipped"]
	_cursor.set_equipment(equipped)
	%TitleScreen.get_node("Characters").set_wizard_equipment(equipped)
	%WizardButton.get_node("Characters").set_wizard_equipment(equipped)


func _fit_stage() -> void:
	var factor: float = minf(size.x / STAGE_SIZE.x, size.y / STAGE_SIZE.y)
	%Stage.scale = Vector2.ONE * factor
	%Stage.position = (size - STAGE_SIZE * factor) / 2.0


func _go_to(scene_path: String) -> void:
	if _leaving:
		return
	_leaving = true
	get_tree().change_scene_to_file(scene_path)


func _open_daily(mode: String) -> void:
	if Game.request_daily(mode):
		_go_to(QB_SCENE if mode == "qb" else WIZARD_SCENE)


func _refresh_daily() -> void:
	var state: Dictionary = Game.get_daily_state("qb")
	%DailyStreak.text = (
		"One daily, either mode.  Daily streak: %d   /   Freezes: %d"
		% [state["days"], state["freezes"]]
	)
	for mode: String in ["qb", "wizard"]:
		var button: Button = %QbDailyButton if mode == "qb" else %WizardDailyButton
		button.disabled = not state["available"]
		if state["completed"]:
			button.text = "Daily complete"
		elif state["clock_earlier"]:
			button.text = "Check device date"
		else:
			button.text = (
				"%s Daily  /  +%d coins" % ["QB" if mode == "qb" else "Wizard", state["bonus"]]
			)
