extends Control
## A cosmetic-only miniature field and QB. No engine or gameplay access.

const PlayerToken = preload("res://skins/qb/scripts/player_token.gd")
const Appearance = preload("res://skins/qb/scripts/qb_appearance.gd")
const PLAYER_SCALE: float = 2.5
const DANCE_SECONDS: float = 0.25

var _player: Node2D
var _equipped: Dictionary = {}
var _motion: Tween


func _ready() -> void:
	_player = PlayerToken.new()
	_player.number = 7
	_player.trim_color = Appearance.CREAM
	_player.scale = Vector2.ONE * PLAYER_SCALE
	add_child(_player)
	resized.connect(queue_redraw)
	set_equipment(_equipped)


func set_equipment(equipped: Dictionary) -> void:
	_equipped = equipped.duplicate()
	if _motion != null and _motion.is_valid():
		_motion.kill()
	if is_instance_valid(_player):
		_player.rotation = 0.0
		_player.apply_equipment(_equipped)
		if _equipped.get("celebration") == "qb.celebration.victory_dance":
			_motion = create_tween().set_loops(2)
			_motion.tween_property(_player, "rotation", -0.18, DANCE_SECONDS)
			_motion.tween_property(_player, "rotation", 0.18, DANCE_SECONDS)
			_motion.tween_property(_player, "rotation", 0.0, DANCE_SECONDS)
	queue_redraw()


func _draw() -> void:
	var turf: Color = Appearance.stadium_color(str(_equipped.get("stadium", "")))
	draw_rect(Rect2(Vector2.ZERO, size), turf)
	for step: int in range(1, 5):
		var y: float = size.y * step / 5.0
		draw_line(Vector2(12, y), Vector2(size.x - 12, y), Color(1, 1, 1, 0.15), 2.0)
	if _equipped.get("stadium") == "qb.stadium.night":
		for x: float in [0.12, 0.88]:
			draw_circle(Vector2(size.x * x, 24), 8, Appearance.GOLD)
	if is_instance_valid(_player):
		_player.position = Vector2(size.x / 2.0, size.y * 0.5)
	var ball: Vector2 = Vector2(size.x / 2.0 + 75, size.y * 0.52)
	if _equipped.get("football") == "qb.football.glow":
		draw_circle(ball, 25, Color(0.5, 1, 0.7, 0.2))
	draw_set_transform(ball, -0.4, Vector2(1.35, 0.8))
	draw_circle(Vector2.ZERO, 15, Appearance.football_color(str(_equipped.get("football", ""))))
	draw_line(Vector2(-9, 0), Vector2(9, 0), Appearance.CREAM, 2.0)
