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

## v0.4: equipment changes the card (Martin)
- "equipment ... should be replacing the standard effects not adding more and
  more options ... an equip screen Diablo style, two hand equipments just to
  start with, two handed weapons will alter more results ... altered dice a
  different colour depending on the equipment ... the D20 an accessory".
  Then: "keep the code to add a new row ... that's more special equipment",
  "equipment CAN alter dice but they don't have to ... some change a dice down
  to a D4", "allow the D20 to go towards any other combo as well as its own",
  "all the dice line up when you roll for the last time".
- The card is now one standard row per pattern (data.gd ROWS / STANDARD):
  pair (always), 2 in a row (always), two pairs, 3 same, 3 in a row, 4 same,
  full house, 4 in a row, 5 in a row, 5 same, anything. Standard effects and
  names are MY CALLS.
- Slots: left hand, right hand, accessory. Items (MY CALLS): sword (pair ->
  Slash, 3 same -> Cleave), shield (2 in a row -> Block, full house -> Shield
  wall), dagger (a d6 becomes a red d4; 3 in a row -> Flurry, 4 in a row ->
  Backstab), mace (two pairs -> Bash, 4 same -> Smash), greatsword (two hands:
  pair, two pairs, 3 same, 4 same), bow (two hands: a d6 becomes a green d8;
  3/4/5 in a row), talisman (accessory: a gold d20 + adds Smite, Prayer),
  lucky coin (accessory: +1 roll), herb pouch (accessory: adds Mend).
  The right hand's change wins if both hands change a row. Changed rows show
  the item's colour on the card.
- Every die counts toward any pattern (the d20 too; runs past 6 count).
- Finds go into a bag; after each find the equip screen (tap a bag item,
  then a slot; tap a slot to empty it); DONE starts the next fight.
- The last throw of a turn: every die, kept ones too, lines up in one row,
  lowest first, the d20 at the end.

## Sounds and a pause (Martin)
- "nice dice rolling sounds, and give the rolls like a half second more to
  settle before lining them up". Sounds are made in code at start
  (scripts/sfx.gd): click (die on die), knock (rim), thud (felt, only real
  drops), tick (dropping into line), rattle (scooped up); volume by how hard
  it hit, pitch nudged. Dice now lie where they fell 0.5 s before lining up,
  and are read where they lie by 2.2 s (was 1.7).

## v0.5: the map (Martin)
- "some sort of decision making in the run, like how Slay the Spire has that
  little map you can pick from, and then a boss at the end, shops, and rest
  stops". The run is a map (scripts/run_map.gd): 7 floors, 4 lanes, 4 paths
  climbing a lane over (or not) each floor, joining where they meet; the boss
  on top. Floor 1 all fights; the floor before the boss all rest stops;
  between: fight 50 / elite 14 (floor 3+) / shop 16 (floor 2+) / rest 16
  (floor 3+) by weight; at least one shop. MY CALLS.
- Gold: 12 a fight, 28 an elite, +0-6. Fights then finds (elites: equipment
  only) then the equip screen, then the map.
- Shop: three pieces of equipment you haven't got (40), a die (30), a mend
  of 12 health (15, buy again). Tap to see, again to buy; LEAVE opens the
  equip screen.
- Rest stop: heals 35% of your health, then the equip screen.
- GEAR on the map opens the equip screen any time between places.
- Fights: floors 1-3 rat / wolf / bandit, 4-7 bandit / wolf / skeleton (new);
  elite the knight; boss the ogre (95 health now).

## v0.6: charms (Martin)
- Accessories make the bigger changes (add dice, change how play works);
  CHARMS are Slay the Spire relics - little passive bonuses, unlimited.
  "Something that changes the way that the rolls function without you having
  to pick a new different thing." "Used" dice = those making the box's
  pattern (Rules.used).
- Charms (Martin OK'd the list; numbers MY CALLS): mending charm (5s and 6s
  used heal 1 each), whetstone (pair row +2), iron ring (1s used block 2
  each), gambler's token (a 6 on the first throw: +1 roll, once a turn),
  lucky knot (start a fight with 5 block), snake eyes (two 1s on the table:
  +4 damage). Tokens on the table by your health; one hops when it acts.
- Where: finds after fights; every elite gives one for sure (its finds are
  then equipment); the shop sells two (35).
- Herb pouch (accessory) is now passive: 5s and up used heal 2 each.
- Enemy intent: a bigger token - a sword and the damage (red, pulsing), a
  shield and the block, or an arrow up (growing).

## v0.7: upgrades (Martin)
- Weapons and accessories can be upgraded once each (+). A rest stop is now
  a choice: REST (heal 35%) or UPGRADE one item you hold or carry (tap to see
  its + version, again to make it). The shop sells one upgrade (45).
- Upgrades (data.gd PLUS, MY CALLS): Sword+ Slash +5, Cleave +12; Shield+
  Block x3, Shield wall 30; Dagger+ no d4 (rows kept); Mace+ Bash x2, Smash
  x4; Greatsword+ also full house -> Whirlwind 30; Bow+ its d8 a d10;
  Talisman+ Smite on 19 or 20; Lucky coin+ +2 rolls; Herb pouch+ heals 3.
- Item lines now show how much a row does (+3, X2, a flat 30).

## Sounds, second go (Martin: "they're popping ... not a nice dull thud of
heavy dice on velvet")
- Rebuilt (sfx.gd): each sound a low sine thump dropping slightly in pitch,
  a muffled (twice low-passed) breath of noise, a 4 ms eased swell at the
  start (the old ones started at full loudness: the pop), soft-rounded peaks,
  quieter per voice (-9 dB) so many at once don't clip; a Dice bus with a
  2.6 kHz low-pass and a little room reverb. Measured: centres ~200-450 Hz,
  under 2% of energy above 1 kHz (die-on-die used to ring at ~3 kHz). Pitched
  so a phone speaker (little below ~250 Hz) still plays them.
- tests/sound_demo.gd writes each.wav and roll.wav to listen to on a PC.

## v0.9: the fighter, six places, several boxes a turn (Martin)
- "classes eventually ... start out with a basic fighter class ... each of
  the different combinations will have a default attack ... depending on the
  weapon, that will change what that does. It either changes what it does or
  it enhances it." Data.CLASSES.fighter.rows = the card's defaults. An
  item's row either CHANGES it (its own name/effect) or ENHANCES it
  ("enhance": +add / +mult on the fighter's). Sword: pair Strike +3
  (enhance), 3 same -> Cleave (front row). Greatsword: pair +5, two pairs ->
  Sweep (front row)... (MY CALLS).
- "multiple enemies ... 6 positions, 3 front row, 3 back row ... attacks that
  attack everyone in the front row, or push through the front row to the
  back row. You won't be able to attack the back row until all the front row
  enemies are gone." Row targets: one (picked), front (the reachable row),
  pierce (picked + the one behind). Tap a standee or its plate to pick.
  Every enemy acts on the enemies' turn. Groups (Data.FIGHTS / ELITES /
  BOSS), new archer (back row); enemy health lowered for groups (MY CALLS).
- "the UI be able to be scrolled. So the enemies are sort of like rotated up.
  You can see them standing ... pull the game board down, so it's almost
  like you're looking up from the game table". Above the table, a stage:
  standees (back row higher, smaller, behind), intent tokens on them. Its
  bottom strip always shows (a plate per enemy: intent + health). Drag the
  stage down (or tap bare stage) to look up: the table, dice and all, slides
  down; drag up to look back. Layouts reworked (layout.gd).
- "allow the player to use multiple of these attacks in a turn ... 3 3s and
  2 2s ... two pairs, or 3 of a kind and 2 of a kind". Using a box spends
  the dice that make it (to the shelf, dimmed); keep using boxes with the
  rest; once you've used one, no more rolling. The cup (a red band on it)
  ends the turn; it ends by itself when nothing more can be made. Boxes
  whose pattern isn't there can't be used (no crossing out for nothing).

## The card everywhere, its dice shown (Martin)
- "the score card available wherever you are looking on the screen": it
  stays put when you look up (sideways the enemies stand to its right:
  layout stage_x; upright the sheet stays at the bottom).
- "the dice that will be used for the abilities shown on the card": once
  rolled, each row that fits shows the dice it would use, small, in their
  colours (instead of the pattern's name); a box picked (first tap) makes
  those dice hop up the tray, tinted gold.

- Targeting made plainer (Martin: "add in targeting enemies if that's not in
  already" - it was): a red pointer at the picked enemy's plate, and with a
  damage box picked on the card, everyone it would hit pulses red (plates
  and standees).

- Looking up from anywhere (Martin: "make everywhere but the play area able
  to scroll around"): a drag anywhere but the tray and shelf looks up or
  down; a tap there still taps (a box, an enemy, the cup). Mouse wheel too.

## Quick swap, enemies first, blows (Martin)
- "instead of a slow scroll ... a quick swap from up at the enemies to down at
  the board, add in an arrow button on the right side": the swap button (top
  right, always there in a fight) flips the view in 1/6 s; dragging to look
  is gone (taps outside the tray still tap; the mouse wheel swaps too).
- "starting a battle we should have the enemies be the initial focus": a
  fight opens looking at them.
- "some basic attack animation from enemies and from us too": your hits
  slash white strokes across the one hit (its card and plate); an attacking
  enemy lunges toward you (its plate hops), then red claw marks cross your
  health and the screen's edge flashes red.

- Martin: bigger d20 numbers (now a size up, all of them, 6 and 9 too);
  "keep the manual scrolling" (drag back, as well as the button); the arrow
  "nearer the middle of the right side" (sideways halfway down; upright
  beside the tray, which is a little narrower for it); "an end turn button
  so it's not just implied" (END TURN by the cup, ringed red once you've
  used a box; the cup only rolls now).

- Enemies as Magic-style cards (Martin: "like magic cards with a small
  portrait area ... them poking out the top or sides of the image area"):
  dark frame, name bar, a small picture box the figure leans out of, a line
  saying what it'll do (HITS 6 / BLOCKS 8 / GROWS 2), health in a box in the
  bottom corner (12/12). The plates show health as a number too.
- d20 numbers back to their size on the faces; once the dice stop, a number
  die (d4, d8, d20...) shows its number big on top (Martin: "make the number
  on the top appear larger when it's stopped").

- Rolling after using a box (Martin: "you could roll 6, a 2, a 2, 3 other
  numbers. You want to keep the 6. You use the 2 as a pair ... then you can
  roll the other 3"): spent dice and kept dice stay; the rest can be rolled
  while you have rolls. The turn ends by itself only when every die is used,
  or nothing more can be made and no rolls are left.
- Dice numbers hard to read: smoothing (mid tones) tried - it smears the
  d20's small side numbers; kept the sharp sampling. The top number is shown
  big once the dice stop.

- Martin: smoothed dice textures (he preferred them); the d20's big number
  painted over its whole top face (not a square). Enemy cards: the top bar
  says what it'll do next; the text box has its name (abbreviated if it
  doesn't fit: vowels dropped, SKLTN) and what it does - ATK 5 7, BLK 6,
  specials (GROWS +2); "..." when it doesn't all fit. Tap the picked enemy
  again (a red + in its corner) to open its card big: whole name, picture,
  every move in order (the next one marked), health, block. Any tap closes.

- Crisp look LOCKED IN (Martin): the 3D drawn at the screen's full
  resolution (stretch canvas_items, MSAA 4x); the 2D (HUD) still drawn at
  384x216 / 216x384 in its own viewport and blown up square by square. Every
  texture texel = one pixel of the 2D art (18 per world unit, dice too).
- PREVIEW (not pushed): looking up TILTS the view (camera pitches from
  straight down to 24 deg below level, looking along the table) instead of
  sliding. The enemies are physical cards standing in little wooden holders
  at the table's far end (back row on a step behind), against a dark wall;
  a card's face is painted at 2 texels per pixel - name, what it'll do and
  health at the usual size, its ATK/BLK lines at half. Tapping a card picks
  it / opens it as before. Rolling tilts the view back down to the tray; tapping
  the table while looking up looks down. The plates along the far edge show
  only while looking down. MY CALLS: the 24 deg tilt, card sizes, step height,
  the wall, holders' look, the half-size stat lines.

- THREE ACTS (Martin: "more floors and bosses and enemies that do more
  interesting things, buffs, heals"; "make assumptions"): THE ROAD, THE
  CRYPT, THE KEEP - each its own 7-floor map, two possible bosses (the run
  meets one; its name on the map), the wall behind the enemies tinted per
  act. An act's boss beaten: finds (equipment + a charm, like an elite),
  then the next act's map, healed to full. The third boss wins the run.
- New moves (data.gd ENEMIES): hits n xk, heal (the most hurt of them),
  rally (the others' attacks +n), shield (the others block n), summon (a new
  one in the first empty place; it waits a turn), poison (you lose n at your
  turn's start, 1 less each time), freeze (n dice stuck on 1 next turn, iced
  blue on the shelf), steal (a roll fewer next turn), seal (n boxes hatched
  red, unusable next turn), flee (runs off with gold). Passive thorns n (you
  take n when you hit it). Bosses RAGE at half health: new moves.
  Enemy blocks now all reset when their side's turn starts (so shields last
  through your turn).
- New enemies: drummer, thief, spider, bandit chief (elite), pack mother
  (boss); ghoul, priest, witch, bat, grave knight (elite, thorns),
  necromancer + bone king (bosses); crossbowman, battle mage, shieldbearer,
  chaplain, champion (elite, thorns), warlord + drake (bosses).
  MY CALLS: every number, every group, who's in which act, the rage moves,
  heal to full between acts, the act names and wall colours, the pictures.

- VIEW setting (menu, saved): LOOK UP (the tilt) or ALL IN VIEW (Martin:
  "dice even smaller ... showing the enemies more on screen and removing the
  looking up thing, make an option for that view"): no looking up; the
  enemies' cards drawn along the top of the screen (back row peeking out
  above the front), the tray shorter below; layout.gd's all_in_view layouts.
  Dice another ~15% smaller (Polyhedra.SIZE 0.72), both views. Tapping an
  enemy you can't pick (the back row behind a standing front) opens its card
  big. MY CALLS: the card sizes, how far the back row peeks, the tray size.

- Intent, Slay the Spire style (Martin: not "clipping in front of the art,
  like where the name used to be ... an attack symbol or defend symbol"): a
  dark tag sticking out of each card's top-right corner - a 7x7 sign (blade,
  shield, arrow up, cross, drop, snowflake, skull, X, coin) and the number;
  it bobs, and a blow's tag pulses red round its edge. Both views. The card's
  top bar is its name again (drawn over the picture), the text box just its
  ATK/BLK/specials; the picked one's red "+" sits by its health.
- ALL IN VIEW: tray shorter (landscape 60 px, upright 122), stage taller, the
  back row's name, picture and tag all above the front row's tags.

- ALL IN VIEW upright: the dice line up along the TRAY'S TOP (layout
  dice_top), rows packed close, so with the scorecard drawn up the first row
  still shows above it - the enemies, the dice and the card at once (Martin:
  "line up the dice ... in the upper part of the tray"). More rows: tuck the
  card to see them. Dev --sheet (the card drawn up).

- REWARDS REWORKED (Martin): classes - the FIGHTER holds one-handed weapons
  (right hand), shields (left), accessories (greatsword/bow kept for classes
  to come). The scorecard: attacks of a kind down the LEFT (pair, two pair,
  3, 4, 5 same, chance), defences in a row down the RIGHT (2, 3, 4, 5 in a
  row, full house = Second wind), special rows (exact numbers, set:1,3,5)
  along the bottom. Only weapons/shields you FIND touch Strike and Guard;
  the starting sword changes 3 and 4 same, the starting shield 3 and 4 in a
  row. 4 in a row is now a block (Hold fast), 5 in a row Last stand (block +
  heal). New gear: axe, spear, buckler, tower shield.
- OVERLAY CARDS (Data.OVERLAYS): laid over a SET row (never Strike/Guard),
  add / mult / target / also (a second effect: block, heal, hit); one per
  row, a new one replaces it; drawn as a tinted sticker with a folded corner.
  Special ones add rows along the bottom (Odd strike 1 3 5, Even guard 2 4 6,
  Ladder 1 2 3, Fangs 5 6).
- Rewards: a fight - three overlay cards; an elite - two charms and an
  overlay (30%: a weapon or shield instead); a boss - equipment, a die, a
  charm. Shops sell gear, overlays, charms, a die, mends, an upgrade.
- EVENT stops ("?" on the map): shrine, gambler, traveller, forge, cart,
  spring - a choice each (Data.EVENTS).
- The MAP any time: a map button in fights (and on the shop / rest / event
  sheets); BACK closes it. Draw on the map with a finger to plan (red
  pencil; ERASE clears; kept for the act).
  MY CALLS: every overlay and its numbers, the new gear, the events and
  their numbers, ELITE_WEAPON 0.3, the new right-column rows.

- LAID CARDS (Martin: "a full card that sits over the sections it's
  altering ... like a physical overlay"): each thing you hold is ONE card on
  the scorecard, reaching from the first row it changes to the last, with a
  window cut over any row between that it leaves alone; it sticks out past
  its rows (most on its outer side) with its name running sideways - up on
  the left, down on the right. Overlay cards: a small card over their row,
  on top, folded corner. Square, not tilted (tilting waits for real art).
  Two blows moved to the bottom of the matching numbers (above Chance).
- Upgrades (rest stop, shop) show the change: the line as it is now, struck
  through in pencil, then what it becomes, marked > in red.

- Rewards tried on first (Martin: "the scorecard should show and when you
  click them once it should show what it will change"): the finds lie where
  the enemies were (layout reward_area), the scorecard drawn up; a find
  tapped once is laid on the card to see (overlay card on its row, a weapon
  or shield as its card, an accessory's rows) - the rows it would change
  pulse red; tapped again it's taken.

- The same try-on in the SHOP and on the EQUIP screen: their sheets sit
  beside the scorecard (sideways) or above it, drawn up (upright); the thing
  picked (a weapon or shield, an overlay card, an upgrade, an accessory) is
  laid on the card, the rows it would change pulsing red. LEAVE / DONE in
  the sheet's heading.

- AUTO CARD setting (menu, saved, on by default): upright, rolling tucks the
  scorecard away; once the dice line up it slides back up.

- OPTIONS (Martin): the menu is NEW RUN / OPTIONS / updates; OPTIONS =
  ROTATION, AUTO CARD (and, in a run, QUIT TO MENU), BACK. A cogwheel opens
  it in a run: beside the map button in a fight, in the headings of the map,
  shop, rest, event and equip sheets. One view now: ALL IN VIEW (LOOK UP's
  code kept, not offered).
- Dice of every kind as finds (a boss's, the shop's): "die:N" from DIE_KINDS
  2 (a COIN: a thin copper six-sided disc, 1 / 2), 4, 6, 8, 10; found dice
  join the d6s (game.extra_dice). Dev --extra 2,8.
- Altering dice (Martin's idea, to brainstorm before building): faces
  swapped, +1 on a face, wild faces, weighted (physically loaded) dice, ...

- Martin: front-row hits off 3 of a kind ("way too easy to get"): the
  sword's 3 same is Slash (+6, one), Sweeping (front row) goes on 4 same, the
  axe's Chop (front row) on 4 same. TWO BLOWS: a hit for each pair, +3 on
  each (MY CALL); the first lands on the picked enemy, then the enemies
  pulse and a tag shows the second - tap one (the same or another). Overlay
  cards that would change nothing (as you are) aren't offered. Map / cog
  buttons hidden (and dead) while an enemy's card is open.

- TWO BLOWS (Martin's rule): the two pairs added, halved, +3 on each half -
  6 6 1 1: 14, 7 each, 10 and 10. After using it, tap an enemy for each
  blow (the same one twice: 20 on it); one enemy left: both land on it.
- TIPS (Martin asked for them): tap a scorecard row (before rolling; or the
  row picked after) - a note says in words what it does (needs, hits for /
  blocks / heals how much, sweeps the front row, pierces, two blows, also,
  always there); tap your health (health, block, poison, gold) or a charm;
  an enemy's big card says what its stranger moves mean (freeze, poison,
  thorns...). The next tap clears a note.

- FIXED AMOUNTS option (Martin: "4 1s is just as difficult as getting 4
  6s"): on, a pattern's dice each count as an average roll (3.5) whatever
  they show - Strike 7, two blows 10 + 10, Slash 16, Hew 35 - so each row's
  average stays what it was (the balance kept). Chance, the d20's rows and
  the number rows (1s..6s, low, high) still count the numbers. ON by
  default (Martin, for now); in OPTIONS. Dev --fixed. Two blows written on
  the card as each blow X2 (10X2).

- KEYWORDS (Martin: names for effects, not sentences): TARGET (the enemy
  you picked), CLEAVE (the whole front row; Martin: not SWEEP), PIERCE (the
  target and the one behind), SPLIT (two blows, tap a target for each), STAPLE
  (never crossed out; Martin: not ALWAYS), BLOCK, and the
  enemies' THORNS POISON FREEZE SEAL STEAL ROLL GROW RALLY SHIELD SUMMON RAGE
  FLEE - all listed in OPTIONS > KEYWORDS (Data.KEYWORDS). Effects as signs:
  an ORANGE SWORD (damage), BLUE SHIELD (block), RED HEART (heal); plus for a
  buff, minus for a debuff. Tips, reward slips, shop and equip lines: sign +
  number + keyword ("16 TARGET", "10X2 SPLIT", "+9 CLEAVE"; the Sweeping overlay card is Cleaving).

- AIMING BY HAND (Martin: "you tap on the attack and you tap on the enemy";
  nothing hits on its own): an attack's row tapped picks it (the enemies
  pulse); tapping an enemy then uses it on that one (CLEAVE: the front row,
  PIERCE: it and the one behind). Tapping the attack's row again lets it go.
  Two blows: both blows wait for a tap each - even with one enemy, even
  after the first kills one; tapping the enemy that used it lands the first.
  Block and heal rows: tapped twice, as before.

- UPGRADES: two levels for every weapon, shield and accessory (+ then ++),
  a mix of kinds to playtest (Data.PLUS, MY CALLS): numbers (Sword+,
  Shield+, Axe+, Buckler+, Tower+, Mace++, Talisman++, Herbs); ONE MORE ROW,
  the card growing over it (Sword++ Finish on 5 same, Shield++ Bulwark on 5
  in a row, Axe++ Hack on 3 same, Buckler++ Counter on 4 in a row, Tower++
  Brace wall filling its window); a NEW SPECIAL ROW, its own little card at
  the bottom (Dagger++ Backstab 1 1, Spear++ Lunge 6 6, Coin++ Fortune 1 6);
  a KEYWORD (Mace+: Smash CLEAVEs). Dev --up sword,sword.

- REBALANCE (Martin, playing with fixed amounts): Strike stays base. 3 SAME
  STUNs (who it hits skips its next turn; a star tag shows it). 4 SAME is a
  CLEAVE but weaker (Hammer x1 +4 = 18 each; the sword's Hew x1.5 = 21,
  Hew+ 24; the axe's Chop x1 +6 = 20; the mace's Smash x1.75 = 24, Mace+ adds
  STUN). 5 SAME TRAMPLEs (Ruin 50 on one; once it's dead what's left goes on to
  the next, and on). New keywords STUN, TRAMPLE. The Cleaving overlay card
  (4 same CLEAVE) is gone - 4 same cleaves anyway; Dazing (two pairs STUN)
  instead.

- SMALL NUMBERS option (Martin: fights too quick, block never needed;
  "Slay the Spire ... really small numbers"), ON by default: every number
  /3.5 (at least 1) - Strike 2, two blows 3X2, Hammer 5 CLEAVE, Ruin 14, a
  rat's bite 1, a knight's 3; your health 40 -> 12; enemies' health x2/3.5
  (a rat 7, the drake 91) so fights last about twice as long. Counts (freeze,
  steal, seal) and gold as they are. {n} in charm / event words shrink with
  it. Switching it mid-run rescales your health and the enemies'. Dev
  --small (with fixed amounts), --big. The tests no longer write the
  settings file.

## SYMBOL DICE - a mode (built 2026-12-04, ON by default, off in options)

- Dice: 2 ORANGE (swords, the weapon's), 2 BLUE (shields, the shield's), 1
  GREEN (6 heart, 5 sword, 4 shield, 1-3 blank), the talisman's d20. Faces:
  the number as a numeral, the symbols behind it darker (one big, two small,
  none - a dark ring). Orange / blue symbols, layout B: 1, 2 none; 3-5 one;
  6 two.
- TWO THROWS a turn (one reroll), keep any. Small numbers on.
- The card's rows are SLOTS, none crossed out, no refresh: BASIC (one die)
  first - tap the row then a die (or, rolls used up, just tap a die): its
  swords hit (tap who), its shields block, its heart heals; blank faces
  can't. Then the patterns: a pattern adds up its dice's symbols + the
  slot's bonus (pair 2, 2 in a row 1, two pairs 3, 3 same 3, 3 in a row 2,
  4 same 5, 4 in a row 4, full house 5, 5 in a row 6, 5 same 8) on ONE
  target. All orange (or with green / the d20): a hit; all blue: block;
  orange AND blue: a hit the first time in a fight, then block, and so on.
  Hearts heal 1 each.
- PICKING DICE (Martin): tap a row, then tap the dice it uses one by one
  (BASIC one, a pair two, ...); they hop up; once there are enough - block /
  heal / enchant happen at once, a hit waits for an enemy tap. Dice that
  don't make the pattern drop back. The row tapped again lets go. A die
  tapped with no row picked: kept / let go (as before), never used.
- Starting slots: BASIC, STRIKE (pair), GUARD (2 in a row), HEAVY BLOW (3
  same, STUN); the rest EMPTY - overlay cards fill them.
- The d20: a 19 / 20 - SMITE (hit 5 / 6) or PRAYER (heal 3 / 4), then it's
  spent for the fight (dimmed on the shelf). Low, it counts as a number.
- ENCHANTMENTS (placeholders): WHETSTONE (on 4 same: your hits +1), IRON
  SKIN (on 3 in a row: +1 block each turn) - overlay cards, symbol mode
  only; made once a fight, then on till it ends.
- Upgrades (placeholders): the dice themselves at rest stops / the shop -
  Weapon dice + their 2s get a sword, ++ a third orange die; Shield dice the
  same in blue; Chance die + its 3 a heart, ++ its 2 a sword. Found dice
  join orange, blue, orange... in turn. Weapons and shields do nothing in
  this mode yet (not offered); accessories as before.
- MY CALLS: the bonuses, the d20 numbers, the enchantments, the upgrades.

## Open
- Charm upgrades (Martin: "keep the idea in the pocket, but we're not doing
  it right now").
- Upgrading boxes and dice (better faces, loaded dice, d8s) - not built.
- More than one card refresh rule? Enemies with dice of their own?
- Map between fights (choose paths) vs a straight line.

## MARKED DICE (a mode; v0.33 - now the default; OPTIONS > DICE cycles MARKED / SYMBOLS / CLASSIC)
Martin (2026-12-07): "each of the dice having 2 attack, 2 defense, 1 special,
and 1 blank side on them, as well as the numbers ... the numbers are not
always the same ... 5 of these dice." Go on my recommendations:
- Five d6s, each its own colour and layout (MY CALLS, Data.MARKED_DICE):
  RED blank 1, swords 2 3, shields 4 5, star 6 (HEAL); BLUE shields 1 2,
  swords 3 4, star 5 (STUN), blank 6; GREEN star 1 (CLEAVE: the next one
  too), blank 2, shields 3 4, swords 5 6; YELLOW sword 1, star 2 (BOOST:
  hits again), blank 3, sword 4, shields 5 6; PURPLE shield 1, sword 2,
  shield 3, star 4 (GUARD: blocks twice), sword 5, blank 6. The d20 as ever.
- The classic scorecard: the numbers make each row's pattern; the marks on
  the dice a row uses say what it does - swords hit for their numbers,
  shields block for theirs (both if both), each star its die's special (its
  number), blanks nothing. Not-marked dice (the d20, extras) count the row's
  own way. Rows' keywords still apply (STUN on 3 same, the row's target).
  Numbers made small with SMALL NUMBERS like everything else.
- Rows show "hit+block" when both, a gold dot for a star; a row's tip lists
  the marks and each die's star.
- Next (agreed for later): rewards that repaint faces (a blank to a sword,
  move a star).
