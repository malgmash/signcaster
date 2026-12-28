extends TextureRect
## The prototype's radial spell-color sample. Input is cosmetic data only.

const Appearance = preload("res://skins/wizard/scripts/wizard_appearance.gd")


func _init() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_equipment(equipped: Dictionary) -> void:
	var colors: PackedColorArray = Appearance.spell_colors(equipped)
	var gradient: Gradient = Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.3, 0.5, 0.65, 1.0])
	gradient.colors = PackedColorArray(
		[Color.WHITE, colors[0], colors[1], Color(colors[1], 0.25), Color(colors[1], 0.0)]
	)
	var radial: GradientTexture2D = GradientTexture2D.new()
	radial.width = 128
	radial.height = 128
	radial.fill = GradientTexture2D.FILL_RADIAL
	radial.fill_from = Vector2(0.5, 0.5)
	radial.fill_to = Vector2(1, 0.5)
	radial.gradient = gradient
	texture = radial
