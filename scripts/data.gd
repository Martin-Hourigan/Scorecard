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

## The scorecard: one row per pattern. Two columns: down the LEFT the
## attacks, the patterns of a kind; down the RIGHT the defences, the patterns
## in a row; special rows (exact numbers - set:1,3,5) along the bottom.
## A class says what each row does when nothing you hold changes it (only the
## fighter so far).
## target (damage): one (the one you pick), front (everyone in the front row
## - or the back row, once the front is down), pierce (the one you pick and
## the one behind it). Default one.
## split: two blows - the dice added, halved, add on each; the second can go
## to the same one or another. stun: who it hits skips its next turn. spill:
## what's left over once the one hit is dead goes on to the next, and on.
## also: a second thing the box does as well - {"block": n} / {"heal": n} /
## {"damage": n} (to the one you pick).
const LEFT := ["pair", "three", "four", "five", "two_pair", "any"]
const RIGHT := ["run2", "run3", "small", "large", "full"]
const ROWS := LEFT + RIGHT
const STANDARD := {
	"pair": {"name": "Strike", "need": "pair", "effect": "damage", "mult": 1.0, "add": 0, "always": true},
	"two_pair": {"name": "Two blows", "need": "two_pair", "effect": "damage", "mult": 1.0, "add": 3, "split": true},
	"three": {"name": "Heavy blow", "need": "three", "effect": "damage", "mult": 1.0, "add": 4, "stun": true},
	"four": {"name": "Hammer", "need": "four", "effect": "damage", "mult": 1.0, "add": 4, "target": "front"},
	"five": {"name": "Ruin", "need": "five", "effect": "damage", "mult": 0.0, "add": 50, "spill": true},
	"any": {"name": "Chance", "need": "any", "effect": "damage", "mult": 0.5, "add": 0},
	"run2": {"name": "Guard", "need": "run2", "effect": "block", "mult": 1.0, "add": 0, "always": true},
	"run3": {"name": "Brace", "need": "run3", "effect": "block", "mult": 1.0, "add": 2},
	"small": {"name": "Hold fast", "need": "small", "effect": "block", "mult": 0.0, "add": 16},
	"large": {"name": "Last stand", "need": "large", "effect": "block", "mult": 0.0, "add": 22, "also": {"heal": 6}},
	"full": {"name": "Second wind", "need": "full", "effect": "heal", "mult": 0.0, "add": 10},
}
## A class: its rows, and what it can hold - the fighter one-handed weapons
## (right hand), shields (left), and accessories.
const CLASSES := {"fighter": {"name": "Fighter", "rows": STANDARD, "holds": ["weapon", "shield", "accessory"]}}
const TARGET_TEXT := {"front": "CLEAVE", "pierce": "PIERCE"}
## The names for what things do, and what each means (OPTIONS > KEYWORDS).
const KEYWORDS := [
	["TARGET", "THE ENEMY YOU PICKED"],
	["CLEAVE", "HITS THE WHOLE FRONT ROW"],
	["PIERCE", "HITS THE TARGET AND THE ONE BEHIND"],
	["SPLIT", "TWO BLOWS: TAP A TARGET FOR EACH"],
	["STUN", "WHO IT HITS SKIPS ITS NEXT TURN"],
	["ENCHANT", "ONCE A FIGHT: THEN ON TILL IT ENDS"],
	["TRAMPLE", "WHAT'S LEFT OVER HITS THE NEXT ONE"],
	["STAPLE", "NEVER CROSSED OUT"],
	["BLOCK", "SOAKS UP HITS TILL YOUR NEXT TURN"],
	["THORNS", "HIT IT AND YOU TAKE DAMAGE TOO"],
	["POISON", "LOSE IT EACH TURN THEN 1 LESS"],
	["FREEZE", "DICE STUCK ON 1 NEXT TURN"],
	["SEAL", "BOXES SHUT NEXT TURN"],
	["STEAL ROLL", "ONE ROLL LESS NEXT TURN"],
	["GROW", "ITS HITS GET STRONGER"],
	["RALLY", "THE OTHERS HIT HARDER"],
	["SHIELD", "THE OTHERS BLOCK"],
	["SUMMON", "ONE MORE JOINS THE FIGHT"],
	["RAGE", "AT HALF HEALTH: NEW MOVES"],
	["FLEE", "RUNS OFF WITH YOUR GOLD"],
]

## Rows some special equipment adds to the card.
const EXTRA := {
	"smite": {"name": "Smite", "need": "twenty", "effect": "damage", "mult": 0.0, "add": 35},
	"prayer": {"name": "Prayer", "need": "d20", "effect": "heal", "mult": 0.5, "add": 0},
	"mend": {"name": "Mend", "need": "high", "effect": "heal", "mult": 0.5, "add": 0},
	# special rows upgrades add
	"backstab": {"name": "Backstab", "need": "set:1,1", "effect": "damage", "mult": 0.0, "add": 20, "target": "pierce"},
	"lunge": {"name": "Lunge", "need": "set:6,6", "effect": "damage", "mult": 0.0, "add": 24, "target": "pierce"},
	"fortune": {"name": "Fortune", "need": "set:1,6", "effect": "heal", "mult": 0.0, "add": 8},
}

## What each pattern is called on the card.
## What a pattern is called on the card ("set:1,3,5" reads 1 3 5).
static func need_text(need: String) -> String:
	if need.begins_with("set:"):
		return " ".join(need.substr(4).split(","))
	return NEED_TEXT.get(need, need.to_upper())


const NEED_TEXT := {
	"one": "ONE DIE",
	"pair": "PAIR", "two_pair": "TWO PAIRS", "three": "3 SAME", "four": "4 SAME", "five": "5 SAME",
	"full": "FULL HOUSE", "run2": "2 IN A ROW", "run3": "3 IN A ROW", "small": "4 IN A ROW", "large": "5 IN A ROW",
	"low": "1S 2S 3S", "high": "4S AND UP", "any": "ANYTHING",
	"ones": "ONES", "twos": "TWOS", "threes": "THREES", "fours": "FOURS", "fives": "FIVES", "sixes": "SIXES",
	"twenty": "D20 ON 20", "d20_top": "D20 ON 19+", "d20": "THE D20",
}

## Equipment. slot: weapon (the right hand), shield (the left), accessory;
## hand (either hand) and two (both) for classes to come.
## rows: pattern -> the box it becomes (replacing the standard one), or
## "enhance" (add / mult on top of it). Only weapons and shields you FIND
## touch Strike (pair) and Guard (2 in a row); the sword and shield you start
## with change 3 and 4 of a kind, and 3 and 4 in a row.
## adds: special rows. dice: [from, to] - one of your dice with `from` sides
## becomes a `to` (in the item's colour). add_die: a die of that many sides,
## added (in the item's colour). rolls: extra rolls a turn.
const GEAR := {
	"sword": {"name": "Sword", "slot": "weapon", "color": Color(0.55, 0.65, 0.85), "rows": {
		"three": {"name": "Slash", "mult": 1.0, "add": 6}, "four": {"name": "Hew", "mult": 1.5, "add": 0}}},
	"shield": {"name": "Shield", "slot": "shield", "color": Color(0.72, 0.52, 0.32), "rows": {
		"run3": {"name": "Shield up", "mult": 1.5, "add": 2}, "small": {"name": "Shield wall", "mult": 0.0, "add": 24}}},
	"mace": {"name": "Mace", "slot": "weapon", "color": Color(0.6, 0.6, 0.62), "rows": {
		"pair": {"enhance": {"add": 2}}, "four": {"name": "Smash", "mult": 1.75, "add": 0}}},
	"dagger": {"name": "Dagger", "slot": "weapon", "color": Color(0.85, 0.35, 0.3), "dice": [6, 4], "rows": {
		"pair": {"enhance": {"mult": 0.5}}, "two_pair": {"name": "Flurry", "mult": 1.0, "add": 6, "target": "pierce"}}},
	"axe": {"name": "Axe", "slot": "weapon", "color": Color(0.7, 0.45, 0.25), "rows": {
		"four": {"name": "Chop", "mult": 1.0, "add": 6}, "five": {"name": "Execute", "mult": 0.0, "add": 70}}},
	"spear": {"name": "Spear", "slot": "weapon", "color": Color(0.5, 0.6, 0.45), "rows": {
		"pair": {"name": "Thrust", "target": "pierce"}, "three": {"name": "Skewer", "mult": 1.0, "add": 6, "target": "pierce"}}},
	"buckler": {"name": "Buckler", "slot": "shield", "color": Color(0.62, 0.62, 0.66), "rows": {
		"run2": {"enhance": {"add": 2}}, "run3": {"name": "Riposte", "mult": 1.0, "add": 0, "also": {"damage": 6}}}},
	"tower": {"name": "Tower shield", "slot": "shield", "color": Color(0.5, 0.42, 0.36), "rows": {
		"run2": {"name": "Wall", "mult": 2.0, "add": 0}, "large": {"name": "Fortress", "mult": 0.0, "add": 40}}},
	"greatsword": {"name": "Greatsword", "slot": "two", "color": Color(0.82, 0.82, 0.9), "rows": {
		"pair": {"enhance": {"add": 5}}, "two_pair": {"name": "Sweep", "mult": 1.0, "add": 2, "target": "front"},
		"three": {"name": "Cleave", "mult": 1.0, "add": 10}, "four": {"name": "Execute", "mult": 3.0, "add": 0}}},
	"bow": {"name": "Bow", "slot": "two", "color": Color(0.45, 0.7, 0.4), "dice": [6, 8], "rows": {
		"run3": {"name": "Aimed shot", "effect": "damage", "mult": 1.0, "add": 4, "target": "pierce"},
		"small": {"name": "Volley", "effect": "damage", "add": 20, "target": "front"}}},
	"talisman": {"name": "Talisman", "slot": "accessory", "color": Color(0.93, 0.72, 0.36), "add_die": 20, "adds": ["smite", "prayer"]},
	"coin": {"name": "Lucky coin", "slot": "accessory", "color": Color(0.9, 0.8, 0.4), "rolls": 1},
	# symbol dice: the dice themselves, upgraded at rest stops and in the shop
	"orange_dice": {"name": "Weapon dice", "slot": "dice", "color": Color(0.92, 0.55, 0.2), "lines": ["2 ORANGE DICE: SWORDS"]},
	"blue_dice": {"name": "Shield dice", "slot": "dice", "color": Color(0.35, 0.55, 0.85), "lines": ["2 BLUE DICE: SHIELDS"]},
	"green_die": {"name": "Chance die", "slot": "dice", "color": Color(0.45, 0.75, 0.4), "lines": ["A GREEN DIE: A HEART", "A SWORD A SHIELD"]},
	"herbs": {"name": "Herb pouch", "slot": "accessory", "color": Color(0.5, 0.75, 0.45), "heal_high": 2,
		"lines": ["5S AND UP USED:", "HEAL {2} EACH"]},
}
## Upgrades: two levels for each item (+ then ++), each on top of the last.
## Kinds, mixed to try: bigger numbers; ONE MORE ROW (its card grows to cover
## it); a NEW SPECIAL ROW ("adds", from EXTRA); a KEYWORD (target: front -
## CLEAVE, pierce - PIERCE). rows merge row by row; "dice": null drops the
## item's die change; "adds_plus": its added rows' changes.
const PLUS := {
	"sword": [
		{"rows": {"three": {"add": 10}, "four": {"mult": 1.75}}},  # numbers
		{"rows": {"five": {"name": "Finish", "mult": 0.0, "add": 70}}}],  # one more row: 5 same
	"shield": [
		{"rows": {"run3": {"mult": 2.0}, "small": {"add": 30}}},  # numbers
		{"rows": {"large": {"name": "Bulwark", "mult": 0.0, "add": 45}}}],  # one more row: 5 in a row
	"mace": [
		{"rows": {"four": {"stun": true}}},  # a keyword: Smash STUNs
		{"rows": {"pair": {"enhance": {"add": 4}}, "four": {"mult": 2.0}}}],  # numbers
	"dagger": [
		{"dice": null},  # its d4 a d6 again
		{"adds": ["backstab"]}],  # a new row: 1 1
	"axe": [
		{"rows": {"four": {"add": 10}, "five": {"add": 90}}},  # numbers
		{"rows": {"three": {"name": "Hack", "mult": 1.0, "add": 8}}}],  # one more row: 3 same
	"spear": [
		{"rows": {"three": {"add": 10}}},  # numbers
		{"adds": ["lunge"]}],  # a new row: 6 6
	"buckler": [
		{"rows": {"run2": {"enhance": {"add": 4}}, "run3": {"also": {"damage": 10}}}},  # numbers
		{"rows": {"small": {"name": "Counter", "mult": 0.0, "add": 16, "also": {"damage": 8}}}}],  # one more row
	"tower": [
		{"rows": {"run2": {"mult": 2.5}, "large": {"add": 55}}},  # numbers
		{"rows": {"run3": {"name": "Brace wall", "mult": 1.5, "add": 4}}}],  # one more row: fills its window
	"greatsword": [
		{"rows": {"full": {"name": "Whirlwind", "effect": "damage", "mult": 0.0, "add": 30}}}],
	"bow": [{"dice": [6, 10]}],
	"talisman": [
		{"adds_plus": {"smite": {"need": "d20_top"}}},  # Smite on 19 too
		{"adds_plus": {"smite": {"need": "d20_top", "add": 45}, "prayer": {"mult": 1.0}}}],  # numbers
	"coin": [
		{"rolls": 2},
		{"adds": ["fortune"]}],  # a new row: 1 6
	"orange_dice": [
		{"faces": {"2": 1}, "lines": ["2 ORANGE DICE: SWORDS", "THEIR 2S: A SWORD"]},
		{"faces": {"2": 1}, "more": 1, "lines": ["3 ORANGE DICE: SWORDS", "THEIR 2S: A SWORD"]}],
	"blue_dice": [
		{"faces": {"2": 1}, "lines": ["2 BLUE DICE: SHIELDS", "THEIR 2S: A SHIELD"]},
		{"faces": {"2": 1}, "more": 1, "lines": ["3 BLUE DICE: SHIELDS", "THEIR 2S: A SHIELD"]}],
	"green_die": [
		{"wild": {"3": "heart"}, "lines": ["A GREEN DIE: 2 HEARTS", "A SWORD A SHIELD"]},
		{"wild": {"3": "heart", "2": "sword"}, "lines": ["A GREEN DIE: 2 HEARTS", "2 SWORDS A SHIELD"]}],
	"herbs": [
		{"heal_high": 3, "lines": ["5S AND UP USED:", "HEAL {3} EACH"]},
		{"heal_high": 4, "lines": ["5S AND UP USED:", "HEAL {4} EACH"]}],
}
const UPGRADE_PRICE := 45  # in the shop

const SLOTS := ["left", "right", "accessory"]
const START_GEAR := {"left": "shield", "right": "sword", "accessory": "talisman"}
## Charms: little passive bonuses, as many as you find (Slay the Spire's
## relics). "Used" dice: the ones that make the pattern of the box you use.
## lines: what it says on a slip or in the shop.
const CHARMS := {
	"mending": {"name": "Mending charm", "lines": ["5S AND 6S USED:", "HEAL {1} EACH"], "color": Color(0.5, 0.78, 0.45)},
	"whetstone": {"name": "Whetstone", "lines": ["YOUR PAIR ROW:", "+{2}"], "color": Color(0.6, 0.62, 0.66)},
	"iron_ring": {"name": "Iron ring", "lines": ["1S USED:", "BLOCK {2} EACH"], "color": Color(0.5, 0.52, 0.6)},
	"gambler": {"name": "Gambler's token", "lines": ["A 6 ON YOUR", "FIRST THROW:", "+1 ROLL"], "color": Color(0.85, 0.3, 0.3)},
	"knot": {"name": "Lucky knot", "lines": ["START A FIGHT", "WITH {5} BLOCK"], "color": Color(0.85, 0.7, 0.35)},
	"snake_eyes": {"name": "Snake eyes", "lines": ["TWO 1S:", "+{4} DAMAGE"], "color": Color(0.4, 0.65, 0.35)},
}
const CHARM_NUMBERS := {"mending": 1, "whetstone": 2, "iron_ring": 2, "knot": 5, "snake_eyes": 4}

## What turns up after a fight: a normal fight offers three OVERLAY cards;
## an elite mostly charms (two of them and an overlay - and now and then a
## weapon or shield instead of the overlay: ELITE_WEAPON); a boss the rare
## things: a piece of equipment, another die, a charm. The shop sells it all.
const ELITE_WEAPON := 0.3
## The dice that can turn up (a boss's find, the shop): 2 is a coin.
const DIE_KINDS := [2, 4, 6, 8, 10]

## Overlay cards: laid over a set row of the scorecard (never Strike or
## Guard - only weapons and shields touch those), changing it: add / mult on
## top, target, also. A row holds one; a new one replaces it. Those with
## "adds" are special rows instead, added along the bottom of the card.
const OVERLAYS := {
	# the attacks, on the left
	"whetted": {"name": "Whetted", "row": "two_pair", "add": 5, "color": Color(0.55, 0.65, 0.85)},
	"leeching": {"name": "Leeching", "row": "two_pair", "also": {"heal": 3}, "color": Color(0.5, 0.75, 0.45)},
	"weighted": {"name": "Weighted", "row": "three", "add": 6, "color": Color(0.6, 0.6, 0.62)},
	"dazing": {"name": "Dazing", "row": "two_pair", "stun": true, "color": Color(0.82, 0.6, 0.3)},
	# enchantments (symbol dice only): made once, on for the rest of the fight
	"ench_whet": {"name": "Whetstone", "row": "four", "enchant": "whet", "symbol": true, "color": Color(0.6, 0.62, 0.66)},
	"ench_iron": {"name": "Iron skin", "row": "run3", "enchant": "iron", "symbol": true, "color": Color(0.5, 0.52, 0.6)},
	"crushing": {"name": "Crushing", "row": "four", "mult": 1.0, "color": Color(0.7, 0.4, 0.35)},
	"guarded": {"name": "Guarded", "row": "four", "also": {"block": 8}, "color": Color(0.45, 0.55, 0.75)},
	"final": {"name": "Final", "row": "five", "add": 25, "color": Color(0.8, 0.3, 0.3)},
	"lucky": {"name": "Lucky", "row": "any", "mult": 0.5, "color": Color(0.9, 0.8, 0.4)},
	# the defences, on the right
	"braced": {"name": "Braced", "row": "run3", "add": 4, "color": Color(0.72, 0.52, 0.32)},
	"spiked": {"name": "Spiked", "row": "run3", "also": {"damage": 4}, "color": Color(0.7, 0.4, 0.35)},
	"stout": {"name": "Stout", "row": "small", "add": 8, "color": Color(0.72, 0.52, 0.32)},
	"rallying": {"name": "Rallying", "row": "small", "also": {"heal": 4}, "color": Color(0.5, 0.75, 0.45)},
	"iron": {"name": "Iron", "row": "large", "add": 12, "color": Color(0.5, 0.52, 0.6)},
	"deep_breath": {"name": "Deep breath", "row": "full", "add": 6, "color": Color(0.5, 0.75, 0.45)},
	"armoured": {"name": "Armoured", "row": "full", "also": {"block": 8}, "color": Color(0.45, 0.55, 0.75)},
	# special rows, along the bottom: exact numbers
	"odd_strike": {"name": "Odd strike", "adds": {"name": "Odd strike", "need": "set:1,3,5", "effect": "damage", "mult": 0.0, "add": 18, "target": "front"}, "color": Color(0.8, 0.45, 0.6)},
	"even_guard": {"name": "Even guard", "adds": {"name": "Even guard", "need": "set:2,4,6", "effect": "block", "mult": 0.0, "add": 20}, "color": Color(0.45, 0.6, 0.8)},
	"ladder": {"name": "Ladder", "adds": {"name": "Ladder", "need": "set:1,2,3", "effect": "heal", "mult": 0.0, "add": 8, "also": {"block": 6}}, "color": Color(0.5, 0.75, 0.45)},
	"fangs": {"name": "Fangs", "adds": {"name": "Fangs", "need": "set:5,6", "effect": "damage", "mult": 0.0, "add": 14, "target": "pierce"}, "color": Color(0.85, 0.35, 0.3)},
}

## Events: a stop on the map with a choice. Each choice: its words and what
## it does, in order - gold n, hp n, max_hp n, charm (a new one), upgrade
## (something you hold made +), overlay (pick one of three), fight (one of
## this act's), chance p [if so] [if not]. need_gold: you can't pick it
## without that much.
const EVENTS := {
	"shrine": {"title": "A WAYSIDE SHRINE", "choices": [
		{"text": "PRAY: HEAL {12}", "do": [["hp", 12]]},
		{"text": "LEAVE 25 GOLD: A CHARM", "need_gold": 25, "do": [["gold", -25], ["charm"]]},
		{"text": "WALK ON", "do": []}]},
	"gambler": {"title": "A DICE GAMBLER", "choices": [
		{"text": "BET 20 GOLD: WIN 45?", "need_gold": 20, "do": [["gold", -20], ["chance", 0.5, [["gold", 45]], []]]},
		{"text": "WALK ON", "do": []}]},
	"traveller": {"title": "A WOUNDED TRAVELLER", "choices": [
		{"text": "HELP: -{6} HEALTH +A CARD", "do": [["hp", -6], ["overlay"]]},
		{"text": "ROB: +30 GOLD", "do": [["gold", 30]]},
		{"text": "WALK ON", "do": []}]},
	"forge": {"title": "AN EMPTY FORGE", "choices": [
		{"text": "TEMPER: UPGRADE ONE", "do": [["hp", -5], ["upgrade"]]},
		{"text": "WALK ON", "do": []}]},
	"cart": {"title": "AN OVERTURNED CART", "choices": [
		{"text": "SEARCH IT", "do": [["chance", 0.6, [["gold", 35]], [["fight"]]]]},
		{"text": "WALK ON", "do": []}]},
	"spring": {"title": "A COLD SPRING", "choices": [
		{"text": "DRINK: +{5} MOST HEALTH", "do": [["max_hp", 5]]},
		{"text": "WALK ON", "do": []}]},
}

## SYMBOL DICE (a mode). Dice: 2 orange (the weapon's: swords), 2 blue (the
## shield's: shields), 1 green (a chance die), and the talisman's d20. Faces
## show a number 1-6 and symbols: SYM_FACES on orange and blue (layout B), the
## green WILD_FACES. Two throws a turn (one reroll). The scorecard's rows are
## slots, none crossed out: one die (BASIC - its own symbols), then the
## patterns - a pattern adds up its dice's symbols plus the slot's bonus; all
## orange (or orange and green): a hit; all blue: block; orange AND blue:
## a hit the first time in a fight, block the next, and so on. Hearts heal 1.
## A d20 on 19 or 20: a big hit or a big heal (you pick), then it's spent for
## the fight. Enchantments: once a fight, then they stay on.
## MARKED DICE (a mode): five dice, every face a number AND a mark - two
## swords, two shields, a star, a blank - each die with its own layout (which
## numbers carry which mark). The numbers make the rows' patterns as ever; the
## marks on the dice a row uses say what it does: swords hit for their
## numbers, shields block for theirs, a star does its die's special, a blank
## nothing.
const MARKED_DICE := [
	{"name": "RED", "color": Color(0.82, 0.3, 0.26), "marks": ["blank", "sword", "sword", "shield", "shield", "star"], "star": "heal"},
	{"name": "BLUE", "color": Color(0.32, 0.5, 0.85), "marks": ["shield", "shield", "sword", "sword", "star", "blank"], "star": "stun"},
	{"name": "GREEN", "color": Color(0.38, 0.68, 0.36), "marks": ["star", "blank", "shield", "shield", "sword", "sword"], "star": "cleave"},
	{"name": "YELLOW", "color": Color(0.9, 0.78, 0.3), "marks": ["sword", "star", "blank", "sword", "shield", "shield"], "star": "boost"},
	{"name": "PURPLE", "color": Color(0.6, 0.4, 0.75), "marks": ["shield", "sword", "shield", "star", "sword", "blank"], "star": "guard"},
]
## What a die's star does (its number, made small like the rest).
const STARS := {
	"heal": "HEALS YOU ITS NUMBER",
	"stun": "STUNS THE ONE YOU HIT",
	"cleave": "HITS THE NEXT ONE TOO, FOR ITS NUMBER",
	"boost": "HITS AGAIN FOR ITS NUMBER",
	"guard": "BLOCKS TWICE ITS NUMBER",
}
const DICE_MODES := ["marked", "symbols", "classic"]

const SYM_COLORS := {"atk": Color(0.92, 0.55, 0.2), "def": Color(0.35, 0.55, 0.85), "wild": Color(0.45, 0.75, 0.4)}
const SYM_FACES := [0, 0, 1, 1, 1, 2]
const WILD_FACES := ["", "", "", "shield", "sword", "heart"]
const SYM_ROLLS := 2
const SYM_ROWS := ["one", "pair", "run2", "two_pair", "three", "run3", "four", "small", "full", "large", "five"]
const SYM_LEFT := ["one", "pair", "two_pair", "three", "four", "five"]
const SYM_BONUS := {"one": 0, "pair": 2, "run2": 1, "two_pair": 3, "three": 3, "run3": 2, "four": 5, "small": 4, "full": 5, "large": 6, "five": 8}
const SYM_START := {"one": {"name": "Basic"}, "pair": {"name": "Strike"}, "run2": {"name": "Guard"}, "three": {"name": "Heavy blow", "stun": true}}
const SYM_D20 := {19: [5, 3], 20: [6, 4]}  # a d20 on 19 / 20: [hit, heal]
## Enchantments: once made, on for the rest of the fight.
const ENCHANTS := {
	"whet": {"name": "Whetstone", "lines": ["YOUR HITS +1"]},
	"iron": {"name": "Iron skin", "lines": ["+1 BLOCK EACH TURN"]},
}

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
	"event": {"weight": 18, "from": 1},
}
## Who you meet: groups, each enemy in a place - 0 1 2 the front row (left to
## right), 3 4 5 the back row behind them. Three acts, each its own map (MAP
## floors, then a boss): fights by floor (the first list for floors 1-3, then
## 4-7), elites, and two bosses - a run meets one of them (the map shows
## which). Beating an act's boss heals you and leads to the next act.
## wall: the colour of the wall behind the enemies.
const ACTS := [
	{"name": "THE ROAD", "wall": Color(0.5, 0.42, 0.36),
		"fights": [
			[[["rat", 0], ["rat", 2]], [["wolf", 1]], [["bandit", 0], ["rat", 2]], [["rat", 0], ["rat", 1], ["rat", 2]],
				[["spider", 0], ["rat", 2]], [["thief", 1]]],
			[[["bandit", 0], ["bandit", 2], ["archer", 4]], [["wolf", 0], ["wolf", 1], ["wolf", 2]],
				[["thief", 0], ["bandit", 2]], [["spider", 0], ["spider", 2], ["drummer", 4]],
				[["bandit", 1], ["archer", 3], ["drummer", 5]]]],
		"elites": [[["chief", 1], ["archer", 3], ["archer", 5]], [["thief", 0], ["bandit", 1], ["thief", 2], ["drummer", 4]]],
		"bosses": [[["ogre", 1], ["drummer", 4]], [["alpha", 1], ["wolf", 0]]]},
	{"name": "THE CRYPT", "wall": Color(0.36, 0.42, 0.55),
		"fights": [
			[[["skeleton", 0], ["skeleton", 2]], [["ghoul", 1]], [["bat", 0], ["bat", 1], ["bat", 2]],
				[["skeleton", 1], ["priest", 4]]],
			[[["skeleton", 0], ["skeleton", 2], ["witch", 4]], [["ghoul", 0], ["ghoul", 2], ["priest", 4]],
				[["bat", 0], ["bat", 2], ["witch", 3], ["priest", 5]], [["skeleton", 1], ["priest", 3], ["witch", 5]]]],
		"elites": [[["grave_knight", 1], ["bat", 0], ["bat", 2]], [["grave_knight", 1], ["priest", 4]]],
		"bosses": [[["necromancer", 1], ["skeleton", 3], ["skeleton", 5]], [["bone_king", 1], ["skeleton", 0], ["skeleton", 2]]]},
	{"name": "THE KEEP", "wall": Color(0.62, 0.3, 0.24),
		"fights": [
			[[["knight", 1]], [["knight", 1], ["crossbow", 4]], [["shieldbearer", 1], ["crossbow", 3], ["crossbow", 5]],
				[["knight", 0], ["mage", 4]]],
			[[["knight", 0], ["knight", 2], ["mage", 4]], [["shieldbearer", 0], ["knight", 2], ["chaplain", 4]],
				[["knight", 1], ["crossbow", 3], ["mage", 5]], [["shieldbearer", 1], ["chaplain", 3], ["crossbow", 5]]]],
		"elites": [[["champion", 1], ["chaplain", 4]], [["knight", 0], ["champion", 1], ["knight", 2]]],
		"bosses": [[["warlord", 1], ["shieldbearer", 0], ["shieldbearer", 2]], [["drake", 1]]]},
]

## Gold for a fight won (a fight / an elite, plus up to `spread` more).
const GOLD := {"fight": 12, "elite": 28, "spread": 6}
## The shop: three pieces of equipment you haven't got, two charms, a die
## and a mend.
const PRICES := {"item": 40, "charm": 35, "die": 30, "mend": 15, "overlay": 25}
const MEND := 12  # health the shop's mend gives
const REST := 0.35  # a rest stop heals this much of your health

const PLAYER := {"hp": 40, "d6": 5, "rolls": 3}

## Enemies: what they do, in turn, over and over (shown before they do it).
##   attack n          hit you for n (their growth added)
##   attack n k        ...k times (block soaks each)
##   block n           block n (until their side's next turn)
##   grow n            their attacks +n from now on
##   heal n            the most hurt of them (itself too) heals n
##   rally n           every other one's attacks +n from now on
##   shield n          every other one gets block n
##   summon kind       a new one in the first empty place (front row first)
##   poison n          you lose n at the start of each turn, 1 less each time
##   freeze n          n of your dice start your next turn stuck on 1
##   steal n           n fewer rolls next turn
##   seal n            n boxes on your scorecard can't be used next turn
##   flee n            it runs off with n of your gold
## thorns n: you take n each time you hit it. rage: at half health its moves
## become these (from the first).
const ENEMIES := {
	# the road
	"rat": {"name": "Rat", "hp": 12, "moves": [["attack", 3], ["attack", 4]]},
	"bandit": {"name": "Bandit", "hp": 22, "moves": [["attack", 5], ["block", 6], ["attack", 7]]},
	"wolf": {"name": "Wolf", "hp": 18, "moves": [["attack", 4], ["attack", 4], ["grow", 2]]},
	"archer": {"name": "Archer", "hp": 14, "moves": [["attack", 4], ["attack", 6]]},
	"drummer": {"name": "Drummer", "hp": 16, "moves": [["rally", 2], ["attack", 3], ["block", 5]]},
	"thief": {"name": "Thief", "hp": 15, "moves": [["steal", 1], ["attack", 5], ["flee", 15]]},
	"spider": {"name": "Spider", "hp": 14, "moves": [["poison", 3], ["attack", 4], ["attack", 3]]},
	"chief": {"name": "Bandit chief", "hp": 50, "moves": [["rally", 2], ["attack", 6, 2], ["block", 10]]},
	"ogre": {"name": "Ogre", "hp": 90, "moves": [["attack", 10], ["grow", 3], ["attack", 15], ["block", 12]],
		"rage": [["attack", 8, 2], ["grow", 3], ["attack", 18]]},
	"alpha": {"name": "Pack mother", "hp": 80, "moves": [["summon", "wolf"], ["attack", 12], ["grow", 2], ["attack", 6, 2]],
		"rage": [["summon", "wolf"], ["attack", 7, 3], ["grow", 3]]},
	# the crypt
	"skeleton": {"name": "Skeleton", "hp": 24, "moves": [["attack", 6], ["block", 8], ["attack", 6]]},
	"ghoul": {"name": "Ghoul", "hp": 30, "moves": [["attack", 7], ["heal", 8], ["attack", 5]]},
	"priest": {"name": "Priest", "hp": 22, "moves": [["heal", 10], ["shield", 6], ["attack", 4]]},
	"witch": {"name": "Witch", "hp": 20, "moves": [["freeze", 2], ["poison", 4], ["attack", 5]]},
	"bat": {"name": "Bat", "hp": 10, "moves": [["attack", 2, 3], ["attack", 3, 2]]},
	"grave_knight": {"name": "Grave knight", "hp": 70, "thorns": 3, "moves": [["block", 14], ["attack", 9], ["attack", 5, 2]]},
	"necromancer": {"name": "Necromancer", "hp": 110, "moves": [["summon", "skeleton"], ["attack", 10], ["shield", 8], ["seal", 1]],
		"rage": [["summon", "skeleton"], ["attack", 6, 3], ["heal", 15]]},
	"bone_king": {"name": "Bone king", "hp": 130, "moves": [["attack", 12], ["seal", 2], ["attack", 6, 2], ["block", 15]],
		"rage": [["attack", 9, 2], ["seal", 2], ["summon", "skeleton"], ["attack", 16]]},
	# the keep
	"knight": {"name": "Knight", "hp": 44, "moves": [["block", 10], ["attack", 12], ["attack", 8]]},
	"crossbow": {"name": "Crossbowman", "hp": 26, "moves": [["attack", 11], ["block", 6]]},
	"mage": {"name": "Battle mage", "hp": 28, "moves": [["seal", 1], ["attack", 8], ["freeze", 2]]},
	"shieldbearer": {"name": "Shieldbearer", "hp": 40, "moves": [["shield", 10], ["attack", 6], ["block", 12]]},
	"chaplain": {"name": "Chaplain", "hp": 30, "moves": [["heal", 12], ["rally", 3], ["attack", 5]]},
	"champion": {"name": "Champion", "hp": 100, "thorns": 2, "moves": [["attack", 9, 2], ["block", 16], ["grow", 3]]},
	"warlord": {"name": "Warlord", "hp": 170, "moves": [["rally", 3], ["attack", 7, 3], ["block", 18], ["steal", 1]],
		"rage": [["attack", 20], ["grow", 4], ["attack", 8, 3]]},
	"drake": {"name": "Drake", "hp": 160, "moves": [["attack", 16], ["poison", 5], ["block", 20], ["attack", 6, 3]],
		"rage": [["attack", 9, 3], ["poison", 6], ["attack", 22]]},
}
