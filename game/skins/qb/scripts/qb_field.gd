extends Node2D
## Side-view prototype stadium. Only engine timer events move the defense forward.

const Player = preload("res://skins/qb/scripts/gameplay_player.gd")
const Backdrop = preload("res://skins/menu/menu_backdrop.gd")
const DEFENDER: Texture2D = preload("res://skins/menu/art/defender.svg")
const DEFENDERS: Array[Texture2D] = [
	preload("res://skins/qb/art/defender_91.svg"),
	DEFENDER,
	preload("res://skins/qb/art/defender_33.svg")
]
const FOOTBALL: Texture2D = preload("res://skins/qb/art/concept_football.svg")
const QB_SPOT: Vector2 = Vector2(200, 720 - 150 - 130 * 170.0 / 120.0)
const BALL_SPOT: Vector2 = Vector2(212, 412)
const DEFENDER_SPOTS: Array[Vector2] = [Vector2(1060, 552), Vector2(960, 570), Vector2(1010, 592)]
const DEFENDER_WIDTHS: Array[float] = [128.0, 140.0, 148.0]
const RUSH_DISTANCE: float = 640.0

var _qb: Control
var _defenders: Array[TextureRect] = []
var _ball: TextureRect
var _backdrop: ColorRect
var _shout: Label
var _point: Line2D
var _audible_shown: bool = false
var _equipped: Dictionary = {}
var _tweens: Array[Tween] = []
var _paused: bool = false
var _live: bool = false
var _elapsed: float = 0.0
var _rush: float = 0.0


func _ready() -> void:
	_backdrop = Backdrop.new()
	_backdrop.size = Vector2(1280, 720)
	_backdrop.world = 1
	_backdrop.moving = false
	add_child(_backdrop)
	for i: int in range(DEFENDER_SPOTS.size()):
		var foe: TextureRect = _picture(
			DEFENDERS[i], Vector2(DEFENDER_WIDTHS[i], DEFENDER_WIDTHS[i] * 160 / 130)
		)
		foe.pivot_offset = foe.size * Vector2(0.5, 1.0)
		if i == 0:
			foe.modulate = Color(0.82, 0.82, 0.82)
		_defenders.append(foe)
	_qb = Player.new()
	_qb.size = Vector2(130, 130 * 170.0 / 120.0)
	_qb.pivot_offset = _qb.size * Vector2(0.5, 0.95)
	add_child(_qb)
	_ball = _picture(FOOTBALL, Vector2(34, 22))
	_ball.pivot_offset = _ball.size / 2.0
	_shout = Label.new()
	_shout.position = Vector2(350, 330)
	_shout.add_theme_font_size_override("font_size", 28)
	_shout.add_theme_color_override("font_color", Color("ffcf4a"))
	add_child(_shout)
	_point = Line2D.new()
	_point.points = PackedVector2Array([Vector2(310, 420), Vector2(345, 405)])
	_point.default_color = Color("ffcf4a")
	_point.width = 5
	add_child(_point)
	reset_formation()


func _process(delta: float) -> void:
	if get_meta("reduce_motion", false):
		return
	if _paused:
		return
	_elapsed += delta
	if _live:
		_qb.position.y = QB_SPOT.y - 4.0 * (0.5 - 0.5 * cos(_elapsed * TAU / 2.4))
		_pose_defenders()


func set_equipment(equipped: Dictionary) -> void:
	_equipped = equipped.duplicate()
	_qb.apply_equipment(equipped)
	_ball.self_modulate = (
		Color("83f3bd") if equipped.get("football") == "qb.football.glow" else Color.WHITE
	)
	_backdrop.modulate = (
		Color(0.62, 0.73, 1.0) if equipped.get("stadium") == "qb.stadium.night" else Color.WHITE
	)


func reset_formation() -> void:
	for tween: Tween in _tweens:
		if tween.is_valid():
			tween.kill()
	_tweens.clear()
	hide_audible()
	_live = false
	_elapsed = 0.0
	position = Vector2.ZERO
	_qb.position = QB_SPOT
	_qb.rotation = 0
	_qb.arm.rotation = 0
	_ball.position = BALL_SPOT
	_ball.rotation = 0
	_ball.scale = Vector2.ONE
	_ball.show()
	set_rush(0.0)


func start_live() -> void:
	_live = true


func set_rush(progress: float) -> void:
	_rush = clampf(progress, 0.0, 1.0)
	_pose_defenders()


func _pose_defenders() -> void:
	for i: int in range(_defenders.size()):
		var foe: TextureRect = _defenders[i]
		var bob: float = (
			sin(_elapsed * PI / 0.32) if _live and not get_meta("reduce_motion", false) else 0.0
		)
		foe.position = (
			DEFENDER_SPOTS[i] - Vector2(RUSH_DISTANCE * _rush, foe.size.y + 6.0 * absf(bob))
		)
		foe.rotation_degrees = bob * 4.0


func audible(word: String) -> void:
	_audible_shown = true
	_shout.text = "Audible! %s!" % word
	_shout.visible = not _paused
	_point.visible = not _paused


func hide_audible() -> void:
	_audible_shown = false
	_shout.hide()
	_point.hide()


func set_paused(paused: bool) -> void:
	_paused = paused
	_shout.visible = _audible_shown and not paused
	_point.visible = _audible_shown and not paused
	for tween: Tween in _tweens:
		if tween.is_valid():
			if paused:
				tween.pause()
			else:
				tween.play()


func throw(deep: bool) -> void:
	_live = false
	if get_meta("reduce_motion", false):
		return
	var arm: Tween = _motion()
	arm.tween_property(_qb.arm, "rotation_degrees", 105.0, 0.16)
	arm.tween_property(_qb.arm, "rotation_degrees", 0.0, 0.19)
	var flight: Tween = _motion()
	flight.tween_interval(0.15)
	flight.tween_method(_flight.bind(deep), 0.0, 1.0, 1.1 if deep else 0.8)
	if deep:
		flight.tween_callback(_celebrate)


func _flight(progress: float, deep: bool) -> void:
	var end: Vector2 = Vector2(1150, 20) if deep else Vector2(440, 140)
	var peak: Vector2 = Vector2(460, -250) if deep else Vector2(220, -110)
	var offset: Vector2 = Vector2.ZERO.bezier_interpolate(peak, peak, end, progress)
	_ball.position = BALL_SPOT + offset
	_ball.rotation = progress * TAU * 2.0


func sack() -> void:
	_live = false
	if get_meta("reduce_motion", false):
		return
	var close: Tween = _motion()
	close.tween_method(set_rush, _rush, 1.0, 0.26)
	var fall: Tween = _motion()
	fall.tween_interval(0.24)
	fall.tween_property(_qb, "rotation_degrees", -82.0, 0.55).set_trans(Tween.TRANS_BACK)
	var fumble: Tween = _motion()
	fumble.tween_property(_ball, "position", BALL_SPOT + Vector2(-90, -90), 0.3)
	fumble.tween_property(_ball, "position", BALL_SPOT + Vector2(-120, 140), 0.6)
	var spin: Tween = _motion()
	spin.tween_property(_ball, "rotation_degrees", -540.0, 0.9)
	var shake: Tween = _motion()
	shake.tween_interval(0.24)
	for x: float in [8.0, -8.0, 5.0, -5.0, 0.0]:
		shake.tween_property(self, "position:x", x, 0.06)


func _celebrate() -> void:
	var motion: Tween = _motion()
	if _equipped.get("celebration") == "qb.celebration.victory_dance":
		for angle: float in [-14.0, 14.0, -14.0, 0.0]:
			motion.tween_property(_qb, "rotation_degrees", angle, 0.15)
	else:
		_ball.position = BALL_SPOT
		for y: float in [558.0, 505.0, 558.0]:
			motion.tween_property(_ball, "position:y", y, 0.15)


func _motion() -> Tween:
	var tween: Tween = create_tween()
	_tweens.append(tween)
	return tween


func _picture(texture: Texture2D, dimensions: Vector2) -> TextureRect:
	var picture: TextureRect = TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.texture = texture
	picture.size = dimensions
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(picture)
	return picture
