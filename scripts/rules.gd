extends RefCounted
## Reading the dice: does a box's pattern show, and for how much.

const Data = preload("res://scripts/data.gd")


static func _counts(d6: Array) -> Array:
	var c := [0, 0, 0, 0, 0, 0, 0]
	for v in d6:
		c[v] += 1
	return c


## The pips of the dice that make the pattern, added up; -1 if it doesn't show.
## With more than one way to make it, the best.
static func base(need: String, d6: Array, d20: int) -> int:
	var c := _counts(d6)
	match need:
		"pair", "three", "four", "five":
			var k: int = {"pair": 2, "three": 3, "four": 4, "five": 5}[need]
			for v in range(6, 0, -1):
				if c[v] >= k:
					return v * k
			return -1
		"full":
			var best := -1
			for a in range(1, 7):
				for b in range(1, 7):
					if a != b and c[a] >= 3 and c[b] >= 2:
						best = maxi(best, a * 3 + b * 2)
			return best
		"small", "large":
			var n := 4 if need == "small" else 5
			var best := -1
			for start in range(1, 8 - n):
				var ok := true
				var s := 0
				for v in range(start, start + n):
					ok = ok and c[v] > 0
					s += v
				if ok:
					best = maxi(best, s)
			return best
		"low", "high":
			var s := 0
			for v in d6:
				if (v <= 3) == (need == "low"):
					s += v
			return s if s > 0 else -1
		"any":
			var s := 0
			for v in d6:
				s += v
			return s
		"sixes":
			return c[6] * 6 if c[6] > 0 else -1
		"twenty":
			return 20 if d20 == 20 else -1
		"d20":
			return d20 if d20 > 0 else -1
	return -1


## What box b would do with these dice: its amount, or -1 if its pattern
## isn't there (using it then scores nothing: it's crossed out).
static func amount(b: Dictionary, d6: Array, d20: int) -> int:
	var p := base(b.need, d6, d20)
	if p < 0:
		return -1
	return int(floor(p * float(b.mult))) + int(b.add)
