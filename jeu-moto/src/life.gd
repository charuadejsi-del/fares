class_name Life
extends Node3D
## Circulation et passants.
const N_CARS := 20
const N_PEDS := 46
const N_WALK := 14
var city: City
var cars: Array = []
var peds: Array = []
var mm_peds: Array = []        # [hommes, femmes]
var light_mat: StandardMaterial3D
var rng := RandomNumberGenerator.new()
const PAINTS := [Color(0.44, 0.44, 0.43), Color(0.44, 0.44, 0.43), Color(0.44, 0.44, 0.43), Color(0.55, 0.57, 0.6), Color(0.55, 0.57, 0.6), Color(0.17, 0.18, 0.2), Color(0.05, 0.05, 0.06), Color(0.42, 0.05, 0.05), Color(0.07, 0.14, 0.3), Color(0.6, 0.56, 0.48)]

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
	if kind == "van" and rng.randf() < 0.75: return Color(0.44, 0.44, 0.43)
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
	_hill_path()
	for i in N_HILL:      # circulation sur la route du Maqam
		var kind: String = KINDS[[0, 4, 1, 2, 3, 0][i % 6]]; var d = CARS["sedan" if kind == "taxi" else kind]
		cars.append({hill = true, s = h_len * (i + 0.35) / N_HILL, ix = 0, tilt = Basis.IDENTITY, c = Vector3.INF, v = 8.0, pos = Vector3.ZERO, dir = Vector3.FORWARD, turn = false, wait = 0.0, vmax = rng.randf_range(9.5, 12.0), kind = kind, slot = per.get(kind, 0), hl = d.L * 0.5, r = d.r, spin = 0.0, nm = 0.0, side = 0.0, col = paint(kind)})
		per[kind] = per.get(kind, 0) + 1; _on_hill(cars[-1])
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

## boucle fermee : montee a droite, tour du monument, descente, demi-tour dans l'entree elargie
const N_HILL := 6
var h_pts := PackedVector3Array(); var h_arc := PackedFloat32Array(); var h_v := PackedFloat32Array(); var h_len := 0.0
func _hill_path() -> void:
	var h := city.hillroad; var up := []; var dn := []; var i0 := 0
	while h.arc[i0] < 12.0: i0 += 1
	for i in range(i0, h.exit_i + 1):
		var r := Vector3(h.right(i).x, 0, h.right(i).y); var wide := 1.0 - smoothstep(14.0, 40.0, h.arc[i]); var o := lerpf(2.35, 4.4, wide); up.append(h.pts[i] + r * o); dn.push_front(h.pts[i] - r * o)
	var path := []; path.append_array(up); var c := Vector3(Hill.EC.x, Hill.EH, Hill.EC.y)
	for k in 34: var a := lerpf(0.26, TAU - 0.26, k / 33.0); path.append(c + Vector3(cos(a), 0, sin(a)) * 29.0)
	path.append_array(dn); var A: Vector3 = dn[-1]; var B: Vector3 = up[0]; var m := (A + B) * 0.5; var t0: Vector3 = -h.tan[i0]
	for k in range(1, 9): var a := PI * k / 9.0; path.append(m + (A - m) * cos(a) + t0 * m.distance_to(A) * sin(a))
	for q in 2:      # adoucit les raccords
		var o := path.duplicate(); var n := path.size()
		for i in n: o[i] = (path[(i - 1 + n) % n] + path[i] * 2.0 + path[(i + 1) % n]) * 0.25
		path = o
	h_pts = PackedVector3Array(path); h_len = 0.0; var n := h_pts.size()
	for i in n: h_arc.append(h_len); h_len += h_pts[i].distance_to(h_pts[(i + 1) % n])
	for i in n:
		var a := h_pts[(i + 1) % n] - h_pts[i]; var b := h_pts[(i + 3) % n] - h_pts[(i + 2) % n]; var an := absf(Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z))); var R := maxf(3.0, (a.length() + b.length()) / maxf(an, 0.01)); h_v.append(clampf(sqrt(2.6 * R), 3.2, 14.0))
func _on_hill(c) -> void:
	var n := h_pts.size(); var i: int = c.ix
	while h_arc[i] > c.s or (i < n - 1 and h_arc[i + 1] <= c.s): i = (i + 1) % n
	c.ix = i; var a := h_pts[i]; var b := h_pts[(i + 1) % n]; var L := maxf(0.01, a.distance_to(b)); var d := (b - a) / L; var d2 := (h_pts[(i + 2) % n] - b).normalized(); var u: float = (c.s - h_arc[i]) / L
	c.pos = a.lerp(b, u); var f := d.lerp(d2, u).normalized(); c.dir = Vector3(f.x, 0, f.z).normalized(); c.tilt = Basis.looking_at(f, Vector3.UP); c.lim = h_v[i]

func _place_all(pp: Vector3) -> void:
	var nn := {}; var nf := {}
	for c in cars:
		var x := Transform3D(c.tilt if c.has("hill") else Basis(Vector3.UP, atan2(-c.dir.x, -c.dir.z)), c.pos)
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
		var hc: bool = c.has("hill")
		if hc: tv = minf(c.vmax, c.lim)
		elif not c.turn:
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
		c.spin = fposmod(c.spin - c.v * dt / c.r, TAU)
		if hc: c.s = fposmod(c.s + c.v * dt, h_len); _on_hill(c); continue
		c.t += c.v * dt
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
## Reperes mesures par tools/people.py sur les photos (metres) : entrejambe ou bas du manteau, bout des mains,
## ligne de separation bras / corps (x = sa + sb * y), taille, part du balancement transmise au manteau.
const PED := {
	man = {split = 0.75, hand = 0.712, sa = 0.349, sb = -0.151, h = 1.76, coat = 1.0},
	woman = {split = 0.38, hand = 0.68, sa = 0.368, sb = -0.199, h = 1.64, coat = 0.5}}
const TOPS := [
	[Color(0.5, 0.64, 0.84), Color(0.86, 0.85, 0.81), Color(0.33, 0.34, 0.36), Color(0.1, 0.1, 0.11), Color(0.5, 0.1, 0.1), Color(0.3, 0.36, 0.24), Color(0.72, 0.55, 0.2), Color(0.12, 0.18, 0.36)],
	[Color(0.64, 0.5, 0.36), Color(0.1, 0.1, 0.11), Color(0.38, 0.38, 0.4), Color(0.14, 0.18, 0.32), Color(0.44, 0.11, 0.15), Color(0.32, 0.35, 0.24), Color(0.76, 0.7, 0.6)]]

## Chaque sommet recoit son balancement : jambes autour de la hanche, bras autour de l'epaule.
func _ped_mesh(nm: String, mt: ShaderMaterial) -> Mesh:
	var L: Dictionary = PED[nm]; var hip: float = L.h * 0.52; var sh: float = L.h * 0.79
	var g := Geo.new(); g.add_mesh(mt, load("res://assets/ped_%s.obj" % nm), Transform3D.IDENTITY)
	var s = g.s[mt]
	for i in s.v.size():
		var p: Vector3 = s.v[i]; var ax := absf(p.x); var sg := signf(p.x); var amp := 0.0; var piv := 0.0
		if p.y > L.hand - 0.03 and p.y < sh and ax > L.sa + L.sb * p.y: amp = -0.36 * sg; piv = sh
		elif p.y < L.split: amp = 0.5 * sg; piv = hip
		elif p.y < hip: amp = 0.5 * sg * L.coat * smoothstep(hip, L.split, p.y) * smoothstep(0.0, 0.05, ax); piv = hip
		s.w[i] = Vector2(amp, piv)
	return g.mesh()

func _setup_peds() -> void:
	var mt := city.shm("ped2", {tex = City.tx("peds"), msk = City.tx("peds_m")})
	for k in 2:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true
		mm.mesh = _ped_mesh(["man", "woman"][k], mt); mm.instance_count = N_PEDS + N_WALK; mm_peds.append(mm)
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 20, 800)); add_child(mi)
	for i in N_PEDS:
		var bi := rng.randi() % 21; var L := _per(city.blocks[bi]); var k := 1 if rng.randf() < 0.42 else 0
		peds.append({b = bi, s = rng.randf() * L, d = 1.0 if rng.randf() < 0.5 else -1.0, v = rng.randf_range(1.15, 1.6) * (0.9 if k == 1 else 1.0), off = rng.randf_range(1.3, 2.7), dodge = 0.0, pos = Vector3.ZERO, kind = k})
		var tc: Color = TOPS[k][rng.randi() % TOPS[k].size()]
		peds[i].col = tc.srgb_to_linear(); peds[i].cust = Color(rng.randf(), rng.randf(), rng.randf(), 0.0); peds[i].sc = rng.randf_range(0.95, 1.04)
	for i in N_WALK:
		var k := 1 if i % 5 in [1, 3] else 0; var sd := 1.0 if i % 2 == 0 else -1.0; var tc: Color = TOPS[k][rng.randi() % TOPS[k].size()]; var h := city.hillroad
		peds.append({b = -1, sd = sd, s = lerpf(30.0, h.arc[h.exit_i] - 8.0, pow((i + 0.5) / N_WALK, 1.35)), d = 1.0 if rng.randf() < 0.5 else -1.0, v = rng.randf_range(1.05, 1.5), off = 0.0, dodge = 0.0, pos = Vector3.ZERO, kind = k, col = tc.srgb_to_linear(), cust = Color(rng.randf(), rng.randf(), rng.randf(), 0.0), sc = rng.randf_range(0.95, 1.04)})
	_tick_peds(0.0, Vector3(999, 0, 0), 0.0)

func _per(r: Rect2) -> float: return 2.0 * (r.size.x + r.size.y)
func _tick_peds(dt: float, pp: Vector3, pv: float) -> void:
	var shown := [0, 0]
	for i in peds.size():
		var p = peds[i]
		if p.b < 0:
			var h := city.hillroad; p.s += p.v * p.d * dt
			if p.s < 30.0 or p.s > h.arc[h.exit_i] - 6.0: p.d = -p.d; p.s = clampf(p.s, 30.0, h.arc[h.exit_i] - 6.0)
			var A := h.at(p.s); p.pos = A[0] + A[1] * p.sd * (h.width(A[3]) + 0.95) + Vector3.UP * City.CURB; var y2 := atan2(-A[2].x * p.d, -A[2].z * p.d); p.yaw = lerp_angle(p.get("yaw", y2), y2, minf(1.0, dt * 6.0))
			if Vector2(p.pos.x - pp.x, p.pos.z - pp.z).length() < 105.0:
				var mw: MultiMesh = mm_peds[p.kind]; var kw: int = shown[p.kind]; shown[p.kind] += 1
				mw.set_instance_transform(kw, Transform3D(Basis(Vector3.UP, p.yaw).scaled(Vector3.ONE * p.sc), p.pos)); mw.set_instance_color(kw, p.col); mw.set_instance_custom_data(kw, p.cust)
			continue
		var r: Rect2 = city.blocks[p.b]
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
			var mm: MultiMesh = mm_peds[p.kind]; var k: int = shown[p.kind]; shown[p.kind] += 1
			mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, p.yaw).scaled(Vector3.ONE * p.sc), p.pos)); mm.set_instance_color(k, p.col); mm.set_instance_custom_data(k, p.cust)
	for k in 2: mm_peds[k].visible_instance_count = shown[k]
