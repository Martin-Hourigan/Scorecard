extends Node3D
## The far end of the table, where the enemies stand: a little wooden holder
## for each, its card standing in it, leaning back a touch (the back row on a
## step behind the front). Looking up from the tray tilts the view to them.
## A card's face is drawn by the HUD's own card painter into a texture, at
## TEXELS texels per screen pixel, so its writing is finer than the rest.

const HudScript = preload("res://scripts/hud.gd")
const Data = preload("res://scripts/data.gd")
const CARD_FRONT := Vector2(58, 78)  # in the 2D art's pixels
const CARD_BACK := Vector2(48, 64)
const TEXELS := 2
const STEP := 3.0  # how high the back row's step is (world units)
const ROW_GAP := 3.2  # how far behind the front row the back row stands
const LEAN := -9.0  # degrees the cards lean back in their holders
const FAR := -16.0  # the front row stands this far above the screen's top (px, looking down)
const LIGHT_LAYER := 2  # the cards' own light (from the front) lights only this layer

var game
var table
var slots := {}  # place -> {"root": Node3D, "home": Vector3, "quad": MeshInstance3D, "size": Vector2, "face": hud}
var _wood: Material
var _dark_wood: Material
var _paper: Material
var _wall: Material


func _ready() -> void:
	_wood = PixelTex.material(PixelTex.wood_grain(Color(0.42, 0.27, 0.16), 4), "world")
	_dark_wood = PixelTex.material(PixelTex.wood_grain(Color(0.26, 0.17, 0.11), 6), "world")
	_wall = PixelTex.material(PixelTex.wood(Color(0.26, 0.22, 0.2), 9), "world")
	_paper = StandardMaterial3D.new()
	_paper.albedo_color = Color(0.2, 0.16, 0.13)
	var front := DirectionalLight3D.new()  # lights the card faces from in front, softly
	front.rotation_degrees = Vector3(-30, 8, 0)
	front.light_energy = 0.75
	front.light_cull_mask = 1 << (LIGHT_LAYER - 1)
	add_child(front)


## Holders and cards for the enemies of this fight, where the layout puts
## them; and the point the view tilts up to.
func build() -> void:
	for c in get_children():
		if c.has_meta("built"):
			c.free()
	slots.clear()
	_wall.albedo_color = Data.ACTS[game.act].wall  # each act its own room
	var L: Dictionary = game.L
	var z_front: float = table.world(Vector2(0, FAR)).z
	var z_back := z_front - ROW_GAP
	var x0: float = table.world(Vector2(L.stage_x.x, 0)).x
	var x1: float = table.world(Vector2(L.stage_x.y, 0)).x
	var top := -0.1  # the table's top
	var has_back := false
	for i in range(3, 6):
		has_back = has_back or game.enemies[i] != null
	if has_back:  # the step the back row stands on
		_block(Vector3((x0 + x1) * 0.5, top + STEP * 0.5, z_back), Vector3(x1 - x0 + 0.6, STEP, 1.8), _dark_wood)
	_block(Vector3(0, 8, z_back - 5.0), Vector3(80, 20, 0.6), _wall)  # the wall behind
	for i in 6:
		if game.enemies[i] == null:
			continue
		var front_row := i < 3
		var px: Vector2 = CARD_FRONT if front_row else CARD_BACK
		var size: Vector2 = px / table.PPU
		var x: float = table.world(Vector2(_col_x(i), 0)).x
		var base := Vector3(x, top if front_row else top + STEP, z_front if front_row else z_back)
		_block(base + Vector3(0, 0.2, 0), Vector3(size.x * 0.7, 0.4, 0.7), _wood)  # its holder
		var root := Node3D.new()
		root.set_meta("built", true)
		root.position = base + Vector3(0, 0.25, 0)
		root.rotation_degrees.x = LEAN
		add_child(root)
		var vp := SubViewport.new()
		vp.set_meta("built", true)
		vp.size = Vector2i(px * TEXELS)
		vp.disable_3d = true
		vp.transparent_bg = false
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		add_child(vp)
		var face = HudScript.new()
		face.game = game
		face.face_of = i
		vp.add_child(face)
		face.size = Vector2(vp.size)
		var quad := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = size
		quad.mesh = qm
		quad.position = Vector3(0, size.y * 0.5, 0.012)
		var m := StandardMaterial3D.new()
		m.albedo_texture = vp.get_texture()
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		m.roughness = 1.0
		quad.material_override = m
		quad.layers = 1 << (LIGHT_LAYER - 1)
		quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(quad)
		var back := MeshInstance3D.new()  # the card itself: a thin board, casting the shadow
		var bm := BoxMesh.new()
		bm.size = Vector3(size.x, size.y, 0.03)
		back.mesh = bm
		back.material_override = _paper
		back.position = Vector3(0, size.y * 0.5, -0.005)
		root.add_child(back)
		slots[i] = {"root": root, "home": root.position, "quad": quad, "size": size, "face": face}
	# looking up: the front row's foot sits stage_base px down the screen
	var pitch := deg_to_rad(table.LOOK_PITCH)
	var up := Vector3(0, cos(pitch), sin(pitch))
	var foot := Vector3(0, top, z_front)
	table.look_aim = foot - up * ((L.size.y * 0.5 - float(L.stage_base)) / table.PPU)


func _block(pos: Vector3, size: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.set_meta("built", true)
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)


func _col_x(i: int) -> float:
	var span: Vector2 = game.L.stage_x
	return roundf(span.x + (span.y - span.x) * [0.18, 0.5, 0.82][i % 3])


## Each frame: the dead gone from their holders, blows (a lunge toward you,
## a shake when hit), the faces repainted.
func update() -> void:
	visible = game.hud._on_table_view() and not game.all_in_view
	for i in slots:
		var s: Dictionary = slots[i]
		var root: Node3D = s.root
		root.visible = game.alive(i)
		if not root.visible:
			continue
		var e: Dictionary = game.enemies[i]
		var at: Vector3 = s.home
		at.z += game.hud._lunge(i) * 1.2
		if e.shake > 0.0:
			at.x += sin(e.shake * 60.0) * 0.12
		root.position = at
		s.face.queue_redraw()


func has_card(i: int) -> bool:
	return slots.has(i) and game.alive(i)


## Where card i is on screen (the box around its face).
func card_rect(i: int) -> Rect2:
	var s: Dictionary = slots[i]
	var q: MeshInstance3D = s.quad
	var half: Vector2 = s.size * 0.5
	var r := Rect2()
	var first := true
	for c in [Vector3(-half.x, -half.y, 0), Vector3(half.x, -half.y, 0), Vector3(-half.x, half.y, 0), Vector3(half.x, half.y, 0)]:
		var root: Node3D = s.root
		var p: Vector2 = table.screen(root.transform * (q.transform * c))
		if first:
			r = Rect2(p, Vector2.ZERO)
			first = false
		else:
			r = r.expand(p)
	return r
