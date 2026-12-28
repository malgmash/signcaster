extends GutTest
## Wallet rewards, per-mode progression and save-data conversion.

const EconomyScript = preload("res://engine/economy.gd")
var _wallet: Node


func before_each() -> void:
	_wallet = autofree(EconomyScript.new())
	watch_signals(EventBus)


func test_has_its_public_api() -> void:
	for method: String in [
		"get_balance",
		"award_challenge",
		"award_level",
		"spend",
		"stars_for",
		"to_dict",
		"from_dict"
	]:
		assert_true(Economy.has_method(method), "Economy.%s() is missing" % method)


func test_rewards_and_exact_balance_spend_emit_reasons() -> void:
	assert_eq(_wallet.award_challenge("fast"), 15)
	assert_signal_emitted_with_parameters(EventBus, "coins_changed", [15, 15, "challenge_fast"])
	assert_eq(_wallet.award_challenge("slow"), 10)
	assert_eq(_wallet.award_challenge("fail"), 0)
	assert_eq(_wallet.award_challenge("invalid"), 0)
	assert_eq(_wallet.award_level(false), 0)
	assert_eq(_wallet.award_level(true), 25)
	assert_eq(_wallet.get_balance(), 50)
	assert_false(_wallet.spend(51, "test"))
	assert_false(_wallet.spend(-1, "test"))
	assert_true(_wallet.spend(0, "test"))
	assert_eq(_wallet.add_coins(-10, "test"), 0)
	assert_signal_emit_count(EventBus, "coins_changed", 3)
	assert_true(_wallet.spend(50, "purchase:test"))
	assert_eq(_wallet.get_balance(), 0)
	assert_signal_emitted_with_parameters(EventBus, "coins_changed", [0, -50, "purchase:test"])


func test_best_results_do_not_inflate_unlocks_on_replay() -> void:
	_wallet.record_level("qb.group_1.1", 2, 600)
	_wallet.record_level("qb.group_1.1", 1, 700)
	_wallet.record_level("qb.group_1.1", 3, 500)
	_wallet.record_level("wizard.group_1.1", 3, 400)
	assert_eq(_wallet.get_total_stars("qb"), 3)
	assert_eq(_wallet.get_total_stars("wizard"), 3)
	assert_eq(_wallet.to_dict()["levels"]["qb.group_1.1"], {"best_stars": 3, "best_points": 700})
	assert_signal_emit_count(EventBus, "stars_changed", 3)
	assert_eq(_wallet.get_balance(), 0, "Recording best results is not another coin payout")


func test_level_unlocks_use_configured_order_within_one_mode() -> void:
	assert_false(_wallet.has_reached_level("qb.group_2.1"))
	_wallet.record_reached("wizard.group_4.4")
	assert_false(_wallet.has_reached_level("qb.group_2.1"))
	_wallet.record_reached("qb.group_2.2")
	assert_true(_wallet.has_reached_level("qb.group_2.1"))
	assert_false(_wallet.has_reached_level("qb.group_2.3"))
	assert_false(_wallet.has_reached_level("qb.group_99.1"))
	assert_eq(_wallet.get_total_stars("qb"), 0)


func test_save_data_round_trips_through_json_without_awarding_coins() -> void:
	(
		_wallet
		. from_dict(
			{
				"wallet": {"coins": 325.0, "future": "keep"},
				"levels":
				{
					"qb.group_1.1": {"best_stars": 2.0, "best_points": 600.0, "future": true},
					"qb.group_future.1": {"best_stars": 3, "best_points": 100},
				}
			}
		)
	)
	assert_eq(_wallet.get_balance(), 325)
	assert_eq(_wallet.get_total_stars("qb"), 2)
	assert_signal_not_emitted(EventBus, "coins_changed")
	assert_signal_not_emitted(EventBus, "stars_changed")
	var copy: Dictionary = _wallet.to_dict()
	_wallet.from_dict(JSON.parse_string(JSON.stringify(copy)))
	assert_eq(_wallet.to_dict(), copy)
	copy["wallet"]["coins"] = 0
	copy["levels"].clear()
	assert_eq(_wallet.get_balance(), 325)
	assert_eq(_wallet.get_total_stars("qb"), 2)


func test_invalid_save_values_cannot_mint_coins_or_stars() -> void:
	for bad: Variant in [-1, 1.5, "500", true, INF, NAN]:
		_wallet.from_dict({"wallet": {"coins": bad}})
		assert_eq(_wallet.get_balance(), 0)
	(
		_wallet
		. from_dict(
			{
				"wallet": [],
				"levels":
				{
					"qb.group_1.1": {"best_stars": 99, "best_points": -2},
					"qb.group_1.2": [],
				}
			}
		)
	)
	assert_eq(_wallet.get_total_stars("qb"), 0)
	assert_eq(_wallet.to_dict()["levels"]["qb.group_1.1"]["best_points"], 0)
	_wallet.from_dict({"wallet": {"coins": EconomyScript.MAX_COINS}})
	assert_eq(_wallet.add_coins(1, "overflow"), 0)


func test_stars_use_the_approved_threshold_boundaries() -> void:
	assert_eq(Economy.stars_for(0, 0, 0), 0)
	assert_eq(Economy.stars_for(0, 0, 4), 1)
	assert_eq(Economy.stars_for(2, 2, 4), 1)
	assert_eq(Economy.stars_for(3, 3, 4), 2)
	assert_eq(Economy.stars_for(4, 1, 4), 2)
	assert_eq(Economy.stars_for(4, 2, 4), 3)
	assert_eq(Economy.stars_for(4, 4, 6), 1)
	assert_eq(Economy.stars_for(5, 5, 6), 2)
	assert_eq(Economy.stars_for(6, 3, 6), 3)
	assert_eq(Economy.stars_for(2, 1, 2), 3)
	assert_eq(Economy.stars_for(3, 1, 3), 2)
	assert_eq(Economy.stars_for(3, 2, 3), 3)
