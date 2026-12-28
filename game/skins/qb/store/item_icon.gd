extends Control
## Catalog thumbnails use the supplied prototype art until a final catalog image exists.

const ConceptPlayer = preload("res://skins/qb/scripts/concept_player.gd")
const GLOW: Texture2D = preload("res://skins/qb/art/concept_football_glow.svg")
const FOOTBALL: Texture2D = preload("res://skins/qb/art/concept_football.svg")
const STADIUM: Texture2D = preload("res://skins/qb/art/concept_stadium.svg")
const PLAYER_SIZE: Vector2 = Vector2(64, 64 * 170.0 / 120.0)

var _item: Dictionary = {}
var _player: Control
var _picture: TextureRect


func _init() -> void:
	custom_minimum_size = Vector2(72, 104)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_player = ConceptPlayer.new()
	_player.size = PLAYER_SIZE
	add_child(_player)
	_picture = TextureRect.new()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_picture)
	resized.connect(_layout)
	_layout()
	set_item(_item)


func set_item(item: Dictionary) -> void:
	_item = item
	if not is_instance_valid(_picture):
		return
	_player.hide()
	_picture.show()
	_picture.modulate = Color.WHITE
	var path: String = str(item.get("art", ""))
	if ResourceLoader.exists(path):
		_picture.texture = load(path) as Texture2D
	else:
		_set_fallback()
	queue_redraw()


func _set_fallback() -> void:
	var item_id: String = _item.get("id", "")
	match _item.get("slot", ""):
		"football":
			_picture.texture = GLOW if item_id == "qb.football.glow" else FOOTBALL
		"stadium":
			_picture.texture = STADIUM
			_picture.modulate = Color("a5b4d8") if item_id == "qb.stadium.night" else Color.WHITE
		_:
			_picture.hide()
			_player.show()
			_player.apply_equipment({_item.get("slot", ""): item_id})
			_player.rotation = -0.15 if item_id == "qb.celebration.victory_dance" else 0.0


func _layout() -> void:
	_player.position = (size - PLAYER_SIZE) / 2.0
	_player.pivot_offset = PLAYER_SIZE / 2.0
	queue_redraw()


func _draw() -> void:
	if _item.get("id") == "qb.football.glow":
		draw_circle(size / 2.0, 31, Color(0.5, 1, 0.7, 0.12))
