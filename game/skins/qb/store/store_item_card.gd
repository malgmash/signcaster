extends PanelContainer
## One catalog card. The locker room owns purchases and selection.

signal selected(item_id: String)
signal action_requested(item_id: String)

const ItemIcon = preload("res://skins/qb/store/item_icon.gd")

var _item: Dictionary = {}
var _select: Button
var _action: Button
var _icon: Control
var _title: Label
var _price: Label


func _ready() -> void:
	custom_minimum_size = Vector2(218, 174)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	add_child(rows)
	_select = Button.new()
	_select.custom_minimum_size.y = 106
	_select.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_select.text = ""
	_select.pressed.connect(func() -> void: selected.emit(str(_item["id"])))
	rows.add_child(_select)
	var contents: HBoxContainer = HBoxContainer.new()
	contents.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	contents.offset_left = 8
	contents.offset_right = -8
	contents.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_select.add_child(contents)
	_icon = ItemIcon.new()
	contents.add_child(_icon)
	var details: VBoxContainer = VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.alignment = BoxContainer.ALIGNMENT_CENTER
	details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contents.add_child(details)
	_title = Label.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	details.add_child(_title)
	_price = Label.new()
	_price.add_theme_font_size_override("font_size", 16)
	_price.add_theme_color_override("font_color", Color("f3cd6b"))
	_price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	details.add_child(_price)
	_action = Button.new()
	_action.custom_minimum_size.y = 40
	_action.pressed.connect(func() -> void: action_requested.emit(str(_item["id"])))
	rows.add_child(_action)
	update_state(_item)


func update_state(item: Dictionary) -> void:
	_item = item
	if not is_instance_valid(_select):
		return
	_title.text = str(item.get("name", ""))
	var price: int = int(item.get("price", 0))
	_price.text = "● %d coins" % price if price > 0 else "Included"
	_icon.set_item(item)
	_action.disabled = bool(item.get("equipped", false))
	if item.get("equipped", false):
		_action.text = "Equipped"
	elif item.get("owned", false):
		_action.text = "Equip"
	elif not item.get("unlocked", false):
		var rule: Dictionary = item.get("unlock", {})
		_action.text = (
			"Unlocks at %d stars" % int(rule["stars"])
			if rule.get("type") == "stars"
			else "Locked by progress"
		)
	else:
		_action.text = "Buy"
	tooltip_text = "%s: %s" % [item.get("name", ""), _action.text]


func set_selected(selected_now: bool) -> void:
	var panel: StyleBoxFlat = StyleBoxFlat.new()
	panel.bg_color = Color("203b40") if selected_now else Color("18292f")
	panel.border_color = Color("f3cd6b") if selected_now else Color("355057")
	panel.set_border_width_all(2 if selected_now else 1)
	panel.set_corner_radius_all(10)
	panel.content_margin_left = 8
	panel.content_margin_right = 8
	panel.content_margin_top = 8
	panel.content_margin_bottom = 8
	add_theme_stylebox_override("panel", panel)
