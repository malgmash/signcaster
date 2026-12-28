extends Node
## One daily completion per local start date, shared across both modes.

const Schema = preload("res://engine/save_schema.gd")

var _streak: Dictionary = {"days": 0, "last_play_date": "", "freezes": 0}
var _daily: Dictionary = {}
var _requested: String = ""
var _active_date: String = ""


## Restores daily claims and streaks without rewards or emitted events.
func from_dict(data: Dictionary) -> void:
	_streak = data.get("streak", {}).duplicate(true) if data.get("streak") is Dictionary else {}
	_daily = data.get("daily", {}).duplicate(true) if data.get("daily") is Dictionary else {}
	_streak["days"] = Schema.whole(_streak.get("days"))
	_streak["freezes"] = mini(
		Schema.whole(_streak.get("freezes")), int(Config.get_economy()["max_streak_freezes"])
	)
	var last: String = str(_streak.get("last_play_date", ""))
	if Clock.day_number(last) < 0:
		last = ""
		_streak["days"] = 0
	_streak["last_play_date"] = last
	var claimed: String = str(_daily.get("last_completed_date", ""))
	# A version 1 streak already represents a completed daily on its last play date.
	if Clock.day_number(claimed) < Clock.day_number(last):
		claimed = last
	_daily["last_completed_date"] = claimed if Clock.day_number(claimed) >= 0 else ""
	_requested = ""
	cancel_active()


## Detached save state, retaining unrecognized fields.
func to_dict() -> Dictionary:
	return {"streak": _streak.duplicate(true), "daily": _daily.duplicate(true)}


## Status for menu and debug views. Reading it never starts a session or awards coins.
func get_state(mode: String) -> Dictionary:
	var date: String = Clock.today()
	var today: int = Clock.day_number(date)
	var claimed: int = Clock.day_number(str(_daily.get("last_completed_date", "")))
	return {
		"date": date,
		"days": _streak["days"],
		"freezes": _streak["freezes"],
		"available": Config.MODES.has(mode) and today > claimed,
		"completed": today == claimed,
		"clock_earlier": today < claimed,
		"active": not _active_date.is_empty(),
		"active_date": _active_date,
		"bonus": int(Config.get_economy()["daily_challenge_bonus"]),
	}


## Queues mode entry only. The destination skin connects its signals before starting play.
func request(mode: String) -> bool:
	if not get_state(mode)["available"]:
		return false
	_requested = mode
	return true


## Consumes a matching menu request and prepares the date's stable word list.
func consume_request(mode: String) -> Dictionary:
	var requested: String = _requested
	_requested = ""
	return prepare(mode) if requested == mode else {}


## Prepares a daily using existing beginner rules; a start date stays fixed across midnight.
func prepare(mode: String) -> Dictionary:
	if not get_state(mode)["available"] or not _active_date.is_empty():
		return {}
	var date: String = Clock.today()
	var tier: Dictionary = Difficulty.get_tier(Config.get_daily()["base_level"][mode])
	var words: Array[Dictionary] = _prepared_words(date, mode, tier)
	if words.is_empty():
		return {}
	var ids: Array[String] = []
	for word: Dictionary in words:
		ids.append(word["id"])
	var prepared: Dictionary = (
		_daily["prepared"].duplicate(true) if _daily.get("prepared") is Dictionary else {}
	)
	prepared.merge({"date": date, "mode": mode, "word_ids": ids}, true)
	_daily["prepared"] = prepared
	_active_date = date
	return {"id": "%s.daily.%s" % [mode, date], "date": date, "tier": tier, "words": words}


## Finishes an active daily once, updating the streak before paying its configured bonus.
func complete() -> int:
	var day: int = Clock.day_number(_active_date)
	if day < 0 or day <= Clock.day_number(str(_daily.get("last_completed_date", ""))):
		return 0
	var gap: int = day - Clock.day_number(str(_streak["last_play_date"]))
	var days: int = int(_streak["days"])
	var freezes: int = int(_streak["freezes"])
	if days > 0 and (gap == 1 or (gap == 2 and freezes > 0)):
		days += 1
		if gap == 2:
			freezes -= 1
	else:
		days = 1
	var rules: Dictionary = Config.get_economy()
	if days % int(rules["streak_freeze_every_days"]) == 0:
		freezes = mini(freezes + 1, int(rules["max_streak_freezes"]))
	_streak.merge({"days": days, "freezes": freezes, "last_play_date": _active_date}, true)
	_daily["last_completed_date"] = _active_date
	cancel_active()
	EventBus.streak_updated.emit(days, freezes)
	return Economy.add_coins(int(rules["daily_challenge_bonus"]), "daily_challenge")


## Abandoning a daily does not claim it or change the streak.
func cancel_active() -> void:
	_active_date = ""


func _prepared_words(date: String, mode: String, tier: Dictionary) -> Array[Dictionary]:
	var cached: Variant = _daily.get("prepared", {})
	var words: Array[Dictionary] = []
	if cached is Dictionary and cached.get("date") == date and cached.get("mode") == mode:
		var ids: Variant = cached.get("word_ids", [])
		if ids is Array:
			for id: Variant in ids:
				var word: Dictionary = WordBank.get_word(str(id))
				if not WordBank.is_eligible(str(id), tier, mode):
					words.clear()
					break
				if words.has(word):
					words.clear()
					break
				words.append(word)
	var new_count: int = 0
	var learned: Dictionary = WordBank.get_progress()["words"]
	for word: Dictionary in words:
		new_count += 0 if learned.has(word["id"]) else 1
	var cap: int = int(Config.get_difficulty()["modes"][mode]["max_new_words_per_level"])
	if (
		not words.is_empty()
		and words.size() <= int(Config.get_daily()["challenges"])
		and new_count <= cap
	):
		return words
	return WordBank.pick_daily(tier, mode, int(Config.get_daily()["challenges"]), hash(date + mode))
