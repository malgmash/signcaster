extends GutTest
## Stars use the scoring thresholds. Coin behavior tests come with M8.

const METHODS: PackedStringArray = [
	"get_balance", "award_challenge", "award_level", "spend", "stars_for"
]


func test_has_its_public_api() -> void:
	for method: String in METHODS:
		assert_true(Economy.has_method(method), "Economy.%s() is missing" % method)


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
