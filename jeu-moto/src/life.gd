class_name Life
extends Node3D
## Circulation et passants.
const N_CARS := 22
var N_PEDS := 92 if Gfx.PC else 44
var N_WALK := 18 if Gfx.PC else 10
var city: City
var cars: Array = []
var peds: Array = []
var rng := RandomNumberGenerator.new()
## teintes de carrosserie (lineaires) : le blanc et les gris dominent a Alger
const PAINTS := [Color(0.70, 0.70, 0.68), Color(0.70, 0.70, 0.68), Color(0.68, 0.68, 0.67), Color(0.36, 0.37, 0.39), Color(0.36, 0.37, 0.39), Color(0.10, 0.105, 0.11), Color(0.012, 0.012, 0.014), Color(0.26, 0.012, 0.012), Color(0.018, 0.05, 0.16), Color(0.30, 0.26, 0.20)]
const FLEET := ["logan", "symbol", "vanhool", "golf4", "taxi", "sav", "police", "logan", "symbol", "rv", "taxi", "toyota", "golf4", "logan", "ambu", "symbol", "skoda", "vanhool", "taxi", "sav", "symbol", "golf4"]
const HILL_FLEET := ["symbol", "taxi", "golf4", "logan", "sav", "rv"]
const PARK := ["logan", "symbol", "golf4", "sav", "rv", "symbol", "logan"]
var light_mat: StandardMaterial3D
var lights: Array = []
var mm_car := {}          # modele -> [proche, moyen, loin]
var mm_glow := {}
var mm_park := {}
var parks: Array = []
var R0 := 17.0 if Gfx.PC else 0.0        # distance du modele complet, puis du modele moyen
var R1 := 62.0 if Gfx.PC else 34.0
var RF := 330.0 if Gfx.PC else 230.0

func _lights() -> void:
	light_mat = StandardMaterial3D.new(); light_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; light_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; light_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	light_mat.albedo_texture = City.tx("glow"); light_mat.albedo_color = Color(1, 1, 1, 0); light_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var red := light_mat.duplicate(); red.albedo_color = Color(1, 0.05, 0.03, 0); lights = [light_mat, red]

func _base(k: String) -> String: return "symbol" if k == "taxi" else k
func car_mesh(kind: String, lod: int) -> ArrayMesh:
	var m := Veh.mesh(_base(kind), lod)
	if kind == "taxi":      # enseigne sur le toit
		m.shadow_mesh = null; var g := Geo.new(); var sm := StandardMaterial3D.new(); sm.albedo_color = Color(0.95, 0.93, 0.85); sm.roughness = 0.35; sm.emission_enabled = true; sm.emission = Color(1.0, 0.8, 0.35); sm.emission_energy_multiplier = 0.25; taxi_mat = sm
		g.box(sm, Vector3(0, 1.575, -0.05), Vector3(0.42, 0.13, 0.16)); var q := g.mesh(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q.surface_get_arrays(0)); m.surface_set_material(m.get_surface_count() - 1, sm)
	return m
var taxi_mat: StandardMaterial3D

## halos des phares, eclairage de la chaussee, ombre de contact
func glow_mesh(kind: String, lit := true) -> ArrayMesh:
	var d: Dictionary = Veh.INFO[_base(kind)]; var L: float = d.L; var wh: float = d.hw; var g := Geo.new()
	g.quad(blob(), Vector3(-wh - 0.3, 0.03, L / 2 + 0.3), Vector3(wh + 0.3, 0.03, L / 2 + 0.3), Vector3(wh + 0.3, 0.03, -L / 2 - 0.3), Vector3(-wh - 0.3, 0.03, -L / 2 - 0.3))
	if lit:
		for x in [-wh + 0.22, wh - 0.22]:
			var q := 0.38; var zf := -L / 2 - 0.04; var zr := L / 2 + 0.04; var yh := 0.68 if L < 6.5 else 0.75; var yt := 0.85 if L < 6.5 else 0.95
			g.quad(light_mat, Vector3(x + q, yh - q, zf), Vector3(x - q, yh - q, zf), Vector3(x - q, yh + q, zf), Vector3(x + q, yh + q, zf))
			g.quad(lights[1], Vector3(x - q, yt - q, zr), Vector3(x + q, yt - q, zr), Vector3(x + q, yt + q, zr), Vector3(x - q, yt + q, zr))
		g.quad(light_mat, Vector3(-1.8, 0.05, -L / 2 - 0.2), Vector3(1.8, 0.05, -L / 2 - 0.2), Vector3(1.8, 0.05, -L / 2 - 7.5), Vector3(-1.8, 0.05, -L / 2 - 7.5))
	return g.mesh()

func paint(kind: String) -> Color:
	if kind == "taxi": return Color(0.72, 0.42, 0.012)
	if kind == "sav" and rng.randf() < 0.6: return PAINTS[0]
	return PAINTS[rng.randi() % PAINTS.size()]

static var _blob: StandardMaterial3D
static func blob() -> StandardMaterial3D:
	if _blob == null:
		_blob = StandardMaterial3D.new(); _blob.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _blob.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _blob.albedo_texture = City.tx("blob"); _blob.albedo_color = Color(1, 1, 1, 0.55 if Gfx.PC else 0.8)
	return _blob

func set_night(n: float) -> void:
	lights[0].albedo_color = Color(1.0, 0.93, 0.8, 0.75 * n); lights[1].albedo_color = Color(1.0, 0.05, 0.03, 0.9 * n)
	if taxi_mat: taxi_mat.emission_energy_multiplier = 0.2 + 2.2 * n

func _mm(mesh: Mesh, n: int, custom: bool, shadow: bool) -> MultiMesh:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = custom; mm.mesh = mesh; mm.instance_count = n; mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.custom_aabb = AABB(Vector3(-900, -5, -500), Vector3(1100, 160, 1000)); mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if not shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi); return mm
func _fleet(kind: String, n: int) -> Array:
	var o := []
	for l in 3: o.append(null if l == 0 and not Gfx.PC else _mm(car_mesh(kind, l), n, true, Gfx.PC and l == 1))
	var sh: MultiMesh = null      # ombre des voitures proches : maillage allege, invisible a l'ecran
	if Gfx.PC: sh = _mm(car_mesh(kind, 1), n, true, true); (get_child(get_child_count() - 1) as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	o.append(sh); return o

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

func _new_car(kind: String) -> Dictionary:
	var d: Dictionary = Veh.INFO[_base(kind)]; var big: bool = d.L > 6.5
	return {ix = 0, c = Vector3.INF, v = 6.0, pos = Vector3.ZERO, dir = Vector3.FORWARD, turn = false, wait = 0.0, vmax = rng.randf_range(7.5, 9.0) if big else rng.randf_range(9.0, 13.0), next = Vector2i.ZERO, kind = kind, hl = d.L * 0.5, hw = d.hw, r = d.r, spin = 0.0, nm = 0.0, side = 0.0, col = paint(kind)}
func setup(c: City) -> void:
	city = c; rng.seed = 11; _lights(); var per := {}
	for i in N_CARS:
		var a := Vector2i(rng.randi() % City.XS.size(), rng.randi() % City.ZS.size()); var nb := neigh(a); var b: Vector2i = nb[rng.randi() % nb.size()]
		var l := lane(a, b); var L: float = l[0].distance_to(l[1]); var kind: String = FLEET[i % FLEET.size()]; var q := _new_car(kind)
		q.merge({a = a, b = b, p0 = l[0], p1 = l[1], len = L, t = rng.randf_range(0.0, 0.85) * L, pos = l[0], dir = (l[1] - l[0]).normalized()}, true); cars.append(q); per[kind] = per.get(kind, 0) + 1
	_hill_path()
	for i in N_HILL:      # circulation sur la route du Maqam
		var kind: String = HILL_FLEET[i % HILL_FLEET.size()]; var q := _new_car(kind)
		q.merge({hill = true, s = h_len * (i + 0.35) / N_HILL, tilt = Basis.IDENTITY, v = 8.0, vmax = rng.randf_range(9.5, 12.0)}, true); cars.append(q); per[kind] = per.get(kind, 0) + 1; _on_hill(q)
	for k in per: mm_car[k] = _fleet(k, per[k]); mm_glow[k] = _mm(glow_mesh(k), per[k], false, false)
	# voitures garees : le niveau de detail suit la distance
	var pc := {}
	for i in city.parked.size():
		var kind: String = PARK[(i * 5 + i / 7) % PARK.size()]; var col := paint(kind); parks.append({x = city.parked[i], kind = kind, cust = Color(rng.randf() * TAU, col.r, col.g, col.b)}); pc[kind] = pc.get(kind, 0) + 1
	for k in pc: mm_park[k] = _fleet(k, pc[k]); mm_park[k].append(_mm(glow_mesh(k, false), pc[k], false, false))
	_place_all(Vector3(2.7, 0, 150)); _place_parks(Vector3(2.7, 0, 150))
	_setup_peds()

func _lod(d: float) -> int: return 0 if d < R0 else 1 if d < R1 else 2
## camera : position et direction ; ce qui est derriere et loin n'est pas dessine
var view := Vector3.ZERO
func _seen(p: Vector3, pp: Vector3, d: float) -> bool: return d < 32.0 or (d < RF and (view == Vector3.ZERO or (p - pp).normalized().dot(view) > 0.05))
func _place_parks(pp: Vector3) -> void:
	var n := {}
	for q in parks:
		var o: Vector3 = q.x.origin; var d := o.distance_to(pp)
		if not _seen(o, pp, d): continue
		var l := _lod(d); var key: String = q.kind; if not n.has(key): n[key] = [0, 0, 0, 0, 0]
		mm_park[key][l].set_instance_transform(n[key][l], q.x); mm_park[key][l].set_instance_custom_data(n[key][l], q.cust); n[key][l] += 1
		if l == 0 and Gfx.PC: mm_park[key][3].set_instance_transform(n[key][3], q.x); mm_park[key][3].set_instance_custom_data(n[key][3], q.cust); n[key][3] += 1
		if d < 90.0: mm_park[key][4].set_instance_transform(n[key][4], q.x); n[key][4] += 1
	for k in mm_park:
		for l in 5: if mm_park[k][l] != null: mm_park[k][l].visible_instance_count = n[k][l] if n.has(k) else 0
var pk_t := 0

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
	var n := {}
	for c in cars:
		var d: float = Vector3(c.pos).distance_to(pp)
		if not _seen(c.pos, pp, d): continue
		var x := Transform3D(c.tilt if c.has("hill") else Basis(Vector3.UP, atan2(-c.dir.x, -c.dir.z)), c.pos); var l := _lod(d); var key: String = c.kind; if not n.has(key): n[key] = [0, 0, 0, 0, 0]
		mm_car[key][l].set_instance_transform(n[key][l], x); mm_car[key][l].set_instance_custom_data(n[key][l], Color(c.spin, c.col.r, c.col.g, c.col.b)); n[key][l] += 1
		if l == 0 and Gfx.PC: mm_car[key][3].set_instance_transform(n[key][3], x); mm_car[key][3].set_instance_custom_data(n[key][3], Color(c.spin, 0, 0, 0)); n[key][3] += 1
		mm_glow[key].set_instance_transform(n[key][4], x); n[key][4] += 1
	for k in mm_car:
		for l in 4: if mm_car[k][l] != null: mm_car[k][l].visible_instance_count = n[k][l] if n.has(k) else 0
		mm_glow[k].visible_instance_count = n[k][4] if n.has(k) else 0

func tick(dt: float, time: float, pp: Vector3, _pv: float) -> void:
	for i in cars.size():
		var c = cars[i]
		var tv: float = c.vmax if not c.turn else 5.5
		var hc: bool = c.has("hill")
		if hc: tv = minf(c.vmax, c.lim)
		elif not c.turn:
			var left: float = c.len - c.t - maxf(0.0, c.hl - 2.4)
			var ax := 0 if absf(c.dir.z) > 0.5 else 1
			if left < 26.0:
				if City.phase(c.b.x, c.b.y, ax, time) != 0 and left > -0.5: tv = minf(tv, maxf(0.0, (left - 0.6) * 0.7))
				else: tv = minf(tv, 5.5 + left * 0.35)
		var gap := 99.0
		var fwd: Vector3 = c.dir
		for j in cars.size():
			if j == i: continue
			var o = cars[j]; var d: Vector3 = o.pos - c.pos
			if absf(d.x) > 26.0 or absf(d.z) > 26.0: continue
			var f := d.dot(fwd)
			if f > 0.0 and f < 26.0 and absf(d.cross(fwd).y) < 1.7 and fwd.dot(o.dir) > -0.5: gap = minf(gap, f - c.hl - o.hl + 0.2)
		if c.wait > 5.0: gap = 99.0
		var pd := pp - Vector3(c.pos); var pf := pd.dot(fwd)
		if pf > 0.0 and pf < 20.0 and absf(pd.cross(fwd).y) < 1.7: gap = minf(gap, pf - c.hl - 1.3)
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
	_place_all(pp); pk_t += 1
	if pk_t % 6 == 0: _place_parks(pp)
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

## --- passants : personnages reels animes ---
const MEN := ["m08", "m02", "m07", "m15", "m05", "m20", "m13", "b07", "m10"]
const WOMEN := ["f06", "f09", "f10", "f14", "bf1"]
const MEN_S := ["m08", "m07", "m15", "m05"]
const WOMEN_S := ["f06", "f09", "f10"]
const STRIDE := 1.38      # metres par cycle de marche
var mm_ped := {}
func _ped_type(k: String) -> MultiMesh:
	var src: ArrayMesh = load("res://models/peds/%s.res" % k); var m: ArrayMesh = src.duplicate()
	for i in m.get_surface_count():
		var t := ShaderMaterial.new(); t.shader = load("res://shaders/pedv.gdshader"); t.set_shader_parameter("pos", src.get_meta("pos")); t.set_shader_parameter("nrm", src.get_meta("nrm")); t.set_shader_parameter("rows", src.get_meta("rows")); t.set_shader_parameter("walk", src.get_meta("walk")); t.set_shader_parameter("idle", src.get_meta("idle"))
		t.set_shader_parameter("tex", load("res://models/peds/%s_color.png" % k)); t.set_shader_parameter("bmp", load("res://models/peds/%s_normal.png" % k)); t.set_shader_parameter("hair", i == 1); m.surface_set_material(i, t)
	return _mm(m, N_PEDS + N_WALK, true, true)
func _new_ped(i: int) -> Dictionary:
	var w := rng.randf() < 0.42; var L: Array = (WOMEN if w else MEN) if Gfx.PC else (WOMEN_S if w else MEN_S); var k: String = L[rng.randi() % L.size()]
	if not mm_ped.has(k): mm_ped[k] = _ped_type(k)
	return {k = k, ph = rng.randf(), idle = false, vr = rng.randf(), dodge = 0.0, pos = Vector3.ZERO, sc = rng.randf_range(0.95, 1.04), d = 1.0 if rng.randf() < 0.5 else -1.0, v = rng.randf_range(1.02, 1.42) * (0.92 if w else 1.0)}
func _setup_peds() -> void:
	for i in N_PEDS:
		var bi := rng.randi() % 21; var L := _per(city.blocks[bi]); var p := _new_ped(i); p.merge({b = bi, s = rng.randf() * L, off = rng.randf_range(1.3, 2.7)}, true)
		if i % 6 == 0: p.idle = true; p.off = rng.randf_range(2.6, 3.4); p.face = rng.randf_range(-1.2, 1.2)      # s'arrete devant les magasins
		peds.append(p)
	for i in N_WALK:
		var h := city.hillroad; var p := _new_ped(i); p.merge({b = -1, sd = 1.0 if i % 2 == 0 else -1.0, s = lerpf(30.0, h.arc[h.exit_i] - 8.0, pow((i + 0.5) / N_WALK, 1.35)), off = 0.0}, true); peds.append(p)
	_tick_peds(0.0, Vector3(999, 0, 0), 0.0)
var _pn := {}
func _put_ped(p: Dictionary, dt: float, near: float, pp: Vector3) -> void:
	p.ph = fposmod(p.ph + dt * (0.083 if p.idle else p.v / STRIDE / p.sc), 1.0)
	if near > (170.0 if Gfx.PC else 80.0) or not _seen(p.pos, pp, near): return
	var mm: MultiMesh = mm_ped[p.k]; var i: int = _pn.get(p.k, 0); _pn[p.k] = i + 1
	mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, p.yaw).scaled(Vector3.ONE * p.sc), p.pos)); mm.set_instance_custom_data(i, Color(p.ph, 1.0 if p.idle else 0.0, p.vr, 0.0))

func _per(r: Rect2) -> float: return 2.0 * (r.size.x + r.size.y)
func _tick_peds(dt: float, pp: Vector3, pv: float) -> void:
	_pn.clear()
	for i in peds.size():
		var p = peds[i]
		if p.b < 0:
			var h := city.hillroad; p.s += p.v * p.d * dt
			if p.s < 30.0 or p.s > h.arc[h.exit_i] - 6.0: p.d = -p.d; p.s = clampf(p.s, 30.0, h.arc[h.exit_i] - 6.0)
			var A := h.at(p.s); p.pos = A[0] + A[1] * p.sd * (h.width(A[3]) + 0.95) + Vector3.UP * City.CURB; var y2 := atan2(-A[2].x * p.d, -A[2].z * p.d); p.yaw = lerp_angle(p.get("yaw", y2), y2, minf(1.0, dt * 6.0))
			_put_ped(p, dt, Vector2(p.pos.x - pp.x, p.pos.z - pp.z).length(), pp)
			continue
		var r: Rect2 = city.blocks[p.b]
		var near: float = Vector2(p.pos.x - pp.x, p.pos.z - pp.z).length()
		var want := 1.0 if near < 3.0 + pv * 0.35 and pv > 1.5 else 0.0
		p.dodge = move_toward(p.dodge, want, dt * (6.0 if want > 0.0 else 1.0))
		var q := r.grow(-lerpf(p.off, 3.65, p.dodge)); var L := _per(q)
		p.s = fposmod(p.s + (0.0 if p.idle else p.v * p.d * dt), L); var s: float = p.s; var pos: Vector2; var dir: Vector2
		if s < q.size.x: pos = q.position + Vector2(s, 0); dir = Vector2(1, 0)
		elif s < q.size.x + q.size.y: pos = Vector2(q.end.x, q.position.y + s - q.size.x); dir = Vector2(0, 1)
		elif s < 2 * q.size.x + q.size.y: pos = Vector2(q.end.x - (s - q.size.x - q.size.y), q.end.y); dir = Vector2(-1, 0)
		else: pos = Vector2(q.position.x, q.end.y - (s - 2 * q.size.x - q.size.y)); dir = Vector2(0, -1)
		dir *= p.d; p.pos = Vector3(pos.x, City.CURB, pos.y)
		var yaw := atan2(-dir.x, -dir.y); p.yaw = lerp_angle(p.get("yaw", yaw), yaw, minf(1.0, dt * 6.0))
		if p.idle: p.yaw = atan2(-dir.y, dir.x) + p.face
		_put_ped(p, dt, near, pp)
	for k in mm_ped: mm_ped[k].visible_instance_count = _pn.get(k, 0)
