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
	check(g.mode == "menu", "it opens on the menu")
	_rules()
	await _physics_roll()
	await _turns()
	await _keep()
	await _finds_and_end()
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
	check(Rules.amount(Data.BOXES.slash, [5, 5, 1, 2, 3], 0) == 12, "Slash on a pair of 5s: 10 + 2")
	check(Rules.amount(Data.BOXES.block, [1, 2, 6, 3, 5], 0) == 12, "Block on 1, 2, 3: twice 6")


## The real thing: physical dice thrown, settled, read and lined up.
func _physics_roll() -> void:
	g.new_run()
	await frames(5)
	g.roll()
	var t := 0
	while not g.rolled and t < 600:
		await physics_frame
		t += 1
	var vals: Array = g.d6()
	check(g.rolled and vals.size() == 5 and vals.all(func(v): return v >= 1 and v <= 6), "the dice thrown, settled and read", "%s d20 %d in %d frames" % [vals, g.d20(), t])
	check(g.d20() >= 1 and g.d20() <= 20, "  and the talisman's d20")
	var faced := true
	for d in g.table.dice:
		faced = faced and d.value_facing(Vector3.UP) == d.read_value()
	check(faced, "  lined up, each result facing the camera")
	check(g.rolls_left == Data.PLAYER.rolls - 1, "  a roll used")


func _turns() -> void:
	g.new_run()
	await frames(2)
	g.fixed_d6 = [5, 5, 2, 1, 3]
	g.fixed_d20 = 7
	var ehp: int = g.enemy.hp
	g.tap_box("slash")
	check(g.selected == "", "no box before rolling")
	g.roll()
	g.tap_box("slash")
	check(g.selected == "slash" and g.enemy.hp == ehp, "a box tapped: picked, not used yet")
	g.tap_box("slash")
	check(g.enemy.hp == ehp - 12, "  again: used - Slash on two 5s hits for 12", str(ehp - g.enemy.hp))
	check(g._entry("slash").used, "  crossed out")
	var m: Array = g.enemy.def.moves[0]
	check(g.hp == Data.PLAYER.hp - m[1], "the rat bites as it showed", str(g.hp))
	check(g.rolls_left == Data.PLAYER.rolls and not g.rolled, "a new turn: rolls back, roll first")
	g.roll()
	g.tap_box("block")
	g.tap_box("block")
	check(g.block == 0 or g.hp == Data.PLAYER.hp - m[1] - maxi(0, g.enemy.def.moves[1][1] - 12), "Block (1, 2, 3 = 12) soaks the next bite", str(g.hp))
	g.roll()
	g.tap_box("ruin")
	g.tap_box("ruin")
	check(g._entry("ruin").used and g._entry("ruin").wrote == 0, "a box that doesn't fit: crossed out for nothing")
	# fill the rest of the card: it comes back fresh
	g.hp = 999
	for e in g.card.duplicate():
		if not e.used:
			g.roll()
			g.tap_box(e.id)
			g.tap_box(e.id)
			if g.mode != "fight":
				break
	check(g.mode != "fight" or g.card.all(func(x): return not x.used), "every box crossed out: a fresh card")


func _keep() -> void:
	g.new_run()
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
	check(g.hud.rows().size() == g.card.size(), "the card shows every box")


## Held upright: everything laid out for a tall screen; dice still roll in the tray.
func _upright() -> void:
	g.fixed_d6 = []
	g.follow_screen = false
	g.new_run()
	g.set_layout(true)
	await frames(3)
	check(Vector2(root.content_scale_size) == Vector2(216, 384), "upright: a 216x384 screen")
	var inside := true
	for r in g.hud.rows():
		inside = inside and g.L.card.encloses(r[1])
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
	var before: String = g.rotation
	g.next_rotation()
	check(g.rotation != before, "the ROTATION button: %s -> %s" % [before, g.rotation])
	while g.rotation != "auto":
		g.next_rotation()


func _finds_and_end() -> void:
	g.new_run()
	await frames(2)
	g.fixed_d6 = [6, 6, 6, 6, 6]
	g.fixed_d20 = 20
	g.enemy.hp = 1
	g.roll()
	g.tap_box("slash")
	g.tap_box("slash")
	check(g.mode == "reward" and g.finds.size() == 3, "an enemy down: three finds to pick from", str(g.finds))
	var f: String = g.finds[0]
	g.take(f)
	check(g.mode == "fight" and g.fight_i == 1 and (f == "rest" or g.gear.has(f)), "  one taken, on to the next fight", f)
	if f != "rest" and f != "coin" and f != "die":
		var boxes: Array = Data.GEAR[f].boxes
		check(g._entry(boxes[0]).has("id"), "  its boxes are on the card")
	g.fight_i = Data.RUN.size() - 1
	g._start_fight()
	g.enemy.hp = 1
	g.roll()
	g.tap_box("smite")
	g.tap_box("smite")
	check(g.mode == "over" and g.won, "the boss down: the run is won")
	g.new_run()
	g.hp = 1
	g.fixed_d6 = [1, 2, 4, 5, 6]
	g.roll()
	g.tap_box("ruin")
	g.tap_box("ruin")
	await frames(2)
	check(g.mode == "over" and not g.won, "your health gone: you fell")
