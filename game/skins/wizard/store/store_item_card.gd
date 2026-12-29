extends Control
## Prototype card: hover/focus previews; activation is handled by the store controller.

signal selected(item_id: String)
signal action_requested(item_id: String)

const Accessibility = preload("res://ui/accessibility.gd")
const ItemIcon = preload("res://skins/wizard/store/item_icon.gd")
const CardShader: Shader = preload("res://ui/concept_card.gdshader")
const ShadowShader: Shader = preload("res://ui/concept_card_shadow.gdshader")
const COIN: Texture2D = preload("res://ui/coin.svg")
const COMMON: Color = Color("9aa6b8")
const GOLD: Color = Color("ffcf4a")
const SUCCESS: Color = Color("34d27a")
const HOVER_SECONDS: float = 0.12
const HOVER_LIFT: float = -4.0
const SHADOW_MARGIN: float = 60.0

var _item: Dictionary = {}
var _balance: int = 0
var _confirmed: bool = false
var _button: Button
var _icon: Control
var _title: Label
var _slot: Label
var _price: Label
var _coin: TextureRect
var _chip: PanelContainer
var _surface: ShaderMaterial
var _shadow: ColorRect
var _lift: Tween
var _pointer_over: bool = false


func _ready() -> void:
	custom_minimum_size = Vector2(156, 206)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_button = Button.new()
	_button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_button.pressed.connect(func() -> void: action_requested.emit(str(_item["id"])))
	_button.mouse_entered.connect(_on_pointer.bind(true))
	_button.mouse_exited.connect(_on_pointer.bind(false))
	_button.focus_entered.connect(_on_focus)
	_button.focus_exited.connect(_animate_lift)
	add_child(_button)
	_build_surface()
	_build_contents()
	update_state(_item, _balance)


func update_state(item: Dictionary, balance: int = 0, confirmed: bool = false) -> void:
	_item = item
	_balance = balance
	_confirmed = confirmed
	if not is_instance_valid(_button):
		return
	_title.text = str(item.get("name", ""))
	_slot.text = str(item.get("slot", "")).replace("_", " ").to_upper()
	_icon.set_item(item)
	_icon.modulate = Color(1, 1, 1, 0.55) if not item.get("unlocked", true) else Color.WHITE
	_update_price()
	_update_border()
	_button.tooltip_text = "%s: %s" % [_title.text, _price.text]


func _build_surface() -> void:
	_shadow = ColorRect.new()
	_shadow.position = -Vector2.ONE * SHADOW_MARGIN
	_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shadow.show_behind_parent = true
	var shadow_material: ShaderMaterial = ShaderMaterial.new()
	shadow_material.shader = ShadowShader
	_shadow.material = shadow_material
	_shadow.hide()
	_button.add_child(_shadow)
	_button.resized.connect(_resize_shadow)
	var background: ColorRect = ColorRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.show_behind_parent = true
	_surface = ShaderMaterial.new()
	_surface.shader = CardShader
	background.material = _surface
	_button.add_child(background)
	_button.resized.connect(
		func() -> void: _surface.set_shader_parameter("panel_size", _button.size)
	)
	_slot = Label.new()
	_slot.position = Vector2(10, 8)
	_slot.add_theme_font_size_override("font_size", 10)
	_slot.add_theme_color_override("font_color", COMMON)
	_button.add_child(_slot)


func _build_contents() -> void:
	var rows: VBoxContainer = VBoxContainer.new()
	rows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rows.offset_left = 10
	rows.offset_right = -10
	rows.offset_top = 26
	rows.offset_bottom = -10
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation", 4)
	_button.add_child(rows)
	var thumbnail: CenterContainer = CenterContainer.new()
	thumbnail.custom_minimum_size.y = 104
	thumbnail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_child(thumbnail)
	_icon = ItemIcon.new()
	thumbnail.add_child(_icon)
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 15)
	rows.add_child(_title)
	_chip = PanelContainer.new()
	_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rows.add_child(_chip)
	var price_row: HBoxContainer = HBoxContainer.new()
	price_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price_row.add_theme_constant_override("separation", 5)
	_chip.add_child(price_row)
	_coin = TextureRect.new()
	_coin.texture = COIN
	_coin.custom_minimum_size = Vector2(16, 16)
	_coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price_row.add_child(_coin)
	_price = Label.new()
	_price.add_theme_font_size_override("font_size", 14)
	price_row.add_child(_price)


func _update_price() -> void:
	var price: int = int(_item.get("price", 0))
	var background: Color = Color(1, 1, 1, 0.1)
	var foreground: Color = Color("f4f6fb")
	_coin.hide()
	_chip.modulate = Color.WHITE
	if _item.get("equipped", false):
		_price.text = "✓ Equipped"
		background = Accessibility.good(self, SUCCESS)
		foreground = Color("06210f")
	elif _item.get("owned", false):
		_price.text = "Equip"
		background = Color(1, 1, 1, 0.22)
	elif not _item.get("unlocked", false):
		var rule: Dictionary = _item.get("unlock", {})
		_price.text = (
			"%d stars to unlock" % int(rule["stars"]) if rule.get("type") == "stars" else "Locked"
		)
	elif _confirmed:
		_price.text = "Tap again to buy"
		background = GOLD
		foreground = Color("141024")
	else:
		_coin.visible = price > 0
		_price.text = str(price) if price > 0 else "Free"
		if price > _balance:
			_chip.modulate.a = 0.5
	var pill: StyleBoxFlat = StyleBoxFlat.new()
	pill.bg_color = background
	pill.set_corner_radius_all(16)
	pill.content_margin_left = 12
	pill.content_margin_right = 12
	pill.content_margin_top = 4
	pill.content_margin_bottom = 4
	_chip.add_theme_stylebox_override("panel", pill)
	_price.add_theme_color_override("font_color", foreground)


func _update_border() -> void:
	if not is_instance_valid(_button):
		return
	var panel: StyleBoxFlat = StyleBoxFlat.new()
	panel.bg_color = Color.TRANSPARENT
	panel.border_color = Color(COMMON, 0.7)
	panel.set_border_width_all(2)
	panel.set_corner_radius_all(16)
	if _item.get("equipped", false):
		panel.border_color = Accessibility.good(self, SUCCESS)
		panel.set_border_width_all(3)
	_button.add_theme_stylebox_override("normal", panel)
	var hover: StyleBoxFlat = panel.duplicate()
	hover.border_color = COMMON
	if not _item.get("equipped", false):
		hover.border_color = Color("c3cedd")
	_button.add_theme_stylebox_override("hover", hover)
	_button.add_theme_stylebox_override("pressed", hover)
	var focus: StyleBoxFlat = panel.duplicate()
	focus.bg_color = Color.TRANSPARENT
	_button.add_theme_stylebox_override("focus", focus)
	_shadow.visible = (_pointer_over or _button.has_focus()) and not _item.get("equipped", false)


func _on_pointer(inside: bool) -> void:
	_pointer_over = inside
	if inside:
		selected.emit(str(_item["id"]))
	_animate_lift()


func _on_focus() -> void:
	selected.emit(str(_item["id"]))
	_animate_lift()


func _animate_lift() -> void:
	if _lift != null and _lift.is_valid():
		_lift.kill()
	if get_meta("reduce_motion", false):
		_button.position.y = 0.0
		return
	_lift = create_tween()
	var target: float = HOVER_LIFT if _pointer_over or _button.has_focus() else 0.0
	_shadow.visible = target != 0.0 and not _item.get("equipped", false)
	_lift.tween_property(_button, "position:y", target, HOVER_SECONDS)


func _resize_shadow() -> void:
	_shadow.size = _button.size + Vector2.ONE * SHADOW_MARGIN * 2.0
	_shadow.material.set_shader_parameter("card_size", _button.size)


func set_accessibility(_settings: Dictionary) -> void:
	_update_price()
	_update_border()
	_animate_lift()


func layout_text(factor: float) -> void:
	custom_minimum_size = Vector2(156, 206 + maxf(0.0, factor - 1.0) * 110)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_price.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rows: Control = _title.get_parent()
	rows.offset_top = 26 + maxf(0.0, factor - 1.0) * 16
	_chip.size_flags_horizontal = (
		Control.SIZE_EXPAND_FILL if factor > 1.0 else Control.SIZE_SHRINK_CENTER
	)
