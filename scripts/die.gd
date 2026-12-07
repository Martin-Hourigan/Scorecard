class_name Die
extends RigidBody3D
## One physical die: mesh with bevelled (or worn) edges, convex
## collider, a pixel-speckle face atlas and numbers, all built from Polyhedra.
## read_value() reports the face that ended up on top.

const BODY_COLORS := {
	2: Color(0.85, 0.62, 0.32),  # copper (the coin)
	4: Color(0.86, 0.42, 0.37),  # coral
	6: Color(0.95, 0.91, 0.82),  # ivory
	8: Color(0.4, 0.52, 0.78),  # periwinkle
	10: Color(0.5, 0.7, 0.55),  # sage
	12: Color(0.64, 0.46, 0.69),  # mauve
	20: Color(0.93, 0.72, 0.36),  # mustard
}
## Dark ink on the pale dice, cream on the rest.
const DARK_INK := [6, 20]
const TILE := 48  # atlas texels per face tile
const FACE_R := 22.0  # face circumradius in texels (~PixelTex.TEXELS_PER_UNIT)
## Number style: "flat" = bold normal font lying on the face; "carved" = cut
## into the mesh as V grooves; "pixel" = painted in the 3x5 pixel font (a d6
## gets pips instead).
const PIP_R := 4.6  # d6 pip radius, in atlas texels
const PIP_OFF := 10.5  # pips sit this far from the face's middle
const NUMBERS := "pixel"
## Edge style: "chamfer" = every edge cut off by a flat strip reaching CHAMFER
## into its faces, corners capped flat; "worn" = rounded + noise chips (a band
## WEAR_W wide, up to WEAR_DEPTH / CHIP_DEPTH deep); "sharp" = plain solid.
const EDGES := "chamfer"
const CHAMFER := 0.06
const WEAR_W := 0.09
const WEAR_DEPTH := 0.045
const CHIP_DEPTH := 0.05
const WEAR_SEG := 0.03  # mesh resolution of the worn band
const CUT_DEPTH := 0.07
const V_STEPS := 12  # terraces approximating the V; each is ~0.006 deep
const V_HALF_WIDTH := 0.075  # how far a stroke's walls slope in, x number height
const NUMBER_SCALE := {2: 1.2, 6: 1.15, 8: 1.35, 10: 1.15, 12: 0.95, 20: 1.4}

## How the face texture is sampled: texel by texel (the 3D is drawn at the
## screen's full resolution, so a texel shows as a crisp square).
static var FILTER := BaseMaterial3D.TEXTURE_FILTER_NEAREST
## Every face's texture at the same pixels per unit as the table's: one pixel
## size everywhere (off: each face fills its tile).
static var CONSISTENT := true

## Carved meshes per die type, made once by bake_carved().
static var carved_meshes := {}
## Chamfered / worn meshes per die type, built on first use (every die of a
## type shares one).
static var edge_meshes := {}
static var _bold_font: SystemFont

var sides := 6
var face_normals: Array[Vector3] = []
var face_values := PackedInt32Array()
var read_down := false
var verts := PackedVector3Array()
var faces: Array[PackedInt32Array] = []
var face_ups: Array[Vector3] = []  # in-plane "up" of each face's number
var number_cuts: Array[Dictionary] = []  # text + transform + height of each number
var uv_frames: Array[Dictionary] = []  # per face: where it sits in the atlas
var ink := Color.BLACK
var body_material: StandardMaterial3D


## p_body: the die's colour (an item's), or none for the usual one.
## p_sym (symbol dice): {kind: atk / def / wild, faces: per number 1-6, a
## count of swords / shields - or, wild, "", "sword", "shield", "heart"}.
func setup(p_sides: int, p_body := Color(0, 0, 0, 0), p_sym := {}) -> void:
	sides = p_sides
	set_meta("sym", p_sym)
	var poly := Polyhedra.build(sides)
	verts = poly.verts
	faces = poly.faces
	face_normals = poly.normals
	face_values = poly.values
	read_down = poly.read_down

	var body: Color = p_body if p_body.a > 0.0 else BODY_COLORS[sides]
	set_meta("body", body)
	ink = Color(0.22, 0.15, 0.14) if body.get_luminance() > 0.55 else Color(0.99, 0.96, 0.9)
	var cols := int(ceil(sqrt(faces.size())))
	var rows := int(ceil(faces.size() / float(cols)))
	var img := Image.create(cols * TILE, rows * TILE, false, Image.FORMAT_RGBA8)
	img.fill(body)
	var rng := RandomNumberGenerator.new()
	rng.seed = sides

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for fi in faces.size():
		var f := faces[fi]
		var n := face_normals[fi]
		var c := Vector3.ZERO
		for vi in f:
			c += verts[vi]
		c /= f.size()
		# Face-plane axes: y towards an edge (d6) or the farthest corner, so
		# numbers sit square on the face; x completes a right-handed frame.
		var up: Vector3
		if sides == 6:
			up = (verts[f[0]] + verts[f[1]]) * 0.5 - c
		else:
			up = verts[f[0]] - c
			for vi in f:
				if (verts[vi] - c).length() > up.length() + 1e-4:
					up = verts[vi] - c
		var y := (up - n * up.dot(n)).normalized()
		var x := y.cross(n)
		face_ups.append(y)
		var rf := 0.0
		for vi in f:
			rf = maxf(rf, (verts[vi] - c).length())
		var origin := Vector2((fi % cols) * TILE, (fi / cols) * TILE)
		var mid := Vector2(TILE, TILE) * 0.5
		var face_r := minf(rf * PixelTex.TEXELS_PER_UNIT, TILE * 0.5 - 1.0) if CONSISTENT else FACE_R
		var pts := PackedVector2Array()
		for vi in f:
			var q := verts[vi] - c
			pts.append(mid + Vector2(q.dot(x), -q.dot(y)) / rf * face_r)
		_paint_face(img, origin, body, rng)
		uv_frames.append({"c": c, "x": x, "y": y, "rf": rf, "origin": origin, "face_r": face_r})

		var inr := INF
		for i in pts.size():
			inr = minf(inr, mid.distance_to(Geometry2D.get_closest_point_to_segment(mid, pts[i], pts[(i + 1) % pts.size()])))
		var inr3 := inr / face_r * rf
		if read_down:
			# d4: each corner shows the number of the face opposite it, so the
			# number pointing up is the face it is resting on.
			for k in f.size():
				var opp := 0
				for fj in faces.size():
					if not f[k] in faces[fj]:
						opp = face_values[fj]
				if NUMBERS != "pixel":
					var corner_up := (verts[f[k]] - c).normalized()
					_add_cut(str(opp), c + (verts[f[k]] - c) * 0.5, Basis(corner_up.cross(n), corner_up, n), inr3 * 0.8)
				else:
					PixelTex.draw_text(img, str(opp), origin + mid + (pts[k] - mid) * 0.52, 2, pts[k] - mid, ink)
		elif NUMBERS != "pixel":
			var label := str(face_values[fi])
			if sides >= 8 and (label == "6" or label == "9"):
				label += "."
			_add_cut(label, c, Basis(x, y, n), inr3 * NUMBER_SCALE[sides])
		elif not p_sym.is_empty() and sides == 6:  # symbol dice: the number, its symbols behind
			_paint_sym_face(img, origin + mid, face_values[fi], p_sym, body)
		elif sides == 6 or (sides == 2 and face_values[fi] > 0):  # pips (the coin's 1 and 2 too)
			_paint_pips(img, origin + mid, face_values[fi], face_r / FACE_R)
		elif face_values[fi] > 0:  # (a coin's rim: nothing)
			var text := str(face_values[fi])
			var underline := sides >= 8 and (text == "6" or text == "9")
			var w := text.length() * 4 - 1
			var s := maxi(1, mini(int(inr * 1.4 / w), int(inr * 1.2 / (7 if underline else 5))))
			var at := origin + mid
			if sides == 20:  # nudged off the point, toward the face's middle
				at += Vector2(0, 2)
			PixelTex.draw_text(img, text, at, s, Vector2.UP, ink, underline)

		# Faces are CCW from outside; Godot treats clockwise as the front.
		var size := Vector2(img.get_size())
		for i in range(1, f.size() - 1):
			for k in [0, i + 1, i]:
				st.set_normal(n)
				st.set_uv((origin + pts[k]) / size)
				st.add_vertex(verts[f[k]])

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.mesh = st.commit()
	if EDGES != "sharp":
		if not edge_meshes.has(sides):
			var atlas_size := Vector2(img.get_size())
			edge_meshes[sides] = _chamfered_mesh(atlas_size) if EDGES == "chamfer" else _weathered_mesh(atlas_size)
		mesh_inst.mesh = edge_meshes[sides]
	body_material = PixelTex.material(PixelTex.texture(img))
	body_material.texture_filter = FILTER
	if carved_meshes.has(sides):
		mesh_inst.mesh = carved_meshes[sides]  # surfaces carry body + ink materials
	else:
		mesh_inst.material_override = body_material
	add_child(mesh_inst)
	if NUMBERS == "flat":
		for cut in number_cuts:
			_add_number_label(cut)

	var shape := ConvexPolygonShape3D.new()
	shape.points = verts
	var col := CollisionShape3D.new()
	col.shape = shape
	add_child(col)

	physics_material_override = LIVELY
	continuous_cd = true
	can_sleep = false  # asleep, a die balanced on an edge stays there: propped up on nothing
	mass = 1.0
	linear_damp = 0.5
	angular_damp = 1.5


func _add_cut(text: String, pos: Vector3, frame: Basis, height: float) -> void:
	number_cuts.append({"text": text, "xform": Transform3D(frame, pos), "height": height})


## A plain bold system font (falls back to the default font).
static func bold_font() -> SystemFont:
	if _bold_font == null:
		_bold_font = SystemFont.new()
		_bold_font.font_names = PackedStringArray(["Arial", "Helvetica", "Liberation Sans", "sans-serif"])
		_bold_font.font_weight = 700
	return _bold_font


## A number lying flat on its face, lit like the face (shaded) so it darkens
## with it in shadow.
func _add_number_label(cut: Dictionary) -> void:
	var lbl := Label3D.new()
	lbl.text = cut.text
	lbl.font = bold_font()
	lbl.font_size = 96
	lbl.pixel_size = cut.height / 96.0
	lbl.modulate = ink
	lbl.outline_size = 0
	lbl.shaded = true
	lbl.double_sided = false
	lbl.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	var xf: Transform3D = cut.xform
	lbl.transform = xf.translated_local(Vector3(0, 0, 0.004))
	add_child(lbl)


## The die with bevelled edges, as an intersection of planes: the faces, one
## plane per edge (normal halfway between its two faces, cutting CHAMFER into
## each), then one per corner (normal pointing out through the corner, cutting
## to the average height of the points left there). Every plane that ends up
## with a polygon on it becomes a flat face.
func _chamfered_mesh(atlas_size: Vector2) -> ArrayMesh:
	var planes: Array[Plane] = []
	var tile_face: Array[int] = []  # face whose atlas tile textures each plane
	for fi in faces.size():
		planes.append(Plane(face_normals[fi], verts[faces[fi][0]]))
		tile_face.append(fi)
	var edge_faces := {}
	for fi in faces.size():
		var f := faces[fi]
		for i in f.size():
			var e := Vector2i(mini(f[i], f[(i + 1) % f.size()]), maxi(f[i], f[(i + 1) % f.size()]))
			edge_faces[e] = edge_faces.get(e, []) + [fi]
	for e in edge_faces:
		var f1: int = edge_faces[e][0]
		var f2: int = edge_faces[e][1]
		var a := verts[e.x]
		var inward := face_normals[f1].cross(verts[e.y] - a).normalized()
		if inward.dot(uv_frames[f1].c - a) < 0.0:
			inward = -inward
		var m := (face_normals[f1] + face_normals[f2]).normalized()
		planes.append(Plane(m, m.dot(a + inward * CHAMFER)))
		tile_face.append(f1)
	var pts := _plane_vertices(planes)
	var height := PackedFloat32Array()
	var count := PackedInt32Array()
	height.resize(verts.size())
	count.resize(verts.size())
	for p in pts:
		var near := 0
		for vi in verts.size():
			if p.distance_to(verts[vi]) < p.distance_to(verts[near]):
				near = vi
		height[near] += verts[near].normalized().dot(p)
		count[near] += 1
	for vi in verts.size():
		planes.append(Plane(verts[vi].normalized(), height[vi] / count[vi]))
		for fi in faces.size():
			if vi in faces[fi]:
				tile_face.append(fi)
				break
	pts = _plane_vertices(planes)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for pi in planes.size():
		var on: Array[int] = []
		for i in pts.size():
			if absf(planes[pi].distance_to(pts[i])) < 1e-4:
				on.append(i)
		if on.size() < 3:
			continue
		var poly := Polyhedra._ordered(pts, on, planes[pi].normal)
		var fr: Dictionary = uv_frames[tile_face[pi]]
		for i in range(1, poly.size() - 1):
			for k in [0, i + 1, i]:  # Godot's front faces are clockwise
				var q: Vector3 = pts[poly[k]] - fr.c
				var px: Vector2 = Vector2(TILE, TILE) * 0.5 + Vector2(q.dot(fr.x), -q.dot(fr.y)) / fr.rf * fr.face_r
				st.set_normal(planes[pi].normal)
				st.set_uv((fr.origin + px) / atlas_size)
				st.add_vertex(pts[poly[k]])
	return st.commit()


## Corners of the solid bounded by `planes`: every point where three planes
## meet that lies inside all the others.
static func _plane_vertices(planes: Array[Plane]) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := planes.size()
	for i in n:
		for j in range(i + 1, n):
			if planes[i].normal.dot(planes[j].normal) < -0.2:
				continue  # planes facing apart never share a corner
			for k in range(j + 1, n):
				var hit: Variant = planes[i].intersect_3(planes[j], planes[k])
				if hit == null:
					continue
				var p: Vector3 = hit
				var inside := true
				for pl in planes:
					if pl.distance_to(p) > 1e-5:
						inside = false
						break
				if not inside:
					continue
				var dup := false
				for q in out:
					if q.distance_to(p) < 1e-4:
						dup = true
						break
				if not dup:
					out.append(p)
	return out


## The die with worn edges. Each face is split into fan triangles (centre to
## each edge) and each of those into an N x N grid, with N the same on every
## edge so neighbouring faces share edge points exactly. Points near an edge
## sink toward the die's centre: a rounded falloff plus noise chips. Depth
## depends only on position, so shared edge points move identically (no cracks).
func _weathered_mesh(atlas_size: Vector2) -> ArrayMesh:
	var edges: Array[Vector2i] = []
	var longest := 0.0
	for f in faces:
		for i in f.size():
			var a := f[i]
			var b := f[(i + 1) % f.size()]
			var e := Vector2i(mini(a, b), maxi(a, b))
			if not e in edges:
				edges.append(e)
				longest = maxf(longest, verts[a].distance_to(verts[b]))
	var n_seg := int(ceil(longest / WEAR_SEG))
	var noise := FastNoiseLite.new()
	noise.seed = sides * 31
	noise.frequency = 6.0
	noise.fractal_octaves = 3

	# Triangles as (position, uv) triples, wound CCW from outside.
	var tri_pos: Array[Vector3] = []
	var tri_uv: Array[Vector2] = []
	for fi in faces.size():
		var f := faces[fi]
		var fr: Dictionary = uv_frames[fi]
		var fans: Array = []
		if f.size() == 3:
			fans.append([verts[f[0]], verts[f[1]], verts[f[2]]])
		else:
			for i in f.size():
				fans.append([fr.c, verts[f[i]], verts[f[(i + 1) % f.size()]]])
		for fan in fans:
			var a: Vector3 = fan[0]
			var db: Vector3 = (fan[1] - a) / n_seg
			var dc: Vector3 = (fan[2] - a) / n_seg
			for i in n_seg:
				for j in n_seg - i:
					var quad: Array[Vector3] = [a + db * i + dc * j, a + db * (i + 1) + dc * j, a + db * i + dc * (j + 1)]
					if j < n_seg - i - 1:
						quad.append_array([a + db * (i + 1) + dc * j, a + db * (i + 1) + dc * (j + 1), a + db * i + dc * (j + 1)])
					for p in quad:
						tri_pos.append(p)
						var q: Vector3 = p - fr.c
						var px: Vector2 = Vector2(TILE, TILE) * 0.5 + Vector2(q.dot(fr.x), -q.dot(fr.y)) / fr.rf * fr.face_r
						tri_uv.append((fr.origin + px) / atlas_size)
	# Displace (once per point, so shared points stay shared), then smooth
	# normals across faces by position so worn edges look rounded.
	var keys: Array[Vector3i] = []
	keys.resize(tri_pos.size())
	var moved := {}
	for i in tri_pos.size():
		var p := tri_pos[i]
		var key := Vector3i(roundi(p.x * 1e4), roundi(p.y * 1e4), roundi(p.z * 1e4))
		keys[i] = key
		if not moved.has(key):
			moved[key] = _worn(p, edges, noise)
	var normal_sum := {}
	for t in range(0, tri_pos.size(), 3):
		var p0: Vector3 = moved[keys[t]]
		var nrm: Vector3 = (moved[keys[t + 1]] - p0).cross(moved[keys[t + 2]] - p0)
		for k in 3:
			normal_sum[keys[t + k]] = normal_sum.get(keys[t + k], Vector3.ZERO) + nrm
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in range(0, tri_pos.size(), 3):
		for k in [0, 2, 1]:  # Godot's front faces are clockwise
			st.set_normal((normal_sum[keys[t + k]] as Vector3).normalized())
			st.set_uv(tri_uv[t + k])
			st.add_vertex(moved[keys[t + k]])
	return st.commit()


## Where a surface point ends up once worn: sunk toward the centre by a rounded
## falloff across the edge band, plus noise chips inside the band.
func _worn(p: Vector3, edges: Array[Vector2i], noise: FastNoiseLite) -> Vector3:
	var e := INF
	for ed in edges:
		var a := verts[ed.x]
		var ab := verts[ed.y] - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		e = minf(e, p.distance_to(a + ab * t))
	var band := clampf(1.0 - e / WEAR_W, 0.0, 1.0)
	if band <= 0.0:
		return p
	var depth := WEAR_DEPTH * band * band * (0.85 + 0.3 * noise.get_noise_3dv(p * 0.6))
	depth += CHIP_DEPTH * sqrt(band) * clampf((noise.get_noise_3dv(p) - 0.3) * 5.0, 0.0, 1.0)
	return p - p.normalized() * depth


## Builds the carved mesh for every die type: each number is a TextMesh in the
## default font, subtracted from the die with CSG (grooves get the ink
## material). CSG only computes inside the tree, so this waits a frame.
static func bake_carved(host: Node) -> void:
	if NUMBERS != "carved" or not carved_meshes.is_empty():
		return
	var font := bold_font()
	var roots := {}
	var shading := {}
	for s in Polyhedra.SIDES:
		var d := Die.new()
		d.setup(s)
		var root := CSGMesh3D.new()
		root.mesh = (d.get_child(0) as MeshInstance3D).mesh
		root.material = d.body_material
		# Coloured per vertex by depth and lit like the face it is cut into
		# (see _shade_grooves); lighting the stepped V itself made stripes.
		var groove := StandardMaterial3D.new()
		groove.vertex_color_use_as_albedo = true
		groove.vertex_color_is_srgb = true  # colours below are sRGB, like the rest
		groove.roughness = 1.0
		var planes: Array[Plane] = []
		for fi in d.faces.size():
			planes.append(Plane(d.face_normals[fi], d.verts[d.faces[fi][0]]))
		shading[s] = {"groove": groove, "planes": planes, "ink": d.ink}
		for cut in d.number_cuts:
			var tm := TextMesh.new()
			tm.text = cut.text
			tm.font_size = 64
			tm.pixel_size = cut.height / 64.0
			tm.depth = 0.01
			tm.font = font
			tm.curve_step = 1.0
			var c := _v_groove(tm, cut.height * V_HALF_WIDTH, groove)
			c.transform = cut.xform
			root.add_child(c)
		d.free()
		host.add_child(root)
		roots[s] = root
	await (Engine.get_main_loop() as SceneTree).process_frame
	var started := Time.get_ticks_msec()
	for s in roots:
		var sh: Dictionary = shading[s]
		carved_meshes[s] = _shade_grooves(roots[s].bake_static_mesh(), sh.groove, sh.planes, sh.ink)
		roots[s].queue_free()
	print("[dice] carved + shaded in %d ms" % (Time.get_ticks_msec() - started))


## Colours the groove surface by depth below the die's surface (ink at the rim,
## darker toward the bottom of the V) and gives it the normal of the face it is
## cut into, so it shades with that face instead of striping on the steps.
static func _shade_grooves(mesh: ArrayMesh, groove: Material, planes: Array[Plane], ink: Color) -> ArrayMesh:
	var out := ArrayMesh.new()
	var rim := ink.lightened(0.05)
	var bottom := ink.darkened(0.5)
	for si in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(si)
		var mat := mesh.surface_get_material(si)
		if mat == groove:
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var colors := PackedColorArray()
			colors.resize(verts.size())
			var normals := PackedVector3Array()
			normals.resize(verts.size())
			for i in verts.size():
				# Convex die: signed distance to the surface is the max over planes,
				# and that plane is the face the groove is cut into.
				var dist := -INF
				for pl in planes:
					var pd := pl.distance_to(verts[i])
					if pd > dist:
						dist = pd
						normals[i] = pl.normal
				colors[i] = rim.lerp(bottom, clampf(-dist / CUT_DEPTH, 0.0, 1.0))
			arrays[Mesh.ARRAY_COLOR] = colors
			arrays[Mesh.ARRAY_NORMAL] = normals
			arrays[Mesh.ARRAY_TANGENT] = null
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(out.get_surface_count() - 1, mat)
	return out


## A V-shaped (chisel) cut for one number: the outline cut in V_STEPS nested
## layers, each shrunk further and reaching deeper, so the walls slope in to
## a line instead of dropping straight to a flat floor. Glyph outlines come
## from the TextMesh's front face.
static func _v_groove(tm: TextMesh, slope_in: float, groove: Material) -> CSGCombiner3D:
	var loops := _outline_loops(tm)
	var cutter := CSGCombiner3D.new()
	cutter.operation = CSGShape3D.OPERATION_SUBTRACTION
	for k in V_STEPS:
		var inset := slope_in * k / V_STEPS
		var layer := CSGCombiner3D.new()
		var shapes: Array[CSGPolygon3D] = []
		var holes: Array[CSGPolygon3D] = []
		for loop in loops:
			# Shrink solid parts, grow the holes inside them (e.g. the 0 in 10).
			for poly in Geometry2D.offset_polygon(loop.points, inset if loop.hole else -inset, Geometry2D.JOIN_MITER):
				var slab := CSGPolygon3D.new()
				slab.polygon = poly
				slab.mode = CSGPolygon3D.MODE_DEPTH
				slab.depth = CUT_DEPTH * (k + 1) / V_STEPS + 0.01
				slab.position.z = 0.01  # start just above the face, extrude inward
				slab.material = groove
				if loop.hole:
					slab.operation = CSGShape3D.OPERATION_SUBTRACTION
					holes.append(slab)
				else:
					shapes.append(slab)
		if shapes.is_empty():
			break  # every stroke has narrowed to nothing: the V is closed
		for slab in shapes + holes:
			layer.add_child(slab)
		cutter.add_child(layer)
	return cutter


## Closed outlines of the text, from the boundary edges of the TextMesh's
## front cap. Loops wound against the largest one are holes.
static func _outline_loops(tm: TextMesh) -> Array[Dictionary]:
	var arrays := tm.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var front := -INF
	for v in verts:
		front = maxf(front, v.z)
	var key := func(v: Vector3) -> Vector2i: return Vector2i(roundi(v.x * 1e5), roundi(v.y * 1e5))
	var edges := {}  # directed edge (a, b) on the front cap -> count
	var count := index.size() if index.size() > 0 else verts.size()
	for t in range(0, count, 3):
		var tri: Array[Vector3] = []
		for j in 3:
			tri.append(verts[index[t + j] if index.size() > 0 else t + j])
		if absf(tri[0].z - front) > 1e-5 or absf(tri[1].z - front) > 1e-5 or absf(tri[2].z - front) > 1e-5:
			continue
		for j in 3:
			edges[[key.call(tri[j]), key.call(tri[(j + 1) % 3])]] = true
	# Boundary edges have no twin running the other way.
	var next := {}
	for e in edges:
		if not edges.has([e[1], e[0]]):
			next[e[0]] = e[1]
	var loops: Array[Dictionary] = []
	while not next.is_empty():
		var start: Vector2i = next.keys()[0]
		var pts := PackedVector2Array()
		var at := start
		while next.has(at):
			pts.append(Vector2(at) / 1e5)
			var to: Vector2i = next[at]
			next.erase(at)
			at = to
		if pts.size() >= 3:
			loops.append({"points": pts})
	var biggest := 0.0
	var outer_cw := false
	for loop in loops:
		var a := absf(_area(loop.points))
		if a > biggest:
			biggest = a
			outer_cw = _area(loop.points) < 0.0
	for loop in loops:
		loop.hole = (_area(loop.points) < 0.0) != outer_cw
	return loops


static func _area(pts: PackedVector2Array) -> float:
	var a := 0.0
	for i in pts.size():
		a += pts[i].cross(pts[(i + 1) % pts.size()])
	return a * 0.5


const SYM_SIGNS := {
	"sword": [".....##", "....###", "...###.", "#.###..", ".###...", ".##....", "#..#..."],
	"shield": ["#######", "#######", "#######", "#######", ".#####.", "..###..", "...#..."],
	"heart": [".##.##.", "#######", "#######", "#######", ".#####.", "..###..", "...#..."],
	"star": ["...#...", "...#...", "#######", ".#####.", "..###..", ".##.##.", "#.....#"],
}


## A symbol die's face: its symbols behind in a darker shade (one big, two
## small, or none - a dark ring), the number on top.
func _paint_sym_face(img: Image, c: Vector2, value: int, sym: Dictionary, body: Color) -> void:
	var shade := body.darkened(0.32)
	if sym.kind == "marked":  # its mark behind (a blank: a ring), the number on top
		var mark: String = sym.marks[value - 1]
		if mark == "blank":
			for y in range(-7, 8):
				for x in range(-7, 8):
					var rr := Vector2(x + 0.5, y + 0.5).length()
					if rr <= 7.0 and rr >= 5.5:
						img.set_pixel(int(c.x) + x, int(c.y) + y, shade)
		else:
			_paint_sign(img, c - Vector2(7, 7), SYM_SIGNS[mark], 2, body.darkened(0.45) if mark == "star" else shade)
		PixelTex.draw_text(img, str(value), c, 2, Vector2.UP, ink)
		return
	var face = sym.faces[value - 1]
	var sign := "sword" if sym.kind == "atk" else ("shield" if sym.kind == "def" else str(face))
	var count: int = int(face) if sym.kind != "wild" else (1 if str(face) != "" else 0)
	if count == 0:
		for y in range(-7, 8):
			for x in range(-7, 8):
				var r := Vector2(x + 0.5, y + 0.5).length()
				if r <= 7.0 and r >= 5.5:
					img.set_pixel(int(c.x) + x, int(c.y) + y, shade)
	elif count == 1:
		_paint_sign(img, c - Vector2(7, 7), SYM_SIGNS[sign], 2, shade)
	else:
		_paint_sign(img, c + Vector2(-8, -8), SYM_SIGNS[sign], 1, shade)
		_paint_sign(img, c + Vector2(1, 1), SYM_SIGNS[sign], 1, shade)
	PixelTex.draw_text(img, str(value), c, 2, Vector2.UP, ink)


func _paint_sign(img: Image, at: Vector2, rows: Array, s: int, col: Color) -> void:
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] == "#":
				for dy in s:
					for dx in s:
						img.set_pixel(int(at.x) + x * s + dx, int(at.y) + y * s + dy, col)


## Speckled body colour, no edge rim: faces are told apart by lighting alone.
## A d6 face's pips, round dots in the ink colour.
func _paint_pips(img: Image, c: Vector2, n: int, k := 1.0) -> void:
	var o := roundf(PIP_OFF * k)
	var pr := PIP_R * k
	var spots := {
		1: [Vector2.ZERO], 2: [Vector2(-o, -o), Vector2(o, o)], 3: [Vector2(-o, -o), Vector2.ZERO, Vector2(o, o)],
		4: [Vector2(-o, -o), Vector2(o, -o), Vector2(-o, o), Vector2(o, o)],
		5: [Vector2(-o, -o), Vector2(o, -o), Vector2.ZERO, Vector2(-o, o), Vector2(o, o)],
		6: [Vector2(-o, -o), Vector2(o, -o), Vector2(-o, 0), Vector2(o, 0), Vector2(-o, o), Vector2(o, o)],
	}
	for s in spots[n]:
		var p: Vector2 = c + s
		for y in range(int(p.y - pr) - 1, int(p.y + pr) + 2):
			for x in range(int(p.x - pr) - 1, int(p.x + pr) + 2):
				if Vector2(x + 0.5, y + 0.5).distance_to(p) <= pr:
					img.set_pixel(x, y, Color(0.75, 0.12, 0.1) if n == 1 else ink)


func _paint_face(img: Image, origin: Vector2, body: Color, rng: RandomNumberGenerator) -> void:
	for ty in TILE:
		for tx in TILE:
			if rng.randf() < 0.08:
				img.set_pixel(int(origin.x) + tx, int(origin.y) + ty, body.darkened(0.06))


## Index of the face pointing most along `dir` (or most against it, for the
## d4's resting face) and how squarely it does so (1.0 = lying flat).
func _best_face(dir := Vector3.UP, use_read_down := true) -> Vector2:
	var best := 0
	var best_dot := -2.0
	for i in face_normals.size():
		if face_values[i] == 0:  # a coin's rim: never the result
			continue
		var d := (global_basis * face_normals[i]).dot(dir)
		if read_down and use_read_down:
			d = -d
		if d > best_dot:
			best_dot = d
			best = i
	return Vector2(best, best_dot)


## Rotation that turns the result toward a camera with basis `cam`, number
## upright. A d4 shows a side face with its top corner (the result) pointing up.
func show_basis(cam: Basis) -> Basis:
	var best := int(_best_face().x)
	var n := face_normals[best]
	var up := face_ups[best]
	if read_down:
		var top := 0
		for vi in verts.size():
			if not vi in faces[best]:
				top = vi
		var side := (best + 1) % faces.size()
		var c := Vector3.ZERO
		for vi in faces[side]:
			c += verts[vi]
		c /= faces[side].size()
		n = face_normals[side]
		up = verts[top] - c
		up = (up - n * up.dot(n)).normalized()
	return cam * Basis(up.cross(n), up, n).inverse()


## Number on the face pointing along `dir` (d6..d20; used to check the line-up).
func value_facing(dir: Vector3) -> int:
	return face_values[int(_best_face(dir, false).x)]


func read_value() -> int:
	return face_values[int(_best_face().x)]


func alignment() -> float:
	return _best_face().y


## The face pointing up, as world-space corner points (to draw over it).
func top_face_points() -> PackedVector3Array:
	var fi := int(_best_face(Vector3.UP, false).x)
	var out := PackedVector3Array()
	for vi in faces[fi]:
		out.append(global_transform * verts[vi])
	return out


## Its colour when nothing's happening to it (icy blue when frozen).
var tint := Color.WHITE


## Spent (used this turn): darkened.
func set_dim(on: bool) -> void:
	body_material.albedo_color = tint * Color(0.45, 0.45, 0.45) if on else tint


## Picked to be used: tinted gold.
func set_glow(on: bool) -> void:
	body_material.albedo_color = Color(1.0, 0.88, 0.45) if on else tint


## Turned so the face showing `value` is on top.
func turn_up(value: int) -> void:
	var fi := face_values.find(value)
	if fi < 0:
		return
	var n: Vector3 = face_normals[fi].normalized()
	global_basis = Basis(Quaternion(n, Vector3.UP))


## Where it'd be lying flat on the face that's most nearly down now (the
## number it reads stays the same).
func flat_transform() -> Transform3D:
	var fi := int(_best_face().x)
	var n: Vector3 = (global_basis * face_normals[fi]).normalized()
	var b := Basis(Quaternion(n, Vector3.DOWN if read_down else Vector3.UP)) * global_basis
	return Transform3D(b.orthonormalized(), Vector3(global_position.x, rest_height(), global_position.z))


## How high its middle sits when it lies on a face.
func rest_height() -> float:
	var h := INF  # the nearest face (a coin lies on its flat)
	for fi in faces.size():
		h = minf(h, verts[faces[fi][0]].dot(face_normals[fi]))
	return h


func is_still() -> bool:
	return linear_velocity.length() < 0.35 and angular_velocity.length() < 0.7


## Carried in the cup: no physics, no collisions, positioned by the game.
func hold() -> void:
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	collision_layer = 0
	collision_mask = 0


## Lively: they spin and bounce about the tray.
static var LIVELY := _material(0.5, 0.5, false)
## Settling: no bounce left (absorbent: it takes the tray's and the other
## dice's bounce away too), so a die tipped on an edge drops onto a face
## instead of hopping on it till it's read in mid-air.
static var DEAD := _material(0.7, 1.0, true)


static func _material(friction: float, bounce: float, absorbent: bool) -> PhysicsMaterial:
	var m := PhysicsMaterial.new()
	m.friction = friction
	m.bounce = bounce
	m.absorbent = absorbent
	return m


## Late in a throw: done bouncing.
func settle() -> void:
	physics_material_override = DEAD


func let_go(velocity: Vector3, spin: Vector3) -> void:
	physics_material_override = LIVELY
	collision_layer = 1
	collision_mask = 1
	freeze = false
	linear_velocity = velocity
	angular_velocity = spin
