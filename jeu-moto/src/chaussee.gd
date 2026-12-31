class_name Chaussee
extends Node3D
## Etat des rues : ralentisseurs, nids-de-poule, gravier, plaques, rustines. Chaque rue tire toujours les memes defauts (graine = numero de rue).
## Le relief est partage par la moto (chaque roue), les voitures (chaque essieu) et le decor : ce qui se voit se sent.
const BOSSE := 0; const TROU := 1; const GRAVIER := 2; const PLAQUE := 3; const RUSTINE := 4
const HAUT := 0.068; const DEMI := 0.95      # ralentisseur : hauteur, demi-longueur
var city: City; var K: Carte
var rues := {}        # rue -> liste [genre, point, sens, demi-long, demi-large, abscisse, teinte]
var bosses := {}      # rue -> abscisses des ralentisseurs, depuis le debut de la rue
var passages := {}    # rue -> [[centre, sens, demi-largeur, abscisse, carrefour, cle]]
var cases := {}       # carre de 8 m -> defauts qui ont un relief ou une adherence
var pris := {}        # cle de passage -> image ou un pieton etait dessus
var mm_b: MultiMesh; var mm_d: MultiMesh; var der := Vector3.INF; var t := 0.0
func setup(c: City) -> void:
	city = c; K = c.K
	var g := Geo.new(); var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 0.82; m.metallic_specular = 0.35; m.normal_enabled = true; m.normal_texture = City.tx("asphalt_n"); m.uv1_scale = Vector3(6, 1, 1)
	var n := 8
	for i in n:      # profil en long, bandes jaunes et noires en travers
		var a := -DEMI + 2.0 * DEMI * i / n; var b := -DEMI + 2.0 * DEMI * (i + 1) / n; var ya := _prof(a) + 0.004; var yb := _prof(b) + 0.004
		for k in 10: var x0 := -1.0 + k * 0.2; g.quad(m, Vector3(x0, ya, -a), Vector3(x0 + 0.2, ya, -a), Vector3(x0 + 0.2, yb, -b), Vector3(x0, yb, -b), Rect2(x0, a, 0.2, b - a), Color(0.62, 0.42, 0.04) if (k + (1 if i in [0, n - 1] else 0)) % 2 == 0 and i > 0 and i < n - 1 else Color(0.045, 0.045, 0.048))
	mm_b = _mm(g.mesh(), 60, false)
	var q := QuadMesh.new(); q.size = Vector2(2, 2); q.orientation = PlaneMesh.FACE_Y; var s := ShaderMaterial.new(); s.shader = load("res://shaders/chaussee.gdshader"); s.render_priority = -1; s.set_shader_parameter("tex", City.tx("chaussee")); s.set_shader_parameter("rel", City.tx("chaussee_n")); q.material = s; mm_d = _mm(q, 420, true)
func _mm(mesh: Mesh, n: int, custom: bool) -> MultiMesh:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = custom; mm.mesh = mesh; mm.instance_count = n; mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.custom_aabb = AABB(Vector3(-6000, -20, -4000), Vector3(12500, 260, 8000)); mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi); return mm
static func _prof(x: float) -> float: var c := cos(clampf(x / DEMI, -1.0, 1.0) * PI * 0.5); return HAUT * c * c
func _degre(n: int) -> int: return K.adj[n].size()
func _large(n: int) -> float:
	var r := 0.0
	for x in K.adj[n]: r = maxf(r, K.half(x))
	return r
func _point(P: PackedVector2Array, s: float) -> Array:
	for i in P.size() - 1:
		var l := P[i].distance_to(P[i + 1]); if s <= l or i == P.size() - 2: return [P[i].lerp(P[i + 1], clampf(s / maxf(l, 0.01), 0.0, 1.0)), (P[i + 1] - P[i]).normalized()]
		s -= l
	return [P[0], Vector2.RIGHT]
func rue(e: int) -> void:      # tirage d'une rue, fait une seule fois, a l'approche du joueur
	if rues.has(e): return
	var L := []; rues[e] = L; var ty := K.etype(e); var l := K.elen[e]; var h := K.half(e); if not ty in [0, 2, 7] or l < 16.0 or Carte.VILLE == 1: return
	var g := RandomNumberGenerator.new(); g.seed = e * 7919 + 17; var P := K.edge_pts(e); var a := K.en[e * 2]; var b := K.en[e * 2 + 1]
	if ty == 2 and l > 34.0:      # passages pietons des avenues, exactement la ou la carte les a peints
		var E := []
		for z in 2:
			var n := a if z == 0 else b; if _degre(n) <= 2: continue
			var s := minf(_large(n) + 3.5, l * 0.4) - 1.2; s = s if z == 0 else l - s; var A := _point(P, s); E.append([A[0], A[1], h, s, n, e * 2 + z])
		if not E.is_empty(): passages[e] = E
	var m0 := 9.0; var occ := []
	if ty == 0 and l > 56.0 and h > 2.0 and g.randf() < 0.42: var s := l * g.randf_range(0.38, 0.62); var A := _point(P, s); _ajoute(L, [BOSSE, A[0], A[1], DEMI, h + 0.05, s, 0.0]); bosses[e] = [s]; occ.append(s)
	var nb := int(l / (62.0 if ty == 0 else 120.0) + g.randf())
	for i in nb:
		if l < 2.0 * m0 + 4.0: break
		var s := g.randf_range(m0, l - m0); if occ.any(func(o): return absf(o - s) < 4.0): continue
		occ.append(s); var A := _point(P, s); var r := Vector2(-A[1].y, A[1].x); var k: int = [TROU, TROU, RUSTINE, RUSTINE, PLAQUE, PLAQUE, GRAVIER][g.randi() % 7]; if ty != 0 and k == GRAVIER: k = PLAQUE
		var v := g.randf_range(-1.0, 1.0) * maxf(0.0, h - 1.0); var z := 0.0; var w := 0.0
		match k:
			TROU: z = g.randf_range(0.34, 0.62); w = z * g.randf_range(0.7, 1.0)
			GRAVIER: z = g.randf_range(1.1, 2.0); w = z * 0.75; v = signf(v) * maxf(0.0, h - 1.0)
			PLAQUE: z = 0.42; w = 0.42
			RUSTINE: z = g.randf_range(0.8, 2.2); w = g.randf_range(0.5, 1.0)
		_ajoute(L, [k, A[0] + r * v, A[1].rotated(g.randf_range(-0.5, 0.5)) if k == TROU else A[1], z, w, s, g.randf()])
func _ajoute(L: Array, q: Array) -> void:
	L.append(q); if q[0] in [PLAQUE, RUSTINE]: return
	var d: Vector2 = q[2]; var r := Vector2(-d.y, d.x); var vu := {}
	for i in range(-3, 4):
		for j in [-1.0, 1.0]: var p: Vector2 = q[1] + r * (q[4] * i / 3.0) + d * (q[3] * j); vu[Vector2i(floori(p.x / 8.0), floori(p.y / 8.0))] = true
	for k in vu:
		if not cases.has(k): cases[k] = []
		cases[k].append(q)
func releve(x: float, z: float) -> float:      # hauteur du defaut sous une roue
	var L = cases.get(Vector2i(floori(x / 8.0), floori(z / 8.0))); if L == null: return 0.0
	var h := 0.0
	for q in L:
		if q[0] == GRAVIER: continue
		var o: Vector2 = Vector2(x, z) - q[1]; var a: float = o.dot(q[2]); var b: float = absf(o.cross(q[2]))
		if q[0] == BOSSE:
			if absf(a) < DEMI and b < q[4]: h = maxf(h, _prof(a))
		else:
			var u := pow(a / (q[3] * 0.55), 2.0) + pow(b / (q[4] * 0.55), 2.0); if u < 1.0: h = minf(h, -0.055 * (1.0 - u * u))
	return h
func gravier(x: float, z: float) -> bool:
	var L = cases.get(Vector2i(floori(x / 8.0), floori(z / 8.0))); if L == null: return false
	for q in L: if q[0] == GRAVIER: var o: Vector2 = Vector2(x, z) - q[1]; if absf(o.dot(q[2])) < q[3] * 0.75 and absf(o.cross(q[2])) < q[4] * 0.75: return true
	return false
func tick(dt: float, p: Vector3) -> void:
	t -= dt; if t > 0.0 and der.distance_squared_to(p) < 2500.0: return
	t = 0.4; if der.distance_squared_to(p) < 400.0: return
	der = p; var vu := {}; var nb := 0; var nd := 0; var cx := floori(p.x / 64.0); var cz := floori(p.z / 64.0)
	for i in range(cx - 2, cx + 3): for j in range(cz - 2, cz + 3): for e in K.grid.get(i * 100000 + j, PackedInt32Array()): vu[e] = true
	for e in vu:
		rue(e)
		for q in rues[e]:
			if q[1].distance_squared_to(Vector2(p.x, p.z)) > 14400.0: continue
			var d: Vector2 = q[2]; var r := Vector2(-d.y, d.x); var y := _y(q[1]); var f := Vector3(d.x * 2.0, _y(q[1] + d) - _y(q[1] - d), d.y * 2.0).normalized(); var x := Vector3(r.x * 2.0, _y(q[1] + r) - _y(q[1] - r), r.y * 2.0).normalized(); var up := x.cross(f).normalized(); if up.y < 0.0: up = -up
			var o := Vector3(q[1].x, y, q[1].y)
			if q[0] == BOSSE:
				if nb < mm_b.instance_count: mm_b.set_instance_transform(nb, Transform3D(Basis(x * q[4], up, -f), o + up * 0.004)); nb += 1
			elif nd < mm_d.instance_count: mm_d.set_instance_transform(nd, Transform3D(Basis(x * q[4], up, -f * q[3]), o + up * 0.008)); mm_d.set_instance_custom_data(nd, Color(float(int(q[0]) - 1), q[6], 0, 0)); nd += 1
	mm_b.visible_instance_count = nb; mm_d.visible_instance_count = nd
func _y(p: Vector2) -> float: return maxf(K.height(p.x, p.y), -1.0)
func voisins(p: Vector3, r: float) -> Array:      # passages pietons autour d'un point
	var o := []; var cx := floori(p.x / 64.0); var cz := floori(p.z / 64.0); var vu := {}
	for i in range(cx - 2, cx + 3): for j in range(cz - 2, cz + 3): for e in K.grid.get(i * 100000 + j, PackedInt32Array()): if passages.has(e) and not vu.has(e): vu[e] = true; for q in passages[e]: if q[0].distance_to(Vector2(p.x, p.z)) < r: o.append(q)
	return o
