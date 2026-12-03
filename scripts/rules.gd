extends RefCounted
## Reading the dice: does a box's pattern show, and for how much. Every die
## counts toward a pattern, whatever its sides (a d4, a d8, the d20).

const Data = preload("res://scripts/data.gd")

## FIXED AMOUNTS (an option): a pattern's dice count as an average roll each
## (3.5), whatever they show - four 1s hit as hard as four 6s. The rows that
## are about the numbers themselves (the d20's, Chance, 1s 2s..) keep them.
static var fixed := false
## SMALL NUMBERS (an option): every number about a die's worth smaller
## (each /3.5, at least 1) - Strike 2, a rat's bite 1 - your health 12; the
## enemies' health smaller too but only half as much, so fights last twice as
## long.
static var small := false
const SMALL := 3.5
const SMALL_ENEMY_HP := 2.0 / 3.5
const SMALL_PLAYER_HP := 0.3


## A number in small numbers (0 and below as they are).
static func sc(n: int) -> int:
	if not small or n <= 0:
		return n
	return maxi(1, roundi(n / SMALL))


## An enemy's health, in small numbers.
static func enemy_hp(n: int) -> int:
	return maxi(1, roundi(n * SMALL_ENEMY_HP)) if small else n


## Your health, in small numbers.
static func player_hp(n: int) -> int:
	return maxi(1, roundi(n * SMALL_PLAYER_HP)) if small else n


## An enemy's move with its number in small numbers (counts - freeze, steal,
## seal - and gold as they are).
static func scale_move(m: Array) -> Array:
	if not small or m.size() < 2 or not m[0] in ["attack", "block", "grow", "heal", "rally", "shield", "poison"]:
		return m
	var out := m.duplicate()
	out[1] = sc(int(m[1]))
	return out
const AVERAGE_DIE := 3.5
const KEEPS_NUMBERS := ["any", "d20", "twenty", "d20_top", "low", "high", "ones", "twos", "threes", "fours", "fives", "sixes"]
## How many dice each pattern takes.
const PATTERN_DICE := {"pair": 2, "two_pair": 4, "three": 3, "four": 4, "five": 5, "full": 5,
	"run2": 2, "run3": 3, "small": 4, "large": 5}


## The number a box works from: its dice added - or, with fixed amounts, an
## average roll for each.
static func _worth(need: String, dice: Array, d20: int) -> float:
	var p := base(need, dice, d20)
	if p < 0:
		return -1.0
	if fixed and PATTERN_DICE.has(need):
		return PATTERN_DICE[need] * AVERAGE_DIE
	return float(p)


## A box's fixed amount (fixed amounts on and a pattern that has one), or -1.
static func fixed_amount(b: Dictionary) -> int:
	if not fixed or not PATTERN_DICE.has(b.need):
		return -1
	var n := int(floor(PATTERN_DICE[b.need] * AVERAGE_DIE * float(b.mult)))
	if b.get("split", false):
		return sc(int(floor(n / 2.0)) + int(b.add)) * 2
	return sc(n + int(b.add))


## How many dice show each number: number -> count.
static func _counts(dice: Array) -> Dictionary:
	var c := {}
	for v in dice:
		c[v] = c.get(v, 0) + 1
	return c


## The numbers of the dice that make the pattern, added up; -1 if it doesn't
## show. With more than one way to make it, the best. d20: the d20's number
## (0 without one), for its own patterns.
static func base(need: String, dice: Array, d20: int) -> int:
	var c := _counts(dice)
	if need.begins_with("set:"):  # exact numbers: each of them showing
		var want := _set_of(need)
		var have := c.duplicate()
		var s := 0
		for v in want:
			if have.get(v, 0) <= 0:
				return -1
			have[v] -= 1
			s += v
		return s
	var nums: Array = c.keys()
	nums.sort()
	nums.reverse()  # highest first
	match need:
		"pair", "three", "four", "five":
			var k: int = {"pair": 2, "three": 3, "four": 4, "five": 5}[need]
			for v in nums:
				if c[v] >= k:
					return v * k
			return -1
		"two_pair":
			var best := -1
			for a in nums:
				for b in nums:
					if a > b and c[a] >= 2 and c[b] >= 2:
						best = maxi(best, (a + b) * 2)
			return best
		"full":
			var best := -1
			for a in nums:
				for b in nums:
					if a != b and c[a] >= 3 and c[b] >= 2:
						best = maxi(best, a * 3 + b * 2)
			return best
		"run2", "run3", "small", "large":
			var n: int = {"run2": 2, "run3": 3, "small": 4, "large": 5}[need]
			var best := -1
			for top in nums:
				var s := 0
				var ok := true
				for v in range(top - n + 1, top + 1):
					ok = ok and c.has(v)
					s += v
				if ok:
					best = maxi(best, s)
			return best
		"low", "high":
			var s := 0
			for v in dice:
				if (v <= 3) == (need == "low"):
					s += v
			return s if s > 0 else -1
		"any":
			if dice.is_empty():
				return -1
			var s := 0
			for v in dice:
				s += v
			return s
		"ones", "twos", "threes", "fours", "fives", "sixes":
			var v: int = ["ones", "twos", "threes", "fours", "fives", "sixes"].find(need) + 1
			return c[v] * v if c.has(v) else -1
		"twenty":
			return 20 if d20 == 20 else -1
		"d20_top":
			return 20 if d20 >= 19 else -1
		"d20":
			return d20 if d20 > 0 else -1
	return -1


## The dice that make the pattern (the best way, as base() counts it).
## The numbers a "set:1,3,5" pattern wants.
static func _set_of(need: String) -> Array:
	return Array(need.substr(4).split(",")).map(func(x): return int(x))


static func used(need: String, dice: Array, d20: int) -> Array:
	var c := _counts(dice)
	if need.begins_with("set:"):
		return _set_of(need) if base(need, dice, d20) >= 0 else []
	var nums: Array = c.keys()
	nums.sort()
	nums.reverse()
	match need:
		"pair", "three", "four", "five":
			var k: int = {"pair": 2, "three": 3, "four": 4, "five": 5}[need]
			for v in nums:
				if c[v] >= k:
					var out := []
					for i in k:
						out.append(v)
					return out
		"two_pair", "full":
			var best := -1
			var pick := []
			for a in nums:
				for b in nums:
					var ok: bool = (a > b and c[a] >= 2 and c[b] >= 2) if need == "two_pair" else (a != b and c[a] >= 3 and c[b] >= 2)
					var n: int = (a + b) * 2 if need == "two_pair" else a * 3 + b * 2
					if ok and n > best:
						best = n
						pick = [a, a, b, b] if need == "two_pair" else [a, a, a, b, b]
			return pick
		"run2", "run3", "small", "large":
			var n: int = {"run2": 2, "run3": 3, "small": 4, "large": 5}[need]
			for top in nums:
				var ok := true
				for v in range(top - n + 1, top + 1):
					ok = ok and c.has(v)
				if ok:
					return range(top - n + 1, top + 1)
		"low", "high":
			return dice.filter(func(v): return (v <= 3) == (need == "low"))
		"any":
			return dice.duplicate()
		"ones", "twos", "threes", "fours", "fives", "sixes":
			var v: int = ["ones", "twos", "threes", "fours", "fives", "sixes"].find(need) + 1
			return dice.filter(func(x): return x == v)
		"twenty":
			return [20] if d20 == 20 else []
		"d20_top":
			return [d20] if d20 >= 19 else []
		"d20":
			return [d20] if d20 > 0 else []
	return []


## What box b would do with these dice: its amount, or -1 if its pattern
## isn't there (using it then scores nothing: it's crossed out).
static func amount(b: Dictionary, dice: Array, d20: int) -> int:
	var p := _worth(b.need, dice, d20)
	if p < 0:
		return -1
	if b.get("split", false):  # a blow for each pair: both together
		var n := 0
		for x in blows(b, dice, d20):
			n += x
		return n
	return sc(int(floor(p * float(b.mult))) + int(b.add))


## A split box's two blows: its dice added (times mult), halved, plus add
## on each - 6 6 1 1: 14, 7 each, +3: 10 and 10.
static func blows(b: Dictionary, dice: Array, d20: int) -> Array:
	var p := _worth(b.need, dice, d20)
	if p < 0:
		return []
	var each := sc(int(floor(p * float(b.mult) / 2.0)) + int(b.add))
	return [each, each]


## How many times an item has been upgraded (up: a name each time).
static func level(name: String, up: Array) -> int:
	return mini(up.count(name), Data.PLUS.get(name, []).size())


## An item as it is: its own data, with each of its upgrades (PLUS) so far
## merged in, in turn.
static func item(name: String, up: Array = []) -> Dictionary:
	var it: Dictionary = Data.GEAR[name].duplicate(true)
	var lv := level(name, up)
	for l in lv:
		var plus: Dictionary = Data.PLUS[name][l]
		for k in plus:
			match k:
				"rows":
					var rows: Dictionary = it.get("rows", {})
					for need in plus.rows:
						var r: Dictionary = rows.get(need, {}).duplicate(true)
						if r.has("enhance") and plus.rows[need].has("enhance"):
							var en: Dictionary = r.enhance.duplicate()
							en.merge(plus.rows[need].enhance, true)
							r.enhance = en
						else:
							r.merge(plus.rows[need], true)
						rows[need] = r
					it.rows = rows
				"dice":
					if plus.dice == null:
						it.erase("dice")
					else:
						it.dice = plus.dice
				"adds":
					var adds: Array = it.get("adds", []).duplicate()
					for id in plus.adds:
						if not id in adds:
							adds.append(id)
					it.adds = adds
				"adds_plus":
					var ap: Dictionary = it.get("adds_plus", {}).duplicate(true)
					for id in plus.adds_plus:
						var r2: Dictionary = ap.get(id, {})
						r2.merge(plus.adds_plus[id], true)
						ap[id] = r2
					it.adds_plus = ap
				_:
					it[k] = plus[k]
	if lv > 0:
		it.name = it.name + "+".repeat(lv)
		it.up = lv
	return it


## The scorecard for what you carry: the standard rows, each replaced by
## the equipment that changes it (the right hand over the left), then the
## rows special equipment adds. Each: {id, def, item (or "")}.
## An item's row either CHANGES the class's row (it has a name: its own
## effect) or ENHANCES it ("enhance": add / mult added to the class's).
## Then the overlay cards (row -> overlay): each on top of its row - add and
## mult added, target, also added in - and the special ones along the bottom.
## side: left, right (the two columns) or bottom.
static func card_for(gear: Dictionary, up: Array = [], overlays: Dictionary = {}, cls := "fighter") -> Array:
	var out := []
	var base: Dictionary = Data.CLASSES[cls].rows
	for need in Data.ROWS:
		var def: Dictionary = base[need].duplicate()
		var item := ""
		for slot in ["left", "right", "accessory"]:
			var g: String = gear.get(slot, "")
			if g != "" and item(g, up).get("rows", {}).has(need):
				var r: Dictionary = item(g, up).rows[need]
				def = base[need].duplicate()
				if r.has("enhance"):
					def.add = int(def.add) + int(r.enhance.get("add", 0))
					def.mult = float(def.mult) + float(r.enhance.get("mult", 0.0))
				else:
					def.merge(r, true)
					def.erase("always")  # an item's version is crossed out like any box
					if base[need].get("always", false):
						def.always = true  # ...except the pair and 2 in a row, always there
				item = g
		var ov: String = overlays.get(need, "")
		if ov != "" and Data.OVERLAYS.has(ov):
			def = overlaid(def, Data.OVERLAYS[ov])
		out.append({"id": need, "def": def, "item": item, "overlay": ov, "side": "left" if need in Data.LEFT else "right"})
	for slot in ["left", "right", "accessory"]:
		var g: String = gear.get(slot, "")
		if g != "":
			var it := item(g, up)
			for id in it.get("adds", []):
				var def: Dictionary = Data.EXTRA[id].duplicate()
				def.merge(it.get("adds_plus", {}).get(id, {}), true)
				out.append({"id": id, "def": def, "item": g, "overlay": "", "side": "bottom"})
	for key in overlays:  # special rows the overlay cards add
		var ov: Dictionary = Data.OVERLAYS.get(overlays[key], {})
		if ov.has("adds"):
			out.append({"id": key, "def": ov.adds.duplicate(true), "item": "", "overlay": overlays[key], "side": "bottom"})
	return out


## A row with an overlay card on it.
static func overlaid(def: Dictionary, ov: Dictionary) -> Dictionary:
	var d := def.duplicate(true)
	d.add = int(d.get("add", 0)) + int(ov.get("add", 0))
	d.mult = float(d.get("mult", 0.0)) + float(ov.get("mult", 0.0))
	if ov.has("target"):
		d.target = ov.target
	for k in ["stun", "spill"]:
		if ov.get(k, false):
			d[k] = true
	if ov.has("also"):
		var also: Dictionary = d.get("also", {}).duplicate()
		for k in ov.also:
			also[k] = int(also.get(k, 0)) + int(ov.also[k])
		d.also = also
	return d


## The dice for what you carry: [[sides, colour or null], ...]. d6s, changed
## by items that change a die, then the dice items add.
static func dice_for(gear: Dictionary, extra = 0, up: Array = []) -> Array:
	var out := []
	var more: Array = extra if extra is Array else []
	for i in Data.PLAYER.d6 + (int(extra) if not extra is Array else 0):
		out.append([6, null])
	for sides in more:  # dice found on the way: a d4, a d8, a coin...
		out.append([int(sides), null])
	for slot in ["left", "right", "accessory"]:
		var g: String = gear.get(slot, "")
		if g == "":
			continue
		var it: Dictionary = item(g, up)
		if it.has("dice"):
			for d in out:
				if d[0] == it.dice[0] and d[1] == null:
					d[0] = it.dice[1]
					d[1] = it.color
					break
		if it.has("add_die"):
			out.append([int(it.add_die), it.color])
	return out
