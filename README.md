# Scorecard (working title)

Dice fights on a tabletop. Your turn: roll (up to 3 times, keeping any dice
you like on the shelf), then use one box on your scorecard. Each box needs a
pattern on the dice (a pair, a full house, 4 in a row...) and does its thing;
used, it's crossed out. When every box is crossed out the card is fresh.
What you hold (left hand, right hand, accessory) changes rows - and some
items change a die (a dagger's red d4) or add one (the talisman's d20).
Six fights; the last is the ogre. After each fight, take one of three finds,
then the equip screen.

Run: `play.bat`. Phone: install the APK from the GitHub releases; after that
the menu's update button fetches new versions.

| | |
|---|---|
| tap the tray or the cup | roll (the lit dots on the cup are the rolls left) |
| tap a die | keep it on the shelf / back (after the last throw they all line up) |
| equip screen | tap a bag item, then a slot; tap a slot to empty it; DONE |
| tap a box | pick it (it shows what it would do); tap it again to use it. Boxes with a ring (Strike, Guard) are never crossed out |
| upright: drag the scorecard up | see all of it (it tucks away again after you use a box) |
| phone back | the menu |
| menu: ROTATION | AUTO (follows the phone), PORTRAIT, LANDSCAPE - kept for next time |

Tests: `godot --headless --path . --script res://tests/spot.gd`.
Build: `build_apk.bat`. Release: `python tools/release.py 0.2 "what changed"`.
Icon: `python tools/make_icon.py`. Dev: `--run`, `--fight <n>`, `--gear left,right,accessory`, `--equip`, `--upright` (a tall window).
