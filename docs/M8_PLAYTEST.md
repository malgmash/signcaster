# M8 coins and QB locker room playtest

Open `game/project.godot` in Godot and run the project. Choose Play, then QB. A webcam is not needed:
without the tracker, challenges use Read it. M5 tracker work stays with its owner.

## Title screen and mode selection

1. Watch the stadium/forest backdrop, floating SIGN tiles and character loops. The QB throws
   after recovering from the tackle; the wizard's hat flies off, then the spell flips the monster.
2. Choose **Play** to see the two mode cards. Learn to Sign is marked as unavailable. Settings opens from the title. QB and Wizard are playable. Use Tab and Enter/Space, or press 1 on mode selection.
3. Choose **Store**, click the wallet, or press S. The locker room opens without starting a
   drive. Its Wizard Shop tab switches catalogs without starting a session. On fresh progress the wallet is zero, so paid items explain how many coins are needed.
4. Press Esc in the store. It returns to mode selection with Store focused. Press Esc again
   to return to the title. F9 opens the debug skin outside the store.
5. Pointer navigation shows sparks and a brief smoke transition. Keyboard navigation is
   immediate. Move outside the game window or enter QB and check that the normal cursor returns.
6. Resize the window, including a taller shape. The 1280x720 layout stays centered and scales
   to fit. Check that headings, cards and buttons stay readable on both laptops.

After earning coins in QB, return to the menu and open Store again. The wallet and equipment
must remain available, and buying/equipping must work without starting another drive.

## Earn coins quickly

Complete the first four drives with fast correct answers. Study the word, press Space to snap,
then type the word before half the live time has elapsed. Press Space again to skip the
celebration, or let it advance. The first fresh drive contains three words; later drives have
four, and the fourth is a six-play boss.

With the current JSON settings, those drives pay 70, 85, 85 and 115 coins, totaling 355.
That covers the 300-coin retro jersey. Success pays 10, fast adds 5, and a perfect drive adds 25.
The results count includes the bonus; opening the store does not pay again. A slow success
still earns coins. Replay drive starts a new attempt that can earn more coins, while stars
keep only each drive's best result. No debug cheat or release-build exception was added.

## Try the locker room

1. On drive results, choose **Store** or press S. Check the wallet agrees with the HUD.
2. Hover or focus the retro jersey card to preview it. The field and inventory should stay unchanged.
3. Activate the card once: its price should turn gold and say **Tap again to buy**, with no charge.
   Activate it again to buy, then choose **Equip** on that card. Buying alone should not equip it.
   Expect 55 coins left after the four fast drives above. The card should now say **Equipped**.
4. Choose **Back**, then **Next drive**. The QB wears orange in both the huddle
   and live field. Teammates keep their home jerseys.
5. Open Store after another drive. Use the equipment filter. Choose Night stadium and try
   its locked button: the message should name the 30 QB-star requirement and your current
   total. Coins should not change. Try an affordable-unlocked item with too few coins and
   check the message says how many more coins you need.
6. Use Esc to leave the store. It should return to results without pausing or advancing.
   Replay drive should restart that drive. Retry after a sack still retries only that play.
7. Try the other cosmetics when earned: gold helmet, cyan cleats, mint football with a glow,
   dark night turf, and a rocking victory dance instead of the ball-spike celebration.
   Previewing and equipping must not change timers, difficulty, score or rush speed.

The store supports pointer selection, Tab focus, Enter/Space for the focused card, and Esc
to return. Category pills filter the four-column grid. Items for sale appear before owned
equipment. Changing categories, previewing another item or closing the store cancels a
pending purchase confirmation. Resizing the window scales and centers the prototype's
1280x720 stage. The supplied Nunito/Fredoka fonts and exported artwork load locally.

## Debug and automated checks

F9 opens the debug skin from QB. F8 toggles the store panel. Choose a mode to inspect that
catalog, then use Buy or Equip. The panel shows coins, best stars and exact transaction
events. Switching modes shares the wallet but keeps separate equipment and unlock stars.
The normal debug level controls let you replay easy levels for more coins.

From the repo root, using the installed Godot executable if `godot` is not on PATH:

```powershell
godot --headless --path game -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit
python -m unittest discover -s scripts -p test_validate_content.py
python scripts/validate_content.py
python scripts/check_engine_boundaries.py
gdlint game/engine game/skins game/ui
gdformat --check game/engine game/skins game/ui
```

Mounted-scene tests cover earning 355 coins, preview/buy/equip, the next-drive jersey, locked
and insufficient-funds messages, filtering, store keyboard isolation, replay versus retry,
all six equipment slots, and unchanged gameplay settings. Core tests cover duplicate buys,
overspending, unlock boundaries, reward totals and serialization.
Mounted menu tests cover title/mode navigation, focus restoration, unavailable features,
menu-store purchase/equip, shortcut isolation and cursor restoration on menu exit.

## QB gameplay visual pass

1. Choose Play, then QB. Check the green huddle card, play diagram, letter captions and circular
   countdown. Press Enter or Space, or click Break huddle, to snap.
2. Check the side-view QB and three defenders, thought bubble, top pocket timer and bottom
   letter slots. Correct letters show a check; a wrong letter flashes a cross without adding it.
3. Press Esc or click the pause button. The pocket, rush, bubble and study countdown must stop.
   Resume and verify that the remaining time continues from where it stopped.
4. Let a play fail, then press R. Its marker returns to the current play, with no extra slot.
   Finish the retry and check that the same marker becomes a check.
5. Reach a six-play boss drive and check all six markers. Resize the window to a small or tall
   shape; the entire stage should stay centered and readable. Equipment stays visible in play.
6. Finish a fast play and watch the throw, touchdown text, confetti and result card. The card
   reveals the word and shows earned points, coins and time left. It advances after two seconds;
   Enter, Space or a click can continue sooner. Pause during the result to read it longer.
7. The first instant success shows 200 points at x1.0. The HUD shows NEXT PLAY x1.1. A following
   instant fast success shows 220 points at x1.1. A slow success uses the entering multiplier
   once, then the HUD returns to x1.0 for the next play. Actual points depend on time left.
8. Fail one letter short and check the near-miss message and revealed word. Retry, finish the
   drive, and verify that its summary has one entry per play, showing the retry's final grade.
   Stars, points and earned coins should match the completed drive without another wallet award.
9. Use Replay drive (R), Next drive, Locker room (S), and Main menu. Tab and Enter can operate
   result and pause buttons. Closing the locker room returns to the same results and wallet.

## Human acceptance checklist

- [ ] Earn coins, buy the retro jersey, see it on the QB in the next drive.
- [ ] Try to buy a locked item. The message should be clear and friendly.
- [ ] Check that store items have no gameplay fields: `python scripts/validate_content.py`.
- [ ] Try the screens and celebration animations on both laptops.

## Limits of this milestone

- Wallet, stars, inventory and equipment stay in memory across modes, drives and menu trips.
  Progress now saves on this device. See M10_PLAYTEST.md for resetting a test profile.
- The locker room uses the supplied prototype's theme and artwork, adapted to the existing
  12-item catalog. Its eight placeholder QB skin slots and rarity tiers are not content changes.
  Final catalog PNGs are still pending, so the validator's 24 missing-art warnings remain
  expected. The original sibling `../ui-concept/` remains separate and unchanged.
- Wizard store logic is available through the facade and debug panel; the Wizard shop UI is M9.
- The title, mode cards, QB gameplay, results and pause screens use prototype art and layout.
  Learn to Sign requires a separate design pass; reduced-motion controls are still
  pending. The prototype's title loops currently play continuously.
- Existing sign-card placeholders and real-camera M6 checks are unchanged. M5 is not part of M8.
- The QB visual port is split into field/huddle/HUD and results/pause PRs. Both target `main`.
  Merge the field pass first, then include the updated main history in the results branch.
