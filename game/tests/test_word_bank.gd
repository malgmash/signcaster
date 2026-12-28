extends GutTest
## WordBank: picking words for a level from the starter pack.
## All progress and randomness are isolated per test.

const METHODS: PackedStringArray = ["pick_words", "record_result", "get_word"]
const THREE_LETTERS: Dictionary = {"id": "test", "word_length": [3, 3]}
const THREE_OR_FOUR: Dictionary = {"id": "test", "word_length": [3, 4]}


func test_restore_preserves_unknown_words_and_valid_review_progress() -> void:
	(
		WordBank
		. restore_progress(
			{
				"session_count": 12,
				"words":
				{
					"starter.blue":
					{
						"box": 3,
						"last_seen_session": 11,
						"seen": 9,
						"correct": 7,
						"future": {"keep": true}
					},
					"future.word": {"box": 1, "last_seen_session": 10, "seen": 2, "correct": 1},
				},
			}
		)
	)
	var progress: Dictionary = WordBank.get_progress()
	assert_eq(progress["session_count"], 12)
	assert_eq(progress["words"]["starter.blue"]["correct"], 7)
	assert_eq(progress["words"]["starter.blue"]["future"], {"keep": true})
	assert_true(progress["words"].has("future.word"))
	assert_false(WordBank.is_due("starter.blue"))
	progress["words"].clear()
	assert_eq(WordBank.get_progress()["words"].size(), 2)


func test_restore_normalizes_invalid_progress_before_word_picking() -> void:
	(
		WordBank
		. restore_progress(
			{
				"session_count": 5,
				"words":
				{
					"starter.blue":
					{
						"box": 900,
						"last_seen_session": 99,
						"seen": -3,
						"correct": true,
					}
				},
			}
		)
	)
	assert_eq(
		WordBank.get_progress()["words"]["starter.blue"],
		{
			"box": 1,
			"last_seen_session": 0,
			"seen": 0,
			"correct": 0,
		}
	)
	assert_true(WordBank.is_due("starter.blue"))


func before_each() -> void:
	WordBank.reset_progress()
	WordBank.set_seed(1)


func _words(picked: Array[Dictionary]) -> PackedStringArray:
	var words: PackedStringArray = []
	for entry: Dictionary in picked:
		words.append(entry["word"])
	return words


func test_has_its_public_api() -> void:
	for method: String in METHODS:
		assert_true(WordBank.has_method(method), "WordBank.%s() is missing" % method)


func test_picks_the_requested_number_without_repeats() -> void:
	_prime()
	var words: PackedStringArray = _words(WordBank.pick_words(THREE_OR_FOUR, "qb", 6))
	assert_eq(words.size(), 6)
	for word: String in words:
		assert_eq(words.count(word), 1, "%s was picked twice" % word)


func test_respects_the_word_length_range() -> void:
	for word: String in _words(WordBank.pick_words(THREE_LETTERS, "qb", 4)):
		assert_eq(word.length(), 3, "%s is not 3 letters" % word)


func test_returns_fewer_when_not_enough_words_fit() -> void:
	var picked: Array[Dictionary] = WordBank.pick_words(THREE_LETTERS, "qb", 100)
	assert_lt(picked.size(), 100)
	assert_gt(picked.size(), 0)


func test_the_same_seed_gives_the_same_words() -> void:
	var first: PackedStringArray = _words(WordBank.pick_words(THREE_OR_FOUR, "qb", 4))
	WordBank.set_seed(1)
	var second: PackedStringArray = _words(WordBank.pick_words(THREE_OR_FOUR, "qb", 4))
	assert_eq(first, second)


func test_wizard_mode_only_picks_kid_safe_words() -> void:
	for entry: Dictionary in WordBank.pick_words(THREE_OR_FOUR, "wizard", 100):
		assert_true(entry.get("kid_safe", false), "%s is not kid_safe" % entry["word"])


func test_get_word_finds_an_entry_by_id() -> void:
	assert_eq(WordBank.get_word("starter.blue")["word"], "BLUE")
	assert_eq(WordBank.get_word("starter.nope"), {})


func test_tier_without_a_length_range_is_reported() -> void:
	assert_eq(WordBank.pick_words({"id": "broken"}, "qb", 4), [])
	assert_push_error("no word_length")


func _prime() -> void:
	for pack: Dictionary in Config.get_word_packs():
		for entry: Dictionary in pack["words"]:
			WordBank.introduce(entry["id"])


func test_new_word_caps_shorten_fresh_levels_without_repeats() -> void:
	assert_eq(WordBank.pick_words(THREE_LETTERS, "qb", 4).size(), 3)
	assert_eq(WordBank.pick_words(THREE_LETTERS, "wizard", 4).size(), 2)
	var first: Array[Dictionary] = WordBank.pick_words(THREE_OR_FOUR, "wizard", 4)
	for entry: Dictionary in first:
		WordBank.introduce(entry["id"])
	var second: Array[Dictionary] = WordBank.pick_words(THREE_OR_FOUR, "wizard", 6)
	assert_eq(second.size(), 4, "Two familiar plus at most two new")
	var new_count: int = 0
	var known: Dictionary = WordBank.get_progress()["words"]
	for entry: Dictionary in second:
		new_count += 0 if known.has(entry["id"]) else 1
	assert_lte(new_count, 2)
	assert_eq(WordBank.pick_words(THREE_OR_FOUR, "qb", 0), [])


func test_boxes_clamp_on_success_and_reset_on_failure() -> void:
	WordBank.start_session()
	WordBank.introduce("starter.blue")
	assert_eq(WordBank.get_progress()["words"]["starter.blue"]["box"], 1)
	for i: int in range(8):
		WordBank.record_result("starter.blue", true)
		assert_eq(WordBank.get_progress()["words"]["starter.blue"]["box"], mini(i + 2, 5))
	WordBank.record_result("starter.blue", false)
	assert_eq(
		WordBank.get_progress()["words"]["starter.blue"],
		{"box": 1, "last_seen_session": 1, "seen": 9, "correct": 8}
	)
	WordBank.record_result("unknown.word", true)
	assert_eq(WordBank.get_progress()["words"].size(), 1)


func test_each_box_becomes_due_at_its_exact_session_interval() -> void:
	var intervals: Array[int] = [1, 2, 4, 8, 16]
	for box: int in range(1, 6):
		WordBank.reset_progress()
		WordBank.start_session()
		WordBank.introduce("starter.blue")
		for _i: int in range(box - 1):
			WordBank.record_result("starter.blue", true)
		for _i: int in range(intervals[box - 1] - 1):
			WordBank.start_session()
		assert_false(WordBank.is_due("starter.blue"))
		WordBank.start_session()
		assert_true(WordBank.is_due("starter.blue"))
		WordBank.record_result("starter.blue", false)
		assert_false(WordBank.is_due("starter.blue"))
	assert_false(WordBank.is_due("unknown.word"))


func test_seeded_review_share_averages_thirty_percent() -> void:
	var words: Array = Config.get_word_packs()[0]["words"]
	WordBank.start_session()
	for i: int in range(words.size() / 2):
		WordBank.introduce(words[i]["id"])
	WordBank.start_session()
	_prime()
	var reviews: int = 0
	var total: int = 0
	for _i: int in range(2000):
		for entry: Dictionary in WordBank.pick_words(THREE_OR_FOUR, "qb", 4):
			reviews += 1 if WordBank.is_due(entry["id"]) else 0
			total += 1
	assert_almost_eq(float(reviews) / total, 0.3, 0.02)


func test_due_only_pool_fills_without_repeats_and_snapshot_is_detached() -> void:
	_prime()
	WordBank.start_session()
	var picked: Array[Dictionary] = WordBank.pick_words(THREE_OR_FOUR, "qb", 6)
	assert_eq(picked.size(), 6)
	for word: String in _words(picked):
		assert_eq(_words(picked).count(word), 1)
	var snapshot: Dictionary = WordBank.get_progress()
	snapshot["words"].clear()
	assert_false(WordBank.get_progress()["words"].is_empty())


func test_wizard_excludes_unsafe_familiar_and_due_words() -> void:
	_prime()
	WordBank.start_session()
	var blue: Dictionary = WordBank.get_word("starter.blue")
	var was_safe: bool = blue["kid_safe"]
	blue["kid_safe"] = false
	var picked: PackedStringArray = _words(WordBank.pick_words(THREE_OR_FOUR, "wizard", 100))
	blue["kid_safe"] = was_safe
	assert_false(picked.has("BLUE"))


func test_alternate_is_familiar_eligible_and_excludes_reserved_words() -> void:
	assert_eq(WordBank.pick_alternate(THREE_LETTERS, "qb", []), {})
	_prime()
	var reserved: PackedStringArray = []
	for entry: Dictionary in WordBank.pick_words(THREE_LETTERS, "qb", 100):
		reserved.append(entry["id"])
	assert_eq(WordBank.pick_alternate(THREE_LETTERS, "qb", reserved), {})
	reserved.remove_at(0)
	var alternate: Dictionary = WordBank.pick_alternate(THREE_LETTERS, "qb", reserved)
	assert_eq(str(alternate["word"]).length(), 3)
	assert_false(reserved.has(alternate["id"]))
