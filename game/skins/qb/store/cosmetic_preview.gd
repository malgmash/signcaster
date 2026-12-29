extends Control
## Prototype stadium and QB artwork, recolored only by the selected cosmetic preview.

const ConceptPlayer = preload("res://skins/qb/scripts/concept_player.gd")
const STADIUM: Texture2D = preload("res://skins/qb/art/concept_stadium.svg")
const RoundedPreview: Shader = preload("res://ui/rounded_preview.gdshader")
const PLAYER_WIDTH: float = 160.0
const PLAYER_ASPECT: float = 170.0 / 120.0
const PLAYER_BOTTOM: float = 18.0
const DANCE_SECONDS: float = 0.25

var _player: Control
var _equipped: Dictionary = {}
var _motion: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	var rounded: ShaderMaterial = ShaderMaterial.new()
	rounded.shader = RoundedPreview
	material = rounded
	_player = ConceptPlayer.new()
	add_child(_player)
	resized.connect(_layout_player)
	_layout_player()
	set_equipment(_equipped)


func set_equipment(equipped: Dictionary) -> void:
	_equipped = equipped.duplicate()
	if _motion != null and _motion.is_valid():
		_motion.kill()
	if is_instance_valid(_player):
		_player.rotation = 0.0
		_player.apply_equipment(_equipped)
		if (
			_equipped.get("celebration") == "qb.celebration.victory_dance"
			and not get_meta("reduce_motion", false)
		):
			_motion = create_tween().set_loops(2)
			_motion.tween_property(_player, "rotation", -0.18, DANCE_SECONDS)
			_motion.tween_property(_player, "rotation", 0.18, DANCE_SECONDS)
			_motion.tween_property(_player, "rotation", 0.0, DANCE_SECONDS)
	queue_redraw()


func _layout_player() -> void:
	material.set_shader_parameter("panel_size", size)
	_player.size = Vector2(PLAYER_WIDTH, PLAYER_WIDTH * PLAYER_ASPECT)
	_player.position = Vector2(
		(size.x - _player.size.x) / 2.0, size.y - _player.size.y - PLAYER_BOTTOM
	)
	_player.pivot_offset = Vector2(_player.size.x / 2.0, _player.size.y - PLAYER_BOTTOM)
	queue_redraw()


func _draw() -> void:
	var tint: Color = (
		Color("a5b4d8") if _equipped.get("stadium") == "qb.stadium.night" else Color.WHITE
	)
	draw_texture_rect(STADIUM, Rect2(Vector2.ZERO, size), false, tint)


func set_accessibility(settings: Dictionary) -> void:
	if settings.get("reduce_motion", false) and _motion != null and _motion.is_valid():
		_motion.kill()
		_player.rotation = 0.0
