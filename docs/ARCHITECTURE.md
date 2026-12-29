# Architecture

How Signcaster is built. Read GAME_DESIGN.md first for what it should do.

## Goals

- One engine, two skins. Game rules are written once and both modes reuse them.
- Playable without a webcam (Read it), better with one (Sign it).
- Runs smoothly on both team laptops: a MacBook with an Apple M5 and an HP Envy with an Intel Core i5 and integrated graphics.
- Private by design. Video never leaves the tracker process, nothing goes online.
- Easy for AI agents to work on safely: clear module boundaries, a written event contract, content in JSON, tests for logic.

## Non-goals (v1)

Online features, accounts, phone builds, full ASL grammar.

## The big picture

Two processes on the player's computer:

```mermaid
flowchart LR
    subgraph Tracker["Tracker process (Python)"]
        CAM[Webcam] --> LM[Hand landmarks<br/>MediaPipe]
        LM --> FEAT[Normalize and features]
        FEAT --> CLS[Letter classifier]
        CLS --> SM[Smoother]
    end
    subgraph Game["Game process (Godot 4)"]
        TC[TrackerClient] --> CM[ChallengeManager]
        CM --> EB[EventBus]
        EB --> SKIN[Active skin<br/>QB or Wizard]
        SKIN -->|public API| G[Game facade]
        G --> CM
    end
    SM -- "UDP localhost<br/>letter messages" --> TC
    TC -- "config, expect" --> SM
```

- The **tracker** turns webcam frames into letters. It knows nothing about the game.
- The **engine** (Godot autoloads) owns all rules: word picking, timers, grading, difficulty, coins, store, saving.
- The **skin** draws the world and plays animations. It reacts to EventBus signals and calls the `Game` facade.

## Godot project layout

```
game/
  project.godot
  engine/                 autoloads, pure logic, no art
    event_bus.gd          signals only (see EVENTS.md)
    config.gd             loads and validates content JSON
    word_bank.gd          word packs, spaced repetition boxes, word picking
    challenge_manager.gd  challenge state machine, timers, input checking, grading
    difficulty.gd         tiers, groups, rubber-banding
    economy.gd            coins, stars, bonuses
    store.gd              catalogs, purchases, equipped items
    save_system.gd        load, migrate, recoverable save
    daily_challenge.gd    dated word selection, daily claims and streaks
    tracker_client.gd     UDP client for the tracker protocol
    clock.gd              wraps time so tests can control it
    game.gd               facade with the public API skins may call
  skins/
    menu/                 main menu and mode select
    debug/                plain buttons and labels, used for testing every engine feature
    qb/                   scenes/, scripts/, art/, sfx/, store/
    wizard/               same structure
  ui/                     shared themeable widgets: memory_bubble, timer_bar, sign_card, coin_counter, letter_slots
  content/                JSON (see DATA_FORMATS.md)
  tests/                  GUT tests, one file per engine script
  addons/gut/             test framework (installed in milestone 0)
```

### Autoload order

Order matters because later autoloads use earlier ones in `_ready()`:

1. `EventBus`
2. `Clock`
3. `Config`
4. `SaveSystem`
5. `WordBank`
6. `Difficulty`
7. `Economy`
8. `Store`
9. `TrackerClient`
10. `DailyChallenge`
11. `ChallengeManager`
12. `Game`

### Dependency rules

- `engine/` scripts may use other `engine/` scripts and `content/` files. Never `skins/` or `ui/`.
- `ui/` widgets are dumb: they expose properties and methods, and never call engine autoloads.
- `skins/` may use `ui/`, listen to `EventBus`, and call `Game`. Never call other autoloads directly.
- A grep check in CI enforces the first rule: no `skins/` or `ui/` paths inside `engine/`.

## Challenge lifecycle

```mermaid
stateDiagram-v2
    [*] --> Idle
    Idle --> Study: next_challenge()
    Study --> Live: study timer ends or skip_study()
    Live --> Succeeded: last letter accepted
    Live --> Failed: timer reaches 0 or give_up()
    Succeeded --> Reward
    Failed --> RetryOffered
    RetryOffered --> Study: retry()
    RetryOffered --> Reward: next_challenge()
    Reward --> Idle: next_challenge(), more challenges in level
    Reward --> LevelDone: next_challenge(), level finished
    LevelDone --> [*]
```

`ChallengeManager` owns this state machine. Each transition emits the matching signal from EVENTS.md.
Pausing freezes the live timer in any state.
The skin calls `Game.next_challenge()` when it is done showing a result, so it controls the pacing.

## A Sign it challenge, step by step

```mermaid
sequenceDiagram
    participant S as Skin
    participant G as Game
    participant CM as ChallengeManager
    participant TC as TrackerClient
    participant T as Tracker
    G->>CM: next_challenge()
    CM-->>S: challenge_created, study_started
    S->>G: skip_study()
    G->>CM: skip_study()
    CM-->>S: live_started (bubble shows BLUE)
    CM->>TC: expect(challenge_id, "BLUE")
    TC->>T: expect message
    T-->>TC: letter B
    TC->>CM: on_signed_letter("B")
    CM-->>S: letter_accepted B, index 0
    T-->>TC: letters L, U, E
    CM-->>S: letter_accepted (each)
    CM-->>S: challenge_succeeded (grade, points, coins)
    CM->>TC: idle()
```

## Key algorithms

### Picking the next challenge

1. `Difficulty` gives the current tier: live seconds, word length range, bubble style, allowed directions, twist.
2. `WordBank` picks a word: about 70% from the current pack (new or learning words), about 30% review words that are due.
   Respect the tier's word length, the mode's `max_new_words_per_level`, and `kid_safe` in Wizard mode. Never repeat a word inside one level.
3. Pick a direction from the tier's list. If `TrackerClient` is not connected, use `read_it` and emit `sign_it_unavailable` once per session.
4. Apply the mode's `timer_scale` and the current rubber-band factor to `live_seconds`.

Directions come from the tier, with a seedable generator for mixed tiers. Retries keep their direction.
If Sign it is unavailable it becomes Read it; reconnecting enables future Sign it slots only.
The new-word cap can shorten an introductory level. Selection is without replacement: due review
uses stochastic rounding of `review_share * actual_level_size`, then fills missing slots from
eligible learning or due words. A new word becomes introduced when its study phase starts.

Bubble durations and the audible trigger ratio come from `difficulty.json.presentation`.
Fade begins at live start and reaches hidden after `fade_seconds`; flash hides after `flash_seconds`.
The engine emits `bubble_style_changed(..., "hidden")` at the deadline. Pause freezes both schedules.
An audible fires once at the configured fraction of elapsed live time. It uses a familiar eligible
word not reserved or already shown in this level. If none exists, the twist is skipped. It clears
accepted letters, re-arms the tracker and reveals the new bubble for its normal duration, without
restarting the live timer. A retry keeps that new word and does not repeat the audible.
Decoys remain deferred until reviewed sign media and a separate design pass.

### Tracker lifecycle and fallback

- `expect(challenge_id, word)` is sent when a Sign it challenge becomes live and when it resumes
  after a pause. The resume message resets the tracker smoother so a letter held during pause
  can be recognized again. Already accepted letters stay accepted in the game.
- `idle()` is sent during study, Read it, pause, results and session exit. Letters received in
  those states are ignored. A newly connected tracker also receives the current activity state.
- `no_hand` still counts as connected. Silence or a tracker problem such as `no_camera` makes
  it unavailable. A Sign it challenge then becomes Read it, even during study or pause.
- Mid-challenge fallback emits `challenge_direction_changed` without restarting the phase
  clock or clearing accepted letters. The skins update the bubble and input instructions.
  `sign_it_unavailable` explains the fallback once per session.
- Skins call `Game.end_session("quit")` before returning to the menu. Closing the game ends
  any remaining session with reason `"exit"`. Neither action grades the unfinished challenge.

### Spaced repetition (Leitner boxes)

```
on success:  box = min(box + 1, boxes)
on fail:     box = 1
due when:    session_count - last_seen_session >= due_every_sessions[box - 1]
```

Word progress (`box`, `last_seen_session`, `seen`, `correct`) and the session counter stay in memory
until M10. Each completed attempt updates learning and adaptation. Stars use only the final grade
of each challenge slot, so retries can improve a level without increasing its denominator.

### Rubber-banding

```
factor starts at 1.0 at the start of each group
after 2 fails in a row:          factor = min(factor * ease_factor, max_ease)
after 3 fast successes in a row: factor = max(factor * harden_factor, max_harden)
live_seconds = tier.live_seconds * mode.timer_scale * factor
```

Keep the last `window` grades for diagnostics. Each adjustment consumes its run; a different grade
breaks the run, and a slow success resets both. Changing the mode or group resets factor and history.
The factor applies when a new challenge or retry is created, never midway through a live timer.

### Grading and points

```
remaining_ratio = time_left / live_seconds   (when the last letter is accepted)
grade  = "fast" if remaining_ratio >= fast_threshold else "slow"
prior_fasts = consecutive fast successes before this challenge
multiplier = min(1 + combo_step * prior_fasts, combo_cap)
points = round(base_points * (1 + remaining_ratio) * multiplier)
combo  = prior_fasts + 1 if grade == "fast" else 0
coins  = coins_per_success + (fast_bonus if grade == "fast" else 0)
```

All constants come from `content/config/*.json`.

The result's `combo` is the updated streak, not the multiplier used for its `points`.
Even a slow success uses the entering streak before resetting it. A fail or a new level
resets the streak. The first instant success therefore earns 200 points; the second fast
instant success earns 220. Presentation follows this existing engine rule.

### Rewards and purchases

ChallengeManager pays each successful slot once, then pays the perfect-level bonus once when
that attempt of the level completes. Failed retries pay nothing; a later success can still
qualify for perfect status under the final-attempt rule. Grading itself never changes the wallet.
A deliberate replay starts another level attempt and may earn coins again.

Economy owns the shared wallet, reached levels and best results. Store owns inventory and
equipment, validates catalog unlocks and uses Economy for the payment. A purchase updates
ownership before emitting the wallet event, preventing a reentrant purchase from charging twice.
Buying does not automatically equip. Free items are initially owned and equipped. Skins obtain
read-only snapshots through Game and listen to coins_changed, stars_changed, item_purchased,
purchase_failed and item_equipped. No cosmetic changes gameplay settings.

Both modules expose to_dict/from_dict for M10; closing M8 currently clears their in-memory state.

### Input checking

- Read it: each typed letter is compared with the next expected letter. Wrong letters emit `letter_rejected` and are not added. Backspace removes the last accepted letter only in Read it.
- Sign it: only the next expected letter is accepted. Other letters are ignored, so a misread never pushes the player backward.
- Audible twist: `word_changed` swaps the target word and resets progress, keeping the remaining time.

## Skins

A skin is a scene tree under `skins/<id>/` with a root script that:

1. Connects to EventBus signals in `_ready()` and disconnects in `_exit_tree()`.
2. Maps each signal to its own animation (huddle, snap, sack; spellbook, monster walk, poof).
3. Uses shared widgets from `ui/` with its own theme.
4. Calls only the `Game` facade.

The debug skin implements every signal with plain labels. If the debug skin cannot show a feature, the feature is not done.

QB gameplay uses the prototype's fixed 1280x720 stage, side-view stadium, layered equipped QB,
three rushing defenders, huddle play card, thought bubble and bottom input panel. The stage
scales and centers to fit the window. The engine's timer events drive both the pocket display
and rush position. Study-ring animation pauses with the engine and never advances a challenge.
HUD markers use the actual challenge count; retrying resets the existing slot's marker.
`Game.get_scoring_rules()` supplies a detached copy for the fast marker and combo display.
The shared letter slots offer optional font, border and status-mark styling. Sign cards remain
explicit placeholders, and Read it bubbles never expose their letter captions.

QB result cards show the engine's points, coins and remaining-time ratio. The applied combo
display uses the previous result's streak; the HUD labels the updated multiplier as
"NEXT PLAY" until the next huddle starts, returning to x1.0 at drive completion. Drive-summary
chips replace an existing slot on retry, and stars and total rewards come directly from
`level_completed`. The views never
award rewards. Throw, sack, reaction text, confetti and star animations remain presentation.
Success still advances after two seconds, with Enter, Space or a click available sooner.
Pausing conceals study answers and results and freezes their animation; the pause button
stays reachable above the study/result overlays. If the success timer expires during pause,
the celebration waits for the player to continue after resuming.

Wizard gameplay uses the same stage layout with the prototype forest, layered wizard and
fluffy monster. Spellbook study is untimed, with an explicit ready button. The shared engine's
Wizard configuration supplies slower timers, kid-safe words and a persistent memory bubble.
Timer events move the monster; sparkles, poof and flying-hat reactions are cosmetic only.
Boss appearance follows the engine's boss levels, with six waves, rather than adding a boss
to every path's last wave. Result slots, points, stars and coins follow the same contracts as
QB. Pausing conceals the spellbook/bubble/results and freezes character and effect animations.
The Wizard shop uses the existing catalog, shared wallet and separate Wizard stars through
Game. Both stores have mode tabs, open from mode selection or either completed result screen,
and close back to the same caller with Store focused. Changing tabs cancels purchase
confirmation and never starts a session. All six Wizard equipment slots update the preview
and gameplay character/effects; the title and mode card show the equipped outfit, and the
menu cursor uses the equipped wand. The supplied prototype buddy stands in for pending dragon
art, and boot artwork is explicitly provisional. The shop labels both cases. See M9_PLAYTEST.md.

The main menu ports the supplied prototype's title screen and mode selection. The title
uses the original character layers, seven/eight-second animation tracks, moving stadium/forest
backdrop and local fonts. Play opens mode selection; choosing QB or Wizard changes scenes, and the selected
skin starts its own session. Browsing menus never starts or advances a session.
Learn to Sign remains unavailable pending its design work. Settings opens from the title.
The wallet reads Game and listens to coins_changed. Store and the wallet button open the
locker room with a Wizard Shop tab; closing it restores mode selection and keyboard focus. The menu blocks
its navigation shortcuts while the store is open. F9 still opens the debug skin.
Pointer navigation uses the prototype's brief wand-smoke transition; keyboard navigation is
immediate. The menu restores the previous system cursor mode on focus loss and scene exit.

The QB locker room opens from mode selection, completed results or the Wizard Shop tab and closes back to its caller. Its
controller uses only Game and EventBus; item cards, previews and the shared coin counter
receive data through methods. Previewing changes no inventory. Buying and equipping are
separate actions. Equipment updates the field and huddle immediately, while the engine
keeps the same challenge, timer and score. The locker room ports the supplied ui-concept's
1280x720 stage, theme, local fonts, character artwork, category pills and four-column cards.
Hover or keyboard focus previews an item. An affordable purchase first highlights
"Tap again to buy"; a second activation buys it, and a later Equip activation equips it.
Changing categories, previewing another item or reopening the store clears confirmation.
Catalog art falls back to the supplied prototype artwork until final item art is available.
The original external ui-concept stays separate; exported game assets live under game/.

The debug skin's F8 store panel exposes both catalogs, Buy and Equip, the shared wallet,
per-mode stars and transaction outcomes. It awards no cheat coins. See M8_PLAYTEST.md for
earning enough coins through normal play and checking the locker room.

## Tracker internals

```
tracker/
  pyproject.toml
  signtracker/
    __main__.py      CLI entry: camera loop, sends messages
    capture.py       webcam open, read, release
    landmarks.py     MediaPipe wrapper, returns 21 points or None
    features.py      normalize and feature vector (pure functions)
    classifier.py    load letters.npz, predict letter probabilities with numpy, expect tie rule
    smoothing.py     hold and release logic (pure, heavily tested)
    dataset.py       recorded sample files, signer splits, accuracy and confusion helpers
    protocol.py      message builders and parser, UDP sockets
    pacing.py        rate limits, heartbeat and orphan timer (pure, time passed in)
    fake.py          scripted letters for tests and demos
  tools/
    record.py        records landmark samples (never images) with a countdown and consent prompt
    train.py         trains the letter classifier from recorded samples, scored by held-out signer
  data/              recorded samples, one folder per signer nickname (gitignored)
  models/            hand_landmarker.task and letters.npz (gitignored until M12)
  tests/
```

Recorded datasets store landmarks only, never video or images.
The letter model is plain numbers (logistic regression weights), so the tracker predicts with numpy and needs scikit-learn only for training.

## Progress persistence

`Game` opens `Profile` after all state-owning autoloads are ready, before the main scene.
`SaveSystem` handles loading, migration and preservation; `save_schema.gd` supplies schema
normalization and `save_file.gd` owns file operations. The profile restores Economy, Store,
WordBank and settings without replaying reward events. Unknown save fields round-trip.

The profile coalesces saves after completed levels, purchases, equips, setting changes and
session exit. It captures after event listeners finish and refuses writes while a challenge
is live, even when paused. Application exit stops the challenge and flushes synchronously.
The shared skin notice queries status on opening, so startup recovery events are not lost.

A temporary file and recoverable previous file protect the last committed progress during
replacement. See DATA_FORMATS.md for transaction recovery and M10_PLAYTEST.md for save paths.
Godot's Windows rename removes an existing destination before moving the source, so the
transaction always moves the previous save aside first. No addon or subprocess is needed.
See [Godot's Windows implementation](https://github.com/godotengine/godot/blob/4.7.2-stable/drivers/windows/dir_access_windows.cpp#L288).

## Daily challenge and calendar

Clock's calendar date is separate from its monotonic timer. Tests inject a UTC instant and
an offset; ordinary play reads the device's local date. Date differences use Gregorian
calendar-day indices, so daylight-saving transitions do not become missed or duplicate days.

DailyChallenge owns prepared word ids, the latest claimed date and shared streak/freezes.
Game queues menu requests without starting a session. Once a destination skin has connected
its signals and started its session, it consumes that request and runs the daily through
ChallengeManager's existing lifecycle. The configured beginner tier supplies gameplay rules.
Completion updates the claim/streak, pays the daily bonus, then emits level_completed;
Profile persists the reward and claim together. This prevents reloads from paying twice.
Daily result stars never enter Economy's normal level records. See EVENTS.md and DATA_FORMATS.md.

## Performance budgets

| Item | Budget |
| --- | --- |
| Game frame rate | 60 fps on both laptops at 1080p |
| Tracker frame rate | 30 fps target, 20 fps minimum |
| Letter latency (hand still to `letter_accepted`) | Under 300 ms including the hold frames |
| Tracker CPU on the Intel i5 | Under 35% of total CPU |
| Save write | Under 20 ms, never on a frame where a challenge is live |

## Platform notes

- **MacBook (M5):** Godot uses Metal. Later, an optional Swift helper can replace MediaPipe with Apple's Vision hand pose, speaking the same protocol, so the game does not change.
- **HP Envy (Intel i5):** Godot uses Vulkan or Direct3D 12 on integrated graphics. Keep particle counts modest. Intel's OpenVINO can speed up the classifier later if needed.

## Privacy and safety

- The tracker binds only to 127.0.0.1 and never writes frames to disk.
- The game never opens network connections except the localhost tracker socket.
- The save file holds progress and settings only. No names, emails, ages, photos.
- No real-money purchases, no ads, no analytics.

## Errors and fallbacks

| Problem | What happens |
| --- | --- |
| Tracker not running or silent for 2 s | Status `disconnected`, Sign it becomes Read it, small banner |
| Camera missing or blocked | Tracker sends `status: no_camera`, same fallback |
| Content JSON invalid | Game refuses to start in debug builds with a clear error, CI catches it first |
| Save file corrupt | Keep the bad file as `save.bad.json`, start fresh, emit `save_reset`, skins show a friendly message |

## Testing strategy

- **Engine:** GUT unit tests for every engine script. Inject `Clock` and a seeded random generator so tests are deterministic.
- **Tracker:** pytest for features, smoothing, protocol. No camera in tests.
- **Integration:** run the game with the debug skin and the fake tracker.
- **Playtests:** every milestone ends with both of us playing it and writing down what felt bad.
- **Sign content:** reviewed by Deaf ASL signers before release.


## Preferences

The title Settings screen edits a draft. Apply calls Game, which delegates to Profile for
strict validation, runtime application and a deferred safe save. Back or Escape discards
unfinished edits and restores title focus. Browsing settings never starts a session.
Profile preserves unknown loaded fields, rejects unknown edit keys and emits settings_changed
only after all requested preferences apply. Invalid values or an occupied port emit
settings_failed and retain the previous settings. Network changes wait until outside study/live.

Preferences applies audio gains to the SFX and Music buses. Zero volume mutes only that bus.
Audio assets are not bundled yet. Future players must choose the appropriate bus.
TrackerClient opens the saved localhost receive port when Profile loads. Rebinding tests
use an injected socket adapter; a failed bind never closes the existing listener. Control
always goes to 47801. Mirror preferences travel in config on Apply and on reconnect.
Each root skin attaches a presentation bridge that queries Game and listens for settings_changed.
The bridge passes a snapshot to dumb UI helpers, tags decorative views, and handles widgets
created after the screen opens. UI helpers never read autoloads. Font sizes are based on
original values so repeated application cannot compound scaling. Large display lettering
and sign-art labels keep their original sizes. The fixed prototype layout remains at 100%;
larger reading sizes reflow mode cards, stores, study cards and HUD areas, with scrolling
for long settings/results/catalog content. Keyboard focus follows scrollable controls.

The optional palette uses blue for success and amber for misses. Status marks, result words,
letter check/cross symbols and timer length/seconds remain available without distinguishing
colors. Reduced motion stops decorative loops, cursor particles, shakes, count-up effects,
celebration particles and pop-ins. Enemy distance, remaining-time bars and the memory bubble's
fade/flash deadlines still communicate the same engine state. No preference alters grading,
difficulty, timers, word selection or the economy.
