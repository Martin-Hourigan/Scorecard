extends RefCounted
## The run's map, Slay the Spire style: floors of places joined by paths,
## the boss at the top. Each place: {floor, lane, kind, next: [indices]}.
## kind: fight, elite, shop, rest, boss.

const Data = preload("res://scripts/data.gd")


static func make(rng: RandomNumberGenerator) -> Array:
	var floors: int = Data.MAP.floors
	var lanes: int = Data.MAP.lanes
	var places: Array = []
	var at := {}  # Vector2i(floor, lane) -> index
	var starts: Array = []
	for p in Data.MAP.paths:
		starts.append(rng.randi_range(0, lanes - 1) if p > 1 else p * (lanes - 1))  # two edge paths, the rest anywhere
	for lane0 in starts:
		var lane: int = lane0
		var prev := -1
		for f in floors:
			var key := Vector2i(f, lane)
			if not at.has(key):
				at[key] = places.size()
				places.append({"floor": f, "lane": lane, "kind": "", "next": []})
			var i: int = at[key]
			if prev >= 0 and not i in places[prev].next:
				places[prev].next.append(i)
			prev = i
			lane = clampi(lane + rng.randi_range(-1, 1), 0, lanes - 1)
	var boss := places.size()
	places.append({"floor": floors, "lane": int((lanes - 1) / 2.0 + 0.5), "kind": "boss", "next": []})
	for p in places:
		if p.floor == floors - 1:
			p.next.append(boss)
	# what each place is
	for p in places:
		if p.kind != "":
			continue
		if p.floor == 0:
			p.kind = "fight"
		elif p.floor == floors - 1:
			p.kind = "rest"
		else:
			p.kind = _pick(p.floor, rng)
	# at least one shop somewhere in the middle
	if not places.any(func(p): return p.kind == "shop"):
		var mid: Array = places.filter(func(p): return p.floor == floors / 2)
		mid[rng.randi_range(0, mid.size() - 1)].kind = "shop"
	return places


static func _pick(f: int, rng: RandomNumberGenerator) -> String:
	var total := 0
	for k in Data.PLACES:
		if f >= Data.PLACES[k].from:
			total += Data.PLACES[k].weight
	var roll := rng.randi_range(0, total - 1)
	for k in Data.PLACES:
		if f >= Data.PLACES[k].from:
			roll -= Data.PLACES[k].weight
			if roll < 0:
				return k
	return "fight"
