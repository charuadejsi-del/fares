class_name Life
extends Node3D
## Circulation et passants, renouveles autour du joueur.
## nombre de vehicules : programme PC, site sur ordinateur, telephone
var N_CARS := 116 if Gfx.PC else 88 if Gfx.HQ else 46
var N_PEDS := 96 if Gfx.PC else 60 if Gfx.HQ else 40
var city: City
var K: Carte
var cars: Array = []
var peds: Array = []
var rng := RandomNumberGenerator.new()
## teintes de carrosserie (lineaires) : le blanc et les gris dominent a Alger
const PAINTS := [Color(0.70, 0.70, 0.68), Color(0.70, 0.70, 0.68), Color(0.68, 0.68, 0.67), Color(0.36, 0.37, 0.39), Color(0.36, 0.37, 0.39), Color(0.10, 0.105, 0.11), Color(0.012, 0.012, 0.014), Color(0.26, 0.012, 0.012), Color(0.018, 0.05, 0.16), Color(0.30, 0.26, 0.20)]
const FLEET := ["logan", "symbol", "golf4", "taxi", "sav", "logan", "symbol", "vanhool", "rv", "taxi", "golf4", "skoda", "logan", "symbol", "toyota", "taxi", "sav", "symbol", "golf4", "logan", "rv", "skoda", "symbol", "taxi"]
const URGENCE := ["police", "patrol", "gend", "ambu", "bri"]
const SIRENE := {police = "sirene_police", patrol = "sirene_police", gend = "sirene_police", ambu = "sirene_ambulance", bri = "sirene_bri"}
const NOMS := {police = "الشرطة", patrol = "الشرطة", gend = "الدرك الوطني", ambu = "الإسعاف", bri = "فرقة BRI"}
const PARK := ["logan", "symbol", "golf4", "sav", "rv", "symbol", "logan"]
const PCAP := 90             # voitures garees dessinees par modele
var light_mat: StandardMaterial3D
var lights: Array = []
var mm_car := {}          # modele -> [proche, moyen, loin, ombre]
var mm_glow := {}
var mm_park := {}
var R0 := 18.0 if Gfx.PC else 15.0 if Gfx.HQ else 0.0        # distances des modeles : complet, moyen, allege, puis silhouette
var R1 := 62.0 if Gfx.HQ else 30.0
var R2 := 130.0 if Gfx.HQ else 75.0
var RF := 340.0 if Gfx.PC else 300.0 if Gfx.HQ else 220.0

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
	if kind == "bri":      # rampe bleue posee sur le toit
		m.shadow_mesh = null; var g := Geo.new(); var b := StandardMaterial3D.new(); b.albedo_color = Color(0.012, 0.012, 0.014); b.roughness = 0.3; var l := StandardMaterial3D.new(); l.albedo_color = Color(0.01, 0.05, 0.45); l.roughness = 0.08; l.emission_enabled = true; l.emission = Color(0.0, 0.10, 0.9); l.emission_energy_multiplier = 0.5
		g.box(b, Vector3(0, 2.0, -0.35), Vector3(1.18, 0.05, 0.24)); for x in [-0.36, 0.36]: g.box(l, Vector3(x, 2.065, -0.35), Vector3(0.44, 0.085, 0.22), Color.WHITE, 1.0, 0.0, true)
		var q := g.mesh(); for i in q.get_surface_count(): m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q.surface_get_arrays(i)); m.surface_set_material(m.get_surface_count() - 1, q.surface_get_material(i))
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
	nuit = n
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
	var m2 := car_mesh(kind, 2); var low := _low(kind, m2); var o := [_mm(car_mesh(kind, 0), n, true, false) if Gfx.HQ else null, _mm(car_mesh(kind, 1), n, true, false), _mm(m2, n, true, false), _mm(low, n, true, false), null]
	if Gfx.HQ: o[4] = _mm(low, n, true, true); (get_child(get_child_count() - 1) as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY      # ombre des voitures proches : silhouette, invisible a l'ecran
	return o

func _new_car(kind: String) -> Dictionary:
	var d: Dictionary = Veh.INFO[_base(kind)]; var big: bool = d.L > 6.5
	return {v = 6.0, pos = Vector3(0, -500, 0), dir = Vector3.FORWARD, wait = 0.0, vmax = rng.randf_range(0.72, 0.85) if big else rng.randf_range(0.85, 1.15), kind = kind, hl = d.L * 0.5, hw = d.hw, r = d.r, spin = 0.0, nm = 0.0, side = 0.0, col = paint(kind), big = big,
		e = -1, rev = false, ln = 0, path = PackedVector2Array(), arc = PackedFloat32Array(), i = 0, s = 0.0, stop = 0.0, ne = -1, nrev = false, gap = 99.0, gv = 0.0, tilt = Basis.IDENTITY, a0 = 0.0,
		urg = kind in URGENCE, sir = false, fix = false, lat = 0.0, yo = 0.0, yl = 0.0, lt = rng.randf() * 8.0, dive = 0.0, kick = Vector3.ZERO, kv = Vector3.ZERO, ky = 0.0, stun = 0.0, hon = 0.0, gho = 0.0, fr = rng.randf()}
func setup(c: City) -> void:
	city = c; K = c.K; rng.seed = 11; _lights(); var per := {}
	for q in URGENCE:      # les deux premieres places de chaque service, toujours presentes
		for k in (2 if Gfx.HQ or q == "bri" else 1): cars.append(_new_car(q)); per[q] = per.get(q, 0) + 1
	for i in N_CARS - cars.size(): var kind: String = FLEET[i % FLEET.size()]; cars.append(_new_car(kind)); per[kind] = per.get(kind, 0) + 1
	_barrages(per)
	for k in per: mm_car[k] = _fleet(k, per[k]); mm_glow[k] = _mm(glow_mesh(k), per[k], false, false)
	var pc := {}; for k in PARK: pc[k] = pc.get(k, 0) + 1
	for k in pc: mm_park[k] = _fleet(k, PCAP * pc[k]); mm_park[k].append(_mm(glow_mesh(k, false), PCAP * pc[k], false, false))
	_beacons(); _setup_peds()

func _lod(d: float) -> int: return 0 if d < R0 else 1 if d < R1 else 2 if d < R2 else 3
## camera : position et direction ; ce qui est derriere et loin n'est pas dessine
var view := Vector3.ZERO
func _seen(p: Vector3, pp: Vector3, d: float) -> bool: return d < 32.0 or (d < RF * 1.15 and (view == Vector3.ZERO or (p - pp).dot(view) > 0.05 * d))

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
	var n := {}; for k in mm_park: n[k] = [0, 0, 0, 0, 0, 0]
	for key in pk.keys(): if not city.tiles.has(key) or city.tiles[key].stage < 2: pk.erase(key)
	for t in city.near_tiles(pp, RF):
		var c: Vector3 = t.o + Vector3(80, pp.y, 80) - pp
		if view != Vector3.ZERO and Vector2(c.x, c.z).length() > 150.0 and Vector2(c.x, c.z).dot(Vector2(view.x, view.z)) < -113.0: continue
		for q in _tile_parks(t):
			var o: Vector3 = q[0].origin; var d := o.distance_to(pp)
			if not _seen(o, pp, d): continue
			var l := _lod(d); var m: Array = mm_park[q[1]]; var w: Array = n[q[1]]; if w[l] >= m[2].instance_count: continue
			m[l].set_instance_transform(w[l], q[0]); m[l].set_instance_custom_data(w[l], q[2]); w[l] += 1
			if l < 2 and Gfx.HQ: m[4].set_instance_transform(w[4], q[0]); m[4].set_instance_custom_data(w[4], q[2]); w[4] += 1
			if d < 90.0 and w[5] < m[5].instance_count: m[5].set_instance_transform(w[5], q[0]); w[5] += 1
	for k in mm_park:
		for l in 6: if mm_park[k][l] != null: mm_park[k][l].visible_instance_count = n[k][l]
var pk_t := 0

# ---------------------------------------------------------------- circulation
## vitesses de croisiere par type de rue (m/s)
const CRUISE := {0: 9.0, 1: 21.0, 2: 13.0, 3: 6.0, 4: 10.0, 5: 8.0, 6: 8.5, 7: 11.0, 8: 7.0}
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
func _plan(c, a0: float, keep := false) -> void:      # trajectoire : voie de la rue + courbe jusqu'a la suivante
	if not keep: _next(c)
	c.a0 = a0; var n := K.en[c.e * 2 + (0 if c.rev else 1)]; var p := _lane_path(c.e, c.rev, c.ln, a0, _rad(n, c.e)); var L := 0.0; c.arc = PackedFloat32Array([0.0])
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
	c.dir = Vector3(f.x, 0, f.y); var y0 := _gy(p + f * 1.4, c.e); var y1 := _gy(p - f * 1.4, c.e); var r := Vector3(-f.y, 0, f.x); var h: float = atan2(c.get("lv", 0.0), maxf(c.v, 4.0)) + c.ky; c.pos = Vector3(p.x, (y0 + y1) * 0.5, p.y) + r * (c.lat + c.yo) + c.kick
	c.tilt = Basis.looking_at(Vector3(f.x, (y0 - y1) / 2.8, f.y), Vector3.UP) * Basis(Vector3.UP, -h) * Basis(Vector3.RIGHT, c.dive); c.dir = Vector3(f.x, 0, f.y).rotated(Vector3.UP, -h)
func _gy(p: Vector2, e: int) -> float: return city.hillroad.proj(p, false)[3] if K.etype(e) == 4 and city.hillroad.owns(p) else maxf(K.height(p.x, p.y), -1.0)

## rue du joueur, orientee dans le sens de son regard : [rue, sens inverse, abscisse]
var pe := []
func _player_edge(pp: Vector3) -> void:
	var q := K.nearest(Vector2(pp.x, pp.z), [1, 2]); if q.is_empty() or q[4] > K.half(q[0]) + 1.5: q = K.nearest(Vector2(pp.x, pp.z), [0, 1, 2, 4, 6, 7])      # la grande voie d'abord, pas la bretelle voisine
	if q.is_empty(): pe = []; return
	var s := 0.0; var p := K.edge_pts(q[0]); for i in int(q[1]): s += p[i].distance_to(p[i + 1])
	s += p[q[1]].distance_to(q[3]); var rev: bool = view != Vector3.ZERO and Vector2(view.x, view.z).dot(q[6]) < 0.0; pe = [q[0], rev, K.elen[q[0]] - s if rev else s]
## avance (ou recule) de d metres depuis la rue du joueur en gardant le cap
func _along(d: float) -> Array:
	var e: int = pe[0]; var rev: bool = pe[1]; var s: float = pe[2] + d
	for k in 24:
		if s >= 0.0 and s <= K.elen[e]: return [e, rev, s]
		var fw := s > 0.0; var n := K.en[e * 2 + (1 if fw != rev else 0)]; var p := K.edge_pts(e, rev); var dir := (p[-1] - p[-2]).normalized() if fw else (p[0] - p[1]).normalized(); var b := -1; var bw := 0.35; var br := false; s = s - K.elen[e] if fw else -s
		for x in K.adj[n]:
			if x == e or K.en[x * 2] == K.en[x * 2 + 1]: continue
			var r2 := K.en[x * 2] != n; var q := K.edge_pts(x, r2); var w := dir.dot((q[1] - q[0]).normalized()) + (0.3 if K.etype(x) == K.etype(e) else 0.0); if w > bw: bw = w; b = x; br = r2
		if b < 0: return []
		e = b; rev = br if fw else not br; if not fw: s = K.elen[e] - s
	return []
func _set_on(c, e: int, rev: bool, s: float, ln: int, pp: Vector3, dmin: float) -> bool:
	c.e = e; c.rev = rev; c.ln = ln; _calm(c); _plan(c, 4.0); c.s = clampf(s - 4.0, 0.0, c.stop * 0.96); c.v = CRUISE[K.etype(e)] * 0.75; _on_path(c)
	var q: Vector3 = c.pos; var d := Vector2(q.x - pp.x, q.z - pp.z).length(); var m: float = c.hl + 4.0
	if d < dmin or cars.any(func(o): return not is_same(o, c) and o.e != -1 and absf(o.pos.x - q.x) < m + o.hl and absf(o.pos.z - q.z) < m + o.hl and o.pos.distance_squared_to(q) < (m + o.hl) * (m + o.hl)): c.e = -1; c.pos = Vector3(0, -500, 0); return false
	return true
## degage les abords (la moto vient d'etre reposee sur la route)
func clear_near(p: Vector3, r: float) -> void:
	for c in cars: if c.e >= 0 and c.pos.distance_to(p) < r + c.hl: c.e = -1; c.pos = Vector3(0, -500, 0)
func _calm(c) -> void: c.sir = false; c.lat = 0.0; c.yo = 0.0; c.yl = 0.0; c.kick = Vector3.ZERO; c.kv = Vector3.ZERO; c.ky = 0.0; c.stun = 0.0; c.wait = 0.0; c.gho = 0.0; c.gap = 99.0; c.dive = 0.0; c.lv = 0.0
func _spawn(c, pp: Vector3, r0: float, r1: float) -> bool:
	for t in 8:
		# la rue du joueur d'abord : devant (hors de vue) ou derriere, dans les deux sens
		if not pe.is_empty() and rng.randf() < {0: 0.30, 1: 0.88, 2: 0.70, 4: 0.6, 6: 0.3, 7: 0.7}.get(K.etype(pe[0]), 0.3):
			var ah := rng.randf() < 0.72; var d := lerpf(maxf(r0, 175.0) if r0 > 60.0 else r0, r1 * 1.12, rng.randf()) if ah else -lerpf(maxf(r0 * 0.6, 24.0), r1 * 0.75, rng.randf()); var q := _along(d); if q.is_empty(): continue
			var op := rng.randf() < 0.48; if (c.big and K.half(q[0]) < 3.4) or K.elen[q[0]] < 20.0: continue
			if _set_on(c, q[0], q[1] != op, K.elen[q[0]] - q[2] if op else q[2], rng.randi() % 3, pp, 16.0): return true
			continue
		var a := rng.randf() * TAU; var R := lerpf(r0, r1, sqrt(rng.randf())); var p := Vector2(pp.x + cos(a) * R, pp.z + sin(a) * R); var L: PackedInt32Array = K.grid.get(floori(p.x / 64.0) * 100000 + floori(p.y / 64.0), PackedInt32Array()); if L.is_empty(): continue
		var e := -1; var bw := -1.0
		for x in L: var w: float = {0: 0.8, 1: 5.0, 2: 3.5, 3: 0.0, 4: 1.2, 5: 0.15, 6: 0.3, 7: 1.5, 8: 0.0}[K.etype(x)] * rng.randf(); if w > bw: bw = w; e = x
		if e < 0 or bw <= 0.0 or K.elen[e] < 24.0 or (c.big and K.half(e) < 3.4): continue
		if not _set_on(c, e, rng.randf() < 0.5, rng.randf() * K.elen[e] * 0.85, rng.randi() % 3, pp, r0 * 0.7): continue
		var dd := Vector2(c.pos.x - pp.x, c.pos.z - pp.z).length()
		if r0 > 60.0 and dd < 170.0 and view != Vector3.ZERO and (c.pos - pp).dot(view) > 0.55 * dd: c.e = -1; c.pos = Vector3(0, -500, 0); continue      # jamais sous les yeux du joueur
		return true
	c.e = -1; c.pos = Vector3(0, -500, 0); return false
## repeuple tout de suite autour d'un point (depart, teleportation)
func populate(pp: Vector3) -> void:
	_player_edge(pp)
	for c in cars: if not c.fix: c.e = -1; c.pos = Vector3(0, -500, 0)
	var k := 0
	for c in cars:      # un tiers tout pres du joueur : la rue est vivante des la premiere seconde
		if c.fix: continue
		k += 1; if k % 3 != 0 or not _spawn(c, pp, 13.0, 110.0): _spawn(c, pp, 20.0, RF * 0.9)
	for p in peds: _spawn_ped(p, pp, 6.0, 120.0)
	urg_t = 7.0; _place_all(pp); _place_parks(pp); _tick_peds(0.0, pp, 0.0)

func _place_all(pp: Vector3) -> void:
	var n := {}; var nb := 0; var ft := Time.get_ticks_msec() * 0.001; near_lit = []
	for c in cars:
		if c.e == -1: continue
		var d: float = Vector3(c.pos).distance_to(pp)
		if c.sir or c.fix:
			if d < 420.0:
				if d < 70.0: near_lit.append([d, c])
				var B: Vector3 = Veh.BEACON[c.kind]; var ph := fposmod(ft * 1.9 + c.fr, 1.0); var hot := 1.35 if Gfx.PC else 1.0
				for sd in 2:
					var u := fposmod(ph + 0.5 * sd, 1.0); var on := 1.0 if u < 0.09 or (u > 0.16 and u < 0.25) else 0.0; if on < 0.5 or nb >= mm_beac.instance_count: continue
					mm_beac.set_instance_transform(nb, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * (1.0 + d * 0.006)), c.pos + c.tilt * Vector3(B.x * (1.0 if sd else -1.0), B.y + 0.03, B.z))); mm_beac.set_instance_color(nb, Color(0.12, 0.35, 1.0) * hot if c.kind != "ambu" or sd else Color(1.0, 0.10, 0.06) * hot); nb += 1
		if not _seen(c.pos, pp, d): continue
		var x := Transform3D(c.tilt, c.pos); var l := _lod(d); var key: String = c.kind; if not n.has(key): n[key] = [0, 0, 0, 0, 0, 0]
		var w: Array = n[key]; var m: Array = mm_car[key]; var cu := Color(c.spin, c.col.r, c.col.g, c.col.b)
		m[l].set_instance_transform(w[l], x); m[l].set_instance_custom_data(w[l], cu); w[l] += 1
		if l < 2 and Gfx.HQ: m[4].set_instance_transform(w[4], x); m[4].set_instance_custom_data(w[4], cu); w[4] += 1
		if d < 210.0 or l == 3: mm_glow[key].set_instance_transform(w[5], x); w[5] += 1
	for k in mm_car:
		for l in 5: if mm_car[k][l] != null: mm_car[k][l].visible_instance_count = n[k][l] if n.has(k) else 0
		mm_glow[k].visible_instance_count = n[k][5] if n.has(k) else 0
	mm_beac.visible_instance_count = nb

# ---------------------------------------------------------------- urgences
var mm_beac: MultiMesh; var near_lit := []; var omni: Array = []; var horns: Array = []; var urg_t := 7.0; var urg_i := 0; var say_t := 0.0; var alerte := ""
func _beacons() -> void:
	var q := QuadMesh.new(); q.size = Vector2(1.5, 1.5); var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.albedo_texture = City.tx("glow"); m.vertex_color_use_as_albedo = true; m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; m.billboard_keep_scale = true; q.material = m
	mm_beac = MultiMesh.new(); mm_beac.transform_format = MultiMesh.TRANSFORM_3D; mm_beac.use_colors = true; mm_beac.mesh = q; mm_beac.instance_count = 48; mm_beac.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm_beac; mi.custom_aabb = AABB(Vector3(-6000, -20, -4000), Vector3(12500, 260, 8000)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; add_child(mi)
	for i in (3 if Gfx.PC else 1): var l := OmniLight3D.new(); l.omni_range = 19.0; l.omni_attenuation = 1.2; l.light_color = Color(0.15, 0.38, 1.0); l.shadow_enabled = false; l.visible = false; add_child(l); omni.append(l)
	if DisplayServer.get_name() == "headless": return
	for i in 2: var a := AudioStreamPlayer3D.new(); a.unit_size = 14.0; a.max_distance = 260.0; a.max_db = 0.0; a.volume_db = -4.0; add_child(a); horns.append([a, null, 0.0])
func _tick_lights() -> void:
	near_lit.sort_custom(func(a, b): return a[0] < b[0]); var ft := Time.get_ticks_msec() * 0.001
	for i in omni.size():
		var l: OmniLight3D = omni[i]; if i >= near_lit.size(): l.visible = false; continue
		var c = near_lit[i][1]; var u := fposmod(ft * 3.8 + c.fr * 2.0, 1.0); var on := u < 0.18 or (u > 0.32 and u < 0.5); l.visible = on
		if on: l.position = c.pos + Vector3.UP * (Veh.BEACON[c.kind].y + 0.5); l.light_energy = 2.2 + 5.0 * nuit; l.light_color = Color(1.0, 0.12, 0.08) if c.kind == "ambu" and fposmod(ft * 1.9, 1.0) < 0.5 else Color(0.15, 0.38, 1.0)
var nuit := 0.0
static var _loops := {}
static func loop_wav(n: String) -> AudioStreamWAV:
	if not _loops.has(n): var s: AudioStreamWAV = load("res://sounds/" + n + ".wav").duplicate(); s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_begin = 0; s.loop_end = int(s.get_length() * s.mix_rate) - 1; _loops[n] = s
	return _loops[n]
func _tick_sirens(dt: float, pp: Vector3) -> void:
	if horns.is_empty(): return
	var L := cars.filter(func(c): return c.sir and c.e >= 0 and c.pos.distance_squared_to(pp) < 62000.0); L.sort_custom(func(a, b): return a.pos.distance_squared_to(pp) < b.pos.distance_squared_to(pp))
	for i in horns.size():
		var h: Array = horns[i]; var a: AudioStreamPlayer3D = h[0]; if i >= L.size(): if a.playing: a.stop(); h[1] = null
		if i >= L.size(): continue
		var c = L[i]; var d: float = c.pos.distance_to(pp); if not is_same(h[1], c): a.stream = loop_wav(SIRENE[c.kind]); a.position = c.pos; a.play(); h[2] = d
		h[1] = c; a.position = c.pos + Vector3.UP * 2.0; var vr: float = (h[2] - d) / maxf(dt, 0.004); h[2] = d; a.pitch_scale = lerpf(a.pitch_scale, clampf(1.0 + vr / 340.0, 0.86, 1.14), 0.12)      # effet Doppler
## fait passer un service d'urgence pres du joueur, a tour de role
func _urgence(pp: Vector3) -> bool:
	var kd: String = ["ambu", "police", "bri", "gend", "ambu", "patrol"][urg_i % 6]; urg_i += 1; var front := urg_i % 3 == 0; var k := 0
	for c in cars:
		if c.kind != kd or c.fix or (c.e >= 0 and c.pos.distance_to(pp) < 200.0): continue
		var ty := 0; var ok := false
		for t in 10:      # cherche une place libre sur la rue du joueur
			var dd := 16.0 * k + 9.0 * t; var q := _along((RF * 0.8 + dd) if front else -(120.0 + dd)); if q.is_empty() or K.elen[q[0]] < 14.0: continue
			ty = K.etype(q[0]); if _set_on(c, q[0], q[1] != front, K.elen[q[0]] - q[2] if front else q[2], t % 3 if ty == 1 else 0, pp, 80.0): ok = true; break
		if not ok: continue
		c.sir = true; c.v = CRUISE[ty] * 1.3; k += 1; if k == 1 and not front: alerte = "أفسح الطريق: " + NOMS[kd]
		if kd != "bri" or k == 2: break
	return k > 0
## voie voisine libre pour c ?
func _free(c, ln: int, near: Array, pp: Vector3) -> bool:
	var dl := _lane(c.e, ln) - _lane(c.e, c.ln); var r := Vector3(-c.dir.z, 0, c.dir.x); var bk: float = 9.0 + c.hl
	for o in near:
		if is_same(o, c): continue
		var d: Vector3 = o.pos - c.pos; var f := d.dot(c.dir); if f < -bk - maxf(0.0, o.v - c.v) * 1.6 - o.hl or f > 13.0 + o.hl + maxf(0.0, c.v - o.v) * 1.2: continue
		if absf(d.dot(r) - dl) < 1.7: return false
	var q := pp - Vector3(c.pos); return not (absf(q.dot(c.dir)) < 9.0 + c.hl and absf(q.dot(r) - dl) < 1.8)
func _change(c, ln: int) -> void:
	var p0: Vector3 = c.pos - c.kick; var r := Vector3(-c.dir.z, 0, c.dir.x); var fr: float = c.s / maxf(1.0, c.stop); c.ln = ln; _plan(c, c.a0, true); c.s = fr * c.stop; c.i = 0; c.lat = 0.0; var y: float = c.yo; c.yo = 0.0; _on_path(c)
	c.s = clampf(c.s + (p0 - c.pos).dot(c.dir), 0.0, c.stop); c.i = 0; _on_path(c); c.lat = clampf((p0 - c.pos).dot(r) - y, -5.0, 5.0); c.yo = y; _on_path(c)

# ---------------------------------------------------------------- barrages de police et de gendarmerie
var barr: Array = []      # {pos, dir, kind, t}
func _barrages(per: Dictionary) -> void:
	var L := []
	for q in [[2080.0, 1.0, "patrol"], [5250.0, -1.0, "gend"], [8350.0, 1.0, "gend"], [900.0, -1.0, "patrol"]]:
		var v := (9.6 if q[1] > 0.0 else -22.8); var A := K.rocade(q[0], v); L.append([A[0], A[1] * q[1], q[2], A[0] - Vector2(-A[1].y, A[1].x) * (3.4 if q[1] > 0.0 else -3.4)])
	for q in L:
		var d := Vector3(q[1].x, 0, q[1].y); var r := Vector3(-d.z, 0, d.x); var p := Vector3(q[0].x, K.height(q[0].x, q[0].y), q[0].y); var g := Geo.new(); var or_ := Color(0.95, 0.20, 0.02); var wh := Color(0.85, 0.85, 0.82)
		for k in 2:      # deux vehicules gares en epi sur le bas-cote
			var c := _new_car(q[2]); c.fix = true; c.e = -2; c.pos = p + r * 2.4 + d * (k * 8.5) + Vector3.UP * City.CURB; c.tilt = Basis.looking_at(d.rotated(Vector3.UP, 0.42 if k == 0 else 0.0), Vector3.UP); c.dir = -c.tilt.z; cars.append(c); per[q[2]] = per.get(q[2], 0) + 1
		for k in 9:      # cones le long de la voie
			var o := p - r * lerpf(-0.2, 1.1, minf(1.0, k / 4.0)) + d * (k * 5.0 - 34.0) + Vector3.UP * 0.02; g.box(city.M.paint, o + Vector3.UP * 0.02, Vector3(0.36, 0.04, 0.36), Color(0.03, 0.03, 0.03)); g.tube(city.M.paint, o, o + Vector3.UP * 0.24, 0.15, 0.105, 10, or_); g.tube(city.M.paint, o + Vector3.UP * 0.24, o + Vector3.UP * 0.42, 0.105, 0.065, 10, wh); g.tube(city.M.paint, o + Vector3.UP * 0.42, o + Vector3.UP * 0.66, 0.065, 0.022, 10, or_)
		var node := Node3D.new(); add_child(node); g.node(node, false, 260.0)
		for k in 2:      # panneaux
			var o := p + r * 0.7 + d * (-46.0 + k * 38.0) + Vector3.UP * City.CURB; var pn := Node3D.new(); pn.transform = Transform3D(Basis.looking_at(d, Vector3.UP), o); node.add_child(pn); var pg := Geo.new(); var bl := Color(0.01, 0.05, 0.30) if q[2] == "patrol" else Color(0.0, 0.14, 0.06)
			pg.box(city.M.metal, Vector3(-0.42, 0.7, 0), Vector3(0.05, 1.4, 0.05), Color(0.35, 0.35, 0.35)); pg.box(city.M.metal, Vector3(0.42, 0.7, 0), Vector3(0.05, 1.4, 0.05), Color(0.35, 0.35, 0.35)); pg.box(city.M.paint, Vector3(0, 1.35, 0.03), Vector3(1.5, 0.95, 0.03), wh); pg.box(city.M.paint, Vector3(0, 1.35, 0.045), Vector3(1.42, 0.87, 0.02), bl); pg.node(pn, false, 260.0)
			var lb := Label3D.new(); lb.text = (["حاجز أمني\nخفف السرعة 40", "قف  STOP\n" + ("الشرطة" if q[2] == "patrol" else "الدرك الوطني")][k]); lb.font = load("res://assets/Tajawal-Bold.ttf"); lb.font_size = 60; lb.pixel_size = 0.0042; lb.outline_size = 0; lb.position = Vector3(0, 1.35, 0.06); lb.shaded = false; lb.visibility_range_end = 130.0; lb.double_sided = false; pn.add_child(lb); city.circles.append(Vector3(o.x, o.z, 0.45))
		barr.append({pos = p, dir = d, kind = q[2], t = 0.0})

## choc avec la moto : la voiture est poussee, freine et klaxonne
func bump(c, n: Vector3, vn: float) -> void:
	if vn < 1.2: return
	var k := minf(vn, 22.0) * (0.05 if c.big else 0.13); c.kv -= n * k; var r := Vector3(-c.dir.z, 0, c.dir.x); c.ky += clampf(-n.dot(r) * k * 0.035, -0.12, 0.12); c.v = maxf(0.0, c.v - vn * 0.10); c.stun = maxf(c.stun, clampf(vn * 0.35, 0.8, 4.0)); c.hon = 0.35

var _fr := 0
var cells := {}; var pfw := Vector3.FORWARD      # cap de la moto
func _near(p: Vector3) -> Array:
	var o := []; var x := floori(p.x / 40.0); var z := floori(p.z / 40.0)
	for i in range(x - 1, x + 2): for j in range(z - 1, z + 2): var q = cells.get(i * 100000 + j); if q != null: o.append_array(q)
	return o
signal klaxon(p: Vector3)
func tick(dt: float, time: float, pp: Vector3, pv: float) -> void:
	_fr += 1; var spawned := 0; if _fr % 20 == 1: _player_edge(pp)
	if dt > 0.0: urg_t -= dt; if urg_t <= 0.0 and not pe.is_empty(): urg_t = rng.randf_range(20.0, 34.0) if _urgence(pp) else 2.0
	cells.clear()
	for c in cars:
		if c.e == -1: continue
		var k := floori(c.pos.x / 40.0) * 100000 + floori(c.pos.z / 40.0)
		if cells.has(k): cells[k].append(c)
		else: cells[k] = [c]
	var S := cars.filter(func(q): return q.sir and q.e >= 0)
	var dt0 := dt
	for i in cars.size():
		var c = cars[i]; if c.fix: continue
		dt = dt0
		var far2: float = (c.pos.x - pp.x) * (c.pos.x - pp.x) + (c.pos.z - pp.z) * (c.pos.z - pp.z)
		if c.e < 0 or far2 > RF * RF * 1.9 or (far2 > RF * RF * 0.62 and view != Vector3.ZERO and (c.pos.x - pp.x) * view.x + (c.pos.z - pp.z) * view.z < 0.0 and not c.sir):
			if spawned < 2 and (_fr + i) % 3 == 0: spawned += 1; _spawn(c, pp, RF * 0.42, RF * 0.98)
			if c.e < 0: continue
		if far2 > 19000.0 and dt0 > 0.0:
			if (_fr + i) % 2: continue
			dt = dt0 * 2.0
		var ty := K.etype(c.e); var two: bool = ty == 1 or (ty == 2 and K.half(c.e) >= 8.6); var tv: float = CRUISE[ty] * c.vmax * ([1.18, 1.0, 0.82][c.ln % 3] if ty == 1 else 1.0); if c.sir: tv = CRUISE[ty] * 1.55
		if not c.sir and far2 < 48000.0 and pv < 15.0 and c.dir.dot(pfw) > 0.7 and (c.pos.x - pp.x) * pfw.x + (c.pos.z - pp.z) * pfw.z > 8.0: tv *= lerpf(0.50, 1.0, pv / 15.0)      # le flot reste avec le joueur quand il roule doucement
		var want := tv; tv = minf(tv, c.lim[c.i] * (1.25 if c.sir else 1.0)); var left: float = c.stop - c.s - maxf(0.0, c.hl - 2.4)
		if left > -1.0:
			if left < 55.0:
				if c.lit and City.phase(c.node, c.grp, time) != 0 and left > -0.5: tv = minf(tv, maxf(8.0, left * 0.4) if c.sir else sqrt(maxf(0.0, left - 0.6) * 5.0))
				elif c.turn > 0.5: tv = minf(tv, 4.6 + maxf(0.0, left) * 0.4)
				elif not c.lit and ty == 0: tv = minf(tv, 6.0 + maxf(0.0, left) * 0.3)
		elif c.turn > 0.5: tv = minf(tv, 5.2)
		var fwd: Vector3 = c.dir
		if (_fr + i) % 3 == 0 or dt == 0.0 or dt > dt0 and (_fr + i) % 6 < 2:
			var N := _near(c.pos); var gap := 99.0; var gv := 0.0; var hx: float = 1.72 if not c.sir else 1.55
			for o in N:
				var dx: float = o.pos.x - c.pos.x; var dz: float = o.pos.z - c.pos.z; var f := dx * fwd.x + dz * fwd.z
				if f > 0.0 and f < 46.0 and not is_same(o, c) and absf(dx * fwd.z - dz * fwd.x) < hx and fwd.dot(o.dir) > -0.4:
					var g1: float = f - c.hl - o.hl + 0.2 + maxf(0.0, o.v - c.v) * 0.5; if g1 < gap: gap = g1; gv = o.v * maxf(0.0, fwd.dot(o.dir))
			if c.wait > 5.0: gap = 99.0
			var pd := pp - Vector3(c.pos); var pf := pd.dot(fwd)
			if c.gho <= 0.0 and pf > 0.0 and pf < (62.0 if c.sir else 40.0) and absf(pd.cross(fwd).y) < 1.6 and absf(pd.y) < 5.0:
				var g2: float = pf - c.hl - 1.4; if g2 < gap: gap = g2; gv = pv * maxf(0.0, fwd.dot(pfw))
				if g2 < 5.0 and c.v > 3.0 and pv < 2.0 and c.hon <= 0.0 and rng.randf() < 0.05: c.hon = 6.0; klaxon.emit(c.pos)
			c.gap = gap; c.gv = gv; c.yl = 0.0
			if c.wait > 4.0 and pf > -4.0 and pf < 12.0 and pd.length_squared() < 200.0: c.yl = -1.7 if pd.dot(Vector3(-fwd.z, 0, fwd.x)) > 0.0 else 1.7; if c.wait > 6.0: c.gho = 4.0; c.wait = 0.0; c.gap = 99.0; c.stun = 0.0      # la moto bloque la voie : la voiture la contourne
			for q in S:      # un vehicule prioritaire arrive derriere : on serre a droite
				if c.sir: break
				var d: Vector3 = c.pos - q.pos; var f := d.dot(q.dir); if f > 0.0 and f < 70.0 and absf(d.cross(q.dir).y) < 3.0 and q.dir.dot(fwd) > 0.6: c.yl = 1.7 if two else 1.15; tv = minf(tv, want * 0.6)
			if c.sir and gap < 40.0: c.yl = -1.0
			c.lt -= dt * 3.0
			if two and c.lt <= 0.0 and left > 30.0 and absf(c.lat) < 0.3 and c.stun <= 0.0 and c.v > 2.5:      # changement de voie : depasser, ou se rabattre
				c.lt = rng.randf_range(1.0, 2.2) if c.sir else rng.randf_range(2.5, 9.0); var nl := 3 if ty == 1 else 2; var ln: int = c.ln % nl; var go := -1
				if gap < 28.0 and c.v < want * 0.86: go = ln - 1 if ln > 0 and _free(c, ln - 1, N, pp) else ln + 1 if ln < nl - 1 and _free(c, ln + 1, N, pp) else -1
				elif not c.sir and ln < nl - 1 and gap > 40.0 and rng.randf() < 0.35 and _free(c, ln + 1, N, pp): go = ln + 1
				if go >= 0: _change(c, go)
		else: c.gap -= c.v * dt * 0.35
		if c.gap < 62.0: tv = minf(tv, minf(maxf(0.0, (c.gap - 1.0) * (0.9 if c.sir else 0.72)), c.gv * 0.96 + sqrt(maxf(0.0, c.gap - 1.8) * 9.0)))
		if c.yl > 0.0: tv = minf(tv, want * 0.62)
		for b in barr:      # ralentit au barrage
			if absf(b.pos.x - c.pos.x) + absf(b.pos.z - c.pos.z) > 90.0 or c.sir: continue
			var q: Vector3 = b.pos - c.pos; var f: float = q.dot(b.dir); if f > -14.0 and f < 62.0 and fwd.dot(b.dir) > 0.6 and absf(q.cross(b.dir).y) < 16.0: tv = minf(tv, 6.5 + maxf(0.0, f - 30.0) * 0.4)
		if c.gho > 0.0: c.gho -= dt; tv = minf(tv, 4.0); c.yl = 1.7 if c.yl >= 0.0 else -1.7      # apres une longue attente, passe a cote sans heurter
		if c.stun > 0.0: c.stun -= dt; tv = 0.0
		var v0: float = c.v; c.v = move_toward(c.v, tv, (8.0 if tv < c.v else 4.4 if c.sir else 2.9) * dt); c.dive = lerpf(c.dive, clampf((c.v - v0) / maxf(dt, 0.004) * 0.0042, -0.034, 0.016), minf(1.0, dt * 6.0))
		if c.v < 0.3 and c.gap < 2.0:
			c.wait += dt
			if c.wait > 24.0 and not c.sir and (far2 > 8000.0 or (view != Vector3.ZERO and far2 > 700.0 and (c.pos - pp).dot(view) < 0.0)): c.e = -1; c.pos = Vector3(0, -500, 0); c.wait = 0.0; continue      # bouchon sans issue, hors de vue
		else: c.wait = maxf(0.0, c.wait - dt * 0.7)
		if c.hon > 0.0:
			var h0: float = c.hon; c.hon -= dt; if h0 > 0.2 and c.hon <= 0.2 and c.stun > 0.0: klaxon.emit(c.pos)
		var l0: float = c.lat + c.yo; c.lat = move_toward(c.lat, 0.0, dt * lerpf(0.5, 1.9, clampf(absf(c.lat) * 0.7, 0.0, 1.0)) * (1.5 if c.sir else 1.0)); c.yo = move_toward(c.yo, c.yl, dt * 1.6); c.lv = lerpf(c.get("lv", 0.0), (c.lat + c.yo - l0) / maxf(dt, 0.004), minf(1.0, dt * 5.0))
		if c.kv != Vector3.ZERO or c.kick != Vector3.ZERO:      # apres un choc : glisse, puis reprend sa place
			c.kick += c.kv * dt; c.kv *= exp(-dt * 3.6); c.kick = c.kick.limit_length(3.0); if c.kv.length() < 0.05: c.kv = Vector3.ZERO; if c.stun <= 0.0: c.kick = c.kick.move_toward(Vector3.ZERO, dt * 0.8); c.ky = move_toward(c.ky, 0.0, dt * 0.1)
		c.spin = fposmod(c.spin - c.v * dt / c.r, TAU); c.s += c.v * dt
		if c.s >= c.arc[-1]:
			var ex: float = c.s - c.arc[-1]; c.e = c.ne; c.rev = c.nrev; c.ln = c.nl; _plan(c, c.na0); c.s = ex
		_on_path(c)
	dt = dt0
	_place_all(pp); pk_t += 1
	if pk_t % 7 == 0: _place_parks(pp)
	_tick_lights(); _tick_sirens(dt, pp); _tick_peds(dt, pp, pv)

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
	var w := rng.randf() < 0.42; var L: Array = (WOMEN if w else MEN) if Gfx.HQ and ResourceLoader.exists("res://models/peds/m20.res") else (WOMEN_S if w else MEN_S); var k: String = L[rng.randi() % L.size()]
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
