extends Control
## Independent decorative rigs follow the original CSS tracks on one clock per scene.

const Motion = preload("res://skins/menu/menu_motion.gd")
const WizardCharacter = preload("res://skins/wizard/scripts/wizard_character.gd")
const ART: String = "res://skins/menu/art/"

@export_enum("Title", "QB card", "Wizard card") var scene: int = 0

var elapsed: float = 0.0
var _parts: Dictionary = {}
var _origins: Dictionary = {}
var _wizard_art: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if scene == 0:
		_qb(Vector2(190, 660), 130)
		_defender(Vector2(70, 664), 135, true)
		_wizard(Vector2(965, 660), 125)
		_monster(Vector2(828, 664), 140)
		_effect(
			"flight",
			preload("res://skins/qb/art/concept_football.svg"),
			Vector2(236, 474),
			Vector2(26, 16.9)
		)
		_effect(
			"pow", load(ART + "impact.svg"), Vector2(-34, 0), Vector2(90, 90), _parts["qb_root"]
		)
		_parts["pow"].position.y = _parts["qb_body"].size.y * 0.26
		_origins["pow"] = _parts["pow"].position
		_effect("zap", _zap_texture(), Vector2(-15, -22), Vector2(170, 170), _parts["monster_root"])
	elif scene == 1:
		_qb(Vector2(70, 254), 120)
		_defender(Vector2(250, 258), 125, false)
	else:
		_wizard(Vector2(56, 256), 120)
		_monster(Vector2(240, 262), 175)
	set_time(0.0)


func _process(delta: float) -> void:
	if get_meta("reduce_motion", false):
		return
	if is_visible_in_tree():
		set_time(elapsed + delta)


func set_time(seconds: float) -> void:
	elapsed = seconds
	if scene == 0:
		_title_pose()
	elif scene == 1:
		_pose("qb_body", "idle", elapsed / 2.4)
		_pose("defender_body", "lunge", elapsed / 3.2)
	else:
		_pose("wizard_body", "idle", elapsed / 2.8)
		_pose("monster_hop", "hop", elapsed / 1.6)
		_parts["wizard_tip"].scale = Vector2.ONE * (1.15 - 0.15 * cos(elapsed * TAU / 1.6))
	queue_redraw()


func _title_pose() -> void:
	var qb_phase: float = elapsed / 7.0
	for pair: Array in [
		["qb_root", "qbX"],
		["qb_body", "qbBody"],
		["qb_arm", "qbArm"],
		["qb_ball", "heldBall"],
		["flight", "titleBall"],
		["pow", "powBurst"],
		["defender_root", "defX"],
		["defender_body", "defBody"],
		["defender_flip", "defFace"]
	]:
		_pose(pair[0], pair[1], qb_phase)
	var wizard_phase: float = elapsed / 8.0
	for pair: Array in [
		["wizard_root", "wizX"],
		["wizard_body", "wizBody"],
		["wizard_hat", "wizHat"],
		["wizard_tip", "wizWand"],
		["monster_root", "monX"],
		["monster_body", "monBody"],
		["zap", "zapBurst"]
	]:
		_pose(pair[0], pair[1], wizard_phase)
	_pose("monster_hop", "hop", elapsed / 0.5)


func _pose(part: String, track: String, progress: float) -> void:
	Motion.apply(_parts[part], track, progress)
	_parts[part].position += _origins.get(part, Vector2.ZERO)


func _rig(id: String, ground: Vector2, dimensions: Vector2) -> Control:
	var root: Control = _control(self, dimensions)
	root.position = ground - Vector2(0, dimensions.y)
	_origins[id + "_root"] = root.position
	_parts[id + "_root"] = root
	var body: Control = _control(root, dimensions)
	body.pivot_offset = dimensions * Vector2(0.5, 0.96)
	_parts[id + "_body"] = body
	return body


func _qb(ground: Vector2, width: float) -> void:
	var dimensions: Vector2 = Vector2(width, width * 170.0 / 120.0)
	var body: Control = _rig("qb", ground, dimensions)
	_layer(body, "qb", dimensions)
	var arm: TextureRect = _layer(body, "qb_throw_arm", dimensions)
	arm.pivot_offset = Vector2(46.5, 76.5) * width / 120.0
	_parts["qb_arm"] = arm
	var ball: TextureRect = _layer(arm, "qb_ball", dimensions)
	ball.visible = scene == 0
	_parts["qb_ball"] = ball


func _defender(ground: Vector2, width: float, plain: bool) -> void:
	var dimensions: Vector2 = Vector2(width, width * 160.0 / 130.0)
	var body: Control = _rig("defender", ground, dimensions)
	var flip: Control = _control(body, dimensions)
	flip.pivot_offset = dimensions / 2.0
	_parts["defender_flip"] = flip
	_layer(flip, "defender_plain" if plain else "defender", dimensions)


func _wizard(ground: Vector2, width: float) -> void:
	var dimensions: Vector2 = Vector2(width, width * 190.0 / 130.0)
	var body: Control = _rig("wizard", ground, dimensions)
	_wizard_art = WizardCharacter.new()
	_wizard_art.size = dimensions
	body.add_child(_wizard_art)
	var hat: TextureRect = _wizard_art.hat
	hat.pivot_offset = Vector2(63, 74) * width / 130.0
	_parts["wizard_hat"] = hat
	var tip: TextureRect = _wizard_art.tip
	tip.pivot_offset = Vector2(123, 78) * width / 130.0
	_parts["wizard_tip"] = tip


func set_wizard_equipment(equipped: Dictionary) -> void:
	if is_instance_valid(_wizard_art):
		_wizard_art.apply_equipment(equipped)


func _monster(ground: Vector2, width: float) -> void:
	var dimensions: Vector2 = Vector2.ONE * width
	var body: Control = _rig("monster", ground, dimensions)
	body.pivot_offset = dimensions * Vector2(0.5, 0.6)
	var hop: Control = _control(body, dimensions)
	hop.pivot_offset = dimensions * Vector2(0.5, 1.0)
	_parts["monster_hop"] = hop
	_layer(hop, "monster", dimensions)


func _control(parent: Node, dimensions: Vector2) -> Control:
	var control: Control = Control.new()
	control.size = dimensions
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(control)
	return control


func _layer(parent: Node, file: String, dimensions: Vector2) -> TextureRect:
	var picture: TextureRect = TextureRect.new()
	picture.texture = load(ART + file + ".svg")
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.size = dimensions
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(picture)
	return picture


func _effect(
	id: String, texture: Texture2D, origin: Vector2, dimensions: Vector2, parent: Node = self
) -> void:
	var picture: TextureRect = TextureRect.new()
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.size = dimensions
	picture.position = origin
	picture.pivot_offset = dimensions / 2.0
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(picture)
	_parts[id] = picture
	_origins[id] = origin


func _zap_texture() -> GradientTexture2D:
	var gradient: Gradient = Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.1, 0.32, 0.64, 1.0])
	gradient.colors = PackedColorArray(
		[
			Color(1, 0.96, 0.745, 0.95),
			Color(1, 0.96, 0.745, 0.95),
			Color(0.753, 0.482, 1, 0.6),
			Color(0.753, 0.482, 1, 0),
			Color.TRANSPARENT
		]
	)
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 170
	texture.height = 170
	return texture


func _draw() -> void:
	for id: String in ["qb", "defender", "wizard", "monster"]:
		if not _parts.has(id + "_root"):
			continue
		var rig: Control = _parts[id + "_root"]
		draw_set_transform(
			rig.position + Vector2(rig.size.x * 0.5, rig.size.y - 2),
			0.0,
			Vector2(rig.size.x * 0.32, 6.0)
		)
		draw_circle(Vector2.ZERO, 1.0, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO)
