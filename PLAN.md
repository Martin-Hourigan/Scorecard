# Scorecard - plan

Martin (2026-11-29): loves Yahtzee and dice; wants a simple, non-action phone
game with a more unique take. Dice you roll decide which attacks/defences you
can use; equipment gives the dice and the attacks; low rolls can still go on
defence; a d20 for something special on a 20; upgrades add dice, improve dice
or improve attacks. Research: Dice Throne (the board game he remembered:
Yahtzee rolls -> combo abilities), Dicey Dungeons (dice into equipment slots -
closest to the raw idea), Slice & Dice, Die in the Dungeon, and the
Yahtzee x Balatro scorers (Pip My Dice, Dice of Kalma...).

Chosen take (Martin: "go with that idea"): THE SCORECARD IS YOUR MOVES.
Equipment writes boxes on a Yahtzee-style card; each box needs a pattern and
is crossed out once used (for nothing if it doesn't fit); a full card is fresh
again. Three rolls a turn, keep what you like. Enemies show what they'll do.

Look (Martin): 3D simulated physics dice with a pixel filter over the top,
pixel art for the rest, the play area diegetic. Built: the whole game drawn at
384x216 and scaled up whole; a top-down orthographic table (wood, felt tray,
shelf for kept dice); scorecard, enemy card, intent token, health slip and the
leather dice cup are pixel art lying on the table.

## v0.1 (built) - MY CALLS, all placeholders (scripts/data.gd)
- Start: 5 d6 + the talisman's d20, 3 rolls, 40 health.
- Start gear and boxes: hands (Chance: anything, half the total, damage;
  Ruin: 5 same, 50), sword (Slash: pair, sum+2; Cleave: 3 same, sum+6;
  Thrust: 4 in a row, 18), shield (Block: every 1-3, twice their sum, block;
  Shield wall: full house, block 22), talisman (Smite: d20 on 20, 35; Prayer:
  the d20, heal half it).
- Finds after a fight (one of three): axe (Chop, Hew), bow (Volley, Aimed
  shot), helm (Brace), herb pouch (Mend), lucky coin (+1 roll), another die,
  rest (heal 15).
- Block lasts through the enemy's turn, gone at your next.
- Run: rat, bandit, wolf, knight, bandit, ogre. Enemy moves cycle: attack,
  block, grow (+attack).
- Tap a box once to pick (shows its number), again to use. Tap the tray or
  cup to roll. A die propped on another is read by the face most nearly up.

## v0.2: upright too (Martin)
- "Have a profile orientation too for mobile and ... an auto rotate option".
  Upright the screen is 216x384: enemy, token, health and cup across the top,
  tray and shelf in the middle, the scorecard in two columns along the bottom
  (scripts/layout.gd). Turning mid-throw reads the dice where they are.
- Menu ROTATION button (Martin named it): AUTO (default) / PORTRAIT / LANDSCAPE,
  saved in user://settings.cfg.

## More combinations, always-there boxes, the sheet (Martin)
- "more yahtzee combinations ... always have a pair, or 2 in a row for basic
  attack and block". Your hands now: STRIKE (pair, damage = the pair) and
  GUARD (2 in a row, block = the two) - never crossed out, usable every turn
  (a small ring by the name); plus Chance and Ruin as before.
- New patterns: two pairs, 2 / 3 in a row, ones..sixes. Sword: Slash (two
  pairs +4), Cleave, Thrust. Shield: Block, Parry (3 in a row +4), Shield
  wall. New finds: daggers (Flurry: 3 in a row +5; Stab: ones x6), mace
  (Crush: full house 26; Bash: two pairs x1.5). Numbers MY CALLS.
- Upright, the scorecard is a sheet mostly tucked below the screen: its name
  and first row (Strike, Guard) show; drag it up to see it all (or tap its
  top); it tucks away again once a box is used. Sideways it stays a column.
- The d20 is bigger and every die's texture is unfiltered, so its numbers
  read under the pixel filter.

- Livelier throws (Martin: "spin and bounce a bit more"): thrown from higher,
  faster spin (28-42), bouncier dice (0.5) and tray (0.45), less damping
  until 1.1 s; read where they lie by 1.7 s.

## Open
- Upgrading boxes and dice (better faces, loaded dice, d8s) - not built.
- More than one card refresh rule? Enemies with dice of their own?
- Map between fights (choose paths) vs a straight line.
