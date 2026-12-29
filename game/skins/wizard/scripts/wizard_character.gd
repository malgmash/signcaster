extends Control
## Layered character exported from the supplied prototype. No game rules live here.

const Appearance = preload("res://skins/wizard/scripts/wizard_appearance.gd")

var body: TextureRect
var hat: TextureRect
var tip: TextureRect
var wand: TextureRect
var boots: TextureRect
var pet: TextureRect
var equipment: Dictionary = {}
var _elapsed: float = 0.0
var _paused: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	boots = _layer(Appearance.BOOTS)
	body = _layer(Appearance.BODY)
	wand = _layer(Appearance.WAND)
	hat = _layer(Appearance.HAT)
	tip = _layer(Appearance.TIP)
	pet = _layer(Appearance.PET)
	resized.connect(_layout)
	_layout()
	apply_equipment(equipment)


func _process(delta: float) -> void:
	if get_meta("reduce_motion", false):
		return
	if _paused or not is_visible_in_tree() or not pet.visible:
		return
	_elapsed += delta
	pet.position.y = size.y * 0.38 - 6 * sin(_elapsed * TAU / 2.6)


func apply_equipment(equipped: Dictionary) -> void:
	equipment = equipped.duplicate()
	if not is_instance_valid(body):
		return
	body.texture = (
		Appearance.GALAXY if equipped.get("robe") == "wizard.robe.galaxy" else Appearance.BODY
	)
	hat.texture = Appearance.MOON if equipped.get("hat") == "wizard.hat.moon" else Appearance.HAT
	var crystal: bool = equipped.get("wand") == "wizard.wand.crystal"
	wand.texture = Appearance.CRYSTAL if crystal else Appearance.WAND
	tip.texture = Appearance.CRYSTAL_TIP if crystal else Appearance.TIP
	boots.texture = (
		Appearance.SPARKLE_BOOTS
		if equipped.get("boots") == "wizard.boots.sparkle"
		else Appearance.BOOTS
	)
	pet.visible = equipped.get("pet") == "wizard.pet.baby_dragon"


func set_paused(paused: bool) -> void:
	_paused = paused


func reset_pose() -> void:
	rotation = 0.0
	hat.position = Vector2.ZERO
	hat.rotation = 0.0
	hat.modulate.a = 1.0
	tip.scale = Vector2.ONE


func _layout() -> void:
	for layer: TextureRect in [boots, body, wand, hat, tip]:
		layer.size = size
	pet.size = Vector2.ONE * size.x * 0.365
	pet.position = Vector2(-size.x * 0.25, size.y * 0.38)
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
