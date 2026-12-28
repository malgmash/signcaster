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
		var valid: bool = false
		if SETTINGS[key] is bool:
			valid = candidate is bool
		elif key == "tracker_port":
			valid = whole(candidate, 65535) >= 1024
		else:
			valid = candidate is int or candidate is float
			if valid:
				var low: float = 0.5 if key == "text_scale" else 0.0
				var high: float = 3.0 if key == "text_scale" else 1.0
				valid = is_finite(float(candidate)) and candidate >= low and candidate <= high
		result[key] = candidate if valid else SETTINGS[key]
	return result


## Accepts only exact, nonnegative JSON integers in range; all other values become zero.
static func whole(value: Variant, maximum: int = MAX_INTEGER) -> int:
	if not (value is int or value is float):
		return 0
	if not is_finite(float(value)) or value < 0 or value > maximum or value != floorf(float(value)):
		return 0
	return int(value)
