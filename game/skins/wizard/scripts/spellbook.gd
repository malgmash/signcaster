extends Control
## The prototype's open book. Study ends only when the player is ready.

signal ready_pressed

const Style = preload("res://skins/wizard/scripts/wizard_style.gd")
const SignCardScene: PackedScene = preload("res://ui/sign_card.tscn")

var _wave: int = 1
var _count: int = 1
var _pop: Tween


func _ready() -> void:
	Style.primary(%ReadyButton)
	%ReadyButton.pressed.connect(ready_pressed.emit)


func set_challenge(challenge: Dictionary) -> void:
	_wave = int(challenge["index_in_level"]) + 1
	_count = int(challenge["level_size"])
	%Instruction.text = (
		"Next: Sign it. Sign each letter to the camera."
		if challenge["direction"] == "sign_it"
		else "Next: Read it. Read the signs and type the word."
	)


func show_spellbook(word: String, _seconds: float, boss_intro: bool = false) -> void:
	%WaveLabel.text = "BOSS PATH!" if boss_intro else "WAVE %d OF %d SPELL" % [_wave, _count]
	%WordLabel.text = word
	Style.display(%WordLabel, 100 if word.length() < 5 else 64)
	for card: Node in %Signs.get_children():
		%Signs.remove_child(card)
		card.queue_free()
	for letter: String in word:
		var card: Control = SignCardScene.instantiate()
		card.letter = letter
		%Signs.add_child(card)
		Style.sign_card(card, Vector2(74, 98))
	_stop_motion()
	show()
	%Book.show()
	%Book.pivot_offset = %Book.size / 2.0
	if get_meta("reduce_motion", false):
		%Book.scale = Vector2.ONE
		%ReadyButton.grab_focus()
		return
	%Book.scale = Vector2.ONE * 0.92
	_pop = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop.tween_property(%Book, "scale", Vector2.ONE, 0.3)
	%ReadyButton.grab_focus()


func set_paused(paused: bool) -> void:
	%Book.visible = not paused
	if _pop != null and _pop.is_valid():
		if paused:
			_pop.pause()
		else:
			_pop.play()


func hide_view() -> void:
	_stop_motion()
	hide()


func _stop_motion() -> void:
	if _pop != null and _pop.is_valid():
		_pop.kill()
