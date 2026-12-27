extends Node
## Catalog-backed cosmetic purchases and equipment, held in memory until M10.

var _owned: PackedStringArray = []
var _equipped: Dictionary = {}
var _defaults: Dictionary = {}
var _wallet_override: Node


func _init(wallet: Node = null) -> void:
	_wallet_override = wallet


func _ready() -> void:
	from_dict({})


## A detached copy of the catalog for a mode.
func get_catalog(mode: String) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	items.assign(Config.get_store_catalog(mode).get("items", []).duplicate(true))
	return items


## Buys an unlocked item once, using the documented purchase failure reasons.
func buy(item_id: String) -> void:
	var item: Dictionary = _item(item_id)
	if item.is_empty():
		EventBus.purchase_failed.emit(item_id, "locked")
	elif is_owned(item_id):
		EventBus.purchase_failed.emit(item_id, "already_owned")
	elif not is_unlocked(item_id):
		EventBus.purchase_failed.emit(item_id, "locked")
	else:
		# Ownership precedes coins_changed, so a reentrant click cannot charge twice.
		_owned.append(item_id)
		if not _wallet().spend(int(item["price"]), "purchase:" + item_id):
			_owned.remove_at(_owned.find(item_id))
			EventBus.purchase_failed.emit(item_id, "not_enough_coins")
			return
		EventBus.item_purchased.emit(item_id)


## Equips an owned item in its mode and slot; invalid or redundant requests do nothing.
func equip(item_id: String) -> void:
	if not is_owned(item_id):
		return
	var item: Dictionary = _item(item_id)
	var mode: String = item_id.get_slice(".", 0)
	var slot: String = item["slot"]
	var key: String = mode + "." + slot
	if get_equipped(mode, slot) == item_id:
		return
	_equipped[key] = item_id
	EventBus.item_equipped.emit(slot, item_id)


## True for catalog items already owned, including the free starting items.
func is_owned(item_id: String) -> bool:
	return _owned.has(item_id) and not _item(item_id).is_empty()


## True when a catalog item's per-mode star or level requirement has been met.
func is_unlocked(item_id: String) -> bool:
	var item: Dictionary = _item(item_id)
	if item.is_empty():
		return false
	var unlock: Variant = item.get("unlock")
	if unlock == null:
		return true
	var mode: String = item_id.get_slice(".", 0)
	if unlock.get("type") == "stars":
		return _wallet().get_total_stars(mode) >= int(unlock["stars"])
	if unlock.get("type") == "level":
		var level_id: String = unlock.get("level_id", "")
		return level_id.get_slice(".", 0) == mode and _wallet().has_reached_level(level_id)
	return false


## Equipped catalog item for a mode/slot, falling back to its free starting item.
func get_equipped(mode: String, slot: String) -> String:
	var key: String = mode + "." + slot
	var item_id: String = str(_equipped.get(key, ""))
	if _valid_equipment(key, item_id):
		return item_id
	return str(_defaults.get(key, ""))


## Detached skin-facing snapshot: wallet, per-mode stars, items and equipped slot ids.
func get_state(mode: String) -> Dictionary:
	var items: Array[Dictionary] = get_catalog(mode)
	var equipped: Dictionary = {}
	for item: Dictionary in items:
		var item_id: String = item["id"]
		var slot: String = item["slot"]
		equipped[slot] = get_equipped(mode, slot)
		item["owned"] = is_owned(item_id)
		item["equipped"] = equipped[slot] == item_id
		item["unlocked"] = is_unlocked(item_id)
	return {
		"balance": _wallet().get_balance(),
		"stars": _wallet().get_total_stars(mode),
		"items": items,
		"equipped": equipped,
	}


## A detached inventory snapshot in the save-file format.
func to_dict() -> Dictionary:
	return {"owned_items": Array(_owned), "equipped": _equipped.duplicate(true)}


## Restores inventory without charging; future item ids are retained but never activated.
func from_dict(data: Dictionary) -> void:
	_owned.clear()
	_equipped.clear()
	_defaults.clear()
	for mode: String in Config.MODES:
		for item: Dictionary in get_catalog(mode):
			if int(item["price"]) == 0:
				var key: String = mode + "." + str(item["slot"])
				_owned.append(item["id"])
				_defaults[key] = item["id"]
	_equipped = _defaults.duplicate()
	var owned: Variant = data.get("owned_items", [])
	if owned is Array or owned is PackedStringArray:
		for item_id: Variant in owned:
			if item_id is String and not _owned.has(item_id):
				_owned.append(item_id)
	var equipped: Variant = data.get("equipped", {})
	if not equipped is Dictionary:
		return
	for key: Variant in equipped:
		var item_id: Variant = equipped[key]
		if key is String and item_id is String:
			if _valid_equipment(key, item_id) or _item(item_id).is_empty():
				_equipped[key] = item_id


func _valid_equipment(key: String, item_id: String) -> bool:
	var item: Dictionary = _item(item_id)
	return (
		not item.is_empty()
		and _owned.has(item_id)
		and key == item_id.get_slice(".", 0) + "." + str(item["slot"])
	)


func _item(item_id: String) -> Dictionary:
	var mode: String = item_id.get_slice(".", 0)
	for item: Dictionary in Config.get_store_catalog(mode).get("items", []):
		if item.get("id") == item_id:
			return item
	return {}


func _wallet() -> Node:
	return _wallet_override if _wallet_override != null else Economy
