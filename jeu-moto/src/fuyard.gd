class_name Fuyard
extends Node3D
## Ce que l'on suit a moto : le mouton echappe, ou Anis qui court. Il avance le long d'un vrai trajet du plan, s'arrete, repart, et finit par se laisser rejoindre.
var h: Node; var L := PackedVector2Array(); var i := 0; var u := 0.0; var fait := 0.0; var pause := 0.0; var allure := 5.0; var pattes: Array = []; var tete: Node3D; var pnj: Pnj = null; var t := 0.0; var fini := false; var rng := RandomNumberGenerator.new()
func prepare(H: Node, genre: String, a: Vector3, longueur: float) -> void:
	h = H; rng.seed = 5; var K: Carte = H.K; var best := PackedVector2Array(); var bl := 0.0
	for q in H.city.places:      # une destination a bonne distance, dans le secteur
		var d: float = q.pos.distance_to(a); if d < longueur * 0.5 or d > longueur * 1.4: continue
		var R: PackedVector2Array = K.route(Vector2(a.x, a.z), Vector2(q.pos.x, q.pos.z), Vector2.ZERO, a.y); var s := 0.0; for k in R.size() - 1: s += R[k].distance_to(R[k + 1])
		if best.is_empty() or absf(s - longueur) < absf(bl - longueur): best = R; bl = s
	L = best; position = Vector3(L[0].x, 0, L[0].y) if L.size() > 1 else a; allure = 5.2 if genre == "mouton" else 2.7
	if genre == "mouton": add_child(mouton(pattes)); tete = null
	else: pnj = Pnj.new(); add_child(pnj); pnj.pose(H.city, "anis", position, 0.0); pnj.position = Vector3.ZERO
	_pose()
static func mouton(P: Array) -> Node3D:      # corps de laine, tete sombre, quatre pattes articulees
	var n := Node3D.new(); var laine := StandardMaterial3D.new(); laine.albedo_color = Color(0.78, 0.74, 0.66); laine.roughness = 1.0; laine.normal_enabled = true; laine.normal_texture = City.tx("cloth_n"); laine.normal_scale = 1.6; laine.uv1_scale = Vector3(5, 5, 5); laine.rim_enabled = true; laine.rim = 0.35; var peau := StandardMaterial3D.new(); peau.albedo_color = Color(0.11, 0.09, 0.08); peau.roughness = 0.85
	var boule := func(p: Vector3, r: Vector3, m: Material, o: Node3D, rx := 0.0): var s := SphereMesh.new(); s.radius = 0.5; s.height = 1.0; s.radial_segments = 20; s.rings = 12; var mi := MeshInstance3D.new(); mi.mesh = s; mi.material_override = m; mi.transform = Transform3D(Basis(Vector3.RIGHT, rx) * Basis.from_scale(r * 2.0), p); o.add_child(mi)
	boule.call(Vector3(0, 0.62, 0.02), Vector3(0.25, 0.25, 0.42), laine, n); boule.call(Vector3(0, 0.70, -0.30), Vector3(0.19, 0.20, 0.20), laine, n); boule.call(Vector3(0, 0.66, 0.36), Vector3(0.21, 0.22, 0.20), laine, n); boule.call(Vector3(0, 0.60, 0.56), Vector3(0.05, 0.09, 0.06), laine, n)
	boule.call(Vector3(0, 0.86, -0.55), Vector3(0.085, 0.10, 0.17), peau, n, 0.35); boule.call(Vector3(0, 0.95, -0.45), Vector3(0.10, 0.07, 0.09), laine, n)
	for s in [-1.0, 1.0]: boule.call(Vector3(0.13 * s, 0.91, -0.46), Vector3(0.075, 0.022, 0.04), peau, n)
	for q in [[-0.13, -0.26], [0.13, -0.26], [-0.13, 0.30], [0.13, 0.30]]:
		var p := Node3D.new(); p.position = Vector3(q[0], 0.46, q[1]); n.add_child(p); P.append(p); var c := CylinderMesh.new(); c.top_radius = 0.036; c.bottom_radius = 0.022; c.height = 0.44; var mi := MeshInstance3D.new(); mi.mesh = c; mi.material_override = peau; mi.position = Vector3(0, -0.23, 0); p.add_child(mi)
	return n
func _pose() -> void:
	if L.size() < 2: return
	var a := L[i]; var b := L[mini(i + 1, L.size() - 1)]; var d := (b - a).normalized() if a != b else Vector2.UP; var r := Vector2(-d.y, d.x) * 1.5; var q := a + d * u + r; position = Vector3(q.x, h.city.base_y(Vector3(q.x, position.y + 0.6, q.y)), q.y); rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.y), 0.2)
func tick(dt: float, pres: float) -> void:
	t += dt; var v := 0.0
	if not fini and L.size() > 1:
		if pause > 0.0: pause = 0.0 if pres < 12.0 else pause - dt
		else: v = allure * (1.35 if pres < 14.0 and pnj == null else 1.0) * (0.75 + 0.25 * sin(t * 0.7))
		if v > 0.0 and pnj == null and pres > 16.0 and rng.randf() < dt * 0.05: pause = 2.5
		var s := v * dt; fait += s; u += s
		while i < L.size() - 2 and u > L[i].distance_to(L[i + 1]): u -= L[i].distance_to(L[i + 1]); i += 1
		if i >= L.size() - 2 and u >= L[i].distance_to(L[i + 1]) - 3.0: fini = true
		_pose()
	for k in pattes.size(): pattes[k].rotation.x = sin(t * (14.0 if v > 3.0 else 9.0) + (PI if k in [1, 2] else 0.0)) * 0.7 * clampf(v / 3.0, 0.0, 1.0)
	if pnj != null and pnj.a != null: pnj.a.anime(dt, v)
