extends Control
## Store controller: catalog state comes through Game, updates arrive through EventBus.

signal closed

const Appearance = preload("res://skins/wizard/scripts/wizard_appearance.gd")
const ItemCard = preload("res://skins/wizard/store/store_item_card.gd")
const MODE: String = "wizard"
const CATEGORY_NAMES: Dictionary = {
	"robe": "Robes",
	"wand": "Wands",
	"hat": "Hats",
	"spell_color": "Spells",
	"pet": "Pets",
	"boots": "Boots"
}
const PREVIEW_HEIGHT: float = 330.0
const EXTENDED_INFO_PREVIEW_HEIGHT: float = 280.0
const PROTOTYPE_SIZE: Vector2 = Vector2(1280, 720)

var _other_store: Control

var _state: Dictionary = {}
var _cards: Dictionary = {}
var _selected: String = ""
var _confirmed: String = ""
var _filters: Dictionary = {}

@onready var _coins: HBoxContainer = %Coins
@onready var _preview: Control = %Preview
@onready var _name_label: Label = %ItemName
@onready var _description: Label = %Description
@onready var _feedback: Label = %Feedback


func _ready() -> void:
	resized.connect(_fit_stage)
	_fit_stage()
	%BackButton.pressed.connect(close)
	%ToastTimer.timeout.connect(%ToastLayer.hide)
	EventBus.coins_changed.connect(_on_coins_changed)
	EventBus.item_purchased.connect(_on_item_purchased)
	EventBus.purchase_failed.connect(_on_purchase_failed)
	EventBus.item_equipped.connect(_on_item_equipped)
	%QbTab.pressed.connect(_switch_store)
	EventBus.stars_changed.connect(_on_stars_changed)
	_refresh()
	_build_filters()
	var items: Array = _state["items"].duplicate()
	items.sort_custom(_shop_order)
	for item: Dictionary in items:
		var card: Control = ItemCard.new()
		var item_id: String = item["id"]
		card.update_state(item, int(_state["balance"]))
		%Grid.add_child(card)
		card.selected.connect(_select)
		card.action_requested.connect(_act)
		_cards[item_id] = card
	_select("")


func open() -> void:
	_confirmed = ""
	_selected = ""
	_refresh()
	_filter_items("")
	%ToastLayer.hide()
	show()
	%BackButton.grab_focus()


func close() -> void:
	_confirmed = ""
	%ToastTimer.stop()
	%ToastLayer.hide()
	hide()
	closed.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	_state = Game.get_store_state(MODE)
	_coins.set_amount(int(_state["balance"]))
	%Stars.text = "%d Wizard stars" % int(_state["stars"])
	_refresh_cards()
	_show_preview()


func _refresh_cards() -> void:
	for item: Dictionary in _state["items"]:
		if _cards.has(item["id"]):
			_cards[item["id"]].update_state(item, int(_state["balance"]), item["id"] == _confirmed)


func _select(item_id: String) -> void:
	if item_id != _selected:
		_confirmed = ""
		_refresh_cards()
	_selected = item_id
	_show_preview()


func _show_preview() -> void:
	var equipment: Dictionary = _state.get("equipped", {}).duplicate()
	var item: Dictionary = _find_item(_selected)
	if item.is_empty():
		_name_label.text = "Wizard Shop"
		_description.text = "Hover an item to try it on."
	else:
		equipment[item["slot"]] = item["id"]
		_name_label.text = str(item["name"])
		_description.text = "%s · Cosmetic only" % str(item["slot"]).capitalize()
		if not item["unlocked"]:
			var rule: Dictionary = item["unlock"]
			_description.text = (
				"Unlocks at %d Wizard stars" % int(rule["stars"])
				if rule.get("type") == "stars"
				else "Unlocks with progress"
			)
	var note: String = Appearance.placeholder_note(equipment)
	if not note.is_empty():
		_description.text += "\n" + note
	# Leave room for the pending-art explanation without clipping the session note.
	_preview.custom_minimum_size.y = (
		EXTENDED_INFO_PREVIEW_HEIGHT
		if equipment.get("pet") == "wizard.pet.baby_dragon"
		else PREVIEW_HEIGHT
	)
	_preview.set_equipment(equipment)


func _act(item_id: String) -> void:
	_select(item_id)
	var item: Dictionary = _find_item(item_id)
	if item.is_empty():
		return
	if item["owned"]:
		_confirmed = ""
		Game.equip_item(item_id)
	elif not item["unlocked"] or int(item["price"]) > int(_state["balance"]):
		_confirmed = ""
		Game.buy_item(item_id)
	elif _confirmed != item_id:
		_confirmed = item_id
		_refresh_cards()
	else:
		_confirmed = ""
		Game.buy_item(item_id)


func _filter_items(slot: String) -> void:
	_confirmed = ""
	_select("")
	for item: Dictionary in _state["items"]:
		_cards[item["id"]].visible = slot.is_empty() or item["slot"] == slot
	for category: String in _filters:
		_filters[category].set_pressed_no_signal(category == slot)
	%Scroll.scroll_vertical = 0


func _build_filters() -> void:
	_add_filter("", "All")
	for item: Dictionary in _state["items"]:
		var slot: String = item["slot"]
		if not _filters.has(slot):
			_add_filter(slot, str(CATEGORY_NAMES.get(slot, slot.capitalize())))
	_filters[""].set_pressed_no_signal(true)


func _add_filter(slot: String, title: String) -> void:
	var button: Button = Button.new()
	button.text = title
	button.theme_type_variation = &"CategoryButton"
	button.toggle_mode = true
	button.pressed.connect(_filter_items.bind(slot))
	%Categories.add_child(button)
	_filters[slot] = button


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
			"Unlocks at %d Wizard stars. You have %d. Keep playing to earn more!"
			% [int(rule["stars"]), int(_state["stars"])]
		)
	return (
		"Reach %s to unlock this item. Keep playing!" % str(rule.get("level_id", "the next path"))
	)


func _on_coins_changed(balance: int, _delta: int, _reason: String) -> void:
	_state["balance"] = balance
	_coins.set_amount(balance, visible)
	_refresh_cards()


func _on_item_purchased(item_id: String) -> void:
	_refresh()
	var item: Dictionary = _find_item(item_id)
	if not item.is_empty():
		_toast("%s is yours! Select Equip to wear it." % str(item["name"]))


func _on_purchase_failed(item_id: String, reason: String) -> void:
	_refresh()
	var item: Dictionary = _find_item(item_id)
	if item.is_empty():
		return
	match reason:
		"not_enough_coins":
			_feedback.text = (
				"You need %d more coins for %s. Earn coins by finishing waves."
				% [maxi(0, int(item["price"]) - int(_state["balance"])), str(item["name"])]
			)
		"locked":
			_feedback.text = _unlock_message(item)
		"already_owned":
			_feedback.text = "You already own %s. Select Equip to wear it." % str(item["name"])

	_toast(_feedback.text)


func _on_item_equipped(_slot: String, item_id: String) -> void:
	_refresh()
	var item: Dictionary = _find_item(item_id)
	if not item.is_empty():
		_toast("%s equipped. Ready for the next path!" % str(item["name"]))


func _toast(message: String) -> void:
	_feedback.text = message
	%ToastLayer.show()
	%ToastTimer.start()


func _fit_stage() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var factor: float = minf(size.x / PROTOTYPE_SIZE.x, size.y / PROTOTYPE_SIZE.y)
	%Stage.scale = Vector2.ONE * factor
	%Stage.position = (size - PROTOTYPE_SIZE * factor) / 2.0


func set_other_store(other: Control) -> void:
	_other_store = other
	%QbTab.disabled = false


func _switch_store() -> void:
	if not is_instance_valid(_other_store):
		return
	_confirmed = ""
	%ToastTimer.stop()
	%ToastLayer.hide()
	hide()
	_other_store.open()


func _on_stars_changed(_level_id: String, _stars: int) -> void:
	_refresh()
