extends RefCounted

const Accessibility = preload("res://ui/accessibility.gd")
## Presentation values from the supplied prototype, shared by Wizard views only.

const DISPLAY: Font = preload("res://skins/wizard/wizard_font.tres")
const PLACEHOLDER: Texture2D = preload("res://skins/wizard/art/sign_placeholder.svg")
const PRIMARY: Texture2D = preload("res://skins/wizard/art/primary_button.svg")
const GOLD: Color = Color("ffcf4a")
const OK: Color = Color("3be08a")
const BAD: Color = Color("ff657a")
const MUTED: Color = Color("aab3c8")
const PANEL: Color = Color(0.035, 0.055, 0.11, 0.92)
const LINE: Color = Color(1, 1, 1, 0.14)


static func box(color: Color, radius: int, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_border_width_all(2)
	style.border_color = border
	return style


static func sign_card(card: Control, dimensions: Vector2) -> void:
	card.custom_minimum_size = dimensions
	var surface: StyleBoxTexture = StyleBoxTexture.new()
	surface.texture = PLACEHOLDER
	surface.content_margin_left = 5
	surface.content_margin_right = 5
	surface.content_margin_bottom = 4
	card.add_theme_stylebox_override("panel", surface)
	card.get_node("Placeholder").add_theme_font_size_override("font_size", 10)
	card.get_node("Placeholder").add_theme_color_override("font_color", Color("7a83a6"))
	card.get_node("Corner").add_theme_color_override("font_color", Color("2a3150"))
	card.get_node("Corner").size_flags_vertical = Control.SIZE_FILL
	card.get_node("Corner").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.get_node("Placeholder").position.y = -10


static func display(label: Label, font_size: int) -> void:
	label.add_theme_font_override("font", DISPLAY)
	label.add_theme_font_size_override("font_size", font_size)


static func primary(button: Button) -> void:
	var surface: StyleBoxTexture = StyleBoxTexture.new()
	surface.texture = PRIMARY
	surface.content_margin_left = 16
	surface.content_margin_right = 16
	surface.content_margin_top = 10
	surface.content_margin_bottom = 10
	for state: String in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, surface)


static func good(node: Node) -> Color:
	return Accessibility.good(node, OK)


static func bad(node: Node) -> Color:
	return Accessibility.bad(node, BAD)
