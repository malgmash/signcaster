# M7 progression review

M7 builds on M6. Merge and review M6 first. M7 is ready for tuning after the checks below;
the roadmap box stays unchecked until the branch is merged and both teammates have playtested it.

## Approved tier table

QB times are before adaptive adjustments. Wizard multiplies them by 1.6, has untimed study,
and always keeps its bubble visible. Each adjacent row changes one gameplay setting.
Boss metadata marks the longer level; it does not add another timer or scoring rule.

| Group.drive | Seconds | Word length | Bubble | Directions | Challenges | Twist |
| --- | --- | --- | --- | --- | --- | --- |
| 1.1 | 12 | 3 | stay | Read it | 4 | none |
| 1.2 | 10 | 3 | stay | Read it | 4 | none |
| 1.3 | 10 | 3 to 4 | stay | Read it | 4 | none |
| 1.4 boss | 10 | 3 to 4 | stay | Read it | 6 | none |
| 2.1 | 10 | 3 to 4 | stay | Read it | 4 | none |
| 2.2 | 9 | 3 to 4 | stay | Read it | 4 | none |
| 2.3 | 9 | 3 to 4 | stay | Sign it | 4 | none |
| 2.4 boss | 9 | 3 to 4 | stay | Sign it | 6 | none |
| 3.1 | 9 | 3 to 4 | stay | Sign it | 4 | none |
| 3.2 | 9 | 3 to 4 | stay | mixed | 4 | none |
| 3.3 | 9 | 3 to 4 | fade | mixed | 4 | none |
| 3.4 boss | 9 | 3 to 4 | fade | mixed | 6 | none |
| 4.1 | 9 | 3 to 4 | fade | mixed | 4 | none |
| 4.2 | 9 | 3 to 4 | flash | mixed | 4 | none |
| 4.3 | 9 | 3 to 4 | flash | mixed | 4 | audible |
| 4.4 boss | 9 | 3 to 4 | flash | mixed | 6 | audible |

Fresh progress gives a shorter first level: 3 new words in QB or 2 in Wizard. Later levels
fill with familiar eligible words. No word repeats within a level, including audible replacements.
Two stars requires at least 75% success; three requires all successful with at least half fast.
Stars count the final attempt in each slot. Retrying can improve the result without adding slots.

## Ten-minute playtest

Open `game/project.godot` in Godot and run the project. The sign cards still use the existing
placeholders, so this checks game flow and recall of the study word, not ASL recognition accuracy.
Use the existing fake tracker for Sign it if a trained webcam setup is unavailable.
From `tracker/`, run `python -m signtracker.fake --word ABCDEFGHIJKLMNOPQRSTUVWXYZ --delay 0.05 --loop`.
Before changing levels in debug, finish the current attempt or choose Skip study, then Give up.

1. **Minutes 0 to 3: QB progression.** Start QB with fresh progress. Confirm the first drive
   has 3 plays. Complete it, then try the four-drive ramp and the six-play boss card,
   "Two-minute drill!". Verify Group 2 starts with 4 plays and the HUD updates.
2. **Minutes 3 to 5: adaptation and retry.** Press F9 for debug, select QB, and start level 7
   (group 2, drive 3). Press F10. Give up twice using Retry between attempts. The factor should
   become 1.15; the next attempt gets more time. Three fast completions should reduce it.
   After ending an attempt, select level 9: the new group resets the factor to 1.00.
3. **Minutes 5 to 7: memory and audible.** In debug, try level 11 for fade and level 14 for
   flash. Pause before the bubble disappears and verify it resumes with the same time left.
   Try level 15 after introducing several words. Wait until halfway through a live play:
   an available familiar alternate replaces the target and clears letters without adding time.
   If none fits, no audible fires. In QB, the corresponding play points and displays the new call.
4. **Minutes 7 to 9: Wizard and review.** Select Wizard in debug. Study should wait until
   Skip study, the live timer should be longer, and the bubble should stay visible even on
   level 14. Use F10 to watch successful words move up boxes and misses return to box 1.
5. **Minute 9 to 10: results and feedback.** Check a 4-play drive with 3 successes earns
   2 stars. A retry should keep the same word and never add a play. Note the tier, mode,
   factor and word when something feels too easy, too hard or unclear.

The ten-minute check samples the progression. Before merging, also complete one full season
on each laptop and check each boss and the easier start of the next group.

## Milestone checklist

- [ ] Play a full season. Does each boss feel hard but winnable? Does each new group feel fresh?
- [ ] Watch the F10 overlay while failing on purpose. Does the game ease off?
- [ ] Tune numbers in `difficulty.json`, not in code.

## Remaining work outside M7

- M5 recording, training and real-camera validation remain with the teammate doing that milestone.
- M6 still needs the real-camera checks on both laptops, including repeated letters and latency.
- Coins and store purchases remain M8. Wizard visuals remain M9. Progress saves remain M10;
  restarting the game currently clears word boxes and the session calendar.
- Decoys need reviewed sign media and a separate design pass. Existing missing store-art warnings
  and placeholder sign cards remain. No word or sign content was added in M7.
- The sibling `../ui-concept/NOTES.md` remains the visual reference for later art work.
