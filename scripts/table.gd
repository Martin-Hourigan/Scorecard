extends Node3D
## The table, seen from straight above (an orthographic camera, so a pixel of
## the screen is always the same patch of table) - or, looking up, tilted to
## look along it at the enemies standing at its far end: dark wood, a felt
## tray the dice are thrown into, and below it a narrow shelf where kept dice
## wait. The dice are real physics; once they settle each is read and lined up
## facing the camera.

const PPU := 18.0  # screen pixels per world unit
const SETTLE_TIME := 0.2  # s every die has lain still (and at rest: _resting) before they're read
const ROLL_TIMEOUT := 6.0
const DAMP := [0.6, 0.8]  # linear, angular: tumbling freely
const DAMP_LATE := [4.0, 4.0]  # after LATE s: slowed (and done bouncing: Die.settle), but free to tip over off an edge
const LATE := 1.1
const CALL_IT := 3.2  # s: anything still creeping by now is read where it lies
const REST_PAUSE := 0.5  # s the dice lie where they landed before lining up
const LOOK_PITCH := -24.0  # degrees below level, looking up along the table
const DOWN := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))  # the camera looking straight down: dice show their results to it
const SfxScript = preload("res://scripts/sfx.gd")

signal settled

var camera: Camera3D
var sfx  # the dice sounds
var dice: Array = []  # Die nodes, d6s first then the d20
var kept := {}  # die -> true while kept on the shelf
var spent := {}  # die -> true once used this turn (on the shelf, dimmed)
var lifted := {}  # die -> true: the box picked on the card would use it (it hops up, tinted)
var retired := {}  # die -> true: spent for the whole fight (a symbol mode d20 once used)
var frozen := {}  # die -> true: stuck on 1 this turn (on the shelf, icy)
var state := "idle"  # idle, rolling, lining
var _still := 0.0
var _roll_t := 0.0
var _seq := 0
var order: Array = []  # die indices, in the order they sit along the row
var _line_tw: Tween
var TRAY := Rect2()  # where the dice roll (screen px), from the layout
var SHELF := Rect2()  # where kept dice wait
var dice_top := false  # line the dice up along the tray's top (else its middle)
var _layout_tray := Rect2()  # ...as the layout has them, before the shelf grows
var _layout_shelf := Rect2()
var _half := Vector2(192, 108)  # the middle of the screen
var _areas: Node3D  # the tray and shelf (rebuilt when the phone turns)
var _felt_mat: Material
var _shelf_mat: Material
var _rim_mat: Material
var look := 0.0  # 0 looking down at the tray, 1 up at the enemies
var look_aim := Vector3.ZERO  # the point in the middle of the screen, looking up
var _aim := Vector3.ZERO  # ...and now


## Screen pixel -> point on the table top (y 0).
func world(p: Vector2) -> Vector3:
	return Vector3((p.x - _half.x) / PPU, 0.0, (p.y - _half.y) / PPU)


## World point -> screen pixel, however far the view is tilted.
func screen(w: Vector3) -> Vector2:
	if camera == null:
		return Vector2(_half.x + w.x * PPU, _half.y + w.z * PPU)
	var d := w - _aim
	return Vector2(_half.x + d.x * PPU, _half.y - d.dot(camera.basis.y) * PPU)


func build(layout: Dictionary) -> void:
	sfx = SfxScript.new()
	add_child(sfx)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position = Vector3(0, 40, 0)
	camera.rotation_degrees = Vector3(-90, 0, 0)  # looking down; screen up is -z
	camera.far = 100.0
	add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-70, -135, 0)  # from the top left: shadows fall down and right
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.04, 0.035)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.7, 0.65)
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var table_mat := PixelTex.material(PixelTex.wood(Color(0.3, 0.19, 0.12), 3), "world")
	_felt_mat = PixelTex.material(PixelTex.felt(), "world")
	_shelf_mat = PixelTex.material(PixelTex.felt(), "world")
	_shelf_mat.albedo_color = Color(0.75, 0.75, 0.75)
	_rim_mat = PixelTex.material(PixelTex.wood_grain(Color(0.45, 0.3, 0.18), 5), "world")
	_box(self, Vector3(0, -0.6, 0), Vector3(60, 1.0, 60), table_mat, true)
	set_layout(layout)


## The phone turned (or the start): the camera to the new screen, the tray
## and shelf where the layout puts them, the dice back in their places.
func set_layout(layout: Dictionary) -> void:
	_half = Vector2(layout.size) * 0.5
	camera.size = layout.size.y / PPU
	_layout_tray = layout.tray
	dice_top = layout.get("dice_top", false)
	_layout_shelf = layout.shelf
	TRAY = Rect2()  # rebuilt below, at the size the shelf needs
	_fit_areas()
	if dice.is_empty():
		return
	if state == "rolling":  # turned mid-throw: read them where they are
		_seq += 1
		for d in dice:
			if not kept.has(d):
				d.hold()
		state = "idle"
		line_up(0.0)
		settled.emit()
	else:
		line_up(0.0)


## The shelf a row taller for every row of kept dice past the first, the tray
## that much shorter (its bottom edge moves up); both rebuilt when that changes.
func _fit_areas() -> void:
	var on: Array = []
	for k in order:
		if k < dice.size() and _on_shelf(dice[k]):
			on.append(k)
	var more := _rows(on, _layout_shelf.size.x - 6.0).size() - 1
	var extra := more * ROW_STEP + (4.0 if more > 0 else 0.0)  # a little more room: the d20 is bigger
	var tray := Rect2(_layout_tray.position, _layout_tray.size - Vector2(0, extra))
	if tray == TRAY:
		return
	TRAY = tray
	SHELF = Rect2(_layout_shelf.position - Vector2(0, extra), _layout_shelf.size + Vector2(0, extra))
	if _areas != null:
		_areas.free()
	_areas = Node3D.new()
	add_child(_areas)
	_area(TRAY, _felt_mat, true)
	_area(SHELF, _shelf_mat, false)


## A sunken felt area with a wooden rim; the tray also gets walls up to a lid
## so no die leaves it.
func _area(r: Rect2, mat: Material, walls: bool) -> void:
	var a := world(r.position)
	var b := world(r.end)
	var c := (a + b) * 0.5
	var size := b - a
	var t := 0.35
	var p := _areas
	_box(p, Vector3(c.x, -0.08, c.z), Vector3(size.x, 0.16, size.z), mat, true)
	for s in [-1, 1]:
		_box(p, Vector3(c.x + s * (size.x * 0.5 + t * 0.5), 0.3, c.z), Vector3(t, 0.6, size.z + t * 2), _rim_mat, true).set_meta("rim", true)
		_box(p, Vector3(c.x, 0.3, c.z + s * (size.z * 0.5 + t * 0.5)), Vector3(size.x, 0.6, t), _rim_mat, true).set_meta("rim", true)
	if walls:
		for s in [-1, 1]:
			_box(p, Vector3(c.x + s * (size.x * 0.5 + t * 0.5), 5, c.z), Vector3(t, 10, size.z + t * 2), null, false).set_meta("rim", true)
			_box(p, Vector3(c.x, 5, c.z + s * (size.z * 0.5 + t * 0.5)), Vector3(size.x, 10, t), null, false).set_meta("rim", true)
		_box(p, Vector3(c.x, 10, c.z), Vector3(size.x, 0.4, size.z), null, false)


func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, visible_mesh: bool) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	var phys := PhysicsMaterial.new()
	phys.friction = 0.6
	phys.bounce = 0.45
	body.physics_material_override = phys
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	if visible_mesh:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = mat
		body.add_child(mi)
	parent.add_child(body)
	return body


## The dice for this fight: [[sides, colour or null], ...], lined up unrolled.
func set_dice(spec: Array) -> void:
	_seq += 1
	for d in dice:
		d.queue_free()
	dice.clear()
	kept.clear()
	spent.clear()
	retired.clear()
	state = "idle"
	order.clear()
	for i in spec.size():
		var d := Die.new()
		d.setup(spec[i][0], spec[i][1] if spec[i][1] != null else Color(0, 0, 0, 0), spec[i][2] if spec[i].size() > 2 else {})
		order.append(i)
		d.contact_monitor = true  # to hear it hit things
		d.max_contacts_reported = 4
		d.body_entered.connect(_on_hit.bind(d))
		add_child(d)
		d.hold()
		dice.append(d)
		d.global_transform = Transform3D(Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, 0)), _slot(i, false))
	line_up(0.0)


## How wide a die looks from above, lined up (screen px).
func _width(d) -> float:
	return {2: 30.0, 4: 27.0, 6: 24.0, 8: 27.0}.get(d.sides, 2.0 * Polyhedra.RADIUS[d.sides] * 0.86 * PPU) * Polyhedra.SIZE


const GAP := 3.0  # screen px between dice in a row
const ROW_STEP := 30.0 * Polyhedra.SIZE + GAP  # screen px from one row of dice to the next, packed close


func _on_shelf(d) -> bool:
	return kept.has(d) or spent.has(d) or frozen.has(d) or retired.has(d)


## The dice (indices) split into rows that fit across `room` px.
func _rows(list: Array, room: float) -> Array:
	var rows: Array = [[]]
	var row_w := 0.0
	for k in list:
		var dw := _width(dice[k])
		if not rows[-1].is_empty() and row_w + GAP + dw > room:
			rows.append([])
			row_w = 0.0
		row_w += (GAP if not rows[-1].is_empty() else 0.0) + dw
		rows[-1].append(k)
	return rows


## Die i's place. Each area lines up only the dice in it, in `order`, centred
## with a gap between them, wrapping onto more rows when they don't fit
## across (the shelf grows to hold them: _fit_areas).
func _slot(i: int, on_shelf: bool) -> Vector3:
	var here: Array = []
	for k in order:
		if k < dice.size() and (k == i or _on_shelf(dice[k]) == on_shelf):
			here.append(k)
	var area := SHELF if on_shelf else TRAY
	var room := area.size.x - 6.0
	var rows := _rows(here, room)
	var r := 0
	while not i in rows[r]:
		r += 1
	var row: Array = rows[r]
	var total := GAP * (row.size() - 1)
	for k in row:
		total += _width(dice[k])
	var squeeze := minf(1.0, room / total)  # more than fit: closer together
	var x := area.get_center().x - total * squeeze * 0.5
	for k in row:
		if k == i:
			break
		x += (_width(dice[k]) + GAP) * squeeze
	x += _width(dice[i]) * squeeze * 0.5
	var y := SHELF.get_center().y + (r - (rows.size() - 1) * 0.5) * ROW_STEP
	if not on_shelf:
		# row to row: well apart while the tray has room, so they still read
		# when the view tilts up along the table
		var step := clampf((TRAY.size.y - 40.0) / rows.size(), ROW_STEP, 40.0)
		y = TRAY.get_center().y + 10.0 + (r - (rows.size() - 1) * 0.5) * step
		if dice_top:  # from the top down, packed close: the first row shows above the scorecard drawn up
			y = TRAY.position.y + 16.0 + r * ROW_STEP
	var w := world(Vector2(x, y))
	w.y = dice[i].rest_height() if i < dice.size() else 1.0
	if i < dice.size() and lifted.has(dice[i]) and not on_shelf:
		w.z -= 0.45  # hopped up the table a little
	return w


func values() -> Array:
	var out := []
	for d in dice:
		out.append(d.read_value())
	return out


func d20_value() -> int:
	for d in dice:
		if d.sides == 20:
			return d.read_value()
	return 0


func die_at(p: Vector2):
	for d in dice:
		if screen(d.global_position).distance_to(p) < 14.0 * Polyhedra.SIZE:
			return d
	return null


func toggle_keep(d) -> void:
	if state != "idle":
		return
	if kept.has(d):
		kept.erase(d)
	else:
		kept[d] = true
	line_up(0.15)


## Tilt the view: 0 straight down at the tray, 1 up along the table.
func set_look(k: float) -> void:
	look = k
	if camera == null:
		return
	var e := smoothstep(0.0, 1.0, k)
	camera.rotation_degrees = Vector3(lerpf(-90.0, LOOK_PITCH, e), 0, 0)
	_aim = Vector3.ZERO.lerp(look_aim, e)
	camera.position = _aim + camera.basis.z * 40.0


## The dice a picked box would use: up a little and tinted gold; the rest back.
func highlight(indices: Array) -> void:
	var was := lifted.duplicate()
	lifted.clear()
	for i in indices:
		if i >= 0 and i < dice.size():
			lifted[dice[i]] = true
	for d in dice:
		if not spent.has(d):
			d.set_glow(lifted.has(d))
	if was != lifted:
		line_up(0.12)


## Dice used this turn: to the shelf, dimmed.
func spend(indices: Array) -> void:
	for i in indices:
		var d = dice[i]
		spent[d] = true
		kept.erase(d)
		d.set_dim(true)
	line_up(0.2)


func release_all() -> void:
	kept.clear()
	for d in spent:
		if is_instance_valid(d) and not retired.has(d):
			d.set_dim(false)
	spent.clear()
	order.clear()
	for i in dice.size():
		order.append(i)
	line_up(0.2)


## After the last throw: every die (the kept ones too) in one row, lowest
## number first, the d20 at the end.
func final_line_up(animate := true) -> void:
	kept.clear()
	order.sort_custom(func(a, b):
		var da = dice[a]
		var db = dice[b]
		if (da.sides == 20) != (db.sides == 20):
			return db.sides == 20
		return da.read_value() < db.read_value())
	line_up(0.25 if animate else 0.0)


## The dice a throw takes: not kept on the shelf, not spent this turn.
func rollable() -> Array:
	return dice.filter(func(d): return not kept.has(d) and not spent.has(d) and not frozen.has(d) and not retired.has(d))


## A die spent for the rest of the fight: on the shelf, dimmed, not thrown.
func retire(d) -> void:
	retired[d] = true
	kept.erase(d)
	d.set_dim(true)
	line_up(0.2)


## Dice stuck on 1 for the turn (the ones before them let go): turned to
## their 1, iced over, on the shelf.
func freeze(list: Array) -> void:
	for d in frozen:
		if is_instance_valid(d):
			d.tint = Color.WHITE
			d.set_dim(false)
	frozen.clear()
	for d in list:
		frozen[d] = true
		d.turn_up(1)
		d.set_meta("fixed", 1)
		d.tint = Color(0.62, 0.8, 1.0)
		d.set_dim(false)
	line_up(0.2)


## Throw every die not kept (or spent): gathered above the near edge, then flung in.
func roll() -> bool:
	if state != "idle" or rollable().is_empty():
		return false
	_seq += 1
	var my := _seq
	state = "rolling"
	_still = 0.0
	_roll_t = 0.0
	var free: Array = rollable()
	for i in mini(4, free.size()):  # scooped up: a rattle
		get_tree().create_timer(i * 0.03).timeout.connect(sfx.play.bind("die", 0.2 + randf() * 0.15))
	var tw := create_tween().set_parallel(true)
	for i in free.size():
		var d = free[i]
		d.hold()
		var to := Transform3D(Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, randf() * TAU)),
			world(Vector2(TRAY.get_center().x + (i - (free.size() - 1) * 0.5) * 18.0, TRAY.end.y - 22.0)) + Vector3(0, 4.0, 0))  # thrown from higher up
		tw.tween_property(d, "global_transform", to, 0.1)
	await tw.finished
	if my != _seq:
		return false
	for d in free:
		d.linear_damp = DAMP[0]
		d.angular_damp = DAMP[1]
		d.let_go(Vector3(randf_range(-4, 4), randf_range(3, 6), randf_range(-12, -8)),
			Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() * randf_range(28, 42))
	return true


func _physics_process(delta: float) -> void:
	if state != "rolling":
		return
	var free: Array = rollable()
	if free.is_empty() or free[0].freeze:
		return
	_roll_t += delta
	if _roll_t > LATE:
		for d in free:
			d.linear_damp = DAMP_LATE[0]
			d.angular_damp = DAMP_LATE[1]
			d.settle()
	if _roll_t > ROLL_TIMEOUT:  # something's stuck rocking: throw them again
		state = "idle"
		roll()
		return
	if _roll_t < CALL_IT:
		for d in free:
			if not d.is_still() or not _resting(d):
				_still = 0.0
				return
		_still += delta
		if _still < SETTLE_TIME:
			return
	# a die propped on another or the rim counts the face most nearly up; one
	# still tipping over off an edge at the call finishes falling, flat
	var tipping: Array = free.filter(func(d): return not _resting(d))
	for d in free:
		d.set_meta("value", d.read_value())
		d.hold()
	if not tipping.is_empty():
		var tw := create_tween().set_parallel(true)
		for d in tipping:
			tw.tween_property(d, "global_transform", d.flat_transform(), 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	state = "lining"
	var my := _seq
	await get_tree().create_timer(REST_PAUSE).timeout  # a moment to see where they fell
	if my != _seq or state != "lining":
		return
	await line_up(0.18)
	for i in mini(3, dice.size()):  # a light clatter as they drop into line
		get_tree().create_timer(i * 0.04).timeout.connect(sfx.play.bind("tick", 0.35))
	state = "idle"
	settled.emit()


## Lying on a face, or leaning on another die or the rim: not balanced on an
## edge on the felt for a moment at the top of a tip (read there, it looked
## propped up on nothing).
func _resting(d) -> bool:
	if d.alignment() > 0.97:
		return true
	return d.get_colliding_bodies().any(func(b): return b is RigidBody3D or b.has_meta("rim"))


## A die hit something: a click off another die, a knock off the rim, a thud
## on the felt - as loud as it hit, and not too often from one die.
func _on_hit(other: Node, d) -> void:
	if d.freeze:
		return
	var speed: float = d.linear_velocity.length() + d.angular_velocity.length() * 0.15
	if speed < 0.8:
		return
	var now := Time.get_ticks_msec()
	if now - int(d.get_meta("heard", 0)) < 40:
		return
	d.set_meta("heard", now)
	var kind := "felt"
	if other is RigidBody3D:
		kind = "die"
	elif other.has_meta("rim"):
		kind = "rim"
	elif speed < 1.6:  # rolling about on the felt: only the real drops are heard
		return
	sfx.play(kind, clampf(speed / 10.0, 0.0, 1.0))


## Every die to its place (row or shelf), its result facing the camera.
func line_up(dur: float) -> void:
	if _line_tw != null and _line_tw.is_valid() and _line_tw.is_running():
		_line_tw.custom_step(9999.0)  # a newer line-up wins: the old slide jumps to its end (and says it's finished)
	_fit_areas()
	var tw: Tween = null
	for i in dice.size():
		var d = dice[i]
		var to := Transform3D(d.show_basis(DOWN), _slot(i, _on_shelf(d)))
		if dur <= 0.0:
			d.global_transform = to
			continue
		if tw == null:
			tw = create_tween().set_parallel(true)
			_line_tw = tw
		tw.tween_property(d, "global_transform", to, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if tw != null:
		await tw.finished
