extends HBoxContainer
## Plain daily/date controls for deterministic local playtests.


func _enter_tree() -> void:
	EventBus.streak_updated.connect(_streak_updated)


func _ready() -> void:
	$Play.pressed.connect(_play)
	$Apply.pressed.connect(_apply_date)
	$System.pressed.connect(_system_date)
	$Refresh.timeout.connect(_refresh)
	_refresh()


func _exit_tree() -> void:
	EventBus.streak_updated.disconnect(_streak_updated)


func _play() -> void:
	var mode: String = "qb" if get_node("%ModePicker").selected == 0 else "wizard"
	if Game.request_daily(mode):
		Game.end_session("quit")
		Game.start_session(mode)
		Game.start_daily(mode)
	_refresh()


func _apply_date() -> void:
	if not Game.set_debug_date($Date.text):
		$Status.text = "Finish or leave play first; use YYYY-MM-DD."
	else:
		_refresh()


func _system_date() -> void:
	Game.set_debug_date("")
	_refresh()


func _streak_updated(_days: int, _freezes: int) -> void:
	_refresh()


func _refresh() -> void:
	var state: Dictionary = Game.get_daily_state("qb")
	$Status.text = (
		"%s | Streak: %d | Freezes: %d" % [state["date"], state["days"], state["freezes"]]
	)
	$Play.disabled = not state["available"] or state["active"]
	$Apply.disabled = not OS.is_debug_build()
	$System.disabled = not OS.is_debug_build()
