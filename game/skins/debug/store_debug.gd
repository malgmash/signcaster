extends VBoxContainer
## Plain controls for observing both catalogs through the same Game API as the QB store.

var _mode: String = "qb"
var _items: Array = []
var _picker: OptionButton
var _wallet: Label
var _result: Label


func _ready() -> void:
	_wallet = Label.new()
	add_child(_wallet)
	_picker = OptionButton.new()
	_picker.fit_to_longest_item = false
	add_child(_picker)
	var actions: HBoxContainer = HBoxContainer.new()
	add_child(actions)
	for action: String in ["Buy", "Equip"]:
		var button: Button = Button.new()
		button.text = action
		button.pressed.connect(_act.bind(action))
		actions.add_child(button)
	_result = Label.new()
	_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_result)
	EventBus.coins_changed.connect(_on_coins_changed)
	EventBus.stars_changed.connect(_on_stars_changed)
	EventBus.item_purchased.connect(_on_item_purchased)
	EventBus.item_equipped.connect(_on_item_equipped)
	EventBus.purchase_failed.connect(_on_purchase_failed)
	_refresh()


func set_mode(mode: String) -> void:
	_mode = mode
	_refresh()


func _refresh() -> void:
	var state: Dictionary = Game.get_store_state(_mode)
	_items = state["items"]
	_wallet.text = "%d coins | %d %s stars" % [state["balance"], state["stars"], _mode]
	var selected: int = maxi(0, _picker.selected)
	_picker.clear()
	for item: Dictionary in _items:
		var status: String = "equipped" if item["equipped"] else "owned"
		if not item["owned"]:
			status = "%d coins" % int(item["price"]) if item["unlocked"] else "locked"
		_picker.add_item("%s (%s)" % [item["name"], status])
	_picker.select(mini(selected, _picker.item_count - 1))


func _act(action: String) -> void:
	var item_id: String = _items[_picker.selected]["id"]
	if action == "Buy":
		Game.buy_item(item_id)
	else:
		Game.equip_item(item_id)


func _on_coins_changed(_balance: int, delta: int, reason: String) -> void:
	_refresh()
	_result.text = "Coins %+d: %s" % [delta, reason]


func _on_stars_changed(level_id: String, stars: int) -> void:
	_refresh()
	_result.text = "%s: %d best stars" % [level_id, stars]


func _on_item_purchased(item_id: String) -> void:
	_refresh()
	_result.text = "Purchased: " + item_id


func _on_item_equipped(slot: String, item_id: String) -> void:
	_refresh()
	_result.text = "%s equipped: %s" % [slot, item_id]


func _on_purchase_failed(item_id: String, reason: String) -> void:
	_refresh()
	_result.text = "%s: %s" % [item_id, reason]
