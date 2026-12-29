# Event bus contract

The `EventBus` autoload (`game/engine/event_bus.gd`) is the only way the engine talks to skins.
Skins listen to these signals and call public methods on the `Game` autoload. Nothing else.

Rules:

- Signal names are past tense. Arguments are typed.
- Adding a signal is fine. Renaming a signal or changing its arguments is a breaking change: update this file, both skins and the debug skin in the same PR.
- `challenge` dictionaries always contain the keys listed under "Challenge dictionary" below.

## Session and level

| Signal | Arguments | Emitted when |
| --- | --- | --- |
| `session_started` | `mode: String, skin_id: String` | A mode is chosen from the main menu |
| `level_started` | `level_id: String, level_index: int, is_boss: bool` | A level begins, a QB drive or a Wizard path (`level_index` starts at 0) |
| `level_completed` | `level_id: String, stars: int, coins_earned: int, perfect: bool` | All challenges in the level are done. `coins_earned` includes challenge rewards plus the perfect-level bonus; it is not paid again by the skin |
| `session_ended` | `reason: String` | Player quits to menu (`"quit"`) or closes the game (`"exit"`) |

## Challenge lifecycle

| Signal | Arguments | Emitted when |
| --- | --- | --- |
| `challenge_created` | `challenge: Dictionary` | Engine picks the next word and direction |
| `challenge_direction_changed` | `challenge_id: String, direction: String` | An existing Sign it challenge becomes Read it, including during study or pause. The word, timer and accepted letters stay unchanged |
| `study_started` | `challenge_id: String, seconds: float` | Study phase begins (`seconds` is 0 for untimed study) |
| `study_ended` | `challenge_id: String` | Study phase ends |
| `live_started` | `challenge_id: String, seconds: float, bubble_style: String` | Pressure timer starts and the memory bubble appears |
| `timer_ticked` | `challenge_id: String, remaining_ratio: float` | Every frame while live (1.0 at start, 0.0 at the end) |
| `bubble_style_changed` | `challenge_id: String, bubble_style: String` | `"hidden"` at the fade/flash deadline; the configured style when an audible reveals a new target. Pausing freezes the schedule |
| `letter_accepted` | `challenge_id: String, letter: String, index: int` | A correct next letter is entered (typed or signed) |
| `letter_rejected` | `challenge_id: String, letter: String, index: int` | A wrong letter is typed (Read it only) |
| `letter_removed` | `challenge_id: String, index: int` | Backspace removed the accepted letter at `index` (Read it only) |
| `word_changed` | `challenge_id: String, new_word: String` | An audible swaps the word, clears accepted letters and restarts bubble visibility, keeping the live clock |
| `challenge_succeeded` | `challenge_id: String, result: Dictionary` | Last letter accepted before time runs out |
| `challenge_failed` | `challenge_id: String, reason: String, letters_correct: int, letters_total: int` | Timer ran out (`"timeout"`) or player gave up (`"gave_up"`) |
| `retry_offered` | `challenge_id: String` | After a fail, the skin may show the retry button |

## Economy and store

| Signal | Arguments | Emitted when |
| --- | --- | --- |
| `coins_changed` | `balance: int, delta: int, reason: String` | A positive reward or successful spend; reasons: `challenge_fast`, `challenge_slow`, `perfect_level`, `daily_challenge`, or `purchase:<item_id>`. Loading state emits no rewards |
| `stars_changed` | `level_id: String, stars: int` | A level's best star count goes up |
| `item_purchased` | `item_id: String` | Purchase succeeded |
| `purchase_failed` | `item_id: String, reason: String` | `"not_enough_coins"`, `"locked"`, `"already_owned"`. Unknown item ids are unavailable and return `"locked"` |
| `item_equipped` | `slot: String, item_id: String` | Player equips an item |
| `streak_updated` | `days: int, freezes: int` | A daily completion changes the shared streak; fields are updated before its coin bonus and level_completed |

## Tracker and system

| Signal | Arguments | Emitted when |
| --- | --- | --- |
| `tracker_status_changed` | `status: String` | `"connected"`, `"no_hand"`, `"disconnected"` (also while the tracker reports a problem such as `no_camera`) |
| `tracker_message_received` | `message_type: String, detail: String` | Any tracker message arrived. `detail` is set for `status` messages, like `"no_camera: Camera index 0 could not be opened"`. For debug views |
| `sign_it_unavailable` | `reason: String` | Once per session when Sign it first falls back to Read it (`"disconnected"`). Each later mid-challenge fallback still emits `challenge_direction_changed` |
| `difficulty_adjusted` | `knob: String, value: float` | `knob` is `"timer_factor"`; emitted after an adjustment and on session/group reset |
| `paused_changed` | `paused: bool` | Game paused or resumed |
| `save_failed` | `reason: String` | Saving failed (`write_failed`) or the original could not safely be opened (`load_blocked`). Query `Game.get_save_status()` for a friendly message |
| `save_completed` | | A complete progress snapshot was committed |
| `settings_changed` | `settings: Dictionary` | Valid preferences were applied; a safe save is queued separately |
| `settings_failed` | `reason: String` | An edit failed validation or could not open its port; previous preferences are retained |
| `save_reset` | `reason: String` | The save file was unreadable, was kept as save.bad.json, and a fresh save started |

## Challenge dictionary

```gdscript
{
    "id": "c_000042",             # unique per session
    "word": "BLUE",               # uppercase A to Z
    "word_id": "starter.blue",    # id from the word pack
    "direction": "sign_it",       # "sign_it" or "read_it"
    "study_seconds": 6.0,         # 0.0 means untimed
    "live_seconds": 9.0,
    "bubble_style": "stay",       # "stay", "fade" or "flash"
    "bubble_seconds": 0.0,        # 0 for stay; configured fade/flash duration
    "is_review": false,           # true if picked by spaced repetition
    "twist": "",                  # "", "audible" or "decoy"
    "index_in_level": 1,          # position in the level, starts at 0 (a retry keeps it)
    "level_size": 4,              # actual size, possibly shorter due to the new-word cap
}
```

## Result dictionary (challenge_succeeded)

```gdscript
{
    "grade": "fast",              # "fast" or "slow"
    "remaining_ratio": 0.62,
    "time_used": 3.4,
    "points": 178,
    "combo": 2,                  # updated fast streak for the next play, not applied multiplier
    "coins": 15,
}
```

In the result example, the play began with one fast success, so its points used x1.1:
`round(100 x (1 + 0.62) x 1.1) = 178`. Its updated streak is 2. A slow success still uses
the entering streak for its points, then reports `combo: 0`. Failures and new levels reset
the streak. Result displays should keep the applied multiplier distinct from the next play's.

## Public methods on `Game` (skins may call these)

| Method | Purpose |
| --- | --- |
| `start_session(mode: String) -> void` | `"qb"` or `"wizard"` |
| `end_session(reason: String) -> void` | Stop the current session without grading an unfinished challenge and idle the tracker. `"quit"` for returning to the menu, `"exit"` when closing the game |
| `start_level(level_id: String) -> void` | Begin a level |
| `get_level_ids(mode: String) -> PackedStringArray` | Configured levels in play order |
| `get_scoring_rules() -> Dictionary` | Detached scoring config for HUD fast markers and combo multipliers. Does not calculate or award results |
| `get_debug_state() -> Dictionary` | Detached snapshot: `level_id`, `tier_id`, `live_seconds`, `factor`, `recent_results`, and `progress` (`session_count`, `words` in the save format) |
| `submit_typed_letter(letter: String) -> void` | Read it input |
| `delete_typed_letter() -> void` | Read it backspace |
| `skip_study() -> void` | Player is ready before the study timer ends |
| `give_up() -> void` | Ends the challenge as a fail |
| `retry() -> void` | Retry the last failed challenge |
| `next_challenge() -> void` | The skin is done showing the result: go to the next challenge, or finish the level |
| `set_paused(paused: bool) -> void` | Pause or resume |
| `get_tracker_status() -> String` | The tracker status right now (`"connected"`, `"no_hand"` or `"disconnected"`). Read it once when a skin opens, then follow `tracker_status_changed` |
| `get_daily_state(mode: String) -> Dictionary` | Detached daily status: date, days, freezes, bonus, available, completed, clock_earlier, active and active_date. Reading never starts play |
| `request_daily(mode: String) -> bool` | Queues daily entry without starting a session; false if already claimed or date is earlier than the last claim |
| `start_daily(mode: String) -> bool` | Destination skin starts its session and connects signals first, then consumes the request. True if a daily started; false means use normal level entry |
| `set_debug_date(date: String) -> bool` | Debug builds only, outside study/live: set YYYY-MM-DD or empty for system date. False rejects invalid dates or active play. Does not change timer time |
| `get_save_status() -> Dictionary` | Detached save status: loaded, read_only, write_failed, message and absolute path. Startup messages remain available to screens opened later |
| `get_settings() -> Dictionary` | Detached saved preferences, including retained unknown fields |
| `set_settings(changes: Dictionary) -> bool` | Applies valid known settings and queues a safe save. False preserves previous preferences. Tracker edits are rejected during study/live; other writes wait until safe |
| `get_settings_error() -> String` | Latest settings error, including a saved port that could not be opened at startup. Empty after a successful apply |
| `get_coin_balance() -> int` | Shared wallet balance |
| `get_store_state(mode: String) -> Dictionary` | Detached snapshot: `balance`, per-mode best-star total `stars`, `items` (catalog entries plus `owned`, `equipped`, `unlocked`), and `equipped` (slot to item id) |
| `buy_item(item_id: String) -> void` | Store purchase |
| `equip_item(item_id: String) -> void` | Equip an owned cosmetic. Invalid, unowned or already-equipped requests do nothing |

Signed letters do not go through `Game`. The `TrackerClient` autoload feeds them to `ChallengeManager` directly.

## Daily levels

Daily levels reuse challenge and level signals. Their ids are `<mode>.daily.YYYY-MM-DD`,
`level_index` is -1 and `is_boss` is false. `level_completed` includes the daily coin bonus
alongside ordinary challenge/perfect bonuses. Daily result stars are presentation only and
never enter progression totals or unlocks. A day is claimed on completion, even after misses.
Quitting before completion does not claim the day. The daily retains its starting date across
midnight; the menu can offer the next date afterward. Dates at or before the last completed
date cannot claim again, including after a clock/timezone change or restart.
