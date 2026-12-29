extends Node2D
## Only timer events advance the monster. All other movement is decorative.

const Character = preload("res://skins/wizard/scripts/wizard_character.gd")
const Appearance = preload("res://skins/wizard/scripts/wizard_appearance.gd")
const Backdrop = preload("res://skins/menu/menu_backdrop.gd")
const MONSTER: Texture2D = preload("res://skins/menu/art/monster.svg")
const WIZARD_SPOT: Vector2 = Vector2(200, 720 - 150 - 140 * 190.0 / 130.0)
const MONSTER_SPOT: Vector2 = Vector2(1030, 580)
const APPROACH_DISTANCE: float = 640.0

var _wizard: Control
var _monster: TextureRect
var _backdrop: ColorRect
var _spell: Polygon2D
var _sparkles: CPUParticles2D
var _shout: Label
var _tweens: Array[Tween] = []
var _paused: bool = false
var _live: bool = false
var _elapsed: float = 0.0
var _approach: float = 0.0
var _boss: bool = false
var _change_shown: bool = false


func _ready() -> void:
	_backdrop = Backdrop.new()
	_backdrop.size = Vector2(1280, 720)
	_backdrop.world = 2
	_backdrop.moving = false
	add_child(_backdrop)
	_monster = TextureRect.new()
	_monster.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_monster.texture = MONSTER
	_monster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_monster.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_monster)
	_wizard = Character.new()
	_wizard.size = Vector2(140, 140 * 190.0 / 130.0)
	_wizard.pivot_offset = _wizard.size * Vector2(0.5, 0.9)
	add_child(_wizard)
	_spell = Polygon2D.new()
	_spell.polygon = _star(12.0)
	_spell.color = Color("8edcff")
	add_child(_spell)
	_sparkles = CPUParticles2D.new()
	_sparkles.emitting = false
	_sparkles.one_shot = true
	_sparkles.amount = 42
	_sparkles.texture = preload("res://skins/wizard/art/star.svg")
	_sparkles.lifetime = 0.9
	_sparkles.explosiveness = 1.0
	_sparkles.spread = 180
	_sparkles.initial_velocity_min = 65
	_sparkles.initial_velocity_max = 200
	_sparkles.gravity = Vector2(0, 90)
	_sparkles.scale_amount_min = 0.3
	_sparkles.scale_amount_max = 0.7
	_sparkles.color = Color("ffe27a")
	_sparkles.hue_variation_min = -0.3
	_sparkles.hue_variation_max = 0.3
	add_child(_sparkles)
	_shout = Label.new()
	_shout.position = Vector2(360, 335)
	_shout.add_theme_font_size_override("font_size", 24)
	_shout.add_theme_color_override("font_color", Color("ffe27a"))
	add_child(_shout)
	set_boss(false)
	reset_path()


func _process(delta: float) -> void:
	if get_meta("reduce_motion", false):
		return
	if _paused:
		return
	_elapsed += delta
	if _live:
		_wizard.position.y = WIZARD_SPOT.y - 4 * (0.5 - 0.5 * cos(_elapsed * TAU / 2.4))
		_pose_monster()


func set_equipment(equipped: Dictionary) -> void:
	_wizard.apply_equipment(equipped)
	var colors: PackedColorArray = Appearance.spell_colors(equipped)
	_spell.color = colors[0]
	var ramp: Gradient = Gradient.new()
	for i: int in range(colors.size()):
		if i < ramp.get_point_count():
			ramp.set_color(i, colors[i])
			ramp.set_offset(i, float(i) / (colors.size() - 1))
		else:
			ramp.add_point(float(i) / (colors.size() - 1), colors[i])
	_sparkles.color_ramp = ramp
	_sparkles.color = Color.WHITE
	_sparkles.hue_variation_min = 0.0
	_sparkles.hue_variation_max = 0.0


func set_boss(boss: bool) -> void:
	_boss = boss
	_monster.size = Vector2.ONE * (208 if boss else 160)
	_monster.pivot_offset = _monster.size * Vector2(0.5, 0.8)
	_pose_monster()


func reset_path() -> void:
	for tween: Tween in _tweens:
		if tween.is_valid():
			tween.kill()
	_tweens.clear()
	_live = false
	_elapsed = 0.0
	_wizard.position = WIZARD_SPOT
	_wizard.reset_pose()
	_monster.scale = Vector2.ONE
	_monster.modulate.a = 1.0
	_spell.hide()
	_sparkles.emitting = false
	_sparkles.hide()
	hide_spell_change()
	set_approach(0.0)


func start_live() -> void:
	_live = true


func set_approach(progress: float) -> void:
	_approach = clampf(progress, 0.0, 1.0)
	_pose_monster()


func _pose_monster() -> void:
	var bob: float = (
		sin(_elapsed * PI / 0.5) if _live and not get_meta("reduce_motion", false) else 0.0
	)
	_monster.position = MONSTER_SPOT - Vector2(APPROACH_DISTANCE * _approach, _monster.size.y)
	_monster.position.y -= 6 * absf(bob)
	_monster.rotation_degrees = bob * 4


func spell_changed(_word: String) -> void:
	_change_shown = true
	_shout.text = "New spell! Look at the bubble."
	_shout.visible = not _paused


func hide_spell_change() -> void:
	_change_shown = false
	_shout.hide()


func set_paused(paused: bool) -> void:
	_paused = paused
	_wizard.set_paused(paused)
	_backdrop.set_process(not paused)
	_sparkles.speed_scale = 0.0 if paused else 1.0
	_shout.visible = _change_shown and not paused
	for tween: Tween in _tweens:
		if tween.is_valid():
			if paused:
				tween.pause()
			else:
				tween.play()


func cast(_fast: bool) -> void:
	_live = false
	if get_meta("reduce_motion", false):
		return
	_spell.position = _wizard.position + _wizard.size * Vector2(123.0 / 130.0, 78.0 / 190.0)
	_spell.scale = Vector2.ONE
	_spell.show()
	var zap: Tween = _motion()
	zap.tween_property(_wizard.tip, "scale", Vector2.ONE * 2.2, 0.18)
	zap.tween_property(_wizard.tip, "scale", Vector2.ONE, 0.27)
	var flight: Tween = _motion()
	flight.tween_property(_spell, "position", _monster.position + _monster.size / 2.0, 0.35)
	flight.tween_callback(_poof)


func _poof() -> void:
	_spell.hide()
	_sparkles.position = _monster.position + _monster.size / 2.0
	_sparkles.show()
	_sparkles.restart()
	var puff: Tween = _motion()
	puff.tween_property(_monster, "scale", Vector2.ONE * 1.25, 0.18)
	puff.tween_property(_monster, "scale", Vector2.ZERO, 0.27)


func bonk() -> void:
	_live = false
	if get_meta("reduce_motion", false):
		return
	var approach: Tween = _motion()
	approach.tween_method(set_approach, _approach, 1.0, 0.26)
	approach.tween_callback(_glitter_burp)
	var wobble: Tween = _motion()
	for angle: float in [-22.0, 16.0, -8.0, 0.0]:
		wobble.tween_property(_wizard, "rotation_degrees", angle, 0.25)
	var hat: Tween = _motion()
	hat.tween_property(_wizard.hat, "position", Vector2(-38, -100), 0.4)
	hat.parallel().tween_property(_wizard.hat, "rotation_degrees", -55.0, 0.4)
	hat.tween_property(_wizard.hat, "position", Vector2.ZERO, 0.7)
	hat.parallel().tween_property(_wizard.hat, "rotation_degrees", 0.0, 0.7)


func _glitter_burp() -> void:
	_sparkles.position = _monster.position + _monster.size * Vector2(0.5, 0.6)
	_sparkles.show()
	_sparkles.restart()


func _motion() -> Tween:
	var tween: Tween = create_tween()
	_tweens.append(tween)
	return tween


func _star(radius: float) -> PackedVector2Array:
	var points: PackedVector2Array = []
	for i: int in range(10):
		var angle: float = -PI / 2.0 + i * PI / 5.0
		points.append(Vector2.from_angle(angle) * radius * (1.0 if i % 2 == 0 else 0.45))
	return points
