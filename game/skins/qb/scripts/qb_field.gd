extends Node2D
## The field seen from behind the QB: turf, our line, the rushing defense and the ball.
##
## Placeholder shapes only. qb_main.gd calls these methods; this script never talks to the engine.
## Rush progress goes from 0.0 (snap) to 1.0 (time is up, the defense reaches the QB).

const PlayerToken = preload("res://skins/qb/scripts/player_token.gd")
const Appearance = preload("res://skins/qb/scripts/qb_appearance.gd")
const QbPalette = preload("res://skins/qb/scripts/qb_palette.gd")

const FIELD_SIZE: Vector2 = Vector2(1280, 720)
const END_ZONE_BOTTOM: float = 110.0
const YARD_LINE_TOP: float = 140.0
const YARD_LINE_STEP: float = 60.0
const YARD_LINE_WIDTH: float = 3.0
const SCRIMMAGE_Y: float = 362.0
const SCRIMMAGE_WIDTH: float = 4.0
const STRIPE_HEIGHT: float = 60.0

const LINE_COLOR: Color = Color(1, 1, 1, 0.55)
const SCRIMMAGE_COLOR: Color = Color(0.35, 0.6, 1.0, 0.8)

const OFFENSE_COLOR: Color = QbPalette.OFFENSE_COLOR
const OFFENSE_TRIM: Color = QbPalette.OFFENSE_TRIM
const DEFENSE_COLOR: Color = QbPalette.DEFENSE_COLOR
const DEFENSE_TRIM: Color = QbPalette.DEFENSE_TRIM

const QB_SPOT: Vector2 = Vector2(640, 610)
const QB_NUMBER: int = 7
const LINEMEN_SPOTS: Array[Vector2] = [
	Vector2(520, 388), Vector2(580, 388), Vector2(640, 388), Vector2(700, 388), Vector2(760, 388)
]
const LINEMEN_NUMBERS: Array[int] = [72, 65, 50, 61, 77]
const LINE_GIVE: Vector2 = Vector2(0, 45)
const DEFENDER_STARTS: Array[Vector2] = [
	Vector2(330, 300), Vector2(500, 290), Vector2(780, 290), Vector2(950, 300)
]
const DEFENDER_NUMBERS: Array[int] = [91, 55, 52, 99]
## Where each defender ends up around the QB when time runs out.
const SACK_OFFSETS: Array[Vector2] = [
	Vector2(-44, -18), Vector2(-16, -40), Vector2(16, -40), Vector2(44, -18)
]

const BALL_RADIUS: Vector2 = Vector2(9, 6)
const BALL_POINTS: int = 16
const BALL_COLOR: Color = Color(0.55, 0.3, 0.15)
const BALL_HAND_OFFSET: Vector2 = Vector2(18, -6)
const DEEP_TARGET: Vector2 = Vector2(700, 70)
const SHORT_TARGET: Vector2 = Vector2(760, 300)
const DEEP_SECONDS: float = 0.9
const SHORT_SECONDS: float = 0.55
const BALL_PEAK_SCALE: float = 2.2
const CELEBRATION_STEP_SECONDS: float = 0.15
const DANCE_ANGLES: Array[float] = [-0.25, 0.25, -0.25, 0.0]
const SPIKE_BOTTOM_OFFSET: float = 40.0
const SPIKE_BOUNCE_OFFSET: float = 12.0

const SACK_SECONDS: float = 0.25
const QB_FALL_DEGREES: float = 80.0
const SHAKE_PIXELS: float = 8.0
const SHAKE_STEP_SECONDS: float = 0.05
const SHAKE_STEPS: int = 3
const AUDIBLE_POINT: PackedVector2Array = [Vector2(12, -8), Vector2(48, -24), Vector2(58, -35)]
const AUDIBLE_TURN_DEGREES: float = -18.0
const AUDIBLE_TURN_SECONDS: float = 0.18

# About 40 particles, one shot, so it stays light on integrated graphics.
const CONFETTI_AMOUNT: int = 40
const CONFETTI_LIFETIME: float = 1.4
const CONFETTI_SPREAD_DEGREES: float = 70.0
const CONFETTI_SPEED_MIN: float = 180.0
const CONFETTI_SPEED_MAX: float = 320.0
const CONFETTI_GRAVITY: Vector2 = Vector2(0, 420)
const CONFETTI_SIZE_MIN: float = 3.0
const CONFETTI_SIZE_MAX: float = 5.0
const CONFETTI_COLOR: Color = Color(1.0, 0.85, 0.3)
const CONFETTI_HUE_SPREAD: float = 0.5

var _qb: Node2D
var _linemen: Array[Node2D] = []
var _defenders: Array[Node2D] = []
var _ball: Polygon2D
var _confetti: CPUParticles2D
var _tweens: Array[Tween] = []
var _point: Line2D
var _shout: Label
var _audible_shown: bool = false
var _equipped: Dictionary = {}
var _ball_glow: Polygon2D


func _ready() -> void:
	for i: int in range(LINEMEN_SPOTS.size()):
		_linemen.append(_add_player(OFFENSE_COLOR, OFFENSE_TRIM, LINEMEN_NUMBERS[i]))
	for i: int in range(DEFENDER_STARTS.size()):
		_defenders.append(_add_player(DEFENSE_COLOR, DEFENSE_TRIM, DEFENDER_NUMBERS[i]))
	_qb = _add_player(OFFENSE_COLOR, OFFENSE_TRIM, QB_NUMBER)
	_point = Line2D.new()
	_point.points = AUDIBLE_POINT
	_point.width = 6.0
	_point.default_color = OFFENSE_TRIM
	_qb.add_child(_point)
	_shout = Label.new()
	_shout.position = QB_SPOT + Vector2(70, -35)
	_shout.add_theme_font_size_override("font_size", 28)
	_shout.add_theme_color_override("font_color", Color(1, 0.9, 0.4))
	add_child(_shout)
	_ball = _make_ball()
	add_child(_ball)
	_ball_glow = _make_ball()
	_ball_glow.color = Color(0.5, 1.0, 0.7, 0.25)
	_ball_glow.scale = Vector2.ONE * 1.8
	_ball_glow.z_index = -1
	_ball_glow.hide()
	_ball.add_child(_ball_glow)
	_confetti = _make_confetti()
	add_child(_confetti)
	reset_formation()


func _draw() -> void:
	var turf: Color = Appearance.stadium_color(str(_equipped.get("stadium", "")))
	draw_rect(Rect2(Vector2.ZERO, FIELD_SIZE), turf)
	var y: float = END_ZONE_BOTTOM
	var striped: bool = false
	while y < FIELD_SIZE.y:
		if striped:
			draw_rect(Rect2(0, y, FIELD_SIZE.x, STRIPE_HEIGHT), turf.lightened(0.05))
		striped = not striped
		y += STRIPE_HEIGHT
	draw_rect(Rect2(0, 0, FIELD_SIZE.x, END_ZONE_BOTTOM), turf.darkened(0.25))
	var line_y: float = YARD_LINE_TOP
	while line_y < FIELD_SIZE.y:
		draw_line(Vector2(0, line_y), Vector2(FIELD_SIZE.x, line_y), LINE_COLOR, YARD_LINE_WIDTH)
		line_y += YARD_LINE_STEP
	draw_line(
		Vector2(0, SCRIMMAGE_Y),
		Vector2(FIELD_SIZE.x, SCRIMMAGE_Y),
		SCRIMMAGE_COLOR,
		SCRIMMAGE_WIDTH
	)


## Changes only colors, equipment shapes and the touchdown celebration.
func set_equipment(equipped: Dictionary) -> void:
	_equipped = equipped.duplicate()
	_qb.apply_equipment(_equipped)
	_ball.color = Appearance.football_color(str(_equipped.get("football", "")))
	_ball_glow.visible = _equipped.get("football") == "qb.football.glow"
	queue_redraw()


## Everyone back to the line, the QB standing with the ball.
func reset_formation() -> void:
	_stop_tweens()
	hide_audible()
	position = Vector2.ZERO
	_qb.position = QB_SPOT
	_qb.rotation = 0.0
	_qb.scale = Vector2.ONE
	_ball.position = QB_SPOT + BALL_HAND_OFFSET
	_ball.scale = Vector2.ONE
	_ball.rotation = 0.0
	_ball.visible = true
	set_rush(0.0)


## Points downfield and displays the new call without requiring sound.
func audible(word: String) -> void:
	_audible_shown = true
	_point.show()
	_shout.text = "Audible! %s!" % word
	_shout.show()
	var turn: Tween = _new_tween()
	turn.tween_property(_qb, "rotation_degrees", AUDIBLE_TURN_DEGREES, AUDIBLE_TURN_SECONDS)
	turn.tween_property(_qb, "rotation_degrees", 0.0, AUDIBLE_TURN_SECONDS)


## Removes the call when its bubble hides or the play ends.
func hide_audible() -> void:
	_audible_shown = false
	_point.hide()
	_shout.hide()


## Freezes field animations and conceals the audible during a timeout.
func set_paused(paused: bool) -> void:
	_shout.visible = _audible_shown and not paused
	_point.visible = _audible_shown and not paused
	for tween: Tween in _tweens:
		if tween.is_valid():
			if paused:
				tween.pause()
			else:
				tween.play()


## Moves the rush: 0.0 at the snap, 1.0 when the defense reaches the QB.
func set_rush(progress: float) -> void:
	var t: float = clampf(progress, 0.0, 1.0)
	for i: int in range(_linemen.size()):
		_linemen[i].position = LINEMEN_SPOTS[i] + LINE_GIVE * t
	for i: int in range(_defenders.size()):
		_defenders[i].position = DEFENDER_STARTS[i].lerp(QB_SPOT + SACK_OFFSETS[i], t)


## The pass: deep for a touchdown (with confetti), short for a small gain.
func throw(deep: bool) -> void:
	var target: Vector2 = DEEP_TARGET if deep else SHORT_TARGET
	var seconds: float = DEEP_SECONDS if deep else SHORT_SECONDS
	var flight: Tween = _new_tween()
	flight.tween_property(_ball, "position", target, seconds)
	var arc: Tween = _new_tween()
	arc.tween_property(_ball, "scale", Vector2.ONE * BALL_PEAK_SCALE, seconds / 2.0)
	arc.tween_property(_ball, "scale", Vector2.ONE, seconds / 2.0)
	if deep:
		flight.tween_callback(_celebrate.bind(target))


## The sack: the defense closes in, the QB goes down, the field shakes.
func sack() -> void:
	var close: Tween = _new_tween().set_parallel(true)
	for i: int in range(_defenders.size()):
		close.tween_property(_defenders[i], "position", QB_SPOT + SACK_OFFSETS[i], SACK_SECONDS)
	close.tween_property(_qb, "rotation_degrees", QB_FALL_DEGREES, SACK_SECONDS)
	var shake: Tween = _new_tween()
	shake.tween_interval(SACK_SECONDS)
	for _i: int in range(SHAKE_STEPS):
		shake.tween_property(self, "position", Vector2(SHAKE_PIXELS, 0), SHAKE_STEP_SECONDS)
		shake.tween_property(self, "position", Vector2(-SHAKE_PIXELS, 0), SHAKE_STEP_SECONDS)
	shake.tween_property(self, "position", Vector2.ZERO, SHAKE_STEP_SECONDS)


func _add_player(jersey: Color, trim: Color, jersey_number: int) -> Node2D:
	var token: Node2D = PlayerToken.new()
	token.jersey_color = jersey
	token.trim_color = trim
	token.number = jersey_number
	add_child(token)
	return token


func _make_ball() -> Polygon2D:
	var ball: Polygon2D = Polygon2D.new()
	var points: PackedVector2Array = []
	for i: int in range(BALL_POINTS):
		var angle: float = TAU * i / BALL_POINTS
		points.append(Vector2(cos(angle) * BALL_RADIUS.x, sin(angle) * BALL_RADIUS.y))
	ball.polygon = points
	ball.color = BALL_COLOR
	return ball


func _make_confetti() -> CPUParticles2D:
	var confetti: CPUParticles2D = CPUParticles2D.new()
	confetti.emitting = false
	confetti.one_shot = true
	confetti.amount = CONFETTI_AMOUNT
	confetti.lifetime = CONFETTI_LIFETIME
	confetti.explosiveness = 1.0
	confetti.direction = Vector2.UP
	confetti.spread = CONFETTI_SPREAD_DEGREES
	confetti.initial_velocity_min = CONFETTI_SPEED_MIN
	confetti.initial_velocity_max = CONFETTI_SPEED_MAX
	confetti.gravity = CONFETTI_GRAVITY
	confetti.scale_amount_min = CONFETTI_SIZE_MIN
	confetti.scale_amount_max = CONFETTI_SIZE_MAX
	confetti.color = CONFETTI_COLOR
	confetti.hue_variation_min = -CONFETTI_HUE_SPREAD
	confetti.hue_variation_max = CONFETTI_HUE_SPREAD
	return confetti


func _celebrate(at: Vector2) -> void:
	_burst_confetti(at)
	var motion: Tween = _new_tween()
	if _equipped.get("celebration") == "qb.celebration.victory_dance":
		for angle: float in DANCE_ANGLES:
			motion.tween_property(_qb, "rotation", angle, CELEBRATION_STEP_SECONDS)
	else:
		_ball.position = QB_SPOT + BALL_HAND_OFFSET
		for offset: float in [SPIKE_BOTTOM_OFFSET, SPIKE_BOUNCE_OFFSET, SPIKE_BOTTOM_OFFSET]:
			motion.tween_property(_ball, "position:y", QB_SPOT.y + offset, CELEBRATION_STEP_SECONDS)


func _burst_confetti(at: Vector2) -> void:
	_confetti.position = at
	_confetti.restart()


func _new_tween() -> Tween:
	var tween: Tween = create_tween()
	_tweens.append(tween)
	return tween


func _stop_tweens() -> void:
	for tween: Tween in _tweens:
		if tween.is_valid():
			tween.kill()
	_tweens.clear()
