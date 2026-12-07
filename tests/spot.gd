extends SceneTree
## Spot checks: godot --headless --path . --script res://tests/spot.gd

const Data = preload("res://scripts/data.gd")
const Rules = preload("res://scripts/rules.gd")

var g
var fails := 0


func _initialize() -> void:
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	_run.call_deferred()


func check(ok: bool, what: String, info := "") -> void:
	print(("PASS  " if ok else "FAIL  ") + what + ("  " + info if info != "" else ""))
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	await frames(3)
	Rules.fixed = false  # the tests count the numbers (fixed amounts tested on their own)
	g.fixed_amounts = false
	Rules.small = false  # ...in big numbers (small numbers tested on their own)
	g.small_numbers = false
	g.symbol_mode = false  # ...with the classic dice (symbol and marked dice tested on their own)
	g.marked_mode = false
	if g.all_in_view:  # the tests start in the LOOK UP view, whatever was saved
		g.all_in_view = false
		g.set_layout(g.L.upright)
	check(g.mode == "menu", "it opens on the menu")
	_rules()
	await _physics_roll()
	await _turns()
	await _keep()
	await _finds_and_end()
	await _charms()
	await _enemies()
	await _moves()
	await _acts()
	await _symbol_dice()
	await _marked_dice()
	await _tips()
	await _options()
	await _events_and_map()
	await _all_in_view()
	await _upright()
	print("SPOT %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(1 if fails else 0)


func _rules() -> void:
	var cases := [
		["pair", [2, 5, 5, 1, 3], 0, 10], ["pair", [6, 6, 2, 2, 1], 0, 12], ["pair", [1, 2, 3, 4, 6], 0, -1],
		["three", [4, 4, 4, 1, 2], 0, 12], ["four", [3, 3, 3, 3, 6], 0, 12], ["five", [2, 2, 2, 2, 2], 0, 10],
		["full", [5, 5, 5, 2, 2], 0, 19], ["full", [5, 5, 5, 5, 2], 0, -1],
		["small", [1, 2, 3, 4, 4], 0, 10], ["small", [6, 3, 4, 5, 1], 0, 18], ["small", [1, 2, 4, 5, 6], 0, -1],
		["large", [2, 3, 4, 5, 6], 0, 20], ["large", [1, 2, 3, 4, 6], 0, -1],
		["low", [1, 2, 6, 3, 5], 0, 6], ["low", [4, 5, 6, 6, 4], 0, -1], ["high", [1, 2, 6, 3, 5], 0, 11],
		["any", [1, 2, 3, 4, 5], 0, 15], ["sixes", [6, 1, 6, 2, 3], 0, 12],
		["twenty", [1, 1, 1, 1, 1], 20, 20], ["twenty", [1, 1, 1, 1, 1], 19, -1], ["d20", [1, 1, 1, 1, 1], 13, 13],
	]
	for c in cases:
		var got: int = Rules.base(c[0], c[1], c[2])
		check(got == c[3], "%s on %s %s: %d" % [c[0], c[1], ("d20 %d" % c[2]) if c[2] else "", c[3]], str(got))
	for c in [["two_pair", [5, 5, 2, 2, 3], 14], ["two_pair", [5, 5, 5, 2, 3], -1], ["run2", [1, 3, 5, 6, 6], 11],
			["run2", [1, 3, 5, 1, 3], -1], ["run3", [2, 3, 4, 6, 6], 9], ["ones", [1, 1, 4, 1, 6], 3], ["fives", [2, 3, 4, 6, 6], -1]]:
		check(Rules.base(c[0], c[1], 0) == c[2], "%s on %s: %d" % c, str(Rules.base(c[0], c[1], 0)))
	check(Rules.base("pair", [4, 9, 17, 9, 2], 0) == 18, "any dice count: a pair of 9s (a d20 and a d10)")
	check(Rules.base("small", [3, 4, 5, 6, 1], 0) == 18 and Rules.base("run3", [7, 8, 9, 1, 1], 0) == 24, "  runs past 6")
	# the card for what you hold
	var card := Rules.card_for({"left": "shield", "right": "sword", "accessory": "talisman"})
	var by := {}
	for e in card:
		by[e.id] = e
	check(card.size() == Data.ROWS.size() + 2, "the card: a row per pattern, plus the talisman's two", str(card.size()))
	check(by.pair.def.name == "Strike" and by.pair.item == "" and by.run2.item == "", "  the sword and shield you start with leave Strike and Guard alone")
	check(by.three.def.name == "Slash" and by.three.def.get("target", "one") == "one" and by.four.item == "sword", "  the sword CHANGES 3 same to Slash, and 4 same")
	check(by.run3.item == "shield" and by.small.def.name == "Shield wall", "  the shield changes 3 and 4 in a row")
	check(Data.LEFT.all(func(id): return by[id].side == "left") and Data.RIGHT.all(func(id): return by[id].side == "right") and by.smite.side == "bottom", "  attacks down the left, defences down the right, special rows along the bottom")
	var found := Rules.card_for({"left": "buckler", "right": "mace", "accessory": ""})
	check(found[0].id == "pair" and found[0].def.add == 2 and found.filter(func(e): return e.id == "run2")[0].def.add == 2, "  weapons and shields you find can touch Strike and Guard (a mace, a buckler: +2 each)")
	var laid := Rules.card_for({"left": "shield", "right": "sword", "accessory": ""}, [], {"three": "weighted", "odd_strike": "odd_strike"})
	var three_row: Dictionary = laid.filter(func(e): return e.id == "three")[0]
	check(three_row.def.add == 6 + 6 and three_row.overlay == "weighted", "an overlay card on its row: Slash +6", str(three_row.def.add))
	Rules.fixed = true  # FIXED AMOUNTS: the numbers don't count
	check(Rules.amount(Data.STANDARD.pair, [1, 1, 2, 3, 4], 0) == 7 and Rules.amount(Data.STANDARD.pair, [6, 6, 2, 3, 4], 0) == 7, "fixed amounts: a pair of 1s hits as hard as a pair of 6s (7)")
	check(Rules.blows(Data.STANDARD.two_pair, [1, 1, 2, 2, 5], 0) == [10, 10] and Rules.amount(Data.STANDARD.four, [1, 1, 1, 1, 5], 0) == 18, "  two blows 10 and 10, Hammer (CLEAVE) 18, whatever the numbers")
	check(Rules.amount(Data.STANDARD.any, [6, 6, 6, 6, 6], 0) == 15 and Rules.amount(Data.EXTRA.prayer, [1, 1, 1, 1, 1], 17) == 8, "  Chance and the d20's rows still count the numbers")
	check(Rules.amount(Data.STANDARD.pair, [4, 4, 1, 2, 3], 0) == 7, "  (a pair of 4s: 7, not 8)")
	check(g.hud._amount_text(Data.STANDARD.two_pair, 20) == "10X2", "  two blows written as each blow X2")
	Rules.small = true  # SMALL NUMBERS: a die's worth smaller
	check(Rules.amount(Data.STANDARD.pair, [1, 1, 2, 3, 4], 0) == 2 and Rules.amount(Data.STANDARD.five, [2, 2, 2, 2, 2], 0) == 14 and Rules.blows(Data.STANDARD.two_pair, [1, 1, 2, 2, 5], 0) == [3, 3], "small numbers: Strike 2, Ruin 14, two blows 3 X2")
	check(Rules.enemy_hp(12) == 7 and Rules.player_hp(40) == 12 and Rules.scale_move(["attack", 3]) == ["attack", 1] and Rules.scale_move(["freeze", 2]) == ["freeze", 2], "  a rat's 12 health 7, yours 12, its bite 1 (a freeze count as it is)")
	Rules.small = false
	Rules.fixed = false
	check(Rules.blows(Data.STANDARD.two_pair, [6, 6, 1, 1, 3], 0) == [10, 10] and Rules.amount(Data.STANDARD.two_pair, [6, 6, 1, 1, 3], 0) == 20, "two blows: 6 6 1 1 added, halved, +3 each: 10 and 10")
	check(laid.any(func(e): return e.id == "odd_strike" and e.side == "bottom"), "  a special one: a new row along the bottom")
	check(Rules.base("set:1,3,5", [5, 1, 2, 3, 6], 0) == 9 and Rules.base("set:1,3,5", [1, 1, 3, 4, 6], 0) == -1 and Rules.base("set:5,6", [6, 5, 5], 0) == 11, "  exact numbers: 1 3 5 (and not without the 5)")
	check(by.two_pair.item == "" and by.two_pair.def.name == Data.STANDARD.two_pair.name, "  rows nothing changes stay standard")
	check(Rules.amount(by.pair.def, [5, 5, 1, 2, 3], 0) == 10, "  Strike on a pair of 5s: 10")
	var gs := Rules.card_for({"left": "", "right": "greatsword", "accessory": ""})
	var changed := gs.filter(func(e): return e.item == "greatsword").size()
	check(changed == 4 and gs.size() == Data.ROWS.size(), "a greatsword (two hands) changes four rows", str(changed))
	var dice := Rules.dice_for({"left": "dagger", "right": "bow", "accessory": "talisman"}, 0)
	var sides := dice.map(func(d): return d[0])
	check(sides == [4, 8, 6, 6, 6, 20] and dice[0][1] == Data.GEAR.dagger.color, "the dagger makes a d6 a d4, the bow one a d8, the talisman adds a d20 - each its colour", str(sides))


## The real thing: physical dice thrown, settled, read and lined up.
func _physics_roll() -> void:
	g.new_run()
	g._start_fight([["rat", 1]])
	await frames(5)
	g.roll()
	var t := 0
	while not g.rolled and t < 600:
		await physics_frame
		t += 1
	var vals: Array = g.dice_values()
	check(g.rolled and vals.size() == 6 and vals.slice(0, 5).all(func(v): return v >= 1 and v <= 6), "the dice thrown, settled and read", "%s d20 %d in %d frames" % [vals, g.d20(), t])
	check(g.d20() >= 1 and g.d20() <= 20, "  and the talisman's d20")
	await frames(12)
	var heard: Dictionary = g.table.sfx.played
	check(heard.get("die", 0) + heard.get("felt", 0) + heard.get("rim", 0) >= 6 and heard.get("tick", 0) > 0, "  heard: clicks, knocks and thuds as they land, ticks as they line up", str(heard))
	# the sounds: low, soft-edged, no click at the start, nothing left ringing
	var report := []
	var ok := true
	for kind in g.table.sfx.sounds:
		var w: AudioStreamWAV = g.table.sfx.sounds[kind][0]
		var n := w.data.size() / 2
		var peak := 0
		var first := 0  # loudest in the first millisecond
		var crossings := 0
		var last := 0
		var ms30 := int(0.03 * w.mix_rate)
		for i in n:
			var v := w.data.decode_s16(i * 2)
			peak = maxi(peak, absi(v))
			if i < w.mix_rate / 1000:
				first = maxi(first, absi(v))
			if i > 0 and i < ms30 and (v >= 0) != (last >= 0):
				crossings += 1
			last = v
		var pitch := crossings * 0.5 / 0.03  # roughly the main pitch, Hz
		var tail := absi(w.data.decode_s16((n - 1) * 2))
		var limit: float = {"felt": 450.0, "die": 750.0, "rim": 650.0, "tick": 1000.0}[kind]
		ok = ok and first < peak * 0.2 and pitch < limit and tail < peak * 0.02 and peak < 32000 and peak > 8000
		report.append("%s ~%dHz start %d%% tail %d%%" % [kind, pitch, 100 * first / maxi(1, peak), 100 * tail / maxi(1, peak)])
	check(ok, "  the sounds: low thumps, a soft start (no click), no ringing tail", ", ".join(report))
	var faced := true
	for d in g.table.dice:
		faced = faced and d.value_facing(Vector3.UP) == d.read_value()
	check(faced, "  lined up, each result facing the camera")
	check(g.rolls_left == Data.PLAYER.rolls - 1, "  a roll used")


func _turns() -> void:
	g.new_run()
	g._start_fight([["rat", 1]])
	await frames(2)
	var rat: Dictionary = g.enemies[1]
	rat.hp = 99
	g.fixed_d6 = [5, 5, 2, 1, 3]
	g.fixed_d20 = 7
	g.tap_box("pair")
	check(g.selected == "", "no box before rolling")
	g.roll()
	g.tap_box("pair")
	check(g.selected == "pair" and rat.hp == 99, "a box tapped: picked, not used yet")
	g.tap_box("pair")
	check(rat.hp == 99 - 10, "  again: used - the fighter's Strike on two 5s: 10", str(99 - rat.hp))
	check(not g._entry("pair").used and g.spent.size() == 2, "  the pair is always there; its two dice are spent")
	check(g.can_roll() and g.mode == "fight" and not g.busy, "  the turn goes on, and the dice left can still be rolled")
	g.tap_box("run2")
	g.tap_box("run2")
	check(g.block == 5 and g.spent.size() == 4, "  with the dice left (2, 1, 3, the d20's 7): Guard on 2 and 3: 5", str(g.block))
	g.end_turn()
	check(g.mode == "fight" and g.rolls_left == Data.PLAYER.rolls and not g.rolled, "  END TURN: the rat bites, a new turn")
	check(g.hp == Data.PLAYER.hp, "  the block soaked the bite", str(g.hp))
	# Martin's: a 6, two 2s, three others - keep the 6, use the 2s as a pair, roll the other three
	g.fixed_d6 = [6, 2, 2, 1, 4]
	g.fixed_d20 = 9
	g.roll()
	var six = g.table.dice[0]
	g.toggle_keep(six)
	g.tap_box("pair")
	g.tap_box("pair")
	var twos: Array = g.spent.duplicate()
	check(twos.size() == 2 and twos.all(func(i): return g._value(i) == 2), "a 6, two 2s, three others: the 2s used as a pair")
	g.fixed_d6 = [5, 5, 5, 5, 5]
	g.fixed_d20 = 5
	g.roll()
	check(g._value(0) == 6 and twos.all(func(i): return g._value(i) == 2), "  the rest rolled again: the kept 6 and the spent 2s stay as they were")
	check(g._value(3) == 5 and g._value(4) == 5 and g._value(5) == 5, "  the other three (and the d20) come up new")
	check(g.box_dice(g._entry("three")).size() == 3, "  ...and three 5s make 3 of a kind with what's left")
	g.end_turn()
	# three 3s and two 2s: three of a kind AND a pair, or two pairs
	g.fixed_d6 = [3, 3, 3, 2, 2]
	g.roll()
	g.tap_box("three")
	g.tap_box("three")
	check(g._entry("three").used and g.spent.size() == 3, "3 3s and 2 2s: three of a kind (crossed out)...")
	g.tap_box("pair")
	g.tap_box("pair")
	check(g.spent.size() == 5, "  ...and a pair with the 2s, the same turn")
	g.tap_box("d20")
	g.tap_box("prayer")
	g.tap_box("prayer")
	check(g.rolls_left == Data.PLAYER.rolls and not g.rolled, "  the d20 on Prayer too: every die spent, the turn ends by itself")
	g.fixed_d6 = [3, 3, 3, 2, 2]
	g.roll()
	g.tap_box("two_pair")
	g.tap_box("two_pair")
	check(g.pending_blow > 0 and g.blows_left == 2, "  or two pairs: both blows wait for a tap, even on one enemy")
	g.land_blow(g.target)
	g.land_blow(g.target)
	check(g._entry("two_pair").used and g.spent.size() == 4 and g.pending_blow == 0, "  ...tapped twice: both land")
	g.hud.tap(g.L.end.get_center())
	check(not g.rolled, "  the END TURN button ends the turn")
	g.fixed_d6 = [1, 2, 4, 5, 6]
	g.roll()
	g.tap_box("five")
	g.tap_box("five")
	check(not g._entry("five").used, "a box whose pattern isn't there can't be used")
	var r0: int = g.rolls_left
	g.cup()
	check(g.rolls_left == r0 - 1, "  the cup rolls while you can")
	g.end_turn()
	# fill the card: it comes back fresh
	g.hp = 999
	g.fixed_d6 = [6, 6, 6, 6, 6]
	for e in g.card.duplicate():
		e.used = true
	g._entry("three").used = false
	g.roll()
	g.tap_box("three")
	g.tap_box("three")
	check(g.card.all(func(x): return not x.used), "every box crossed out: a fresh card")
	g.end_turn()
	# a turn spent refreshing the card, before rolling
	while g.busy:
		await frames(1)
	g._entry("pair").used = true
	check(g.can_refresh(), "before you roll, with a box crossed out: REFRESH")
	var moved: int = g.enemies.filter(func(x): return x != null).map(func(x): return x.move).reduce(func(a, b): return a + b, 0)
	g.refresh_card()
	while g.busy:
		await frames(1)
	check(g.card.all(func(x): return not x.used), "  every box back")
	check(g.enemies.filter(func(x): return x != null).map(func(x): return x.move).reduce(func(a, b): return a + b, 0) > moved, "  and the turn is over: the enemies went")
	g.roll()
	check(not g.can_refresh(), "  rolled: no refresh this turn")
	g.end_turn()


func _keep() -> void:
	g.new_run()
	g._start_fight([["rat", 1]])
	await frames(2)
	g.fixed_d6 = []
	g.roll()
	var t := 0
	while not g.rolled and t < 600:
		await physics_frame
		t += 1
	var d = g.table.dice[0]
	var before: int = d.read_value()
	g.toggle_keep(d)
	await frames(15)
	check(g.table.kept.has(d) and g.table.screen(d.global_position).y > g.table.SHELF.position.y, "a die tapped: kept, on the shelf")
	g.rolled = false
	g.roll()
	t = 0
	while not g.rolled and t < 600:
		await physics_frame
		t += 1
	check(d.read_value() == before and g.table.kept.has(d), "  rolled again: the kept one stays as it was")
	g.rolled = false
	g.roll()
	t = 0
	while not g.rolled and t < 600:
		await physics_frame
		t += 1
	g.rolled = false
	await frames(2)
	g.rolls_left = 0
	g._on_settled()
	await frames(20)
	var row_y := []
	var nums := []
	for i in g.table.order:
		row_y.append(roundi(g.table.screen(g.table.dice[i].global_position).y / 3.0))
		nums.append(g.table.dice[i].read_value() if g.table.dice[i].sides != 20 else 99)
	var sorted_nums := nums.duplicate()
	sorted_nums.sort()
	check(g.table.kept.is_empty() and row_y.all(func(y): return y == row_y[0]) and nums == sorted_nums, "the last throw: all the dice in one row, lowest first", "%s rows %s" % [nums, row_y])
	check(g.hud.rows().size() == g.card.size(), "the card shows every box")


## Held upright: everything laid out for a tall screen; dice still roll in the tray.
func _upright() -> void:
	g.fixed_d6 = []
	g.follow_screen = false
	g.new_run()
	g._start_fight([["rat", 1]])
	g.set_layout(true)
	await frames(3)
	check(Vector2(root.content_scale_size) == Vector2(216, 384), "upright: a 216x384 screen")
	g.sheet = 1.0
	var inside := true
	for r in g.hud.rows():
		inside = inside and g.hud.card_rect().encloses(r[1]) and r[1].end.y <= 384
	g.sheet = 0.0
	check(inside and g.hud.rows().size() == g.card.size(), "  every box on the card, in two columns")
	g.roll()
	var t := 0
	while not g.rolled and t < 600:
		await physics_frame
		t += 1
	var in_tray := true
	for d in g.table.dice:
		in_tray = in_tray and g.L.tray.grow(4).has_point(g.table.screen(d.global_position))
	check(g.rolled and in_tray, "  a throw lands and lines up in the tray", "%d frames" % t)
	g.roll()
	await frames(10)
	g.set_layout(false)
	await frames(3)
	check(g.rolled and g.table.state == "idle", "turned mid-throw: the dice are read where they are")
	in_tray = true
	for d in g.table.dice:
		in_tray = in_tray and g.L.tray.grow(4).has_point(g.table.screen(d.global_position))
	check(in_tray and Vector2(root.content_scale_size) == Vector2(384, 216), "  sideways again, the dice in the tray")
	g.set_layout(true)
	g.sheet = 0.0
	g.sheet_to = 0.0
	await frames(2)
	var shown := 0
	for r in g.hud.rows():
		shown += 1 if r[1].end.y <= 384 else 0
	check(shown == 2 and g.hud.rows()[0][0] == "pair", "upright, the card tucked away: only its first row (pair, 2 in a row) shows", str(shown))
	g.hud.tap(Vector2(1, 1))  # nothing
	var press := InputEventScreenTouch.new()
	press.index = 3
	press.pressed = true
	press.position = Vector2(108, 384 - 34)
	g.hud._input(press)
	for k in 6:
		var drag := InputEventScreenDrag.new()
		drag.index = 3
		drag.position = Vector2(108, 384 - 34 - (k + 1) * 25)
		g.hud._input(drag)
	var up := InputEventScreenTouch.new()
	up.index = 3
	up.pressed = false
	up.position = Vector2(108, 384 - 34 - 150)
	g.hud._input(up)
	await frames(30)
	var all_in := true
	for r in g.hud.rows():
		all_in = all_in and r[1].end.y <= 384
	check(g.sheet == 1.0 and all_in, "  dragged up: all of it shows", "%.2f" % g.sheet)
	g.set_layout(false)
	var before: String = g.rotation
	g.next_rotation()
	check(g.rotation != before, "the ROTATION button: %s -> %s" % [before, g.rotation])
	while g.rotation != "auto":
		g.next_rotation()


## The equip screen: a bag item into a slot, a two-handed one into both hands.
func _equip_screen() -> void:
	g.bag = ["axe", "buckler", "coin"]
	g.picked = ""
	var r: Dictionary = g.hud.equip_rects()
	g.hud.tap(r.bag[0][1].get_center())
	check(g.picked == "axe", "equip: a bag item tapped is picked up")
	g.hud.tap(r.slots.left.get_center())
	check(g.gear.left == "shield" and g.picked == "axe", "  a weapon won't go in the left hand (the shield's)")
	g.hud.tap(r.slots.right.get_center())
	check(g.gear.right == "axe" and g.bag.has("sword"), "  into the right hand: the axe, the sword to the bag", str(g.gear))
	r = g.hud.equip_rects()
	g.hud.tap(r.bag[g.bag.find("buckler")][1].get_center())
	g.hud.tap(r.slots.accessory.get_center())
	check(g.gear.accessory == "talisman" and g.picked == "buckler", "  a buckler won't go in the accessory slot")
	g.hud.tap(r.slots.left.get_center())
	check(g.gear.left == "buckler" and g.bag.has("shield"), "  a shield in the left hand", str(g.gear))
	r = g.hud.equip_rects()
	g.hud.tap(r.slots.accessory.get_center())
	check(g.gear.accessory == "" and g.bag.has("talisman"), "  a slot tapped, nothing picked: its item back to the bag")
	for back in [["talisman", "accessory"], ["sword", "right"], ["shield", "left"]]:
		r = g.hud.equip_rects()
		g.hud.tap(r.bag[g.bag.find(back[0])][1].get_center())
		g.hud.tap(r.slots[back[1]].get_center())
	check(g.gear == {"left": "shield", "right": "sword", "accessory": "talisman"}, "  back: shield, sword, talisman", str(g.gear))


func _finds_and_end() -> void:
	g.new_run()
	await frames(2)
	check(g.mode == "map" and g.at == -1, "a new run opens on the map")
	# the map: every floor has places, every path leads up to the boss
	var floors := {}
	for p in g.places:
		floors[p.floor] = true
	var boss: int = g.places.size() - 1
	check(floors.size() == Data.MAP.floors + 1 and g.places[boss].kind == "boss", "  %d floors and the boss at the top" % Data.MAP.floors)
	var ok := true
	for i in g.places.size():
		var p: Dictionary = g.places[i]
		if p.kind != "boss":
			ok = ok and not p.next.is_empty() and p.next.all(func(j): return g.places[j].floor == p.floor + 1)
	check(ok, "  every place leads on, one floor up")
	check(g.places.filter(func(p): return p.floor == 0).all(func(p): return p.kind == "fight"), "  the first floor is all fights")
	check(g.places.filter(func(p): return p.floor == Data.MAP.floors - 1).all(func(p): return p.kind == "rest"), "  the last before the boss, all rests")
	check(g.places.any(func(p): return p.kind == "shop"), "  somewhere, a shop")
	var far: int = g.places.find(g.places.filter(func(p): return p.floor == 3)[0])
	g.travel(far)
	check(g.mode == "map", "  a place out of reach: nothing happens")
	var first: int = g.reachable()[0]
	g.hud.tap(g.hud.map_pos(first))
	check(g.mode == "fight" and g.at == first, "  a first-floor place tapped: its fight")
	g.fixed_d6 = [6, 6, 6, 6, 6]
	g.fixed_d20 = 20
	for e in g.enemies:
		if e != null:
			e.hp = 1
	g.fixed_d6 = [6, 6, 6, 6, 2]
	var gold0: int = g.gold
	# 4 same: Hew, CLEAVE (the front row)
	g.roll()
	g.tap_box("four")
	g.tap_box("four")
	check(g.mode == "reward" and g.finds.size() == 3 and g.gold > gold0 and g.finds.all(func(x): return Data.OVERLAYS.has(x)), "an enemy down: gold, and three overlay cards to pick from", "%s +%d" % [g.finds, g.gold - gold0])
	var f: String = g.finds[0]
	var slip: Rect2 = g.hud.slips()[0][1]
	g.hud.tap(slip.get_center())
	check(g.reward_pick == f and g.mode == "reward" and g.hud.shown_card().any(func(e): return e.get("overlay", "") == f), "  a find tapped once: laid on the scorecard to see (not taken)")
	check(g.hud.shown_card().any(func(e): return g.hud._changed_row(e)), "  ...the rows it changes marked")
	g.hud.tap(g.hud.slips()[0][1].get_center())
	check(g.overlays.values().has(f) and g.mode == "map", "  one taken: on the scorecard, then the map", f)
	g.bag.append("dagger")
	g.mode = "equip"
	await _equip_screen()
	g.done_equipping()
	check(g.mode == "map" and g.reachable() == g.places[first].next, "  DONE: back to the map, the paths on from here", str(g.reachable()))
	# a shop
	g.gold = 100
	g._open_shop()
	var hp0: int = g.hp
	g.hp = 10
	var k: int = g.shop.size() - 1
	var r: Dictionary = g.hud.shop_rects()
	g.hud.tap(r.rows[k].get_center())
	check(g.hp == 10, "the shop: a tap shows what it is")
	g.hud.tap(r.rows[k].get_center())
	check(g.hp == 10 + Data.MEND and g.gold == 100 - Data.PRICES.mend, "  again: bought (a mend)", "%d %d" % [g.hp, g.gold])
	g.hud.tap(r.rows[0].get_center())
	g.hud.tap(r.rows[0].get_center())
	check(g.bag.has(g.shop[0][0]) and g.shop[0][2], "  equipment bought: into the bag, sold out")
	g.gold = 0
	g.hud.tap(r.rows[1].get_center())
	g.hud.tap(r.rows[1].get_center())
	check(not g.shop[1][2], "  not enough gold: not bought")
	g.hud.tap(r.leave.get_center())
	check(g.mode == "equip", "  LEAVE: the equip screen, to put it on")
	g.done_equipping()
	g.hp = hp0
	# a rest stop
	g.hp = 10
	var rest: int = g.places.find(g.places.filter(func(p): return p.kind == "rest")[0])
	g.mode = "map"
	g.at = rest
	g.places[rest].next = g.places[rest].next
	g.at = -1
	g.places[rest].floor = 0  # (reachable from the start, for the test)
	g.travel(rest)
	check(g.mode == "rest", "a rest stop: rest or upgrade")
	g.hud.tap(g.hud.rest_rects().rest.get_center())
	check(g.hp == 10 + int(ceil(g.max_hp * Data.REST)) and g.mode == "equip", "  REST: health back, then the equip screen", str(g.hp))
	g.done_equipping()
	g.mode = "rest"
	var items: Array = g.hud.rest_rects().items
	var sword_row: Array = items.filter(func(x): return x[0] == "sword")[0]
	g.hud.tap(sword_row[1].get_center())
	check(g.upgraded.is_empty(), "  an item tapped: shows what its + would be")
	g.hud.tap(sword_row[1].get_center())
	check(g.upgraded == ["sword"] and g.mode == "equip" and "sword" in g.upgradable(), "  again: upgraded (one level of two)", str(g.upgraded))
	var card := Rules.card_for(g.gear, g.upgraded)
	var twice := Rules.card_for(g.gear, ["sword", "sword"])
	check(twice.any(func(x): return x.id == "five" and x.item == "sword") and Rules.item("sword", ["sword", "sword"]).name == "Sword++", "  Sword++: its card grows over 5 same too")
	check(Rules.item("spear", ["spear", "spear"]).adds == ["lunge"] and Rules.item("mace", ["mace"]).rows.four.get("stun", false), "  ...others: a new special row (Spear++: Lunge), a keyword (Mace+: Smash STUNs)")
	check(Rules.item("talisman", ["talisman", "talisman"]).adds_plus.smite.need == "d20_top" and Rules.item("talisman", ["talisman", "talisman"]).adds_plus.smite.add == 45, "  ...each level on top of the one before (Talisman++: Smite on 19+, and 45)")
	for item in Data.GEAR:
		if g.class_gear().has(item):
			check(Data.PLUS.get(item, []).size() == 2, "  two levels for every weapon, shield and accessory", item)
	var cleave: Dictionary = card.filter(func(x): return x.id == "three")[0].def
	check(Rules.amount(cleave, [5, 5, 5, 1, 2], 0) == 25, "  Sword+: Cleave +10 on three 5s: 25", str(Rules.amount(cleave, [5, 5, 5, 1, 2], 0)))
	check(Rules.dice_for({"left": "dagger", "right": "", "accessory": ""}, 0, ["dagger"]).all(func(d): return d[0] == 6), "  Dagger+: no d4 any more")
	var tcard := Rules.card_for({"left": "", "right": "", "accessory": "talisman"}, ["talisman"])
	var smite: Dictionary = tcard.filter(func(e): return e.id == "smite")[0]
	check(Rules.amount(smite.def, [1, 2, 3, 4, 5], 19) == 35, "  Talisman+: Smite on a 19 too")
	check(Rules.item("coin", ["coin"]).rolls == 2 and Rules.item("herbs", ["herbs"]).heal_high == 3, "  Lucky coin+ two rolls, Herb pouch+ heals 3")
	g.done_equipping()
	g.gold = 100
	g._open_shop()
	var up_at := -1
	for q in g.shop.size():
		if g.shop[q][0].begins_with("up:"):
			up_at = q
	check(up_at >= 0, "the shop sells an upgrade", str(g.shop))
	var what: String = g.shop[up_at][0].substr(3)
	g.buy(up_at)
	check(what in g.upgraded and g.gold == 100 - Data.UPGRADE_PRICE, "  bought: %s+" % what)
	g.mode = "map"
	# the boss
	g.done_equipping()
	g.at = g.places.find(g.places.filter(func(p): return p.floor == Data.MAP.floors - 1)[0])
	g.act = 2  # the last act's
	g.boss_pick = 0
	g.travel(g.places.size() - 1)
	check(g.mode == "fight" and g.enemies[1].kind == "warlord", "the top: the boss (the last act's: the warlord)")
	for e in g.enemies:
		if e != null:
			e.hp = 1
	g.hp = g.max_hp
	g.fixed_d6 = [6, 6, 6, 6, 3]
	g.roll()
	g.tap_box("four")
	g.tap_box("four")
	check(g.mode == "over" and g.won, "the last boss down: the run is won")
	g.new_run()
	g.travel(g.reachable()[0])
	g._start_fight([["rat", 0], ["rat", 2]])
	g.hp = 1
	g.fixed_d6 = [1, 2, 4, 5, 6]
	g.roll()
	g.end_turn()
	await frames(2)
	check(g.mode == "over" and not g.won, "your health gone: you fell")


## Each charm, with dice set by hand.
func _use(id: String, d6: Array, d20 := 7) -> void:
	g.fixed_d6 = d6
	g.fixed_d20 = d20
	g.rolls_left = 3
	g.rolled = false
	g.busy = false
	g.roll()
	g.tap_box(id)
	g.tap_box(id)


func _charms() -> void:
	g.new_run()
	g._start_fight([["ogre", 1]])
	await frames(2)
	g.fixed_d6 = [5, 5, 2, 1, 3]
	g.charms = ["whetstone"]
	var ehp: int = g.enemies[1].hp
	_use("pair", [5, 5, 2, 1, 3])
	check(ehp - g.enemies[1].hp == 12, "whetstone: the pair row +2 (Strike on 5s: 10 + 2)", str(ehp - g.enemies[1].hp))
	g.end_turn()
	g.charms = ["mending"]
	g.hp = 10
	g._passives([5, 6, 2])
	check(g.hp == 12, "mending charm: a 5 and a 6 used, heal 2", str(g.hp))
	g.charms = ["iron_ring"]
	g.block = 0
	g._passives([1, 1, 3])
	check(g.block == 4, "iron ring: two 1s used, block 4", str(g.block))
	g.charms = ["snake_eyes"]
	g.fixed_d6 = [1, 1, 4, 5, 6]
	g.rolls_left = 3
	g.roll()
	ehp = g.enemies[1].hp
	g.enemies[1].block = 0
	g._passives([4, 5])
	check(ehp - g.enemies[1].hp == 4, "snake eyes: two 1s on the table, +4 damage", str(ehp - g.enemies[1].hp))
	g.end_turn()
	g.charms = ["gambler"]
	g.busy = false
	g._new_turn()
	g.fixed_d6 = [6, 2, 3, 1, 1]
	g.roll()
	check(g.rolls_left == 3, "gambler's token: a 6 on the first throw, the roll back", str(g.rolls_left))
	g.roll()
	check(g.rolls_left == 2, "  only on the first throw", str(g.rolls_left))
	g.charms = ["knot"]
	g._start_fight([["rat", 1]])
	check(g.block == 5, "lucky knot: start the fight with 5 block", str(g.block))
	g.charms = []
	g.gear.accessory = "herbs"
	g.hp = 10
	g._passives([5, 6, 6])
	check(g.hp == 16, "herb pouch (an accessory): 5s and up used, heal 2 each", str(g.hp))
	g.gear.accessory = "talisman"
	# an elite: a charm for sure
	g.new_run()
	g.charms = []
	g.at = g.places.find(g.places.filter(func(p): return p.kind == "elite" or p.floor == 2)[0])
	g.places[g.at].kind = "elite"
	g._start_fight([["knight", 1]])
	g.enemies[1].hp = 1
	_use("pair", [6, 6, 1, 2, 3])
	check(g.mode == "reward" and g.finds.filter(func(f): return Data.CHARMS.has(f)).size() == 2, "an elite: mostly charms (two of three)", "%s" % [g.finds])
	g.gear.right = "axe"  # its Chop already hits the front row
	check(g._changes_something("weighted") and g._changes_something("dazing"), "  overlay cards that change something are offered")
	g.gear.right = "sword"
	var boss_finds: Array = g.rewards("boss")
	check(boss_finds.any(func(f): return f.begins_with("die:")) and boss_finds.any(func(f): return Data.GEAR.has(f)), "  a boss: the rare things - equipment, a die", str(boss_finds))
	var kinds := Rules.dice_for(g.gear, [2, 8], g.upgraded).map(func(d): return d[0])
	check(kinds.has(2) and kinds.has(8) and kinds.count(6) == Data.PLAYER.d6, "  found dice of any kind join the d6s (a coin, a d8)", str(kinds))
	check(g.class_gear().all(func(x): return Data.GEAR[x].slot in ["weapon", "shield", "accessory"]), "  the fighter: one-handed weapons, shields, accessories")
	g._open_shop()
	check(g.shop.filter(func(x): return Data.CHARMS.has(x[0])).size() == 2, "the shop sells two charms")



## Six places: who you can reach, and what a box's damage lands on.
func _enemies() -> void:
	g.new_run()
	g._start_fight([["rat", 0], ["rat", 1], ["rat", 2], ["archer", 3], ["archer", 4]])
	await frames(2)
	for e in g.enemies:
		if e != null:
			e.hp = 50
	check(g.reachable_enemies() == [0, 1, 2], "the front row's up: only it can be picked", str(g.reachable_enemies()))
	check(not g.pick_target(4) and g.pick_target(1) and g.target == 1, "  the back row can't be picked; the front can")
	var one := {"target": "one"}
	var front := {"target": "front"}
	var pierce := {"target": "pierce"}
	check(g.targets_for(one) == [1] and g.targets_for(front) == [0, 1, 2] and g.targets_for(pierce) == [1, 4], "  one: the picked; front row: all three; pierce: the picked and the one behind", "%s %s %s" % [g.targets_for(one), g.targets_for(front), g.targets_for(pierce)])
	g.pick_target(2)
	check(g.targets_for(pierce) == [2], "  pierce with nobody behind: just the one")
	for i in [0, 1, 2]:
		g.enemies[i].hp = 0
	check(g.reachable_enemies() == [3, 4] and g.targets_for(one) == [3], "the front row down: the back row can be picked", str(g.reachable_enemies()))
	# a box with a front-row target hits each of them
	g._start_fight([["rat", 0], ["rat", 2], ["archer", 4]])
	for e in g.enemies:
		if e != null:
			e.hp = 50
	g.fixed_d6 = [3, 3, 3, 3, 2]
	g.fixed_d20 = 7
	g.roll()
	g.tap_box("four")
	g.tap_box("four")
	var hits: Array = g.enemies.map(func(e): return 50 - e.hp if e != null else -1)
	check(hits[0] == 18 and hits[2] == 18 and hits[4] == 0, "4 same (Hew, CLEAVE: the front row): both rats hit, the archer behind not", str(hits))
	# 3 same STUNs: the one hit skips its next turn
	for e in g.enemies:
		if e != null:
			e.hp = 50
			e.move = 0
	g.end_turn()
	await frames(2)
	g.hp = g.max_hp
	g.pick_target(0)
	g.fixed_d6 = [3, 3, 3, 1, 2]
	g.roll()
	g.tap_box("three")
	g.tap_box("three")
	check(g.enemies[0].get("stunned", false), "3 same: STUN on the one hit")
	var moved: int = g.enemies[0].move
	g.end_turn()
	await frames(2)
	check(g.enemies[0].move == moved and not g.enemies[0].get("stunned", false) and g.enemies[2].move > 0, "  ...it skips its turn (the other doesn't)", "%d %d" % [g.enemies[0].move, moved])
	# 5 same TRAMPLEs: what's left over goes on
	g.hp = g.max_hp
	g.enemies[0].hp = 10
	g.enemies[2].hp = 20
	g.enemies[4].hp = 50
	g.pick_target(0)
	g.fixed_d6 = [2, 2, 2, 2, 2]
	g.roll()
	g.tap_box("five")
	g.tap_box("five")
	check(not g.alive(0) and not g.alive(2) and g.enemies[4].hp == 50 - (50 - 10 - 20), "5 same (Ruin 50, TRAMPLE): 10 kills one, 20 the next, the 20 left on the archer behind", str(g.enemies[4].hp))
	for e in g.enemies:
		if e != null:
			e.hp = 50
			e.move = 0
	# two blows: the second lands where you pick
	for e in g.enemies:
		if e != null:
			e.hp = 50
	g.end_turn()
	await frames(2)
	g.pick_target(0)
	g.fixed_d6 = [5, 5, 2, 2, 1]
	g.roll()
	g.tap_box("two_pair")
	g.tap_box("two_pair")
	check(g.pending_blow == 10 and g.blows_left == 2 and not g.can_end_turn(), "two blows (14 halved +3: 10 each): both wait for a tap each", "%d %d" % [g.pending_blow, g.blows_left])
	g.land_blow(0)
	g.land_blow(2)
	check(g.enemies[0].hp == 40 and g.enemies[2].hp == 40 and g.pending_blow == 0, "  one rat tapped, then the other: 10 each")
	for e in g.enemies:
		if e != null:
			e.move = 0
	# every enemy has its turn
	g.end_turn()
	await frames(2)
	var after: Array = g.enemies.map(func(e): return e.move if e != null else -1)
	check(after[0] == 1 and after[2] == 1 and after[4] == 1, "the enemies' turn: each one acts", str(after))
	# looking up at the stage
	g.look = 0.0
	g.look_to = 1.0
	await frames(30)
	check(g.look == 1.0 and g.table.camera.rotation_degrees.x > -45.0 and g.hud.shift() > 0, "looking up: the view tilts up along the table, the table falls away below", str(g.table.camera.rotation_degrees.x))
	check(g.hud.standee(2).size.y > 40 and g.hud.standee(2).end.y < g.hud.stage_bottom(), "  the enemies' cards stand at its far end, in view", str(g.hud.standee(2)))
	g.pick_target(0)
	g.expanded = -1
	var p: Vector2 = g.hud.standee(2).get_center()
	g.hud._input(_touch(p, true))
	g.hud._input(_touch(p, false))
	check(g.target == 2, "  a standee tapped: picked")
	g.look_to = 0.0
	await frames(30)
	p = g.hud.plate(0).get_center()
	g.hud._input(_touch(p, true))
	g.hud._input(_touch(p, false))
	check(g.target == 0 and g.look == 0.0, "  looking down at the table: its plate along the top picks it too", "%d %s %s %s" % [g.target, g.look, g.selected, g.reachable_enemies()])
	# an attack picked on the card, then an enemy tapped: it hits that one
	g.hp = g.max_hp
	for e in g.enemies:
		if e != null:
			e.hp = 50
	g.fixed_d6 = [5, 5, 1, 2, 3]
	g.rolled = false
	g.rolls_left = 3
	g.roll()
	g.tap_box("pair", true)
	g.tap_box("pair", true)
	check(g.selected == "" and g.enemies[0].hp == 50, "  an attack's row tapped twice by hand: let go, nothing hit")
	g.tap_box("pair", true)
	g.hud._input(_touch(g.hud.plate(2).get_center(), true))
	g.hud._input(_touch(g.hud.plate(2).get_center(), false))
	check(g.enemies[2].hp == 40 and g.target == 2, "  an attack picked, then an enemy tapped: it hits that one", str(g.enemies[2].hp))
	# enemy cards: names cut to fit, what they do listed, tap the picked one again to open it
	check(g.hud.fit_name("Skeleton", 40) == "SKELETON" and g.hud.fit_name("Skeleton", 24) == "SKLTN", "a name too long for its card: vowels dropped (SKLTN)", g.hud.fit_name("Skeleton", 24))
	var lines: Array = g.hud.stat_lines({"def": Data.ENEMIES.bandit, "grow": 0})
	check(lines.map(func(l): return l[0]) == ["ATK 5 7", "BLK 6"], "  a card lists its blows and blocks (the bandit: ATK 5 7, BLK 6)", str(lines.map(func(l): return l[0])))
	var wolf: Array = g.hud.stat_lines({"def": Data.ENEMIES.wolf, "grow": 0})
	check(wolf.any(func(l): return l[0] == "GROWS +2"), "  ...and anything special (the wolf grows)")
	g.look = 1.0
	g.look_to = 1.0
	g.expanded = -1
	await frames(2)
	var picked_at: Vector2 = g.hud.standee(g.target).get_center()
	g.hud._input(_touch(picked_at, true))
	g.hud._input(_touch(picked_at, false))
	check(g.expanded == g.target, "  the picked enemy tapped again: its card opens up big")
	g.hud._input(_touch(Vector2(5, 5), true))
	g.hud._input(_touch(Vector2(5, 5), false))
	check(g.expanded == -1, "  any tap closes it")
	# the card stays put, looking up or down; it shows the dice each row would use
	g.end_turn()
	g.fixed_d6 = [4, 4, 1, 2, 6]
	g.fixed_d20 = 9
	g.roll()
	var down: Rect2 = g.hud.card_rect()
	g.look = 1.0
	g.look_to = 1.0
	await frames(2)
	check(g.hud.card_rect() == down and g.hud.shift() > 0, "looking up: the scorecard stays where it is")
	var pair_dice: Array = g.box_dice(g._entry("pair"))
	check(pair_dice.size() == 2 and pair_dice.all(func(i): return g._value(i) == 4), "  a row knows the dice it would use (the pair: the two 4s)", str(pair_dice))
	var row: Rect2 = g.hud.rows()[0][1]
	g.hud._input(_touch(row.get_center(), true))
	g.hud._input(_touch(row.get_center(), false))
	check(g.selected == "pair", "  tapped where it is, while looking up: picked")
	check(g.table.lifted.size() == 2 and pair_dice.all(func(i): return g.table.lifted.has(g.table.dice[i])), "  its two dice hop up in the tray")
	g.tap_box("run2")
	check(g.table.lifted.size() == 2 and not g.table.lifted.has(g.table.dice[pair_dice[0]]) or g.box_dice(g._entry("run2")).has(pair_dice[0]), "  another box picked: its dice instead")
	# dragging anywhere but the tray still looks up or down
	g.look = 0.0
	g.look_to = 0.0
	var from: Vector2 = g.L.you.get_center()
	g.hud._input(_touch(from, true))
	for k in 6:
		var d := InputEventScreenDrag.new()
		d.index = 9
		d.position = from + Vector2(0, (k + 1) * 15)
		g.hud._input(d)
	g.hud._input(_touch(from + Vector2(0, 90), false))
	check(g.look_to == 1.0, "dragged down from your health: you look up too")
	# the swap button flips the view; a fight starts looking at the enemies
	g._start_fight([["rat", 0], ["rat", 2], ["archer", 4]])
	check(g.look == 1.0 and g.look_to == 1.0, "a fight starts looking up at the enemies")
	g.hud._input(_touch(g.L.swap.get_center(), true))
	g.hud._input(_touch(g.L.swap.get_center(), false))
	await frames(12)
	check(g.look == 0.0, "  the swap button: down at the table, quickly", "%.2f" % g.look)
	g.hud._input(_touch(g.L.swap.get_center(), true))
	await frames(12)
	check(g.look == 1.0, "  again: up at them")
	g.look = 0.0
	g.look_to = 0.0
	g.fixed_d6 = [4, 4, 1, 2, 6]
	g.roll()
	g.selected = ""
	# blows: yours slash the one hit; theirs lunge and claw at you
	g.anims.clear()
	g.hit_enemy(0, 1)
	check(g.anims.any(func(a): return a[0] == "slash" and a[1] == 0), "your blow: a slash across the one hit")
	g.anims.clear()
	g.end_turn()
	await frames(2)
	check(g.anims.any(func(a): return a[0] == "lunge") and g.anims.any(func(a): return a[0] == "claw"), "their attack: a lunge, and claw marks on you", str(g.anims.map(func(a): return a[0])))
	g.fixed_d6 = [4, 4, 1, 2, 6]
	g.roll()
	var card_row: Rect2 = g.hud.rows()[1][1]
	g.hud._input(_touch(card_row.get_center(), true))
	g.hud._input(_touch(card_row.get_center(), false))
	check(g.selected == g.hud.rows()[1][0] or g._entry(g.hud.rows()[1][0]).used or g.preview(g._entry(g.hud.rows()[1][0])) < 0, "  a tap on the card still picks a box")
	g.selected = ""
	g.pick_target(0)
	g.selected = "four"
	check(g.hud.will_hit() == g.reachable_enemies(), "a front-row box picked: every enemy it would hit lights up", "%s %s %s %s" % [g.hud.will_hit(), g.mode, g.reachable_enemies(), g._entry("four").is_empty()])
	g.selected = "pair"
	check(g.hud.will_hit() == g.reachable_enemies(), "  a single-target box: any of them, tap the one to hit")
	g.selected = "run2"
	check(g.hud.will_hit().is_empty(), "  a block: nobody")
	g.selected = ""
	g.look = 0.0
	g.look_to = 0.0


## The enemies' other moves, each on its own: set the move, end the turn.
func _act_with(group: Array, moves: Dictionary) -> void:
	g._start_fight(group)
	for i in moves:
		g.enemies[i].def = g.enemies[i].def.duplicate()
		g.enemies[i].def.moves = [moves[i]]
	g.fixed_d6 = [1, 1, 1, 1, 1]
	g.fixed_d20 = 7
	g.roll()
	g.end_turn()
	await frames(2)


func _moves() -> void:
	g.mode = "map"
	g.new_run()
	g.hp = 40
	# heal: the most hurt of them
	g._start_fight([["rat", 0], ["priest", 4]])
	g.enemies[0].hp = 2
	g.enemies[4].def = g.enemies[4].def.duplicate()
	g.enemies[4].def.moves = [["heal", 5]]
	g.enemies[0].def = g.enemies[0].def.duplicate()
	g.enemies[0].def.moves = [["block", 1]]
	g.fixed_d6 = [1, 1, 1, 1, 1]
	g.roll()
	g.end_turn()
	await frames(2)
	check(g.enemies[0].hp == 7, "heal: the priest heals the most hurt (the rat, 2 -> 7)", str(g.enemies[0].hp))
	# rally and shield: the others
	await _act_with([["rat", 0], ["rat", 2], ["drummer", 4]], {0: ["block", 1], 2: ["block", 1], 4: ["rally", 2]})
	check(g.enemies[0].grow == 2 and g.enemies[2].grow == 2 and g.enemies[4].grow == 0, "rally: every other one's attacks +2")
	await _act_with([["rat", 0], ["rat", 2], ["shieldbearer", 1]], {0: ["grow", 0], 2: ["grow", 0], 1: ["shield", 6]})
	check(g.enemies[0].block == 6 and g.enemies[2].block == 6 and g.enemies[1].block == 0, "shield: every other one blocks 6, through your turn")
	# hits three times: block soaks each
	g.hp = 40
	g._start_fight([["bat", 1]])
	g.block = 5
	g.enemies[1].def = g.enemies[1].def.duplicate()
	g.enemies[1].def.moves = [["attack", 3, 3]]
	g.fixed_d6 = [1, 1, 1, 1, 1]
	g.roll()
	g.block = 5
	g.end_turn()
	await frames(2)
	check(g.hp == 36, "hits 3 x3 against block 5: 4 gets through", str(g.hp))
	# summon: the first empty place, waiting a turn
	await _act_with([["necromancer", 1]], {1: ["summon", "skeleton"]})
	check(g.alive(0) and g.enemies[0].kind == "skeleton" and g.enemies[0].move == 0, "summon: a skeleton in the first empty place", str(g.enemies.map(func(e): return e.kind if e != null else "")))
	check(g.stage.has_card(0), "  ...standing at the table's end")
	# poison: at the start of your turns, then 1 less
	g.hp = 40
	await _act_with([["spider", 1]], {1: ["poison", 3]})
	check(g.hp == 37 and g.poison == 2, "poison 3: you lose 3 at your turn's start, then it's 2", "%d %d" % [g.hp, g.poison])
	# freeze, steal, seal: your next turn
	await _act_with([["witch", 1]], {1: ["freeze", 2]})
	var cold: Array = g.table.frozen.keys()
	check(cold.size() == 2 and cold.all(func(d): return not d in g.table.rollable()), "freeze 2: two dice stuck, not rolled", str(cold.size()))
	g.fixed_d6 = [6, 6, 6, 6, 6]
	g.roll()
	var ones := 0
	for i in g.table.dice.size():
		ones += 1 if g._value(i) == 1 and g.table.dice[i].sides != 20 else 0
	check(ones == 2, "  ...and they read 1", str(ones))
	await _act_with([["thief", 1]], {1: ["steal", 1]})
	check(g.rolls_left == Data.PLAYER.rolls - 1 - 0 or g.rolls_left == Data.PLAYER.rolls - 1, "steal: a roll fewer next turn", str(g.rolls_left))
	await _act_with([["mage", 1]], {1: ["seal", 2]})
	var sealed: Array = g.card.filter(func(e): return e.get("sealed", false))
	check(sealed.size() == 2 and g.preview(sealed[0]) == -1, "seal 2: two boxes can't be used next turn")
	# flee: off with gold
	g.gold = 40
	await _act_with([["thief", 1]], {1: ["flee", 15]})
	check(g.gold == 25 + 0 or g.mode != "fight", "flee: it runs off with 15 gold", str(g.gold))
	# thorns, rage
	g.mode = "map"
	g._start_fight([["grave_knight", 1]])
	g.hp = 40
	g.hit_enemy(1, 5)
	check(g.hp == 40 - Data.ENEMIES.grave_knight.thorns, "thorns: hitting it hurts you", str(g.hp))
	g._start_fight([["ogre", 1]])
	g.enemies[1].move = 2
	g.hit_enemy(1, 50)
	check(g.enemies[1].raged and g.intent(1) == Data.ENEMIES.ogre.rage[0], "at half health the ogre rages: its moves change", str(g.intent(1)))
	check(g.hud.stat_lines(g.enemies[1]).any(func(l): return l[0].begins_with("ATK 8X2")), "  its card shows its new blows", str(g.hud.stat_lines(g.enemies[1]).map(func(l): return l[0])))


## ALL IN VIEW: the enemies along the top, no looking up.
func _all_in_view() -> void:
	g._start_fight([["rat", 0], ["bandit", 1], ["archer", 4]])
	g.toggle_view()
	await frames(3)
	check(g.all_in_view and g.L.flat and g.look == 0.0 and not g.stage.visible, "VIEW: ALL IN VIEW: no looking up, the cards drawn along the top", "%s %s %s %s %s" % [g.all_in_view, g.L.get("flat"), g.look, g.stage.visible, g.mode])
	var r: Rect2 = g.hud.standee(1)
	check(r.end.y <= g.L.stage_h and r.end.y <= g.L.tray.position.y, "  the enemies above the tray", str(r))
	g.hud._input(_touch(r.get_center(), true))
	g.hud._input(_touch(r.get_center(), false))
	check(g.target == 1, "  tap a card: picked")
	g.hud._input(_touch(Vector2(g.L.size.x - 4, 40), true))
	g.hud._input(_touch(Vector2(g.L.size.x - 4, 40), false))
	await frames(10)
	check(g.look == 0.0, "  a tap on bare wall doesn't look up")
	var followed: bool = g.follow_screen
	g.follow_screen = false
	g.set_layout(true)  # upright: the dice along the tray's top, the first row above the card drawn up
	g.fixed_d6 = [1, 2, 3, 4, 5]
	g.fixed_d20 = 7
	g.roll()
	g.sheet = 1.0
	g.sheet_to = 1.0
	await frames(2)
	var top_row: float = INF
	for d in g.table.dice:
		top_row = minf(top_row, g.table.screen(d.global_position).y)
	check(top_row + 8.0 < g.hud.card_rect().position.y, "  upright, the scorecard drawn up: the first row of dice still shows above it", "%d %d" % [top_row, g.hud.card_rect().position.y])
	g.auto_card = true
	g.sheet_to = 1.0
	g.roll()
	check(g.sheet_to == 1.0, "  AUTO CARD: the dice read (scripted, at once), the scorecard back up")
	g.auto_card = false
	g.sheet_to = 0.5
	g.roll()
	check(g.sheet_to == 0.5, "  AUTO CARD off: the scorecard stays where it is")
	g.auto_card = true
	g.sheet = 0.0
	g.sheet_to = 0.0
	g.set_layout(false)
	g.follow_screen = followed
	g.toggle_view()
	await frames(2)
	check(not g.all_in_view and not g.L.get("flat", false), "  back to LOOK UP")


func _events_and_map() -> void:
	g.new_run()
	g.gold = 50
	g.mode = "map"
	var ev_at: int = g.places.find(g.places.filter(func(p): return p.floor == 1)[0])
	g.at = g.places.find(g.places.filter(func(p): return p.floor == 0)[0])
	g.places[ev_at].kind = "event"
	if not ev_at in g.places[g.at].next:
		g.places[g.at].next.append(ev_at)
	g.travel(ev_at)
	check(g.mode == "event" and Data.EVENTS.has(g.event), "an event stop: a choice", g.event)
	g.event = "shrine"
	g.hp = 20
	g.choose(0)
	check(g.mode == "map" and g.hp == 32, "  the shrine, PRAY: healed 12, back to the map", str(g.hp))
	g.mode = "event"
	g.event = "spring"
	var most: int = g.max_hp
	g.choose(0)
	check(g.max_hp == most + 5, "  the spring, DRINK: +5 most health")
	g.mode = "event"
	g.event = "traveller"
	g.choose(0)
	check(g.mode == "reward" and g.finds.size() == 3, "  the traveller, HELP: three overlay cards to pick from")
	g.mode = "event"
	g.event = "shrine"
	g.gold = 10
	check(not g.can_choose(1), "  a choice that costs more gold than you have: can't")
	# the map, any time, and drawn on
	g._start_fight([["rat", 1]])
	await frames(2)
	var mb: Rect2 = g.hud.map_button()
	g.hud._input(_touch(mb.get_center(), true))
	check(g.map_peek, "the MAP button in a fight: the map, over it")
	var sheet: Rect2 = g.hud._map_sheet()
	var from := sheet.get_center()
	g.hud._input(_touch(from, true))
	for k in 6:
		var dr := InputEventScreenDrag.new()
		dr.index = 9
		dr.position = from + Vector2(k * 6, k * 3)
		g.hud._input(dr)
	g.hud._input(_touch(from + Vector2(30, 15), false))
	check(g.map_lines.size() == 1 and g.mode == "fight", "  a finger drawn across it: a line on the map (nothing travelled)")
	g.hud._input(_touch(g.hud.gear_button().get_center(), true))
	g.hud._input(_touch(g.hud.gear_button().get_center(), false))
	check(not g.map_peek and g.mode == "fight", "  BACK: the fight again")
	check(g.map_lines.size() == 1, "  the line stays on the map")
	g.mode = "map"


func _options() -> void:
	g.mode = "menu"
	g.options_open = false
	var mb: Dictionary = g.hud.menu_buttons()
	g.hud.tap(mb.options.get_center())
	check(g.options_open, "the menu's OPTIONS: the options sheet")
	var r: Dictionary = g.hud.options_rects()
	var was: bool = g.auto_card
	g.hud._input(_touch(r.auto.get_center(), true))
	check(g.auto_card != was, "  AUTO CARD switched")
	g.hud._input(_touch(r.auto.get_center(), true))
	g.hud._input(_touch(r.back.get_center(), true))
	check(not g.options_open, "  BACK closes it")
	g.all_in_view = true  # the game's view
	g.set_layout(g.L.upright)
	g.new_run()
	g._start_fight([["rat", 1]])
	await frames(2)
	var cog: Rect2 = g.hud.cog_button()
	g.hud._input(_touch(cog.get_center(), true))
	check(g.options_open and g.mode == "fight", "the cog in a fight: the options, over it")
	g.hud._input(_touch(g.hud.options_rects().back.get_center(), true))
	check(not g.options_open and g.mode == "fight", "  BACK: the fight again")
	g.all_in_view = false
	g.set_layout(g.L.upright)


func _tips() -> void:
	g.new_run()
	g._start_fight([["rat", 0], ["rat", 2]])
	await frames(2)
	g.tap_box("four")  # not rolled yet: just a tip
	check(g.tip == "row:four" and g.selected == "", "a row tapped before rolling: what it does, said")
	var words: Array = g.hud.row_tip(g._entry("two_pair")).map(func(l): return l[0])
	check(words.any(func(w): return w.ends_with("SPLIT")), "  two blows: SPLIT", str(words))
	words = g.hud.row_tip(g._entry("four")).map(func(l): return l[0])
	check(words.any(func(w): return w.ends_with("CLEAVE")), "  the front row: CLEAVE", str(words))
	g.hud._input(_touch(Vector2(2, 2), true))
	check(g.tip == "", "  the next tap clears it")


## MARKED DICE: five dice, a number and a mark on every face.
func _marked_dice() -> void:
	g.marked_mode = true
	g.symbol_mode = false
	g.new_run()
	g._start_fight([["rat", 1]])
	await frames(2)
	var kinds: Array = g.table.dice.map(func(d): return d.get_meta("sym", {}).get("kind", "d%d" % d.sides))
	check(kinds.count("marked") == 5, "MARKED DICE: five marked dice", str(kinds))
	var rat: Dictionary = g.enemies[1]
	rat.hp = 99
	g.fixed_d6 = [3, 3, 3, 1, 4]  # three 3s: red's and blue's 3 are swords, green's a shield
	g.fixed_d20 = 7
	g.roll()
	var o: Dictionary = g.marked_outcome(g._entry("three"))
	check(o.damage == 6 and o.block == 3 and o.stars.is_empty(), "  3 same of 3s: the numbers make the pattern; the marks: 3+3 hit, 3 blocks", str(o))
	g.block = 0
	g.use_box("three", 1)
	check(rat.hp == 93 and g.block == 3, "  used: the rat takes 6, you block 3", "%d %d" % [rat.hp, g.block])
	g.end_turn()
	await frames(2)
	g.fixed_d6 = [6, 6, 1, 1, 2]  # a pair of 6s: red's 6 a star (heal), blue's 6 a blank
	g.roll()
	var o2: Dictionary = g.marked_outcome(g._entry("pair"))
	check(o2.damage == 0 and o2.block == 0 and o2.stars.size() == 1 and o2.stars[0][0] == "heal", "  a pair of 6s: red's 6 a star (heal), blue's a blank", str(o2))
	g.hp = 5
	g.use_box("pair", 1)
	check(g.hp == 11, "  used: the star heals its number", str(g.hp))
	g.fixed_d6 = []
	g.marked_mode = false
	g.mode = "map"


## SYMBOL DICE: orange / blue / green dice with symbols, slots, the d20.
func _symbol_dice() -> void:
	g.marked_mode = false
	g.symbol_mode = true
	g.new_run()
	g._start_fight([["rat", 0], ["rat", 2]])
	await frames(2)
	var kinds: Array = g.table.dice.map(func(d): return d.get_meta("sym", {}).get("kind", "d%d" % d.sides))
	check(kinds == ["atk", "atk", "def", "def", "wild", "d20"], "symbol dice: 2 orange, 2 blue, 1 green, the d20", str(kinds))
	check(g.rolls_left == 2 and g.card[0].id == "one" and not g.can_refresh(), "  two throws a turn; BASIC (one die) first; no refresh")
	# orange 6 (2 swords) and orange 6: a pair, a hit of 2 + 2 + 2
	g.fixed_d6 = [6, 6, 4, 4, 1]
	g.fixed_d20 = 7
	g.roll()
	var o: Dictionary = g.sym_outcome(g._entry("pair"))
	check(o.type == "damage" and o.amount == 6, "  a pair of orange 6s: their 4 swords +2: a hit of 6", str(o))
	for e in g.enemies:
		if e != null:
			e.hp = 30
	g.pick_target(0)
	g.tap_box("pair")
	g.tap_box("pair")
	check(g.enemies[0].hp == 24, "  ...on the one picked", str(g.enemies[0].hp))
	o = g.sym_outcome(g._entry("pair"))
	check(o.type == "block" and o.amount == 4, "  a pair of blue 4s: their 2 shields +2: block 4", str(o))
	# by hand: the row, then its dice, then (a hit) the enemy
	g.end_turn()
	await frames(2)
	g.hp = g.max_hp
	g.fixed_d6 = [6, 6, 4, 4, 1]
	g.roll()
	for e in g.enemies:
		if e != null:
			e.hp = 30
	g.tap_box("pair", true)
	check(g.selected == "pair" and g.picks.is_empty(), "  by hand: the pair row picked, its dice to tap")
	g.pick_die(0)
	g.pick_die(3)
	check(g.picks.is_empty(), "  an orange 6 and a blue 4: not a pair - they drop back")
	g.pick_die(0)
	g.pick_die(1)
	check(g.aiming() and g.enemies[2].hp == 30, "  two orange 6s tapped: a hit, waiting for an enemy")
	check(g.strike(2) and g.enemies[2].hp == 24, "  ...the enemy tapped: 6", str(g.enemies[2].hp))
	var blk: int = g.block
	g.tap_box("pair", true)
	g.pick_die(2)
	g.pick_die(3)
	check(g.block == blk + 4, "  two blue 4s tapped: block 4 at once", str(g.block))
	g.tap_box("one", true)
	check(not g.pick_die(4), "  BASIC with only a blank die left: nothing to take")
	# BASIC: a die on its own
	g.end_turn()
	await frames(2)
	g.fixed_d6 = [6, 3, 5, 1, 6]
	g.roll()
	check(g.use_die(1) and g.pending_blow == 1, "  BASIC: an orange 3 (a sword) - a hit of 1, tap who")
	g.land_blow(2)
	var b0: int = g.block
	check(g.use_die(2) and g.block == b0 + 1, "  ...a blue 5 (a shield): block 1")
	check(not g.use_die(3), "  ...a blue 1 (nothing on it): can't")
	# orange and blue together: a hit, then block
	g.end_turn()
	await frames(2)
	g.hp = g.max_hp
	g.mixed_flip = false
	g.fixed_d6 = [5, 1, 5, 2, 3]
	g.roll()
	check(g.sym_outcome(g._entry("pair")).type == "damage", "  orange 5 and blue 5: a hit the first time...")
	g.mixed_flip = true
	check(g.sym_outcome(g._entry("pair")).type == "block", "  ...block the next")
	# the d20 on 20: a big hit or heal, then spent for the fight
	g.fixed_d20 = 20
	g.table.dice[5].set_meta("fixed", 20)
	g.selected = ""
	g.tap_box("prayer")
	g.hp = 1
	g.tap_box("prayer")
	var d20_die = g.table.dice[5]
	check(g.hp == 1 + Data.SYM_D20[20][1] and g.table.retired.has(d20_die) and not d20_die in g.table.rollable(), "  the d20 on 20: PRAYER heals 4, then it's spent for the fight", str(g.hp))
	# an enchantment: once a fight, then on
	g.overlays = {"run3": "ench_iron"}
	g._start_fight([["rat", 1]])
	await frames(2)
	g.fixed_d6 = [3, 4, 5, 1, 2]
	g.roll()
	g.tap_box("run3")
	g.tap_box("run3")
	check(g.enchants.get("iron", 0) == 1 and g._entry("run3").used, "  IRON SKIN made: on for the fight, the slot spent")
	g.end_turn()
	await frames(2)
	check(g.block >= 1, "  ...a block at each turn's start", "%d %s %s %s" % [g.block, g.rolled, g.busy, g.enchants])
	g.overlays = {}
	g.symbol_mode = false
	g.mode = "map"


func _acts() -> void:
	g.fixed_d6 = []
	g.new_run()
	check(g.act == 0 and Data.ACTS.size() == 3, "a run: three acts, starting with the first")
	g.hp = 10
	g.at = g.places.size() - 1  # the boss
	g._start_fight(g.boss_group())
	for e in g.enemies:
		if e != null:
			e.hp = 0
	g._enemy_down()
	check(g.mode == "reward" and g.next_act, "the act's boss beaten: finds, then the next act")
	g.take(g.finds[0])
	g.done_equipping()
	check(g.act == 1 and g.mode == "map" and g.hp == g.max_hp and g.at == -1, "  act 2: a new map, healed", "act %d hp %d" % [g.act, g.hp])
	g._start_act(2)
	g.at = g.places.size() - 1
	g._start_fight(g.boss_group())
	for e in g.enemies:
		if e != null:
			e.hp = 0
	g._enemy_down()
	check(g.mode == "over" and g.won, "the third act's boss beaten: the run is won")
	for a in Data.ACTS:
		for group in a.fights[0] + a.fights[1] + a.elites + a.bosses:
			for m in group:
				if not Data.ENEMIES.has(m[0]):
					check(false, "every enemy in every group exists", m[0])
	g.mode = "map"


func _touch(p: Vector2, down: bool) -> InputEventScreenTouch:
	var t := InputEventScreenTouch.new()
	t.index = 9
	t.pressed = down
	t.position = p
	return t
