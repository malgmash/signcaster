extends HBoxContainer
## A dumb animated counter: the skin supplies amounts, never the wallet itself.

const COUNT_SECONDS: float = 0.45
const GOLD: Color = Color("f3cd6b")

var _target: int = 0
var _shown: float = 0.0
var _value: Label
var _tween: Tween


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	var icon: Label = Label.new()
	icon.text = "●"
	icon.add_theme_color_override("font_color", GOLD)
	icon.add_theme_font_size_override("font_size", 24)
	add_child(icon)
	_value = Label.new()
	_value.add_theme_font_size_override("font_size", 24)
	add_child(_value)
	_show_amount(_shown)


## Displays an amount, optionally counting from the current display value.
func set_amount(amount: int, animate: bool = false) -> void:
	_target = amount
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if animate and is_inside_tree():
		_tween = create_tween()
		_tween.tween_method(_show_amount, _shown, float(amount), COUNT_SECONDS)
	else:
		_show_amount(float(amount))


## The supplied amount, independent of the cosmetic count animation.
func get_amount() -> int:
	return _target


func _show_amount(value: float) -> void:
	_shown = value
	if is_instance_valid(_value):
		_value.text = "%d coins" % roundi(value)
