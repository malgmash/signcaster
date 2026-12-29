extends Control
## The prototype play card. The countdown is presentation; the engine owns the study deadline.

signal ready_pressed

const Style = preload("res://skins/qb/scripts/qb_style.gd")
const SignCardScene: PackedScene = preload("res://ui/sign_card.tscn")

var _study_tween: Tween
var _pop: Tween
var _play: int = 1
var _count: int = 1


func _ready() -> void:
	Style.primary(%ReadyButton)
	%ReadyButton.pressed.connect(ready_pressed.emit)


func set_challenge(challenge: Dictionary) -> void:
	_play = int(challenge["index_in_level"]) + 1
	_count = int(challenge["level_size"])
	var signing: bool = challenge["direction"] == "sign_it"
	%Instruction.text = (
		"Next: Sign it. Sign each letter to the camera."
		if signing
		else "Next: Read it. Read the signs and type the word."
	)


func show_huddle(word: String, seconds: float, boss_intro: bool = false) -> void:
	$PlayCard/Rows/Header.text = "Two-minute drill!" if boss_intro else "HUDDLE"
	%PlayNumber.text = "PLAY %d OF %d" % [_play, _count]
	%WordLabel.text = word
	Style.display(%WordLabel, 80 if word.length() > 6 else 96)
	for card: Node in %Signs.get_children():
		%Signs.remove_child(card)
		card.queue_free()
	for letter: String in word:
		var card: Control = SignCardScene.instantiate()
		card.letter = letter
		%Signs.add_child(card)
		Style.sign_card(card, Vector2(66 if word.length() > 7 else 74, 98))
	_stop_motion()
	%StudyRing.seconds = seconds
	%StudyRing.remaining = seconds
	if seconds > 0.0:
		_study_tween = create_tween()
		_study_tween.tween_property(%StudyRing, "remaining", 0.0, seconds)
	visible = true
	$PlayCard.pivot_offset = $PlayCard.size / 2.0
	if get_meta("reduce_motion", false):
		$PlayCard.scale = Vector2.ONE
		return
	$PlayCard.scale = Vector2.ONE * 0.92
	_pop = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop.tween_property($PlayCard, "scale", Vector2.ONE, 0.3)


func set_paused(paused: bool) -> void:
	$PlayCard.visible = not paused
	for tween: Tween in [_study_tween, _pop]:
		if tween != null and tween.is_valid():
			if paused:
				tween.pause()
			else:
				tween.play()


func hide_view() -> void:
	_stop_motion()
	hide()


func _stop_motion() -> void:
	for tween: Tween in [_study_tween, _pop]:
		if tween != null and tween.is_valid():
			tween.kill()
