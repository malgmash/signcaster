# M10 progress, daily challenge and streak playtest

Open `game/project.godot` in Godot and run. M5 tracker work stays with its owner.
Read it needs no webcam. Settings are persisted now; their controls and effects are M11.

## Progress survives restarts

1. Finish a QB drive or Wizard path. Note the wallet and stars.
2. Buy a cosmetic, then equip it. Close the game normally, then reopen it.
3. Check the wallet, ownership and equipment in both stores. The shared wallet and each
   mode's stars must match. The menu Wizard and gameplay character retain their equipment.
4. Finish another level. Close the game during a later live challenge. Reopen: already
   earned rewards and word progress remain, but the unfinished challenge does not get graded.
5. In a fresh test profile, complete the first Wizard path perfectly with fast answers.
   The wallet should be 55 coins. Restarting never awards those coins a second time.

## Save locations and reset

- Windows: `%APPDATA%\Godot\app_userdata\Signcaster\save.json`
- macOS: `~/Library/Application Support/Godot/app_userdata/Signcaster/save.json`

Close the game first. To reset for testing, move `save.json`, `save.json.previous` and
`save.json.tmp` out of that folder into a backup folder. The game starts fresh next time.
Keep the backup if you want to restore your progress. Quarantined `save.bad*.json` files
are never loaded as current progress.

## Recovery and failures

Use a backup/test profile for these steps.

1. Close the game and back up the save, then replace `save.json` with plain text such as
   `broken save`. Reopen: the game starts fresh with a friendly notice. The original contents
   are kept as `save.bad.json` (or a numbered name if one already exists).
2. Close and restore your backup. Rename `save.json` to `save.json.previous` to simulate
   an interrupted replacement. Reopen: the original progress is restored.
3. A write failure must leave the previous committed progress recoverable. The game shows
   a save notice and retries at the next safe moment. Do not close until it reports success
   if you want to keep changes made since the failure.
4. A save with a version newer than this build is kept unchanged. A friendly notice explains
   that the newer game is needed; this run cannot overwrite it.

Command-line script runs, including GUT, do not automatically load or write your profile.
Automated save tests use temporary folders and injected file failures.

## Daily challenge and streaks

The second approved M10 pass adds daily entry, date controls and streak playtest steps here.
