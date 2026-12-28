extends Control
## Layered character exported from the supplied prototype. No game rules live here.

const BODY: Texture2D = preload("res://skins/menu/art/wizard.svg")
const HAT: Texture2D = preload("res://skins/menu/art/wizard_hat.svg")
const TIP: Texture2D = preload("res://skins/menu/art/wizard_wand_tip.svg")

var body: TextureRect
var hat: TextureRect
var tip: TextureRect
var equipment: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	body = _layer(BODY)
	hat = _layer(HAT)
	tip = _layer(TIP)
	resized.connect(_layout)
	_layout()


func apply_equipment(equipped: Dictionary) -> void:
	equipment = equipped.duplicate()


func reset_pose() -> void:
	rotation = 0.0
	hat.position = Vector2.ZERO
	hat.rotation = 0.0
	hat.modulate.a = 1.0
	tip.scale = Vector2.ONE


func _layout() -> void:
	for layer: TextureRect in [body, hat, tip]:
		layer.size = size
	hat.pivot_offset = size * Vector2(63.0 / 130.0, 68.0 / 190.0)
	tip.pivot_offset = size * Vector2(123.0 / 130.0, 78.0 / 190.0)
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2(size.x * 0.48, size.y * 0.97), 0.0, Vector2(1, 0.2))
	draw_circle(Vector2.ZERO, size.x * 0.31, Color(0, 0, 0, 0.22))
	draw_set_transform(Vector2.ZERO)


func _layer(texture: Texture2D) -> TextureRect:
	var layer: TextureRect = TextureRect.new()
	layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.texture = texture
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(layer)
	return layer
