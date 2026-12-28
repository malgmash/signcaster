extends "res://skins/qb/scripts/concept_player.gd"
## Separates the supplied throwing arm so the equipped player can release the football.

const FIELD_BODY: Texture2D = preload("res://skins/qb/art/field_body.svg")
const FIELD_RETRO: Texture2D = preload("res://skins/qb/art/field_body_retro.svg")
const ARM: Texture2D = preload("res://skins/menu/art/qb_throw_arm.svg")
const RETRO_ARM: Texture2D = preload("res://skins/qb/art/field_arm_retro.svg")

var arm: TextureRect


func _ready() -> void:
	super._ready()
	arm = _layer(ARM)
	arm.pivot_offset = Vector2(46.5, 76.5) * size.x / 120.0
	apply_equipment(_equipped)
	_ball.hide()


func apply_equipment(equipped: Dictionary) -> void:
	super.apply_equipment(equipped)
	if not is_instance_valid(arm):
		return
	var retro: bool = equipped.get("jersey") == "qb.jersey.retro"
	_body.texture = FIELD_RETRO if retro else FIELD_BODY
	arm.texture = RETRO_ARM if retro else ARM
