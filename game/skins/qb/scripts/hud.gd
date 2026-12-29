extends Control
## Play markers are indexed by challenge slot, so a retry replaces its previous result.

const Style = preload("res://skins/qb/scripts/qb_style.gd")

var _grades: Array[String] = []
var _play: int = 0
var _seconds: float = 0.0
var _rules: Dictionary = {}
var _combo_multiplier: float = 1.0


func configure(rules: Dictionary) -> void:
	_rules = rules
	%PocketTimer.warn_below = float(rules["fast_threshold"])
	%FastMarker.position.x = (
		%PocketTimer.position.x + %PocketTimer.size.x * float(rules["fast_threshold"])
	)


func reset_drive() -> void:
	_grades.clear()
	set_points(0)
	set_combo(0)


func set_play(group: int, drive: int, play: int, plays_in_drive: int) -> void:
	$ComboLabel.text = "COMBO x%.1f" % _combo_multiplier
	$ModeLabel.text = "QB MODE  /  SEASON %d" % group
	$DriveLabel.text = "DRIVE %d   /   PLAY %d OF %d" % [drive, play, plays_in_drive]
	_play = play - 1
	_grades.resize(plays_in_drive)
	_grades[_play] = ""
	_draw_dots()


func mark_result(grade: String) -> void:
	_grades[_play] = grade
	_draw_dots()


func set_points(points: int) -> void:
	$PointsLabel.text = "%d PTS" % points


func set_combo(combo: int) -> void:
	_combo_multiplier = minf(1.0 + combo * float(_rules["combo_step"]), float(_rules["combo_cap"]))
	$ComboLabel.text = "NEXT PLAY x%.1f" % _combo_multiplier


func start_timer(seconds: float) -> void:
	_seconds = seconds
	%TimerPanel.show()
	set_timer(1.0)


func set_timer(ratio: float) -> void:
	%SecondsLabel.text = "%.1f s" % maxf(0.0, ratio * _seconds)


func _draw_dots() -> void:
	for child: Node in $Dots.get_children():
		$Dots.remove_child(child)
		child.queue_free()
	for i: int in range(_grades.size()):
		var dot: Label = Label.new()
		dot.custom_minimum_size = Vector2(24, 24)
		dot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		dot.add_theme_font_size_override("font_size", 13)
		var grade: String = _grades[i]
		var color: Color = Style.bad(self) if grade == "fail" else Style.good(self)
		var completed: bool = not grade.is_empty()
		dot.text = (char(10007) if grade == "fail" else char(10003)) if completed else str(i + 1)
		var fill: Color = color if completed else Color(1, 1, 1, 0.1)
		var border: Color = Color.WHITE if i == _play and not completed else fill
		dot.add_theme_stylebox_override("normal", Style.box(fill, 12, border))
		dot.add_theme_color_override("font_color", Color("06210f") if completed else Color.WHITE)
		$Dots.add_child(dot)


func set_daily(date: String) -> void:
	$ModeLabel.text = "QB / DAILY " + date
	$DriveLabel.text = "Play %d of %d" % [_play + 1, _grades.size()]
