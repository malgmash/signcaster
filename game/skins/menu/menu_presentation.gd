extends Control
## Menu-only tile motion and button hover/focus feedback, independent of game state.

const TILE_SECONDS: float = 2.6
const TILE_STAGGER: float = 0.2
const TILE_ANGLES: PackedFloat32Array = [-6.0, 4.0, -3.0, 6.0]
const HOVER_SECONDS: float = 0.12

var elapsed: float = 0.0
var _origins: Dictionary = {}
var _tweens: Dictionary = {}
var _hovered: Dictionary = {}


func _ready() -> void:
	for button: Button in [
		%PlayButton,
		%SettingsButton,
		%QuitButton,
		%BackButton,
		%QbButton,
		%WizardButton,
		%StoreButton,
		%WalletButton
	]:
		_origins[button] = button.position
		button.pivot_offset = button.size / 2.0
		button.mouse_entered.connect(_hover.bind(button, true))
		button.mouse_exited.connect(_hover.bind(button, false))
		button.focus_entered.connect(_animate.bind(button))
		button.focus_exited.connect(_animate.bind(button))


func _process(delta: float) -> void:
	if get_meta("reduce_motion", false):
		return
	elapsed += delta
	if not %TitleScreen.visible:
		return
	for index: int in range(4):
		var tile: Control = %Tiles.get_child(index)
		var time: float = maxf(elapsed - index * TILE_STAGGER, 0.0)
		var weight: float = 0.5 - 0.5 * cos(time * TAU / TILE_SECONDS)
		tile.position.y = -8.0 * weight
		tile.rotation_degrees = lerpf(TILE_ANGLES[index], -TILE_ANGLES[index], weight)


func _hover(button: Button, hovered: bool) -> void:
	_hovered[button] = hovered
	_animate(button)


func _animate(button: Button) -> void:
	if not is_inside_tree() or not button.is_inside_tree():
		return
	if _tweens.has(button) and _tweens[button].is_valid():
		_tweens[button].kill()
	if get_meta("reduce_motion", false):
		button.position = button.get_meta("layout_origin", _origins[button])
		button.scale = Vector2.ONE
		return
	var active: bool = _hovered.get(button, false) or button.has_focus()
	var card: bool = button.name in [&"QbButton", &"WizardButton"]
	var tween: Tween = create_tween().set_parallel(true)
	_tweens[button] = tween
	var lift: float = (-6.0 if card else -2.0) if active else 0.0
	tween.tween_property(
		button,
		"position",
		button.get_meta("layout_origin", _origins[button]) + Vector2(0, lift),
		HOVER_SECONDS
	)
	tween.tween_property(
		button, "scale", Vector2.ONE * (1.02 if card and active else 1.0), HOVER_SECONDS
	)


func set_accessibility(settings: Dictionary) -> void:
	if settings.get("reduce_motion", false):
		for button: Button in _origins:
			_animate(button)
