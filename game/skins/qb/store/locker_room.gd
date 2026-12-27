extends Control
## Store controller: catalog state comes through Game, updates arrive through EventBus.

signal closed

const ItemCard = preload("res://skins/qb/store/store_item_card.gd")
const MODE: String = "qb"

var _state: Dictionary = {}
var _cards: Dictionary = {}
var _selected: String = ""

@onready var _coins: HBoxContainer = %Coins
@onready var _preview: Control = %Preview
@onready var _name_label: Label = %ItemName
@onready var _description: Label = %Description
@onready var _action: Button = %Action
@onready var _feedback: Label = %Feedback


func _ready() -> void:
	%BackButton.pressed.connect(close)
	_action.pressed.connect(func() -> void: _act(_selected))
	%Filter.item_selected.connect(_filter_items)
	EventBus.coins_changed.connect(_on_coins_changed)
	EventBus.item_purchased.connect(_on_item_purchased)
	EventBus.purchase_failed.connect(_on_purchase_failed)
	EventBus.item_equipped.connect(_on_item_equipped)
	_refresh()
	_build_filters()
	var items: Array = _state["items"].duplicate()
	items.sort_custom(_shop_order)
	for item: Dictionary in items:
		var card: PanelContainer = ItemCard.new()
		var item_id: String = item["id"]
		card.update_state(item)
		%Grid.add_child(card)
		card.selected.connect(_select)
		card.action_requested.connect(_act)
		_cards[item_id] = card
	_select(str(items[0]["id"]))


func open() -> void:
	_refresh()
	_feedback.text = "Choose an item to preview it. Buying adds it to your locker."
	show()
	%BackButton.grab_focus()


func close() -> void:
	hide()
	closed.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	_state = Game.get_store_state(MODE)
	_coins.set_amount(int(_state["balance"]))
	%Stars.text = "%d QB stars" % int(_state["stars"])
	for item: Dictionary in _state["items"]:
		if _cards.has(item["id"]):
			_cards[item["id"]].update_state(item)
	if not _selected.is_empty():
		_select(_selected)


func _select(item_id: String) -> void:
	var item: Dictionary = _find_item(item_id)
	if item.is_empty():
		return
	_selected = item_id
	for card_id: String in _cards:
		_cards[card_id].set_selected(card_id == item_id)
	var equipment: Dictionary = _state["equipped"].duplicate()
	equipment[item["slot"]] = item_id
	_preview.set_equipment(equipment)
	_name_label.text = str(item["name"])
	_description.text = "%s preview · Cosmetic only" % str(item["slot"]).capitalize()
	_action.disabled = bool(item["equipped"])
	if item["equipped"]:
		_action.text = "Equipped"
	elif item["owned"]:
		_action.text = "Equip item"
	elif not item["unlocked"]:
		_action.text = "Locked · ● %d" % int(item["price"])
		_description.text = _unlock_message(item)
	else:
		_action.text = "Buy for ● %d" % int(item["price"])


func _act(item_id: String) -> void:
	_select(item_id)
	var item: Dictionary = _find_item(item_id)
	if item.is_empty():
		return
	if item["owned"]:
		Game.equip_item(item_id)
	else:
		Game.buy_item(item_id)


func _filter_items(index: int) -> void:
	var slot: String = str(%Filter.get_item_metadata(index))
	for item: Dictionary in _state["items"]:
		_cards[item["id"]].visible = slot.is_empty() or item["slot"] == slot


func _build_filters() -> void:
	%Filter.clear()
	%Filter.add_item("All equipment")
	%Filter.set_item_metadata(0, "")
	var slots: Array[String] = []
	for item: Dictionary in _state["items"]:
		var slot: String = item["slot"]
		if not slots.has(slot):
			slots.append(slot)
			%Filter.add_item(slot.capitalize())
			%Filter.set_item_metadata(%Filter.item_count - 1, slot)


func _shop_order(left: Dictionary, right: Dictionary) -> bool:
	if left["owned"] != right["owned"]:
		return not bool(left["owned"])
	return int(left["price"]) < int(right["price"])


func _find_item(item_id: String) -> Dictionary:
	for item: Dictionary in _state.get("items", []):
		if item["id"] == item_id:
			return item
	return {}


func _unlock_message(item: Dictionary) -> String:
	var rule: Dictionary = item.get("unlock", {})
	if rule.get("type") == "stars":
		return (
			"Unlocks at %d QB stars. You have %d. Keep playing to earn more!"
			% [int(rule["stars"]), int(_state["stars"])]
		)
	return (
		"Reach %s to unlock this item. Keep playing!" % str(rule.get("level_id", "the next drive"))
	)


func _on_coins_changed(balance: int, _delta: int, _reason: String) -> void:
	_state["balance"] = balance
	_coins.set_amount(balance, visible)


func _on_item_purchased(item_id: String) -> void:
	_refresh()
	var item: Dictionary = _find_item(item_id)
	if not item.is_empty():
		_feedback.text = "%s is yours! Select Equip item to wear it." % str(item["name"])


func _on_purchase_failed(item_id: String, reason: String) -> void:
	_refresh()
	var item: Dictionary = _find_item(item_id)
	if item.is_empty():
		return
	match reason:
		"not_enough_coins":
			_feedback.text = (
				"You need %d more coins for %s. Earn coins by finishing plays."
				% [maxi(0, int(item["price"]) - int(_state["balance"])), str(item["name"])]
			)
		"locked":
			_feedback.text = _unlock_message(item)
		"already_owned":
			_feedback.text = "You already own %s. Select Equip item to wear it." % str(item["name"])


func _on_item_equipped(_slot: String, item_id: String) -> void:
	_refresh()
	var item: Dictionary = _find_item(item_id)
	if not item.is_empty():
		_feedback.text = "%s equipped. Ready for the next drive!" % str(item["name"])
