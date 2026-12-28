extends Node
## The challenge state machine: study, live, result. Timers, input checking and grading.
##
## See docs/ARCHITECTURE.md, "Challenge lifecycle", "Grading and points" and "Input checking".
## Every transition emits the matching EventBus signal from docs/EVENTS.md.
## Time comes only from Clock, so tests can step it with Clock.advance() and tick().

const STATE_IDLE: String = "idle"
const STATE_STUDY: String = "study"
const STATE_LIVE: String = "live"
const STATE_SUCCEEDED: String = "succeeded"
const STATE_FAILED: String = "failed"
const STATE_RETRY_OFFERED: String = "retry_offered"
const STATE_REWARD: String = "reward"
const STATE_LEVEL_DONE: String = "level_done"

const DIRECTION_READ_IT: String = "read_it"
const DIRECTION_SIGN_IT: String = "sign_it"
const REASON_TIMEOUT: String = "timeout"
const REASON_GAVE_UP: String = "gave_up"
const GRADE_FAST: String = "fast"
const GRADE_SLOW: String = "slow"
const GRADE_FAIL: String = "fail"
const ID_FORMAT: String = "c_%06d"
const LETTERS: String = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"

var _state: String = STATE_IDLE
var _mode: String = ""
var _level_id: String = ""
var _level_tier: Dictionary = {}
var _daily_date: String = ""
var _level_words: Array[Dictionary] = []
var _word_index: int = -1
var _challenge: Dictionary = {}
var _typed: String = ""
var _challenges_made: int = 0
var _fast_streak: int = 0
var _level_results: Dictionary = {}
var _level_coins: int = 0
var _level_points: int = 0
var _used_words: PackedStringArray = []
var _audible_done: bool = false
var _bubble_hidden: bool = false
var _bubble_started_at: float = 0.0
var _unavailable_announced: bool = false
var _tracker_client: Node = null
var _tracker_was_connected: bool = false

var _paused: bool = false
var _phase_started_at: float = 0.0
var _paused_total: float = 0.0
var _paused_at: float = 0.0


func _init(tracker: Node = null) -> void:
	# Tests supply a socket-free tracker; the game uses the autoload.
	_tracker_client = tracker


func _process(_delta: float) -> void:
	tick()


## Starts a session in [param mode] ("qb" or "wizard").
func start_session(mode: String) -> void:
	if not Config.MODES.has(mode):
		push_error("ChallengeManager: unknown mode '%s'" % mode)
		return
	_mode = mode
	_challenges_made = 0
	_level_id = ""
	_level_tier = {}
	_daily_date = ""
	DailyChallenge.cancel_active()
	_state = STATE_IDLE
	_challenge = {}
	_typed = ""
	Difficulty.reset_group()
	WordBank.start_session()
	_unavailable_announced = false
	_tracker_was_connected = _tracker().is_tracker_connected()
	set_paused(false)
	_tracker().idle()
	# Equipped slots are queried through Game; the skin id still identifies the mode.
	EventBus.session_started.emit(mode, mode)


## Ends the session without grading an unfinished challenge, and idles the tracker.
func end_session(reason: String) -> void:
	if _mode.is_empty():
		return
	_state = STATE_IDLE
	_mode = ""
	_level_id = ""
	_level_tier = {}
	_daily_date = ""
	DailyChallenge.cancel_active()
	_level_words.clear()
	_challenge = {}
	_typed = ""
	set_paused(false)
	_tracker().idle()
	EventBus.session_ended.emit(reason)


## Begins the level [param level_id] and its first challenge.
func start_level(level_id: String) -> void:
	if _mode.is_empty():
		push_error("ChallengeManager: call start_session() before start_level()")
		return
	# Starting over mid-challenge would leave the skin showing a timer that never ends.
	if _state == STATE_STUDY or _state == STATE_LIVE:
		push_warning("ChallengeManager: give up or finish the challenge before start_level()")
		return
	var tier: Dictionary = Difficulty.get_tier(level_id)
	if tier.is_empty() or level_id.get_slice(".", 0) != _mode:
		push_error("ChallengeManager: '%s' is not a %s level" % [level_id, _mode])
		return
	var words: Array[Dictionary] = WordBank.pick_words(tier, _mode, Difficulty.challenges_for(tier))
	_daily_date = ""
	_begin_level(level_id, tier, words)


## Starts the prepared daily through the same challenge lifecycle and beginner rules.
func start_daily(definition: Dictionary) -> bool:
	if _mode.is_empty() or _state in [STATE_STUDY, STATE_LIVE] or definition.is_empty():
		return false
	var id: String = definition.get("id", "")
	if id.get_slice(".", 0) != _mode:
		return false
	_daily_date = definition["date"]
	var words: Array[Dictionary] = []
	words.assign(definition["words"])
	_begin_level(id, definition["tier"], words)
	return _state == STATE_STUDY


func _begin_level(level_id: String, tier: Dictionary, words: Array[Dictionary]) -> void:
	if words.is_empty():
		push_error("ChallengeManager: no words fit level '%s'" % level_id)
		return
	_level_words = words
	_level_tier = tier.duplicate(true)
	_level_id = level_id
	Difficulty.start_level(level_id)
	_level_results.clear()
	_level_coins = 0
	_level_points = 0
	if _daily_date.is_empty():
		DailyChallenge.cancel_active()
		Economy.record_reached(level_id)
	_used_words.clear()
	for entry: Dictionary in _level_words:
		_used_words.append(entry["id"])
	_word_index = -1
	_fast_streak = 0
	_state = STATE_IDLE
	var is_boss: bool = tier.get("is_boss", false)
	EventBus.level_started.emit(level_id, Difficulty.get_level_index(level_id), is_boss)
	_advance()


## Goes to the next challenge after a result, or finishes the level after the last one.
func next_challenge() -> void:
	if _state != STATE_REWARD and _state != STATE_RETRY_OFFERED:
		return
	# A declined retry passes through Reward on its way on (see the lifecycle diagram).
	_state = STATE_REWARD
	_advance()


## Ends the study phase early and starts the live timer.
func skip_study() -> void:
	if _state == STATE_STUDY and not _paused:
		_start_live()


## Checks a typed letter against the next expected letter (Read it).
func submit_typed_letter(letter: String) -> void:
	_check_live_events()
	_fallback_if_needed()
	if not _accepts_typing():
		return
	var typed: String = letter.to_upper()
	if typed.length() != 1 or not LETTERS.contains(typed):
		return
	if _time_left() <= 0.0:
		_fail(REASON_TIMEOUT)
		return
	var word: String = _challenge["word"]
	var index: int = _typed.length()
	if typed != word[index]:
		EventBus.letter_rejected.emit(_challenge["id"], typed, index)
		return
	_accept_letter(typed)


## Removes the last accepted letter (Read it only).
func delete_typed_letter() -> void:
	if not _accepts_typing() or _typed.is_empty():
		return
	_typed = _typed.left(-1)
	EventBus.letter_removed.emit(_challenge["id"], _typed.length())


## Checks a signed letter against the next expected letter; wrong guesses are ignored.
func on_signed_letter(letter: String) -> void:
	_check_live_events()
	_fallback_if_needed()
	if _state != STATE_LIVE or _paused or _challenge["direction"] != DIRECTION_SIGN_IT:
		return
	if _time_left() <= 0.0:
		_fail(REASON_TIMEOUT)
		return
	var word: String = _challenge["word"]
	if letter.length() == 1 and letter == word[_typed.length()]:
		_accept_letter(letter)


## Ends the live challenge as a fail with reason "gave_up".
func give_up() -> void:
	if _state == STATE_LIVE:
		_fail(REASON_GAVE_UP)


## Restarts the last failed challenge from its study phase, with the same word.
func retry() -> void:
	if _state == STATE_RETRY_OFFERED:
		# The same target gets the current assistance; an already fired audible is not repeated.
		_challenge["live_seconds"] = Difficulty.live_seconds_for(_level_tier, _mode)
		_start_study()


## Freezes or resumes the study and live timers. Input is ignored while paused.
func set_paused(paused: bool) -> void:
	if paused == _paused:
		return
	if paused:
		_paused_at = Clock.now()
	else:
		_paused_total += Clock.now() - _paused_at
	_paused = paused
	_fallback_if_needed()
	_update_tracker_activity()
	EventBus.paused_changed.emit(paused)


## Runs the timers. Called every frame; tests call it after Clock.advance().
func tick() -> void:
	var connected: bool = _tracker().is_tracker_connected()
	if connected and not _tracker_was_connected:
		_update_tracker_activity()
	_tracker_was_connected = connected
	# Disconnects also apply while paused, without restarting either phase clock.
	_fallback_if_needed()
	if _paused:
		return
	if _state == STATE_STUDY:
		var study_seconds: float = _challenge["study_seconds"]
		if study_seconds > 0.0 and _phase_elapsed() >= study_seconds:
			_start_live()
	elif _state == STATE_LIVE:
		var time_left: float = _time_left()
		var live_seconds: float = _challenge["live_seconds"]
		EventBus.timer_ticked.emit(_challenge["id"], maxf(time_left, 0.0) / live_seconds)
		if time_left <= 0.0:
			_fail(REASON_TIMEOUT)
		else:
			_check_live_events()


## Grades a success. [param prior_fasts] is the fast streak before this challenge.
## Returns the result dictionary from EVENTS.md.
func grade_result(time_left: float, live_seconds: float, prior_fasts: int) -> Dictionary:
	var scoring: Dictionary = Config.get_scoring()
	var ratio: float = time_left / live_seconds
	var is_fast: bool = ratio >= float(scoring["fast_threshold"])
	var multiplier: float = minf(
		1.0 + float(scoring["combo_step"]) * prior_fasts, float(scoring["combo_cap"])
	)
	return {
		"grade": GRADE_FAST if is_fast else GRADE_SLOW,
		"remaining_ratio": ratio,
		"time_used": live_seconds - time_left,
		"points": roundi(float(scoring["base_points"]) * (1.0 + ratio) * multiplier),
		"combo": prior_fasts + 1 if is_fast else 0,
		"coins": 0,  # Grading is pure; _succeed pays this result exactly once.
	}


## The current state name, for the debug skin and tests.
func get_state() -> String:
	return _state


## The current challenge dictionary (see EVENTS.md), or {} before the first one.
func get_challenge() -> Dictionary:
	return _challenge


## True while the timers are frozen.
func is_paused() -> bool:
	return _paused


## A detached debug snapshot with current timing, tier and learning progress.
func get_debug_state() -> Dictionary:
	var tier: Dictionary = _level_tier
	return {
		"level_id": _level_id,
		"tier_id": tier.get("id", ""),
		"live_seconds": _challenge.get("live_seconds", 0.0),
		"factor": Difficulty.get_factor(),
		"recent_results": Difficulty.get_recent_results(),
		"progress": WordBank.get_progress(),
	}


func _advance() -> void:
	_word_index += 1
	if _word_index >= _level_words.size():
		_state = STATE_LEVEL_DONE
		_complete_level()
		return
	_audible_done = false
	_challenge = _make_challenge(_level_words[_word_index])
	_state = STATE_IDLE
	EventBus.challenge_created.emit(_challenge)
	_start_study()


func _make_challenge(entry: Dictionary) -> Dictionary:
	var tier: Dictionary = _level_tier
	_challenges_made += 1
	var twist: Variant = tier.get("twist")
	return {
		"id": ID_FORMAT % _challenges_made,
		"word": str(entry["word"]),
		"word_id": str(entry["id"]),
		"direction": _pick_direction(tier),
		"study_seconds": Difficulty.study_seconds_for(_mode),
		"live_seconds": Difficulty.live_seconds_for(tier, _mode),
		"bubble_style": Difficulty.bubble_style_for(tier, _mode),
		"bubble_seconds": _bubble_seconds(Difficulty.bubble_style_for(tier, _mode)),
		"is_review": WordBank.is_due(entry["id"]),
		"twist": "" if twist == null else str(twist),
		"index_in_level": _word_index,
		"level_size": _level_words.size(),
	}


func _start_study() -> void:
	WordBank.introduce(_challenge["word_id"])
	_typed = ""
	_state = STATE_STUDY
	_restart_phase_clock()
	_fallback_if_needed()
	_tracker().idle()
	EventBus.study_started.emit(_challenge["id"], _challenge["study_seconds"])


func _start_live() -> void:
	_fallback_if_needed()
	EventBus.study_ended.emit(_challenge["id"])
	_state = STATE_LIVE
	_restart_phase_clock()
	_bubble_hidden = false
	_bubble_started_at = 0.0
	EventBus.live_started.emit(
		_challenge["id"], _challenge["live_seconds"], _challenge["bubble_style"]
	)
	_update_tracker_activity()


func _succeed() -> void:
	var result: Dictionary = grade_result(_time_left(), _challenge["live_seconds"], _fast_streak)
	_fast_streak = result["combo"]
	_state = STATE_SUCCEEDED
	_tracker().idle()
	result["coins"] = Economy.award_challenge(result["grade"])
	_level_coins += int(result["coins"])
	_level_points += int(result["points"])
	_record(result["grade"], true)
	EventBus.challenge_succeeded.emit(_challenge["id"], result)
	_state = STATE_REWARD


func _fail(reason: String) -> void:
	_fast_streak = 0
	_state = STATE_FAILED
	_tracker().idle()
	_record(GRADE_FAIL, false)
	var word: String = _challenge["word"]
	EventBus.challenge_failed.emit(_challenge["id"], reason, _typed.length(), word.length())
	_state = STATE_RETRY_OFFERED
	EventBus.retry_offered.emit(_challenge["id"])


func _record(grade: String, success: bool) -> void:
	# The final attempt replaces this slot's grade, so retries cannot inflate level stars.
	_level_results[_word_index] = grade
	Difficulty.record_result(grade)
	WordBank.record_result(_challenge["word_id"], success)


func _accepts_typing() -> bool:
	return _state == STATE_LIVE and not _paused and _challenge["direction"] == DIRECTION_READ_IT


func _accept_letter(letter: String) -> void:
	var index: int = _typed.length()
	_typed += letter
	EventBus.letter_accepted.emit(_challenge["id"], letter, index)
	if _typed.length() == str(_challenge["word"]).length():
		_succeed()


func _tracker() -> Node:
	return _tracker_client if _tracker_client != null else TrackerClient


func _pick_direction(tier: Dictionary) -> String:
	var direction: String = Difficulty.direction_for(tier)
	if direction == DIRECTION_SIGN_IT and not _tracker().is_tracker_connected():
		_announce_unavailable()
		return DIRECTION_READ_IT
	return direction


func _complete_level() -> void:
	var successes: int = 0
	var fasts: int = 0
	for grade: String in _level_results.values():
		successes += 1 if grade != GRADE_FAIL else 0
		fasts += 1 if grade == GRADE_FAST else 0
	var total: int = _level_words.size()
	var stars: int = Economy.stars_for(successes, fasts, total)
	var perfect: bool = successes == total
	_level_coins += Economy.award_level(perfect)
	if _daily_date.is_empty():
		Economy.record_level(_level_id, stars, _level_points)
	else:
		_level_coins += DailyChallenge.complete()
	EventBus.level_completed.emit(_level_id, stars, _level_coins, perfect)


func _bubble_seconds(style: String) -> float:
	return float(Config.get_difficulty()["presentation"].get(style + "_seconds", 0.0))


func _check_live_events() -> void:
	if _state != STATE_LIVE or _paused or _time_left() <= 0.0:
		return
	var elapsed: float = _phase_elapsed()
	var settings: Dictionary = Config.get_difficulty()["presentation"]
	var audible_at: float = float(_challenge["live_seconds"]) * float(settings["audible_at_ratio"])
	if not _audible_done and _challenge["twist"] == "audible" and elapsed >= audible_at:
		_change_word()
	# TODO: decoy waits for reviewed sign media and a separate design pass.
	var visible_seconds: float = float(_challenge["bubble_seconds"])
	if (
		not _bubble_hidden
		and visible_seconds > 0.0
		and elapsed - _bubble_started_at >= visible_seconds
	):
		_bubble_hidden = true
		EventBus.bubble_style_changed.emit(_challenge["id"], "hidden")


func _change_word() -> void:
	_audible_done = true
	var entry: Dictionary = WordBank.pick_alternate(_level_tier, _mode, _used_words)
	if entry.is_empty():
		return
	_used_words.append(entry["id"])
	_challenge["word_id"] = entry["id"]
	_challenge["word"] = entry["word"]
	_challenge["is_review"] = WordBank.is_due(entry["id"])
	_typed = ""
	_bubble_hidden = false
	_bubble_started_at = _phase_elapsed()
	_update_tracker_activity()
	EventBus.word_changed.emit(_challenge["id"], _challenge["word"])
	EventBus.bubble_style_changed.emit(_challenge["id"], _challenge["bubble_style"])


func _fallback_if_needed() -> void:
	if _state != STATE_STUDY and _state != STATE_LIVE:
		return
	if _challenge["direction"] != DIRECTION_SIGN_IT or _tracker().is_tracker_connected():
		return
	_challenge["direction"] = DIRECTION_READ_IT
	_tracker().idle()
	EventBus.challenge_direction_changed.emit(_challenge["id"], DIRECTION_READ_IT)
	_announce_unavailable()


func _announce_unavailable() -> void:
	if _unavailable_announced:
		return
	_unavailable_announced = true
	EventBus.sign_it_unavailable.emit("disconnected")


func _update_tracker_activity() -> void:
	if _state == STATE_LIVE and not _paused and _challenge["direction"] == DIRECTION_SIGN_IT:
		_tracker().expect(_challenge["id"], _challenge["word"])
	else:
		_tracker().idle()


func _restart_phase_clock() -> void:
	_phase_started_at = Clock.now()
	_paused_total = 0.0
	# If the game is paused as a phase starts, that pause only counts from the phase start.
	_paused_at = _phase_started_at


func _phase_elapsed() -> float:
	var paused_now: float = Clock.now() - _paused_at if _paused else 0.0
	return Clock.now() - _phase_started_at - _paused_total - paused_now


func _time_left() -> float:
	return float(_challenge["live_seconds"]) - _phase_elapsed()
