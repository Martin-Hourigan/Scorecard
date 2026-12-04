# Scorecard (working title)

Dice fights on a tabletop. Your turn: roll (up to 3 times, keeping any dice
you like on the shelf), then use one box on your scorecard. Each box needs a
pattern on the dice (a pair, a full house, 4 in a row...) and does its thing;
used, it's crossed out. When every box is crossed out the card is fresh.
What you hold (left hand, right hand, accessory) changes rows - and some
items change a die (a dagger's red d4) or add one (the talisman's d20).
The run is a map: pick your way up through fights, elites, shops and rest
stops to the ogre. Fights pay gold; after one, take one of three finds.

Run: `play.bat`. Phone: install the APK from the GitHub releases; after that
the menu's update button fetches new versions.

| | |
|---|---|
| tap the tray or the cup | roll (the lit dots on the cup are the rolls left) |
| tap a die | keep it on the shelf / back (after the last throw they all line up) |
| equip screen | tap a bag item, then a slot; tap a slot to empty it; DONE (GEAR on the map opens it) |
| map | tap a ringed place to go there |
| shop | tap to see, again to buy; LEAVE |
| rest stop | REST (heal) or tap an item to see its upgrade, again to upgrade it |
| tap a box | pick it (it shows what it would do); tap it again to use it - its dice are spent; use more boxes with the rest. Boxes with a ring (Strike, Guard) are never crossed out |
| the cup | roll |
| END TURN | by the cup: ends your turn (ringed red once you've used a box) |
| the strip along the top | each enemy's plate (what it'll do, its health): tap to pick who you hit |
| the arrow, right side | swap between the enemies (where a fight starts) and the table; or drag anywhere but the tray (the mouse wheel too) |
| upright: drag the scorecard up | see all of it (it tucks away again after you use a box) |
| phone back | the menu |
| menu: ROTATION | AUTO (follows the phone), PORTRAIT, LANDSCAPE - kept for next time |

Tests: `godot --headless --path . --script res://tests/spot.gd`.
Build: `build_apk.bat`. Release: `python tools/release.py 0.2 "what changed"`.
Icon: `python tools/make_icon.py`. Charms: little passive bonuses (as many as you find), tokens by your health.

Dev: `--act <0-2>` (before the others), `--fight <n>` (a 4th-7th floor group), `--boss` / `--boss2`, `--elite <n>`, `--enemy <kind>`, `--look 1`, `--all-in-view`, `--classic` (symbol dice off), `--overlays a,b`, `--reward fight|elite|boss`, `--event <name>`, `--peek` (the map open), `--run` (the map), `--charms a,b`, `--enemy <kind>`, `--shop`, `--gear left,right,accessory`, `--dice <n>` (n more d6s, after the others), `--extra 2,8` (found dice: a coin, a d8), `--kept <n>` (the first n dice on the shelf), `--equip`, `--upright` (a tall window).
