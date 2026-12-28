extends Node
## Wraps engine time so tests can control it.
##
## Engine code reads time only through Clock, never through Godot's Time directly.
## tests/test_clock.gd checks that rule.

const MSEC_PER_SECOND: float = 1000.0
const SECONDS_PER_DAY: int = 86400
const SECONDS_PER_MINUTE: int = 60
const MONTH_DAYS: Array[int] = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]

var _fake_time: float = 0.0
var _use_fake: bool = false
var _fake_calendar: bool = false
var _calendar_seconds: int = 0
var _calendar_offset: int = 0


## Seconds since the game started, or the fake time while a test controls time.
func now() -> float:
	if _use_fake:
		return _fake_time
	return Time.get_ticks_msec() / MSEC_PER_SECOND


## Freezes time at [param seconds] until clear_fake_time() is called. For tests.
func set_fake_time(seconds: float) -> void:
	_fake_time = seconds
	_use_fake = true


## Moves time forward by [param seconds]. Starts fake time from the real time if needed.
func advance(seconds: float) -> void:
	if not _use_fake:
		set_fake_time(now())
	_fake_time += seconds


## Goes back to real engine time.
func clear_fake_time() -> void:
	_use_fake = false


## True while a test controls time.
func is_fake() -> bool:
	return _use_fake


## Local calendar date, independent of the monotonic challenge timer.
func today() -> String:
	if _fake_calendar:
		var local_seconds: int = _calendar_seconds + _calendar_offset * SECONDS_PER_MINUTE
		return Time.get_datetime_string_from_unix_time(local_seconds).left(10)
	return Time.get_date_string_from_system(false)


## Injects an instant and timezone offset in minutes without changing challenge time.
func set_fake_calendar(unix_seconds: int, utc_offset_minutes: int = 0) -> void:
	_fake_calendar = true
	_calendar_seconds = unix_seconds
	_calendar_offset = utc_offset_minutes


## Restores the device's local calendar without changing challenge time.
func clear_fake_calendar() -> void:
	_fake_calendar = false


## Gregorian calendar-day index for a strict YYYY-MM-DD date, or -1 if invalid.
func day_number(date: String) -> int:
	if date.length() != 10 or date[4] != "-" or date[7] != "-":
		return -1
	for index: int in [0, 1, 2, 3, 5, 6, 8, 9]:
		if date.unicode_at(index) < 48 or date.unicode_at(index) > 57:
			return -1
	var year: int = date.left(4).to_int()
	var month: int = date.substr(5, 2).to_int()
	var day: int = date.right(2).to_int()
	if year < 1970 or month < 1 or month > 12:
		return -1
	var maximum: int = MONTH_DAYS[month - 1]
	if month == 2 and year % 4 == 0 and (year % 100 != 0 or year % 400 == 0):
		maximum += 1
	if day < 1 or day > maximum:
		return -1
	return int(Time.get_unix_time_from_datetime_string(date + "T00:00:00") / SECONDS_PER_DAY)
