extends "res://ui/memory_bubble.gd"
## Prototype styling around the shared bubble's fade and pause behavior.

const Style = preload("res://skins/qb/scripts/qb_style.gd")


func _ready() -> void:
	card_size = Vector2(64, 84)
	custom_minimum_size.x = 230
	var surface: StyleBoxFlat = Style.box(Color.WHITE, 26)
	surface.content_margin_left = 22
	surface.content_margin_right = 22
	surface.content_margin_top = 40
	surface.content_margin_bottom = 18
	surface.shadow_color = Color(0, 0, 0, 0.4)
	surface.shadow_size = 14
	surface.shadow_offset = Vector2(0, 10)
	add_theme_stylebox_override("panel", surface)
	Style.display(_word, 70)
	resized.connect(_place)
	_place()


func show_word(word: String) -> void:
	super.show_word(word)
	size = Vector2.ZERO
	queue_redraw()


func replace_with_signs(word: String) -> void:
	super.replace_with_signs(word)
	for card: Control in _signs.get_children():
		Style.sign_card(card, card_size)
	size = Vector2.ZERO
	queue_redraw()


func _place() -> void:
	position = Vector2(100, (390 if get_meta("text_scale", 1.0) > 1.0 else 348) - size.y)
	queue_redraw()


func _draw() -> void:
	draw_circle(Vector2(139, size.y + 15), 9, Color.WHITE)
	draw_circle(Vector2(155, size.y + 35), 5, Color.WHITE)
	var caption: String = "SIGN THE WORD" if _word.visible else "READ THE SIGNS"
	draw_string(get_theme_default_font(), Vector2(22, 27), caption, 0, -1, 12, Color("6b7290"))
