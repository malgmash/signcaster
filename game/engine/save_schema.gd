extends RefCounted
## Save format defaults and migration. Unknown fields survive normalization.

const VERSION: int = 2
const MAX_INTEGER: int = 9007199254740991
const SETTINGS: Dictionary = {
	"mirror_hands": false,
	"text_scale": 1.0,
	"sfx_volume": 0.8,
	"music_volume": 0.6,
	"colorblind_palette": false,
	"reduce_motion": false,
	"tracker_port": 47800,
}


## A fresh profile contains progress and settings only.
static func fresh() -> Dictionary:
	return {
		"version": VERSION,
		"session_count": 0,
		"wallet": {"coins": 0},
		"owned_items": [],
		"equipped": {},
		"words": {},
		"levels": {},
		"streak": {"days": 0, "last_play_date": "", "freezes": 0},
		"daily": {},
		"settings": SETTINGS.duplicate(true),
	}


## Upgrades a supported file without discarding future fields. Empty means unsupported.
static func migrate(data: Dictionary) -> Dictionary:
	var version: int = whole(data.get("version"), VERSION)
	if version < 1:
		return {}
	var result: Dictionary = data.duplicate(true)
	var defaults: Dictionary = fresh()
	for key: String in defaults:
		if not result.has(key):
			result[key] = defaults[key]
	result["version"] = VERSION
	result["settings"] = settings(result.get("settings"))
	return result


## Normalizes known settings while preserving extra settings from another version.
static func settings(value: Variant) -> Dictionary:
	var result: Dictionary = value.duplicate(true) if value is Dictionary else {}
	for key: String in SETTINGS:
		var candidate: Variant = result.get(key, SETTINGS[key])
		var valid: bool = _valid_setting(key, candidate)
		result[key] = candidate if valid else SETTINGS[key]
		if key == "tracker_port":
			result[key] = int(result[key])
	return result


## Rejects malformed edits instead of silently replacing them with defaults.
static func valid_changes(changes: Dictionary) -> bool:
	for key: Variant in changes:
		if not SETTINGS.has(key) or not _valid_setting(str(key), changes[key]):
			return false
	return true


## Accepts only exact, nonnegative JSON integers in range; all other values become zero.
static func whole(value: Variant, maximum: int = MAX_INTEGER) -> int:
	if not (value is int or value is float):
		return 0
	if not is_finite(float(value)) or value < 0 or value > maximum or value != floorf(float(value)):
		return 0
	return int(value)


static func _valid_setting(key: String, value: Variant) -> bool:
	if SETTINGS[key] is bool:
		return value is bool
	if not (value is int or value is float):
		return false
	if key == "tracker_port":
		return whole(value, 65535) >= 1024 and value != 47801
	var low: float = 0.5 if key == "text_scale" else 0.0
	var high: float = 3.0 if key == "text_scale" else 1.0
	return is_finite(float(value)) and value >= low and value <= high
