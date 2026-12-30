class_name Geo
extends RefCounted
## Assembleur de maillages : une surface par materiau, pour limiter les appels de dessin.
var s := {}

func _b(mat):
	if not s.has(mat):
		s[mat] = {v = PackedVector3Array(), n = PackedVector3Array(), t = PackedFloat32Array(), u = PackedVector2Array(), w = PackedVector2Array(), c = PackedColorArray(), i = PackedInt32Array()}
	return s[mat]

## a bas-gauche, b bas-droite, c haut-droite, d haut-gauche (vu de face)
func quad(mat, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv := Rect2(0, 0, 1, 1), cb := Color.WHITE, ct := Color(-1, 0, 0), seed2 := Vector2.ZERO) -> void:
	var g = _b(mat)
	var k: int = g.v.size()
	if ct.r < 0.0: ct = cb
	var r := (b - a).normalized()
	var n := r.cross(d - a).normalized()
	g.v.append_array([a, b, c, d])
	g.n.append_array([n, n, n, n])
	for q in 4: g.t.append_array([r.x, r.y, r.z, 1.0])
	var e := uv.end
	g.u.append_array([Vector2(uv.position.x, e.y), e, Vector2(e.x, uv.position.y), uv.position])
	g.w.append_array([seed2, seed2, seed2, seed2])
	g.c.append_array([cb, cb, ct, ct])
	g.i.append_array([k, k + 2, k + 1, k, k + 3, k + 2])

func tri(mat, a: Vector3, b: Vector3, c: Vector3) -> void: quad(mat, a, b, c, c)

func top(mat, x0: float, z0: float, x1: float, z1: float, y: float, sc := 1.0, col := Color.WHITE) -> void:
	quad(mat, Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0), Vector3(x0, y, z0), Rect2(x0 * sc, z0 * sc, (x1 - x0) * sc, (z1 - z0) * sc), col)

func box(mat, c: Vector3, sz: Vector3, col := Color.WHITE, sc := 1.0, yaw := 0.0, bottom := false) -> void:
	var h := sz * 0.5
	var bs := Basis(Vector3.UP, yaw)
	var p := func(x, y, z): return c + bs * Vector3(x * h.x, y * h.y, z * h.z)
	quad(mat, p.call(-1, -1, 1), p.call(1, -1, 1), p.call(1, 1, 1), p.call(-1, 1, 1), Rect2(0, 0, sz.x * sc, sz.y * sc), col)
	quad(mat, p.call(1, -1, -1), p.call(-1, -1, -1), p.call(-1, 1, -1), p.call(1, 1, -1), Rect2(0, 0, sz.x * sc, sz.y * sc), col)
	quad(mat, p.call(1, -1, 1), p.call(1, -1, -1), p.call(1, 1, -1), p.call(1, 1, 1), Rect2(0, 0, sz.z * sc, sz.y * sc), col)
	quad(mat, p.call(-1, -1, -1), p.call(-1, -1, 1), p.call(-1, 1, 1), p.call(-1, 1, -1), Rect2(0, 0, sz.z * sc, sz.y * sc), col)
	quad(mat, p.call(-1, 1, 1), p.call(1, 1, 1), p.call(1, 1, -1), p.call(-1, 1, -1), Rect2(0, 0, sz.x * sc, sz.z * sc), col)
	if bottom: quad(mat, p.call(-1, -1, -1), p.call(1, -1, -1), p.call(1, -1, 1), p.call(-1, -1, 1), Rect2(0, 0, sz.x * sc, sz.z * sc), col * Color(0.6, 0.6, 0.6))

func tube(mat, a: Vector3, b: Vector3, r0: float, r1: float, seg := 8, col := Color.WHITE, uv := Vector2(1, 1), cap := true) -> void:
	var g = _b(mat)
	var d := (b - a).normalized()
	var x := d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.UP).normalized()
	var z := d.cross(x)
	var k: int = g.v.size()
	for i in seg + 1:
		var an := TAU * i / seg
		var o := x * cos(an) + z * sin(an)
		for e in 2:
			g.v.append((a + o * r0) if e == 0 else (b + o * r1)); g.n.append(o)
			var t := (z * cos(an) - x * sin(an)); g.t.append_array([t.x, t.y, t.z, 1.0])
			g.u.append(Vector2(float(i) / seg * uv.x, uv.y * (1 - e))); g.w.append(Vector2.ZERO); g.c.append(col)
	for i in seg:
		var q := k + i * 2
		g.i.append_array([q, q + 1, q + 2, q + 1, q + 3, q + 2])
	if cap:
		var m: int = g.v.size()
		g.v.append(b); g.n.append(d); g.t.append_array([x.x, x.y, x.z, 1.0]); g.u.append(Vector2.ZERO); g.w.append(Vector2.ZERO); g.c.append(col)
		for i in seg + 1:
			var an := TAU * i / seg
			g.v.append(b + (x * cos(an) + z * sin(an)) * r1); g.n.append(d); g.t.append_array([x.x, x.y, x.z, 1.0]); g.u.append(Vector2.ZERO); g.w.append(Vector2.ZERO); g.c.append(col)
		for i in seg: g.i.append_array([m, m + 2 + i, m + 1 + i])

## grille lissee : P[i][j]. closed = boucle sur j. uvw > 0 : UV planaires (x, z). mask[i][j] = 0 : cellule sautee.
func grid(mat, P: Array, col := Color.WHITE, uvs := Vector2(1, 1), closed := false, uvw := 0.0, mask = null, cols = null, flip := false) -> void:
	var g = _b(mat); var ns := P.size(); var nr: int = P[0].size(); var k0: int = g.v.size(); var nc := nr + 1 if closed else nr
	for i in ns:
		for jj in nc:
			var j := jj % nr
			var p: Vector3 = P[i][j]
			var a: Vector3 = P[maxi(i - 1, 0)][j]; var b: Vector3 = P[mini(i + 1, ns - 1)][j]
			var c: Vector3 = P[i][(j - 1 + nr) % nr] if closed else P[i][maxi(j - 1, 0)]; var d: Vector3 = P[i][(j + 1) % nr] if closed else P[i][mini(j + 1, nr - 1)]
			var du := d - c; var dv := b - a; var n := du.cross(dv)
			if n.length_squared() < 1e-12: n = Vector3.UP
			n = n.normalized() * (-1.0 if flip else 1.0)
			var t := du.normalized() if du.length_squared() > 1e-12 else Vector3.RIGHT
			g.v.append(p); g.n.append(n); g.t.append_array([t.x, t.y, t.z, 1.0])
			g.u.append(Vector2(p.x, p.z) * uvw if uvw > 0.0 else Vector2(float(jj) / (nc - 1) * uvs.x, float(i) / (ns - 1) * uvs.y))
			g.w.append(Vector2.ZERO); g.c.append(cols[i][j] if cols != null else col)
	for i in ns - 1:
		for j in nc - 1:
			if mask != null and mask[i][j] == 0: continue
			var q := k0 + i * nc + j
			if flip: g.i.append_array([q, q + 1, q + nc + 1, q, q + nc + 1, q + nc])
			else: g.i.append_array([q, q + nc + 1, q + 1, q, q + nc, q + nc + 1])

func add_mesh(mat, m: Mesh, x: Transform3D, col := Color.WHITE, uv2 := Vector2.ZERO) -> void:
	var g = _b(mat)
	for si in m.get_surface_count():
		var a := m.surface_get_arrays(si)
		var k: int = g.v.size()
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var us = a[Mesh.ARRAY_TEX_UV]
		for i in vs.size():
			g.v.append(x * vs[i]); g.n.append((x.basis * ns[i]).normalized()); g.t.append_array([1.0, 0.0, 0.0, 1.0])
			g.u.append(us[i] if us != null else Vector2.ZERO); g.w.append(uv2); g.c.append(col)
		var ix = a[Mesh.ARRAY_INDEX]
		if ix != null and ix.size() > 0:
			for i in ix: g.i.append(k + i)
		else:
			for i in vs.size(): g.i.append(k + i)

func mesh() -> ArrayMesh:
	var m := ArrayMesh.new()
	for mat in s:
		var g = s[mat]
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = g.v; a[Mesh.ARRAY_NORMAL] = g.n; a[Mesh.ARRAY_TANGENT] = g.t
		a[Mesh.ARRAY_TEX_UV] = g.u; a[Mesh.ARRAY_TEX_UV2] = g.w; a[Mesh.ARRAY_COLOR] = g.c; a[Mesh.ARRAY_INDEX] = g.i
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(m.get_surface_count() - 1, mat)
	return m

func node(parent: Node, shadow := true, far := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh()
	if not shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if far > 0.0: mi.visibility_range_end = far
	parent.add_child(mi)
	return mi

## version allegee d'un maillage : garde environ `ratio` des triangles de chaque surface
static func simplify(src: ArrayMesh, ratio: float) -> ArrayMesh:
	var o := ArrayMesh.new(); o.blend_shape_mode = src.blend_shape_mode
	for i in src.get_surface_count():
		var a := src.surface_get_arrays(i); var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a); im.generate_lods(60.0, 25.0, [])
		var idx = a[Mesh.ARRAY_INDEX]; var n: int = idx.size() if idx != null else 0; var best := 1e9
		for l in im.get_surface_lod_count(0):
			var q := im.get_surface_lod_indices(0, l); var e := absf(log(maxf(q.size(), 3.0) / maxf(n * ratio, 3.0))); if e < best and q.size() >= 3: best = e; a[Mesh.ARRAY_INDEX] = q
		o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, src.surface_get_format(i) & ~((1 << Mesh.ARRAY_FORMAT_CUSTOM_BASE) - 1)); o.surface_set_material(i, src.surface_get_material(i))
	return o
static func tris(m: Mesh) -> int:
	var n := 0; for i in m.get_surface_count(): n += (m as ArrayMesh).surface_get_array_index_len(i) / 3
	return n
