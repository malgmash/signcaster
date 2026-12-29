# gdlint: disable=max-public-methods
extends Node
## This facade deliberately exposes all documented skin operations in one place.
## The public API for skins. Skins call these methods and listen to EventBus, nothing else.
##
## Every method here must match docs/EVENTS.md, "Public methods on Game".
## tests/test_game.gd reads the doc and fails if the two drift apart.
## Most methods forward to the engine autoload that owns the rule.

const Profile = preload("res://engine/profile.gd")
const SaveSchema = preload("res://engine/save_schema.gd")

var _profile: Node


func _ready() -> void:
	# Command-line scripts include GUT and render harnesses. They must opt into test storage.
	var args: PackedStringArray = OS.get_cmdline_args()
	if Engine.is_editor_hint() or args.has("-s") or args.has("--script"):
		return
	_profile = Profile.new()
	add_child(_profile)
	_profile.open(SaveSystem)


func _exit_tree() -> void:
	ChallengeManager.end_session("exit")
	if is_instance_valid(_profile):
		_profile.save_on_exit()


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


## Save availability and a friendly persistent notice, including startup recovery messages.
func get_save_status() -> Dictionary:
	return SaveSystem.get_status()


## Detached saved preferences, including any fields retained from a future version.
func get_settings() -> Dictionary:
	return (
		_profile.get_settings() if is_instance_valid(_profile) else SaveSchema.SETTINGS.duplicate()
	)


## Applies valid settings and queues a safe save; false leaves the previous values intact.
func set_settings(changes: Dictionary) -> bool:
	if is_instance_valid(_profile):
		return _profile.set_settings(changes)
	return false


## Latest settings error, including a port that could not be opened at startup.
func get_settings_error() -> String:
	return _profile.get_settings_error() if is_instance_valid(_profile) else ""


## Daily status for a mode; reading never starts a session.
func get_daily_state(mode: String) -> Dictionary:
	return DailyChallenge.get_state(mode)


## Queues daily entry from the menu without starting gameplay.
func request_daily(mode: String) -> bool:
	return DailyChallenge.request(mode)


## Starts a queued daily after the destination skin has started its session.
func start_daily(mode: String) -> bool:
	if ChallengeManager.get_state() != "idle":
		return false
	var definition: Dictionary = DailyChallenge.consume_request(mode)
	if definition.is_empty():
		return false
	if ChallengeManager.start_daily(definition):
		return true
	DailyChallenge.cancel_active()
	return false


## Debug builds only: sets a local date between levels, or clears the override with empty text.
func set_debug_date(date: String) -> bool:
	if not OS.is_debug_build() or ChallengeManager.get_state() in ["study", "live"]:
		return false
	if date.is_empty():
		Clock.clear_fake_calendar()
		return true
	var day: int = Clock.day_number(date)
	if day < 0:
		return false
	Clock.set_fake_calendar(day * Clock.SECONDS_PER_DAY)
	return true
