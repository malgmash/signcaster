extends Control
## The prototype's forest preview, supplied equipment and spell colors.

const Character = preload("res://skins/wizard/scripts/wizard_character.gd")
const Backdrop = preload("res://skins/menu/menu_backdrop.gd")
const Orb = preload("res://skins/wizard/scripts/spell_orb.gd")
const PLAYER_SIZE: Vector2 = Vector2(170, 170 * 190.0 / 130.0)

var _player: Control
var _backdrop: ColorRect
var _orb: TextureRect
var _equipped: Dictionary = {}
var _elapsed: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_backdrop = Backdrop.new()
	_backdrop.world = 2
	_backdrop.moving = false
	_backdrop.corner_radius = 22
	add_child(_backdrop)
	_player = Character.new()
	add_child(_player)
	_orb = Orb.new()
	_orb.size = Vector2(88, 88)
	add_child(_orb)
	resized.connect(_layout)
	_layout()
	set_equipment(_equipped)


func _process(delta: float) -> void:
	if get_meta("reduce_motion", false):
		return
	if not is_visible_in_tree():
		return
	_elapsed += delta
	_orb.position.y = 38 - 6 * sin(_elapsed * TAU / 2.0)


func set_equipment(equipped: Dictionary) -> void:
	_equipped = equipped.duplicate()
	if not is_instance_valid(_player):
		return
	_player.apply_equipment(_equipped)
	_orb.set_equipment(_equipped)


func _layout() -> void:
	_backdrop.size = size
	_player.size = PLAYER_SIZE
	_player.position = Vector2((size.x - PLAYER_SIZE.x) / 2.0, size.y - PLAYER_SIZE.y - 18)
	_player.pivot_offset = PLAYER_SIZE * Vector2(0.5, 0.9)
	_orb.position = Vector2(size.x - 104, 38)
