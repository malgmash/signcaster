extends Control
## The supplied prototype QB, with original vector layers for each existing cosmetic.

const Appearance = preload("res://skins/qb/scripts/qb_appearance.gd")
const BODY: Texture2D = preload("res://skins/qb/art/concept_qb_body.svg")
const RETRO: Texture2D = preload("res://skins/qb/art/concept_qb_body_retro.svg")
const HELMET: Texture2D = preload("res://skins/qb/art/concept_qb_helmet.svg")
const GOLD: Texture2D = preload("res://skins/qb/art/concept_qb_helmet_gold.svg")
const CLEATS: Texture2D = preload("res://skins/qb/art/concept_qb_cleats.svg")
const LIGHTNING: Texture2D = preload("res://skins/qb/art/concept_qb_cleats_lightning.svg")
const BALL: Texture2D = preload("res://skins/qb/art/concept_qb_ball.svg")
const GLOW: Texture2D = preload("res://skins/qb/art/concept_qb_ball_glow.svg")
const HOME_GREEN: Color = Color("1f8a4c")

var jersey_color: Color = HOME_GREEN
var _equipped: Dictionary = {}
var _body: TextureRect
var _helmet: TextureRect
var _cleats: TextureRect
var _ball: TextureRect


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_body = _layer(BODY)
	_cleats = _layer(CLEATS)
	_helmet = _layer(HELMET)
	_ball = _layer(BALL)
	resized.connect(queue_redraw)
	apply_equipment(_equipped)


func apply_equipment(equipped: Dictionary) -> void:
	_equipped = equipped.duplicate()
	jersey_color = Appearance.RETRO if equipped.get("jersey") == "qb.jersey.retro" else HOME_GREEN
	if not is_instance_valid(_body):
		return
	_body.texture = RETRO if equipped.get("jersey") == "qb.jersey.retro" else BODY
	_helmet.texture = GOLD if equipped.get("helmet") == "qb.helmet.gold" else HELMET
	_cleats.texture = LIGHTNING if equipped.get("cleats") == "qb.cleats.lightning" else CLEATS
	_ball.texture = GLOW if equipped.get("football") == "qb.football.glow" else BALL
	queue_redraw()


func _layer(texture: Texture2D) -> TextureRect:
	var layer: TextureRect = TextureRect.new()
	layer.texture = texture
	layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layer)
	return layer


func _draw() -> void:
	if _equipped.get("football") == "qb.football.glow":
		var scale_factor: float = minf(size.x / 120.0, size.y / 170.0)
		draw_circle(Vector2(22, 25) * scale_factor, 17 * scale_factor, Color(0.5, 1, 0.7, 0.18))
