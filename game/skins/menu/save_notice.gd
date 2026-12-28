extends PanelContainer
## Shared skin notification. Late-opening screens query status instead of missing load events.


func _ready() -> void:
	EventBus.save_reset.connect(_changed)
	EventBus.save_failed.connect(_changed)
	EventBus.save_completed.connect(_refresh)
	$Row/Dismiss.pressed.connect(hide)
	_refresh()


func _exit_tree() -> void:
	EventBus.save_reset.disconnect(_changed)
	EventBus.save_failed.disconnect(_changed)
	EventBus.save_completed.disconnect(_refresh)


func _changed(_reason: String) -> void:
	_refresh()


func _refresh() -> void:
	var message: String = Game.get_save_status()["message"]
	if $Row/Message.text != message:
		$Row/Message.text = message
		visible = not message.is_empty()
