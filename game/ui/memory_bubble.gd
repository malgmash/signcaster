extends PanelContainer
## The memory bubble over the hero's head. Shows the word (Sign it) or a row of signs (Read it).
##
## A dumb widget: skins call its methods, it never talks to the engine.
## Styles: "stay" stays visible, "fade" fades out, "flash" shows briefly then hides.

const SignCardScene: PackedScene = preload("res://ui/sign_card.tscn")
const STYLE_FADE: String = "fade"

## Size of each sign card inside the bubble.
@export var card_size: Vector2 = Vector2(56, 70)

var _tween: Tween = null
# True between show_* and hide_bubble(), so un-pausing only brings back a bubble that was up.
var _shown: bool = false

@onready var _word: Label = $Content/Word
@onready var _signs: HBoxContainer = $Content/Signs


## Shows [param word] as text (Sign it: the player signs it).
func show_word(word: String) -> void:
	_clear_signs()
	_word.text = word
	_word.visible = true
	_signs.visible = false
	_appear()


## Shows one sign card per letter of [param word], with no letters (Read it: the player types it).
func show_signs(word: String) -> void:
	replace_with_signs(word)
	_appear()


## Changes the signs without restarting the fade, used when input falls back to typing.
func replace_with_signs(word: String) -> void:
	_clear_signs()
	for letter: String in word:
		var card: Control = SignCardScene.instantiate()
		card.custom_minimum_size = card_size
		card.letter = letter
		card.show_letter = false
		_signs.add_child(card)
	_word.visible = false
	_signs.visible = true


## Animates a configured style; the engine sends "hidden" at its authoritative deadline.
func set_style(style: String, seconds: float = 0.0) -> void:
	if style == "hidden":
		hide_bubble()
		return
	_stop_tween()
	modulate.a = 1.0
	if style == STYLE_FADE and seconds > 0.0:
		_tween = create_tween()
		_tween.tween_property(self, "modulate:a", 0.0, seconds)


## Hides the bubble right away.
func hide_bubble() -> void:
	_stop_tween()
	_shown = false
	visible = false


## While paused the bubble is hidden and its fade stops, so a pause is never extra study time.
func set_paused(paused: bool) -> void:
	if _tween != null and _tween.is_valid():
		if paused:
			_tween.pause()
		else:
			_tween.play()
	visible = _shown and not paused


func _appear() -> void:
	_stop_tween()
	modulate.a = 1.0
	_shown = true
	visible = true


func _stop_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


func _clear_signs() -> void:
	for card: Node in _signs.get_children():
		_signs.remove_child(card)
		card.queue_free()
