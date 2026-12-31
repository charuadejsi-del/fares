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
const FLEET_L := ["logan", "symbol", "golf4", "taxi", "sav", "logan", "symbol", "vanhool", "rv", "taxi", "golf4", "skoda", "logan", "symbol", "toyota", "taxi", "sav", "symbol", "golf4", "logan", "rv", "skoda", "symbol", "taxi"]
const FLEET := ["logan", "symbol", "pic", "taxi", "golf4", "sav", "tipo", "p3008", "expert", "vanhool", "symbol", "p106", "logan", "sport", "j5", "golf2", "taxi", "skoda", "jet84", "dyna", "golfr", "symbol", "logan", "tig", "toyota", "passat", "rv", "pic", "jetgli", "taxi", "golf4", "rs5", "renc", "p106", "logan", "may", "symbol", "tipo", "expert", "sav"]
const URGENCE := ["police", "patrol", "gend", "ambu", "bri", "pcv1", "pcv5"]
const ADD := {gend = 4, patrol = 2, bri = 2, police = 2}      # vehicules immobiles des barrages
const SECOURS := ["ambu", "pcv1", "ambu", "pcv5"]
const SIRENE := {police = "sirene_police", patrol = "sirene_police", gend = "sirene_police", ambu = "sirene_ambulance", bri = "sirene_bri", pcv1 = "sirene_ambulance", pcv5 = "sirene_ambulance"}
const NOMS := {police = "الشرطة", patrol = "الشرطة", gend = "الدرك الوطني", ambu = "الإسعاف", bri = "فرقة BRI", pcv1 = "الحماية المدنية", pcv5 = "الحماية المدنية"}
const PARK := ["logan", "symbol", "golf4", "sav", "rv", "symbol", "logan"]      # telephone et site
const PARK_PC := ["logan", "symbol", "golf4", "pic", "tipo", "p106", "logan", "sav", "golf2", "p3008", "symbol", "expert", "jet84", "skoda"]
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
	g.quad(blob(), Vector3(-wh - 0.16, 0.03, L / 2 + 0.16), Vector3(wh + 0.16, 0.03, L / 2 + 0.16), Vector3(wh + 0.16, 0.03, -L / 2 - 0.16), Vector3(-wh - 0.16, 0.03, -L / 2 - 0.16))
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
		_blob = StandardMaterial3D.new(); _blob.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _blob.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _blob.albedo_texture = City.tx("blob"); _blob.albedo_color = Color(1, 1, 1, 0.92)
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
		zf = -float(d.zf), za = float(d.zr), fp = Vector2.ZERO, rp = Vector2.INF, len = d.L, hn = -1, h2 = -1, jx = 0, jw = 0.0, chase = false, e = -1, rev = false, ln = 0, path = PackedVector2Array(), arc = PackedFloat32Array(), i = 0, s = 0.0, stop = 0.0, ne = -1, nrev = false, why = null, bq = -1, bw = 0.0, mw = 0.0, drv = rng.randi() % 997, db = Vector2.RIGHT, tr = 0, jp = PackedVector2Array(), je = -1, jr = false, jl = 0, td = Vector2.RIGHT, gap = 99.0, gv = 0.0, tilt = Basis.IDENTITY, a0 = 0.0,
		urg = kind in URGENCE, sir = false, fix = false, lat = 0.0, yo = 0.0, yl = 0.0, lt = rng.randf() * 8.0, dive = 0.0, kick = Vector3.ZERO, kv = Vector3.ZERO, ky = 0.0, stun = 0.0, hon = 0.0, gho = 0.0, fr = rng.randf()}
func setup(c: City) -> void:
	city = c; K = c.K; rng.seed = 11; _lights(); var per := {}
	for q in URGENCE:      # un vehicule de chaque service circule normalement ; il sert aussi aux poursuites
		if q.begins_with("pcv") and not Gfx.HQ: continue
		for k in (2 if q == "ambu" and Gfx.HQ else 1): cars.append(_new_car(q)); per[q] = per.get(q, 0) + 1
	for i in N_CARS - cars.size(): var kind: String = flotte[i % flotte.size()]; cars.append(_new_car(kind)); per[kind] = per.get(kind, 0) + 1
	for k in ADD: per[k] = per.get(k, 0) + ADD[k]
	for k in per: mm_car[k] = _fleet(k, per[k]); mm_glow[k] = _mm(glow_mesh(k), per[k], false, false)
	var pc := {}; for k in parc: pc[k] = pc.get(k, 0) + 1
	for k in pc: mm_park[k] = _fleet(k, PCAP * pc[k]); mm_park[k].append(_mm(glow_mesh(k, false), PCAP * pc[k], false, false))
	_beacons(); _setup_peds(); _setup_drivers()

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
		var k := i * 8; var kind: String = parc[int(a[k + 7] * 9973.0) % parc.size()]; var q := RandomNumberGenerator.new(); q.seed = int(a[k + 7] * 1e6); var col: Color = PAINTS[q.randi() % PAINTS.size()]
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
var parc: Array = PARK_PC if Gfx.HQ else PARK
var flotte: Array = FLEET if Gfx.HQ else FLEET_L

# ---------------------------------------------------------------- circulation
## vitesses de croisiere par type de rue (m/s)
const CRUISE := {0: 9.0, 1: 21.0, 2: 13.0, 3: 6.0, 4: 10.0, 5: 8.0, 6: 8.5, 7: 11.0, 8: 7.0}
## voie d'une rue, raccourcie aux carrefours
func _lane_path(e: int, rev: bool, ln: int, a0: float, a1: float) -> PackedVector2Array:
	var p := K.shifted(K.edge_pts(e, rev), K.lane(e, rev, ln)); return _trim(p, a0, a1)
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
var _rads := {}
## recul de la ligne d'arret : hors des autres rues, et assez loin quand deux rues se rejoignent en biais
func _rad(n: int, e: int) -> float:
	if K.adj[n].size() <= 2: return 0.6
	var key := n * 40000 + e; if _rads.has(key): return _rads[key]
	var r := 0.0
	for x in K.adj[n]: if x != e: r = maxf(r, 14.0 if K.etype(x) == 1 else K.half(x))
	r += 2.2; var o := []; var out: bool = K.en[e * 2] == n
	for x in K.adj[n]:
		if x == e: continue
		for q in [false, true]: o.append(_trim(K.shifted(K.edge_pts(x, q), K.lane(x, q, K.nlanes(x) - 1)), 0.0, 0.0))
	var best := r
	for z in [false, true]:
		var P := K.shifted(K.edge_pts(e, z), K.lane(e, z, K.nlanes(e) - 1)); var from: bool = z != out      # vrai : la voie part du carrefour
		var rr := r
		while rr < 27.0 and rr < K.elen[e] * 0.45:
			var c := _at(P, rr, from); var ok := true
			for q in o:
				for i in q.size() - 1: if c.distance_to(Geometry2D.get_closest_point_to_segment(c, q[i], q[i + 1])) < 2.5: ok = false; break
				if not ok: break
			if ok: break
			rr += 1.5
		if rr < 27.0 and rr < K.elen[e] * 0.45: best = maxf(best, rr)
	_rads[key] = best; return best
func _at(P: PackedVector2Array, d: float, from: bool) -> Vector2:
	var n := P.size()
	for k in n - 1:
		var a := P[k] if from else P[n - 1 - k]; var b := P[k + 1] if from else P[n - 2 - k]; var L := a.distance_to(b)
		if d <= L: return a.lerp(b, d / maxf(L, 0.001))
		d -= L
	return P[-1] if from else P[0]
func _next(c) -> void:      # rue suivante et raccord
	var n := K.en[c.e * 2 + (0 if c.rev else 1)]; var L: PackedInt32Array = K.adj[n]; var best := -1; var bw := -1.0; var p0 := K.edge_pts(c.e, c.rev); var d0 := (p0[-1] - p0[-2]).normalized(); var r1 := false
	for e in L:
		if e == c.e: continue
		var rev := K.en[e * 2] != n; if K.en[e * 2] == K.en[e * 2 + 1]: continue
		var ty := K.etype(e); var q := K.edge_pts(e, rev); var d1 := (q[1] - q[0]).normalized(); var al := d0.dot(d1); if al < -0.75: continue
		var sd := d1.dot(Vector2(-d0.y, d0.x)); var nlc := K.nlanes(c.e); var tr := 0 if ty == 1 or (al > 0.9 and K.etype(c.e) != 1) else 1 if sd > 0.0 or al > 0.9 else -1; var bad: bool = nlc > 1 and (tr == 1 and c.ln != nlc - 1 or tr == -1 and c.ln != 0)      # on tourne depuis la bonne file
		var w: float = {0: 0.5, 1: 6.0, 2: 2.0, 3: 0.0, 4: 0.5, 5: 0.12, 6: 0.7, 7: 3.0, 8: 0.6}[ty] * (0.35 + rng.randf()) * (1.0 + maxf(0.0, al) * (2.5 if ty == K.etype(c.e) else 0.8))
		if K.elen[e] < 9.0: w *= 0.3
		if K.wide(e) < 4.4: w *= 0.2
		if bad: w *= 0.0001
		var dr := K.drapeau(e, rev); if dr & 1: w *= 0.00001      # bout de la rocade : on sort avant
		if c.big and not dr & 2: w *= 0.0003
		if w > bw: bw = w; best = e; r1 = rev; c.tr = tr
	if best < 0:      # impasse : demi-tour
		best = c.e; r1 = not c.rev; c.tr = 0
	c.ne = best; c.nrev = r1
func _plan(c, a0: float, keep := false) -> void:      # trajectoire : voie de la rue + courbe jusqu'a la suivante
	c.ln = clampi(c.ln, 0, K.nlanes(c.e) - 1)
	if not keep: _next(c)
	c.a0 = a0; var n := K.en[c.e * 2 + (0 if c.rev else 1)]; var p := _lane_path(c.e, c.rev, c.ln, a0, _rad(n, c.e)); var L := 0.0; c.arc = PackedFloat32Array([0.0])
	for i in p.size() - 1: L += p[i].distance_to(p[i + 1]); c.arc.append(L)
	c.stop = L; var nn := K.nlanes(c.ne); c.nl = 0 if nn == 1 else nn - 1 if c.tr == 1 or (K.etype(c.ne) == 1 and K.etype(c.e) != 1) else 0 if c.tr == -1 else mini(c.ln, nn - 1) if K.nlanes(c.e) > 1 else rng.randi() % nn
	var a1 := _rad(n, c.ne); var q := _lane_path(c.ne, c.nrev, c.nl, a1, 0.5); var A := p[-1]; var B := q[0]; var da := (p[-1] - p[-2]).normalized() if p.size() > 1 else Vector2.RIGHT; var db := (q[1] - q[0]).normalized() if q.size() > 1 else da
	var den := da.cross(db); var C := (A + B) * 0.5
	if absf(den) > 0.15: var u := (B - A).cross(db) / den; var w := (B - A).cross(da) / den; if u > 0.0 and w < 0.0: C = A + da * u
	elif da.dot(db) < 0.0: C = A + da * maxf(5.0, A.distance_to(B))
	c.turn = absf(wrapf(da.angle() - db.angle(), -PI, PI)); var st := clampi(int(A.distance_to(B) / 1.6), 3, 14)
	for k in range(1, st + 1): var t := k / float(st); var z := A.lerp(C, t).lerp(C.lerp(B, t), t); L += p[-1].distance_to(z); p.append(z); c.arc.append(L)
	c.jx = p.size() - st - 1; c.db = db; c.path = p; c.i = 0; c.na0 = a1; c.lit = K.feux.has(n); c.node = n; c.grp = city.sig_arm.get(c.e * 2 + (0 if c.rev else 1), 0)
	# virages de la rue : vitesse limite
	c.lim = PackedFloat32Array(); var m := p.size()
	for i in m:
		var x := p[clampi(i - 1, 0, m - 1)]; var y := p[i]; var z := p[clampi(i + 2, 0, m - 1)]; var an := absf((y - x).angle_to(z - y)) if x != y and z != y else 0.0; var R := (x.distance_to(y) + y.distance_to(z)) * 0.5 / maxf(an, 0.01); c.lim.append(clampf(sqrt(2.4 * R), 3.4, 26.0))
	for i in range(m - 2, -1, -1): c.lim[i] = minf(c.lim[i], sqrt(c.lim[i + 1] * c.lim[i + 1] + 2.0 * 2.6 * p[i].distance_to(p[i + 1])))
func _on_path(c, jump := false) -> void:
	var n: int = c.path.size(); while c.i < n - 2 and c.arc[c.i + 1] <= c.s: c.i += 1
	var i: int = c.i; var a: Vector2 = c.path[i]; var b: Vector2 = c.path[i + 1]; var L := maxf(0.001, c.arc[i + 1] - c.arc[i]); var d := (b - a) / L; var u := clampf((c.s - c.arc[i]) / L, 0.0, 1.0)
	var d2: Vector2 = (c.path[i + 2] - b).normalized() if i < n - 2 else d; var d0: Vector2 = (a - c.path[i - 1]).normalized() if i > 0 else d; var t := (d0.lerp(d, 0.5 + u) if u < 0.5 else d.lerp(d2, u - 0.5)).normalized()
	c.td = t; var F: Vector2 = a.lerp(b, u) + Vector2(-t.y, t.x) * (c.lat + c.yo); var wb: float = c.zf + c.za; c.fp = F
	if jump or c.rp == Vector2.INF or c.rp.distance_squared_to(F) > wb * wb * 4.0: c.rp = F - t * wb
	var f: Vector2 = (F - c.rp).normalized(); if f.dot(t) < 0.2: f = t
	c.rp = F - f * wb; _pose(c, F, f)
## pose le vehicule sur ses deux essieux : pente et devers exacts, meme pour un bus de 12 m
func _pose(c, F: Vector2, f: Vector2) -> void:
	var wb: float = c.zf + c.za; var R: Vector2 = c.rp; var y0 := _gy(F, c.e); var y1 := _gy(R, c.e); var u: float = c.za / wb; var p := R.lerp(F, u); var w := Vector2(-f.y, f.x); var m := R.lerp(F, 0.5)
	var ro := clampf((_gy(m + w * 0.7, c.e) - _gy(m - w * 0.7, c.e)) / 1.4, -0.12, 0.12); var fw := Vector3(f.x, (y0 - y1) / wb, f.y).normalized().rotated(Vector3.UP, -c.ky); c.pos = Vector3(p.x, lerpf(y1, y0, u), p.y) + c.kick
	c.tilt = Basis.looking_at(fw, Vector3.UP) * Basis(Vector3.BACK, ro) * Basis(Vector3.RIGHT, c.dive); c.dir = Vector3(f.x, 0, f.y).rotated(Vector3.UP, -c.ky)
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
	var dr := K.drapeau(e, rev); if dr & 1 or (c.big and not dr & 2): c.e = -1; return false
	c.e = e; c.rev = rev; c.ln = ln; _calm(c); _plan(c, 4.0); c.s = clampf(s - 4.0, 0.0, c.stop * 0.96); c.v = CRUISE[K.etype(e)] * 0.75; c.t0 = _fr; c.t1 = -1; c.t2 = -1; _on_path(c, true)
	var q: Vector3 = c.pos; var d := Vector2(q.x - pp.x, q.z - pp.z).length(); var m: float = c.hl + 4.0
	var bad := d < dmin
	for b in barr: if b.e == e and b.rev == rev and absf((b.pos - q).dot(b.dir)) < 62.0: bad = true      # jamais au milieu d'un barrage
	for o in cars:      # place libre, et vitesse accordee a celle des voisins
		if bad: break
		if is_same(o, c) or o.e == -1: continue
		var dx: float = o.pos.x - q.x; var dz: float = o.pos.z - q.z; var r2 := dx * dx + dz * dz; var mm: float = m + o.hl
		if r2 < mm * mm: bad = true; break
		if r2 > 3600.0 or c.dir.dot(o.dir) < 0.5 or absf(dx * c.dir.z - dz * c.dir.x) > 2.2: continue
		var f: float = dx * c.dir.x + dz * c.dir.z; var g: float = absf(f) - c.hl - o.hl - 2.0
		if f > 0.0: c.v = minf(c.v, o.v + sqrt(maxf(0.0, g) * 5.0))
		elif o.v > c.v and g < (o.v * o.v - c.v * c.v) / 7.0 + 4.0: bad = true
	if bad: _out(c); return false
	c.v = minf(c.v, c.lim[c.i]); if c.stop - c.s < 40.0: c.v = minf(c.v, sqrt(maxf(0.0, c.stop - c.s - 2.0) * 5.0))
	return true
## degage les abords (la moto vient d'etre reposee sur la route)
func clear_near(p: Vector3, r: float) -> void:
	for c in cars: if c.e >= 0 and c.pos.distance_to(p) < r + c.hl: _out(c)
func _out(c) -> void: _leave(c); c.e = -1; c.pos = Vector3(0, -500, 0)
## un vehicule de poursuite reprend la circulation normale
func rejoin(c) -> void:
	c.fix = false; c.chase = false; c.sir = false; var p := Vector2(c.pos.x, c.pos.z); var A := K.nearest(p); if A.is_empty() or A[4] > 9.0: _out(c); return
	var e: int = A[0]; var rev: bool = Vector2(A[6].x, A[6].y).dot(Vector2(c.dir.x, c.dir.z)) < 0.0; var P := K.edge_pts(e); var s := 0.0; for i in A[1]: s += P[i].distance_to(P[i + 1])
	s += P[A[1]].distance_to(A[3]); if rev: s = K.elen[e] - s
	if K.drapeau(e, rev) & 1: _out(c); return
	var v: float = c.v; var rp: Vector2 = c.rp; var fp: Vector2 = c.fp; c.e = e; c.rev = rev; c.ln = 0; _calm(c); _plan(c, 4.0); c.s = clampf(s - 4.0 + c.zf, 0.0, c.stop * 0.98); c.v = v; _on_path(c, true); var t: Vector2 = c.td; c.lat = clampf((fp - c.fp).dot(Vector2(-t.y, t.x)), -5.0, 5.0); c.rp = rp; _on_path(c)
func _calm(c) -> void: c.sir = false; c.lat = 0.0; c.yo = 0.0; c.yl = 0.0; c.kick = Vector3.ZERO; c.kv = Vector3.ZERO; c.ky = 0.0; c.stun = 0.0; c.wait = 0.0; c.gho = 0.0; c.gap = 99.0; c.dive = 0.0; c.lv = 0.0; c.rp = Vector2.INF; c.jw = 0.0; c.bq = -1; c.bw = 0.0; _leave(c)
func _spawn(c, pp: Vector3, r0: float, r1: float) -> bool:
	if Carte.VILLE == 1: return false      # Constantine : circulation a l'etape suivante
	for t in 8:
		# la rue du joueur d'abord : devant (hors de vue) ou derriere, dans les deux sens
		if not pe.is_empty() and rng.randf() < {0: 0.30, 1: 0.88, 2: 0.70, 4: 0.6, 6: 0.3, 7: 0.7}.get(K.etype(pe[0]), 0.3):
			var ah := rng.randf() < 0.72; var d := lerpf(maxf(r0, 175.0) if r0 > 60.0 else r0, r1 * 1.12, rng.randf()) if ah else -lerpf(maxf(r0 * 0.6, 24.0), r1 * 0.75, rng.randf()); var q := _along(d); if q.is_empty(): continue
			var op := rng.randf() < 0.48; if K.elen[q[0]] < 20.0: continue
			if _set_on(c, q[0], q[1] != op, K.elen[q[0]] - q[2] if op else q[2], rng.randi() % 3, pp, 16.0): return true
			continue
		var a := rng.randf() * TAU; var R := lerpf(r0, r1, sqrt(rng.randf())); var p := Vector2(pp.x + cos(a) * R, pp.z + sin(a) * R); var L: PackedInt32Array = K.grid.get(floori(p.x / 64.0) * 100000 + floori(p.y / 64.0), PackedInt32Array()); if L.is_empty(): continue
		var e := -1; var bw := -1.0
		for x in L: var w: float = {0: 0.8, 1: 5.0, 2: 3.5, 3: 0.0, 4: 1.2, 5: 0.15, 6: 0.3, 7: 1.5, 8: 0.0}[K.etype(x)] * rng.randf(); if w > bw: bw = w; e = x
		if e < 0 or bw <= 0.0 or K.elen[e] < 24.0: continue
		if not _set_on(c, e, rng.randf() < 0.5, rng.randf() * K.elen[e] * 0.85, rng.randi() % 3, pp, r0 * 0.7): continue
		var dd := Vector2(c.pos.x - pp.x, c.pos.z - pp.z).length()
		if r0 > 60.0 and dd < 170.0 and view != Vector3.ZERO and (c.pos - pp).dot(view) > 0.55 * dd: _out(c); continue      # jamais sous les yeux du joueur
		return true
	_out(c); return false
## repeuple tout de suite autour d'un point (depart, teleportation)
func populate(pp: Vector3) -> void:
	_player_edge(pp)
	for c in cars: if not c.fix: _out(c)
	var k := 0
	for c in cars:      # un tiers tout pres du joueur : la rue est vivante des la premiere seconde
		if c.fix: continue
		k += 1; if k % 3 != 0 or not _spawn(c, pp, 13.0, 110.0): _spawn(c, pp, 20.0, RF * 0.9)
	for p in peds: _spawn_ped(p, pp, 6.0, 120.0)
	urg_t = rng.randf_range(80.0, 150.0); _place_all(pp); _place_parks(pp); _tick_peds(0.0, pp, 0.0)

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
	mm_beac.visible_instance_count = nb; _place_drivers(pp)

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
	var L := cars.filter(func(c): return c.sir and (c.e >= 0 or c.chase) and c.pos.distance_squared_to(pp) < 62000.0); L.sort_custom(func(a, b): return a.pos.distance_squared_to(pp) < b.pos.distance_squared_to(pp))
	for i in horns.size():
		var h: Array = horns[i]; var a: AudioStreamPlayer3D = h[0]; if i >= L.size(): if a.playing: a.stop(); h[1] = null
		if i >= L.size(): continue
		var c = L[i]; var d: float = c.pos.distance_to(pp); if not is_same(h[1], c): a.stream = loop_wav(SIRENE[c.kind]); a.position = c.pos; a.play(); h[2] = d
		h[1] = c; a.position = c.pos + Vector3.UP * 2.0; var vr: float = (h[2] - d) / maxf(dt, 0.004); h[2] = d; a.pitch_scale = lerpf(a.pitch_scale, clampf(1.0 + vr / 340.0, 0.86, 1.14), 0.12)      # effet Doppler
## fait passer un service d'urgence pres du joueur, a tour de role
func _urgence(pp: Vector3) -> bool:
	if Carte.VILLE == 1: return false
	var kd: String = SECOURS[urg_i % SECOURS.size()];      # secours seulement : la police ne sort que pour une raison (garde.gd)
	urg_i += 1; var front := urg_i % 3 == 0; var k := 0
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
	var dl := K.lane(c.e, c.rev, ln) - K.lane(c.e, c.rev, c.ln); var r := Vector3(-c.dir.z, 0, c.dir.x); var bk: float = 9.0 + c.hl
	for o in near:
		if is_same(o, c): continue
		var d: Vector3 = o.pos - c.pos; var f := d.dot(c.dir); if f < -bk - maxf(0.0, o.v - c.v) * 2.2 - o.hl or f > 13.0 + o.hl + c.hl + maxf(0.0, c.v - o.v) * 1.6: continue
		if absf(d.dot(r) - dl) < c.hw + o.hw + 0.35 or absf(d.dot(r) - o.lat - dl) < 1.6 and absf(o.lat) > 0.3: return false
	var q := pp - Vector3(c.pos); return not (absf(q.dot(c.dir)) < 9.0 + c.hl and absf(q.dot(r) - dl) < 1.8)
## point de la trajectoire a d metres devant l'essieu avant
func _ahead(c, d: float) -> Vector2:
	var t: float = c.s + d; var A: PackedFloat32Array = c.arc; var n := A.size(); if t >= A[n - 1]: return c.path[n - 1] + c.db * (t - A[n - 1])
	var i: int = c.i; while i < n - 2 and A[i + 1] < t: i += 1
	return c.path[i].lerp(c.path[i + 1], (t - A[i]) / maxf(0.001, A[i + 1] - A[i]))
func _change(c, ln: int) -> void:
	var F: Vector2 = c.fp; var y: float = c.yo; var fr: float = c.s / maxf(1.0, c.stop); c.ln = ln; c.t1 = _fr; _plan(c, c.a0, c.stop - c.s < 60.0); c.s = clampf(fr * c.stop, 0.0, c.stop); c.i = 0; c.lat = 0.0; c.yo = 0.0
	var rp: Vector2 = c.rp
	for k in 2: _on_path(c); c.s = clampf(c.s + (F - c.fp).dot(c.td), 0.0, c.stop); c.i = 0
	_on_path(c); var t: Vector2 = c.td; c.lat = clampf((F - c.fp).dot(Vector2(-t.y, t.x)) - y, -5.0, 5.0); c.yo = y; c.rp = rp; _on_path(c)

# ---------------------------------------------------------------- carrefours : une trajectoire se reserve avant d'entrer
var junc := {}      # carrefour -> vehicules engages
var prio := {}      # carrefour -> [vehicule qui attend le plus, image]
func _drop(n: int, c) -> void:
	if n < 0 or not junc.has(n): return
	var L: Array = junc[n]
	for i in range(L.size() - 1, -1, -1): if is_same(L[i], c): L.remove_at(i)
	if L.is_empty(): junc.erase(n)
func _leave(c) -> void: _drop(c.hn, c); _drop(c.h2, c); c.hn = -1; c.h2 = -1; c.why = null
func _seg_d(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> float:
	if Geometry2D.segment_intersects_segment(a, b, c, d) != null: return 0.0
	return minf(minf(a.distance_to(Geometry2D.get_closest_point_to_segment(a, c, d)), b.distance_to(Geometry2D.get_closest_point_to_segment(b, c, d))), minf(c.distance_to(Geometry2D.get_closest_point_to_segment(c, a, b)), d.distance_to(Geometry2D.get_closest_point_to_segment(d, a, b))))
## les trajectoires de a et de b se genent-elles dans le carrefour ?
func _cross(a, b) -> bool:
	var A: PackedVector2Array = a.jp; var B: PackedVector2Array = b.jp; var m: float = a.hw + b.hw + (0.95 if a.big or b.big else 0.45)
	for i in A.size() - 1: for j in B.size() - 1: if _seg_d(A[i], A[i + 1], B[j], B[j + 1]) < m: return true
	return false
## le vehicule o, la ou il est, gene-t-il la trajectoire P ?
func _touch(P: PackedVector2Array, c, o) -> bool:
	var a := Vector2(o.pos.x, o.pos.z); var f := Vector2(o.dir.x, o.dir.z) * maxf(0.0, o.hl - o.hw); var m: float = c.hw + o.hw + 0.2
	for i in P.size() - 1: if _seg_d(P[i], P[i + 1], a - f, a + f) < m: return true
	return false
func _enter(c, urgent: bool, force := false) -> bool:
	if c.hn == c.node: return true
	var L: Array = [] if force else junc.get(c.node, [])
	if L.is_empty() and K.adj[c.node].size() == 2 and c.turn < 0.6: return true
	var P: PackedVector2Array = c.path.slice(maxi(0, c.jx)); var t: Vector2 = (P[-1] - P[-2]).normalized() if P.size() > 1 else c.td; P.append(P[-1] + t * minf(5.0, 1.0 + c.hl)); c.jp = P
	for o in L:
		if is_same(o, c) or o.e == -1 or (o.hn != c.node and o.h2 != c.node): continue
		if o.je == c.e and o.jr == c.rev and o.jl == c.ln and not urgent: continue      # meme file : on se suit
		if c.jw > 9.0 and o.v < 0.4 and not _touch(P, c, o): continue      # carrefour bloque depuis longtemps : on se faufile s'il y a la place
		if _cross(c, o): c.why = o; return false
	if not urgent and not force:
		var w = prio.get(c.node)      # une voiture attend depuis longtemps : les nouvelles venues la laissent passer
		if w != null and _fr - w[1] < 14 and not is_same(w[0], c) and w[0].jw > c.jw + 3.0 and w[0].node == c.node and w[0].e >= 0 and _cross(c, w[0]): c.why = w[0]; return false
		if c.jw < 10.0:      # une voiture arretee sur la trajectoire (file voisine en biais)
			for o in _near(Vector3(P[0].x, 0, P[0].y)):
				if is_same(o, c) or o.v > 1.5 or o.hn == c.node or (o.e == c.e and o.rev == c.rev) or (o.e == c.ne and o.rev == c.nrev): continue
				if _touch(P, c, o): c.why = o; return false
	if not urgent and not force and c.jw < 14.0:      # ne pas s'engager si la sortie est bouchee
		for o in _near(Vector3(P[-1].x, 0, P[-1].y)): if not is_same(o, c) and o.e == c.ne and o.rev == c.nrev and o.ln == c.nl and o.v < 2.0 and o.s - o.zf - o.hl < c.len * 0.8: c.why = o; return false
	c.why = null; c.je = c.e; c.jr = c.rev; c.jl = c.ln; _drop(c.h2, c); c.h2 = c.hn; c.hn = c.node; if not junc.has(c.node): junc[c.node] = []
	junc[c.node].append(c); return true

var barr: Array = []      # barrages (garde.gd)
var garde: Node = null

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
	if dt > 0.0: urg_t -= dt; if urg_t <= 0.0 and not pe.is_empty(): urg_t = rng.randf_range(170.0, 260.0) if _urgence(pp) else 4.0
	cells.clear()
	for c in cars:
		if c.e == -1: continue
		var k := floori(c.pos.x / 40.0) * 100000 + floori(c.pos.z / 40.0)
		if cells.has(k): cells[k].append(c)
		else: cells[k] = [c]
	var S := cars.filter(func(q): return q.sir and (q.e >= 0 or q.chase))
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
		var ty := K.etype(c.e); var nl := K.nlanes(c.e); var two := nl > 1; var tv: float = CRUISE[ty] * c.vmax * ([1.18, 1.0, 0.82][c.ln % 3] if ty == 1 else 1.0); if c.sir: tv = CRUISE[ty] * 1.55
		if not c.sir and far2 < 48000.0 and pv < 15.0 and c.dir.dot(pfw) > 0.7 and (c.pos.x - pp.x) * pfw.x + (c.pos.z - pp.z) * pfw.z > 8.0: tv *= lerpf(0.50, 1.0, pv / 15.0)      # le flot reste avec le joueur quand il roule doucement
		var want := tv; tv = minf(tv, c.lim[c.i] * (1.25 if c.sir else 1.0)); var left: float = c.stop - c.s - (c.hl - c.zf)
		if left < 60.0 and c.hn != c.node:      # pas encore engage : feu, puis priorite
			var red: bool = c.lit and City.phase(c.node, c.grp, time) != 0 and not c.sir; var need: float = 6.0 + c.v * c.v / 6.0 if ty == 0 or ty == 6 else 9.0 + c.v * c.v / 5.0
			if left > -1.2 and (red or (left < need and not _enter(c, c.sir))): tv = minf(tv, sqrt(maxf(0.0, left - 0.5) * 5.4)); if left < 3.0 and c.v < 0.5 and not red:
					c.jw += dt; if c.jw > 4.0: var w = prio.get(c.node); if w == null or _fr - w[1] > 13 or is_same(w[0], c) or c.jw > w[0].jw: prio[c.node] = [c, _fr]
			else:
				c.jw = 0.0 if left > 6.0 else c.jw; if left <= -1.2: _enter(c, false, true)      # deja sur le carrefour (rue tres courte) : les autres le voient
			if c.turn > 0.5: tv = minf(tv, 4.6 + maxf(0.0, left) * 0.4)
			elif not c.lit and ty == 0: tv = minf(tv, 6.0 + maxf(0.0, left) * 0.3)
		elif c.turn > 0.5 and left < 40.0: tv = minf(tv, (5.2 if not c.big else 4.2) + maxf(0.0, left) * 0.4)
		var fwd: Vector3 = c.dir; var td: Vector2 = c.td; if fwd.x * td.x + fwd.z * td.y < 0.985: fwd = (fwd + Vector3(td.x, 0, td.y) * 1.4).normalized()      # en virage, on regarde ou l'on va
		if (_fr + i) % 3 == 0 or dt == 0.0 or dt > dt0 and (_fr + i) % 6 < 2:
			var N := _near(c.pos); var gap := 99.0; var gv := 0.0; var hx: float = c.hw + 0.12
			for o in N:
				var dx: float = o.pos.x - c.pos.x; var dz: float = o.pos.z - c.pos.z; var f := dx * fwd.x + dz * fwd.z
				if c.wait > 12.0 and fwd.dot(o.dir) < 0.5 and o.wait > 4.0: continue      # deux files qui se bloquent : la plus ancienne se degage
				if f > 0.0 and f < 46.0 and not is_same(o, c) and absf(dx * fwd.z - dz * fwd.x) < hx + o.hw * maxf(absf(fwd.dot(o.dir)), 0.8) + o.hl * 0.8 * sqrt(maxf(0.0, 1.0 - pow(fwd.dot(o.dir), 2.0))) and (fwd.dot(o.dir) > -0.4 or f < 9.0 and absf(dx * fwd.z - dz * fwd.x) < c.hw + o.hw - 0.1):
					var g1: float = f - c.hl - lerpf(o.hw, o.hl, absf(fwd.dot(o.dir))) + 0.1 + maxf(0.0, o.v - c.v) * 0.5; if g1 < gap: gap = g1; gv = o.v * maxf(0.0, fwd.dot(o.dir))
			var pd := pp - Vector3(c.pos); var pf := pd.dot(fwd)
			if c.gho <= 0.0 and pf > 0.0 and pf < (62.0 if c.sir else 40.0) and absf(pd.cross(fwd).y) < 1.6 and absf(pd.y) < 5.0:
				var g2: float = pf - c.hl - 1.4; if g2 < gap: gap = g2; gv = pv * maxf(0.0, fwd.dot(pfw))
				if g2 < 5.0 and c.v > 3.0 and pv < 2.0 and c.hon <= 0.0 and rng.randf() < 0.05: c.hon = 6.0; klaxon.emit(c.pos)
			if c.turn > 0.2 and left < 26.0:
				var A: Vector2 = c.fp; var ds := 0.0
				for k in 3:
					var B := _ahead(c, [7.0, 14.0, 23.0][k]); var L := A.distance_to(B); if L < 0.5: continue
					var u := (B - A) / L
					for o in N:
						if is_same(o, c): continue
						var w := Vector2(o.pos.x, o.pos.z) - A; var f := w.dot(u); if f < 0.0 or f > L + o.hl or absf(w.cross(u)) > c.hw + lerpf(o.hl * 0.8, o.hw, absf(u.dot(Vector2(o.dir.x, o.dir.z)))) + 0.1 or u.dot(Vector2(o.dir.x, o.dir.z)) < 0.1: continue
						var g3: float = ds + f - (c.hl - c.zf) - o.hl; if g3 < gap: gap = g3; gv = o.v * maxf(0.0, u.dot(Vector2(o.dir.x, o.dir.z)))
					ds += L; A = B
			c.gap = gap; c.gv = gv; c.yl = 0.0
			if c.wait > 4.0 and pf > -4.0 and pf < 12.0 and pd.length_squared() < 200.0: c.yl = -1.7 if pd.dot(Vector3(-fwd.z, 0, fwd.x)) > 0.0 else 1.7; if c.wait > 6.0: c.gho = 4.0; c.wait = 0.0; c.gap = 99.0; c.stun = 0.0      # la moto bloque la voie : la voiture la contourne
			for q in S:      # un vehicule prioritaire arrive derriere : on serre a droite
				if c.sir: break
				var d: Vector3 = c.pos - q.pos; var f := d.dot(q.dir); if f > 0.0 and f < 70.0 and absf(d.cross(q.dir).y) < 3.0 and q.dir.dot(fwd) > 0.6: c.yl = 0.9 if ty == 1 else 0.35; tv = minf(tv, want * 0.6)
			if c.sir and gap < 40.0: c.yl = -1.0
			c.lt -= dt * 3.0
			if two and c.lt <= 0.0 and left > (34.0 if c.tr == 0 else 60.0) and c.hn != c.node and c.s > 6.0 and absf(c.lat) < 0.3 and c.stun <= 0.0 and c.v > 2.5:      # changement de voie : depasser, ou se rabattre
				c.lt = rng.randf_range(1.0, 2.2) if c.sir else rng.randf_range(2.5, 9.0); var ln: int = c.ln % nl; var go := -1
				if gap < 28.0 and c.v < want * 0.86: go = ln - 1 if ln > 0 and _free(c, ln - 1, N, pp) else ln + 1 if ln < nl - 1 and _free(c, ln + 1, N, pp) else -1
				elif not c.sir and ln < nl - 1 and gap > 40.0 and rng.randf() < 0.35 and _free(c, ln + 1, N, pp): go = ln + 1
				if go >= 0: _change(c, go)
		else: c.gap -= c.v * dt * 0.35
		if c.gap < 62.0: tv = minf(tv, minf(maxf(0.0, (c.gap - 1.0) * (0.9 if c.sir else 0.72)), c.gv * 0.96 + sqrt(maxf(0.0, c.gap - 1.8) * 9.0)))
		if c.yl > 0.0: tv = minf(tv, want * 0.62)
		for b in barr:      # barrage : on se rabat sur la file ouverte, on marque l'arret, on passe un par un
			if b.e != c.e or b.rev != c.rev or c.sir: continue
			var f: float = (b.pos - c.pos).dot(b.dir) - c.hl; if f < -34.0 or f > 115.0: continue
			if c.ln != b.ln and f > 6.0:
				tv = minf(tv, sqrt(maxf(0.0, f - 27.0) * 4.0)); if c.v < 0.6: c.mw += dt; if c.mw > 1.5 and (b.mg == null or _fr - b.mg[1] > 20 or is_same(b.mg[0], c)): b.mg = [c, _fr]
				if (_fr + i) % 12 < 2 and absf(c.lat) < 0.4 and absi(c.ln - b.ln) == 1 and _free(c, b.ln, _near(c.pos), pp): _change(c, b.ln)
			else:
				c.mw = 0.0; tv = minf(tv, 4.2 + maxf(0.0, f - 22.0) * 0.34)
				if b.mg != null and _fr - b.mg[1] < 24 and f > 37.0 and f < 80.0: tv = minf(tv, sqrt(maxf(0.0, f - 41.0) * 4.0))      # une voiture attend de se rabattre : on lui laisse la place
			if f > -1.0 and f < 40.0 and c.bq != b.id and c.ln == b.ln:
				tv = minf(tv, sqrt(maxf(0.0, f - 0.8) * 5.0)); if f < 1.8 and c.v < 0.5: c.bw += dt; b.tient = true
				if c.bw > 0.5 + 0.9 * c.fr and not b.ordre: c.bq = b.id; c.bw = 0.0; b.tient = false
		if c.gho > 0.0: c.gho -= dt; tv = minf(tv, 2.5); c.yl = 1.7 if c.yl >= 0.0 else -1.7      # apres une longue attente, passe a cote sans heurter
		if c.stun > 0.0: c.stun -= dt; tv = 0.0
		var v0: float = c.v; c.v = move_toward(c.v, tv, (8.0 if tv < c.v else 4.4 if c.sir else 2.9) * dt); c.dive = lerpf(c.dive, clampf((c.v - v0) / maxf(dt, 0.004) * 0.0042, -0.034, 0.016), minf(1.0, dt * 6.0))
		if c.v < 0.3 and c.gap < 2.0:
			c.wait += dt
			if c.wait > 24.0 and not c.sir and (far2 > 8000.0 or (view != Vector3.ZERO and far2 > 700.0 and (c.pos - pp).dot(view) < 0.0)): _out(c); c.wait = 0.0; continue      # bouchon sans issue, hors de vue
		else: c.wait = maxf(0.0, c.wait - dt * 0.7)
		if c.hon > 0.0:
			var h0: float = c.hon; c.hon -= dt; if h0 > 0.2 and c.hon <= 0.2 and c.stun > 0.0: klaxon.emit(c.pos)
		var l0: float = c.lat + c.yo; c.lat = move_toward(c.lat, 0.0, dt * lerpf(0.5, 1.9, clampf(absf(c.lat) * 0.7, 0.0, 1.0)) * (1.5 if c.sir else 1.0)); c.yo = move_toward(c.yo, c.yl, dt * 1.6); c.lv = lerpf(c.get("lv", 0.0), (c.lat + c.yo - l0) / maxf(dt, 0.004), minf(1.0, dt * 5.0))
		if c.kv != Vector3.ZERO or c.kick != Vector3.ZERO:      # apres un choc : glisse, puis reprend sa place
			c.kick += c.kv * dt; c.kv *= exp(-dt * 3.6); c.kick = c.kick.limit_length(3.0); if c.kv.length() < 0.05: c.kv = Vector3.ZERO; if c.stun <= 0.0: c.kick = c.kick.move_toward(Vector3.ZERO, dt * 0.8); c.ky = move_toward(c.ky, 0.0, dt * 0.1)
		c.spin = fposmod(c.spin - c.v * dt / c.r, TAU); c.s += c.v * dt
		if c.h2 >= 0 or c.hn >= 0 and c.hn != c.node:      # l'arriere est sorti du carrefour : on libere la place
			if c.s > c.len + 1.0 and c.hn != c.node: _leave(c)
			elif c.h2 >= 0 and c.s > c.len + 1.0: _drop(c.h2, c); c.h2 = -1
		if c.s >= c.arc[-1]:
			var ex: float = c.s - c.arc[-1]; c.e = c.ne; c.rev = c.nrev; c.ln = c.nl; _plan(c, c.na0); c.s = ex; c.t2 = _fr
		_on_path(c)
	dt = dt0
	_place_all(pp); pk_t += 1
	if pk_t % 7 == 0: _place_parks(pp)
	_tick_lights(); _tick_sirens(dt, pp); _tick_peds(dt, pp, pv)

## --- conducteurs : personnages reels assis, mains sur le volant, dans chaque voiture proche ---
const DRV := ["m08", "m02", "f06", "m07", "m15", "m20", "f09", "m05", "m13", "f10", "b07", "m10", "f14", "bf1"]
var RD := 46.0 if Gfx.PC else 34.0 if Gfx.HQ else 22.0
var mm_drv := []
func _setup_drivers() -> void:
	for k in DRV:
		if mm_drv.size() >= (12 if Gfx.HQ else 5): break
		if not ResourceLoader.exists("res://models/peds/d_%s_0.res" % k) or not ResourceLoader.exists("res://models/peds/%s_color.png" % k): continue
		var L := []
		for l in 2:
			var m: ArrayMesh = (load("res://models/peds/d_%s_%d.res" % [k, l]) as ArrayMesh).duplicate()
			for i in m.get_surface_count():
				var t := StandardMaterial3D.new(); t.albedo_texture = load("res://models/peds/%s_color.png" % k); t.roughness = 0.8; t.metallic_specular = 0.25; t.albedo_color = Color(0.92, 0.92, 0.92); t.cull_mode = BaseMaterial3D.CULL_DISABLED
				if l == 0: t.normal_enabled = true; t.normal_texture = load("res://models/peds/%s_normal.png" % k)
				if i == 1: t.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; t.alpha_scissor_threshold = 0.42
				m.surface_set_material(i, t)
			L.append(_mm(m, 16, false, false))
		mm_drv.append(L)
func _place_drivers(pp: Vector3) -> void:
	if mm_drv.is_empty(): return
	var n := []; for k in mm_drv: n.append([0, 0])
	for c in cars:
		if c.e == -1 or c.e == -2: continue
		var d: float = c.pos.distance_squared_to(pp); if d > RD * RD or not _seen(c.pos, pp, sqrt(d)): continue
		var I: Dictionary = Veh.INFO[_base(c.kind)]; if not I.has("seat"): continue
		var k: int = c.drv % mm_drv.size(); if c.urg or c.big: k = [0, 1, 3, 4][c.drv % 4] % mm_drv.size()
		var l := 0 if d < 330.0 and Gfx.HQ else 1; var i: int = n[k][l]; if i >= 16: continue
		n[k][l] = i + 1; mm_drv[k][l].set_instance_transform(i, Transform3D(c.tilt, c.pos) * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * I.sc), I.seat))
	for k in mm_drv.size(): for l in 2: mm_drv[k][l].visible_instance_count = n[k][l]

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
	if not h.vide and h.bb.grow(60.0).has_point(Vector2(pp.x, pp.z)) and rng.randf() < 0.35 and not p.idle:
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
