class_name Places
extends Node3D
## Giratoires d'Alger : panneaux « cédez le passage » et « sens giratoire » a chaque entree, fleches sur l'ilot, et controle du sens de circulation.
## Trace, bordures, plantations et marquages viennent de tools/carte (retouches.py puis ecrire.py) ; l'emplacement des panneaux est dans reseau.bin (ronds).
var g: Node; var K: Carte; var ronds: Array = []
func setup(jeu: Node) -> void:
	g = jeu; K = g.K; ronds = K.J.get("ronds", []); if ronds.is_empty(): return
	var m := StandardMaterial3D.new(); m.albedo_texture = load("res://carte/panneaux.png"); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; m.alpha_scissor_threshold = 0.5; m.roughness = 0.42; m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC; m.cull_mode = BaseMaterial3D.CULL_BACK
	var gr := Color(0.42, 0.43, 0.44); var a := Geo.new(); a.tube(g.city.M.metal, Vector3.ZERO, Vector3(0, 3.1, 0), 0.036, 0.036, 8, gr); _plaque(a, m, 0, 2.62, 0.44); _plaque(a, m, 1, 1.82, 0.34)
	var b := Geo.new(); for x in [-0.42, 0.42]: b.tube(g.city.M.metal, Vector3(x, 0, -0.03), Vector3(x, 1.0, -0.03), 0.026, 0.026, 6, gr)
	_plaque(b, m, 2, 0.78, 0.62); var zones := {}
	for r in ronds:
		for p in r.get("p", []): _ajoute(zones, 0, Vector2(p[0], p[1]), Vector2(p[2], p[3]))
		for q in r.b: var d := Vector2(cos(float(q[0])), -sin(float(q[0]))); var z_ := Vector2(r.c[0], r.c[1]) + d * (float(r.r) - float(r.h) - 0.75); _ajoute(zones, 1, z_, d); for x_: float in [-0.42, 0.0, 0.42]: g.city.rond_ajoute(z_ + Vector2(-d.y, d.x) * x_, 0.22)      # le panneau bleu est solide
	for z in zones:
		for k in 2: if not zones[z][k].is_empty(): g.city.mm_node(self, [a.mesh(), b.mesh()][k], zones[z][k], false, false, AABB(Vector3(z.x * 320.0 - 10, -2, z.y * 320.0 - 10), Vector3(340, 240, 340)), true, 260.0)
func _ajoute(zones: Dictionary, k: int, p: Vector2, d: Vector2) -> void:      # d : vers le conducteur
	var z := Vector2i(floori(p.x / 320.0), floori(p.y / 320.0)); if not zones.has(z): zones[z] = [PackedFloat32Array(), PackedFloat32Array()]
	var n := Vector3(d.x, 0, d.y).normalized(); var r := Vector3.UP.cross(n); zones[z][k].append_array([r.x, 0.0, n.x, p.x, 0.0, 1.0, 0.0, K.height(p.x, p.y) + City.CURB, r.z, 0.0, n.z, p.y])
func _plaque(o: Geo, m: Material, c: int, y: float, s: float) -> void:      # face au conducteur, dos en tole grise
	o.quad(m, Vector3(-s, y - s, 0.045), Vector3(s, y - s, 0.045), Vector3(s, y + s, 0.045), Vector3(-s, y + s, 0.045), Rect2(c / 3.0, 0, 1 / 3.0, 1))
	var z: Vector3 = [Vector3(s * 0.56, s * 0.50, 0.2 * s), Vector3(s, s * 0.70, 0.0), Vector3(s * 1.8, s * 0.88, 0.0)][c]; o.box(g.city.M.metal, Vector3(0, y + z.z, 0.018), Vector3(z.x, z.y, 0.03), Color(0.36, 0.37, 0.38))

## prendre un giratoire ou une rue a l'envers : avertissement, puis la patrouille qui le voit l'arrete
var ct := 0.0; var dit := 0.0; var fautes := 0
func tick(dt: float) -> void:
	dit = maxf(0.0, dit - dt); var e := -1; var v: float = absf(g.bike.v)
	if v > 2.5 and g.bike.fall <= 0.0 and g.vis == null and g.garde.chase.is_empty():
		var p := Vector2(g.bike.position.x, g.bike.position.z)
		for r in ronds:
			var c := Vector2(r.c[0], r.c[1]); var L := p.distance_to(c)
			if absf(L - float(r.r)) < float(r.h): var f: Vector3 = g.bike.vel_dir(); var u := (p - c) / L; if Vector2(u.y, -u.x).dot(Vector2(f.x, f.z)) < -0.72: e = 1
	ct = ct + dt if e > 0 else maxf(0.0, ct - dt * 2.0)
	if ct > 0.7 and dit <= 0.0: dit = 5.0; g.hud.say("راك معاكس الاتجاه! الدوّار من اليمين", Color(1, 0.55, 0.4), 2.6)
	if ct > 1.8 and g.life.cars.any(func(c): return c.kind in ["police", "patrol", "gend", "bri"] and c.pos.distance_to(g.bike.position) < 70.0): ct = 0.0; fautes += 1; g.garde.motif = "دخلت الدوّار معاكس الاتجاه"; g.garde.poursuite(1, 300)
