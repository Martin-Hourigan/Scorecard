extends RefCounted
## All the numbers. ALL placeholders.
##
## A box on the scorecard: what the dice must show (need), what it does
## (effect: damage / block / heal) and how much: the dice that make the
## pattern, added up, times mult, plus add (a flat box has mult 0).
## An "always" box is never crossed out: it's there every turn.
## needs: pair, two_pair, three, four, five (all the same), full (three + a
## pair), run2 / run3 / small / large (2, 3, 4, 5 in a row), low (every 1-3,
## added), high (every 4 and up, added), any (every die, added), ones ..
## sixes (every die showing that number, added), twenty (the d20 shows 20),
## d20 (the d20's number). Every die counts toward a pattern, the d20 too.

## The scorecard: one row per pattern, in this order. A class says what each
## row does when nothing you hold changes it (only the fighter so far).
## target (damage): one (the one you pick), front (everyone in the front row
## - or the back row, once the front is down), pierce (the one you pick and
## the one behind it). Default one.
const ROWS := ["pair", "run2", "two_pair", "three", "run3", "four", "full", "small", "large", "five", "any"]
const STANDARD := {
	"pair": {"name": "Strike", "need": "pair", "effect": "damage", "mult": 1.0, "add": 0, "always": true},
	"run2": {"name": "Guard", "need": "run2", "effect": "block", "mult": 1.0, "add": 0, "always": true},
	"two_pair": {"name": "Two blows", "need": "two_pair", "effect": "damage", "mult": 1.0, "add": 0},
	"three": {"name": "Heavy blow", "need": "three", "effect": "damage", "mult": 1.0, "add": 4},
	"run3": {"name": "Brace", "need": "run3", "effect": "block", "mult": 1.0, "add": 2},
	"four": {"name": "Hammer", "need": "four", "effect": "damage", "mult": 2.0, "add": 0},
	"full": {"name": "Second wind", "need": "full", "effect": "heal", "mult": 0.0, "add": 10},
	"small": {"name": "Charge", "need": "small", "effect": "damage", "mult": 0.0, "add": 16, "target": "pierce"},
	"large": {"name": "Onslaught", "need": "large", "effect": "damage", "mult": 0.0, "add": 22, "target": "front"},
	"five": {"name": "Ruin", "need": "five", "effect": "damage", "mult": 0.0, "add": 50},
	"any": {"name": "Chance", "need": "any", "effect": "damage", "mult": 0.5, "add": 0},
}
const CLASSES := {"fighter": {"name": "Fighter", "rows": STANDARD}}
const TARGET_TEXT := {"front": "FRONT ROW", "pierce": "PIERCES"}

## Rows some special equipment adds to the card.
const EXTRA := {
	"smite": {"name": "Smite", "need": "twenty", "effect": "damage", "mult": 0.0, "add": 35},
	"prayer": {"name": "Prayer", "need": "d20", "effect": "heal", "mult": 0.5, "add": 0},
	"mend": {"name": "Mend", "need": "high", "effect": "heal", "mult": 0.5, "add": 0},
}

## What each pattern is called on the card.
const NEED_TEXT := {
	"pair": "PAIR", "two_pair": "TWO PAIRS", "three": "3 SAME", "four": "4 SAME", "five": "5 SAME",
	"full": "FULL HOUSE", "run2": "2 IN A ROW", "run3": "3 IN A ROW", "small": "4 IN A ROW", "large": "5 IN A ROW",
	"low": "1S 2S 3S", "high": "4S AND UP", "any": "ANYTHING",
	"ones": "ONES", "twos": "TWOS", "threes": "THREES", "fours": "FOURS", "fives": "FIVES", "sixes": "SIXES",
	"twenty": "D20 ON 20", "d20_top": "D20 ON 19+", "d20": "THE D20",
}

## Equipment. slot: hand (either hand), two (both hands), accessory.
## rows: pattern -> the box it becomes (replacing the standard one).
## adds: extra rows. dice: [from, to] - one of your dice with `from` sides
## becomes a `to` (in the item's colour). add_die: a die of that many sides,
## added (in the item's colour). rolls: extra rolls a turn.
## The right hand's changes win over the left's.
const GEAR := {
	"sword": {"name": "Sword", "slot": "hand", "color": Color(0.55, 0.65, 0.85), "rows": {
		"pair": {"enhance": {"add": 3}}, "three": {"name": "Cleave", "mult": 1.0, "add": 6, "target": "front"}}},
	"shield": {"name": "Shield", "slot": "hand", "color": Color(0.72, 0.52, 0.32), "rows": {
		"run2": {"name": "Block", "mult": 2.0, "add": 0}, "full": {"name": "Shield wall", "effect": "block", "mult": 0.0, "add": 24}}},
	"dagger": {"name": "Dagger", "slot": "hand", "color": Color(0.85, 0.35, 0.3), "dice": [6, 4], "rows": {
		"run3": {"name": "Flurry", "effect": "damage", "mult": 1.0, "add": 6}, "small": {"name": "Backstab", "add": 26}}},
	"mace": {"name": "Mace", "slot": "hand", "color": Color(0.6, 0.6, 0.62), "rows": {
		"two_pair": {"name": "Bash", "mult": 1.5, "add": 0}, "four": {"name": "Smash", "mult": 3.0, "add": 0}}},
	"greatsword": {"name": "Greatsword", "slot": "two", "color": Color(0.82, 0.82, 0.9), "rows": {
		"pair": {"enhance": {"add": 5}}, "two_pair": {"name": "Sweep", "mult": 1.0, "add": 2, "target": "front"},
		"three": {"name": "Cleave", "mult": 1.0, "add": 10}, "four": {"name": "Execute", "mult": 3.0, "add": 0}}},
	"bow": {"name": "Bow", "slot": "two", "color": Color(0.45, 0.7, 0.4), "dice": [6, 8], "rows": {
		"run3": {"name": "Aimed shot", "effect": "damage", "mult": 1.0, "add": 4, "target": "pierce"},
		"small": {"name": "Volley", "add": 20, "target": "front"}, "large": {"name": "Rain of arrows", "add": 30, "target": "front"}}},
	"talisman": {"name": "Talisman", "slot": "accessory", "color": Color(0.93, 0.72, 0.36), "add_die": 20, "adds": ["smite", "prayer"]},
	"coin": {"name": "Lucky coin", "slot": "accessory", "color": Color(0.9, 0.8, 0.4), "rolls": 1},
	"herbs": {"name": "Herb pouch", "slot": "accessory", "color": Color(0.5, 0.75, 0.45), "heal_high": 2,
		"lines": ["5S AND UP USED:", "HEAL 2 EACH"]},
}
## Upgrades: what changes on each item's + version (rows merge row by row;
## "dice": null drops the item's die change; "adds_plus": its added rows' changes).
const PLUS := {
	"sword": {"rows": {"pair": {"enhance": {"add": 5}}, "three": {"add": 10}}},
	"shield": {"rows": {"run2": {"mult": 3.0}, "full": {"add": 30}}},
	"dagger": {"dice": null},
	"mace": {"rows": {"two_pair": {"mult": 2.0}, "four": {"mult": 4.0}}},
	"greatsword": {"rows": {"full": {"name": "Whirlwind", "effect": "damage", "mult": 0.0, "add": 30}}},
	"bow": {"dice": [6, 10]},
	"talisman": {"adds_plus": {"smite": {"need": "d20_top"}}},
	"coin": {"rolls": 2},
	"herbs": {"heal_high": 3, "lines": ["5S AND UP USED:", "HEAL 3 EACH"]},
}
const UPGRADE_PRICE := 45  # in the shop

const SLOTS := ["left", "right", "accessory"]
const START_GEAR := {"left": "shield", "right": "sword", "accessory": "talisman"}
## Charms: little passive bonuses, as many as you find (Slay the Spire's
## relics). "Used" dice: the ones that make the pattern of the box you use.
## lines: what it says on a slip or in the shop.
const CHARMS := {
	"mending": {"name": "Mending charm", "lines": ["5S AND 6S USED:", "HEAL 1 EACH"], "color": Color(0.5, 0.78, 0.45)},
	"whetstone": {"name": "Whetstone", "lines": ["YOUR PAIR ROW:", "+2"], "color": Color(0.6, 0.62, 0.66)},
	"iron_ring": {"name": "Iron ring", "lines": ["1S USED:", "BLOCK 2 EACH"], "color": Color(0.5, 0.52, 0.6)},
	"gambler": {"name": "Gambler's token", "lines": ["A 6 ON YOUR", "FIRST THROW:", "+1 ROLL"], "color": Color(0.85, 0.3, 0.3)},
	"knot": {"name": "Lucky knot", "lines": ["START A FIGHT", "WITH 5 BLOCK"], "color": Color(0.85, 0.7, 0.35)},
	"snake_eyes": {"name": "Snake eyes", "lines": ["TWO 1S:", "+4 DAMAGE"], "color": Color(0.4, 0.65, 0.35)},
}
const CHARM_NUMBERS := {"mending": 1, "whetstone": 2, "iron_ring": 2, "knot": 5, "snake_eyes": 4}

## What can turn up after a fight: equipment (into your bag, if you haven't
## got it) or another die (a d6 for the rest of the run). After an elite,
## equipment only.
const FINDS := ["dagger", "mace", "greatsword", "bow", "coin", "herbs", "die",
	"mending", "whetstone", "iron_ring", "gambler", "knot", "snake_eyes"]

## The map: FLOORS rows of places, then the boss. PATHS paths climb from the
## bottom, each a lane over (or not) each floor; where they meet they join.
const MAP := {"floors": 7, "lanes": 4, "paths": 4}
## What a place can be, by weight, from floor `from` up. The first floor is
## all fights; the last before the boss all rests.
const PLACES := {
	"fight": {"weight": 50, "from": 0},
	"elite": {"weight": 14, "from": 2},
	"shop": {"weight": 16, "from": 1},
	"rest": {"weight": 16, "from": 2},
}
## Who you meet: groups, each enemy in a place - 0 1 2 the front row (left to
## right), 3 4 5 the back row behind them. Fights by floor (the first list
## for floors 1-3, then 4-7), elites, the boss.
const FIGHTS := [
	[[["rat", 0], ["rat", 2]], [["wolf", 1]], [["bandit", 0], ["rat", 2]], [["rat", 0], ["rat", 1], ["rat", 2]]],
	[[["bandit", 0], ["bandit", 2], ["archer", 4]], [["skeleton", 0], ["skeleton", 2]],
		[["wolf", 0], ["wolf", 1], ["wolf", 2]], [["skeleton", 1], ["archer", 3], ["archer", 5]]],
]
const ELITES := [[["knight", 1], ["archer", 3], ["archer", 5]]]
const BOSS := [["ogre", 1], ["skeleton", 3], ["skeleton", 5]]

## Gold for a fight won (a fight / an elite, plus up to `spread` more).
const GOLD := {"fight": 12, "elite": 28, "spread": 6}
## The shop: three pieces of equipment you haven't got, two charms, a die
## and a mend.
const PRICES := {"item": 40, "charm": 35, "die": 30, "mend": 15}
const MEND := 12  # health the shop's mend gives
const REST := 0.35  # a rest stop heals this much of your health

const PLAYER := {"hp": 40, "d6": 5, "rolls": 3}

## Enemies: what they do, in turn, over and over (shown before they do it).
## attack n, block n (until their next turn), grow n (their attacks +n).
const ENEMIES := {
	"rat": {"name": "Rat", "hp": 12, "moves": [["attack", 3], ["attack", 4]]},
	"bandit": {"name": "Bandit", "hp": 22, "moves": [["attack", 5], ["block", 6], ["attack", 7]]},
	"wolf": {"name": "Wolf", "hp": 18, "moves": [["attack", 4], ["attack", 4], ["grow", 2]]},
	"archer": {"name": "Archer", "hp": 14, "moves": [["attack", 4], ["attack", 6]]},
	"knight": {"name": "Knight", "hp": 44, "moves": [["block", 10], ["attack", 12], ["attack", 8]]},
	"skeleton": {"name": "Skeleton", "hp": 24, "moves": [["attack", 6], ["block", 8], ["attack", 6]]},
	"ogre": {"name": "Ogre", "hp": 90, "moves": [["attack", 10], ["grow", 3], ["attack", 15], ["block", 12]]},
}
