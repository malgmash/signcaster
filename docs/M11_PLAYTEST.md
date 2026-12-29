# M11 settings and accessibility playtest

Open `game/project.godot` and run the project. M5 classifier work remains with its owner.

## Settings and preferences

1. From the title, use Down to focus Settings and Enter to open it. Tab and Shift+Tab
   should stay inside the settings controls; Escape returns focus to Settings on the title.
2. Change Mirror hands, both volume sliders and the tracker receive port. Back out before
   Apply, reopen Settings, and confirm those unfinished edits were discarded.
3. Apply Mirror hands and set both volumes to zero. The labels say Muted. Close and reopen
   the game: the settings should remain. Raise a volume again to unmute that bus.
   This build has no audio assets yet, so an audible volume test awaits those assets.
4. Run the fake tracker with a matching custom game port, for example from `tracker/`:
   `python -m signtracker.fake --game-port 49020 --word BLUE`. Set the game's receive port
   to 49020 and apply. Tracker status should reconnect. Control remains on 47801.
5. Try 47801 as the game receive port. Apply must explain the invalid value and keep the
   previous settings. For an occupied-port check, hold another localhost listener on a
   different port and try selecting that port. The old tracker connection must remain.
6. After changing the receive port, restart the tracker with the matching `--game-port`.
   Without a tracker, both modes must still work in Read it. Confirm mirror config with
   a human using their own webcam; no frames are recorded or leave the tracker process.
7. Play a QB drive and a Wizard level, return to the menu, and reopen Settings. Coins,
   equipment and daily progress should be preserved.

## Text size, palette and motion

1. Open Settings and select 150% text, the colorblind-safe palette and Reduce motion. Apply.
   Return to the title: fonts should grow, decorative loops should stop, and mouse navigation
   should switch immediately. Tab/Shift+Tab must keep settings controls reachable by scrolling.
2. At 300%, check the title, both mode cards, daily buttons and both stores. Scroll and Tab
   through content. Item names, prices, ownership and equipped status must remain readable.
   Return to 100% and confirm the usual prototype layout is restored.
3. Play QB and Wizard in Read it. Miss a letter, then enter the right letter: cross/check
   symbols must distinguish rejection from acceptance. Success uses blue; misses use amber.
   The timer retains its shrinking length and seconds; grading and earned coins are unchanged.
4. Try study, live play, a failed attempt, retry, pause, level results and the store in both
   modes. With reduced motion, results appear immediately and rewards do not count upward.
   Enemy distance and timer/memory deadlines still reflect the actual challenge.
5. Quit and reopen the game. All three preferences should persist. Resize to 960x540 and a
   taller window and repeat the keyboard checks. Then disable the options and check the
   normal animations and layout again.

The title logo, already-large display words and sign-art labels retain their designed sizes.
The reading-size setting scales body text and controls. It does not change sign media.

## Review before public release

- Cross-review the changes, then play a whole game in each mode.
- Have a human with Deaf ASL signers review sign content before public release.
- Repeat the manual checks on macOS as well as Windows.


## Automated and rendered checks for the settings pass

- 266 GUT tests and 1971 assertions pass, including deterministic occupied-port failures,
  unchanged active listeners, settings restart, invalid edits and save failures.
- GDScript lint/format, engine boundaries, skill sync and 13 validator tests pass.
- Content validates with the existing 24 pending catalog-art warnings.
- Windows OpenGL checks used real keyboard and pointer events to edit and apply settings,
  exit from the port field, restore focus and restart with the same preferences.
- Screens were inspected at 1280x720, 960x540 and 1280x900. macOS and webcam mirror checks
  remain manual tasks for the team.


## Accessibility validation

- 271 GUT tests and 2014 assertions pass, including settings round trips with reduced motion,
  success/miss symbols in both modes, timer palettes, non-compounding font sizes and restoring
  the original layout after enlarging text. Debug daily controls stay connected when entering
  and leaving the scrolling layout.
- Windows OpenGL checks complete a full QB drive and Wizard path using keyboard input at
  150%, including pause/resume, both stores, results and 960x540 / 1280x900 windows.
- Settings, title, mode cards, store, study, live and success screens were rendered at 300%.
  Returning through Apply to 100% restores the title's layout and Play button background.
- Human cross-review, full-season playtesting on both laptops and ASL review remain release
  prerequisites. No sign media or descriptions were added in these changes.
