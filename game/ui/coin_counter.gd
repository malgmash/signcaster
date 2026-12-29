extends HBoxContainer
## A dumb animated counter: the skin supplies amounts, never the wallet itself.

const COUNT_SECONDS: float = 0.45
const COIN: Texture2D = preload("res://ui/coin.svg")

@export var font_size: int = 24
@export var icon_size: int = 20

var _target: int = 0
var _shown: float = 0.0
var _value: Label
var _tween: Tween


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	var icon: TextureRect = TextureRect.new()
	icon.texture = COIN
	icon.custom_minimum_size = Vector2.ONE * icon_size
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(icon)
	_value = Label.new()
	_value.add_theme_font_size_override("font_size", font_size)
	add_child(_value)
	_show_amount(_shown)


## Displays an amount, optionally counting from the current display value.
func set_amount(amount: int, animate: bool = false) -> void:
	_target = amount
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if animate and is_inside_tree() and not get_meta("reduce_motion", false):
		_tween = create_tween()
		_tween.tween_method(_show_amount, _shown, float(amount), COUNT_SECONDS)
	else:
		_show_amount(float(amount))


## The supplied amount, independent of the cosmetic count animation.
func get_amount() -> int:
	return _target


## Reduced motion displays the full amount immediately, including mid-animation changes.
func set_accessibility(settings: Dictionary) -> void:
	if settings.get("reduce_motion", false):
		set_amount(_target)


func _show_amount(value: float) -> void:
	_shown = value
	if is_instance_valid(_value):
		_value.text = "%d coins" % roundi(value)
