extends Control
## Draft controls apply through Game; backing out discards edits and restores menu focus.

signal closed

var _mirror: CheckButton
var _sfx: HSlider
var _music: HSlider
var _port: SpinBox
var _message: Label
var _content: VBoxContainer
var _focus_controls: Array[Control] = []


func _ready() -> void:
	_content = %Content
	_mirror = CheckButton.new()
	_mirror.text = "Mirror hands"
	_mirror.name = "MirrorHands"
	_content.add_child(_mirror)
	_focus_controls.append(_mirror)
	_description("For left-handed signing. Changes the tracker's camera input.")
	_sfx = _volume("Sound effects", "SfxVolume")
	_music = _volume("Music", "MusicVolume")
	_description("Sound is never required to play.")
	var heading: Label = Label.new()
	heading.text = "Tracker receive port"
	_content.add_child(heading)
	_port = SpinBox.new()
	_port.name = "TrackerPort"
	_port.min_value = 1024
	_port.max_value = 65535
	_port.step = 1
	_port.allow_greater = false
	_port.allow_lesser = false
	_content.add_child(_port)
	_focus_controls.append(_port.get_line_edit())
	_description(
		(
			"Use the same --game-port when starting the tracker. Control stays on port 47801. "
			+ "Changing the port disconnects the tracker until it sends to the new port."
		)
	)
	_message = %Message
	%Apply.pressed.connect(_apply)
	%Back.pressed.connect(close)
	_focus_controls.append(%Apply)
	_focus_controls.append(%Back)
	_link_focus()
	EventBus.save_completed.connect(_saved)
	EventBus.save_failed.connect(_save_failed)
	hide()


func _exit_tree() -> void:
	EventBus.save_completed.disconnect(_saved)
	EventBus.save_failed.disconnect(_save_failed)


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func open() -> void:
	var values: Dictionary = Game.get_settings()
	_mirror.button_pressed = values["mirror_hands"]
	_sfx.value = float(values["sfx_volume"]) * 100.0
	_music.value = float(values["music_volume"]) * 100.0
	_port.value = values["tracker_port"]
	_message.text = Game.get_settings_error()
	show()
	_mirror.grab_focus()
	%Scroll.scroll_vertical = 0


func close() -> void:
	hide()
	closed.emit()


func _apply() -> void:
	_port.apply()
	var accepted: bool = (
		Game
		. set_settings(
			{
				"mirror_hands": _mirror.button_pressed,
				"sfx_volume": _sfx.value / 100.0,
				"music_volume": _music.value / 100.0,
				"tracker_port": int(_port.value),
			}
		)
	)
	_message.text = "Applied. Saving..." if accepted else Game.get_settings_error()
	if accepted and Game.get_save_status()["read_only"]:
		_message.text = (
			"Applied for this run. Saving is unavailable: " + Game.get_save_status()["message"]
		)
	if not accepted and _message.text.is_empty():
		_message.text = "Settings are unavailable because no profile is open."


func _saved() -> void:
	if visible and _message.text == "Applied. Saving...":
		_message.text = "Settings saved."


func _save_failed(reason: String) -> void:
	if visible:
		_message.text = "Applied for this run, but could not save. " + reason


func _volume(title: String, node_name: String) -> HSlider:
	var label: Label = Label.new()
	_content.add_child(label)
	var slider: HSlider = HSlider.new()
	slider.name = node_name
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 1
	slider.custom_minimum_size.y = 34
	slider.focus_mode = Control.FOCUS_ALL
	_content.add_child(slider)
	slider.value_changed.connect(
		func(value: float) -> void:
			label.text = "%s: %s" % [title, "Muted" if is_zero_approx(value) else "%d%%" % value]
	)
	slider.value_changed.emit(slider.value)
	_focus_controls.append(slider)
	return slider


func _description(text: String) -> void:
	var label: Label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.theme_type_variation = &"FinePrint"
	label.add_theme_font_size_override("font_size", 16)
	_content.add_child(label)


func _link_focus() -> void:
	for index: int in _focus_controls.size():
		var control: Control = _focus_controls[index]
		control.focus_next = control.get_path_to(
			_focus_controls[(index + 1) % _focus_controls.size()]
		)
		control.focus_previous = control.get_path_to(_focus_controls[index - 1])
		if %Scroll.is_ancestor_of(control):
			control.focus_entered.connect(func() -> void: %Scroll.ensure_control_visible(control))
