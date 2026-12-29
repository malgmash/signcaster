extends Control
## Prototype result cards and final-attempt path summaries. Rewards are supplied by the engine.

signal retry_pressed
signal next_wave_pressed
signal next_path_pressed
signal menu_pressed
signal store_pressed

const Style = preload("res://skins/wizard/scripts/wizard_style.gd")
const FAIL_REASONS: Dictionary = {
	"timeout": "The monster brought a glitter burp! Try again.",
	"gave_up": "Take your time. Try this spell again when ready.",
}

var _rules: Dictionary = {}
var _word: String = ""
var _slot: int = 0
var _count: int = 0
var _prior_fasts: int = 0
var _results: Dictionary = {}
var _tweens: Array[Tween] = []
var _confetti: CPUParticles2D

@onready var _box: PanelContainer = %Box
@onready var _banner: Label = %Banner
@onready var _detail: Label = %Detail
@onready var _near_miss: Label = %NearMiss
@onready var _hint: Label = %Hint
@onready var _retry: Button = %RetryButton
@onready var _next_wave: Button = %NextWaveButton
@onready var _next_path: Button = %NextPathButton
@onready var _menu: Button = %MenuButton
@onready var _store: Button = %StoreButton
@onready var _earned: HBoxContainer = %EarnedCoins


func _ready() -> void:
	_retry.pressed.connect(retry_pressed.emit)
	_next_wave.pressed.connect(next_wave_pressed.emit)
	_next_path.pressed.connect(next_path_pressed.emit)
	_menu.pressed.connect(menu_pressed.emit)
	_store.pressed.connect(store_pressed.emit)
	for button: Button in [_retry, _next_wave, _next_path]:
		Style.primary(button)
	_confetti = CPUParticles2D.new()
	_confetti.emitting = false
	_confetti.one_shot = true
	_confetti.amount = 64
	_confetti.lifetime = 1.8
	_confetti.explosiveness = 1.0
	_confetti.position = Vector2(640, 0)
	_confetti.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_confetti.emission_rect_extents = Vector2(580, 0)
	_confetti.direction = Vector2.DOWN
	_confetti.spread = 30
	_confetti.initial_velocity_min = 80
	_confetti.initial_velocity_max = 200
	_confetti.gravity = Vector2(0, 320)
	_confetti.scale_amount_min = 4
	_confetti.scale_amount_max = 7
	_confetti.color = Style.GOLD
	_confetti.hue_variation_min = -0.5
	_confetti.hue_variation_max = 0.5
	add_child(_confetti)


func configure(rules: Dictionary) -> void:
	_rules = rules


func reset_path() -> void:
	_results.clear()
	_prior_fasts = 0


func set_challenge(challenge: Dictionary) -> void:
	_word = str(challenge["word"])
	_slot = int(challenge["index_in_level"])
	_count = int(challenge["level_size"])


func show_success(result: Dictionary) -> void:
	var fast: bool = result["grade"] == "fast"
	_results[_slot] = {"word": _word, "grade": result["grade"]}
	_show("MAGIC!" if fast else "SPELL CAST!", Style.good(self))
	_detail.text = (
		"What a sparkling spell!" if fast else "You did it! The monster turned into stars."
	)
	_letters(_word.length())
	_chip(%Stats, "+%d PTS" % int(result["points"]))
	_chip(%Stats, "+%d COINS" % int(result["coins"]))
	var multiplier: float = minf(
		1 + _prior_fasts * float(_rules["combo_step"]), float(_rules["combo_cap"])
	)
	# Points use the streak entering this wave; result.combo describes the next wave's streak.
	_prior_fasts = int(result["combo"])
	_chip(%Stats, "COMBO x%.1f" % multiplier, Style.GOLD)
	_chip(%Stats, "%d%% of the clock left" % roundi(float(result["remaining_ratio"]) * 100))
	_hint.text = "Next wave automatically. Enter or Space to continue."
	_hint.show()
	_next_wave.show()
	_reaction("MAGIC!" if fast else "SPELL CAST!", Style.GOLD)
	if fast and not get_meta("reduce_motion", false):
		_confetti.show()
		_confetti.restart()


func show_fail(reason: String, letters_correct: int, letters_total: int) -> void:
	_prior_fasts = 0
	_results[_slot] = {"word": _word, "grade": "fail"}
	_show("OOPS!", Style.bad(self))
	_detail.text = FAIL_REASONS.get(reason, "Try this spell again.")
	_near_miss.text = (
		"1 letter away!"
		if letters_total - letters_correct == 1
		else "%d of %d letters" % [letters_correct, letters_total]
	)
	_near_miss.show()
	_letters(letters_correct)
	_reaction("OOPS!", Color.WHITE)


func offer_retry() -> void:
	_retry.text = "Retry (R)"
	_retry.show()
	_next_wave.show()
	_retry.grab_focus()


func is_offering_retry() -> bool:
	return visible and _retry.visible


func wait_for_continue() -> void:
	_hint.text = "Press Enter or Space, or click Next wave, to continue."


func show_path_done(
	points: int, has_next_path: bool, stars: int, coins: int, perfect: bool
) -> void:
	_show("PATH COMPLETE", Style.LINE)
	%Icon.hide()
	%Reaction.hide()
	%Stars.show()
	%StarRule.show()
	%PathWords.show()
	_detail.text = "%d / 3 stars    %d points this path" % [stars, points]
	var rates: Dictionary = _rules["stars"]
	%StarRule.text = (
		(
			"Every word, with at least %d%% fast. Great path!"
			% roundi(float(rates["three_star_fast_rate"]) * 100)
		)
		if stars == 3
		else (
			"For 2 stars: %d%% correct. For 3: every word, at least %d%% fast."
			% [
				roundi(float(rates["two_star_success_rate"]) * 100),
				roundi(float(rates["three_star_fast_rate"]) * 100)
			]
		)
	)
	for i: int in range(3):
		var star: Label = %Stars.get_child(i)
		star.modulate = Style.GOLD if i < stars else Color("2c3350")
		star.pivot_offset = star.size / 2.0
		var animate: bool = i < stars and not get_meta("reduce_motion", false)
		star.scale = Vector2.ONE * (0.1 if animate else 1.0)
		if animate:
			var pop: Tween = _motion().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			pop.tween_interval(0.18 * (i + 1))
			pop.tween_property(star, "scale", Vector2.ONE, 0.5)
	for index: int in range(_count):
		var entry: Dictionary = _results.get(index, {})
		if entry.is_empty():
			continue
		var failed: bool = entry["grade"] == "fail"
		var caption: String = "%s %s" % [char(10007) if failed else char(10003), entry["word"]]
		if entry["grade"] == "fast":
			caption += " / fast"
		_chip(%PathWords, caption, Style.bad(self) if failed else Style.good(self))
	_next_path.visible = has_next_path
	_retry.text = "Replay path (R)"
	_retry.show()
	_store.show()
	_menu.show()
	_earned.show()
	_earned.set_amount(0)
	_earned.set_amount(coins, true)
	_hint.text = "Perfect path! Bonus included." if perfect else "Coins earned this path"
	_hint.show()
	if stars == 3 and not get_meta("reduce_motion", false):
		_confetti.show()
		_confetti.restart()
	if has_next_path:
		_next_path.grab_focus()
	else:
		_menu.grab_focus()


func set_paused(paused: bool) -> void:
	modulate.a = 0.0 if paused else 1.0
	_confetti.speed_scale = 0.0 if paused else 1.0
	for tween: Tween in _tweens:
		if tween.is_valid():
			if paused:
				tween.pause()
			else:
				tween.play()


func hide_view() -> void:
	_stop_motion()
	_confetti.emitting = false
	_confetti.hide()
	hide()


func _show(banner: String, color: Color) -> void:
	_stop_motion()
	_confetti.hide()
	var surface: StyleBoxFlat = Style.box(Color(0.047, 0.071, 0.141, 0.95), 24, color)
	surface.set_border_width_all(3)
	surface.content_margin_left = 34
	surface.content_margin_right = 34
	surface.content_margin_top = 24
	surface.content_margin_bottom = 26
	surface.shadow_color = Color(0, 0, 0, 0.5)
	surface.shadow_size = 24
	surface.shadow_offset = Vector2(0, 20)
	_box.add_theme_stylebox_override("panel", surface)
	_banner.text = banner
	%Icon.text = char(10007) if color == Style.bad(self) else char(10003)
	%Icon.add_theme_stylebox_override("normal", Style.box(color, 27))
	%Icon.show()
	_detail.text = ""
	for row: Control in [%WordRow, %Stats, %PathWords]:
		_clear(row)
	for element: Control in [
		%Stars,
		%StarRule,
		%PathWords,
		_near_miss,
		_hint,
		_earned,
		_retry,
		_next_wave,
		_next_path,
		_menu,
		_store
	]:
		element.hide()
	_next_wave.text = "Finish path (Enter)" if _slot + 1 == _count else "Next wave (Enter)"
	show()
	if get_meta("reduce_motion", false):
		%Center.modulate.a = 1.0
		return
	%Center.modulate.a = 0.0
	var pop: Tween = _motion()
	if color != Style.LINE:
		pop.tween_interval(0.45)
	pop.tween_property(%Center, "modulate:a", 1.0, 0.3)


func _letters(accepted: int) -> void:
	for i: int in range(_word.length()):
		var tile: Label = Label.new()
		tile.text = _word[i]
		tile.custom_minimum_size = Vector2(44, 52)
		tile.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tile.add_theme_font_size_override("font_size", 28)
		var correct: bool = i < accepted
		var fill: Color = Color(0.1, 0.4, 0.25, 0.3) if correct else Color.TRANSPARENT
		tile.add_theme_stylebox_override(
			"normal", Style.box(fill, 10, Style.good(self) if correct else Style.LINE)
		)
		tile.add_theme_color_override("font_color", Color.WHITE if correct else Style.MUTED)
		%WordRow.add_child(tile)


func _chip(parent: Control, caption: String, color: Color = Style.LINE) -> void:
	var label: Label = Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", 14)
	var surface: StyleBoxFlat = Style.box(Color(1, 1, 1, 0.05), 10, color)
	surface.content_margin_left = 12
	surface.content_margin_right = 12
	surface.content_margin_top = 6
	surface.content_margin_bottom = 6
	label.add_theme_stylebox_override("normal", surface)
	parent.add_child(label)


func _reaction(caption: String, color: Color) -> void:
	if get_meta("reduce_motion", false):
		%Reaction.hide()
		return
	%Reaction.text = caption
	%Reaction.modulate = color
	%Reaction.show()
	%Reaction.pivot_offset = %Reaction.size / 2.0
	%Reaction.scale = Vector2.ONE * 0.5
	var pop: Tween = _motion()
	pop.tween_property(%Reaction, "scale", Vector2.ONE * 1.1, 0.16)
	pop.tween_property(%Reaction, "scale", Vector2.ONE, 0.12)
	pop.tween_property(%Reaction, "modulate:a", 0.0, 0.25)


func _motion() -> Tween:
	var tween: Tween = create_tween()
	_tweens.append(tween)
	return tween


func _stop_motion() -> void:
	for tween: Tween in _tweens:
		if tween.is_valid():
			tween.kill()
	_tweens.clear()


func _clear(row: Control) -> void:
	for child: Node in row.get_children():
		row.remove_child(child)
		child.queue_free()


func show_daily_done(state: Dictionary) -> void:
	_banner.text = "DAILY COMPLETE"
	_retry.hide()
	_hint.text = (
		"Daily bonus included: +%d coins. Daily streak: %d." % [state["bonus"], state["days"]]
	)
	%StarRule.text = "Daily stars are for this run. Play regular paths to unlock shop items."
	_menu.grab_focus()
