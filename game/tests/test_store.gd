extends GutTest
## Transactions use an isolated wallet and the real catalogs.

const StoreScript = preload("res://engine/store.gd")
const EconomyScript = preload("res://engine/economy.gd")

const METHODS: PackedStringArray = ["get_catalog", "buy", "equip", "is_owned", "get_equipped"]

var _wallet: Node
var _store: Node


func before_each() -> void:
	_wallet = autofree(EconomyScript.new())
	_store = autofree(StoreScript.new(_wallet))
	_store.from_dict({})
	watch_signals(EventBus)


func test_free_items_start_owned_and_equipped_in_both_modes() -> void:
	for mode: String in ["qb", "wizard"]:
		for item: Dictionary in _store.get_catalog(mode):
			assert_eq(_store.is_owned(item["id"]), int(item["price"]) == 0)
			if int(item["price"]) == 0:
				assert_eq(_store.get_equipped(mode, item["slot"]), item["id"])


func test_purchase_requires_funds_charges_once_and_does_not_auto_equip() -> void:
	_store.buy("qb.jersey.retro")
	assert_signal_emitted_with_parameters(
		EventBus, "purchase_failed", ["qb.jersey.retro", "not_enough_coins"]
	)
	assert_false(_store.is_owned("qb.jersey.retro"))
	_wallet.add_coins(300, "test")
	_store.buy("qb.jersey.retro")
	assert_true(_store.is_owned("qb.jersey.retro"))
	assert_eq(_wallet.get_balance(), 0)
	assert_eq(_store.get_equipped("qb", "jersey"), "qb.jersey.home")
	assert_signal_emitted_with_parameters(EventBus, "item_purchased", ["qb.jersey.retro"])
	_store.buy("qb.jersey.retro")
	assert_signal_emitted_with_parameters(
		EventBus, "purchase_failed", ["qb.jersey.retro", "already_owned"], 1
	)
	assert_signal_emit_count(EventBus, "item_purchased", 1)


func test_equip_requires_ownership_and_changes_only_its_slot() -> void:
	_store.equip("qb.helmet.gold")
	_store.equip("unknown.item")
	assert_signal_not_emitted(EventBus, "item_equipped")
	_wallet.add_coins(500, "test")
	_store.buy("qb.helmet.gold")
	_store.equip("qb.helmet.gold")
	_store.equip("qb.helmet.gold")
	assert_signal_emitted_with_parameters(EventBus, "item_equipped", ["helmet", "qb.helmet.gold"])
	assert_signal_emit_count(EventBus, "item_equipped", 1)
	assert_eq(_store.get_equipped("qb", "jersey"), "qb.jersey.home")
	assert_eq(_store.get_equipped("wizard", "hat"), "wizard.hat.starter")


func test_stadium_needs_thirty_best_qb_stars_even_with_enough_coins() -> void:
	_wallet.add_coins(1200, "test")
	for id: String in Difficulty.get_level_ids("wizard"):
		_wallet.record_level(id, 3, 100)
	_store.buy("qb.stadium.night")
	assert_signal_emitted_with_parameters(
		EventBus, "purchase_failed", ["qb.stadium.night", "locked"]
	)
	assert_eq(_wallet.get_balance(), 1200)
	var levels: PackedStringArray = Difficulty.get_level_ids("qb")
	for i: int in range(9):
		_wallet.record_level(levels[i], 3, 100)
	_wallet.record_level(levels[9], 2, 100)
	assert_false(_store.is_unlocked("qb.stadium.night"))
	_wallet.record_level(levels[9], 3, 100)
	assert_true(_store.is_unlocked("qb.stadium.night"))
	_store.buy("qb.stadium.night")
	assert_true(_store.is_owned("qb.stadium.night"))
	assert_eq(_wallet.get_balance(), 0)


func test_level_unlock_uses_reached_level_and_unknown_items_fail_safely() -> void:
	var item: Dictionary = Config.get_store_catalog("qb")["items"][6]
	var original: Variant = item["unlock"]
	item["unlock"] = {"type": "level", "level_id": "qb.group_2.1"}
	assert_false(_store.is_unlocked(item["id"]))
	_wallet.record_reached("qb.group_2.1")
	assert_true(_store.is_unlocked(item["id"]))
	item["unlock"] = original
	_store.buy("unknown.item")
	assert_signal_emitted_with_parameters(EventBus, "purchase_failed", ["unknown.item", "locked"])
	assert_eq(_store.get_catalog("unknown"), [])


func test_inventory_round_trip_preserves_future_ids_but_never_activates_them() -> void:
	_store.from_dict(
		{
			"owned_items": ["qb.jersey.retro", "future.item", "qb.jersey.retro"],
			"equipped":
			{
				"qb.jersey": "qb.jersey.retro",
				"qb.helmet": "qb.helmet.gold",
				"future.slot": "future.item"
			}
		}
	)
	assert_eq(_store.get_equipped("qb", "jersey"), "qb.jersey.retro")
	assert_eq(_store.get_equipped("qb", "helmet"), "qb.helmet.home")
	assert_false(_store.is_owned("future.item"))
	var state: Dictionary = _store.to_dict()
	assert_eq(state["owned_items"].count("qb.jersey.retro"), 1)
	_store.from_dict(JSON.parse_string(JSON.stringify(state)))
	assert_eq(_store.to_dict(), state)
	assert_signal_not_emitted(EventBus, "coins_changed")
	assert_signal_not_emitted(EventBus, "item_equipped")
	state["equipped"].clear()
	assert_eq(_store.get_equipped("qb", "jersey"), "qb.jersey.retro")


func test_reentrant_purchase_cannot_double_charge() -> void:
	_wallet.add_coins(1000, "test")
	var again: Callable = func(_balance: int, _delta: int, _reason: String) -> void:
		_store.buy("qb.jersey.retro")
	EventBus.coins_changed.connect(again)
	_store.buy("qb.jersey.retro")
	EventBus.coins_changed.disconnect(again)
	assert_eq(_wallet.get_balance(), 700)
	assert_signal_emit_count(EventBus, "item_purchased", 1)


func test_store_snapshot_cannot_change_prices_or_gameplay() -> void:
	var difficulty: Dictionary = Config.get_difficulty().duplicate(true)
	var scoring: Dictionary = Config.get_scoring().duplicate(true)
	_wallet.add_coins(1000, "test")
	_store.buy("qb.jersey.retro")
	_store.equip("qb.jersey.retro")
	var snapshot: Dictionary = _store.get_state("qb")
	snapshot["items"][6]["price"] = 0
	snapshot["equipped"]["jersey"] = "qb.jersey.home"
	assert_eq(_store.get_catalog("qb")[6]["price"], 500.0)
	assert_eq(_store.get_equipped("qb", "jersey"), "qb.jersey.retro")
	assert_eq(Config.get_difficulty(), difficulty)
	assert_eq(Config.get_scoring(), scoring)


func test_has_its_public_api() -> void:
	for method: String in METHODS:
		assert_true(Store.has_method(method), "Store.%s() is missing" % method)
