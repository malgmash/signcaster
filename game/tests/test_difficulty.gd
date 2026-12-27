# gdlint: disable=max-public-methods
extends GutTest
## Difficulty: level ids and tier lookup from content/config/difficulty.json.
## Uses the shipped config and seeded randomness.

const METHODS: PackedStringArray = [
	"get_level_ids",
	"get_level_index",
	"get_tier",
	"get_mode_settings",
	"challenges_for",
	"bubble_style_for",
	"study_seconds_for",
	"live_seconds_for",
	"record_result",
	"reset_group",
	"get_factor",
]


func before_each() -> void:
	Difficulty.reset_group()
	Difficulty.set_seed(42)
	watch_signals(EventBus)


func test_has_its_public_api() -> void:
	for method: String in METHODS:
		assert_true(Difficulty.has_method(method), "Difficulty.%s() is missing" % method)


func test_rubber_band_factor_starts_neutral() -> void:
	assert_eq(Difficulty.get_factor(), 1.0)


func test_level_ids_follow_the_documented_format() -> void:
	var ids: PackedStringArray = Difficulty.get_level_ids("qb")
	assert_eq(ids.size(), 16)
	assert_eq(ids[0], "qb.group_1.1")
	assert_eq(ids[3], "qb.group_1.4")
	assert_eq(Difficulty.get_level_index("qb.group_1.3"), 2)


func test_get_tier_finds_the_tier_for_a_level() -> void:
	assert_eq(Difficulty.get_tier("qb.group_1.1")["id"], "t1")
	assert_eq(Difficulty.get_tier("wizard.group_1.4")["id"], "t4_boss")


func test_unknown_levels_have_no_tier() -> void:
	var unknown: PackedStringArray = [
		"qb.group_1.5", "qb.group_1.0", "qb.group_1.01", "chess.group_1.1", "qb.group_1", ""
	]
	for level_id: String in unknown:
		assert_eq(Difficulty.get_tier(level_id), {}, "'%s' should be unknown" % level_id)
		assert_eq(Difficulty.get_level_index(level_id), -1, "'%s' should have no index" % level_id)


func test_unknown_mode_has_no_levels() -> void:
	assert_eq(Difficulty.get_level_ids("chess"), PackedStringArray())


func test_boss_tier_overrides_the_challenge_count() -> void:
	assert_eq(Difficulty.challenges_for(Difficulty.get_tier("qb.group_1.1")), 4)
	assert_eq(Difficulty.challenges_for(Difficulty.get_tier("qb.group_1.4")), 6)


func test_timer_scale_applies_per_mode() -> void:
	var tier: Dictionary = Difficulty.get_tier("qb.group_1.1")
	assert_eq(Difficulty.live_seconds_for(tier, "qb"), 12.0)
	assert_almost_eq(Difficulty.live_seconds_for(tier, "wizard"), 19.2, 0.0001)


func test_null_bubble_style_falls_back_to_the_mode_default() -> void:
	assert_eq(Difficulty.bubble_style_for({"bubble_style": null}, "qb"), "fade")
	assert_eq(Difficulty.bubble_style_for({"bubble_style": "flash"}, "qb"), "flash")


func test_study_seconds_come_from_the_mode() -> void:
	assert_eq(Difficulty.study_seconds_for("qb"), 6.0)
	assert_eq(Difficulty.study_seconds_for("wizard"), 0.0)


func test_runs_adjust_once_and_slow_breaks_both_runs() -> void:
	Difficulty.record_result("fail")
	assert_eq(Difficulty.get_factor(), 1.0)
	Difficulty.record_result("fail")
	assert_almost_eq(Difficulty.get_factor(), 1.15, 0.00001)
	assert_signal_emitted_with_parameters(EventBus, "difficulty_adjusted", ["timer_factor", 1.15])
	Difficulty.record_result("fail")
	assert_almost_eq(Difficulty.get_factor(), 1.15, 0.00001)
	Difficulty.record_result("slow")
	Difficulty.record_result("fail")
	assert_almost_eq(Difficulty.get_factor(), 1.15, 0.00001)
	for grade: String in ["fast", "fast", "slow", "fast", "fast"]:
		Difficulty.record_result(grade)
	assert_almost_eq(Difficulty.get_factor(), 1.15, 0.00001)
	Difficulty.record_result("fast")
	assert_almost_eq(Difficulty.get_factor(), 1.15 * 0.92, 0.00001)


func test_caps_history_and_mode_scaled_timers() -> void:
	var tier: Dictionary = Difficulty.get_tier("qb.group_1.1")
	for _i: int in range(100):
		Difficulty.record_result("fail")
	assert_eq(Difficulty.get_factor(), 1.3)
	assert_almost_eq(Difficulty.live_seconds_for(tier, "wizard"), 12.0 * 1.6 * 1.3, 0.00001)
	for _i: int in range(100):
		Difficulty.record_result("fast")
	assert_eq(Difficulty.get_factor(), 0.8)
	assert_eq(Difficulty.get_recent_results().size(), 8)
	Difficulty.record_result("invalid")
	assert_eq(Difficulty.get_factor(), 0.8)


func test_group_change_resets_but_next_level_in_group_does_not() -> void:
	Difficulty.start_level("qb.group_1.1")
	Difficulty.record_result("fail")
	Difficulty.record_result("fail")
	Difficulty.start_level("qb.group_1.2")
	assert_almost_eq(Difficulty.get_factor(), 1.15, 0.00001)
	Difficulty.start_level("qb.group_2.1")
	assert_eq(Difficulty.get_factor(), 1.0)
	assert_eq(Difficulty.get_recent_results().size(), 0)
	Difficulty.record_result("fail")
	Difficulty.record_result("fail")
	Difficulty.start_level("wizard.group_2.1")
	assert_eq(Difficulty.get_factor(), 1.0)


func test_wizard_bubbles_always_stay_visible() -> void:
	for level_id: String in Difficulty.get_level_ids("wizard"):
		assert_eq(Difficulty.bubble_style_for(Difficulty.get_tier(level_id), "wizard"), "stay")


func test_directions_respect_tiers_and_mixed_selection_is_seeded() -> void:
	assert_eq(Difficulty.direction_for(Difficulty.get_tier("qb.group_1.1")), "read_it")
	assert_eq(Difficulty.direction_for(Difficulty.get_tier("qb.group_2.3")), "sign_it")
	var mixed: Dictionary = Difficulty.get_tier("qb.group_3.2")
	var first: PackedStringArray = []
	Difficulty.set_seed(42)
	for _i: int in range(30):
		first.append(Difficulty.direction_for(mixed))
	assert_true(first.has("read_it"))
	assert_true(first.has("sign_it"))
	Difficulty.set_seed(42)
	for expected: String in first:
		assert_eq(Difficulty.direction_for(mixed), expected)


func test_each_adjacent_tier_changes_exactly_one_gameplay_knob() -> void:
	var levels: PackedStringArray = Difficulty.get_level_ids("qb")
	var prior: Dictionary = Difficulty.get_tier(levels[0])
	for i: int in range(1, levels.size()):
		var tier: Dictionary = Difficulty.get_tier(levels[i])
		var changes: int = 0
		for key: String in ["live_seconds", "word_length", "bubble_style", "directions", "twist"]:
			changes += 1 if tier[key] != prior[key] else 0
		changes += 1 if Difficulty.challenges_for(tier) != Difficulty.challenges_for(prior) else 0
		assert_eq(changes, 1, "%s must change exactly one knob" % levels[i])
		assert_eq(tier["is_boss"], (i + 1) % 4 == 0)
		if i % 4 == 0:
			assert_lt(Difficulty.challenges_for(tier), Difficulty.challenges_for(prior))
		prior = tier
