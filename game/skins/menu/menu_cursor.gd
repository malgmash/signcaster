extends Control
## The prototype wand, short click sparks and smoke during pointer navigation.

const WAND: Texture2D = preload("res://skins/menu/art/wand.svg")
const CRYSTAL_WAND: Texture2D = preload("res://skins/wizard/art/cursor_crystal.svg")
const MAX_PARTICLES: int = 96
const SPARK_COUNT: int = 11
const TRAVEL_SECONDS: float = 0.7
const SMOKE_DELAY: float = 0.22
const SMOKE_TAIL: float = 0.26

var pointer_activation: bool = false
var busy: bool = false
var _wand_texture: Texture2D = WAND
var _tip_color: Color = Color("ffcf4a")
var _pointer: Vector2 = Vector2(-100, -100)
var _wand_visible: bool = false
var _elapsed: float = 0.0
var _click_time: float = -1.0
var _particles: Array[Dictionary] = []
var _smoking: bool = false
var _smoke_wait: float = 0.0
var _original_mouse_mode: Input.MouseMode
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _smoke: GradientTexture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_original_mouse_mode = Input.mouse_mode
	_random.seed = 7341
	_smoke = _smoke_texture()
	get_window().mouse_exited.connect(_release_pointer)
	get_window().focus_exited.connect(_release_pointer)


func _exit_tree() -> void:
	_release_pointer()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_pressed():
		pointer_activation = false
		_release_pointer()
	elif get_meta("reduce_motion", false):
		_release_pointer()
	elif event is InputEventMouseMotion:
		_pointer = get_global_transform_with_canvas().affine_inverse() * event.position
		_wand_visible = true
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	elif event is InputEventMouseButton and event.is_pressed():
		pointer_activation = true
		_pointer = get_global_transform_with_canvas().affine_inverse() * event.position
		_wand_visible = true
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		_click_time = _elapsed
		for _index: int in range(SPARK_COUNT):
			_spawn(false)


func travel(action: Callable) -> void:
	if busy:
		return
	if not pointer_activation or get_meta("reduce_motion", false):
		action.call()
		return
	busy = true
	var transition: Tween = create_tween()
	transition.tween_interval(SMOKE_DELAY)
	transition.tween_callback(func() -> void: _smoking = true)
	transition.tween_interval(TRAVEL_SECONDS - SMOKE_DELAY)
	transition.tween_callback(action)
	transition.tween_interval(SMOKE_TAIL)
	transition.tween_callback(_end_travel)


func _end_travel() -> void:
	_smoking = false
	busy = false


func _release_pointer() -> void:
	_wand_visible = false
	Input.mouse_mode = _original_mouse_mode
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	if _smoking:
		_smoke_wait -= delta
		if _smoke_wait <= 0.0:
			_spawn(true)
			_smoke_wait = 0.045
	for index: int in range(_particles.size() - 1, -1, -1):
		_particles[index]["age"] += delta
		if _particles[index]["age"] >= _particles[index]["life"]:
			_particles.remove_at(index)
	queue_redraw()


func _spawn(smoke: bool) -> void:
	if _particles.size() >= MAX_PARTICLES:
		_particles.pop_front()
	var angle: float = _random.randf() * TAU
	var distance: float = _random.randf_range(16.0, 44.0)
	var velocity: Vector2 = Vector2(cos(angle), sin(angle)) * distance + Vector2(0, 8)
	if smoke:
		velocity = Vector2(_random.randf_range(-25, 25), -_random.randf_range(50, 90))
	_particles.append(
		{
			"origin": _pointer,
			"velocity": velocity,
			"age": 0.0,
			"life": _random.randf_range(1.2, 1.7) if smoke else _random.randf_range(0.32, 0.56),
			"size": _random.randf_range(14, 28) if smoke else _random.randf_range(3, 7),
			"smoke": smoke,
			"color": [Color("ffcf4a"), Color.WHITE, Color("fff6a8")][_random.randi_range(0, 2)]
		}
	)


func _draw() -> void:
	for particle: Dictionary in _particles:
		var phase: float = particle["age"] / particle["life"]
		var position_now: Vector2 = particle["origin"] + particle["velocity"] * phase
		var radius: float = particle["size"]
		if particle["smoke"]:
			radius *= lerpf(0.4, 3.0, phase)
			draw_texture_rect(
				_smoke,
				Rect2(position_now - Vector2.ONE * radius, Vector2.ONE * radius * 2),
				false,
				Color(1, 1, 1, sin(phase * PI) * 0.75)
			)
		else:
			var color: Color = particle["color"]
			color.a = 1.0 - phase
			draw_circle(position_now, radius * (1.0 - phase) / 2.0, color)
	if not _wand_visible:
		return
	var pulse: float = 0.5 - 0.5 * cos(_elapsed * TAU / 3.2)
	draw_circle(_pointer, lerpf(8, 16, pulse), Color(_tip_color, lerpf(0.2, 0.5, pulse)))
	var click_phase: float = clampf((_elapsed - _click_time) / 0.22, 0.0, 1.0)
	var angle: float = deg_to_rad(-14.0 * sin(click_phase * PI))
	var hovered: Control = get_viewport().gui_get_hovered_control()
	var hot: bool = hovered is BaseButton and not hovered.disabled
	if hot:
		angle += deg_to_rad(-10.0)
	draw_set_transform(_pointer, angle, Vector2.ONE * (1.08 if hot else 1.0))
	draw_texture_rect(_wand_texture, Rect2(-9, -9, 64, 64), false)
	draw_set_transform(Vector2.ZERO)


func _smoke_texture() -> GradientTexture2D:
	var gradient: Gradient = Gradient.new()
	gradient.offsets = PackedFloat32Array([0, 0.55, 0.85, 1])
	gradient.colors = PackedColorArray(
		[
			Color(0.882, 0.843, 1, 0.8),
			Color(0.667, 0.588, 0.863, 0.45),
			Color(0.667, 0.588, 0.863, 0),
			Color.TRANSPARENT
		]
	)
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1, 0.5)
	texture.width = 64
	texture.height = 64
	return texture


func set_equipment(equipped: Dictionary) -> void:
	var crystal: bool = equipped.get("wand") == "wizard.wand.crystal"
	_wand_texture = CRYSTAL_WAND if crystal else WAND
	_tip_color = Color("9ff7e6") if crystal else Color("ffcf4a")
	queue_redraw()


func set_accessibility(settings: Dictionary) -> void:
	if settings.get("reduce_motion", false):
		_particles.clear()
		_smoking = false
		_release_pointer()
