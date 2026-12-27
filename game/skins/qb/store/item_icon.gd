extends Control
## Procedural fallback thumbnails. Reviewed final cosmetic art can replace the catalog paths later.

const Appearance = preload("res://skins/qb/scripts/qb_appearance.gd")
const ICON_SIZE: float = 80.0

var _item: Dictionary = {}
var _texture: Texture2D


func _init() -> void:
	custom_minimum_size = Vector2(72, 72)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_item(item: Dictionary) -> void:
	_item = item
	_texture = null
	var path: String = str(item.get("art", ""))
	if ResourceLoader.exists(path):
		_texture = load(path) as Texture2D
	queue_redraw()


func _draw() -> void:
	if _texture != null:
		draw_texture_rect(_texture, Rect2(Vector2.ZERO, size), false)
		return
	var scale_factor: float = minf(size.x, size.y) / ICON_SIZE
	draw_set_transform(size / 2.0, 0.0, Vector2.ONE * scale_factor)
	var item_id: String = _item.get("id", "")
	match _item.get("slot", ""):
		"helmet":
			draw_circle(Vector2(0, -3), 25, Appearance.helmet_color(item_id))
			draw_rect(Rect2(-24, 0, 50, 17), Appearance.DARK)
			draw_line(Vector2(-20, 5), Vector2(28, 5), Appearance.CREAM, 4.0)
			draw_line(Vector2(26, 3), Vector2(26, 22), Appearance.CREAM, 4.0)
		"jersey":
			var outline: PackedVector2Array = [
				Vector2(-13, -27),
				Vector2(-32, -16),
				Vector2(-25, 0),
				Vector2(-17, -4),
				Vector2(-17, 28),
				Vector2(17, 28),
				Vector2(17, -4),
				Vector2(25, 0),
				Vector2(32, -16),
				Vector2(13, -27)
			]
			draw_colored_polygon(outline, Appearance.jersey_color(item_id))
			draw_string(
				ThemeDB.fallback_font,
				Vector2(-8, 14),
				"7",
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				28,
				Appearance.CREAM
			)
		"cleats":
			draw_colored_polygon(
				PackedVector2Array(
					[
						Vector2(-28, -16),
						Vector2(-8, -16),
						Vector2(-5, 2),
						Vector2(29, 13),
						Vector2(29, 24),
						Vector2(-28, 24)
					]
				),
				Appearance.cleats_color(item_id).lightened(0.15)
			)
			for x: int in [-18, -4, 10, 24]:
				draw_line(Vector2(x, 24), Vector2(x, 29), Appearance.CREAM, 3.0)
		"football":
			draw_set_transform(size / 2.0, -0.4, Vector2(1.35, 0.8) * scale_factor)
			if item_id == "qb.football.glow":
				draw_circle(Vector2.ZERO, 29, Color(0.5, 1, 0.7, 0.2))
			draw_circle(Vector2.ZERO, 23, Appearance.football_color(item_id))
			draw_line(Vector2(-12, 0), Vector2(12, 0), Appearance.CREAM, 2.0)
			for x: int in [-8, 0, 8]:
				draw_line(Vector2(x, -5), Vector2(x, 5), Appearance.CREAM, 2.0)
		"stadium":
			draw_rect(Rect2(-33, -22, 66, 48), Appearance.stadium_color(item_id))
			for x: int in [-20, 0, 20]:
				draw_line(Vector2(x, -18), Vector2(x, 22), Appearance.CREAM, 1.0)
			draw_rect(
				Rect2(-34, -29, 68, 6),
				Appearance.GOLD if item_id == "qb.stadium.night" else Appearance.CREAM
			)
		"celebration":
			_draw_celebration(item_id)


func _draw_celebration(item_id: String) -> void:
	var dancing: bool = item_id == "qb.celebration.victory_dance"
	draw_circle(Vector2(0, -22), 8, Appearance.GOLD)
	draw_line(Vector2(0, -12), Vector2(0, 12), Appearance.CREAM, 5.0)
	draw_line(Vector2.ZERO, Vector2(-22, -18 if dancing else 8), Appearance.GOLD, 4.0)
	draw_line(Vector2.ZERO, Vector2(22, -18), Appearance.GOLD, 4.0)
	draw_line(Vector2(0, 10), Vector2(-15, 29), Appearance.CREAM, 4.0)
	draw_line(Vector2(0, 10), Vector2(20, 21 if dancing else 29), Appearance.CREAM, 4.0)
	if not dancing:
		draw_circle(Vector2(23, 27), 7, Appearance.LEATHER)
