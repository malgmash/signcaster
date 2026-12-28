extends Control
## Supplied artwork previews; pending boots and dragon art are labeled in the shop.

const Character = preload("res://skins/wizard/scripts/wizard_character.gd")
const Appearance = preload("res://skins/wizard/scripts/wizard_appearance.gd")
const Orb = preload("res://skins/wizard/scripts/spell_orb.gd")
const PLAYER_SIZE: Vector2 = Vector2(66, 66 * 190.0 / 130.0)

var _item: Dictionary = {}
var _player: Control
var _orb: TextureRect
var _picture: TextureRect
var _none: Label


func _init() -> void:
	custom_minimum_size = Vector2(72, 104)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_player = Character.new()
	_player.size = PLAYER_SIZE
	add_child(_player)
	_orb = Orb.new()
	_orb.size = Vector2(72, 72)
	add_child(_orb)
	_picture = TextureRect.new()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_picture)
	_none = Label.new()
	_none.text = "None"
	_none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_none.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_none.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_none)
	resized.connect(_layout)
	_layout()
	set_item(_item)


func set_item(item: Dictionary) -> void:
	_item = item
	if not is_instance_valid(_picture):
		return
	_player.hide()
	_orb.hide()
	_picture.hide()
	_none.hide()
	var art_path: String = str(item.get("art", ""))
	if not art_path.is_empty() and ResourceLoader.exists(art_path):
		_picture.texture = load(art_path) as Texture2D
		_picture.show()
		return
	_set_fallback()


func _set_fallback() -> void:
	var item_id: String = str(_item.get("id", ""))
	var slot: String = str(_item.get("slot", ""))
	match slot:
		"spell_color":
			_orb.set_equipment({slot: item_id})
			_orb.show()
		"pet":
			if item_id == "wizard.pet.none":
				_none.show()
			else:
				_picture.texture = Appearance.PET
				_picture.show()
		_:
			_player.show()
			_player.apply_equipment({slot: item_id})


func _layout() -> void:
	_player.position = (size - PLAYER_SIZE) / 2.0
	_orb.position = (size - _orb.size) / 2.0
