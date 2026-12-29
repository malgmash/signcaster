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

Text size, palette and reduced motion controls follow in the accessibility pass.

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
