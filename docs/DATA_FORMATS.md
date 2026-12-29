# Data formats

All game content is JSON under `game/content/`. The save file is JSON in Godot's user data folder.
Every file has a `version` number. Bump it when the shape changes and add a migration in `SaveSystem` or `Config`.

Run `python scripts/validate_content.py` after editing any content file. CI runs it too.

## Content files

```
game/content/
  word_packs/starter.json
  store/qb_catalog.json
  store/wizard_catalog.json
  config/difficulty.json
  config/scoring.json
  config/economy.json
  config/tracker.json
```

## Word pack (`word_packs/*.json`)

```json
{
  "version": 1,
  "id": "starter",
  "title": "Starter pack",
  "kind": "fingerspell",
  "unlock": { "type": "default" },
  "words": [
    {
      "id": "starter.blue",
      "word": "BLUE",
      "kid_safe": true,
      "media": { "word_sign": null },
      "review_status": "placeholder"
    }
  ]
}
```

| Field | Rules |
| --- | --- |
| `id` | Lowercase, unique across all packs. Word ids are `<pack id>.<word in lowercase>`. |
| `kind` | `"fingerspell"` (spelled letter by letter) or `"word_sign"` (a whole sign, later milestone). |
| `unlock.type` | `"default"`, `"level"` (needs `level_id`) or `"stars"` (needs `stars`). |
| `word` | Uppercase A to Z only, 2 to 8 letters for fingerspell packs. |
| `kid_safe` | Must be `true` for any word that can appear in Wizard mode. |
| `media.word_sign` | Path to reviewed sign media (video or animation) or `null`. Fingerspelled words use the shared alphabet art. |
| `review_status` | `"placeholder"`, `"needs_review"` or `"reviewed"`. Only `"reviewed"` content ships in a release build. |

Text descriptions of how to make a sign are not allowed in content files. Sign media must be human-made and reviewed.

## Store catalog (`store/*_catalog.json`)

```json
{
  "version": 1,
  "mode": "qb",
  "items": [
    {
      "id": "qb.helmet.gold",
      "name": "Gold helmet",
      "slot": "helmet",
      "price": 500,
      "unlock": null,
      "art": "res://skins/qb/store/helmet_gold.png"
    },
    {
      "id": "qb.stadium.night",
      "name": "Night stadium",
      "slot": "stadium",
      "price": 1200,
      "unlock": { "type": "stars", "stars": 30 },
      "art": "res://skins/qb/store/stadium_night.png"
    }
  ]
}
```

| Field | Rules |
| --- | --- |
| `mode` | `"qb"` or `"wizard"`. Item ids are `<mode>.<slot>.<name>`, for example `qb.helmet.gold`. |
| `slot` | QB: `helmet`, `jersey`, `cleats`, `stadium`, `celebration`, `football`. Wizard: `robe`, `wand`, `hat`, `spell_color`, `pet`, `boots`. |
| `price` | Whole coins, 0 or more. Price 0 means a starting item that every player owns. Each slot needs one. |
| `unlock` | `null`, `{ "type": "level", "level_id": ... }` or `{ "type": "stars", "stars": N }`. |
| `art` | A `res://` path inside the skin folder. Missing art is allowed during development (validator warns). |

Starting items have price 0 and no unlock requirement. Star unlocks use the sum of best stars
for distinct levels in the catalog's mode. Level unlocks mean entering the configured level
or a later one in the same mode. The Night stadium uses 30 QB stars.

Items never carry gameplay stats. The validator rejects keys like `speed`, `time_bonus` or `multiplier`.

## Difficulty config (`config/difficulty.json`)

```json
{
  "version": 2,
  "challenges_per_level": 4,
  "modes": {
    "qb": { "study_seconds": 6, "timer_scale": 1.0, "default_bubble": "fade", "max_new_words_per_level": 3, "keep_bubble": false },
    "wizard": { "study_seconds": 0, "timer_scale": 1.6, "default_bubble": "stay", "max_new_words_per_level": 2, "keep_bubble": true }
  },
  "tiers": [
    { "id": "t1", "live_seconds": 12, "word_length": [3, 3], "bubble_style": "stay", "directions": ["read_it"], "twist": null, "is_boss": false }
  ],
  "groups": [
    { "id": "group_1", "tiers": ["t1", "t2", "t3", "t4_boss"] }
  ],
  "adaptive": {
    "window": 8,
    "fails_to_ease": 2, "ease_factor": 1.15, "max_ease": 1.3,
    "fasts_to_harden": 3, "harden_factor": 0.92, "max_harden": 0.8
  },
  "presentation": { "fade_seconds": 2.5, "flash_seconds": 0.8, "audible_at_ratio": 0.5 },
  "review": { "boxes": 5, "review_share": 0.3, "due_every_sessions": [1, 2, 4, 8, 16] }
}
```

- Level ids are built as `<mode>.<group id>.<index>`, for example `qb.group_1.4`. Skins rename levels and groups for display (QB: drive and season, Wizard: path and world).
- `bubble_style` in a tier overrides the mode default. `null` means use the mode default. `keep_bubble: true` always uses the mode default (Wizard uses `stay`).
- `directions` lists what the tier may pick from. The engine converts `sign_it` to `read_it` when the tracker is unavailable.
- `timer_scale` multiplies `live_seconds` for the whole mode (kids get more time).
- A tier may set `challenges` to override `challenges_per_level` (used for boss levels).

- Version 2 adds `keep_bubble` and `presentation`. Config migrates version 1 in memory using its former widget timings (2.5 s fade, 0.8 s flash), an audible ratio of 0.5 and `keep_bubble: false`. Other content files remain version 1.
- `audible_at_ratio` is the elapsed fraction of the live timer, strictly between 0 and 1. Bubble durations are positive seconds.
- All counts and review intervals are whole numbers. A cap can shorten a level if there are too few familiar eligible words.

## Scoring config (`config/scoring.json`)

```json
{
  "version": 1,
  "fast_threshold": 0.5,
  "base_points": 100,
  "combo_step": 0.1,
  "combo_cap": 2.0,
  "stars": { "two_star_success_rate": 0.75, "three_star_fast_rate": 0.5 }
}
```

## Economy config (`config/economy.json`)

```json
{
  "version": 1,
  "coins_per_success": 10,
  "fast_bonus": 5,
  "perfect_level_bonus": 25,
  "daily_challenge_bonus": 20,
  "streak_freeze_every_days": 7,
  "max_streak_freezes": 2
}
```

## Tracker config (`config/tracker.json`)

```json
{
  "version": 1,
  "min_confidence": 0.8,
  "hold_frames": 6,
  "release_frames": 4
}
```

- How strict letter recognition is. `TrackerClient` sends these to the tracker in its `config` message (docs/TRACKER_PROTOCOL.md).
- `min_confidence` is 0.5 to 1.
- `hold_frames` is a whole number from 1 to 30: how many frames in a row the same letter must hold.
- `release_frames` is a whole number from 1 to 30: after a letter is accepted, how many frames in a row of another letter or no hand before that same letter can count again.

## Recorded letter samples (`tracker/data/<signer>/<letter>.npz`)

Made by `tracker/tools/record.py`, read by `tracker/tools/train.py`. Gitignored and never shared: they come from real people.

| Key | Type | Meaning |
| --- | --- | --- |
| `format_version` | int | 1 |
| `letter` | text | One static letter, A to Y without J (J and Z need motion) |
| `signing_hand` | text | `"right"` or `"left"`. Training mirrors left-handed samples |
| `points` | float32, N x 21 x 3 | Hand landmarks per sample, x and y from 0 to 1 across the frame. Never images |
| `aspect` | float32, N | Frame width / height for each sample |
| `take` | int32, N | Which take each sample came from, counting from 1 |

- `<signer>` is a nickname (2 to 20 characters of a to z, 0 to 9, `_`), never a real name.
- Files are numpy `.npz` archives read with `allow_pickle=False`, so they can hold numbers and text only.

## Letter model (`tracker/models/letters.npz`)

Made by `tracker/tools/train.py`, read by `tracker/signtracker/classifier.py`. Gitignored for now; M12 commits it (ADR 0006).

| Key | Meaning |
| --- | --- |
| `format_version` | 1 |
| `feature_version` | Must match `FEATURE_VERSION` in `features.py`, or the tracker refuses the model |
| `letters` | The letters the model knows, in output order |
| `mean`, `scale` | Per feature, from scikit-learn's StandardScaler |
| `coef`, `intercept` | Logistic regression weights: letters x 78 and one per letter |
| `sample_count`, `signer_count` | How much data trained it. No signer names |

Plain numbers only, so loading it can never run code, and the tracker needs numpy but not scikit-learn.

## Save file (`user://save.json`)

```json
{
  "version": 2,
  "session_count": 12,
  "wallet": { "coins": 1240 },
  "owned_items": ["qb.jersey.retro", "wizard.wand.crystal"],
  "equipped": { "qb.jersey": "qb.jersey.retro", "wizard.wand": "wizard.wand.crystal" },
  "words": {
    "starter.blue": { "box": 3, "last_seen_session": 11, "seen": 9, "correct": 7 }
  },
  "levels": {
    "qb.group_1.1": { "best_stars": 3, "best_points": 640 }
  },
  "streak": { "days": 4, "last_play_date": "2026-11-12", "freezes": 1 },
  "daily": {
    "last_completed_date": "2026-11-12",
    "prepared": {"date": "2026-11-12", "mode": "wizard", "word_ids": ["starter.cat", "starter.dog"]}
  },
  "settings": {
    "mirror_hands": false,
    "text_scale": 1.0,
    "sfx_volume": 0.8,
    "music_volume": 0.6,
    "colorblind_palette": false,
    "reduce_motion": false,
    "tracker_port": 47800
  }
}
```

- No names, emails, photos or ages. Ever.
- `equipped` keys are `<mode>.<slot>`.
- Write with a temp file and rename, so a crash never corrupts the save.
- Unknown keys are kept when loading and saving (forward compatibility).

## Runtime state and saving

`Economy.to_dict()` / `from_dict()` handle `wallet` and `levels`; `Store.to_dict()` /
`from_dict()` handle `owned_items` and `equipped`. `Profile` combines them with
`WordBank.get_progress()` and settings for SaveSystem. Loading happens before the main scene.

- A reached but unfinished level has `best_stars: 0` and `best_points: 0`.
- The wallet is shared; best-star unlock totals and equipment are per mode.
- Replaying a completed level can earn coins again, but never adds its stars twice.
- Invalid or negative amounts become 0 on load. Whole JSON numbers are accepted; booleans,
  fractional values and numbers above the exact JSON integer limit are rejected.
- Loading restores free defaults and validates equipped item ownership and matching slots.
  Future item ids and extra wallet/level fields round-trip without being activated or counted.
- Loading emits no purchase, reward or equipment events. Skins query the current snapshot when opened.

- Version 1 migrates to version 2 by filling absent fields and adding `daily: {}`. The daily
  owner fills its state on load. Unknown fields, including future word/item ids, are retained.
- A save from a newer version is left unchanged and this run cannot overwrite it.
- Writes go to `save.json.tmp`, are flushed and closed, then the previous committed file
  moves to `save.json.previous` before the temporary file moves to `save.json`. The previous
  file is removed only after success. A failed move rolls back; opening after an interruption
  restores `.previous` when `save.json` is absent. A stale temporary file is never loaded.
  This provides old-or-new recovery across process crashes, including Windows' non-atomic
  replacement rename. It is not a filesystem transaction or a guarantee against power loss.
- Corrupt/unreadable files become `save.bad.json`, then `save.bad.1.json`, etc. Existing
  quarantine copies are never overwritten. If preservation fails, this run cannot save.
- Saves happen after level completion, purchase, equip, settings changes, return to menu
  and application exit. Writes wait while a live challenge is active, including while paused.
  Quitting ends the challenge before the final synchronous flush.
- Known settings are validated; extra saved settings survive. Text scale accepts 0.5 to 3.0,
  volumes 0 to 1, and tracker receive ports whole numbers from 1024 to 65535, except 47801
  (reserved for tracker control). Invalid values use documented defaults on load.
  Edits through Game reject invalid values and unknown keys instead of silently defaulting.
  An occupied new port rejects the entire edit and keeps the previous listener and settings.
  A saved port that is unavailable at startup is retained, with an error in Settings; Read it
  and audio preferences remain available. Sound effects and music have separate buses; zero
  volume mutes a bus. `reduce_motion` defaults to false in old saves without changing version 2.
  Text scale changes reading text; existing large display lettering and reviewed-art regions
  keep their original sizes. Larger reading sizes use expanded layouts and scrolling.
- Command-line scripts (including GUT) and editor import never open the player's profile.
  Save tests use explicit temporary paths and injected file operations.

## Daily config (`config/daily.json`)

`version: 1`, `challenges: 3` and `base_level` map QB and Wizard to existing beginner
levels. The validator requires a whole challenge count from 1 to 12 and valid same-mode,
non-boss base levels. Rewards and freeze thresholds remain in `economy.json`; coin and
freeze counts are whole numbers, and `streak_freeze_every_days` is at least 1.

Daily selection uses the base tier's unlocked eligible words: due reviews first, familiar
words next, then new starter words within the existing mode cap. No repeats. A fresh Wizard
daily therefore has two words; a fresh QB daily has three. Selection is seeded by date and
mode using a separate generator. The prepared ids are retained for retries/restarts and
validated against the current content before reuse. Daily data never contains sign media.

`daily.last_completed_date` is the latest claimed date across both modes. Dates at or before
it cannot claim again. `daily.prepared` stores the most recently prepared date/mode/word ids.
`streak.last_play_date` records the completed daily's start date; version 1 streak dates also
initialize the daily claim, avoiding duplicate rewards after migration.

On consecutive dates, days increments by one. Exactly one missed day consumes one available
freeze and increments days by one, counting only played days. Without a freeze, or after two
or more missed days, days restarts at one. Existing coins, items and unused freezes remain.
Every configured streak interval earns a freeze up to the configured cap. A completion can
spend a freeze and earn one. Finishing counts even with misses. Ordinary levels do not change
the daily streak, and daily stars do not unlock regular progression items.
