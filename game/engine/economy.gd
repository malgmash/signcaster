extends Node
## Coins, stars and bonuses. One wallet shared by both modes.
##
## Stars are implemented; coins remain for M8. See docs/GAME_DESIGN.md.


## The current coin balance. TODO(M8)
func get_balance() -> int:
	return 0


## Pays out coins for a successful challenge and returns the amount. TODO(M8)
func award_challenge(_grade: String) -> int:
	return 0


## Pays out the end-of-level bonus and returns the amount. TODO(M8)
func award_level(_perfect: bool) -> int:
	return 0


## Spends [param _amount] coins. Returns false if the wallet is too low. TODO(M8)
func spend(_amount: int, _reason: String) -> bool:
	return false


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
