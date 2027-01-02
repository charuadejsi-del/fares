class_name Life
extends Node3D
## Circulation et passants, renouveles autour du joueur.
## nombre de vehicules : programme PC, site sur ordinateur, telephone
var N_CARS := 140 if Gfx.PC else 64 if Gfx.HQ else 24 if Gfx.LEGER else 36
var N_PEDS := 108 if Gfx.PC else 36 if Gfx.HQ else 12 if Gfx.LEGER else 22
var city: City
var K: Carte
var cars: Array = []
var peds: Array = []
var rng := RandomNumberGenerator.new()
## teintes de carrosserie (lineaires) : le blanc et les gris dominent a Alger
const PAINTS := [Color(0.70, 0.70, 0.68), Color(0.70, 0.70, 0.68), Color(0.68, 0.68, 0.67), Color(0.36, 0.37, 0.39), Color(0.36, 0.37, 0.39), Color(0.10, 0.105, 0.11), Color(0.012, 0.012, 0.014), Color(0.26, 0.012, 0.012), Color(0.018, 0.05, 0.16), Color(0.30, 0.26, 0.20)]
const FLEET_L := ["logan", "symbol", "golf4", "taxi", "sav", "logan", "symbol", "vanhool", "rv", "taxi", "golf4", "skoda", "logan", "symbol", "toyota", "taxi", "sav", "symbol", "golf4", "logan", "rv", "skoda", "symbol", "taxi"]
const FLEET := ["logan", "symbol", "pic", "taxi", "golf4", "sav", "tipo", "p3008", "expert", "vanhool", "symbol", "p106", "logan", "sport", "j5", "golf2", "taxi", "skoda", "jet84", "dyna", "golfr", "symbol", "logan", "tig", "toyota", "passat", "rv", "pic", "jetgli", "taxi", "golf4", "rs5", "renc", "p106", "logan", "may", "symbol", "tipo", "expert", "sav",
	"p208", "symb2", "clio5", "m800", "coaster", "cliors", "symbol", "fabia", "tract", "logan", "superb", "symb2", "scania", "p208", "clio5", "taxi", "m800"]
const FLEET_W := ["logan", "symbol", "pic", "taxi", "golf4", "sav", "p208", "vanhool", "symbol", "clio5", "logan", "golf2", "taxi", "skoda", "symb2", "toyota", "tipo", "expert", "rv", "logan", "taxi", "m800", "symbol", "p3008"]      # site sur ordinateur
const URGENCE := ["police", "patrol", "gend", "ambu", "bri", "pcv1", "pcv5"]
const ADD := {gend = 4, patrol = 2, bri = 2, police = 2}      # vehicules immobiles des barrages
const POLICE := ["police", "patrol", "gend", "bri"]      # hors poursuite, elles croisent le joueur mais ne le suivent jamais
const SECOURS := ["ambu", "pcv1", "ambu", "pcv5"]
const SIRENE := {police = "sirene_police", patrol = "sirene_police", gend = "sirene_police", ambu = "sirene_ambulance", bri = "sirene_bri", pcv1 = "sirene_ambulance", pcv5 = "sirene_ambulance"}
const NOMS := {police = "الشرطة", patrol = "الشرطة", gend = "الدرك الوطني", ambu = "الإسعاف", bri = "فرقة BRI", pcv1 = "الحماية المدنية", pcv5 = "الحماية المدنية"}
const PARK := ["logan", "symbol", "golf4", "sav", "symbol", "logan"]      # telephone
const PARK_W := ["p208", "symb2", "logan", "clio5", "symbol", "golf4", "pic", "logan", "sav"]      # site sur ordinateur
const PARK_PC := ["p208", "symb2", "clio5", "m800", "fabia", "cliors", "logan", "symbol", "golf4", "pic", "tipo", "p106", "logan", "sav", "golf2", "p3008", "symbol", "expert", "jet84", "skoda"]
var PCAP := 90 if Gfx.PC else 60             # voitures garees dessinees par modele
var light_mat: StandardMaterial3D
var lights: Array = []
var mm_car := {}          # modele -> [proche, moyen, loin, ombre]
var mm_glow := {}
var mm_park := {}
var PROCHE := ResourceLoader.exists("res://models/logan_1.glb")      # absents du site sur telephone
var R0 := 18.0 if Gfx.PC else 0.0        # distances des modeles : complet, moyen, allege, puis silhouette
var R1 := 62.0 if Gfx.PC else 26.0 if Gfx.HQ else 15.0 if PROCHE else 0.0
var R2 := 130.0 if Gfx.PC else 95.0 if Gfx.HQ else 62.0
var RF := 340.0 if Gfx.PC else 230.0 if Gfx.HQ else 165.0

func _lights() -> void:
	light_mat = StandardMaterial3D.new(); light_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; light_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; light_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	light_mat.albedo_texture = City.tx("glow"); light_mat.albedo_color = Color(1, 1, 1, 0); light_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for q in [[Color(1.0, 0.93, 0.8), 0.0], [Color(1.0, 0.05, 0.03), 1.0], [Color(1.0, 0.42, 0.04), 2.0]]:
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/phare.gdshader"); m.set_shader_parameter("tex", City.tx("glow")); m.set_shader_parameter("teinte", Vector3(q[0].r, q[0].g, q[0].b)); m.set_shader_parameter("genre", q[1]); lights.append(m)
	if Gfx.PC: var m := ShaderMaterial.new(); m.shader = load("res://shaders/faisceau.gdshader"); lights.append(m)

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

## ou finit la carrosserie a cet endroit : le nez et les ailes sont arrondis, la lampe est en retrait du pare-chocs
static func _bout(P: PackedVector3Array, x: float, y: float, sg: float, z: float) -> float:
	var sx := signf(x); var ax := absf(x)
	for w: Vector2 in [Vector2(0.02, 0.09), Vector2(0.08, 0.16)]:      # d'abord au droit de l'optique, sinon plus large
		var o := -INF
		for p in P: if p.x * sx > ax - w.x and p.x * sx < ax + 0.14 and absf(p.y - y) < w.y: o = maxf(o, p.z * sg)
		if o > absf(z) * 0.6: return o * sg
	return z
## halos des phares, eclairage de la chaussee, ombre de contact
func glow_mesh(kind: String, lit := true) -> ArrayMesh:
	var d: Dictionary = Veh.INFO[_base(kind)]; var L: float = d.L; var wh: float = d.hw; var g := Geo.new()
	g.quad(blob(), Vector3(-wh - 0.16, 0.03, L / 2 + 0.16), Vector3(wh + 0.16, 0.03, L / 2 + 0.16), Vector3(wh + 0.16, 0.03, -L / 2 - 0.16), Vector3(-wh - 0.16, 0.03, -L / 2 - 0.16))
	if lit:
		var P := _pts(Veh.mesh(_base(kind), 2)) if Gfx.PC else PackedVector3Array()
		for x in [-wh + 0.22, wh - 0.22]:
			var ca := Color((1.0 if x < 0.0 else 2.0) / 8.0, 0, 0); var cr := Color((3.0 if x < 0.0 else 4.0) / 8.0, 0, 0); var uv := Rect2(0, 0, 1, 1)
			var q := 0.27 if Gfx.PC else 0.38; var zf := -L / 2 - 0.04; var zr := L / 2 + 0.04; var yh := 0.68 if L < 6.5 else 0.75; var yt := 0.85 if L < 6.5 else 0.95; if Veh.LAMPE.has(kind): yh = Veh.LAMPE[kind].x; yt = Veh.LAMPE[kind].y
			ca.g = q; cr.g = q; if not P.is_empty(): zf = _bout(P, x, yh, -1.0, zf); zr = _bout(P, x, yt, 1.0, zr)
			var pa := Vector3(x, yh, zf); var pr := Vector3(x, yt, zr); if kind != "trailer": g.quad(lights[0], pa, pa, pa, pa, uv, ca)
			g.quad(lights[1], pr, pr, pr, pr, uv, cr)
			var xc: float = signf(x) * (wh - 0.10); var qc := 0.20      # clignotants aux quatre coins
			ca.g = qc; cr.g = qc; pa = Vector3(xc, yh, zf); pr = Vector3(xc, yt - 0.05, zr); if kind != "trailer": g.quad(lights[2], pa, pa, pa, pa, uv, ca)
			g.quad(lights[2], pr, pr, pr, pr, uv, cr)
		if kind == "trailer": pass
		elif Gfx.PC: g.box(lights[3], Vector3(0, -0.45, -L / 2 - 6.1), Vector3(8.0, 3.2, 12.2), Color(L / 16.0, 0, 0), 1.0, 0.0, true)      # le vrai sol est lu dans l'image
		else: g.quad(lights[0], Vector3(-1.8, 0.05, -L / 2 - 0.2), Vector3(1.8, 0.05, -L / 2 - 0.2), Vector3(1.8, 0.05, -L / 2 - 7.5), Vector3(-1.8, 0.05, -L / 2 - 7.5), Rect2(0, 0, 1, 1), Color(0, 0, 0))
	return g.mesh()

func paint(kind: String) -> Color:
	if kind == "taxi": return Color(0.72, 0.42, 0.012)
	if kind == "sav" and rng.randf() < 0.6: return PAINTS[0]
	if kind in ["tract", "trailer", "scania", "coaster", "gend"]: return PAINTS[0]
	if kind == "clio5" and rng.randf() < 0.35: return Color(0.30, 0.012, 0.010)
	if kind == "p208" and rng.randf() < 0.35: return Color(0.55, 0.33, 0.012)      # jaune Faro
	if kind == "cliors" and rng.randf() < 0.5: return Color(0.55, 0.36, 0.010)      # jaune Sirius
	return PAINTS[rng.randi() % PAINTS.size()]

static var _blob: StandardMaterial3D
static func blob() -> StandardMaterial3D:
	if _blob == null:
		_blob = StandardMaterial3D.new(); _blob.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _blob.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _blob.albedo_texture = City.tx("blob"); _blob.albedo_color = Color(1, 1, 1, 0.92)
	return _blob

func set_night(n: float) -> void:
	nuit = n
	for m in lights: m.set_shader_parameter("nuit", n)
	if taxi_mat: taxi_mat.emission_energy_multiplier = 0.2 + 2.2 * n

func _mm(mesh: Mesh, n: int, custom: bool, shadow: bool) -> MultiMesh:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = custom; mm.mesh = mesh; mm.instance_count = n
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.custom_aabb = AABB(Vector3(-6000, -20, -4000), Vector3(12500, 260, 8000)); mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; mi.layers = Reflets.COUCHE
	if not shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi); Gfx.suit(mm, mi); return mm
var _lows := {}
func _low(kind: String, m2: ArrayMesh) -> ArrayMesh:      # silhouette lointaine, environ 1200 triangles
	if not _lows.has(kind): _lows[kind] = Geo.simplify(m2, clampf(1200.0 / maxf(1.0, Geo.tris(m2)), 0.1, 1.0))
	return _lows[kind]
## ombre des voitures proches : coque fermee, tendue sur les sections de la carrosserie. La silhouette simplifiee laissait passer le soleil sous la voiture
static var _mo: StandardMaterial3D
static func _pts(m: ArrayMesh) -> PackedVector3Array:
	var o := PackedVector3Array()
	for i in m.get_surface_count(): o.append_array(m.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
	return o
func _coque(kind: String, m2: ArrayMesh) -> ArrayMesh:
	var P := _pts(m2); var d: Dictionary = Veh.INFO[_base(kind)]; var wh: float = d.hw; var z0 := 1e9; var z1 := -1e9
	for p in P: z0 = minf(z0, p.z); z1 = maxf(z1, p.z)
	z0 += 0.07; z1 -= 0.07; var N := clampi(int((z1 - z0) / 0.20), 14, 60); var pz := (z1 - z0) / N; var A := []; var vu := []; const Q := 16
	for i in N + 1:
		var r := PackedVector2Array(); r.resize(Q); r.fill(Vector2(0, -1e9)); A.append(r); var h := PackedFloat32Array(); h.resize(Q); h.fill(-1e9); vu.append(h)
	for p in P:
		if absf(p.x) > wh + 0.02 or p.y < -0.05: continue
		var f := (p.z - z0) / pz; var c := Vector2(p.x, p.y)
		for i in range(maxi(0, ceili(f - 0.8)), mini(N, floori(f + 0.8)) + 1):
			for q in Q: var e := c.dot(Vector2.from_angle(TAU * q / Q)); if e > vu[i][q]: vu[i][q] = e; A[i][q] = c
	var g := Geo.new(); if _mo == null: _mo = StandardMaterial3D.new(); _mo.cull_mode = BaseMaterial3D.CULL_DISABLED
	var R := []
	for i in N + 1:
		if vu[i][0] < -1e8: continue
		var ce := Vector2(0, (A[i][4].y + A[i][12].y) * 0.5); var r := PackedVector3Array()
		for q in Q: var c: Vector2 = A[i][q]; c -= (c - ce).limit_length(0.045); r.append(Vector3(c.x, maxf(c.y, 0.05), z0 + i * pz))
		R.append(r)
	for i in R.size() - 1:
		for q in Q: var k := (q + 1) % Q; g.quad(_mo, R[i][q], R[i][k], R[i + 1][k], R[i + 1][q])
	for r in [R[0], R[-1]]:
		for q in range(1, Q - 1): g.tri(_mo, r[0], r[q], r[q + 1])
	return g.mesh()
func _fleet(kind: String, n: int) -> Array:
	var m2 := car_mesh(kind, 2); var low := _low(kind, m2); var o := [_mm(car_mesh(kind, 0), n, true, false) if Gfx.PC else null, _mm(car_mesh(kind, 1), n, true, false) if PROCHE else null, _mm(m2, n, true, false), _mm(low, n, true, false), null]
	if Gfx.HQ: o[4] = _mm(_coque(kind, m2), n, true, true); (get_child(get_child_count() - 1) as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY      # ombre des voitures proches : silhouette, invisible a l'ecran
	return o

var chau: Chaussee
func _new_car(kind: String) -> Dictionary:
	var d: Dictionary = Veh.INFO[_base(kind)]; var big: bool = d.L > 6.5 or kind == "tract"
	var lo: float = d.L * 0.5; var nf: float = 0.5 if not Gfx.PC else 0.12 if big else clampf(rng.randf() * 0.75 + (0.30 if kind == "taxi" else 0.20 if kind in ["golfr", "rs5", "cliors", "jetgli", "sport"] else 0.0), 0.0, 1.0)      # 0 : pere tranquille, 1 : presse
	return {nerf = nf, imp = 0.0, dbl = 0.0, dby = 0.0, pousse = 0.0, masse = lo * float(d.L) * 0.5 * (270.0 if not big else 330.0), pw = rng.randf_range(0.82, 1.14) * (lerpf(0.92, 1.34, nf) if Gfx.PC else 1.0), rem = null, tire = null, v = 6.0, pt = 0.0, sep = false, muet = false, dg = 0, sa = 0.0, fre = 0.0, cl = 0, clt = 0.0, tsg = 0.0, perdu = false, bou = false, ep = -1, mot = 0, tv = 0.0, arr = 0.0, moto = false, node = -1, ne = -1, id = cars.size(), pos = Vector3(0, -500, 0), dir = Vector3.FORWARD, wait = 0.0, vmax = rng.randf_range(0.72, 0.85) if big else rng.randf_range(0.85, 1.15) if not Gfx.PC else lerpf(0.84, 1.20, nf) * rng.randf_range(0.97, 1.03), kind = kind, hl = d.L * 0.5, hw = d.hw, r = d.r, spin = 0.0, nm = 0.0, side = 0.0, col = paint(kind), big = big,
		zf = -float(d.zf), za = float(d.zr), fp = Vector2.ZERO, rp = Vector2.INF, len = d.L, hn = -1, h2 = -1, jx = 0, jw = 0.0, chase = false, e = -1, rev = false, ln = 0, path = PackedVector2Array(), arc = PackedFloat32Array(), i = 0, s = 0.0, stop = 0.0, nrev = false, why = null, bq = -1, bw = 0.0, mw = 0.0, drv = rng.randi() % 997, db = Vector2.RIGHT, tr = 0, jp = PackedVector2Array(), je = -1, jr = false, jl = 0, td = Vector2.RIGHT, gap = 99.0, gv = 0.0, tilt = Basis.IDENTITY, a0 = 0.0,
		urg = kind in URGENCE, sir = false, fix = false, lat = 0.0, yo = 0.0, yl = 0.0, lt = rng.randf() * 8.0, dive = 0.0, hz = 0.0, hv = 0.0, py = INF, vy = 0.0, dr = 0.0, dv = 0.0, rl = 0.0, rv = 0.0, av = 0.0, yp = INF, kick = Vector3.ZERO, kv = Vector3.ZERO, ky = 0.0, stun = 0.0, hon = 0.0, gho = 0.0, dep = 0.0, depy = 0.0, cdt = 0.0, cdd = 99.0, cdf = false, fr = rng.randf()}
var pas := Callable()
func _pas(f: float, t := "") -> void:
	if pas.is_valid(): await pas.call(f, t)
func setup(c: City) -> void:
	city = c; K = c.K; rng.seed = 11; _lights(); var per := {}; chau = Chaussee.new(); add_child(chau); chau.setup(c)
	for q in URGENCE:      # un vehicule de chaque service circule normalement ; il sert aussi aux poursuites
		if q.begins_with("pcv") and not Gfx.HQ: continue
		for k in (2 if q == "ambu" and Gfx.HQ else 1): cars.append(_new_car(q)); per[q] = per.get(q, 0) + 1
	for i in N_CARS - cars.size(): var kind: String = flotte[i % flotte.size()]; cars.append(_new_car(kind)); per[kind] = per.get(kind, 0) + 1
	if Gfx.PC:      # chaque tracteur tire sa semi-remorque : elle occupe la route comme un vehicule a part
		for t in cars.duplicate():
			if t.kind != "tract": continue
			var r := _new_car("trailer"); r.tire = t; r.fix = true; t.rem = r; t.len = 17.0; cars.append(r); per["trailer"] = per.get("trailer", 0) + 1
	Gfx.marque("chaussee"); for k in ADD: per[k] = per.get(k, 0) + ADD[k]
	var nk := 0
	for k in per: mm_car[k] = _fleet(k, per[k]); mm_glow[k] = _mm(glow_mesh(k), per[k], true, false); nk += 1; await _pas(0.75 * nk / per.size(), "السيارات والطاكسيات")
	var pc := {}; for k in parc: pc[k] = pc.get(k, 0) + 1
	for k in pc: mm_park[k] = _fleet(k, PCAP * pc[k]); mm_park[k].append(_mm(glow_mesh(k, false), PCAP * pc[k], false, false))
	Gfx.marque("vehicules"); _beacons(); await _pas(0.85, "ناس الحومة"); _setup_peds(); await _pas(0.95); Gfx.marque("passants"); _setup_drivers(); Gfx.marque("conducteurs")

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
		o.append([Transform3D(Basis(Vector3.UP, a[k + 3]) * Basis(Vector3.RIGHT, a[k + 4]) * Basis(Vector3.BACK, a[k + 5]), Vector3(a[k], a[k + 1], a[k + 2])), kind, Color(q.randf() * TAU, col.r, col.g, col.b) if not Gfx.PC else Color(q.randf() * TAU, minf(col.r, 0.998) + (32.0 if q.randf() < 0.7 else roundf(q.randf_range(24.0, 40.0))) + NEUTRE.x, minf(col.g, 0.998) + NEUTRE.y, minf(col.b, 0.998) + clampf(roundf(Veh.INFO[_base(kind)].L * 5.0), 0.0, 63.0))])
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
		for l in 6: if mm_park[k][l] != null: Gfx.compte(mm_park[k][l], n[k][l])
var pk_t := 0
var parc: Array = PARK_PC if Gfx.PC else PARK_W if Gfx.HQ else PARK
var flotte: Array = FLEET if Gfx.PC else FLEET_W if Gfx.HQ else FLEET_L

# ---------------------------------------------------------------- circulation
## vitesses de croisiere par type de rue (m/s)
const CRUISE_ := {0: 9.0, 1: 21.0, 2: 13.0, 3: 6.0, 4: 10.0, 5: 8.0, 6: 8.5, 7: 11.0, 8: 7.0}
const CRUISE_PC := {0: 10.8, 1: 26.5, 2: 16.4, 3: 7.0, 4: 11.0, 5: 9.2, 6: 9.0, 7: 13.0, 8: 7.5}      # PC : au plus pres des limites 140, 80 et 60
var CRUISE: Dictionary = CRUISE_PC if Gfx.PC else CRUISE_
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
var cst := Carte.VILLE == 1
var zone := Centre.borne()
const GENRE := {9: "pieton", 1: "virage", 2: "feu", 3: "priorite", 4: "vehicule devant", 5: "moto", 6: "barrage", 7: "choc", 8: "urgence", 0: "libre"}
## allure d'une rue : vitesse permise des donnees (Constantine), sinon selon le type
func _cr(e: int) -> float: return K.vit[e] / 3.6 * 0.86 if cst else CRUISE[K.etype(e)]
func _next(c) -> void:      # rue suivante et raccord
	var n := K.en[c.e * 2 + (0 if c.rev else 1)]; var L: PackedInt32Array = K.adj[n]; var best := -1; var bw := -1.0; var p0 := K.edge_pts(c.e, c.rev); var d0 := (p0[-1] - p0[-2]).normalized(); var r1 := false
	for e in L:
		if e == c.e: continue
		var rev := K.en[e * 2] != n; if K.en[e * 2] == K.en[e * 2 + 1] or (cst or Centre.en_cours()) and not K.permis(e, rev): continue
		var ty := K.etype(e); var q := K.edge_pts(e, rev); var d1 := (q[1] - q[0]).normalized(); var al := d0.dot(d1); if al < -0.75: continue
		var sd := d1.dot(Vector2(-d0.y, d0.x)); var nlc := K.nlanes(c.e); var tr := 0 if ty == 1 or (al > 0.9 and K.etype(c.e) != 1) else 1 if sd > 0.0 or al > 0.9 else -1; var bad: bool = nlc > 1 and (tr == 1 and c.ln != nlc - 1 or tr == -1 and c.ln != 0)      # on tourne depuis la bonne file
		var w: float = {0: 0.5, 1: 6.0, 2: 2.0, 3: 0.0, 4: 0.5, 5: 0.12, 6: 0.7, 7: 3.0, 8: 0.6}[ty] * (0.35 + rng.randf()) * (1.0 + maxf(0.0, al) * (2.5 if ty == K.etype(c.e) else 0.8))
		if cst: w *= pow(K.vit[e] / 45.0, 1.5)
		if K.elen[e] < 9.0 and not cst and not K.rond(e, rev): w *= 0.3
		if zone and ty == 1: w *= 0.22      # la voie rapide du front de mer finit en deviation aux deux bouts : la circulation reste surtout en ville
		if K.wide(e) < 4.4: w *= 0.2
		if bad: w *= 0.0001
		if K.rond(c.e, c.rev): w = (0.35 + rng.randf()) * (0.8 if K.rond(e, rev) else 1.5 if ty in [1, 2, 7] else 0.9)      # giratoire : on sort, on ne tourne pas en rond
		var dr := K.drapeau(e, rev); if dr & 1: w *= 0.00001      # bout de la rocade : on sort avant
		if c.big and not dr & 2: w *= 0.0003
		if not c.big:
			for b in barr: if b.e == e and b.rev == rev and b.get("nq", 9) < 5: w *= 10.0      # un barrage presque vide attire la circulation des rues voisines
		if w > bw: bw = w; best = e; r1 = rev; c.tr = tr
	if best < 0:      # impasse : demi-tour
		if (cst or Centre.en_cours()) and not K.permis(c.e, not c.rev): c.perdu = true
		best = c.e; r1 = not c.rev; c.tr = 0
	c.ne = best; c.nrev = r1
func _plan(c, a0: float, keep := false) -> void:      # trajectoire : voie de la rue + courbe jusqu'a la suivante
	c.ln = clampi(c.ln, 0, K.nlanes(c.e) - 1)
	if not keep: _next(c)
	c.a0 = a0; var n := K.en[c.e * 2 + (0 if c.rev else 1)]; var p := _lane_path(c.e, c.rev, c.ln, a0, _rad(n, c.e)); var L := 0.0; c.arc = PackedFloat32Array([0.0])
	for i in p.size() - 1: L += p[i].distance_to(p[i + 1]); c.arc.append(L)
	c.stop = L; var nn := K.nlanes(c.ne); c.nl = 0 if nn == 1 else nn - 1 if c.tr == 1 or (K.etype(c.ne) == 1 and K.etype(c.e) != 1) else 0 if c.tr == -1 else mini(c.ln, nn - 1) if K.nlanes(c.e) > 1 else rng.randi() % nn
	if K.rond(c.ne, c.nrev): c.nl = nn - 1      # giratoire : une seule file, a droite, sinon les files se coupent a chaque sortie
	var a1 := _rad(n, c.ne); var q := _lane_path(c.ne, c.nrev, c.nl, a1, 0.5); var A := p[-1]; var B := q[0]; var da := (p[-1] - p[-2]).normalized() if p.size() > 1 else Vector2.RIGHT; var db := (q[1] - q[0]).normalized() if q.size() > 1 else da
	var den := da.cross(db); var C := (A + B) * 0.5
	var croise := false
	if absf(den) > 0.15:
		var u := (B - A).cross(db) / den; var w := (B - A).cross(da) / den
		if u > 0.0 and w < 0.0: C = A + da * u; croise = true
	if not croise and da.dot(db) < 0.0: C = A + da * maxf(5.0, A.distance_to(B))
	c.turn = absf(wrapf(da.angle() - db.angle(), -PI, PI)); c.tsg = signf(da.cross(db)); var st := clampi(int(A.distance_to(B) / 1.6), 3, 14)
	for k in range(1, st + 1): var t := k / float(st); var z := A.lerp(C, t).lerp(C.lerp(B, t), t); L += p[-1].distance_to(z); p.append(z); c.arc.append(L)
	c.jx = p.size() - st - 1; c.db = db; c.path = p; c.i = 0; c.na0 = a1; c.lit = K.feux.has(n); c.node = n; c.grp = city.sig_arm.get(c.e * 2 + (0 if c.rev else 1), 0)
	# virages de la rue : vitesse limite
	c.lim = PackedFloat32Array(); var m := p.size()
	for i in m:
		var x := p[clampi(i - 1, 0, m - 1)]; var y := p[i]; var z := p[clampi(i + 2, 0, m - 1)]; var an := absf((y - x).angle_to(z - y)) if x != y and z != y else 0.0; var R := (x.distance_to(y) + y.distance_to(z)) * 0.5 / maxf(an, 0.01); c.lim.append(clampf(sqrt((2.4 if not Gfx.PC else lerpf(2.3, 4.0, c.nerf)) * R), 3.4, 26.0 if not Gfx.PC else 42.0))
	for i in range(m - 2, -1, -1): c.lim[i] = minf(c.lim[i], sqrt(c.lim[i + 1] * c.lim[i + 1] + 2.0 * (2.6 if not Gfx.PC else 3.1) * p[i].distance_to(p[i + 1])))
func _on_path(c, jump := false) -> void:
	var n: int = c.path.size(); while c.i < n - 2 and c.arc[c.i + 1] <= c.s: c.i += 1
	var i: int = c.i; var a: Vector2 = c.path[i]; var b: Vector2 = c.path[i + 1]; var L := maxf(0.001, c.arc[i + 1] - c.arc[i]); var d := (b - a) / L; var u := clampf((c.s - c.arc[i]) / L, 0.0, 1.0)
	var d2: Vector2 = (c.path[i + 2] - b).normalized() if i < n - 2 else d; var d0: Vector2 = (a - c.path[i - 1]).normalized() if i > 0 else d; var t := (d0.lerp(d, 0.5 + u) if u < 0.5 else d.lerp(d2, u - 0.5)).normalized()
	c.td = t; var F: Vector2 = a.lerp(b, u) + Vector2(-t.y, t.x) * (c.lat + c.yo); var wb: float = c.zf + c.za; c.fp = F
	if jump or c.rp == Vector2.INF or c.rp.distance_squared_to(F) > wb * wb * 4.0: c.rp = F - t * wb
	var f: Vector2 = (F - c.rp).normalized(); if f.dot(t) < 0.2: f = t
	c.rp = F - f * wb; c.sa = lerpf(c.sa, clampf(f.angle_to(t), -0.6, 0.6), 0.25); _pose(c, F, f)
func _pose_fixe(c) -> void:      # vehicule gare par un barrage : a plat sur la chaussee, dans le sens voulu
	var u := Vector2(c.dir.x, c.dir.z).normalized(); var p := Vector2(c.pos.x, c.pos.z); c.rp = p - u * c.za; c.fp = p + u * c.zf; c.ky = 0.0; c.kick = Vector3.ZERO; _pose(c, c.fp, u); c.x0 = Transform3D(c.tilt, c.pos)
## pose le vehicule sur ses deux essieux : pente et devers exacts, meme pour un bus de 12 m
func _pose(c, F: Vector2, f: Vector2) -> void:
	var wb: float = c.zf + c.za; var R: Vector2 = c.rp; var hy: float = c.pos.y; var ru := [c.e, c.ne, c.ep] if c.e >= 0 else []; var y0 := _gy(F, c.e, hy, ru) + chau.releve(F.x, F.y); var y1 := _gy(R, c.e, hy, ru) + chau.releve(R.x, R.y); var u: float = c.za / wb; var p := R.lerp(F, u); var w := Vector2(-f.y, f.x); var m := R.lerp(F, 0.5)
	var ro := clampf((_gy(m + w * 0.7, c.e, hy, ru) - _gy(m - w * 0.7, c.e, hy, ru)) / 1.4, -0.12, 0.12); var fw := Vector3(f.x, (y0 - y1) / wb, f.y).normalized().rotated(Vector3.UP, -c.ky - c.dr); c.pos = Vector3(p.x, lerpf(y1, y0, u), p.y) + c.kick
	c.tilt = Basis.looking_at(fw, Vector3.UP) * Basis(Vector3.BACK, ro + c.rl) * Basis(Vector3.RIGHT, c.dive); c.dir = Vector3(f.x, 0, f.y).rotated(Vector3.UP, -c.ky - c.dr); c.pt = (y0 - y1) / wb
func _gy(p: Vector2, e: int, y := 0.0, rues := []) -> float:
	if not K.tab.is_empty(): var d := K.tablier(p.x, y, p.y, 3.5, rues); return d[0] if not d.is_empty() else K.height(p.x, p.y)
	return city.hillroad.proj(p, false)[3] if K.etype(e) == 4 and city.hillroad.owns(p) else maxf(K.height(p.x, p.y), -1.0)

## rue du joueur, orientee dans le sens de son regard : [rue, sens inverse, abscisse]
var pe := []
func _player_edge(pp: Vector3) -> void:
	var q := K.nearest(Vector2(pp.x, pp.z), [1, 2], pp.y); if q.is_empty() or q[4] > K.half(q[0]) + 1.5: q = K.nearest(Vector2(pp.x, pp.z), [0, 1, 2, 4, 6, 7], pp.y)      # la grande voie d'abord, pas la bretelle voisine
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
	if cst:
		if not K.permis(e, rev): rev = not rev; s = K.elen[e] - s
		if not K.permis(e, rev): c.e = -1; return false
		c.perdu = false; c.pos.y = K.prof(e, K.elen[e] - s if rev else s)
	if cst or zone:      # une voie par sens : au-dela d'une voiture tous les 24 m, le carrefour suivant sature
		var nb := 0; var mx := 1.0 + K.elen[e] * K.nlanes(e) / (55.0 if zone and K.etype(e) == 1 else 24.0)
		for o in cars: if o.e == e and o.rev == rev and not is_same(o, c): nb += 1
		if nb >= mx: c.e = -1; return false
	var dr := K.drapeau(e, rev); if dr & 1 or (c.big and not dr & 2): c.e = -1; return false
	c.e = e; c.rev = rev; c.ln = ln; _calm(c); _plan(c, 4.0); c.s = clampf(s - 4.0, 0.0, c.stop * 0.96); c.v = _cr(e) * 0.75; c.t0 = _fr; c.t1 = -1; c.t2 = -1; _on_path(c, true)
	var q: Vector3 = c.pos; var d := Vector2(q.x - pp.x, q.z - pp.z).length(); var m: float = c.hl + 4.0
	var bad := d < dmin
	for b in barr: if not en_file and b.e == e and b.rev == rev and absf((b.pos - q).dot(b.dir)) < 62.0: bad = true      # jamais au milieu d'un barrage
	for o in cars:      # place libre, et vitesse accordee a celle des voisins
		if bad: break
		if is_same(o, c) or o.e == -1: continue
		var dx: float = o.pos.x - q.x; var dz: float = o.pos.z - q.z; var r2 := dx * dx + dz * dz; var mm: float = m + o.hl
		if en_file: mm = c.hl + o.hl + 1.2 if c.dir.dot(o.dir) > 0.5 else 3.4      # dans la file, pare-chocs contre pare-chocs
		if absf(o.pos.y - q.y) > 2.6 + 0.1 * sqrt(r2): continue      # autre etage
		if r2 < mm * mm: bad = true; break
		if r2 > 3600.0 or c.dir.dot(o.dir) < 0.5 or absf(dx * c.dir.z - dz * c.dir.x) > 2.2: continue
		var f: float = dx * c.dir.x + dz * c.dir.z; var g: float = absf(f) - c.hl - o.hl - 2.0
		if f > 0.0: c.v = minf(c.v, o.v + sqrt(maxf(0.0, g) * 5.0))
		elif o.v > c.v and g < (o.v * o.v - c.v * c.v) / 7.0 + 4.0: bad = true
	if not bad and c.rem != null:      # la semi-remorque doit tenir derriere
		var z: Vector3 = q - c.dir * 7.5; for o in cars: if o.e != -1 and not is_same(o, c) and not is_same(o, c.rem) and Vector2(o.pos.x - z.x, o.pos.z - z.z).length() < 8.0 + o.hl: bad = true; break
	if bad: _out(c); return false
	c.v = minf(c.v, c.lim[c.i]); if c.stop - c.s < 40.0: c.v = minf(c.v, sqrt(maxf(0.0, c.stop - c.s - 2.0) * 5.0))
	return true
## degage les abords (la moto vient d'etre reposee sur la route)
func clear_near(p: Vector3, r: float) -> void:
	for c in cars: if c.e >= 0 and c.pos.distance_to(p) < r + c.hl: _out(c)
func _out(c) -> void: _leave(c); c.e = -1; c.pos = Vector3(0, -500, 0)
## un vehicule de poursuite reprend la circulation normale
func rejoin(c) -> void:
	c.fix = false; c.chase = false; c.sir = false; var p := Vector2(c.pos.x, c.pos.z); var A := K.nearest(p, [], c.pos.y); if A.is_empty() or A[4] > 9.0: _out(c); return
	var e: int = A[0]; var rev: bool = Vector2(A[6].x, A[6].y).dot(Vector2(c.dir.x, c.dir.z)) < 0.0; var P := K.edge_pts(e); var s := 0.0; for i in A[1]: s += P[i].distance_to(P[i + 1])
	s += P[A[1]].distance_to(A[3]); if rev: s = K.elen[e] - s
	if K.drapeau(e, rev) & 1: _out(c); return
	var v: float = c.v; var rp: Vector2 = c.rp; var fp: Vector2 = c.fp; c.e = e; c.rev = rev; c.ln = 0; _calm(c); _plan(c, 4.0); c.s = clampf(s - 4.0 + c.zf, 0.0, c.stop * 0.98); c.v = v; _on_path(c, true); var t: Vector2 = c.td; c.lat = clampf((fp - c.fp).dot(Vector2(-t.y, t.x)), -5.0, 5.0); c.rp = rp; _on_path(c)
func _calm(c) -> void: c.sir = false; c.cdt = 0.0; c.lat = 0.0; c.yo = 0.0; c.yl = 0.0; c.kick = Vector3.ZERO; c.kv = Vector3.ZERO; c.ky = 0.0; c.stun = 0.0; c.wait = 0.0; c.gho = 0.0; c.dep = 0.0; c.dbl = 0.0; c.imp = 0.0; c.pousse = 0.0; c.gap = 99.0; c.hz = 0.0; c.hv = 0.0; c.py = INF; c.dr = 0.0; c.dive = 0.0; c.dv = 0.0; c.rl = 0.0; c.rv = 0.0; c.av = 0.0; c.yp = INF; c.lv = 0.0; c.rp = Vector2.INF; c.jw = 0.0; c.bq = -1; c.bw = 0.0; _leave(c)
func _spawn(c, pp: Vector3, r0: float, r1: float) -> bool:
	c.dg = 0      # autre voiture : carrosserie saine
	for t in 8:
		# la rue du joueur d'abord : devant (hors de vue) ou derriere, dans les deux sens
		if not pe.is_empty() and rng.randf() < {0: 0.30, 1: 0.88, 2: 0.70, 4: 0.6, 6: 0.3, 7: 0.7}.get(K.etype(pe[0]), 0.3):
			var pol: bool = c.kind in POLICE; var ah := rng.randf() < 0.72 or pol; var d := lerpf(maxf(r0, 175.0) if r0 > 60.0 else r0, r1 * 1.12, rng.randf()) if ah else -lerpf(maxf(r0 * 0.6, 24.0), r1 * 0.75, rng.randf()); var q := _along(d); if q.is_empty(): continue
			var op := rng.randf() < 0.48 or pol; if K.elen[q[0]] < 20.0: continue
			if _set_on(c, q[0], q[1] != op, K.elen[q[0]] - q[2] if op else q[2], rng.randi() % 3, pp, 16.0): return true
			continue
		var a := rng.randf() * TAU; var R := lerpf(r0, r1, sqrt(rng.randf())); var p := Vector2(pp.x + cos(a) * R, pp.z + sin(a) * R); var L: PackedInt32Array = K.grid.get(floori(p.x / 64.0) * 100000 + floori(p.y / 64.0), PackedInt32Array()); if L.is_empty(): continue
		var e := -1; var bw := -1.0
		for x in L:
			var w: float = {0: 0.8, 1: 5.0, 2: 3.5, 3: 0.0, 4: 1.2, 5: 0.15, 6: 0.3, 7: 1.5, 8: 0.0}[K.etype(x)] * rng.randf()
			if cst: w *= pow(K.vit[x] / 45.0, 1.5)
			if zone and (K.etype(x) == 1 or Centre.libre[x] == 0): w *= 0.3 if Centre.libre[x] == 1 else 0.0
			if w > bw: bw = w; e = x
		if e < 0 or bw <= 0.0 or K.elen[e] < 24.0: continue
		if not _set_on(c, e, rng.randf() < 0.5, rng.randf() * K.elen[e] * 0.85, rng.randi() % 3, pp, r0 * 0.7): continue
		var dd := Vector2(c.pos.x - pp.x, c.pos.z - pp.z).length()
		if r0 > 60.0 and dd < 170.0 and view != Vector3.ZERO and (c.pos - pp).dot(view) > 0.55 * dd: _out(c); continue      # jamais sous les yeux du joueur
		return true
	_out(c); return false
## etat neuf et reproductible : memes tirages, memes caracteres de conducteurs, plus aucune reservation (scenes de mise au point)
func graine(n: int) -> void:
	_fr = 0; junc.clear(); prio.clear(); ronds.clear(); journal.clear(); horns.map(func(h): h[2] = 0.0); urg_i = 0; say_t = 0.0; rng.seed = n
	for b in barr: b.tient = false; b.mg = null
	for i in cars.size():
		var c = cars[i]; if c.fix: continue
		var o := _new_car(c.kind); o.id = i; for k in o: if not k in ["kind", "col", "rem", "tire", "fix"] and not (k == "len" and c.rem != null): c[k] = o[k]
	for p in peds: p.esq = Vector2.ZERO; p.ec = 0.0
	rng.seed = n + 1
## repeuple tout de suite autour d'un point (depart, teleportation)
func populate(pp: Vector3) -> void:
	_player_edge(pp)
	for c in cars: if not c.fix: _out(c)
	var k := 0
	for c in cars:      # un tiers tout pres du joueur : la rue est vivante des la premiere seconde
		if c.fix: continue
		k += 1; if k > cars.size() * affluence and not c.kind in POLICE: continue
		if k % 3 != 0 or not _spawn(c, pp, 13.0, 110.0): _spawn(c, pp, 20.0, RF * 0.9)
	for j in int(peds.size() * passants): _spawn_ped(peds[j], pp, 6.0, 120.0)
	urg_t = rng.randf_range(80.0, 150.0); _place_all(pp); _place_parks(pp); _tick_peds(0.0, pp, 0.0)

## donnees d'instance : angle des roues et degats, peinture et braquage, longueur
## sur ordinateur, y et z portent aussi la plongee, le roulis et le debattement de la caisse (veh.gdshaderinc : les roues, elles, restent au sol)
const NEUTRE := Vector2(128.0 * 64.0, 128.0 + 64.0 * 256.0)
func _cus(c) -> Color:
	var q := _cu(c); return Color(q.r, q.g - NEUTRE.x + 64.0 * clampf(roundf(128.0 + c.dive / 0.10 * 127.0), 0.0, 255.0), q.b - NEUTRE.y + clampf(roundf(128.0 + c.rl / 0.12 * 127.0), 0.0, 255.0) + 256.0 * clampf(roundf(64.0 + c.hz / 0.08 * 63.0), 0.0, 127.0), q.a)
func xr(c) -> Transform3D: return Transform3D(c.tilt * (Basis(Vector3.BACK, c.rl) * Basis(Vector3.RIGHT, c.dive)).inverse(), c.pos)      # repere des roues
func _cu(c) -> Color: return Color(c.spin, c.col.r, c.col.g, c.col.b) if not Gfx.PC else Color(c.spin + TAU * c.dg, minf(c.col.r, 0.998) + clampf(roundf(32.0 + c.sa / 0.62 * 32.0), 0.0, 63.0) + NEUTRE.x, minf(c.col.g, 0.998) + NEUTRE.y, minf(c.col.b, 0.998) + clampf(roundf(c.hl * 10.0), 0.0, 63.0))
## semi-remorque : le pivot suit la sellette du tracteur, les essieux suivent le pivot
func _attele(r) -> void:
	var c = r.tire; if c.e < 0 or c.pos.y < -400.0: r.e = -1; r.pos = Vector3(0, -500, 0); r.rp = Vector2.INF; return
	var d := Vector2(c.dir.x, c.dir.z).normalized(); var F := Vector2(c.pos.x, c.pos.z) - d * Veh.PIVOT; var wb: float = r.zf + r.za
	if r.rp == Vector2.INF or r.rp.distance_squared_to(F) > wb * wb * 1.6 or c.v == 0.0 and r.rp.distance_to(F) < wb * 0.5: r.rp = F - d * wb; r.pos.y = c.pos.y
	var t: Vector2 = (F - Vector2(r.rp)).normalized(); r.rp = F - t * wb; r.v = c.v; r.fre = c.fre; r.cl = c.cl; r.spin = fposmod(r.spin - c.v * get_process_delta_time() / r.r, TAU); r.ep = c.ep; r.ne = c.ne; r.e = c.e; r.ln = c.ln; r.rev = c.rev; _pose(r, F, t); r.e = -9
## aucune main ne tient le volant immobile : il flotte doucement dans sa file
func _derive(c) -> float: return 0.0 if c.v < 3.0 or c.sir else (0.13 * sin(hor * 0.41 + c.drv) + 0.07 * sin(hor * 0.97 + c.drv * 1.7)) * (0.35 if c.big or K.wide(c.e) < 5.0 else 1.0)
func _place_all(pp: Vector3) -> void:
	for c in cars: if c.tire != null: _attele(c)
	var n := {}; var nb := 0; var ft := hor; near_lit = []
	for c in cars:
		if c.e == -1: continue
		var d: float = Vector3(c.pos).distance_to(pp)
		if (c.sir or c.fix) and Veh.BEACON.has(c.kind):
			if d < 420.0:
				if d < 70.0: near_lit.append([d, c])
				var B: Vector3 = Veh.BEACON[c.kind]; var hot := 1.35 if Gfx.PC else 1.0
				for sd in 2:
					if not flash(hor, c.fr, sd) or nb >= mm_beac.instance_count: continue
					mm_beac.set_instance_transform(nb, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * (1.0 + d * 0.006)), c.pos + c.tilt * Vector3(B.x * (1.0 if sd else -1.0), B.y + 0.03, B.z))); mm_beac.set_instance_color(nb, Color(0.12, 0.35, 1.0) * hot if c.kind != "ambu" or sd else Color(1.0, 0.10, 0.06) * hot); nb += 1
		if not _seen(c.pos, pp, d): continue
		var x := Transform3D(c.tilt, c.pos + Vector3.UP * c.hz); var xw := xr(c) if Gfx.PC else x; var l := _lod(d); var key: String = c.kind; if not n.has(key): n[key] = [0, 0, 0, 0, 0, 0]
		var w: Array = n[key]; var m: Array = mm_car[key]; var cu := _cus(c) if Gfx.PC else _cu(c)
		if not c.sep: m[l].set_instance_transform(w[l], xw); m[l].set_instance_custom_data(w[l], cu); w[l] += 1
		if l < 2 and Gfx.HQ: m[4].set_instance_transform(w[4], xw); m[4].set_instance_custom_data(w[4], cu); w[4] += 1
		if d < 210.0 or l == 3: mm_glow[key].set_instance_transform(w[5], x); mm_glow[key].set_instance_custom_data(w[5], Color(c.dg if Gfx.PC else 0, 1.0 if c.fre > 0.0 else 0.0, c.cl if fposmod(ft * 1.45 + c.fr, 1.0) < 0.55 else 0, 0.0)); w[5] += 1
	for k in mm_car:
		for l in 5: if mm_car[k][l] != null: Gfx.compte(mm_car[k][l], n[k][l] if n.has(k) else 0)
		Gfx.compte(mm_glow[k], n[k][5] if n.has(k) else 0)
	Gfx.compte(mm_beac, nb); _place_drivers(pp)

# ---------------------------------------------------------------- urgences
var mm_beac: MultiMesh; var near_lit := []; var omni: Array = []; var horns: Array = []; var urg_t := 7.0; var urg_i := 0; var say_t := 0.0; var alerte := ""
func _beacons() -> void:
	var q := QuadMesh.new(); q.size = Vector2(1.5, 1.5); var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.albedo_texture = City.tx("glow"); m.vertex_color_use_as_albedo = true; m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; m.billboard_keep_scale = true; q.material = m
	mm_beac = MultiMesh.new(); mm_beac.transform_format = MultiMesh.TRANSFORM_3D; mm_beac.use_colors = true; mm_beac.mesh = q; mm_beac.instance_count = 48
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm_beac; mi.custom_aabb = AABB(Vector3(-6000, -20, -4000), Vector3(12500, 260, 8000)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; add_child(mi); Gfx.suit(mm_beac, mi)
	for i in (3 if Gfx.PC else 0): var l := OmniLight3D.new(); l.omni_range = 19.0; l.omni_attenuation = 1.2; l.light_color = Color(0.15, 0.38, 1.0); l.shadow_enabled = false; l.visible = false; add_child(l); omni.append(l)
	for i in (4 if Gfx.PC else 0): var l := SpotLight3D.new(); l.spot_range = 24.0; l.spot_angle = 34.0; l.spot_angle_attenuation = 0.8; l.spot_attenuation = 1.1; l.light_color = Color(1.0, 0.92, 0.78); l.light_specular = 0.25; l.shadow_enabled = false; l.visible = false; add_child(l); spots.append(l)
	if DisplayServer.get_name() == "headless": return
	for i in 2: var a := AudioStreamPlayer3D.new(); a.unit_size = 14.0; a.max_distance = 260.0; a.max_db = 0.0; a.volume_db = -4.0; add_child(a); horns.append([a, null, 0.0])
var spots: Array = []
## vrais projecteurs sur les quelques voitures dont les phares eclairent les abords du joueur (une patrouille arretee derriere lui, une voiture en face)
func _projecteurs() -> void:
	if spots.is_empty(): return
	if nuit < 0.1:
		for l in spots: l.visible = false
		return
	var S := []; var b: Vector3 = garde.bike.position if garde != null else Vector3.ZERO
	for c in _near(b):
		if c.e == -1 or c.dg & 15 == 15: continue
		var d: float = (c.pos + c.dir * (c.hl + 5.0)).distance_to(b); if d < 26.0: S.append([d, c])
	S.sort_custom(func(x, y): return x[0] < y[0]); var cut: float = S[spots.size()][0] if S.size() > spots.size() else 26.0
	for i in spots.size():
		var l: SpotLight3D = spots[i]; l.visible = i < S.size(); if not l.visible: continue
		var c = S[i][1]; l.global_transform = Transform3D(Basis.looking_at((c.dir + Vector3.DOWN * 0.10).normalized(), Vector3.UP), c.pos + Vector3.UP * 0.72 + c.dir * (c.hl + 0.05)); l.light_energy = 9.0 * nuit * clampf((cut - S[i][0]) / 5.0, 0.0, 1.0)
func _tick_lights() -> void:
	_projecteurs()
	near_lit.sort_custom(func(a, b): return a[0] < b[0])
	for i in omni.size():
		var l: OmniLight3D = omni[i]; if i >= near_lit.size(): l.visible = false; continue
		var c = near_lit[i][1]; var on := flash(hor, c.fr, 0) or flash(hor, c.fr, 1); l.visible = on
		if on: l.position = c.pos + Vector3.UP * (Veh.BEACON[c.kind].y + 0.5); l.light_energy = 2.0 + 3.4 * nuit; l.light_color = Color(1.0, 0.12, 0.08) if c.kind == "ambu" and flash(hor, c.fr, 0) else Color(0.15, 0.38, 1.0)
var nuit := 0.0
static var _loops := {}
static func loop_wav(n: String) -> AudioStreamWAV:
	if not _loops.has(n): var s: AudioStreamWAV = load("res://sounds/" + n + ".wav").duplicate(); s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_begin = 0; s.loop_end = int(s.get_length() * s.mix_rate) - 1; _loops[n] = s
	return _loops[n]
func _tick_sirens(dt: float, pp: Vector3) -> void:
	if horns.is_empty(): return
	var L := cars.filter(func(c): return c.sir and not c.muet and (c.e >= 0 or c.chase) and c.pos.distance_squared_to(pp) < 62000.0); L.sort_custom(func(a, b): return a.pos.distance_squared_to(pp) < b.pos.distance_squared_to(pp))
	for i in horns.size():
		var h: Array = horns[i]; var a: AudioStreamPlayer3D = h[0]; if i >= L.size(): if a.playing: a.stop(); h[1] = null
		if i >= L.size(): continue
		var c = L[i]; var d: float = c.pos.distance_to(pp); if not is_same(h[1], c): a.stream = loop_wav(SIRENE[c.kind]); a.position = c.pos; a.play(); h[2] = d
		h[1] = c; a.position = c.pos + Vector3.UP * 2.0; var vr: float = (h[2] - d) / maxf(dt, 0.004); h[2] = d; a.pitch_scale = lerpf(a.pitch_scale, clampf(1.0 + vr / 340.0, 0.86, 1.14), 0.12)      # effet Doppler
## une sirene approche : par derriere sur la meme chaussee, ou en face dans une rue etroite
func _cede(c, S: Array, fwd: Vector3, two: bool, N: Array, pp: Vector3) -> void:
	for q in S:
		var d: Vector3 = c.pos - q.pos; if absf(d.y) > 3.5: continue
		var f := d.dot(q.dir); var s := absf(d.cross(q.dir).y); var m: float = q.dir.dot(fwd)
		if m > 0.5 and f > -(c.hl + q.hl + 1.0) and f < 30.0 + q.v * 3.4 and s < (9.5 if two else 5.0): c.cdf = false
		elif m < -0.6 and not two and f > -(c.hl + q.hl) and f < 20.0 + q.v * 2.6 and s < 6.0: c.cdf = true
		else: continue
		c.cdt = 1.1 + 1.2 * c.fr; c.cdd = maxf(0.0, f); break
	if c.cdt <= 0.0: return
	if two:      # plusieurs files : on libere celle de gauche
		if c.ln < K.nlanes(c.e) - 1 and absf(c.lat) < 0.3 and c.v > 2.0 and c.hn != c.node and c.stop - c.s > 25.0 and _free(c, c.ln + 1, N, pp): _change(c, c.ln + 1)
		c.yl = 0.35; return
	c.yl = clampf(K.wide(c.e) * 0.5 - K.lane(c.e, c.rev, c.ln) - c.hw - 0.12, 0.15, 1.5)
## un vehicule est arrete devant (le joueur gare, une patrouille en controle, un agent a pied) : on deboite de la largeur qu'il faut, seulement si personne n'arrive en face ni par derriere, puis on se rabat
## le joueur roule au pas devant lui : s'il n'y a personne en face, il le double franchement ; et s'il se fait klaxonner par lui, il se pousse
func _double(c, fwd: Vector3, N: Array, pd: Vector3, pf: float, pv: float, want: float, left: float, two: bool, ty: int, dt: float) -> void:
	var r := Vector3(-fwd.z, 0, fwd.x); var la := K.lane(c.e, c.rev, c.ln); var haut := absf(pd.y - pf * c.pt) < 3.0
	if klax_t > 1.5 and haut and pf < 0.0 and pf > -24.0 and absf(pd.dot(r)) < 2.4 and fwd.dot(pfw) > 0.6: c.pousse = 3.5
	if c.pousse > 0.0 and c.dbl <= 0.0:
		if two and ty != 1 and c.ln < K.nlanes(c.e) - 1 and absf(c.lat) < 0.3 and _free(c, c.ln + 1, N, pfp): _change(c, c.ln + 1); c.pousse = 0.0
		else: c.yl = maxf(c.yl, clampf(K.wide(c.e) * 0.5 - la - c.hw - 0.12, 0.0, 0.75))
	if two or scene or a_terre or au_barrage or c.cdt > 0.0 or c.dep > 0.0 or c.big or K.rond(c.e, c.rev): c.dbl = 0.0; c.imp = 0.0; return
	var lent: bool = haut and pv > 0.8 and pf > 0.0 and pf < 20.0 and c.moto and pv < want * 0.66 and fwd.dot(pfw) > 0.75
	if c.dbl <= 0.0:
		c.imp = c.imp + dt if lent else maxf(0.0, c.imp - dt * 0.3)
		if not lent or c.imp < lerpf(4.5, 1.2, c.nerf) or left < 30.0 or c.turn > 0.5 and left < 44.0: return
		var y: float = pd.dot(r) + c.yo + c.lat - 0.42 - gab.x - c.hw - 0.85; if y < -(la + K.wide(c.e) * 0.5 - c.hw - 0.12) or y > -0.4: return
		c.dby = y
		for o in N: if not is_same(o, c) and _en_face(c, o, fwd, r, 14.0): return
		c.dbl = 7.0; c.imp = 0.0; c.clt = -1.6; if c.nerf > 0.45 and c.hon <= 0.0: klaxon.emit(c.pos)
	else:
		if pf < -(c.hl + 3.2): c.dbl = 0.0; c.clt = 1.2; return
		if pf > 1.0: for o in N: if not is_same(o, c) and _en_face(c, o, fwd, r, 4.0): c.dbl = 0.0; return      # quelqu'un arrive : il se rabat derriere
		c.yl = c.dby
func _en_face(c, o, fwd: Vector3, r: Vector3, m: float) -> bool:
	var d: Vector3 = o.pos - c.pos; var f := d.dot(fwd); var x: float = d.dot(r) + c.yo; if absf(d.y) > 3.0 or absf(x - c.dby) > c.hw + o.hw + 0.4: return false
	return o.dir.dot(fwd) < 0.3 and f > -3.0 and f < m + (o.v + 9.0) * 2.3 or o.dir.dot(fwd) >= 0.3 and f > -14.0 - maxf(0.0, o.v - c.v) * 2.5 and f < 22.0 and absf(x - c.dby) < c.hw + o.hw + 0.2
func _deboite(c, fwd: Vector3, N: Array, pd: Vector3, pf: float, pv: float) -> void:
	var r := Vector3(-fwd.z, 0, fwd.x); var O := []; var dy: float = c.yo + c.lat      # obstacles : ecart a la ligne de la file, avance, demi-largeur, demi-longueur
	if pv < 0.6 and absf(pd.y - pf * c.pt) < 3.0: O.append([pd.dot(r) + dy, pf, 0.42 + gab.x, 1.0 + gab.y])
	for o in N: if o.chase and o.v < 0.4 and absf(o.pos.y - c.pos.y) < 3.0: var d: Vector3 = o.pos - c.pos; O.append([d.dot(r) + dy, d.dot(fwd), o.hw, o.hl])
	for z: Vector3 in gens: var d: Vector3 = z - c.pos; if absf(d.y) < 3.0: O.append([d.dot(r) + dy, d.dot(fwd), 0.35, 0.35])
	var y := 0.0; var actif := false
	for o in O:
		if o[1] < -(c.hl + o[3] + 0.8) or o[1] > 30.0 or o[0] < -4.2: continue      # depasse, trop loin, ou de l'autre cote de la rue
		if absf(o[0]) < c.hw + o[2] + 0.35 or c.dep > 0.0 and o[0] < c.hw + o[2] + 0.35: actif = true; y = minf(y, float(o[0]) - float(o[2]) - c.hw - 0.45)
	if not actif: c.dep = 0.0; return
	if c.dep > 0.0: c.dep = maxf(c.dep, 1.5); c.depy = minf(c.depy, y); c.yl = c.depy; return
	var la := K.lane(c.e, c.rev, c.ln); if y < -(la + K.wide(c.e) * 0.5 - c.hw - 0.15): return      # pas la largeur : il attend
	for o in N:
		if is_same(o, c) or o.chase: continue
		var d: Vector3 = o.pos - c.pos; var f := d.dot(fwd); var x := d.dot(r) + dy; var m: float = o.dir.dot(fwd); if absf(d.y) > 3.0 or absf(x - y) > c.hw + o.hw + 0.35: continue
		if m < -0.3 and f > -6.0 and f < 34.0 + o.v * 3.0 or m > 0.3 and f > -14.0 - maxf(0.0, o.v - 2.0) * 2.0 and f < 14.0: return      # quelqu'un arrive
	c.dep = 6.0; c.depy = y; c.yl = y; c.wait = 0.0
## il y a toujours du monde a un barrage : une petite file devant la ligne, renouvelee par l'arriere, jamais sous les yeux du joueur
var en_file := false; var au_barrage := false; var file_t := 0.0
func _files(dt: float, pp: Vector3) -> void:
	file_t -= dt; if file_t > 0.0 or barr.is_empty(): return
	file_t = 0.7; var quota := int(cars.size() * affluence)
	for b in barr:
		var D: float = pp.distance_to(b.pos); b.dj = D if D < 340.0 else 0.0
		if D > 340.0 or D < 12.0: continue
		if not b.has("s_"):
			var p := Vector2(b.pos.x, b.pos.z); var A := K.nearest(p, [], b.pos.y); if A.is_empty() or A[0] != b.e: b.s_ = -1.0
			else:
				var P := K.edge_pts(b.e); var s := 0.0; for i in A[1]: s += P[i].distance_to(P[i + 1])
				s += P[A[1]].distance_to(A[3]); b.s_ = K.elen[b.e] - s if b.rev else s
		if b.s_ < 24.0: continue
		var n := 0; var der := 0.0
		for c in cars:
			if c.e != b.e or c.rev != b.rev or c.fix: continue
			var f: float = (b.pos - c.pos).dot(b.dir); if f > -4.0 and f < 110.0: n += 1; if f < 70.0: der = maxf(der, f + c.hl)
		b.nq = n      # peu de monde : l'agent prend son temps ; longue file : il fait passer vite
		if n >= clampi(roundi(2.0 + 4.0 * affluence), 2, 6): continue
		var loin := D > 150.0; var c = null; var bd := 62500.0      # une voiture en reserve, ou la plus eloignee, hors de vue
		for i in mini(quota, cars.size()):
			var o = cars[i]; if o.fix or o.sir or o.chase or o.big or o.urg or o.tire != null or o.rem != null: continue
			if o.e == -1: c = o; break
			var d2: float = o.pos.distance_squared_to(pp); if d2 > bd and (view == Vector3.ZERO or (o.pos - pp).dot(view) < 0.0 or d2 > 90000.0): bd = d2; c = o
		if c == null: return
		var s0: float = b.s_ - (der + c.hl + 2.4 if loin else 78.0 + 30.0 * rng.randf()); if s0 < 6.0: continue
		if c.e >= 0: _out(c)
		en_file = loin; var ok := _set_on(c, b.e, b.rev, s0, b.ln, pp, 46.0); en_file = false
		if ok:
			var d := c.pos.distance_to(pp) as float; if d < 120.0 and (view == Vector3.ZERO or (c.pos - pp).dot(view) > 0.0): _out(c)      # il le verrait apparaitre
			elif loin: c.v = 0.0
		return
## ambulance, pompiers : au milieu de la chaussee entre les files qui se sont ecartees, un peu plus a gauche si une voiture n'a pas pu bouger
func _force_passage(c, two: bool, gap: float) -> void:
	if two: c.yl = -0.5 if gap < 40.0 else 0.0; return
	var la := K.lane(c.e, c.rev, c.ln); var lim: float = la + maxf(0.0, K.wide(c.e) * 0.5 - c.hw - 0.1); var bloque := false; var file := false; var r := Vector3(-c.dir.z, 0, c.dir.x)
	for o in _near(c.pos):
		if is_same(o, c) or o.chase: continue
		var d: Vector3 = o.pos - c.pos; var f := d.dot(c.dir); if f < -3.0 or f > 42.0 or absf(d.dot(r)) > 4.5 or absf(d.y) > 3.0: continue
		file = true; if f < 16.0 and f > 0.0 and absf(d.dot(r)) < c.hw + o.hw + 0.25 and o.v < 1.5 and o.dir.dot(c.dir) > 0.5: bloque = true
	c.yl = -minf(lim, la + (1.15 if bloque and c.v < 5.0 else -0.05)) if file else 0.0
	if file: c.cdt = -0.5
## fait passer un service d'urgence pres du joueur, a tour de role
func _urgence(pp: Vector3) -> bool:
	var kd: String = SECOURS[urg_i % SECOURS.size()];      # secours seulement : la police ne sort que pour une raison (garde.gd)
	urg_i += 1; var front := urg_i % 3 == 0; var k := 0
	for c in cars:
		if c.kind != kd or c.fix or (c.e >= 0 and c.pos.distance_to(pp) < 200.0): continue
		var ty := 0; var ok := false; var q0 := 0
		for t in 10:      # cherche une place libre sur la rue du joueur
			var dd := 16.0 * k + 9.0 * t; var q := _along((RF * 0.8 + dd) if front else -(120.0 + dd)); if q.is_empty() or K.elen[q[0]] < 14.0: continue
			q0 = q[0]; ty = K.etype(q[0]); if _set_on(c, q[0], q[1] != front, K.elen[q[0]] - q[2] if front else q[2], t % 3 if ty == 1 else 0, pp, 80.0): ok = true; break
		if not ok: continue
		c.sir = true; c.v = _cr(q0) * 1.3; k += 1; if k == 1 and not front: alerte = "أفسح الطريق: " + NOMS[kd]
		if kd != "bri" or k == 2: break
	return k > 0
## voie voisine libre pour c ?
func _free(c, ln: int, near: Array, pp: Vector3, serre := false) -> bool:      # serre : rabattement au pas devant un barrage, la voiture de l'autre file s'est arretee
	var dl := K.lane(c.e, c.rev, ln) - K.lane(c.e, c.rev, c.ln); var r := Vector3(-c.dir.z, 0, c.dir.x); var bk: float = (1.9 if serre else 9.0) + c.hl; var av := 2.2 if serre else 13.0
	for o in near:
		if is_same(o, c): continue
		var d: Vector3 = o.pos - c.pos; var f := d.dot(c.dir); if f < -bk - maxf(0.0, o.v - c.v) * 2.2 - o.hl or f > av + o.hl + c.hl + maxf(0.0, c.v - o.v) * 1.6: continue
		if cst and absf(d.y - f * c.pt) > 2.6 + 0.06 * absf(f): continue
		if absf(d.dot(r) - dl) < c.hw + o.hw + 0.35 or absf(d.dot(r) - o.lat - dl) < 1.6 and absf(o.lat) > 0.3: return false
	var q := pp - Vector3(c.pos); return not (absf(q.dot(c.dir)) < 9.0 + c.hl and absf(q.dot(r) - dl) < 1.8)
## point de la trajectoire a d metres devant l'essieu avant
func _ahead(c, d: float) -> Vector2:
	var t: float = c.s + d; var A: PackedFloat32Array = c.arc; var n := A.size(); if t >= A[n - 1]: return c.path[n - 1] + c.db * (t - A[n - 1])
	var i: int = c.i; while i < n - 2 and A[i + 1] < t: i += 1
	return c.path[i].lerp(c.path[i + 1], (t - A[i]) / maxf(0.001, A[i + 1] - A[i]))
func _change(c, ln: int) -> void:
	c.clt = 2.6 if ln > c.ln else -2.6      # clignotant pendant toute la manoeuvre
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
## une voiture deja engagee, reservee sur un carrefour voisin ou sur aucun (rues tres courtes entre deux carrefours), va-t-elle couper P ?
func _voisin(P: PackedVector2Array, c):
	for o in _near(c.pos):
		if o.e < 0 or is_same(o, c) or o.hn == c.node or absf(o.pos.y - c.pos.y) > 3.0 or o.e == c.e and o.rev == c.rev: continue
		if o.s < o.stop - 0.5 and not (o.s < o.len and o.hn != -1):      # encore derriere sa ligne d'arret : seule compte la place qu'elle occupe
			if c.jw < 9.0 and o.s < o.len + 1.0 and _touch(P, c, o): return o
			continue
		if o.ne == c.ne and o.nrev == c.nrev and o.nl == c.nl and o.s > o.stop and o.dir.dot(c.dir) > 0.7: continue      # devant, dans la meme sortie
		var m: float = c.hw + o.hw + 0.35; var A: PackedVector2Array = o.path; var av := 0.0; var h := Vector2(o.pos.x, o.pos.z); var f := Vector2(o.dir.x, o.dir.z) * maxf(0.0, o.hl - o.hw); var a := h - f; var b := h + f; var k: int = o.i
		while true:
			for i in P.size() - 1: if _seg_d(P[i], P[i + 1], a, b) < m: return o
			av += a.distance_to(b); k += 1; if k >= A.size() or av > 13.0: break
			a = b; b = A[k]
	return null
func _enter(c, urgent: bool, force := false) -> bool:
	if c.hn == c.node: return true
	var L: Array = [] if force else junc.get(c.node, [])
	if L.is_empty() and K.adj[c.node].size() == 2 and c.turn < 0.6 and c.arc[-1] - c.stop < 5.0: return true      # simple raccord ; un raccord long coupe la voie d'en face : il se reserve
	var P: PackedVector2Array = c.path.slice(maxi(0, c.jx)); var t: Vector2 = (P[-1] - P[-2]).normalized() if P.size() > 1 else c.td; P.append(P[-1] + t * minf(12.0, c.len + 1.0)); c.jp = P      # jusqu'a l'endroit ou l'arriere est sorti
	c.bou = true      # vrai tant que l'attente vient de la sortie ou de l'anneau : on ne garde pas son tour
	if not urgent and not force and c.jw < 60.0 and K.rond(c.ne, c.nrev) and not K.rond(c.e, c.rev):
		var gi: int = K.cercle[c.ne]; if ronds.get(gi, 0) >= maxi(2, int(K.cercle_l[gi] / 16.0)): c.why = null; return false      # giratoire plein : on attend dehors
		for o in _near(c.pos):
			if o.e < 0 or is_same(o, c) or o.node != c.node or not K.rond(o.e, o.rev): continue
			if o.stop - o.s < lerpf(6.0 + o.v * 1.15, 3.2 + o.v * 0.55, clampf(c.jw / 14.0, 0.0, 1.0)) and (o.hn == c.node or K.rond(o.ne, o.nrev)): c.why = o; return false      # l'anneau est prioritaire, meme a l'arret
	c.bou = false
	for o in L:
		if is_same(o, c) or o.e == -1 or o.hn != c.node: continue      # l'arriere d'un vehicule qui a deja reserve le carrefour suivant : voir _voisin
		if o.je == c.e and o.jr == c.rev and o.jl == c.ln and not urgent: continue      # meme file : on se suit
		if c.jw > 9.0 and o.v < 0.4 and not (o.ne == c.ne and o.nrev == c.nrev and o.hn == c.node) and not _touch(P, c, o): continue      # carrefour bloque depuis longtemps : on se faufile s'il y a la place
		if _cross(c, o): c.why = o; return false
	if not urgent and not force and c.jw < 12.0: var vo = _voisin(P, c); if vo != null: c.why = vo; return false
	if not urgent and not force:
		var w = prio.get(c.node)      # une voiture attend depuis longtemps : les nouvelles venues la laissent passer
		if w != null and _fr - w[1] < 14 and not K.rond(c.e, c.rev) and not w[0].bou and not is_same(w[0], c) and w[0].jw > c.jw + 3.0 and w[0].node == c.node and w[0].e >= 0 and _cross(c, w[0]): c.why = w[0]; return false
		if c.jw < 10.0:      # une voiture arretee sur la trajectoire (file voisine en biais)
			for o in _near(Vector3(P[0].x, c.pos.y, P[0].y)):
				if is_same(o, c) or o.v > 1.5 or o.hn == c.node or (o.e == c.e and o.rev == c.rev) or (o.e == c.ne and o.rev == c.nrev): continue
				if _touch(P, c, o): c.why = o; return false
	if not urgent and not force and c.jw < 14.0:      # ne pas s'engager si la sortie est bouchee
		for o in _near(Vector3(P[-1].x, c.pos.y, P[-1].y)): if not is_same(o, c) and o.e == c.ne and o.rev == c.nrev and o.ln == c.nl and o.v < 2.0 and o.s - o.zf - o.hl < c.len * 0.8: c.why = o; c.bou = true; return false
	c.why = null; c.je = c.e; c.jr = c.rev; c.jl = c.ln; _drop(c.h2, c); c.h2 = c.hn; c.hn = c.node; if not junc.has(c.node): junc[c.node] = []
	junc[c.node].append(c); return true

var barr: Array = []      # barrages (garde.gd)
var garde: Node = null; var gomme: Gomme = null

## choc avec la moto : la voiture est poussee, freine et klaxonne
## suspension : la caisse plonge au freinage, se cabre a la reprise, prend du roulis en virage, puis revient avec un leger rebond
func _caisse(c, a: float, dt: float) -> void:
	var h := minf(dt, 0.034); var ang := atan2(-c.dir.x, -c.dir.z); var yr := 0.0 if c.yp == INF else clampf(wrapf(ang - c.yp, -PI, PI) / maxf(dt, 0.004), -1.6, 1.6); c.yp = ang; var m := 0.6 if c.big else 1.0
	var pc := Gfx.PC; var la: float = c.v * yr      # transfert de charge : la caisse plonge au freinage, se cabre a la reprise, penche vers l'exterieur du virage
	var tp := (clampf(a * 0.0078, -0.064, 0.036) if pc else clampf(a * 0.0046, -0.030, 0.017)) * m; var tr := (clampf(la * 0.0105, -0.078, 0.078) if pc else clampf(la * 0.0058, -0.036, 0.036)) * (1.25 if c.big else 1.0); var k := 46.0 if c.big else 74.0; var z := (0.50 if pc else 0.62) * sqrt(k)
	c.dv += ((tp - c.dive) * k - c.dv * z) * h; c.dive = clampf(c.dive + c.dv * h, -0.085 if pc else -0.05, 0.06 if pc else 0.045); c.rv += ((tr - c.rl) * k - c.rv * z) * h; c.rl = clampf(c.rl + c.rv * h, -0.105 if pc else -0.06, 0.105 if pc else 0.06)
	if not pc: return
	var y: float = c.pos.y; if c.py == INF or absf(y - c.py) > 0.7: c.py = y; c.vy = 0.0
	var vy := clampf((y - c.py) / maxf(dt, 0.004), -5.0, 5.0); var ay := clampf((vy - c.vy) / maxf(dt, 0.004), -22.0, 22.0); c.py = y; c.vy = vy      # dos d'ane, cassure de pente : la roue monte d'abord, la caisse suit
	c.hv += (-ay * 0.55 - c.hz * k * 1.5 - c.hv * z * 1.25) * h; c.hz = clampf(c.hz + c.hv * h, -0.065, 0.055)
	var ci := clampf(-la * (0.0035 + 0.017 * humide) * (3.4 if c.chase else 1.0), -0.21, 0.21) if c.v > 4.0 else 0.0      # l'arriere glisse vers l'exterieur, surtout sous la pluie
	if a < -5.0 and humide > 0.3 and c.v > 5.0: ci += 0.045 * humide * sin(hor * 5.5 + c.fr * 20.0)      # freinage appuye sur chaussee mouillee : elle se dandine
	c.dr = lerpf(c.dr, ci, 1.0 - exp(-dt * 3.2))
	if gomme != null and c.v > 3.0: gomme.voiture(c, a)
## voiture de barrage heurtee : elle recule un peu, tangue sur ses ressorts et garde sa place
func _secoue(c, dt: float) -> void:
	if not c.has("x0") or c.e != -2 or c.chase or absf(c.v) > 0.05: return
	if c.kv.length_squared() < 0.0025 and absf(c.dv) + absf(c.rv) + absf(c.dive) + absf(c.rl) < 0.0006: c.kv = Vector3.ZERO; return
	c.kick = (c.kick + Vector3(c.kv.x, 0, c.kv.z) * dt).limit_length(0.8); c.kv *= exp(-dt * 7.0); var h := minf(dt, 0.034); c.dv += (-c.dive * 74.0 - c.dv * 4.6) * h; c.dive = clampf(c.dive + c.dv * h, -0.08, 0.06); c.rv += (-c.rl * 74.0 - c.rv * 4.6) * h; c.rl = clampf(c.rl + c.rv * h, -0.10, 0.10)
	var X: Transform3D = c.x0; c.pos = X.origin + c.kick; c.tilt = X.basis * Basis(Vector3.BACK, c.rl) * Basis(Vector3.RIGHT, c.dive)
func bump(c, n: Vector3, vn: float, at := Vector3.INF, mj := 250.0) -> void:      # mj : masse de ce qui frappe
	if vn < 1.2: return
	var sec := minf(vn, 14.0) * (0.010 if c.big else 0.026); c.rv += n.dot(c.dir.cross(Vector3.UP)) * sec; c.dv += n.dot(c.dir) * sec      # le choc secoue la caisse sur ses ressorts
	if at != Vector3.INF and vn > 2.8: _cogne(c, at, 1 if vn < 6.5 else 2 if vn < 12.0 else 3)
	var k := minf(vn, 22.0) * 0.74 * mj / (mj + float(c.masse)); c.kv -= n * k; var r := Vector3(-c.dir.z, 0, c.dir.x); c.ky += clampf(-n.dot(r) * k * 0.035, -0.12, 0.12); c.v = maxf(0.0, c.v - vn * 0.10); c.stun = maxf(c.stun, clampf(vn * 0.35, 0.8, 4.0)); c.hon = 0.35

## une voiture projetee en heurte une autre : l'elan se partage selon les masses, les deux caisses se separent et gardent la trace
func _heurte(c) -> void:
	for o in _near(c.pos):
		if is_same(o, c) or is_same(o, c.rem) or is_same(o, c.tire) or absf(o.pos.y - c.pos.y) > 2.0: continue
		var d := Vector2(o.pos.x - c.pos.x, o.pos.z - c.pos.z); if d.length() > c.hl + o.hl: continue
		var A := [Vector2(c.dir.x, c.dir.z), Vector2(-c.dir.z, c.dir.x), Vector2(o.dir.x, o.dir.z), Vector2(-o.dir.z, o.dir.x)]; var pr := 1e9; var n := Vector2.ZERO
		for a: Vector2 in A:      # axes separateurs des deux caisses
			var rc: float = c.hl * absf(A[0].dot(a)) + c.hw * absf(A[1].dot(a)); var ro: float = o.hl * absf(A[2].dot(a)) + o.hw * absf(A[3].dot(a)); var g := rc + ro - absf(d.dot(a)); if g <= 0.0: pr = -1.0; break
			if g < pr: pr = g; n = a * signf(d.dot(a))
		if pr <= 0.0: continue
		var n3 := Vector3(n.x, 0, n.y); var u: float = float(o.masse) / (float(o.masse) + float(c.masse)); c.kick -= n3 * pr * u; o.kick += n3 * pr * (1.0 - u)
		var vr: float = (c.kv + c.dir * c.v - o.kv - o.dir * o.v).dot(n3); if vr <= 0.2: continue
		c.kv -= n3 * vr * 1.15 * u; o.kv += n3 * vr * 1.15 * (1.0 - u); o.v = maxf(0.0, o.v - vr * 0.4); o.stun = maxf(o.stun, clampf(vr * 0.8, 0.8, 4.0)); o.hon = 0.35
		var p: Vector3 = c.pos + n3 * minf(c.hl, d.length() * 0.5); if vr > 1.6: var k := 1 if vr < 4.0 else 2 if vr < 8.0 else 3; _cogne(c, p, k); _cogne(o, p, k)
		o.rv += n3.dot(o.dir.cross(Vector3.UP)) * minf(vr, 8.0) * 0.03; o.dv += n3.dot(o.dir) * minf(vr, 8.0) * 0.03; choc_v.emit(p, vr)
	var q := Vector2(c.pos.x, c.pos.z); var b := q - Vector2(c.kick.x, c.kick.z)      # un mur ou un poteau arrete la glissade
	for w in city.cell(q)[0]: if w[3] != 5 and Geometry2D.segment_intersects_segment(b, q + (q - b).normalized() * c.hw, w[0], w[1]) != null: c.kv *= -0.25; c.kick *= 0.82; break
signal choc_v(p: Vector3, force: float)
## la zone touchee garde la trace du choc le plus fort (2 bits par zone)
func _cogne(c, at: Vector3, k: int) -> void:
	var d: Vector3 = at - c.pos; var f := d.dot(c.dir); var s := d.dot(c.dir.cross(Vector3.UP)); var z := (0 if s < 0.0 else 1) if f > c.hl - 0.7 else (2 if s < 0.0 else 3) if f < -c.hl + 0.7 else (4 if s < 0.0 else 5)
	var a: int = (c.dg >> (z * 2)) & 3; if k > a: c.dg += (k - a) << (z * 2)

var pluie := 0.0; var humide := 0.0; var hor := 0.0      # humidite de la chaussee, horloge des feux (temps de simulation)
## un gyrophare est-il allume ? la lampe, le halo et le reflet posent la meme question
static func flash(h: float, fr: float, sd: int) -> bool: var u := fposmod(h * 1.9 + fr + 0.5 * sd, 1.0); return u < 0.09 or (u > 0.16 and u < 0.25)
var _fr := 0
var cells := {}; var pfw := Vector3.FORWARD      # cap de la moto
func _near(p: Vector3) -> Array:
	var o := []; var x := floori(p.x / 40.0); var z := floori(p.z / 40.0)
	for i in range(x - 1, x + 2):
		for j in range(z - 1, z + 2):
			var q = cells.get(i * 100000 + j); if q == null: continue
			if not cst: o.append_array(q); continue
			for c in q: if absf(c.pos.y - p.y) < 12.0: o.append(c)
	return o
## historique borne des arrets anormaux (plus de 25 s hors feu et barrage)
var journal: Array = []
var ronds := {}      # giratoire -> voitures qui y tournent
func _journal(c, t: float) -> void:
	journal.append({t = snappedf(t, 0.1), id = c.id, kind = c.kind, e = c.e, rev = c.rev, s = snappedf(c.s, 0.1), stop = snappedf(c.stop, 0.1), pos = Vector3(c.pos).snapped(Vector3.ONE * 0.1), mot = GENRE[c.mot], gap = snappedf(c.gap, 0.1), node = c.node, ne = c.ne, gene = "" if c.why == null else "%s #%d rue %d v=%.1f" % [c.why.kind, c.why.id, c.why.e, c.why.v]})
	if journal.size() > 80: journal.pop_front()
signal klaxon(p: Vector3)
var motos: Array = []      # deux-roues conduits par d'autres (motard.gd) : la circulation les voit
var pfp := Vector3.ZERO
func tick(dt: float, time: float, pp: Vector3, pv: float) -> void:
	pfp = pp
	_fr += 1; hor += dt; chau.tick(dt, pp); var spawned := 0; if _fr % 20 == 1: _player_edge(pp)
	if dt > 0.0: urg_t -= dt; if urg_t <= 0.0 and not pe.is_empty(): urg_t = rng.randf_range(170.0, 260.0) if _urgence(pp) else 4.0
	cells.clear(); ronds.clear()
	for c in cars:
		if c.e == -1: continue
		if cst and c.e >= 0:
			var gi: int = K.cercle.get(c.e, -1); if gi < 0 and c.hn == c.node: gi = K.cercle.get(c.ne, -1)
			if gi >= 0: ronds[gi] = ronds.get(gi, 0) + 1
		var k := floori(c.pos.x / 40.0) * 100000 + floori(c.pos.z / 40.0)
		if cells.has(k): cells[k].append(c)
		else: cells[k] = [c]
	if dt > 0.0: _files(dt, pp)
	var S := cars.filter(func(q): return q.sir and (q.e >= 0 or q.chase))
	var dt0 := dt
	var quota := int(cars.size() * affluence)      # la nuit et l'apres-midi, moins de voitures ; celles en trop quittent la rue hors de vue
	for i in cars.size():
		var c = cars[i]
		if c.fix:
			if Gfx.PC: _secoue(c, dt0)
			continue
		dt = dt0
		var far2: float = (c.pos.x - pp.x) * (c.pos.x - pp.x) + (c.pos.z - pp.z) * (c.pos.z - pp.z)
		if i >= quota and c.e >= 0 and (far2 > 24000.0 or far2 > 3600.0 and (view == Vector3.ZERO or (c.pos.x - pp.x) * view.x + (c.pos.z - pp.z) * view.z < 0.0)) and not c.sir and not c.chase and not c.kind in POLICE: _out(c); continue      # hors de vue
		if c.e < 0 or far2 > RF * RF * 1.9 or (far2 > RF * RF * 0.62 and view != Vector3.ZERO and (c.pos.x - pp.x) * view.x + (c.pos.z - pp.z) * view.z < 0.0 and not c.sir):
			if i >= quota and not c.sir and not c.chase and not c.kind in POLICE: if c.e >= 0: _out(c)
			elif spawned < 2 and (_fr + i) % 3 == 0: spawned += 1; _spawn(c, pp, RF * 0.42, RF * 0.98)
			if c.e < 0: continue
		if far2 > 19000.0 and dt0 > 0.0:
			if (_fr + i) % 2: continue
			dt = dt0 * 2.0
		var ty := K.etype(c.e); var nl := K.nlanes(c.e); var two := nl > 1; var cr := _cr(c.e); var tv: float = cr * c.vmax * ([1.18, 1.0, 0.82][c.ln % 3] if ty == 1 else 1.0); if c.sir: tv = cr * 1.55
		if Gfx.PC and not c.sir: tv *= 1.0 + 0.045 * sin(hor * 0.17 + c.drv) * (1.0 - 0.5 * c.nerf)      # personne ne tient son allure au metre pres
		tv *= 1.0 - 0.16 * humide      # chaussee mouillee : allure reduite, freinage plus long
		if not c.sir and far2 < 48000.0 and pv < 15.0 and c.dir.dot(pfw) > 0.7 and (c.pos.x - pp.x) * pfw.x + (c.pos.z - pp.z) * pfw.z > 8.0: tv *= lerpf(0.75, 1.0, pv / 15.0)      # le flot reste avec le joueur quand il roule doucement
		if c.kind in POLICE and not c.sir and far2 < 16000.0 and c.dir.dot(pfw) > 0.4 and (c.pos.x - pp.x) * pfw.x + (c.pos.z - pp.z) * pfw.z < -2.0: tv = minf(tv, maxf(2.6, pv * 0.5))      # pas de patrouille collee derriere lui sans raison
		var mo := 0; var want := tv; var tq := tv; tv = minf(tv, c.lim[c.i] * (1.25 if c.sir else 1.0)); var left: float = c.stop - c.s - (c.hl - c.zf)
		if left < 60.0 and c.hn != c.node:      # pas encore engage : feu, puis priorite
			var red: bool = c.lit and City.phase(c.node, c.grp, time) != 0 and not c.sir; var need: float = 6.0 + c.v * c.v / 6.0 if ty == 0 or ty == 6 else 9.0 + c.v * c.v / 5.0
			if left > -1.2 and (red or (left < need and not _enter(c, c.sir))):
				tv = minf(tv, sqrt(maxf(0.0, left - 0.5) * 5.4))
				if left < 3.0 and c.v < 0.5 and not red:
					c.jw += dt; if c.jw > 4.0 and not c.bou: var w = prio.get(c.node); if w == null or _fr - w[1] > 13 or is_same(w[0], c) or c.jw > w[0].jw: prio[c.node] = [c, _fr]
			else:
				c.jw = 0.0 if left > 6.0 else c.jw; if left <= -1.2: _enter(c, false, true)      # deja sur le carrefour (rue tres courte) : les autres le voient
			if c.turn > 0.5: tv = minf(tv, 4.6 + 1.2 * (c.nerf - 0.5) + maxf(0.0, left) * 0.45)
			elif not c.lit and ty == 0: tv = minf(tv, (6.0 if not Gfx.PC else lerpf(6.6, 9.4, c.nerf)) + maxf(0.0, left) * 0.34)
		elif c.turn > 0.5 and left < 40.0: tv = minf(tv, (5.2 if not c.big else 4.2) + maxf(0.0, left) * 0.4)
		if tv < tq - 0.05: mo = 2 if c.lit and left < 60.0 and City.phase(c.node, c.grp, time) != 0 else 3 if c.why != null and left < 60.0 else 1; tq = tv
		var fwd: Vector3 = c.dir; var td: Vector2 = c.td; if fwd.x * td.x + fwd.z * td.y < 0.985: fwd = (fwd + Vector3(td.x, 0, td.y) * 1.4).normalized()      # en virage, on regarde ou l'on va
		if (_fr + i) % 3 == 0 or dt == 0.0 or dt > dt0 and (_fr + i) % 6 < 2:
			var N := _near(c.pos); var vue: float = 46.0 + maxf(0.0, c.v - 14.0) * 2.6; if vue > 50.0: N = N + _near(c.pos + fwd * 62.0).filter(func(o_): return absf(o_.pos.x - c.pos.x) > 40.0 or absf(o_.pos.z - c.pos.z) > 40.0)
			if not motos.is_empty(): N = N + motos
			var gap := 99.0; var gv := 0.0; c.moto = false; var hx: float = c.hw + 0.12
			for o in N:
				var dx: float = o.pos.x - c.pos.x; var dz: float = o.pos.z - c.pos.z; var f := dx * fwd.x + dz * fwd.z
				if cst and absf(o.pos.y - c.pos.y - f * c.pt) > 2.6 + 0.06 * absf(f): continue      # voiture d'un autre etage
				if o.e >= 0 and fwd.dot(o.dir) < -0.3 and K.rond(c.e, c.rev) != K.rond(o.e, o.rev): continue      # sur l'anneau ou a son bord, celui d'en face attend ou sort : il n'est pas sur la meme route
				if c.wait > 12.0 and fwd.dot(o.dir) < 0.5 and o.wait > 4.0: continue      # deux files qui se bloquent : la plus ancienne se degage
				if f > 0.0 and f < vue and not is_same(o, c) and not is_same(o.tire, c) and absf(dx * fwd.z - dz * fwd.x) < hx + o.hw * maxf(absf(fwd.dot(o.dir)), 0.8) + o.hl * 0.8 * sqrt(maxf(0.0, 1.0 - pow(fwd.dot(o.dir), 2.0))) and (fwd.dot(o.dir) > -0.4 or f < 9.0 and absf(dx * fwd.z - dz * fwd.x) < c.hw + o.hw - 0.1):
					var g1: float = f - c.hl - lerpf(o.hw, o.hl, absf(fwd.dot(o.dir))) + 0.1 + maxf(0.0, o.v - c.v) * 0.5; if o.chase and o.v < 0.4: g1 += 1.5 if c.dep > 0.0 else -2.4      # patrouille arretee : on garde de quoi deboiter
					if g1 < gap: gap = g1; gv = o.v * maxf(0.0, fwd.dot(o.dir))
			var pd := pp - Vector3(c.pos); var pf := pd.dot(fwd)
			if scene and c.gho > 0.0 and pf > c.hl + 2.4: c.gho = 0.0; c.yl = 0.0
			if c.gho <= 0.0 and pf > 0.0 and pf < (62.0 if c.sir else 40.0 + maxf(0.0, c.v - 14.0) * 2.6) and absf(pd.cross(fwd).y) < (c.hw + 1.55 if a_terre else c.hw + 1.25 if scene else 1.6 if two else 1.45) + gab.x and absf(pd.y - pf * c.pt) < 2.6 + 0.06 * pf:
				var g2: float = pf - c.hl - (3.6 if scene else 2.6 if a_terre else 1.9) - gab.y - (1.7 if pv < 0.5 and not a_terre and not scene and not au_barrage else 0.0); if c.dep > 0.0: g2 = pf - c.hl - 0.9 - gab.y + 1.6 if absf(pd.cross(fwd).y) < c.hw + 0.50 + gab.x else 99.0
				if g2 < gap: c.moto = true; gap = g2; gv = pv * maxf(0.0, fwd.dot(pfw))
				if not scene and g2 < 5.0 and c.v > 3.0 and pv < 2.0 and c.hon <= 0.0 and rng.randf() < 0.05: c.hon = 6.0; klaxon.emit(c.pos)
			for z: Vector3 in gens:      # quelqu'un a pied sur la chaussee : on s'arrete, puis on le contourne au pas
				var dg := z - Vector3(c.pos); var fg := dg.dot(fwd); if c.gho > 0.0 or fg < 0.0 or fg > 32.0 or absf(dg.cross(fwd).y) > c.hw + 0.55 or absf(dg.y - fg * c.pt) > 2.4: continue
				var me := 3.2 if scene else 1.8; if fg - c.hl - me < gap: gap = fg - c.hl - me; gv = 0.0
				if c.wait > 45.0 and fg < 12.0 and not scene: c.gho = 4.0; c.wait = 0.0; gap = 99.0
			if pv > 3.0 and c.gho <= 0.0 and not c.sir and absf(pd.y) < 3.0:      # le joueur va couper sa route : elle le laisse passer au lieu de sortir devant lui
				var den: float = fwd.x * pfw.z - fwd.z * pfw.x
				if absf(den) > 0.35:
					var da: float = (pd.x * pfw.z - pd.z * pfw.x) / den; var dj: float = (pd.x * fwd.z - pd.z * fwd.x) / den      # distance au point de croisement, pour elle et pour lui
					if da > c.hl + 0.4 and da < 42.0 and dj > 0.0 and dj < pv * 3.4 + 3.0 and (da + c.hl + 1.4) / maxf(c.v + 1.5, 4.0) > dj / pv - 0.45:
						var g5: float = da - c.hl - 1.6 - gab.x; if g5 < gap: gap = g5; gv = 0.0; c.moto = true
			if c.turn > 0.2 and left < 26.0:
				var A: Vector2 = c.fp; var ds := 0.0
				for k in 3:
					var B := _ahead(c, [7.0, 14.0, 23.0][k]); var L := A.distance_to(B); if L < 0.5: continue
					var u := (B - A) / L
					for o in N:
						if is_same(o, c): continue
						if cst and absf(o.pos.y - c.pos.y) > 3.6: continue
						var w := Vector2(o.pos.x, o.pos.z) - A; var f := w.dot(u); if f < 0.0 or f > L + o.hl or absf(w.cross(u)) > c.hw + lerpf(o.hl * 0.8, o.hw, absf(u.dot(Vector2(o.dir.x, o.dir.z)))) + 0.1 or u.dot(Vector2(o.dir.x, o.dir.z)) < 0.1: continue
						var g3: float = ds + f - (c.hl - c.zf) - o.hl; if g3 < gap: gap = g3; gv = o.v * maxf(0.0, u.dot(Vector2(o.dir.x, o.dir.z)))
					ds += L; A = B
			c.gap = gap; c.gv = gv; c.yl = 0.0
			if c.dep > 0.0 or c.wait > 3.0 and c.rem == null and not c.sir and not a_terre and not scene and not au_barrage and c.cdt <= 0.0: _deboite(c, fwd, N, pd, pf, pv)
			var lp := pd.cross(fwd).y; if pv > 1.0 and pf > -5.0 and pf < 30.0 and pd.dot(Vector3(-fwd.z, 0, fwd.x)) < 0.0 and absf(lp) > 0.8 and absf(lp) < 2.4 and absf(pd.y - pf * c.pt) < 2.0 and c.yl == 0.0 and not two: c.yl = 0.34      # la moto remonte la file ou vient en face pres de l'axe : on serre un peu a droite
			if Gfx.PC and not c.sir: _double(c, fwd, N, pd, pf, pv, want, left, two, ty, dt * 3.0)
			if not c.sir and not S.is_empty(): _cede(c, S, fwd, two, N, pp)
			if c.sir: _force_passage(c, two, gap)
			c.lt -= dt * 3.0; if Gfx.PC and gap < 24.0 and c.v < want * 0.7 and not c.lit: c.lt = minf(c.lt, lerpf(1.6, 0.3, c.nerf))      # coince derriere quelqu'un de lent : il cherche l'autre file
			if two and c.lt <= 0.0 and not K.rond(c.e, c.rev) and left > ((34.0 if c.tr == 0 else 60.0) if not Gfx.PC else 9.0 + c.v if c.tr == 0 else 34.0) and c.hn != c.node and c.s > (6.0 if not Gfx.PC else 2.0) and absf(c.lat) < 0.3 and c.stun <= 0.0 and c.v > 2.5:      # changement de voie : depasser, ou se rabattre
				c.lt = rng.randf_range(1.0, 2.2) if c.sir else rng.randf_range(2.5, 9.0) * (1.0 if not Gfx.PC else lerpf(1.3, 0.45, c.nerf)); var ln: int = c.ln % nl; var go := -1
				if barr.any(func(b): return b.e == c.e and b.rev == c.rev and (b.pos - c.pos).dot(b.dir) > -34.0 and (b.pos - c.pos).dot(b.dir) < 125.0): pass      # devant un barrage on ne double pas
				elif gap < (28.0 if not Gfx.PC else 22.0 + 1.3 * c.v) and c.v < want * (0.86 if not Gfx.PC else lerpf(0.78, 0.95, c.nerf)): go = ln - 1 if ln > 0 and _free(c, ln - 1, N, pp) else ln + 1 if ln < nl - 1 and _free(c, ln + 1, N, pp) else -1
				elif not c.sir and ln < nl - 1 and gap > 40.0 and rng.randf() < 0.35 and _free(c, ln + 1, N, pp): go = ln + 1
				if go >= 0: _change(c, go)
		else: c.gap -= c.v * dt * 0.35
		if c.gap < 90.0: tv = minf(tv, minf(maxf(0.0, (c.gap - 1.0) * (0.9 if c.sir else 0.72 if not Gfx.PC else lerpf(0.62, 0.84, c.nerf))), c.gv * 0.96 + sqrt(maxf(0.0, c.gap - 1.8) * 9.0)))
		if tv < tq - 0.05: mo = 5 if c.moto else 4; tq = tv
		if c.yl > 0.36 or c.sir and c.yl > 0.0: tv = minf(tv, want * 0.62)
		c.pousse = maxf(0.0, c.pousse - dt)
		if c.dbl > 0.0: c.dbl -= dt; c.yl = c.dby; c.clt = minf(c.clt, -0.3);
		if c.dep > 0.0: c.dep -= dt; c.yl = c.depy; c.clt = -0.6; tv = minf(tv, 2.0 if absf(c.yo - c.depy) > 0.35 else 5.0)
		if c.cdt > 0.0:      # il laisse passer l'urgence : clignotant, ecart progressif a droite, arret en douceur, puis un temps avant de repartir
			c.cdt -= dt; c.clt = maxf(c.clt, 0.5); var croise: bool = c.hn == c.node and c.s > c.stop - 2.0
			if croise: tv = minf(tv, maxf(5.0, want * 0.6))      # deja dans le carrefour : il le degage d'abord
			elif ty == 1 or two: tv = minf(tv, maxf(want * 0.62, c.v - 0.22))
			elif c.cdf and c.cdd > 34.0: tv = minf(tv, maxf(want * 0.45, c.v - 0.22))
			else: tv = minf(tv, maxf(1.6 if absf(c.yo - c.yl) > 0.12 and c.cdd > 9.0 else 0.0, c.v - 0.30))
		if c.sir:
			if c.lit and left < 24.0 and left > -3.0 and c.hn != c.node and City.phase(c.node, c.grp, time) != 0: tv = minf(tv, 5.0 + maxf(0.0, left) * 0.35)      # feu rouge : il ralentit et regarde avant de passer
			if not two and c.cdt < 0.0: c.cdt += dt; tv = minf(tv, 9.5)      # il remonte une file arretee
		for b in barr:      # barrage : on se rabat sur la file ouverte, on marque l'arret, on passe un par un
			if c.sir:      # une ambulance est laissee passer : elle remonte la file au pas, puis se glisse entre les vehicules du barrage
				if b.e == c.e and b.rev == c.rev:
					var fa: float = (b.pos - c.pos).dot(b.dir) - c.hl
					if fa > -32.0 and fa < 70.0: tv = minf(tv, 5.0 + maxf(0.0, fa - 8.0) * 0.22)
					if fa > -32.0 and fa < 4.0: c.yl = K.lane(b.e, b.rev, b.ln) - K.lane(c.e, c.rev, c.ln)
				continue
			if b.e != c.e or b.rev != c.rev:      # encore dans la rue d'avant, deja dans la file ouverte : on laisse aussi se rabattre la voiture qui attend
				if b.mg != null and _fr - b.mg[1] < 24:
					var dq: Vector3 = b.pos - c.pos; var fq: float = dq.dot(b.dir) - c.hl; var fz: float = (b.pos - b.mg[0].pos).dot(b.dir) + b.mg[0].hl + 3.6
					if fq > fz - 0.6 and fq < fz + 40.0 and absf(dq.cross(b.dir).y) < 1.7 and absf(dq.y) < 4.0 and c.dir.dot(b.dir) > 0.9: tv = minf(tv, sqrt(maxf(0.0, fq - fz) * 4.0))
				continue
			var f: float = (b.pos - c.pos).dot(b.dir) - c.hl; if f < -34.0 or f > 115.0: continue
			if c.ln != b.ln and f > 0.0:
				tv = minf(tv, sqrt(maxf(0.0, f - 27.0) * 4.0)); if c.v < 0.6: c.mw += dt; if c.mw > 1.5 and (b.mg == null or _fr - b.mg[1] > 20 or is_same(b.mg[0], c)): b.mg = [c, _fr]
				if (_fr + i) % 12 < 2 and (absf(c.lat) < 0.4 or c.v < 0.6) and absi(c.ln - b.ln) == 1 and _free(c, b.ln, _near(c.pos), pp, c.v < 1.2): _change(c, b.ln)
				if c.mw > 9.0 and f < 24.0 and (view == Vector3.ZERO or (c.pos - pp).dot(view) < 0.0): _out(c); break
			else:
				c.mw = 0.0; tv = minf(tv, 4.2 + maxf(0.0, f - 22.0) * 0.34)
				if b.mg != null and _fr - b.mg[1] < 24 and c.ln == b.ln:
					var fy: float = (b.pos - b.mg[0].pos).dot(b.dir) + b.mg[0].hl + 3.6; if f > fy - 0.6 and f < fy + 40.0: tv = minf(tv, sqrt(maxf(0.0, f - fy) * 4.0))      # une voiture attend de se rabattre : on lui laisse la place
			if f > -1.0 and f < 40.0 and c.bq != b.id and c.ln == b.ln:
				tv = minf(tv, sqrt(maxf(0.0, f - 0.8) * 5.0)); if f < 1.8 and c.v < 0.5: c.bw += dt; b.tient = true
				if c.bw > 0.5 + 0.9 * c.fr + (1.3 + 3.2 * c.fr) * clampf(1.0 - (b.get("nq", 9) - 1) / 5.0, 0.0, 1.0) and not (b.ordre and b.moi) and not (b.get("dj", 0.0) > 95.0 and b.get("nq", 9) < 7): c.bq = b.id; c.bw = 0.0; b.tient = false
		if c.e < 0: continue      # elle vient de quitter la rue, hors de vue
		if tv < tq - 0.05: mo = 6; tq = tv
		var bo = chau.bosses.get(c.e); var av: float = c.s + c.a0 + c.hl - c.zf      # abscisse du pare-chocs dans la rue
		if bo != null and not c.sir:
			for sb in bo:
				var db: float = (K.elen[c.e] - sb if c.rev else sb) - av; if db > -c.len - 0.6 and db < 34.0: tv = minf(tv, sqrt((9.0 if c.big else 17.0) + 5.0 * maxf(0.0, db - 1.0)))
		if not chau.pris.is_empty() and not c.sir:      # quelqu'un traverse : on s'arrete avant le passage, dans cette rue ou a l'entree de la suivante
			for z in 2:
				var pa = chau.passages.get(c.e if z == 0 else c.ne); if pa == null: continue
				for w in pa:
					if _fr - int(chau.pris.get(w[5], -99)) > 3: continue
					var ds: float = ((K.elen[c.e] - w[3] if c.rev else w[3]) - av) if z == 0 else (c.arc[-1] - c.s - (c.hl - c.zf) + (K.elen[c.ne] - w[3] if c.nrev else w[3]) - c.na0); if ds > -1.2 and ds < 34.0: tv = minf(tv, sqrt(maxf(0.0, ds - 3.3) * 5.4)); mo = 9
		if c.gho > 0.0: c.gho -= dt; tv = minf(tv, 2.5); c.yl = 1.7 if c.yl >= 0.0 else -1.7      # apres une longue attente, passe a cote sans heurter
		if c.stun > 0.0: c.stun -= dt; tv = 0.0; mo = 7
		c.mot = mo; c.tv = tv; c.arr = c.arr + dt if c.v < 0.25 else 0.0
		if c.arr > 25.0 and c.arr - dt <= 25.0 and mo != 2 and mo != 6: _journal(c, time)      # attente anormale : on garde la trace et sa cause
		# moteur : la reprise monte progressivement et faiblit avec la vitesse ; un poids lourd est plus lent
		# frein : le conducteur dose, d'autant plus fort que l'ecart presse ; la pleine force ne sert qu'en urgence, et le mouille l'allonge
		var v0: float = c.v
		if tv > c.v + 0.02: c.av = move_toward(maxf(c.av, 0.0), (4.4 if c.sir else 3.2 * c.pw if not c.big else 1.9) * lerpf(1.0, 0.45, clampf(c.v / 24.0, 0.0, 1.0)) * clampf(1.0 - 3.2 * c.pt, 0.45, 1.25), dt * 5.0); c.v = minf(tv, c.v + c.av * dt)
		else:
			var pire: float = maxf(0.0, c.v * c.v - c.gv * c.gv) / (2.0 * maxf(0.5, c.gap - 1.4)) if c.gap < 90.0 else 0.0; var lim: float = (5.8 if c.big else 8.2) - 2.2 * humide; var fr: float = minf(lim, maxf((c.v - tv) * 5.5 + (1.6 if tv < c.v - 0.05 else 0.0), pire * 1.15 if pire > 2.2 else 0.0)); var urge: bool = pire > 3.6 or c.stun > 0.0 or c.v < 1.2
			c.av = -fr if urge else move_toward(minf(c.av, 0.0), -fr, dt * 14.0); c.v = maxf(minf(tv, c.v), c.v + c.av * dt)
		_caisse(c, (c.v - v0) / maxf(dt, 0.004), dt)
		if c.v < 0.3 and c.gap < 2.0:
			c.wait += dt
			if c.wait > (7.0 if scene else 24.0) and not c.sir and (far2 > 8000.0 or (view != Vector3.ZERO and far2 > 700.0 and (c.pos - pp).dot(view) < 0.0)): _out(c); c.wait = 0.0; continue      # bouchon sans issue, hors de vue
		else: c.wait = maxf(0.0, c.wait - dt * 0.7)
		if c.hon > 0.0:
			var h0: float = c.hon; c.hon -= dt; if h0 > 0.2 and c.hon <= 0.2 and c.stun > 0.0: klaxon.emit(c.pos)
		var l0: float = c.lat + c.yo; c.lat = move_toward(c.lat, 0.0, dt * clampf(c.v / 2.5, 0.0, 1.0) * lerpf(0.5, 1.9, clampf(absf(c.lat) * 0.7, 0.0, 1.0)) * (1.5 if c.sir else 1.0)); c.yo = move_toward(c.yo, c.yl + (_derive(c) if Gfx.PC and absf(c.yl) < 0.05 else 0.0), dt * (2.1 if c.dep > 0.0 or c.dbl > 0.0 else 1.5) * clampf(c.v / (1.9 if c.dep > 0.0 else 2.4), 0.22 if c.dep > 0.0 else 0.0, 1.0)); c.lv = lerpf(c.get("lv", 0.0), (c.lat + c.yo - l0) / maxf(dt, 0.004), minf(1.0, dt * 5.0))
		if c.kv.length_squared() > 0.25 and far2 < 40000.0: _heurte(c)
		if c.kv != Vector3.ZERO or c.kick != Vector3.ZERO:      # apres un choc : glisse, puis reprend sa place
			c.kick += c.kv * dt; c.kv *= exp(-dt * 3.6); c.kick = c.kick.limit_length(3.0); if c.kv.length() < 0.05: c.kv = Vector3.ZERO; if c.stun <= 0.0: c.kick = c.kick.move_toward(Vector3.ZERO, dt * 0.8); c.ky = move_toward(c.ky, 0.0, dt * 0.1)
		c.fre = 0.28 if c.v < v0 - 0.55 * dt or c.v < 0.25 and tv < 0.4 else maxf(0.0, c.fre - dt)      # feux stop : freinage reel ou arret tenu
		c.clt = move_toward(c.clt, 0.0, dt); c.cl = 3 if c.stun > 1.5 or c.kv.length() > 1.0 else (2 if c.clt > 0.0 else 1) if absf(c.clt) > 0.01 else (2 if c.tsg > 0.0 else 1) if c.turn > 0.42 and left < 32.0 else 0
		c.spin = fposmod(c.spin - c.v * dt / c.r, TAU); c.s += c.v * dt
		if c.h2 >= 0 or c.hn >= 0 and c.hn != c.node:      # l'arriere est sorti du carrefour : on libere la place
			if c.s > c.len + 1.0 and c.hn != c.node: _leave(c)
			elif c.h2 >= 0 and c.s > c.len + 1.0: _drop(c.h2, c); c.h2 = -1
		if c.s >= c.arc[-1] and c.perdu and c.ne == c.e: _out(c); continue
		if c.s >= c.arc[-1]:
			var ex: float = c.s - c.arc[-1]; c.ep = c.e; c.e = c.ne; c.rev = c.nrev; c.ln = c.nl; _plan(c, c.na0); c.s = ex; c.t2 = _fr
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
		if c.e == -1 or c.e == -2 or c.sep: continue
		var d: float = c.pos.distance_squared_to(pp); if d > RD * RD or not _seen(c.pos, pp, sqrt(d)): continue
		var I: Dictionary = Veh.INFO[_base(c.kind)]; if not I.has("seat"): continue
		var k: int = c.drv % mm_drv.size(); if c.urg or c.big: k = [0, 1, 3, 4][c.drv % 4] % mm_drv.size()
		var l := 0 if d < 330.0 and Gfx.HQ else 1; var i: int = n[k][l]; if i >= 16: continue
		n[k][l] = i + 1; mm_drv[k][l].set_instance_transform(i, Transform3D(c.tilt, c.pos + Vector3.UP * c.hz) * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * I.sc), I.seat))
	for k in mm_drv.size(): for l in 2: Gfx.compte(mm_drv[k][l], n[k][l])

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
	var pr := _mm(m, 40, true, true)
	if Gfx.PC:      # de pres, chacun tourne la tete : une couleur par personne porte son regard
		pr.instance_count = 0; pr.use_colors = true; pr.instance_count = 40; var hm := src.get_aabb().end.y; hm = hm if hm > 1.5 and hm < 2.1 else 1.76
		for i in m.get_surface_count(): var t := m.surface_get_material(i).duplicate() as ShaderMaterial; t.set_shader_parameter("cou", hm * 0.845); m.surface_set_material(i, t)
	return [pr, _mm(Geo.simplify(src_simple(m), 0.17), N_PEDS, true, false)]
static func src_simple(m: ArrayMesh) -> ArrayMesh:      # au loin, personne ne tourne la tete
	if not Gfx.PC: return m
	var o: ArrayMesh = m.duplicate(); for i in o.get_surface_count(): var t := o.surface_get_material(i).duplicate() as ShaderMaterial; t.set_shader_parameter("cou", 0.0); o.surface_set_material(i, t)
	return o
## ou il regarde : le joueur qui passe ou klaxonne, son ami, ou simplement autour de lui
func _regard(p: Dictionary, dt: float, near: float, pp: Vector3) -> Vector2:
	var cu := fposmod(p.vr * 91.7, 1.0); var b := Vector2(0.26 * sin(hor * 0.43 + p.vr * 40.0) + 0.12 * sin(hor * 1.13 + p.vr * 17.0), 0.06 * sin(hor * 0.31 + p.vr * 23.0)); var v := Vector3.INF
	if near < 3.5 + 9.0 * cu or klax_t > 0.0 and near < 26.0: v = pp + Vector3.UP * 1.25
	elif p.ami >= 0 and p.ami < peds.size() and sin(hor * 0.37 + p.vr * 11.0) > -0.25 and peds[p.ami].pos.distance_squared_to(p.pos) < 6.0: v = peds[p.ami].pos + Vector3.UP * 1.55
	if v != Vector3.INF:
		var d: Vector3 = v - p.pos; var a := wrapf(atan2(-d.x, -d.z) - p.yaw, -PI, PI); if absf(a) < 2.0: b = Vector2(clampf(a, -1.15, 1.15), clampf(atan2(d.y - 1.55, maxf(0.6, Vector2(d.x, d.z).length())), -0.45, 0.35))
	var r: Vector2 = p.get("rg", Vector2.ZERO); r = r.lerp(b, 1.0 - exp(-dt * 4.5)); p.rg = r; return r
var klax_t := 0.0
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
## terre-plein au milieu d'une avenue, ilot de carrefour : personne n'a de raison d'y marcher
func _ilot(l: Array) -> bool:
	if l.size() > 5: return l[5]
	var P: PackedVector2Array = l[0]; var n := 0; var t := 0
	for k in 10:
		var c: Vector2 = P[k * P.size() / 10]; var B := K.nearest(c); t += 1; if not B.is_empty() and B[4] < K.half(B[0]) * 0.74: n += 1
	l.append(n * 2 >= t); return l[5]
func _new_ped(i: int) -> Dictionary:
	var w := rng.randf() < 0.42; var L: Array = (WOMEN if w else MEN) if Gfx.HQ and ResourceLoader.exists("res://models/peds/m20.res") else (WOMEN_S if w else MEN_S); var k: String = L[rng.randi() % L.size()]
	if not mm_ped.has(k): mm_ped[k] = _ped_type(k)
	return {k = k, n = i, ph = rng.randf(), idle = i % 6 == 0, vr = rng.randf(), pos = Vector3(0, -500, 0), sc = rng.randf_range(0.95, 1.04), d = 1.0 if rng.randf() < 0.5 else -1.0, v = rng.randf_range(1.02, 1.42) * (0.92 if w else 1.0), b = 0, lp = [], s = 0.0, off = 1.0, yaw = 0.0, i = 0,
		et = 0, tp = rng.randf_range(4.0, 40.0), vit = 0.0, va = 0.0, pan = 0.0, m = 0.0, ec = 0.0, ecb = 0.0, esq = Vector2.ZERO, w = 2.0, cap = 0.0, tx = rng.randf_range(0.0, 20.0), x = {}, ami = -1}
func _setup_peds() -> void:
	for i in N_PEDS: peds.append(_new_ped(i))
## point du parcours a l'abscisse s, decale de o vers l'interieur du trottoir
func _sur_loop(p: Dictionary, s: float, o: float) -> Vector2:
	var l: Array = p.lp; var P: PackedVector2Array = l[0]; var S: PackedFloat32Array = l[2]; var n := P.size()
	while S[p.i] > s: p.i = (p.i - 1 + n) % n
	while p.i < n - 1 and S[p.i + 1] <= s: p.i += 1
	if p.i == n - 1 and s < S[n - 1]: p.i = 0
	var a: Vector2 = P[p.i]; var b: Vector2 = P[(p.i + 1) % n]; var u: float = (s - S[p.i]) / maxf(0.01, a.distance_to(b)); return (a + l[1][p.i] * o).lerp(b + l[1][(p.i + 1) % n] * o, u)
func _voie_ped(p: Dictionary) -> void:      # chacun tient sa droite : les deux sens ne se rentrent pas dedans
	var a := minf(0.75, p.w * 0.45); var b := maxf(a, minf(p.w - 0.38, 3.0)); p.off = rng.randf_range(a, lerpf(a, b, 0.42)) if p.d > 0.0 else rng.randf_range(lerpf(a, b, 0.58), b)
	if p.idle: p.off = maxf(0.7, p.w - 0.45)
func _spawn_ped(p: Dictionary, pp: Vector3, r0: float, r1: float) -> bool:
	p.lp = []; p.b = 0; p.pos = Vector3(0, -500, 0); p.x = {}; p.et = 1 if p.idle else 0; p.m = 1.0 if p.idle else 0.0; p.vit = 0.0 if p.idle else p.v; p.esq = Vector2.ZERO; p.ec = 0.0; p.ecb = 0.0; p.ami = -1; var h := city.hillroad
	if not h.vide and h.bb.grow(60.0).has_point(Vector2(pp.x, pp.z)) and rng.randf() < 0.35 and not p.idle:
		var s := rng.randf_range(32.0, h.arc[h.exit_i] - 8.0); var A := h.at(s); var d := Vector2(A[0].x - pp.x, A[0].z - pp.z).length()
		if d > r0 and d < r1: p.b = -1; p.s = s; p.sd = 1.0 if rng.randf() < 0.5 else -1.0; p.pos = A[0]; return true
	var T: Array = city.near_tiles(pp, r1); if T.is_empty(): return false
	for t in 5:
		var q = T[rng.randi() % T.size()]; if q.polys.is_empty(): continue
		var o: Array = q.polys[rng.randi() % q.polys.size()]; if int(o[0]) % 10 == 3 or int(o[0]) % 10 == 1 and rng.randf() < 0.85: continue      # 3 : ilot de giratoire, personne n'y marche
		var l := _loop(o); if l[3] < 24.0 or Gfx.PC and _ilot(l): continue
		var s: float = rng.randf() * l[3]; var i: int = maxi(0, l[2].bsearch(s) - 1); var c: Vector2 = l[0][i].lerp(l[0][(i + 1) % l[0].size()], 0.5); var d := Vector2(c.x - pp.x, c.y - pp.z).length()
		if d < r0 or d > r1: continue
		if r0 > 30.0 and d < 70.0 and view != Vector3.ZERO and (Vector3(c.x, pp.y, c.y) - pp).dot(view) > 0.4 * d: continue
		_place_ped(p, l, s, i)
		if p.idle and not debout.is_empty(): _pose_ped(p); if debout.any(func(h_): return h_.distance_squared_to(p.pos) < 2.6): p.lp = []; p.pos = Vector3(0, -500, 0); continue      # deja quelqu'un a cet endroit
		if p.n % 6 in [0, 2] and p.n + 1 < peds.size():      # deux amis : ils bavardent face a face, ou marchent cote a cote
			var a: Dictionary = peds[p.n + 1]; if a.pos.y < -400.0 or Vector2(a.pos.x - pp.x, a.pos.z - pp.z).length() > r1:
				_place_ped(a, l, fposmod(p.s + (0.95 if p.idle else 0.0), l[3]), p.i); a.b = 0; a.x = {}; a.et = p.et; a.m = p.m; a.d = p.d; a.vit = p.vit; a.esq = Vector2.ZERO; a.ec = 0.0; a.ecb = 0.0; a.ami = p.n; p.ami = a.n
				if p.idle: a.off = p.off; a.cap = 1.0; p.cap = -1.0
				else: p.off = clampf(p.off, 0.75, maxf(0.75, p.w - 0.9)); a.off = minf(p.off + 0.62, p.w - 0.3)
				_pose_ped(a)
		_pose_ped(p); return true
	return false
func _place_ped(p: Dictionary, l: Array, s: float, i: int) -> void: p.lp = l; p.s = s; p.i = i; p.w = l[4] if l[4] > 0.5 else 1.6; p.cap = 0.0; p.tp = rng.randf_range(6.0, 45.0); _voie_ped(p)
func _pose_ped(p: Dictionary) -> void:
	var q := _sur_loop(p, p.s, p.off); var q2 := _sur_loop(p, fposmod(p.s + p.d * 0.5, p.lp[3]), p.off); p.pos = Vector3(q.x, maxf(K.height(q.x, q.y), -1.0) + City.CURB, q.y); var e := q2 - q; p.yaw = atan2(-e.x, -e.y)
	if p.et == 1: p.yaw += (0.0 if p.cap > 0.0 else PI) if p.ami >= 0 and p.cap != 0.0 and p.d < 0.0 else (PI if p.cap > 0.0 else 0.0) if p.ami >= 0 and p.cap != 0.0 else rng.randf_range(1.0, 2.1)
	p.s = fposmod(p.s + (0.0 if p.et == 1 else p.d * 0.9), p.lp[3])
var _pn := {}; var _pcell := {}
func _put_ped(p: Dictionary, dt: float, near: float, pp: Vector3) -> void:
	p.ph = fposmod(p.ph + dt * p.va / STRIDE / p.sc / (1.0 + 0.35 * smoothstep(1.8, 3.6, p.va)), 1.0); p.m = move_toward(p.m, 1.0 if p.va < 0.18 else 0.0, dt * 3.4)      # le pas suit la vitesse reelle : aucun pied ne glisse
	if Gfx.PC and dt > 0.0:
		var u := 1.0 - exp(-dt * 7.0); var va0: float = p.get("va0", 0.0); var y0: float = p.get("yaw0", p.yaw); p.la = lerpf(p.get("la", 0.0), clampf((p.va - va0) / dt * 0.06, -0.15, 0.17) + 0.016 * p.va, u); p.lr = lerpf(p.get("lr", 0.0), clampf(wrapf(p.yaw - y0, -PI, PI) / dt * p.va / 9.81, -0.15, 0.15), u); p.va0 = p.va; p.yaw0 = p.yaw
	if near > (170.0 if Gfx.PC else 80.0) or not _seen(p.pos, pp, near): return
	if not _pn.has(p.k): _pn[p.k] = [0, 0]
	var l := 0 if near < (32.0 if Gfx.PC else 12.0) and _pn[p.k][0] < 40 else 1; var mm: MultiMesh = mm_ped[p.k][l]; var i: int = _pn[p.k][l]; _pn[p.k][l] = i + 1
	mm.set_instance_transform(i, Transform3D((Basis(Vector3.UP, p.yaw) * (Basis(Vector3.RIGHT, -p.la) * Basis(Vector3.BACK, p.lr) if p.has("la") else Basis.IDENTITY)).scaled(Vector3.ONE * p.sc), p.pos)); mm.set_instance_custom_data(i, Color(p.ph, p.m, p.vr, fposmod(hor * 0.083 + p.vr * 7.0, 1.0)))
	if l == 0 and mm.use_colors: var rg_ := _regard(p, dt, near, pp); mm.set_instance_color(i, Color(0.5 + rg_.x * 0.3, 0.5 + rg_.y * 0.5, 0.0, 1.0))
## passage pieton a portee de pas : l'autre rive doit avoir un trottoir ou continuer
func _cherche_passage(p: Dictionary, near: Array) -> void:
	var z := Vector2(p.pos.x, p.pos.z)
	for w in near:
		if w[0].distance_squared_to(z) > 196.0: continue
		var r: Vector2 = Vector2(-w[1].y, w[1].x) * (float(w[2]) + 0.55)
		for sg in [1.0, -1.0]:
			var A: Vector2 = w[0] + r * sg; if A.distance_to(z) > 2.7: continue
			var B: Vector2 = w[0] - r * sg; var best := []; var bd := 2.6
			for T in city.near_tiles(Vector3(B.x, 0, B.y), 6.0):
				for o in T.polys:
					if int(o[0]) % 10 in [1, 3]: continue
					var Q: PackedVector2Array = o[1]; if Q.size() < 3 or absf(Q[0].x - B.x) + absf(Q[0].y - B.y) > 420.0: continue
					for i in Q.size(): var c := Geometry2D.get_closest_point_to_segment(B, Q[i], Q[(i + 1) % Q.size()]); var d := c.distance_to(B); if d < bd: bd = d; best = [o, i, c]
			p.tx = 25.0; if best.is_empty(): return
			var l := _loop(best[0]); if l[3] < 24.0 or Gfx.PC and _ilot(l): return      # on traverse pour aller quelque part, pas pour rester sur l'ilot
			var arm: int = city.sig_arm.get(w[5], -1) if K.feux.has(w[4]) else -1
			p.x = {a = A, b = B, k = w[5], n = w[4], g = arm, c = w[0], d = w[1], h = w[2], l = l, i = best[1], s = l[2][best[1]] + l[0][best[1]].distance_to(best[2]), t = 0.0}; p.et = 2; return
func _peut_traverser(p: Dictionary, pp: Vector3, pv: float) -> bool:
	var x: Dictionary = p.x
	if x.g >= 0 and not (City.phase(x.n, x.g, hor) == 2 and City.phase(x.n, x.g, hor - 2.2) != 2): return false      # au feu : on part au debut du rouge des voitures
	var c := Vector3(x.c.x, p.pos.y, x.c.y)
	for o in _near(c):
		if o.e < 0: continue
		var v: Vector3 = c - o.pos; var f: float = v.dot(o.dir); if absf(v.cross(o.dir).y) < x.h + 1.0 and f > -o.hl - 1.5 and f < o.hl + 2.2 + (o.v * 3.2 if x.g < 0 else o.v * 1.0): return false
	var m := c - pp; return pv < 1.0 or m.dot(pfw) < 0.0 or m.length() > 10.0 + pv * 5.0
func _tick_peds(dt: float, pp: Vector3, pv: float) -> void:
	klax_t = maxf(0.0, klax_t - dt); _pn.clear(); var sp := 0; var lim := 125.0 if Gfx.PC else 95.0; var pas: Array = []; if _fr % 4 == 0: pas = chau.voisins(pp, 110.0)
	_pcell.clear()
	for p in peds:
		if p.pos.y < -400.0: continue
		var k := Vector2i(floori(p.pos.x / 3.0), floori(p.pos.z / 3.0))
		if _pcell.has(k): _pcell[k].append(p)
		else: _pcell[k] = [p]
	for z: Vector3 in debout:      # habitants des missions et pilote a pied : contournes comme un passant arrete
		if Vector2(z.x - pp.x, z.z - pp.z).length() > 90.0: continue
		var k := Vector2i(floori(z.x / 3.0), floori(z.z / 3.0)); var q := {n = -1, pos = z, vit = 0.0, yaw = 0.0, fixe = true}
		if _pcell.has(k): _pcell[k].append(q)
		else: _pcell[k] = [q]
	var mf := Vector2(pfw.x, pfw.z)
	for j in peds.size():
		var p = peds[j]; if p.et == 9: continue      # renverse : il est joue par un vrai squelette (renverse.gd)
		var near: float = Vector2(p.pos.x - pp.x, p.pos.z - pp.z).length()
		if j >= int(peds.size() * passants) and p.pos.y > -400.0 and (near > 75.0 or near > 28.0 and (view == Vector3.ZERO or (p.pos - pp).dot(view) < 0.0)): p.pos = Vector3(0, -500, 0); p.lp = []; p.b = 0; continue      # il est rentre chez lui, hors de vue
		if near > lim or (p.b == 0 and p.lp.is_empty()):
			if j >= int(peds.size() * passants):
				if p.pos.y > -400.0: p.pos = Vector3(0, -500, 0); p.lp = []; p.b = 0
				continue
			if sp >= 2 or (_fr + j) % 5 != 0: continue
			sp += 1
			if not _spawn_ped(p, pp, 45.0, lim - 5.0): continue
		if p.b < 0:
			var h := city.hillroad; p.vit = p.v; p.s += p.v * p.d * dt
			if p.s < 30.0 or p.s > h.arc[h.exit_i] - 6.0: p.d = -p.d; p.s = clampf(p.s, 30.0, h.arc[h.exit_i] - 6.0)
			var A := h.at(p.s); p.pos = A[0] + A[1] * p.sd * (h.width(A[3]) + 0.95) + Vector3.UP * City.CURB; var y2 := atan2(-A[2].x * p.d, -A[2].z * p.d); p.yaw = lerp_angle(p.yaw, y2, minf(1.0, dt * 6.0) if dt > 0.0 else 1.0)
			_put_ped(p, dt, near, pp); continue
		var z: Vector2 = Vector2(p.pos.x, p.pos.z) - p.esq; var va := 0.0; var cible := z; var cap := INF; var haut := City.CURB
		# --- ce qu'il fait : marcher, s'arreter un moment, attendre au passage, traverser
		p.tp -= dt; p.tx -= dt
		if p.et == 1 and not p.idle and p.tp <= 0.0: p.et = 0; p.tp = rng.randf_range(14.0, 70.0)
		elif p.et == 0 and p.tp <= 0.0:
			p.tp = rng.randf_range(14.0, 70.0); if p.ami < 0 and rng.randf() < 0.4: p.et = 1; p.tp = rng.randf_range(3.0, 11.0); p.cap = p.yaw + rng.randf_range(-1.7, 1.7)
		if p.et == 0 and p.tx <= 0.0 and not pas.is_empty() and near < 100.0: p.tx = 0.6; if rng.randf() < 0.5: _cherche_passage(p, pas)
		if p.pan > 0.0: p.pan -= dt
		match p.et:
			0:
				va = p.v * (2.7 if p.pan > 0.0 else 1.0); var o: float = clampf(p.off + p.ec, 0.35, maxf(0.35, p.w - 0.25)); cible = _sur_loop(p, p.s, o)
			2:
				p.x.t += dt; cap = atan2(-(p.x.b.x - z.x), -(p.x.b.y - z.y)); cible = p.x.a; va = 0.8 if z.distance_to(cible) > 0.35 else 0.0
				if p.x.g < 0 and p.x.t > 3.5: chau.pris[p.x.k] = _fr      # il s'avance au bord : les voitures le laissent passer
				if (_fr + j) % 5 == 0 and _peut_traverser(p, pp, pv): p.et = 3
				elif p.x.t > 26.0: p.et = 0; p.x = {}; p.tx = 30.0
			3:
				chau.pris[p.x.k] = _fr; va = p.v * 1.50; cible = p.x.b; var lt: float = absf((z - p.x.c).cross(p.x.d)); haut = City.CURB * smoothstep(p.x.h - 0.1, p.x.h + 0.35, lt)
				if z.distance_to(cible) < 0.6: p.lp = p.x.l; p.i = p.x.i; p.s = fposmod(p.x.s, p.lp[3]); p.w = p.lp[4] if p.lp[4] > 0.5 else 1.6; p.et = 0; p.x = {}; p.d = 1.0 if rng.randf() < 0.5 else -1.0; p.tx = 40.0; p.ami = -1; _voie_ped(p)
		# --- les autres : on ralentit derriere, on s'ecarte devant quelqu'un d'arrete ou qui vient en face
		if p.et in [0, 3] and near < 90.0 and (_fr + j) % 3 == 0:
			var f2 := Vector2(-sin(p.yaw), -cos(p.yaw)); var r2 := Vector2(-f2.y, f2.x); p.ecb = 0.0; p.frein = 1.0; var kc := Vector2i(floori(p.pos.x / 3.0), floori(p.pos.z / 3.0))
			for a in range(-1, 2):
				for b in range(-1, 2):
					for q in _pcell.get(kc + Vector2i(a, b), []):
						if q.n == p.n or q.n == p.ami: continue
						var v := Vector2(q.pos.x - p.pos.x, q.pos.z - p.pos.z); var f := v.dot(f2); var s := v.dot(r2); if f < 0.05 or f > 2.4 or absf(s) > 0.62: continue
						if q.vit > 0.3 and cos(q.yaw - p.yaw) > 0.5: p.frein = minf(p.frein, clampf((f - 0.5) * 0.9, 0.1, 1.0) if q.vit < p.v else 1.0)
						else: p.ecb = -signf(s if s != 0.0 else 1.0) * (0.70 - absf(s)) * p.d * signf(p.lp[1][p.i].dot(r2) * p.d if p.lp.size() > 1 else 1.0)
		p.ec = move_toward(p.ec, p.ecb, dt * 0.8); va *= float(p.get("frein", 1.0)) if p.et == 0 else 1.0      # en traversant, personne ne s'arrete
		# --- la moto arrive droit sur lui : il saute de cote
		var m: Vector2 = z + p.esq - Vector2(pp.x, pp.z); var mfw := m.dot(mf); var ms := m.dot(Vector2(-mf.y, mf.x)); var peur := pv > 2.0 and mfw > -0.8 - gab.y and mfw < 2.5 + gab.y + pv * 0.75 and absf(ms) < 1.35 + gab.x
		if peur: p.esq += Vector2(-mf.y, mf.x) * (1.0 if ms >= 0.0 else -1.0) * dt * 4.3; p.esq = p.esq.limit_length(1.9)
		else: p.esq = p.esq.move_toward(Vector2.ZERO, dt * 0.55)
		if near < 90.0 and not debout.is_empty():      # jamais l'un dans l'autre : il glisse sur le cote
			for h_: Vector3 in debout:
				var e := Vector2(p.pos.x - h_.x, p.pos.z - h_.z); var l_ := e.length(); if l_ > 0.72 or absf(h_.y - p.pos.y) > 1.6: continue
				var n_ := e / l_ if l_ > 0.05 else Vector2(-sin(p.yaw + PI * 0.5), -cos(p.yaw + PI * 0.5)); p.esq = (p.esq + n_ * minf(0.72 - l_ + dt * 0.6, dt * 2.6)).limit_length(1.9)
		if (near < 0.75 if gab == Vector2.ZERO else absf(mfw) < 1.15 + gab.y and absf(ms) < 0.55 + gab.x) and absf(p.pos.y - pp.y) < 1.5 and pv > 0.6: touche_p.emit(p, m)
		# --- le pas : il va vers le point vise, le corps tourne avant de changer de direction
		var to := cible - z; var L := to.length(); p.vit = move_toward(p.vit, va if L > 0.03 else 0.0, dt * (2.6 if p.pan <= 0.0 else 7.0)); var pas_ := minf(p.vit * dt, L)
		if p.et == 0: p.s = fposmod(p.s + p.d * p.vit * dt * (1.35 if L < 0.75 else 1.0 if L < 1.1 else 0.45), p.lp[3])
		if L > 0.001: z += to / L * pas_
		var y1: float = cap if cap != INF and va < 0.1 else p.cap if p.et == 1 and not p.idle else p.yaw if p.et == 1 or L < 0.05 else atan2(-to.x, -to.y)
		z += p.esq; var dz := z - Vector2(p.pos.x, p.pos.z); if dt > 0.0: p.va = lerpf(p.va, minf(dz.length() / dt, 5.5), 1.0 - exp(-dt * 12.0))
		if peur and dz.length() > dt * 1.2: y1 = atan2(-dz.x, -dz.y)      # il court vraiment dans le sens ou il s'ecarte
		p.yaw += clampf(wrapf(y1 - p.yaw, -PI, PI) * (7.0 if not peur else 12.0), -3.4 - 6.0 * float(peur or p.pan > 0.0), 3.4 + 6.0 * float(peur or p.pan > 0.0)) * dt
		p.pos = Vector3(z.x, maxf(K.height(z.x, z.y), -1.0) + haut, z.y); _put_ped(p, dt, near, pp)
	for k in mm_ped:
		for l in 2: Gfx.compte(mm_ped[k][l], _pn[k][l] if _pn.has(k) else 0)
## un accident : les plus proches s'ecartent en courant, les autres s'arretent et regardent
func accident(o: Vector3) -> void:
	for p in peds:
		if not p.et in [0, 1] or p.lp.is_empty(): continue
		var d := Vector2(p.pos.x - o.x, p.pos.z - o.z); var L := d.length(); if L > 26.0 or absf(p.pos.y - o.y) > 4.0: continue
		if L < 5.0 and p.et == 0:
			var q := _sur_loop(p, fposmod(p.s + 1.0, p.lp[3]), p.off) - Vector2(p.pos.x, p.pos.z); p.pan = rng.randf_range(1.6, 3.0); p.d = 1.0 if q.dot(d) > 0.0 else -1.0
		elif rng.randf() < 0.8: p.et = 1; p.tp = rng.randf_range(6.0, 15.0); p.cap = atan2(d.x, d.y) if not p.idle else p.cap; if p.idle: p.yaw = atan2(d.x, d.y)
var gab := Vector2.ZERO      # encombrement du joueur en plus d'une moto : demi-largeur, demi-longueur (voiture)
var affluence := 1.0; var passants := 1.0      # part des voitures et des pietons dehors a cette heure (temps.gd)
var scene := false      # le joueur est arrete dans une scene de mission : les voitures attendent a distance, aucune ne force le passage
var a_terre := false      # le pilote ou sa moto sont couches sur la chaussee : aucune voiture ne force le passage
var gens: Array = []      # pilote a pied, passants a terre
var debout: Array = []      # habitants des missions et pilote a pied : aucun passant ne les traverse
signal touche_p(p: Dictionary, m: Vector2)
