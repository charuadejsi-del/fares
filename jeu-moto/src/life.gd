class_name Life
extends Node3D
## Circulation et passants, renouveles autour du joueur.
const N_CARS := 66
const N_CARS_L := 26
var N_PEDS := 96 if Gfx.PC else 44
var city: City
var K: Carte
var cars: Array = []
var peds: Array = []
var rng := RandomNumberGenerator.new()
## teintes de carrosserie (lineaires) : le blanc et les gris dominent a Alger
const PAINTS := [Color(0.70, 0.70, 0.68), Color(0.70, 0.70, 0.68), Color(0.68, 0.68, 0.67), Color(0.36, 0.37, 0.39), Color(0.36, 0.37, 0.39), Color(0.10, 0.105, 0.11), Color(0.012, 0.012, 0.014), Color(0.26, 0.012, 0.012), Color(0.018, 0.05, 0.16), Color(0.30, 0.26, 0.20)]
const FLEET := ["logan", "symbol", "vanhool", "golf4", "taxi", "sav", "police", "logan", "symbol", "rv", "taxi", "toyota", "golf4", "logan", "ambu", "symbol", "skoda", "vanhool", "taxi", "sav", "symbol", "golf4", "logan", "symbol"]
const PARK := ["logan", "symbol", "golf4", "sav", "rv", "symbol", "logan"]
const PCAP := 90             # voitures garees dessinees par modele
var light_mat: StandardMaterial3D
var lights: Array = []
var mm_car := {}          # modele -> [proche, moyen, loin, ombre]
var mm_glow := {}
var mm_park := {}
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
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.custom_aabb = AABB(Vector3(-6000, -20, -4000), Vector3(12500, 260, 8000)); mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if not shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi); return mm
var _lows := {}
func _low(kind: String, m2: ArrayMesh) -> ArrayMesh:      # silhouette lointaine, environ 1200 triangles
	if not _lows.has(kind): _lows[kind] = Geo.simplify(m2, clampf(1200.0 / maxf(1.0, Geo.tris(m2)), 0.1, 1.0))
	return _lows[kind]
func _fleet(kind: String, n: int) -> Array:
	var o := []
	var m2 := car_mesh(kind, 2); var low := _low(kind, m2)
	for l in 3: o.append(null if l == 0 and not Gfx.PC else _mm([null, null, low][l] if l == 2 else car_mesh(kind, l) if l == 0 or Gfx.PC else m2, n, true, false))
	var sh: MultiMesh = null      # ombre des voitures proches : maillage allege, invisible a l'ecran
	if Gfx.PC: sh = _mm(low, n, true, true); (get_child(get_child_count() - 1) as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	o.append(sh); return o

func _new_car(kind: String) -> Dictionary:
	var d: Dictionary = Veh.INFO[_base(kind)]; var big: bool = d.L > 6.5
	return {v = 6.0, pos = Vector3(0, -500, 0), dir = Vector3.FORWARD, wait = 0.0, vmax = rng.randf_range(0.72, 0.85) if big else rng.randf_range(0.85, 1.15), kind = kind, hl = d.L * 0.5, hw = d.hw, r = d.r, spin = 0.0, nm = 0.0, side = 0.0, col = paint(kind), big = big,
		e = -1, rev = false, ln = 0, path = PackedVector2Array(), arc = PackedFloat32Array(), i = 0, s = 0.0, stop = 0.0, ne = -1, nrev = false, gap = 99.0, tilt = Basis.IDENTITY, far = true, old = 0.0}
func setup(c: City) -> void:
	city = c; K = c.K; rng.seed = 11; _lights(); var per := {}
	for i in (N_CARS if Gfx.PC else N_CARS_L): var kind: String = FLEET[i % FLEET.size()]; cars.append(_new_car(kind)); per[kind] = per.get(kind, 0) + 1
	for k in per: mm_car[k] = _fleet(k, per[k]); mm_glow[k] = _mm(glow_mesh(k), per[k], false, false)
	var pc := {}; for k in PARK: pc[k] = pc.get(k, 0) + 1
	for k in pc: mm_park[k] = _fleet(k, PCAP * pc[k]); mm_park[k].append(_mm(glow_mesh(k, false), PCAP * pc[k], false, false))
	_setup_peds()

func _lod(d: float) -> int: return 0 if d < R0 else 1 if d < R1 else 2
## camera : position et direction ; ce qui est derriere et loin n'est pas dessine
var view := Vector3.ZERO
func _seen(p: Vector3, pp: Vector3, d: float) -> bool: return d < 32.0 or (d < RF and (view == Vector3.ZERO or (p - pp).dot(view) > 0.05 * d))

## voitures garees des tuiles proches : le niveau de detail suit la distance
var pk := {}      # tuile -> [transformation, modele, couleur]
func _tile_parks(t) -> Array:
	var key: int = t.j * Carte.TX + t.i
	if pk.has(key): return pk[key]
	var o := []; var a: PackedFloat32Array = t.park
	for i in a.size() / 8:
		var k := i * 8; var kind: String = PARK[int(a[k + 6]) % PARK.size()]; var q := RandomNumberGenerator.new(); q.seed = int(a[k + 7] * 1e6); var col: Color = PAINTS[q.randi() % PAINTS.size()]
		if kind == "sav" and q.randf() < 0.6: col = PAINTS[0]
		o.append([Transform3D(Basis(Vector3.UP, a[k + 3]) * Basis(Vector3.RIGHT, a[k + 4]) * Basis(Vector3.BACK, a[k + 5]), Vector3(a[k], a[k + 1], a[k + 2])), kind, Color(q.randf() * TAU, col.r, col.g, col.b)])
	pk[key] = o; return o
func _place_parks(pp: Vector3) -> void:
	var n := {}; for k in mm_park: n[k] = [0, 0, 0, 0, 0]
	for key in pk.keys(): if not city.tiles.has(key) or city.tiles[key].stage < 2: pk.erase(key)
	for t in city.near_tiles(pp, RF):
		var c: Vector3 = t.o + Vector3(80, pp.y, 80) - pp
		if view != Vector3.ZERO and Vector2(c.x, c.z).length() > 150.0 and Vector2(c.x, c.z).dot(Vector2(view.x, view.z)) < -113.0: continue
		for q in _tile_parks(t):
			var o: Vector3 = q[0].origin; var d := o.distance_to(pp)
			if not _seen(o, pp, d): continue
			var l := _lod(d); var m: Array = mm_park[q[1]]; var w: Array = n[q[1]]; if w[l] >= m[2].instance_count: continue
			m[l].set_instance_transform(w[l], q[0]); m[l].set_instance_custom_data(w[l], q[2]); w[l] += 1
			if l < 2 and Gfx.PC: m[3].set_instance_transform(w[3], q[0]); m[3].set_instance_custom_data(w[3], q[2]); w[3] += 1
			if d < 90.0 and w[4] < m[4].instance_count: m[4].set_instance_transform(w[4], q[0]); w[4] += 1
	for k in mm_park:
		for l in 5: if mm_park[k][l] != null: mm_park[k][l].visible_instance_count = n[k][l]
var pk_t := 0

# ---------------------------------------------------------------- circulation
## vitesses de croisiere par type de rue (m/s)
const CRUISE := {0: 9.0, 1: 19.0, 2: 12.5, 3: 6.0, 4: 10.0, 5: 8.0, 6: 8.5, 7: 11.0, 8: 7.0}
func _lane(e: int, ln: int) -> float:
	var ty := K.etype(e); var h := K.half(e)
	if ty == 1: return [3.65, 7.75, 11.85][ln % 3]
	if h >= 8.6: return [1.8, 5.1][ln % 2]
	return clampf(h * 0.5, 1.3, 2.4) if h < 5.0 else 2.0
## voie d'une rue, raccourcie aux carrefours
func _lane_path(e: int, rev: bool, ln: int, a0: float, a1: float) -> PackedVector2Array:
	var p := K.shifted(K.edge_pts(e, rev), _lane(e, ln)); return _trim(p, a0, a1)
func _trim(p: PackedVector2Array, a0: float, a1: float) -> PackedVector2Array:
	var L := 0.0; for i in p.size() - 1: L += p[i].distance_to(p[i + 1])
	if a0 + a1 > L * 0.8: var k := L * 0.8 / (a0 + a1); a0 *= k; a1 *= k
	var o := PackedVector2Array(); var s := 0.0; var e := L - a1
	for i in p.size() - 1:
		var d := p[i].distance_to(p[i + 1]); if d < 0.001: continue
		if s <= a0 and s + d > a0: o.append(p[i].lerp(p[i + 1], (a0 - s) / d))
		elif s > a0 and s < e: o.append(p[i])
		if s + d >= e: o.append(p[i].lerp(p[i + 1], clampf((e - s) / d, 0.0, 1.0))); break
		s += d
	return o
func _rad(n: int, e: int) -> float:      # recul par rapport au centre du carrefour
	var r := 0.0
	for x in K.adj[n]: if x != e: r = maxf(r, 14.0 if K.etype(x) == 1 else K.half(x))
	return (r + 2.2) if K.adj[n].size() > 2 else 0.6
func _next(c) -> void:      # rue suivante et raccord
	var n := K.en[c.e * 2 + (0 if c.rev else 1)]; var L: PackedInt32Array = K.adj[n]; var best := -1; var bw := -1.0; var p0 := K.edge_pts(c.e, c.rev); var d0 := (p0[-1] - p0[-2]).normalized(); var r1 := false
	for e in L:
		if e == c.e: continue
		var rev := K.en[e * 2] != n; if K.en[e * 2] == K.en[e * 2 + 1]: continue
		var ty := K.etype(e); var q := K.edge_pts(e, rev); var d1 := (q[1] - q[0]).normalized(); var al := d0.dot(d1); if al < -0.75: continue
		var w: float = {0: 0.5, 1: 6.0, 2: 2.0, 3: 0.0, 4: 0.5, 5: 0.12, 6: 0.7, 7: 3.0, 8: 0.6}[ty] * (0.35 + rng.randf()) * (1.0 + maxf(0.0, al) * (2.5 if ty == K.etype(c.e) else 0.8))
		if K.elen[e] < 9.0: w *= 0.3
		if c.big and ty in [0, 3] and K.half(e) < 3.4: w *= 0.05
		if w > bw: bw = w; best = e; r1 = rev
	if best < 0:      # impasse : demi-tour
		best = c.e; r1 = not c.rev
	c.ne = best; c.nrev = r1
func _plan(c, a0: float) -> void:      # trajectoire : voie de la rue + courbe jusqu'a la suivante
	_next(c); var n := K.en[c.e * 2 + (0 if c.rev else 1)]; var p := _lane_path(c.e, c.rev, c.ln, a0, _rad(n, c.e)); var L := 0.0; c.arc = PackedFloat32Array([0.0])
	for i in p.size() - 1: L += p[i].distance_to(p[i + 1]); c.arc.append(L)
	c.stop = L; c.nl = c.ln if K.etype(c.ne) == K.etype(c.e) else rng.randi() % 3; if K.etype(c.ne) == 1 and K.etype(c.e) != 1: c.nl = 2
	var a1 := _rad(n, c.ne); var q := _lane_path(c.ne, c.nrev, c.nl, a1, 0.5); var A := p[-1]; var B := q[0]; var da := (p[-1] - p[-2]).normalized() if p.size() > 1 else Vector2.RIGHT; var db := (q[1] - q[0]).normalized() if q.size() > 1 else da
	var den := da.cross(db); var C := (A + B) * 0.5
	if absf(den) > 0.15: var u := (B - A).cross(db) / den; var w := (B - A).cross(da) / den; if u > 0.0 and w < 0.0: C = A + da * u
	elif da.dot(db) < 0.0: C = A + da * maxf(5.0, A.distance_to(B))
	c.turn = absf(wrapf(da.angle() - db.angle(), -PI, PI)); var st := clampi(int(A.distance_to(B) / 1.6), 3, 14)
	for k in range(1, st + 1): var t := k / float(st); var z := A.lerp(C, t).lerp(C.lerp(B, t), t); L += p[-1].distance_to(z); p.append(z); c.arc.append(L)
	c.path = p; c.i = 0; c.na0 = a1; c.lit = K.feux.has(n); c.node = n; c.grp = city.sig_arm.get(c.e * 2 + (0 if c.rev else 1), 0)
	# virages de la rue : vitesse limite
	c.lim = PackedFloat32Array(); var m := p.size()
	for i in m:
		var x := p[clampi(i - 1, 0, m - 1)]; var y := p[i]; var z := p[clampi(i + 2, 0, m - 1)]; var an := absf((y - x).angle_to(z - y)) if x != y and z != y else 0.0; var R := (x.distance_to(y) + y.distance_to(z)) * 0.5 / maxf(an, 0.01); c.lim.append(clampf(sqrt(2.4 * R), 3.4, 26.0))
	for i in range(m - 2, -1, -1): c.lim[i] = minf(c.lim[i], sqrt(c.lim[i + 1] * c.lim[i + 1] + 2.0 * 2.6 * p[i].distance_to(p[i + 1])))
func _on_path(c) -> void:
	var n: int = c.path.size(); while c.i < n - 2 and c.arc[c.i + 1] <= c.s: c.i += 1
	var i: int = c.i; var a: Vector2 = c.path[i]; var b: Vector2 = c.path[i + 1]; var L := maxf(0.001, c.arc[i + 1] - c.arc[i]); var d := (b - a) / L; var u := clampf((c.s - c.arc[i]) / L, 0.0, 1.0)
	var d2: Vector2 = (c.path[i + 2] - b).normalized() if i < n - 2 else d; var d0: Vector2 = (a - c.path[i - 1]).normalized() if i > 0 else d; var f := (d0.lerp(d, 0.5 + u) if u < 0.5 else d.lerp(d2, u - 0.5)).normalized(); var p := a.lerp(b, u)
	c.dir = Vector3(f.x, 0, f.y); var y0 := _gy(p + f * 1.4, c.e); var y1 := _gy(p - f * 1.4, c.e); c.pos = Vector3(p.x, (y0 + y1) * 0.5, p.y); c.tilt = Basis.looking_at(Vector3(f.x, (y0 - y1) / 2.8, f.y), Vector3.UP)
func _gy(p: Vector2, e: int) -> float: return city.hillroad.proj(p, false)[3] if K.etype(e) == 4 and city.hillroad.owns(p) else maxf(K.height(p.x, p.y), -1.0)

func _spawn(c, pp: Vector3, r0: float, r1: float) -> bool:
	for t in 14:
		var a := rng.randf() * TAU; var R := lerpf(r0, r1, sqrt(rng.randf())); var p := Vector2(pp.x + cos(a) * R, pp.z + sin(a) * R); var L: PackedInt32Array = K.grid.get(floori(p.x / 64.0) * 100000 + floori(p.y / 64.0), PackedInt32Array()); if L.is_empty(): continue
		var e := -1; var bw := -1.0
		for x in L: var w: float = {0: 0.8, 1: 5.0, 2: 3.0, 3: 0.0, 4: 1.2, 5: 0.15, 6: 0.3, 7: 1.5, 8: 0.0}[K.etype(x)] * rng.randf(); if w > bw: bw = w; e = x
		if e < 0 or bw <= 0.0 or K.elen[e] < 24.0 or (c.big and K.half(e) < 3.4): continue
		c.e = e; c.rev = rng.randf() < 0.5; c.ln = rng.randi() % 3; _plan(c, 4.0); c.s = rng.randf() * c.stop * 0.85; _on_path(c); var d := Vector2(c.pos.x - pp.x, c.pos.z - pp.z).length(); if d < r0 * 0.8 or d > r1 * 1.25: continue
		if r0 > 60.0 and d < 170.0 and view != Vector3.ZERO and (c.pos - pp).dot(view) > 0.55 * d: continue      # jamais sous les yeux du joueur
		if cars.any(func(o): return o != c and o.e >= 0 and o.pos.distance_squared_to(c.pos) < 120.0): continue
		c.v = CRUISE[K.etype(e)] * 0.6; c.wait = 0.0; c.gap = 99.0; return true
	c.e = -1; c.pos = Vector3(0, -500, 0); return false
## repeuple tout de suite autour d'un point (depart, teleportation)
func populate(pp: Vector3) -> void:
	for c in cars: c.e = -1; c.pos = Vector3(0, -500, 0)
	for c in cars: _spawn(c, pp, 22.0, RF * 0.8)
	for p in peds: _spawn_ped(p, pp, 6.0, 120.0)
	_place_all(pp); _place_parks(pp); _tick_peds(0.0, pp, 0.0)

func _place_all(pp: Vector3) -> void:
	var n := {}
	for c in cars:
		if c.e < 0: continue
		var d: float = Vector3(c.pos).distance_to(pp)
		if not _seen(c.pos, pp, d): continue
		var x := Transform3D(c.tilt, c.pos); var l := _lod(d); var key: String = c.kind; if not n.has(key): n[key] = [0, 0, 0, 0, 0]
		mm_car[key][l].set_instance_transform(n[key][l], x); mm_car[key][l].set_instance_custom_data(n[key][l], Color(c.spin, c.col.r, c.col.g, c.col.b)); n[key][l] += 1
		if l < 2 and Gfx.PC: mm_car[key][3].set_instance_transform(n[key][3], x); mm_car[key][3].set_instance_custom_data(n[key][3], Color(c.spin, 0, 0, 0)); n[key][3] += 1
		mm_glow[key].set_instance_transform(n[key][4], x); n[key][4] += 1
	for k in mm_car:
		for l in 4: if mm_car[k][l] != null: mm_car[k][l].visible_instance_count = n[k][l] if n.has(k) else 0
		mm_glow[k].visible_instance_count = n[k][4] if n.has(k) else 0

var _fr := 0
func tick(dt: float, time: float, pp: Vector3, _pv: float) -> void:
	_fr += 1; var spawned := false
	for i in cars.size():
		var c = cars[i]
		if c.e < 0 or absf(c.pos.x - pp.x) + absf(c.pos.z - pp.z) > RF * 1.75:
			if not spawned and (_fr + i) % 4 == 0: spawned = true; _spawn(c, pp, RF * 0.42, RF * 0.98)
			if c.e < 0: continue
		var ty := K.etype(c.e); var tv: float = CRUISE[ty] * c.vmax; tv = minf(tv, c.lim[c.i]); var left: float = c.stop - c.s - maxf(0.0, c.hl - 2.4)
		if left > -1.0:
			if left < 45.0:
				if c.lit and City.phase(c.node, c.grp, time) != 0 and left > -0.5: tv = minf(tv, sqrt(maxf(0.0, left - 0.6) * 5.0))
				elif c.turn > 0.5: tv = minf(tv, 4.6 + maxf(0.0, left) * 0.4)
				elif not c.lit and ty == 0: tv = minf(tv, 6.0 + maxf(0.0, left) * 0.3)
		elif c.turn > 0.5: tv = minf(tv, 5.2)
		var fwd: Vector3 = c.dir
		if (_fr + i) % 3 == 0 or dt == 0.0:
			var gap := 99.0
			for o in cars:
				var dx: float = o.pos.x - c.pos.x; var dz: float = o.pos.z - c.pos.z
				if dx > 34.0 or dx < -34.0 or dz > 34.0 or dz < -34.0 or o == c: continue
				var f := dx * fwd.x + dz * fwd.z
				if f > 0.0 and f < 34.0 and absf(dx * fwd.z - dz * fwd.x) < 1.75 and fwd.dot(o.dir) > -0.4: gap = minf(gap, f - c.hl - o.hl + 0.2)
			if c.wait > 5.0: gap = 99.0
			var pd := pp - Vector3(c.pos); var pf := pd.dot(fwd)
			if pf > 0.0 and pf < 26.0 and absf(pd.cross(fwd).y) < 1.7 and absf(pd.y) < 5.0: gap = minf(gap, pf - c.hl - 1.3)
			c.gap = gap
		else: c.gap -= c.v * dt * 0.35
		if c.gap < 24.0: tv = minf(tv, maxf(0.0, c.gap * 0.85))
		c.v = move_toward(c.v, tv, (9.0 if tv < c.v else 3.0) * dt)
		if c.v < 0.3 and c.gap < 2.0: c.wait += dt
		else: c.wait = maxf(0.0, c.wait - dt * 2.0)
		c.spin = fposmod(c.spin - c.v * dt / c.r, TAU); c.s += c.v * dt
		if c.s >= c.arc[-1]:
			var ex: float = c.s - c.arc[-1]; c.e = c.ne; c.rev = c.nrev; c.ln = c.nl; _plan(c, c.na0); c.s = ex
		_on_path(c)
	_place_all(pp); pk_t += 1
	if pk_t % 7 == 0: _place_parks(pp)
	_tick_peds(dt, pp, _pv)

## --- passants : personnages reels animes ---
const MEN := ["m08", "m02", "m07", "m15", "m05", "m20", "m13", "b07", "m10"]
const WOMEN := ["f06", "f09", "f10", "f14", "bf1"]
const MEN_S := ["m08", "m07", "m15", "m05"]
const WOMEN_S := ["f06", "f09", "f10"]
const STRIDE := 1.38      # metres par cycle de marche
var mm_ped := {}
func _ped_type(k: String) -> Array:
	var src: ArrayMesh = load("res://models/peds/%s.res" % k); var m: ArrayMesh = src.duplicate()
	for i in m.get_surface_count():
		var t := ShaderMaterial.new(); t.shader = load("res://shaders/pedv.gdshader"); t.set_shader_parameter("pos", src.get_meta("pos")); t.set_shader_parameter("nrm", src.get_meta("nrm")); t.set_shader_parameter("rows", src.get_meta("rows")); t.set_shader_parameter("walk", src.get_meta("walk")); t.set_shader_parameter("idle", src.get_meta("idle"))
		t.set_shader_parameter("tex", load("res://models/peds/%s_color.png" % k)); t.set_shader_parameter("bmp", load("res://models/peds/%s_normal.png" % k)); t.set_shader_parameter("hair", i == 1); m.surface_set_material(i, t)
	return [_mm(m, 40, true, true), _mm(Geo.simplify(m, 0.17), N_PEDS, true, false)]
## parcours : tour d'un ilot (contour decale vers l'interieur du trottoir) ou trottoir de la montee du Maqam
var loops := {}      # identite du contour -> [sommets, decalages, abscisses, longueur, largeur]
func _loop(q: Array) -> Array:
	var P: PackedVector2Array = q[1]; var key := hash(P[0]) * 31 + hash(P[P.size() / 2]); if loops.has(key): return loops[key]
	if loops.size() > 160: loops.clear()
	var n := P.size(); var A := 0.0; for i in n: A += P[i].cross(P[(i + 1) % n])
	var sg := 1.0 if A > 0.0 else -1.0; var M := PackedVector2Array(); var S := PackedFloat32Array(); var L := 0.0
	for i in n:
		var a := (P[i] - P[(i - 1 + n) % n]).normalized(); var b := (P[(i + 1) % n] - P[i]).normalized(); var na := Vector2(-a.y, a.x) * sg; var nb := Vector2(-b.y, b.x) * sg; var m := (na + nb).normalized(); M.append(m / maxf(0.45, m.dot(nb))); S.append(L); L += P[i].distance_to(P[(i + 1) % n])
	loops[key] = [P, M, S, L, (int(q[0]) / 10) / 10.0]; return loops[key]
func _new_ped(i: int) -> Dictionary:
	var w := rng.randf() < 0.42; var L: Array = (WOMEN if w else MEN) if Gfx.PC else (WOMEN_S if w else MEN_S); var k: String = L[rng.randi() % L.size()]
	if not mm_ped.has(k): mm_ped[k] = _ped_type(k)
	return {k = k, ph = rng.randf(), idle = i % 6 == 0, vr = rng.randf(), dodge = 0.0, pos = Vector3(0, -500, 0), sc = rng.randf_range(0.95, 1.04), d = 1.0 if rng.randf() < 0.5 else -1.0, v = rng.randf_range(1.02, 1.42) * (0.92 if w else 1.0), b = 0, lp = [], s = 0.0, off = 1.0, face = rng.randf_range(-1.2, 1.2), yaw = 0.0, i = 0}
func _setup_peds() -> void:
	for i in N_PEDS: peds.append(_new_ped(i))
func _spawn_ped(p: Dictionary, pp: Vector3, r0: float, r1: float) -> bool:
	p.lp = []; p.b = 0; p.pos = Vector3(0, -500, 0); var h := city.hillroad
	if h.bb.grow(60.0).has_point(Vector2(pp.x, pp.z)) and rng.randf() < 0.35 and not p.idle:
		var s := rng.randf_range(32.0, h.arc[h.exit_i] - 8.0); var A := h.at(s); var d := Vector2(A[0].x - pp.x, A[0].z - pp.z).length()
		if d > r0 and d < r1: p.b = -1; p.s = s; p.sd = 1.0 if rng.randf() < 0.5 else -1.0; p.pos = A[0]; return true
	var T: Array = city.near_tiles(pp, r1); if T.is_empty(): return false
	for t in 5:
		var q = T[rng.randi() % T.size()]; if q.polys.is_empty(): continue
		var o: Array = q.polys[rng.randi() % q.polys.size()]; if int(o[0]) % 10 == 1 and rng.randf() < 0.85: continue
		var l := _loop(o); if l[3] < 24.0: continue
		var s: float = rng.randf() * l[3]; var i: int = maxi(0, l[2].bsearch(s) - 1); var c: Vector2 = l[0][i].lerp(l[0][(i + 1) % l[0].size()], 0.5); var d := Vector2(c.x - pp.x, c.y - pp.z).length()
		if d < r0 or d > r1: continue
		if r0 > 30.0 and d < 70.0 and view != Vector3.ZERO and (Vector3(c.x, pp.y, c.y) - pp).dot(view) > 0.4 * d: continue
		var w: float = l[4] if l[4] > 0.5 else 1.6; p.lp = l; p.s = s; p.i = i; p.w = w; p.off = rng.randf_range(minf(1.12, w * 0.6), maxf(minf(1.12, w * 0.6), minf(w - 0.38, 2.6))); if p.idle: p.off = maxf(0.7, w - 0.45)
		p.pos = Vector3(c.x, pp.y, c.y); return true
	return false
var _pn := {}
func _put_ped(p: Dictionary, dt: float, near: float, pp: Vector3) -> void:
	p.ph = fposmod(p.ph + dt * (0.083 if p.idle else p.v / STRIDE / p.sc), 1.0)
	if near > (170.0 if Gfx.PC else 80.0) or not _seen(p.pos, pp, near): return
	if not _pn.has(p.k): _pn[p.k] = [0, 0]
	var l := 0 if near < (24.0 if Gfx.PC else 12.0) and _pn[p.k][0] < 40 else 1; var mm: MultiMesh = mm_ped[p.k][l]; var i: int = _pn[p.k][l]; _pn[p.k][l] = i + 1
	mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, p.yaw).scaled(Vector3.ONE * p.sc), p.pos)); mm.set_instance_custom_data(i, Color(p.ph, 1.0 if p.idle else 0.0, p.vr, 0.0))

func _tick_peds(dt: float, pp: Vector3, pv: float) -> void:
	_pn.clear(); var sp := 0; var lim := 150.0 if Gfx.PC else 95.0
	for j in peds.size():
		var p = peds[j]; var near: float = Vector2(p.pos.x - pp.x, p.pos.z - pp.z).length()
		if near > lim or (p.b == 0 and p.lp.is_empty()):
			if sp >= 2 or (_fr + j) % 5 != 0: continue
			sp += 1
			if not _spawn_ped(p, pp, 45.0, lim - 5.0): continue
		if p.b < 0:
			var h := city.hillroad; p.s += p.v * p.d * dt
			if p.s < 30.0 or p.s > h.arc[h.exit_i] - 6.0: p.d = -p.d; p.s = clampf(p.s, 30.0, h.arc[h.exit_i] - 6.0)
			var A := h.at(p.s); p.pos = A[0] + A[1] * p.sd * (h.width(A[3]) + 0.95) + Vector3.UP * City.CURB; var y2 := atan2(-A[2].x * p.d, -A[2].z * p.d); p.yaw = lerp_angle(p.yaw, y2, minf(1.0, dt * 6.0) if dt > 0.0 else 1.0)
			_put_ped(p, dt, near, pp); continue
		var want := 1.0 if near < 3.0 + pv * 0.35 and pv > 1.5 else 0.0
		p.dodge = move_toward(p.dodge, want, dt * (6.0 if want > 0.0 else 1.0)); var l: Array = p.lp; var P: PackedVector2Array = l[0]; var S: PackedFloat32Array = l[2]; var n := P.size()
		p.s = fposmod(p.s + (0.0 if p.idle else p.v * p.d * dt), l[3])
		while S[p.i] > p.s: p.i = (p.i - 1 + n) % n
		while p.i < n - 1 and S[p.i + 1] <= p.s: p.i += 1
		if p.i == n - 1 and p.s < S[n - 1]: p.i = 0
		var a: Vector2 = P[p.i]; var b: Vector2 = P[(p.i + 1) % n]; var u: float = (p.s - S[p.i]) / maxf(0.01, a.distance_to(b)); var o: float = lerpf(p.off, maxf(0.7, p.w - 0.3), p.dodge)
		var q: Vector2 = (a + l[1][p.i] * o).lerp(b + l[1][(p.i + 1) % n] * o, u); var dir: Vector2 = (b - a).normalized() * p.d; p.pos = Vector3(q.x, maxf(K.height(q.x, q.y), -1.0) + City.CURB, q.y)
		var yaw := atan2(-dir.x, -dir.y); p.yaw = lerp_angle(p.yaw, yaw, minf(1.0, dt * 6.0) if dt > 0.0 else 1.0)
		if p.idle: p.yaw = atan2(-dir.y, dir.x) + p.face
		_put_ped(p, dt, near, pp)
	for k in mm_ped:
		for l in 2: mm_ped[k][l].visible_instance_count = _pn[k][l] if _pn.has(k) else 0
