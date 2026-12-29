extends Node
## Skin bridge: supplies saved presentation preferences to views and dynamically built widgets.

const Presentation = preload("res://ui/accessibility.gd")
const Layouts = preload("res://skins/menu/accessibility_layouts.gd")

var _settings: Dictionary = {}
var _root: Node


static func attach(root: Node) -> void:
	var bridge: Node = load("res://skins/menu/accessibility.gd").new()
	bridge.name = "Accessibility"
	root.add_child(bridge)


func _ready() -> void:
	_root = get_parent()
	EventBus.settings_changed.connect(_apply)
	get_tree().node_added.connect(_node_added)
	_apply(Game.get_settings())


func _exit_tree() -> void:
	EventBus.settings_changed.disconnect(_apply)
	get_tree().node_added.disconnect(_node_added)


func _apply(settings: Dictionary) -> void:
	_settings = settings.duplicate(true)
	Presentation.apply_tree(_root, settings)
	Layouts.apply(_root, float(settings.get("text_scale", 1.0)))


func _node_added(node: Node) -> void:
	if _root.is_ancestor_of(node):
		_apply_added.call_deferred(node.get_instance_id())


func _apply_added(instance: int) -> void:
	var node: Node = instance_from_id(instance) as Node
	if is_instance_valid(node) and _root.is_ancestor_of(node):
		Presentation.apply_node(node, _settings)
