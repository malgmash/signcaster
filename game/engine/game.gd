extends Node
## The public API for skins. Skins call these methods and listen to EventBus, nothing else.
##
## Every method here must match docs/EVENTS.md, "Public methods on Game".
## tests/test_game.gd reads the doc and fails if the two drift apart.
## Most methods forward to the engine autoload that owns the rule.


func _exit_tree() -> void:
	ChallengeManager.end_session("exit")


## Starts a session in [param mode] ("qb" or "wizard").
func start_session(mode: String) -> void:
	ChallengeManager.start_session(mode)


## Ends the session and idles the tracker; reason is "quit" or "exit".
func end_session(reason: String) -> void:
	ChallengeManager.end_session(reason)


## Begins the level [param level_id].
func start_level(level_id: String) -> void:
	ChallengeManager.start_level(level_id)


## All configured levels for a mode, in play order.
func get_level_ids(mode: String) -> PackedStringArray:
	return Difficulty.get_level_ids(mode)


## Current tier, timer, adaptation and word boxes for the debug overlay.
func get_debug_state() -> Dictionary:
	return ChallengeManager.get_debug_state()


## Detached scoring settings for presentation of fast markers and combo multipliers.
func get_scoring_rules() -> Dictionary:
	return Config.get_scoring().duplicate(true)


## Read it input: one typed letter.
func submit_typed_letter(letter: String) -> void:
	ChallengeManager.submit_typed_letter(letter)


## Read it backspace.
func delete_typed_letter() -> void:
	ChallengeManager.delete_typed_letter()


## The player is ready before the study timer ends.
func skip_study() -> void:
	ChallengeManager.skip_study()


## Ends the challenge as a fail.
func give_up() -> void:
	ChallengeManager.give_up()


## Retries the last failed challenge.
func retry() -> void:
	ChallengeManager.retry()


## The skin is done showing the result: go to the next challenge, or finish the level.
func next_challenge() -> void:
	ChallengeManager.next_challenge()


## Pauses or resumes the game.
func set_paused(paused: bool) -> void:
	ChallengeManager.set_paused(paused)


## The tracker's status right now: "connected", "no_hand" or "disconnected".
## Skins call it once when they open; tracker_status_changed tells them about later changes.
func get_tracker_status() -> String:
	return TrackerClient.get_status()


## The shared wallet balance for a HUD or coin counter.
func get_coin_balance() -> int:
	return Economy.get_balance()


## Catalog, ownership, equipment, wallet and unlock state for a mode's store.
func get_store_state(mode: String) -> Dictionary:
	return Store.get_state(mode)


## Buys a store item.
func buy_item(item_id: String) -> void:
	Store.buy(item_id)


## Equips a cosmetic item.
func equip_item(item_id: String) -> void:
	Store.equip(item_id)
