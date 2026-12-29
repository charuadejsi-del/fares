class_name Life
extends Node3D
## Circulation et passants.
const N_CARS := 20
const N_PEDS := 46
var city: City
var cars: Array = []
var peds: Array = []
var mm_cars: MultiMesh
var mm_peds: MultiMesh
var light_mat: StandardMaterial3D
var rng := RandomNumberGenerator.new()
const PAINTS := [Color(1, 1, 1), Color(1, 1, 1), Color(0.62, 0.64, 0.66), Color(0.12, 0.13, 0.15), Color(0.42, 0.05, 0.05), Color(0.08, 0.16, 0.34), Color(0.95, 0.72, 0.12), Color(0.55, 0.5, 0.42)]

static func wheel(g: Geo, rub, rim, c: Vector3, r: float, w: float, side := 1.0) -> void:
	# seule la face visible est detaillee
	var a := Vector3(w / 2, 0, 0) * side
	g.tube(rub, c - a, c + a * 0.8, r, r, 14, Color.WHITE, Vector2(1, 1), false); g.tube(rub, c + a * 0.8, c + a, r, r * 0.9, 14)
	g.tube(rim, c + a * 0.9, c + a * 1.04, r * 0.68, r * 0.64, 14, Color(0.10, 0.10, 0.105))
	for k in 5:
		var an := TAU * k / 5.0; var d := Vector3(0, cos(an), sin(an)); var t := Vector3(0, -sin(an), cos(an)); var o := c + a * 1.09
		var q := [o + d * r * 0.08 - t * r * 0.09, o + d * r * 0.08 + t * r * 0.09, o + d * r * 0.63 + t * r * 0.13, o + d * r * 0.63 - t * r * 0.13]
		if side > 0: g.quad(rim, q[1], q[0], q[3], q[2], Rect2(0, 0, 1, 1), Color(1, 1, 1))
		else: g.quad(rim, q[0], q[1], q[2], q[3], Rect2(0, 0, 1, 1), Color(1, 1, 1))

func car_mesh(far := false) -> ArrayMesh:
	var g := Geo.new()
	var body: ShaderMaterial = _body if _body else city.shm("car", {tex = City.tx("car"), msk = City.tx("car_m")})
	_body = body
	g.add_mesh(body, load("res://assets/car_%s.obj" % ("far" if far else "body")), Transform3D.IDENTITY)
	if far:
		var bk := StandardMaterial3D.new(); bk.albedo_color = Color(0.03, 0.03, 0.032); bk.roughness = 0.9; bk.vertex_color_use_as_albedo = false
		for z in [-1.18, 1.36]: g.tube(bk, Vector3(-0.8, 0.31, z), Vector3(0.8, 0.31, z), 0.31, 0.31, 8); g.tube(bk, Vector3(0.8, 0.31, z), Vector3(-0.8, 0.31, z), 0.31, 0.31, 8)
		g.box(bk, Vector3(0, 0.42, 0), Vector3(1.3, 0.42, 3.3)); g.quad(blob(), Vector3(-1.15, 0.03, 2.2), Vector3(1.15, 0.03, 2.2), Vector3(1.15, 0.03, -2.2), Vector3(-1.15, 0.03, -2.2)); return g.mesh()
	var blk := StandardMaterial3D.new(); blk.albedo_color = Color(0.03, 0.03, 0.032); blk.roughness = 0.85
	var rim := StandardMaterial3D.new(); rim.albedo_color = Color(0.55, 0.56, 0.58); rim.metallic = 0.3; rim.roughness = 0.4; rim.vertex_color_use_as_albedo = true
	g.box(blk, Vector3(0, 0.42, 0), Vector3(1.3, 0.42, 3.3))
	for x in [-0.7, 0.7]:
		for z in [-1.18, 1.36]: wheel(g, blk, rim, Vector3(x, 0.31, z), 0.31, 0.2, signf(x))
	for x in [-0.88, 0.88]: g.box(body, Vector3(x, 0.98, -0.62), Vector3(0.18, 0.13, 0.1), Color.WHITE, 0.0)
	var i: int = 0
	var gb = g.s[body]
	for k in range(gb.u.size() - 40, gb.u.size()): gb.u[k] = Vector2(420 / 1024.0, 300 / 1024.0)
	light_mat = StandardMaterial3D.new(); light_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; light_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; light_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	light_mat.albedo_texture = City.tx("glow"); light_mat.vertex_color_use_as_albedo = false; light_mat.albedo_color = Color(1, 1, 1, 0); light_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var red := light_mat.duplicate(); red.albedo_color = Color(1, 0.05, 0.03, 0); lights = [light_mat, red]
	for x in [-0.6, 0.6]:
		var q := 0.36
		g.quad(light_mat, Vector3(x + q, 0.78 - q, -1.98), Vector3(x - q, 0.78 - q, -1.98), Vector3(x - q, 0.78 + q, -1.98), Vector3(x + q, 0.78 + q, -1.98))
		g.quad(red, Vector3(x - q, 0.98 - q, 1.96), Vector3(x + q, 0.98 - q, 1.96), Vector3(x + q, 0.98 + q, 1.96), Vector3(x - q, 0.98 + q, 1.96))
	g.quad(light_mat, Vector3(-1.8, 0.05, -2.2), Vector3(1.8, 0.05, -2.2), Vector3(1.8, 0.05, -9), Vector3(-1.8, 0.05, -9))
	g.quad(blob(), Vector3(-1.15, 0.03, 2.2), Vector3(1.15, 0.03, 2.2), Vector3(1.15, 0.03, -2.2), Vector3(-1.15, 0.03, -2.2))
	return g.mesh()
var lights: Array = []
var _body: ShaderMaterial
static var _blob: StandardMaterial3D
static func blob() -> StandardMaterial3D:
	if _blob == null:
		_blob = StandardMaterial3D.new(); _blob.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _blob.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _blob.albedo_texture = City.tx("blob"); _blob.albedo_color = Color(1, 1, 1, 0.8)
	return _blob

func set_night(n: float) -> void:
	lights[0].albedo_color = Color(1.0, 0.93, 0.8, 0.75 * n); lights[1].albedo_color = Color(1.0, 0.05, 0.03, 0.9 * n)

func npos(n: Vector2i) -> Vector3: return Vector3(City.XS[n.x], 0, City.ZS[n.y])
func neigh(n: Vector2i) -> Array:
	var o := []
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var q: Vector2i = n + d
		if q.x >= 0 and q.x < City.XS.size() and q.y >= 0 and q.y < City.ZS.size(): o.append(q)
	return o
func lane(a: Vector2i, b: Vector2i) -> Array:
	var d := (npos(b) - npos(a)).normalized(); var r := d.cross(Vector3.UP)
	var along_z := absf(d.z) > 0.5
	var off := 2.7 if along_z and a.x == 0 else 2.0
	var ma := 6.5 if along_z else City.hw(a.x); var mb := 6.5 if along_z else City.hw(b.x)
	return [npos(a) + d * (ma + 0.5) + r * off, npos(b) - d * (mb + 5.6) + r * off]

func setup(c: City) -> void:
	city = c; rng.seed = 11
	var m := car_mesh()
	mm_cars = MultiMesh.new(); mm_cars.transform_format = MultiMesh.TRANSFORM_3D; mm_cars.use_colors = true; mm_cars.mesh = m; mm_cars.instance_count = N_CARS
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm_cars; mi.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 20, 800)); add_child(mi)
	for i in N_CARS:
		var a := Vector2i(rng.randi() % City.XS.size(), rng.randi() % City.ZS.size()); var nb := neigh(a); var b: Vector2i = nb[rng.randi() % nb.size()]
		var l := lane(a, b); var L: float = l[0].distance_to(l[1])
		cars.append({a = a, b = b, p0 = l[0], p1 = l[1], c = Vector3.INF, len = L, t = rng.randf_range(0.0, 0.85) * L, v = 6.0, pos = l[0], dir = (l[1] - l[0]).normalized(), turn = false, wait = 0.0, vmax = rng.randf_range(9.0, 13.0), next = Vector2i.ZERO})
		mm_cars.set_instance_color(i, PAINTS[rng.randi() % PAINTS.size()])
		_place(i)
	# voitures garees, par zones
	var zones := {}
	for t in city.parked:
		var k := Vector2i(floori(t.origin.x / 42.0), floori(t.origin.z / 42.0))
		if not zones.has(k): zones[k] = []
		zones[k].append(t)
	var fm := car_mesh(true)
	for k in zones:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = _parked_mesh(m); mm.instance_count = zones[k].size()
		var o := Vector3(k.x * 42 + 21, 0, k.y * 42 + 21)
		for i in zones[k].size(): mm.set_instance_transform(i, zones[k][i].translated(-o)); mm.set_instance_color(i, PAINTS[rng.randi() % PAINTS.size()])
		var q := MultiMeshInstance3D.new(); q.multimesh = mm; q.position = o; q.visibility_range_end = 58.0; add_child(q)
		var m2: MultiMesh = mm.duplicate(); m2.mesh = fm; var q2 := MultiMeshInstance3D.new(); q2.multimesh = m2; q2.position = o; q2.visibility_range_begin = 58.0; q2.visibility_range_end = 260.0; q2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(q2)
	_setup_peds()

var _pmesh: ArrayMesh
func _parked_mesh(m: ArrayMesh) -> ArrayMesh:
	if _pmesh: return _pmesh
	_pmesh = ArrayMesh.new()
	for i in m.get_surface_count():
		var mt := m.surface_get_material(i)
		if mt in lights: continue
		_pmesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(i)); _pmesh.surface_set_material(_pmesh.get_surface_count() - 1, mt)
	return _pmesh

func _place(i: int) -> void:
	var c = cars[i]
	mm_cars.set_instance_transform(i, Transform3D(Basis(Vector3.UP, atan2(-c.dir.x, -c.dir.z)), c.pos))

func tick(dt: float, time: float, pp: Vector3, _pv: float) -> void:
	for i in cars.size():
		var c = cars[i]
		var tv: float = c.vmax if not c.turn else 5.5
		if not c.turn:
			var left: float = c.len - c.t
			var ax := 0 if absf(c.dir.z) > 0.5 else 1
			if left < 26.0:
				if City.phase(c.b.x, c.b.y, ax, time) != 0 and left > 0.0: tv = minf(tv, maxf(0.0, (left - 0.6) * 0.7))
				else: tv = minf(tv, 5.5 + left * 0.35)
		var gap := 99.0
		var fwd: Vector3 = c.dir
		for j in cars.size():
			if j == i: continue
			var o = cars[j]; var d: Vector3 = o.pos - c.pos
			if absf(d.x) > 18.0 or absf(d.z) > 18.0: continue
			var f := d.dot(fwd)
			if f > 0.0 and f < 18.0 and absf(d.cross(fwd).y) < 1.7 and fwd.dot(o.dir) > -0.5: gap = minf(gap, f - 4.3)
		if c.wait > 5.0: gap = 99.0
		var pd := pp - Vector3(c.pos); var pf := pd.dot(fwd)
		if pf > 0.0 and pf < 16.0 and absf(pd.cross(fwd).y) < 1.6: gap = minf(gap, pf - 3.4)
		if gap < 14.0: tv = minf(tv, maxf(0.0, gap * 0.9))
		c.v = move_toward(c.v, tv, (9.0 if tv < c.v else 3.2) * dt)
		c.wait = c.wait + dt if c.v < 0.3 and gap < 2.0 else maxf(0.0, c.wait - dt * 2.0)
		c.t += c.v * dt
		if c.t >= c.len: _advance(c)
		var u: float = clampf(c.t / c.len, 0.0, 1.0)
		if c.turn:
			c.pos = c.p0.lerp(c.c, u).lerp(c.c.lerp(c.p1, u), u); var d2: Vector3 = (c.c - c.p0).lerp(c.p1 - c.c, u)
			if d2.length() > 0.01: c.dir = d2.normalized()
		else: c.pos = c.p0.lerp(c.p1, u)
		_place(i)
	_tick_peds(dt, pp, _pv)

func _advance(c) -> void:
	c.t = 0.0
	if not c.turn:
		var o := neigh(c.b); o.erase(c.a); c.next = o[rng.randi() % o.size()]
		var l := lane(c.b, c.next); var d0: Vector3 = c.dir; var d1: Vector3 = (npos(c.next) - npos(c.b)).normalized()
		c.p0 = c.p1; c.p1 = l[0]
		if absf(d0.dot(d1)) > 0.9: c.c = (c.p0 + c.p1) / 2
		elif absf(d0.z) > 0.5: c.c = Vector3(c.p0.x, 0, c.p1.z)
		else: c.c = Vector3(c.p1.x, 0, c.p0.z)
		c.len = (c.p0.distance_to(c.c) + c.c.distance_to(c.p1)) * 0.9; c.turn = true
	else:
		c.a = c.b; c.b = c.next; var l := lane(c.a, c.b)
		c.p0 = l[0]; c.p1 = l[1]; c.len = c.p0.distance_to(c.p1); c.dir = (c.p1 - c.p0).normalized(); c.turn = false

## --- passants ---
static func body_part(g: Geo, mat, part: String, x: Transform3D, amp: float, pivot: float, kind: int) -> void:
	g.add_mesh(mat, load("res://assets/p_" + part + ".obj"), x, Color.WHITE, Vector2(amp, pivot + 10.0 * kind))

func _setup_peds() -> void:
	var g := Geo.new(); var mt := city.shm("ped", {tex = City.tx("rider")})
	body_part(g, mt, "torso", Transform3D(Basis.IDENTITY.scaled(Vector3(0.92, 1.0, 0.92)), Vector3(0, 1.42, 0)), 0.0, 0.0, 0)
	for s in [-1.0, 1.0]:
		body_part(g, mt, "thigh", Transform3D(Basis.IDENTITY.scaled(Vector3(0.9, 1, 0.9)), Vector3(0.095 * s, 0.93, 0)), 0.5 * s, 0.93, 1)
		body_part(g, mt, "shin", Transform3D(Basis.IDENTITY.scaled(Vector3(0.9, 1, 0.9)), Vector3(0.095 * s, 0.50, 0)), 0.5 * s, 0.93, 1)
		var bx := BoxMesh.new(); bx.size = Vector3(0.1, 0.09, 0.27); g.add_mesh(mt, bx, Transform3D(Basis.IDENTITY, Vector3(0.095 * s, 0.045, -0.05)), Color.WHITE, Vector2(0.5 * s, 0.93 + 40.0))
		var tl := Basis(Vector3.BACK, 0.13 * s)
		body_part(g, mt, "uparm", Transform3D(tl.scaled(Vector3(0.9, 1, 0.9)), Vector3(0.19 * s, 1.38, 0)), -0.42 * s, 1.38, 0)
		body_part(g, mt, "forearm", Transform3D(Basis(Vector3.RIGHT, 0.25).scaled(Vector3(0.9, 1, 0.9)), Vector3(0.235 * s, 1.1, 0)), -0.42 * s, 1.38, 0)
		body_part(g, mt, "hand", Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0.24 * s, 0.86, -0.06)), -0.42 * s, 1.38, 2)
	body_part(g, mt, "neck", Transform3D(Basis.IDENTITY.scaled(Vector3(0.8, 1, 0.8)), Vector3(0, 1.53, 0)), 0.0, 0.0, 2)
	var sp := SphereMesh.new(); sp.radius = 0.5; sp.height = 1.0; sp.radial_segments = 9; sp.rings = 5
	g.add_mesh(mt, sp, Transform3D(Basis.IDENTITY.scaled(Vector3(0.165, 0.235, 0.2)), Vector3(0, 1.625, -0.012)), Color.WHITE, Vector2(0, 20.0))
	g.add_mesh(mt, sp, Transform3D(Basis(Vector3.RIGHT, -0.45).scaled(Vector3(0.185, 0.215, 0.21)), Vector3(0, 1.655, 0.022)), Color.WHITE, Vector2(0, 30.0))
	var bl := Geo.new()
	mm_peds = MultiMesh.new(); mm_peds.transform_format = MultiMesh.TRANSFORM_3D; mm_peds.use_colors = true; mm_peds.use_custom_data = true; mm_peds.mesh = g.mesh(); mm_peds.instance_count = N_PEDS
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm_peds; mi.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 20, 800)); add_child(mi)
	var tops := [Color(0.5, 0.08, 0.08), Color(0.85, 0.83, 0.78), Color(0.1, 0.2, 0.42), Color(0.12, 0.13, 0.14), Color(0.25, 0.36, 0.22), Color(0.72, 0.5, 0.16), Color(0.45, 0.25, 0.42), Color(0.35, 0.36, 0.38)]
	for i in N_PEDS:
		var bi := rng.randi() % 21; var L := _per(city.blocks[bi])
		peds.append({b = bi, s = rng.randf() * L, d = 1.0 if rng.randf() < 0.5 else -1.0, v = rng.randf_range(1.15, 1.6), off = rng.randf_range(1.3, 2.7), dodge = 0.0, pos = Vector3.ZERO})
		mm_peds.set_instance_color(i, tops[rng.randi() % tops.size()]); mm_peds.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), 1.0 if rng.randf() < 0.35 else 0.0))
	_tick_peds(0.0, Vector3(999, 0, 0), 0.0)

func _per(r: Rect2) -> float: return 2.0 * (r.size.x + r.size.y)
func _tick_peds(dt: float, pp: Vector3, pv: float) -> void:
	for i in peds.size():
		var p = peds[i]; var r: Rect2 = city.blocks[p.b]
		var near: float = Vector2(p.pos.x - pp.x, p.pos.z - pp.z).length()
		var want := 1.0 if near < 3.0 + pv * 0.35 and pv > 1.5 else 0.0
		p.dodge = move_toward(p.dodge, want, dt * (6.0 if want > 0.0 else 1.0))
		var q := r.grow(-lerpf(p.off, 3.65, p.dodge)); var L := _per(q)
		p.s = fposmod(p.s + p.v * p.d * dt, L); var s: float = p.s; var pos: Vector2; var dir: Vector2
		if s < q.size.x: pos = q.position + Vector2(s, 0); dir = Vector2(1, 0)
		elif s < q.size.x + q.size.y: pos = Vector2(q.end.x, q.position.y + s - q.size.x); dir = Vector2(0, 1)
		elif s < 2 * q.size.x + q.size.y: pos = Vector2(q.end.x - (s - q.size.x - q.size.y), q.end.y); dir = Vector2(-1, 0)
		else: pos = Vector2(q.position.x, q.end.y - (s - 2 * q.size.x - q.size.y)); dir = Vector2(0, -1)
		dir *= p.d; p.pos = Vector3(pos.x, City.CURB, pos.y)
		var yaw := atan2(-dir.x, -dir.y); p.yaw = lerp_angle(p.get("yaw", yaw), yaw, minf(1.0, dt * 6.0))
		mm_peds.set_instance_transform(i, Transform3D(Basis(Vector3.UP, p.yaw), p.pos))
