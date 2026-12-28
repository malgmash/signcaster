extends Node
## Coins, stars and bonuses. One wallet shared by both modes.
##
## State stays in memory. M10 will persist to_dict() through SaveSystem.

# Largest whole number that JSON can round-trip without losing a coin.
const MAX_COINS: int = 9007199254740991
const MAX_STARS: int = 3

var _balance: int = 0
var _wallet_fields: Dictionary = {}
var _levels: Dictionary = {}


## The current shared coin balance.
func get_balance() -> int:
	return _balance


## Adds a positive whole-coin amount and emits its reason; returns the amount added.
func add_coins(amount: int, reason: String) -> int:
	if amount <= 0 or amount > MAX_COINS - _balance:
		return 0
	_balance += amount
	EventBus.coins_changed.emit(_balance, amount, reason)
	return amount


## Pays a successful challenge's base reward and optional fast bonus from config.
func award_challenge(grade: String) -> int:
	if grade not in ["fast", "slow"]:
		return 0
	var rules: Dictionary = Config.get_economy()
	var amount: int = int(rules["coins_per_success"])
	if grade == "fast":
		amount += int(rules["fast_bonus"])
	return add_coins(amount, "challenge_" + grade)


## Pays the configured bonus for a perfect level and returns the amount added.
func award_level(perfect: bool) -> int:
	return (
		add_coins(int(Config.get_economy()["perfect_level_bonus"]), "perfect_level")
		if perfect
		else 0
	)


## Spends a nonnegative amount atomically; a zero cost succeeds without a wallet event.
func spend(amount: int, reason: String) -> bool:
	if amount < 0 or amount > _balance:
		return false
	if amount > 0:
		_balance -= amount
		EventBus.coins_changed.emit(_balance, -amount, reason)
	return true


## Records entry into a configured level for level-based store unlocks.
func record_reached(level_id: String) -> void:
	if Difficulty.get_level_index(level_id) >= 0 and not _levels.has(level_id):
		_levels[level_id] = {"best_stars": 0, "best_points": 0}


## Records best stars and points independently; repeats never inflate the star total.
func record_level(level_id: String, stars: int, points: int) -> void:
	if Difficulty.get_level_index(level_id) < 0 or stars < 1 or stars > MAX_STARS or points < 0:
		return
	record_reached(level_id)
	var best: Dictionary = _levels[level_id]
	var improved: bool = stars > int(best["best_stars"])
	best["best_stars"] = maxi(stars, int(best["best_stars"]))
	best["best_points"] = maxi(points, int(best["best_points"]))
	if improved:
		EventBus.stars_changed.emit(level_id, stars)


## Sum of best stars for configured levels of one mode.
func get_total_stars(mode: String) -> int:
	var total: int = 0
	for level_id: String in Difficulty.get_level_ids(mode):
		if _levels.has(level_id):
			total += int(_levels[level_id]["best_stars"])
	return total


## True after entering this level or a later configured level in the same mode.
func has_reached_level(level_id: String) -> bool:
	var required: int = Difficulty.get_level_index(level_id)
	if required < 0:
		return false
	for reached: String in _levels:
		if reached.get_slice(".", 0) == level_id.get_slice(".", 0):
			if Difficulty.get_level_index(reached) >= required:
				return true
	return false


## A detached snapshot of wallet and best level results in the save-file format.
func to_dict() -> Dictionary:
	var wallet: Dictionary = _wallet_fields.duplicate(true)
	wallet["coins"] = _balance
	return {"wallet": wallet, "levels": _levels.duplicate(true)}


## Restores valid whole numbers, preserves unknown fields, and does not award load-time rewards.
func from_dict(data: Dictionary) -> void:
	_wallet_fields = (
		data.get("wallet", {}).duplicate(true) if data.get("wallet") is Dictionary else {}
	)
	_balance = _whole(_wallet_fields.get("coins"), MAX_COINS)
	_levels.clear()
	var levels: Variant = data.get("levels", {})
	if not levels is Dictionary:
		return
	for level_id: Variant in levels:
		if not level_id is String or not levels[level_id] is Dictionary:
			continue
		var entry: Dictionary = levels[level_id].duplicate(true)
		entry["best_stars"] = _whole(entry.get("best_stars"), MAX_STARS)
		entry["best_points"] = _whole(entry.get("best_points"), MAX_COINS)
		_levels[level_id] = entry


func _whole(value: Variant, maximum: int) -> int:
	if not (value is int or value is float):
		return 0
	if not is_finite(float(value)) or value < 0 or value > maximum or value != floorf(float(value)):
		return 0
	return int(value)


## Stars for a finished level; an empty level earns none.
func stars_for(successes: int, fasts: int, total: int) -> int:
	if total <= 0:
		return 0
	var rules: Dictionary = Config.get_scoring()["stars"]
	if successes == total and float(fasts) / total >= float(rules["three_star_fast_rate"]):
		return 3
	if float(successes) / total >= float(rules["two_star_success_rate"]):
		return 2
	return 1
