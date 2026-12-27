extends Node
## Word packs, spaced repetition boxes and word picking.
##
## Progress is held in memory until saves arrive in M10.
## See docs/ARCHITECTURE.md, "Picking the next challenge".

## The mode whose words must all be kid_safe.
const KIDS_MODE: String = "wizard"
## Packs with this unlock type are open from the start.
const DEFAULT_UNLOCK: String = "default"

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _session_count: int = 0
var _progress: Dictionary = {}


func _ready() -> void:
	_rng.randomize()


## Makes word picking repeatable. For tests.
func set_seed(new_seed: int) -> void:
	_rng.seed = new_seed


## Advances the review calendar when the player enters a mode.
func start_session() -> void:
	_session_count += 1


## Clears in-memory progress and the session calendar, useful for a fresh-profile test.
func reset_progress() -> void:
	_progress.clear()
	_session_count = 0


## Records a word as introduced when study starts, even if the player quits before grading.
func introduce(word_id: String) -> void:
	if not _progress.has(word_id) and not get_word(word_id).is_empty():
		_progress[word_id] = {
			"box": 1, "last_seen_session": _session_count, "seen": 0, "correct": 0
		}


## True when a previously introduced word is due in the current session.
func is_due(word_id: String) -> bool:
	if not _progress.has(word_id):
		return false
	var entry: Dictionary = _progress[word_id]
	var intervals: Array = Config.get_difficulty()["review"]["due_every_sessions"]
	return _session_count - int(entry["last_seen_session"]) >= int(intervals[int(entry["box"]) - 1])


## A detached snapshot in the documented save format; no data is written to disk.
func get_progress() -> Dictionary:
	return {"session_count": _session_count, "words": _progress.duplicate(true)}


## Picks distinct eligible words, mixing due review with learning and a capped number of new words.
## Short introductory levels honor the cap instead of repeating words to fill the level.
func pick_words(tier: Dictionary, mode: String, count: int) -> Array[Dictionary]:
	var pool: Array[Dictionary] = _matching_words(tier, mode)
	_shuffle(pool)
	var current: Array[Dictionary] = []
	var due: Array[Dictionary] = []
	var new_count: int = 0
	var cap: int = int(Config.get_difficulty()["modes"][mode]["max_new_words_per_level"])
	for entry: Dictionary in pool:
		var word_id: String = entry["id"]
		if is_due(word_id):
			due.append(entry)
		elif _progress.has(word_id):
			current.append(entry)
		elif new_count < cap:
			current.append(entry)
			new_count += 1
	var size: int = mini(maxi(count, 0), current.size() + due.size())
	var share: float = float(Config.get_difficulty()["review"]["review_share"]) * size
	# Stochastic rounding preserves 30% across small levels (rather than always rounding down).
	var reviews: int = floori(share) + (1 if _rng.randf() < share - floorf(share) else 0)
	var picked: Array[Dictionary] = due.slice(0, mini(reviews, due.size()))
	picked.append_array(current.slice(0, mini(size - picked.size(), current.size())))
	if picked.size() < size:
		picked.append_array(due.slice(mini(reviews, due.size()), due.size()))
	picked = picked.slice(0, size)
	_shuffle(picked)
	return picked


## Picks a familiar alternate without consuming new-word slots or repeating a level word.
func pick_alternate(tier: Dictionary, mode: String, excluded: PackedStringArray) -> Dictionary:
	var pool: Array[Dictionary] = _matching_words(tier, mode)
	_shuffle(pool)
	for entry: Dictionary in pool:
		if _progress.has(entry["id"]) and not excluded.has(entry["id"]):
			return entry
	return {}


## Records a success or miss, updates the Leitner box and restarts its due interval.
func record_result(word_id: String, success: bool) -> void:
	introduce(word_id)
	if not _progress.has(word_id):
		return
	var entry: Dictionary = _progress[word_id]
	var boxes: int = int(Config.get_difficulty()["review"]["boxes"])
	entry["box"] = mini(int(entry["box"]) + 1, boxes) if success else 1
	entry["last_seen_session"] = _session_count
	entry["seen"] += 1
	entry["correct"] += 1 if success else 0


## The word entry for [param word_id], or an empty dictionary if unknown.
func get_word(word_id: String) -> Dictionary:
	for pack: Dictionary in Config.get_word_packs():
		for entry: Dictionary in pack.get("words", []):
			if entry.get("id", "") == word_id:
				return entry
	return {}


func _matching_words(tier: Dictionary, mode: String) -> Array[Dictionary]:
	var lengths: Array = tier.get("word_length", [])
	if lengths.size() != 2:
		push_error("WordBank: tier '%s' has no word_length range" % tier.get("id", "?"))
		return []
	var shortest: int = int(lengths[0])
	var longest: int = int(lengths[1])
	var words: Array[Dictionary] = []
	for pack: Dictionary in Config.get_word_packs():
		if pack.get("unlock", {}).get("type", "") != DEFAULT_UNLOCK:
			continue
		for entry: Dictionary in pack.get("words", []):
			var length: int = str(entry.get("word", "")).length()
			if length < shortest or length > longest:
				continue
			if mode == KIDS_MODE and not entry.get("kid_safe", false):
				continue
			words.append(entry)
	return words


# Fisher-Yates with our own generator, so set_seed() controls the order.
func _shuffle(items: Array[Dictionary]) -> void:
	for i: int in range(items.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var swap: Dictionary = items[i]
		items[i] = items[j]
		items[j] = swap
