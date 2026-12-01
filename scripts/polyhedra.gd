class_name Polyhedra
## The convex solids used as dice. build(sides) returns:
##   verts    PackedVector3Array, scaled to the die's circumradius
##   faces    Array[PackedInt32Array], each wound CCW seen from outside
##   normals  Array[Vector3], outward face normals
##   values   PackedInt32Array, the number on each face (opposites sum to sides+1)
##   read_down  true for the d4, whose result is the face it lands on
## A d2 is a coin: a thin eight-sided disc, 1 on one face, 2 on the other
## (its rim faces count for nothing: value 0).

const PHI := 1.6180339887
const SIDES := [4, 6, 8, 10, 12, 20]
const RADIUS := {2: 1.05, 4: 1.35, 6: 1.1, 8: 1.15, 10: 1.1, 12: 1.1, 20: 1.3}  # a big d20, so its numbers read under the pixel filter
const SIZE := 0.72  # every die, all at once (Martin: 15% smaller, then "even smaller")


static func build(sides: int) -> Dictionary:
	var verts := _vertices(sides)
	var scale: float = RADIUS[sides] * SIZE / verts[0].length()
	for i in verts.size():
		verts[i] *= scale
	var faces := _hull_faces(verts)
	var normals: Array[Vector3] = []
	for f in faces:
		normals.append((verts[f[1]] - verts[f[0]]).cross(verts[f[2]] - verts[f[0]]).normalized())
	var values := _face_values(normals)
	if sides == 2:  # the coin: 1 up, 2 down, its rim nothing
		for i in normals.size():
			values[i] = 1 if normals[i].y > 0.9 else (2 if normals[i].y < -0.9 else 0)
	return {
		"verts": verts,
		"faces": faces,
		"normals": normals,
		"values": values,
		"read_down": sides == 4,
	}


static func _vertices(sides: int) -> PackedVector3Array:
	var v := PackedVector3Array()
	match sides:
		2:  # a coin: an eight-sided disc
			for k in 8:
				var t := (k + 0.5) * TAU / 8.0
				v.append(Vector3(cos(t), 0.22, sin(t)))
				v.append(Vector3(cos(t), -0.22, sin(t)))
		4:
			v = PackedVector3Array([Vector3(1, 1, 1), Vector3(1, -1, -1), Vector3(-1, 1, -1), Vector3(-1, -1, 1)])
		6:
			for x in [-1, 1]:
				for y in [-1, 1]:
					for z in [-1, 1]:
						v.append(Vector3(x, y, z))
		8:
			v = PackedVector3Array([Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD])
		10:
			# Pentagonal trapezohedron: two apexes, two staggered rings. The apex
			# height is what keeps each kite face planar.
			var a := 0.12
			var c := cos(PI / 5.0)
			var h := a * (1.0 + c) / (1.0 - c)
			v.append(Vector3(0, h, 0))
			v.append(Vector3(0, -h, 0))
			for k in 5:
				var t := k * TAU / 5.0
				v.append(Vector3(cos(t), a, sin(t)))
				v.append(Vector3(cos(t + PI / 5.0), -a, sin(t + PI / 5.0)))
		12:
			for x in [-1, 1]:
				for y in [-1, 1]:
					for z in [-1, 1]:
						v.append(Vector3(x, y, z))
			for s in [-1, 1]:
				for t in [-1, 1]:
					v.append(Vector3(0, s / PHI, t * PHI))
					v.append(Vector3(s / PHI, t * PHI, 0))
					v.append(Vector3(s * PHI, 0, t / PHI))
		20:
			for s in [-1, 1]:
				for t in [-1, 1]:
					v.append(Vector3(0, s, t * PHI))
					v.append(Vector3(s, t * PHI, 0))
					v.append(Vector3(s * PHI, 0, t))
	return v


## Brute-force convex hull: every plane through three vertices with all the
## others behind it is a face; gather its coplanar vertices and order them.
static func _hull_faces(v: PackedVector3Array) -> Array[PackedInt32Array]:
	var faces: Array[PackedInt32Array] = []
	var found: Array[Vector3] = []
	var n := v.size()
	for i in n:
		for j in range(i + 1, n):
			for k in range(j + 1, n):
				var nrm := (v[j] - v[i]).cross(v[k] - v[i])
				if nrm.length() < 1e-6:
					continue
				nrm = nrm.normalized()
				var d := nrm.dot(v[i])
				if d < 0.0:
					nrm = -nrm
					d = -d
				var is_face := true
				for m in n:
					if nrm.dot(v[m]) > d + 1e-4:
						is_face = false
						break
				if not is_face:
					continue
				var dup := false
				for e in found:
					if e.dot(nrm) > 0.9999:
						dup = true
						break
				if dup:
					continue
				found.append(nrm)
				var idx: Array[int] = []
				for m in n:
					if absf(nrm.dot(v[m]) - d) < 1e-4:
						idx.append(m)
				faces.append(_ordered(v, idx, nrm))
	return faces


static func _ordered(v: PackedVector3Array, idx: Array[int], nrm: Vector3) -> PackedInt32Array:
	var c := Vector3.ZERO
	for m in idx:
		c += v[m]
	c /= idx.size()
	var u := (v[idx[0]] - c).normalized()
	var w := nrm.cross(u)
	idx.sort_custom(func(p: int, q: int) -> bool:
		return atan2((v[p] - c).dot(w), (v[p] - c).dot(u)) < atan2((v[q] - c).dot(w), (v[q] - c).dot(u)))
	return PackedInt32Array(idx)


static func _face_values(normals: Array[Vector3]) -> PackedInt32Array:
	var count := normals.size()
	var vals := PackedInt32Array()
	vals.resize(count)
	vals.fill(0)
	var low := 1
	var high := count
	for i in count:
		if vals[i] != 0:
			continue
		var opp := -1
		for j in range(i + 1, count):
			if vals[j] == 0 and normals[i].dot(normals[j]) < -0.999:
				opp = j
				break
		vals[i] = low
		low += 1
		if opp != -1:
			vals[opp] = high
			high -= 1
	return vals
