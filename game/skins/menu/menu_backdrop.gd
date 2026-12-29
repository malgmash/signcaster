extends ColorRect
## The prototype's moving stadium and forest, rendered without external assets or requests.

const BackdropShader: Shader = preload("res://skins/menu/menu_backdrop.gdshader")
const BACK: Texture2D = preload("res://skins/menu/art/trees_back.svg")
const FRONT: Texture2D = preload("res://skins/menu/art/trees_front.svg")
const FOREST: Texture2D = preload("res://skins/menu/art/forest.svg")

@export_enum("Both", "Stadium", "Forest") var world: int = 0
@export var moving: bool = true
@export var corner_radius: float = 0.0

var elapsed: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var surface: ShaderMaterial = ShaderMaterial.new()
	surface.shader = BackdropShader
	surface.set_shader_parameter("world", world)
	surface.set_shader_parameter("moving", moving)
	surface.set_shader_parameter("corner_radius", corner_radius)
	surface.set_shader_parameter("trees_back", BACK)
	surface.set_shader_parameter("trees_front", FRONT)
	surface.set_shader_parameter("forest", FOREST)
	material = surface
	resized.connect(_resize)
	_resize()


func _process(delta: float) -> void:
	if get_meta("reduce_motion", false):
		return
	if not is_visible_in_tree():
		return
	elapsed += delta
	material.set_shader_parameter("elapsed", elapsed)


func _resize() -> void:
	material.set_shader_parameter("panel_size", size)
