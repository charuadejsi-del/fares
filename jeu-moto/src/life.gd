class_name Life
extends Node3D
## Circulation et passants.
const N_CARS := 20
const N_PEDS := 46
var city: City
var cars: Array = []
var peds: Array = []
var mm_peds: MultiMesh
var light_mat: StandardMaterial3D
var rng := RandomNumberGenerator.new()
const PAINTS := [Color(0.52, 0.52, 0.51), Color(0.52, 0.52, 0.51), Color(0.52, 0.52, 0.51), Color(0.55, 0.57, 0.6), Color(0.55, 0.57, 0.6), Color(0.17, 0.18, 0.2), Color(0.05, 0.05, 0.06), Color(0.42, 0.05, 0.05), Color(0.07, 0.14, 0.3), Color(0.6, 0.56, 0.48)]

const CARS := {
	hatch = {L = 4.0, wh = 0.87, r = 0.31, wz = [0.82, 3.28]},
	sedan = {L = 4.36, wh = 0.87, r = 0.31, wz = [0.85, 3.48]},
	van = {L = 4.45, wh = 0.90, r = 0.32, wz = [0.90, 3.60]},
	suv = {L = 4.3, wh = 0.91, r = 0.35, wz = [0.86, 3.46]},
}
const KINDS := ["hatch", "sedan", "suv", "van", "taxi"]
var body_mat: ShaderMaterial
var meshes := {}          # carrosserie -> [circulation, lointaine, garee]
var mm_kind := {}
var mm_far := {}

func _lights() -> void:
	light_mat = StandardMaterial3D.new(); light_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; light_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; light_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	light_mat.albedo_texture = City.tx("glow"); light_mat.albedo_color = Color(1, 1, 1, 0); light_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var red := light_mat.duplicate(); red.albedo_color = Color(1, 0.05, 0.03, 0); lights = [light_mat, red]
	body_mat = city.shm("car", {tex = City.tx("cars"), mat = City.tx("cars_m")})

func car_mesh(kind: String, far := false) -> ArrayMesh:
	var base: String = "sedan" if kind == "taxi" else kind; var d = CARS[base]; var L: float = d.L; var wh: float = d.wh; var g := Geo.new()
	g.add_mesh(body_mat, load("res://assets/car_%s%s.obj" % [base, "_far" if far else ""]), Transform3D.IDENTITY)
	if kind == "taxi":      # enseigne lumineuse sur le toit
		var n0: int = g.s[body_mat].u.size(); g.box(body_mat, Vector3(0, 1.53, -0.1), Vector3(0.5, 0.13, 0.2))
		for k in range(n0, g.s[body_mat].u.size()): g.s[body_mat].u[k] = Vector2(6.5 * 64.0 / 512.0, 32.0 / 512.0)
	g.quad(blob(), Vector3(-wh - 0.3, 0.03, L / 2 + 0.3), Vector3(wh + 0.3, 0.03, L / 2 + 0.3), Vector3(wh + 0.3, 0.03, -L / 2 - 0.3), Vector3(-wh - 0.3, 0.03, -L / 2 - 0.3))
	if far: return g.mesh()
	var wm: Mesh = load("res://assets/wheel_%s.obj" % base)
	for z in d.wz:
		for s in [-1.0, 1.0]: g.add_mesh(body_mat, wm, Transform3D(Basis(Vector3.UP, 0.0 if s > 0.0 else PI), Vector3(s * (wh - 0.11), d.r, z - L / 2)), Color.WHITE, Vector2(d.r, z - L / 2))
	for x in [-wh + 0.27, wh - 0.27]:
		var q := 0.38; var zf := -L / 2 - 0.03; var zr := L / 2 + 0.03
		g.quad(light_mat, Vector3(x + q, 0.6 - q, zf), Vector3(x - q, 0.6 - q, zf), Vector3(x - q, 0.6 + q, zf), Vector3(x + q, 0.6 + q, zf))
		g.quad(lights[1], Vector3(x - q, 0.82 - q, zr), Vector3(x + q, 0.82 - q, zr), Vector3(x + q, 0.82 + q, zr), Vector3(x - q, 0.82 + q, zr))
	g.quad(light_mat, Vector3(-1.8, 0.05, -L / 2 - 0.2), Vector3(1.8, 0.05, -L / 2 - 0.2), Vector3(1.8, 0.05, -L / 2 - 7.5), Vector3(-1.8, 0.05, -L / 2 - 7.5))
	return g.mesh()

func _without_lights(m: ArrayMesh) -> ArrayMesh:
	var o := ArrayMesh.new()
	for i in m.get_surface_count():
		var mt := m.surface_get_material(i)
		if mt in lights: continue
		o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(i)); o.surface_set_material(o.get_surface_count() - 1, mt)
	return o

func paint(kind: String) -> Color:
	if kind == "taxi": return Color(0.92, 0.64, 0.04)
	if kind == "van" and rng.randf() < 0.75: return Color(0.52, 0.52, 0.51)
	return PAINTS[rng.randi() % PAINTS.size()]

var lights: Array = []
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
	city = c; rng.seed = 11; _lights()
	for k in KINDS:
		var near := car_mesh(k); meshes[k] = [near, car_mesh(k, true), _without_lights(near)]
	var per := {}
	for i in N_CARS:
		var a := Vector2i(rng.randi() % City.XS.size(), rng.randi() % City.ZS.size()); var nb := neigh(a); var b: Vector2i = nb[rng.randi() % nb.size()]
		var l := lane(a, b); var L: float = l[0].distance_to(l[1]); var kind: String = KINDS[[0, 1, 1, 2, 3, 4, 0, 1, 4, 2][i % 10]]
		var d = CARS["sedan" if kind == "taxi" else kind]
		cars.append({a = a, b = b, p0 = l[0], p1 = l[1], c = Vector3.INF, len = L, t = rng.randf_range(0.0, 0.85) * L, v = 6.0, pos = l[0], dir = (l[1] - l[0]).normalized(), turn = false, wait = 0.0, vmax = rng.randf_range(9.0, 13.0), next = Vector2i.ZERO,
			kind = kind, slot = per.get(kind, 0), hl = d.L * 0.5, r = d.r, spin = 0.0, nm = 0.0, side = 0.0, col = paint(kind)})
		per[kind] = per.get(kind, 0) + 1
	for k in per:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = meshes[k][0]; mm.instance_count = per[k]; mm_kind[k] = mm
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 20, 800)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)      # l'ombre au sol est un disque : pas de rayures sur la carrosserie
		var mf := MultiMesh.new(); mf.transform_format = MultiMesh.TRANSFORM_3D; mf.use_colors = true; mf.mesh = meshes[k][1]; mf.instance_count = per[k]; mm_far[k] = mf
		var mj := MultiMeshInstance3D.new(); mj.multimesh = mf; mj.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 20, 800)); mj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mj)
	_place_all(Vector3(2.7, 0, 150))
	# voitures garees : par zones, deux carrosseries par zone, modele simplifie au loin
	var zones := {}
	for t in city.parked:
		var k := Vector2i(floori(t.origin.x / 42.0), floori(t.origin.z / 42.0))
		if not zones.has(k): zones[k] = {}
		var kind: String = KINDS[absi(k.x * 3 + k.y * 5) % 4]
		if not zones[k].has(kind): zones[k][kind] = []
		zones[k][kind].append(t)
	for k in zones:
		for kind in zones[k]:
			var list: Array = zones[k][kind]; var o := Vector3(k.x * 42 + 21, list[0].origin.y, k.y * 42 + 21)
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = meshes[kind][2]; mm.instance_count = list.size()
			for i in list.size(): mm.set_instance_transform(i, list[i].translated(-o)); mm.set_instance_color(i, paint(kind))
			var q := MultiMeshInstance3D.new(); q.multimesh = mm; q.position = o; q.visibility_range_end = 55.0; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(q)
			var m2: MultiMesh = mm.duplicate(); m2.mesh = meshes[kind][1]; var q2 := MultiMeshInstance3D.new(); q2.multimesh = m2; q2.position = o; q2.visibility_range_begin = 55.0; q2.visibility_range_end = 240.0; q2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(q2)
	_setup_peds()

func _place_all(pp: Vector3) -> void:
	var nn := {}; var nf := {}
	for c in cars:
		var x := Transform3D(Basis(Vector3.UP, atan2(-c.dir.x, -c.dir.z)), c.pos)
		if absf(c.pos.x - pp.x) + absf(c.pos.z - pp.z) < 130.0:
			var k: int = nn.get(c.kind, 0); var mm: MultiMesh = mm_kind[c.kind]; nn[c.kind] = k + 1
			mm.set_instance_transform(k, x); mm.set_instance_color(k, c.col); mm.set_instance_custom_data(k, Color(c.spin, 0, 0, 0))
		else:
			var k: int = nf.get(c.kind, 0); var mm: MultiMesh = mm_far[c.kind]; nf[c.kind] = k + 1
			mm.set_instance_transform(k, x); mm.set_instance_color(k, c.col)
	for k in mm_kind: mm_kind[k].visible_instance_count = nn.get(k, 0); mm_far[k].visible_instance_count = nf.get(k, 0)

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
		c.t += c.v * dt; c.spin = fposmod(c.spin - c.v * dt / c.r, TAU)
		if c.t >= c.len: _advance(c)
		var u: float = clampf(c.t / c.len, 0.0, 1.0)
		if c.turn:
			c.pos = c.p0.lerp(c.c, u).lerp(c.c.lerp(c.p1, u), u); var d2: Vector3 = (c.c - c.p0).lerp(c.p1 - c.c, u)
			if d2.length() > 0.01: c.dir = d2.normalized()
		else: c.pos = c.p0.lerp(c.p1, u)
	_place_all(pp)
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
		peds[i].col = tops[rng.randi() % tops.size()]; peds[i].cust = Color(rng.randf(), rng.randf(), rng.randf(), 1.0 if rng.randf() < 0.35 else 0.0)
	_tick_peds(0.0, Vector3(999, 0, 0), 0.0)

func _per(r: Rect2) -> float: return 2.0 * (r.size.x + r.size.y)
func _tick_peds(dt: float, pp: Vector3, pv: float) -> void:
	var shown := 0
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
		if near < 105.0:
			mm_peds.set_instance_transform(shown, Transform3D(Basis(Vector3.UP, p.yaw), p.pos)); mm_peds.set_instance_color(shown, p.col); mm_peds.set_instance_custom_data(shown, p.cust); shown += 1
	mm_peds.visible_instance_count = shown
