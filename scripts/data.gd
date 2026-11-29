extends RefCounted
## All the numbers. ALL placeholders.
##
## A box on the scorecard: what the dice must show (need), what it does
## (effect: damage / block / heal) and how much: the dice that make the
## pattern, added up, times mult, plus add (a flat box has mult 0).
## needs: pair, three, four, five (all the same), full (three + a pair),
## small (4 in a row), large (5 in a row), low (every 1-3, added),
## high (every 4-6, added), any (every d6, added), sixes (every 6, added),
## twenty (the d20 shows 20), d20 (the d20's number).

const BOXES := {
	"slash": {"name": "Slash", "need": "pair", "effect": "damage", "mult": 1.0, "add": 2},
	"cleave": {"name": "Cleave", "need": "three", "effect": "damage", "mult": 1.0, "add": 6},
	"thrust": {"name": "Thrust", "need": "small", "effect": "damage", "mult": 0.0, "add": 18},
	"block": {"name": "Block", "need": "low", "effect": "block", "mult": 2.0, "add": 0},
	"wall": {"name": "Shield wall", "need": "full", "effect": "block", "mult": 0.0, "add": 22},
	"chance": {"name": "Chance", "need": "any", "effect": "damage", "mult": 0.5, "add": 0},
	"ruin": {"name": "Ruin", "need": "five", "effect": "damage", "mult": 0.0, "add": 50},
	"smite": {"name": "Smite", "need": "twenty", "effect": "damage", "mult": 0.0, "add": 35},
	"prayer": {"name": "Prayer", "need": "d20", "effect": "heal", "mult": 0.5, "add": 0},
	# found on the way
	"chop": {"name": "Chop", "need": "three", "effect": "damage", "mult": 2.0, "add": 0},
	"hew": {"name": "Hew", "need": "four", "effect": "damage", "mult": 3.0, "add": 0},
	"volley": {"name": "Volley", "need": "large", "effect": "damage", "mult": 0.0, "add": 35},
	"aim": {"name": "Aimed shot", "need": "sixes", "effect": "damage", "mult": 2.0, "add": 0},
	"brace": {"name": "Brace", "need": "pair", "effect": "block", "mult": 2.0, "add": 0},
	"mend": {"name": "Mend", "need": "high", "effect": "heal", "mult": 0.5, "add": 0},
}

## What each pattern is called on the card, under the box's name.
const NEED_TEXT := {
	"pair": "PAIR", "three": "3 SAME", "four": "4 SAME", "five": "5 SAME", "full": "FULL HOUSE",
	"small": "4 IN A ROW", "large": "5 IN A ROW", "low": "1S 2S 3S", "high": "4S 5S 6S",
	"any": "ANYTHING", "sixes": "SIXES", "twenty": "D20 ON 20", "d20": "THE D20",
}

## Equipment: the boxes it puts on your card, and dice it adds.
const GEAR := {
	"hands": {"name": "Your hands", "boxes": ["chance", "ruin"]},
	"sword": {"name": "Sword", "boxes": ["slash", "cleave", "thrust"]},
	"shield": {"name": "Shield", "boxes": ["block", "wall"]},
	"talisman": {"name": "Talisman", "boxes": ["smite", "prayer"], "d20": 1},
	"axe": {"name": "Axe", "boxes": ["chop", "hew"]},
	"bow": {"name": "Bow", "boxes": ["volley", "aim"]},
	"helm": {"name": "Helm", "boxes": ["brace"]},
	"herbs": {"name": "Herb pouch", "boxes": ["mend"]},
	"coin": {"name": "Lucky coin", "boxes": [], "rolls": 1},
	"die": {"name": "Another die", "boxes": [], "d6": 1},
}
const START_GEAR := ["hands", "sword", "shield", "talisman"]
## What can turn up after a fight (gear you have already doesn't, except dice).
const FINDS := ["axe", "bow", "helm", "herbs", "coin", "die", "rest"]
const REST_HEAL := 15  # the "rest" find

const PLAYER := {"hp": 40, "d6": 5, "rolls": 3}

## Enemies: what they do, in turn, over and over (shown before they do it).
## attack n, block n (until their next turn), grow n (their attacks +n).
const ENEMIES := {
	"rat": {"name": "Rat", "hp": 18, "moves": [["attack", 4], ["attack", 6]]},
	"bandit": {"name": "Bandit", "hp": 30, "moves": [["attack", 7], ["block", 6], ["attack", 10]]},
	"wolf": {"name": "Wolf", "hp": 26, "moves": [["attack", 6], ["attack", 6], ["grow", 2]]},
	"knight": {"name": "Knight", "hp": 48, "moves": [["block", 10], ["attack", 13], ["attack", 8]]},
	"ogre": {"name": "Ogre", "hp": 85, "moves": [["attack", 10], ["grow", 3], ["attack", 16], ["block", 12]]},
}
## The run: one after another, the last is the boss.
const RUN := ["rat", "bandit", "wolf", "knight", "bandit", "ogre"]
