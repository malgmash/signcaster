extends Control
## A visual study countdown. Its tween is paused with the engine, never advances play.

const Style = preload("res://skins/qb/scripts/qb_style.gd")

var seconds: float = 0.0
var remaining: float = 0.0:
	set(value):
		remaining = value
		queue_redraw()


func _draw() -> void:
	var center: Vector2 = size / 2.0
	draw_arc(center, 28, 0, TAU, 64, Color(1, 1, 1, 0.15), 6, true)
	var ratio: float = remaining / seconds if seconds > 0.0 else 1.0
	if ratio > 0.0:
		draw_arc(center, 28, -PI / 2.0, -PI / 2.0 + TAU * ratio, 64, Style.GOLD, 6, true)
	var caption: String = str(ceili(remaining)) if seconds > 0.0 else "GO"
	var width: float = Style.DISPLAY.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	draw_string(Style.DISPLAY, center + Vector2(-width / 2.0, 10), caption, 0, -1, 28)
