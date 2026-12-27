extends Node2D
## A placeholder player: a jersey-colored circle with a trim ring and a number.
## Real art replaces this later. Our league is made up: no real team colors with logos or names.

const TRIM_WIDTH: float = 3.0
const NUMBER_FONT_SIZE: int = 16
const Appearance = preload("res://skins/qb/scripts/qb_appearance.gd")

@export var jersey_color: Color = Color.WHITE:
	set(value):
		jersey_color = value
		queue_redraw()
@export var trim_color: Color = Color.WHITE:
	set(value):
		trim_color = value
		queue_redraw()
@export var number: int = 0:
	set(value):
		number = value
		queue_redraw()
@export var radius: float = 22.0:
	set(value):
		radius = value
		queue_redraw()

var _wearing_equipment: bool = false
var _helmet_color: Color = Color.WHITE
var _cleats_color: Color = Color.BLACK


## Applies only the visible helmet, jersey and cleats to this placeholder player.
func apply_equipment(equipped: Dictionary) -> void:
	_wearing_equipment = true
	jersey_color = Appearance.jersey_color(str(equipped.get("jersey", "")))
	_helmet_color = Appearance.helmet_color(str(equipped.get("helmet", "")))
	_cleats_color = Appearance.cleats_color(str(equipped.get("cleats", "")))
	queue_redraw()


func _draw() -> void:
	if _wearing_equipment:
		for x: float in [-0.75, 0.25]:
			draw_rect(Rect2(Vector2(x, 0.8) * radius, Vector2(0.5, 0.45) * radius), _cleats_color)
	draw_circle(Vector2.ZERO, radius + TRIM_WIDTH, trim_color)
	draw_circle(Vector2.ZERO, radius, jersey_color)
	if _wearing_equipment:
		var head: Vector2 = Vector2(0, -radius * 0.75)
		draw_circle(head, radius * 0.52, _helmet_color)
		draw_line(
			head + Vector2(-0.35, 0.08) * radius,
			head + Vector2(0.35, 0.08) * radius,
			Appearance.DARK,
			2.0
		)
	var font: Font = ThemeDB.fallback_font
	var text: String = str(number)
	var text_size: Vector2 = font.get_string_size(
		text, HORIZONTAL_ALIGNMENT_LEFT, -1, NUMBER_FONT_SIZE
	)
	var baseline: Vector2 = Vector2(-text_size.x / 2.0, text_size.y / 4.0)
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, NUMBER_FONT_SIZE, trim_color)
