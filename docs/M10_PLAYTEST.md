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

1. On mode selection, choose **QB Daily** or **Wizard Daily**. Check the date label in the
   game HUD. On a fresh profile, QB has three plays and Wizard has two waves.
2. Finish the daily with fast correct answers. A fresh Wizard daily pays 75 coins (55 ordinary
   rewards plus the 20-coin daily bonus); QB pays 90. The result says DAILY COMPLETE.
3. Return to the menu. Both daily buttons say complete, the shared streak is one day, and
   ordinary progression stars did not increase. Restart and check those values again.
4. Press F9 for the debug skin. Finish/leave active play before changing dates. Enter tomorrow
   as YYYY-MM-DD and click **Set test date**. Play the daily: the streak becomes two.
5. Continue on consecutive dates to seven days. One freeze is earned. Skip exactly one date
   and complete the next: one freeze is consumed and the streak continues by one played day.
6. Skip two dates: the streak restarts at one. Coins, items and unused freezes remain.
7. Set the date back to a claimed day. The menu must not offer another bonus. Use **System
   date** when finished. A fake date is not saved; its earned progress is, so use a backup
   test profile if advancing far into the future.
8. To test midnight automatically, inject a new calendar instant after daily entry. Its
   completion belongs to its starting day and the new day's daily remains available.

The debug date controls are unavailable in release builds. Both modes remain playable
without a webcam. Sign cards are still placeholders pending reviewed ASL media.
