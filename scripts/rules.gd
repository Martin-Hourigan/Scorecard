extends RefCounted
## Reading the dice: does a box's pattern show, and for how much. Every die
## counts toward a pattern, whatever its sides (a d4, a d8, the d20).

const Data = preload("res://scripts/data.gd")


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
			var s := 0
			for v in dice:
				s += v
			return s
		"ones", "twos", "threes", "fours", "fives", "sixes":
			var v: int = ["ones", "twos", "threes", "fours", "fives", "sixes"].find(need) + 1
			return c[v] * v if c.has(v) else -1
		"twenty":
			return 20 if d20 == 20 else -1
		"d20":
			return d20 if d20 > 0 else -1
	return -1


## The dice that make the pattern (the best way, as base() counts it).
static func used(need: String, dice: Array, d20: int) -> Array:
	var c := _counts(dice)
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
		"d20":
			return [d20] if d20 > 0 else []
	return []


## What box b would do with these dice: its amount, or -1 if its pattern
## isn't there (using it then scores nothing: it's crossed out).
static func amount(b: Dictionary, dice: Array, d20: int) -> int:
	var p := base(b.need, dice, d20)
	if p < 0:
		return -1
	return int(floor(p * float(b.mult))) + int(b.add)


## The scorecard for what you carry: the standard rows, each replaced by
## the equipment that changes it (the right hand over the left), then the
## rows special equipment adds. Each: {id, def, item (or "")}.
static func card_for(gear: Dictionary) -> Array:
	var out := []
	for need in Data.ROWS:
		var def: Dictionary = Data.STANDARD[need].duplicate()
		var item := ""
		for slot in ["left", "right", "accessory"]:
			var g: String = gear.get(slot, "")
			if g != "" and Data.GEAR[g].get("rows", {}).has(need):
				def = Data.STANDARD[need].duplicate()
				def.merge(Data.GEAR[g].rows[need], true)
				def.erase("always")  # an item's version is crossed out like any box
				if Data.STANDARD[need].get("always", false):
					def.always = true  # ...except the pair and 2 in a row, always there
				item = g
		out.append({"id": need, "def": def, "item": item})
	for slot in ["left", "right", "accessory"]:
		var g: String = gear.get(slot, "")
		if g != "":
			for id in Data.GEAR[g].get("adds", []):
				out.append({"id": id, "def": Data.EXTRA[id], "item": g})
	return out


## The dice for what you carry: [[sides, colour or null], ...]. d6s, changed
## by items that change a die, then the dice items add.
static func dice_for(gear: Dictionary, extra_d6: int) -> Array:
	var out := []
	for i in Data.PLAYER.d6 + extra_d6:
		out.append([6, null])
	for slot in ["left", "right", "accessory"]:
		var g: String = gear.get(slot, "")
		if g == "":
			continue
		var it: Dictionary = Data.GEAR[g]
		if it.has("dice"):
			for d in out:
				if d[0] == it.dice[0] and d[1] == null:
					d[0] = it.dice[1]
					d[1] = it.color
					break
		if it.has("add_die"):
			out.append([int(it.add_die), it.color])
	return out
