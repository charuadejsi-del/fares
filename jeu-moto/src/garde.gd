class_name Garde
extends Node3D
## Securite routiere : radars fixes, amendes, barrages tenus par des agents, poursuites.
## La police ne sort que pour une raison : un radar declenche ou un barrage force.
var game: Node; var city: City; var life: Life; var K: Carte; var bike: Bike
var radars: Array = []      # {pos, dir, lim, n (noeud), lens, t}
var posts: Array = []       # barrages : {pos (ligne d'arret), dir, r, e, rev, ln, kind, ag (agents), t, ordre, att, fait}
var rng := RandomNumberGenerator.new()
var pap: Papiers; var amendes := 0; var total := 0; var kmh := 0.0

func setup(g: Node) -> void:
	game = g; city = g.city; life = g.life; K = city.K; bike = g.bike; life.garde = self; rng.seed = 7
	pap = Papiers.new(); add_child(pap); pap.setup(self); _agents(); _radars(); _posts()
	flash = OmniLight3D.new(); flash.omni_range = 34.0; flash.light_energy = 0.0; flash.visible = false; flash.shadow_enabled = false; add_child(flash)

## vitesse permise : grandes voies 140, ville 80, petites rues 60
func limite(e: int) -> int:
	if Carte.VILLE == 1: return K.vit[e]
	match K.etype(e):
		1: return 140
		2, 4, 6, 7, 8: return 80
	return 60
const ANCIEN := {80: 140, 60: 80, 40: 60}      # les panneaux du plan portent les anciennes valeurs
var lim_now := 80
func _limite() -> void: if not life.pe.is_empty(): lim_now = limite(life.pe[0])

# ---------------------------------------------------------------- radars
var flash: OmniLight3D; var flash_t := 0.0
func _disc(p: Node3D, txt: String, y: float, s := 0.42) -> void:      # panneau rond de limitation
	var g := Geo.new(); var wh := StandardMaterial3D.new(); wh.albedo_color = Color(0.92, 0.92, 0.9); wh.roughness = 0.45; var rd := StandardMaterial3D.new(); rd.albedo_color = Color(0.72, 0.02, 0.02); rd.roughness = 0.45
	g.tube(rd, Vector3(0, y, 0), Vector3(0, y, 0.03), s, s, 28); g.tube(wh, Vector3(0, y, 0.03), Vector3(0, y, 0.036), s * 0.76, s * 0.76, 28); g.node(p, false, 260.0); _lab(p, txt, Vector3(0, y - 0.02, 0.045), 150, s * 0.0062, Color(0.02, 0.02, 0.02))
func _lab(p: Node3D, txt: String, at: Vector3, fs: int, px: float, c := Color.WHITE) -> void:
	var lb := Label3D.new(); lb.text = txt; lb.font = load("res://assets/Tajawal-Bold.ttf"); lb.font_size = fs; lb.pixel_size = px; Gfx.police(lb); lb.outline_size = 0; lb.position = at; lb.shaded = true; lb.visibility_range_end = 150.0; lb.double_sided = false; lb.modulate = c; p.add_child(lb)
func _stand(p: Vector3, d: Vector3) -> Node3D:      # d : sens de marche ; le panneau regarde les conducteurs
	var n := Node3D.new(); n.transform = Transform3D(Basis.looking_at(d, Vector3.UP), p); add_child(n); return n
func _pole(n: Node3D, h: float, x := 0.0) -> void: var g := Geo.new(); g.tube(city.M.metal, Vector3(x, 0, -0.03), Vector3(x, h, -0.03), 0.035, 0.035, 8, Color(0.42, 0.43, 0.44)); g.node(n, false, 200.0)
## un poteau sur la chaussee recule jusqu'au trottoir, vers la droite de la route, sinon en arriere
func _au_bord(z: Vector2, d: Vector3) -> Vector2:
	if Carte.VILLE == 1: return z
	for f_: float in [0.0, -6.0, 6.0, -12.0, 12.0, -20.0]: for x_: float in [0.0, 0.6, 1.2, 1.8, 2.6, 3.6, 5.0]: var w := z + Vector2(-d.z, d.x) * x_ + Vector2(d.x, d.z) * f_; if not K.sur_chaussee(w, 0.15): return w
	return z
func _radars() -> void:
	var a := FileAccess.get_file_as_bytes(Carte.DIR + "radars.bin").to_float32_array(); a.append_array(Centre.radars(K))
	for i in a.size() / 9:
		var q := a.slice(i * 9, i * 9 + 9); if not Centre.dans(Vector2(q[3], q[4])): continue
		var d := Vector3(q[7], 0, q[8]).normalized(); var lim := int(q[2]); if Carte.VILLE != 1: lim = ANCIEN.get(lim, lim)
		var b0 := _au_bord(Vector2(q[3], q[4]), d); var b1 := _au_bord(Vector2(q[5], q[6]), d); var p := Vector3(b0.x, K.height(b0.x, b0.y) + City.CURB, b0.y)
		var n := _stand(p, d); var g := Geo.new(); var gr := Color(0.40, 0.42, 0.44); var dk := Color(0.015, 0.015, 0.018)
		g.box(city.M.paint, Vector3(0, 0.45, 0), Vector3(0.30, 0.90, 0.26), Color(0.20, 0.21, 0.22)); g.box(city.M.paint, Vector3(0, 1.32, 0), Vector3(0.58, 0.86, 0.46), gr); g.box(city.M.paint, Vector3(0, 1.79, 0), Vector3(0.64, 0.06, 0.52), Color(0.22, 0.23, 0.24))
		g.box(city.M.paint, Vector3(0, 1.46, 0.235), Vector3(0.40, 0.24, 0.012), dk); g.box(city.M.paint, Vector3(0, 1.12, 0.235), Vector3(0.40, 0.20, 0.012), dk); g.tube(city.M.chrome if city.M.has("chrome") else city.M.metal, Vector3(-0.09, 1.46, 0.235), Vector3(-0.09, 1.46, 0.27), 0.075, 0.075, 16, Color(0.05, 0.05, 0.07))
		for k in 4: g.box(city.M.paint, Vector3(-0.225 + k * 0.15, 0.955, 0.235), Vector3(0.075, 0.07, 0.012), Color(0.85, 0.62, 0.02))
		g.node(n, true, 260.0); city.circles.append(Vector3(p.x, p.z, 0.4))
		var s := Vector3(b1.x, K.height(b1.x, b1.y) + City.CURB, b1.y); var m := _stand(s, d); _pole(m, 2.75); _disc(m, str(lim), 2.42); var pg := Geo.new(); pg.box(city.M.paint, Vector3(0, 1.72, 0.012), Vector3(0.78, 0.34, 0.02), Color(0.9, 0.9, 0.88)); pg.node(m, false, 200.0); _lab(m, "رادار", Vector3(0, 1.70, 0.03), 90, 0.0030, Color(0.02, 0.02, 0.02)); city.circles.append(Vector3(s.x, s.z, 0.18))
		radars.append({pos = p, dir = d, lim = lim, x = 1e9, t = 0.0})
func _tick_radars(dt: float) -> void:
	var p := bike.position; var f := bike.fwd()
	for r in radars:
		r.t = maxf(0.0, r.t - dt); var d: Vector3 = p - r.pos
		if absf(d.x) + absf(d.z) > 60.0: r.x = 1e9; continue
		var x: float = d.dot(r.dir) + 5.0; var side: float = absf(d.cross(r.dir).y)      # la photo se prend 5 m avant le boitier
		if r.x < 0.0 and x >= 0.0 and r.x > -8.0 and side < 17.0 and f.dot(r.dir) > 0.5 and r.t <= 0.0 and kmh > r.lim + 6.0 and bike.fall <= 0.0: r.t = 6.0; _photo(r)
		r.x = x
	if flash_t > 0.0: flash_t -= dt; flash.light_energy = 9.0 * clampf(flash_t / 0.16, 0.0, 1.0); flash.visible = flash_t > 0.0 and Gfx.PC
static func amende(over: float) -> int:      # plus l'exces est grand, plus l'amende monte
	for q in [[10.0, 200], [20.0, 300], [30.0, 400], [40.0, 600], [50.0, 900], [60.0, 1200], [80.0, 1800]]: if over <= q[0]: return q[1]
	return 2500
func _photo(r: Dictionary) -> void:
	var over: float = kmh - r.lim; var f := amende(over); flash.position = r.pos + Vector3.UP * 1.5 - r.dir * 0.6; flash_t = 0.22; game.hud.flash = 1.0; if game.snd.has("flash") and not game.headless: game.snd.flash.play()
	motif = "تجاوزت السرعة: %d والحد %d" % [int(kmh), r.lim]
	if over <= 40.0 or acquitte: payer(f); motif = ""; game.hud.say("رادار! %d كم/س والحد %d   غرامة %d دج" % [int(kmh), r.lim, f], Color(1.0, 0.55, 0.45), 4.0); return      # l'amende suffit : personne ne le poursuit
	plaque += f; game.hud.say("رادار! %d كم/س والحد %d   احبس، الدورية جاية" % [int(kmh), r.lim], Color(1.0, 0.45, 0.35), 4.5); poursuite(1 if over <= 70.0 else 2, f)      # exces dangereux : une patrouille l'arrete et lui fait payer, une seule fois
var plaque := 0      # photo du radar pas encore payee : s'il seme la patrouille, l'amende arrive quand meme
var acquitte := false; var fui := 0.0      # amende payee : la poursuite est close ; temps passe a rouler avec la patrouille derriere
func quitte() -> void:
	acquitte = true; faute = 0; motif = ""; force = false; colle = 0.0; plaque = 0; fui = 0.0
	for q in chase.duplicate():      # les autres voitures reprennent leur route
		if q.p == null: life.rejoin(q.c); chase.erase(q)
		elif q.p.et in ["conduite", "gare", "frein"]: var p = q.p; p.suite = "repart"; repart(p); p._va("libre")
	for i in chase.size(): chase[i].rang = i
func reglee() -> void:      # payee depuis le telephone : la patrouille abandonne aussitot
	plaque = 0; if chase.is_empty() and equipe.is_empty(): return
	pap.ferme(); ctl = {}; fin(false); faute = 0; game.hud.say("خلّصت الغرامة: الشرطة ما بقاتش تحوّس عليك", Color(0.6, 1.0, 0.7), 3.5)
func montant() -> int: return faute * (2 if fui > 25.0 else 1)      # il s'est arrete tout de suite : amende simple ; il a fui : double
const BAREME := [0.0, 0.5, 1.0, 2.0]; var bareme := 2      # amendes fictives : sans, legeres, normales, severes (reglable)
func payer(f: int) -> void:
	f = int(f * BAREME[bareme]); amendes += 1; total += f; if f <= 0: return
	if game.hawma != null and game.hawma.actif: game.hawma.verbalise(f, motif)      # campagne : le proces-verbal arrive dans les documents du telephone
	else: game.money = maxi(0, game.money - f)
	game.hud.pop("-%d دج" % f)

# ---------------------------------------------------------------- agents
func _ty(kd: String) -> String: var k: String = TYP.get(kd, "pol"); return k if mm_ag.has(k) else "pol"
const TYP := {patrol = "pol", police = "pol", gend = "gen", bri = "brg"}
var mm_ag := {}; var mm_ar := {}; var gun := {}
func _agents() -> void:
	for k in ["pol", "gen", "brg"]:
		if not ResourceLoader.exists("res://models/peds/%s.res" % k): continue
		var src: ArrayMesh = load("res://models/peds/%s.res" % k); var m: ArrayMesh = src.duplicate()
		for i in m.get_surface_count():
			var t := ShaderMaterial.new(); t.shader = load("res://shaders/pedv.gdshader"); t.set_shader_parameter("pos", src.get_meta("pos")); t.set_shader_parameter("nrm", src.get_meta("nrm")); t.set_shader_parameter("rows", src.get_meta("rows")); t.set_shader_parameter("walk", src.get_meta("walk")); t.set_shader_parameter("idle", src.get_meta("idle"))
			t.set_shader_parameter("tex", load("res://models/peds/%s_color.png" % k)); t.set_shader_parameter("bmp", load("res://models/peds/%s_normal.png" % k)); t.set_shader_parameter("hair", i == 1); m.surface_set_material(i, t)
		mm_ag[k] = [life._mm(m, 12, true, true), life._mm(Geo.simplify(m, 0.22), 12, true, false)]
	for k in ["ak", "fort"]:
		var sc: Node = (load("res://models/%s.glb" % k) as PackedScene).instantiate(); var src: Mesh
		for n in [sc] + sc.find_children("*", "MeshInstance3D", true, false): if n is MeshInstance3D: src = n.mesh; break
		var o: ArrayMesh = src.duplicate(); for i in o.get_surface_count(): o.surface_set_material(i, Veh.mat("op", ""))
		sc.free(); mm_ar[k] = life._mm(o, 24, true, true)
## tenue de l'arme (tools/pc/peds2.py) : poignee et direction du canon, agent tourne vers -Z
const GRIP := Vector3(0.13, 1.10, -0.23); const CANON := Vector3(-0.80, -0.42, -0.36)
func _place(pp: Vector3) -> void:
	var n := {}; for k in mm_ag: n[k] = [0, 0]
	var w := {ak = 0, fort = 0}; var ft := Time.get_ticks_msec() * 0.001
	for q in posts:
		if q.pos.distance_squared_to(pp) > 48000.0: continue
		for a in q.ag:
			if a.parti or a.n != null: continue
			var d: float = a.x.origin.distance_to(pp); var l := 0 if d < (45.0 if Gfx.HQ else 22.0) else 1; var i: int = n[a.k][l]; if i >= 12: continue
			var ph: float; if a.g: ph = (0.4375 * (0.5 - 0.5 * cos(ft * 1.4))) if q.signe == "stop" else 0.5 + 0.4375 * fposmod(ft * 0.85, 1.0)
			else: ph = fposmod(ft * 0.16 + a.f, 1.0)
			n[a.k][l] = i + 1; mm_ag[a.k][l].set_instance_transform(i, a.x); mm_ag[a.k][l].set_instance_custom_data(i, Color(ph, 0.0 if a.g else 1.0, 0.75, 0.0))
			if a.arme != "": mm_ar[a.arme].set_instance_transform(w[a.arme], a.x * Transform3D(Basis.looking_at(CANON.normalized(), Vector3.UP), GRIP)); mm_ar[a.arme].set_instance_custom_data(w[a.arme], Color(0, 0, 0, 0)); w[a.arme] += 1
	if stop_ag != null:
		var i: int = n[stop_ag.k][0]; if i < 12: n[stop_ag.k][0] = i + 1; mm_ag[stop_ag.k][0].set_instance_transform(i, stop_ag.x); mm_ag[stop_ag.k][0].set_instance_custom_data(i, Color(0.2, 0.0, 0.75, 0.0))
	for k in mm_ag: for l in 2: Gfx.compte(mm_ag[k][l], n[k][l])
	for k in mm_ar: Gfx.compte(mm_ar[k], w[k])

# ---------------------------------------------------------------- barrages dans la rue
func _posts() -> void:
	var a := FileAccess.get_file_as_bytes(Carte.DIR + "barrages.bin").to_float32_array(); var kinds := ["gend", "gend", "patrol", "bri", "police"]
	for i in a.size() / 8:
		var q := a.slice(i * 8, i * 8 + 8); if Centre.dans(Vector2(q[3], q[4])): _batir(i, int(q[0]), q[1] > 0.5, Vector2(q[3], q[4]), Vector3(q[5], 0, q[6]).normalized(), q[7], kinds[i % kinds.size()])
## construit un barrage ; autos : vehicules deja crees (barrage volant qui change de rue)
func _batir(i: int, e: int, rev: bool, c0: Vector2, d: Vector3, bd: float, kd: String, autos := [], volant := false) -> Dictionary:
	var r := Vector3(-d.z, 0, d.x); var roc := K.etype(e) == 1; var ln := 1 if roc else 0; var px := K.lane(e, rev, ln); var n0 := get_child_count()
	var at := func(x: float, f: float, up := 0.0) -> Vector3: var z := c0 + Vector2(r.x, r.z) * x + Vector2(d.x, d.z) * f; return Vector3(z.x, K.height(z.x, z.y) + up, z.y)
	# vehicules en chicane, poses en travers des files fermees
	var V := [[3.7, 5.0, 0.62], [12.0, -5.0, -0.62]] if roc else [[bd - 0.75, 6.5, -0.16], [bd - 0.95, -19.5, 0.0]] if volant else [[px + 5.0, 4.0, -0.62], [bd - 1.25, -10.0, 0.0]]
	var au := []
	for v in V:
		var c = autos[au.size()] if au.size() < autos.size() else life._new_car(kd); var neuve := autos.size() <= au.size(); au.append(c); c.v = 0.0; c.fix = true; c.e = -2; c.pos = at.call(v[0], v[1]); c.tilt = Basis.looking_at(d.rotated(Vector3.UP, v[2]), Vector3.UP); c.dir = -c.tilt.z; c.sir = volant; c.muet = volant
		if neuve: life.cars.append(c)
		c.x0 = Transform3D(c.tilt, c.pos)
	var g := Geo.new(); var L := []
	for k in 8: L.append([lerpf(15.0 if roc else bd - 0.5, px + 2.15, k / 7.0), -44.0 + k * 3.9]); if roc: L.append([lerpf(2.0, px - 2.15, k / 7.0), -44.0 + k * 3.9])
	for k in 8: L.append([px + 2.15, -12.5 + k * 4.0]); if roc: L.append([px - 2.15, -12.5 + k * 4.0])
	if not roc: for k in 10: L.append([maxf(0.15, px - 1.95), -34.0 + k * 5.0])
	var cs: Cones = null
	if Gfx.PC: cs = Cones.new(); add_child(cs); cs.pose(self, L.map(func(c): return at.call(c[0], c[1], 0.01)))
	else:
		for c in L: _cone(g, at.call(c[0], c[1], 0.01))
		var nd := Node3D.new(); add_child(nd); g.node(nd, true, 240.0)
	# panneaux d'approche et STOP
	for k in 2:
		var p := Vector3.INF      # sur le trottoir, jamais dans un carrefour : on se rapproche du barrage jusqu'a trouver le bord
		for f_: float in ([-82.0, -78.0, -74.0, -70.0, -66.0, -62.0, -58.0] if k == 0 else [-52.0, -48.0, -44.0, -40.0, -36.0, -32.0]):
			for x_: float in [0.7, 1.1, 1.6]:
				var z_: Vector3 = at.call(bd + x_, f_, City.CURB); if p == Vector3.INF and not K.sur_chaussee(Vector2(z_.x, z_.z), 0.55, z_.y) and absf(K.nearest(Vector2(z_.x, z_.z), [], z_.y)[4] - K.half(e)) < 2.4: p = z_
		if p == Vector3.INF: continue
		var n := _stand(p, d); _pole(n, 2.6, -0.55); _pole(n, 2.6, 0.55); var pg := Geo.new(); var bl := Color(0.0, 0.12, 0.05) if kd == "gend" else Color(0.01, 0.05, 0.30); pg.box(city.M.paint, Vector3(0, 1.95, 0.0), Vector3(1.62, 1.02, 0.03), Color(0.88, 0.88, 0.85)); pg.box(city.M.paint, Vector3(0, 1.95, 0.012), Vector3(1.52, 0.92, 0.02), bl); pg.node(n, false, 260.0); _lab(n, ["حاجز أمني\nخفف السرعة", "الدرك الوطني\nاستعد للتوقف" if kd == "gend" else "الشرطة\nاستعد للتوقف"][k], Vector3(0, 1.94, 0.03), 60, 0.0046); city.circles.append(Vector3(p.x, p.z, 0.5))
	var sp: Vector3 = at.call(px + 2.75, -16.5); var sn := _stand(sp, d); _pole(sn, 1.75); var sg := Geo.new(); var rd := StandardMaterial3D.new(); rd.albedo_color = Color(0.70, 0.015, 0.02); rd.roughness = 0.4; var wh := StandardMaterial3D.new(); wh.albedo_color = Color(0.92, 0.92, 0.9); sg.tube(wh, Vector3(0, 1.75, 0), Vector3(0, 1.75, 0.02), 0.40, 0.40, 8); sg.tube(rd, Vector3(0, 1.75, 0.02), Vector3(0, 1.75, 0.03), 0.365, 0.365, 8); sg.box(city.M.metal, Vector3(0, 0.03, 0), Vector3(0.5, 0.06, 0.5), Color(0.1, 0.1, 0.1)); sg.node(sn, false, 200.0); _lab(sn, "STOP\nقف", Vector3(0, 1.74, 0.04), 80, 0.0030); city.circles.append(Vector3(sp.x, sp.z, 0.3))
	var ty := _ty(kd); var ar := "ak" if kd != "police" and kd != "bri" else "fort"; var ag := []
	var F := [[px + 2.72, -13.0, true, "", 0.10], [px + 3.3, -5.5, false, ar, 0.35], [(px - 2.9) if roc else bd - 1.6, -2.0 if roc else -16.0, false, ar, -0.3 if roc else 0.4], [(px - 3.4) if roc else px + 3.4, 9.0, false, ar, 2.6]]
	for w in F:
		var p: Vector3 = at.call(w[0], w[1]); ag.append({k = ty, g = w[2], arme = w[3], x = Transform3D(Basis.looking_at(-d, Vector3.UP) * Basis(Vector3.UP, w[4]), p), f = rng.randf(), n = null, parti = false, geste = "", vite = 0.8, x0 = p, but = p, tb = 3.0 + rng.randf() * 9.0, act = 0.0})
		if not volant: city.circles.append(Vector3(p.x, p.z, 0.34))
	var b := {id = i, pos = at.call(px, -12.0), dir = d, r = r, e = e, rev = rev, ln = ln, kind = kd, ag = ag, autos = au, signe = "va", tient = false, t = 0.0, ordre = false, att = 0.0, vu = false, fait = 0.0, lib = 0.0, mg = null, ctl = {}, av = 0.0, large = K.half(e) + 3.5, oblige = volant, fouille = volant, moi = true, noeuds = get_children().slice(n0) if volant else [], cones = cs}
	posts.append(b); life.barr.append(b); return b
## --- barrage volant de la BRI : il apparait dans une rue du centre, loin du joueur et de preference sur sa route, y reste un moment, puis change de rue ---
var sites: Array = []; var mob: Dictionary = {}; var mob_t := 40.0; var mob_a: Array = []; var mob_n := 0; var fouille: Fouille = null
func _cherche_sites() -> void:
	for e in K.elen.size():
		if K.elen[e] < 78.0 or K.etype(e) in [1, 4] or K.half(e) < 4.1: continue
		var A := K.edge_pts(e, false); if A[0].distance_to(A[-1]) < K.elen[e] * 0.985 or not Centre.dans(A[A.size() / 2]): continue
		for rev in [false, true]: if K.permis(e, rev) and not posts.any(func(b): return b.pos.distance_to(Vector3(A[0].x, b.pos.y, A[0].y)) < 120.0): sites.append([e, rev])
func _tick_mobile(dt: float) -> void:
	if not Gfx.PC or Carte.VILLE != 0 or not Agent.dispo("pol"): return
	mob_t -= dt; if mob_t > 0.0: return
	mob_t = 2.0
	if not mob.is_empty():
		mob.age += 2.0; if fouille != null or equipe.any(func(p): return p.post != null and is_same(p.post, mob)) or libres.any(func(p): return p.post != null and is_same(p.post, mob)) or not chase.is_empty(): return
		var D: float = mob.pos.distance_to(bike.position); if D > 520.0 and mob.age > 40.0 or D > 170.0 and mob.age > 210.0: _enleve_mobile(); mob_t = rng.randf_range(25.0, 70.0)
		return
	if sites.is_empty(): _cherche_sites(); if sites.is_empty(): mob_t = 9999.0; return
	if game.hud.mode != "play" or not chase.is_empty(): return
	var R := PackedVector3Array(); for k in range(game.r_i, game.route.size()): R.append(game.route[k])
	var best := []; var bs := -1.0; var p2 := Vector2(bike.position.x, bike.position.z)
	for k in mini(sites.size(), 240):
		var z: Array = sites[rng.randi() % sites.size()]; var A := K.edge_pts(z[0], z[1]); var m := A[0].lerp(A[-1], 0.5); var D := m.distance_to(p2); if D < 150.0 or D > 560.0: continue
		var d2 := (A[-1] - A[0]).normalized(); var n := rng.randf() * 0.6
		for j in R.size() - 1:
			var a := Vector2(R[j].x, R[j].z); var c := Vector2(R[j + 1].x, R[j + 1].z); if Geometry2D.get_closest_point_to_segment(m, a, c).distance_to(m) < 4.0 and (c - a).normalized().dot(d2) > 0.8: n += 2.0; break      # sur sa route, dans son sens
		if n > bs: bs = n; best = [z[0], z[1], m, d2]
	if best.is_empty(): return
	mob_n += 1; mob = _batir(100, best[0], best[1], best[2], Vector3(best[3].x, 0, best[3].y), K.half(best[0]), "bri", mob_a, true); mob.age = 0.0; mob_a = mob.autos; for c in mob.autos: life._pose_fixe(c)
func _enleve_mobile() -> void:
	for a in mob.ag: if a.n != null: a.n.queue_free()
	for n in mob.noeuds: if is_instance_valid(n): n.queue_free()
	for c in mob.autos: c.pos = Vector3(0, -500, 0); c.sir = false
	for L in [posts, life.barr]:
		for i in range(L.size() - 1, -1, -1): if is_same(L[i], mob): L.remove_at(i)
	for c in life.cars: if c.bq == 100: c.bq = -1
	mob = {}
func _cone(g: Geo, o: Vector3) -> void:
	var or_ := Color(0.95, 0.20, 0.02); var wh := Color(0.85, 0.85, 0.82); var m = city.M.paint
	g.box(m, o + Vector3.UP * 0.02, Vector3(0.36, 0.04, 0.36), Color(0.03, 0.03, 0.03)); g.tube(m, o, o + Vector3.UP * 0.24, 0.15, 0.105, 10, or_); g.tube(m, o + Vector3.UP * 0.24, o + Vector3.UP * 0.42, 0.105, 0.065, 10, wh); g.tube(m, o + Vector3.UP * 0.42, o + Vector3.UP * 0.66, 0.065, 0.022, 10, or_)
## le joueur au barrage : ralentir ; parfois on lui demande de s'arreter, puis on le laisse passer. Forcer le passage declenche la poursuite.
func _tick_posts(dt: float) -> void:
	var p := bike.position; var v := absf(bike.v); life.au_barrage = false
	for b in posts:
		if b.cones != null:
			b.cones.tick(dt); if b.cones.touches > 0 and b.pos.distance_to(p) > 170.0: b.cones.touches = 0; b.cones.remet()
		b.fait = maxf(0.0, b.fait - dt); b.lib = maxf(0.0, b.lib - dt); b.signe = "stop" if b.tient or b.ordre else "va"
		var d: Vector3 = b.pos - p; var f := d.dot(b.dir)
		if absf(f) > 130.0 or absf(d.cross(b.dir).y) > b.large or absf(d.y) > 4.0:      # une rue voisine ou un pont ne compte pas
			b.vu = false; b.ordre = false; b.att = 0.0
			if not b.ctl.is_empty() and absf(f) > 130.0: b.ctl = {}; pap.coupe(); b.ag[0].but = b.ag[0].x0; b.ag[0].geste = ""      # le joueur n'est plus la : le controle est clos
			continue
		if f > 0.0 and f < 95.0 and not b.vu and bike.fwd().dot(b.dir) > 0.5 and b.fait <= 0.0:
			b.vu = true; b.av = 0.0; b.ordre = chase.is_empty() and (rng.randf() < 0.45 or b.oblige or pap.a_payer()); b.att = 0.0; game.hud.say("حاجز أمني، خفف السرعة", Color(0.55, 0.78, 1.0), 3.0)
		if not b.vu: continue
		if f < 65.0: life.au_barrage = true      # derriere lui on fait la queue, personne ne force le passage
		if f > 0.0 and f < 42.0 and v > 12.5 and b.t <= 0.0: b.t = 6.0; b.ordre = true; if not game.headless: game.snd.sifflet.play()
		b.t = maxf(0.0, b.t - dt); b.moi = true      # une voiture entre lui et la ligne : elle passe d'abord, sinon chacun attend l'autre
		if b.ctl.is_empty() and fouille == null: for c in life._near(b.pos - b.dir * 10.0): if c.e == b.e and c.rev == b.rev and c.ln == b.ln and not c.fix: var fc: float = (b.pos - c.pos).dot(b.dir); if fc > -2.0 and fc < f - 0.5: b.moi = false; break
		if b.ordre and f < 34.0 and f > -3.0 and game.vis == null:      # a pied chez un client : le controle attend son retour
			b.av += dt; if game.hud.msg_t <= 0.3 and b.ctl.is_empty(): game.hud.say("قف! مراقبة", Color(1.0, 0.75, 0.35), 1.0)
			if v < 1.0 and f < 16.0:
				b.att += dt
				if fouille != null:
					if fouille.tick(dt): fouille = null; b.ordre = false; b.lib = 8.0; b.fouille = false; fouilles += 1
				elif _controle_poste(b, dt):
					if b.fouille and bike.auto == null and Gfx.PC and b.ag[0].n != null and b.ag[1].n != null: fouille = Fouille.new(self, b)
					else: b.ordre = false; b.lib = 6.0
			elif not b.ctl.is_empty() and v > 2.0: b.ctl = {}; b.att = 0.0; pap.coupe()      # il repart avant la fin
		if f <= -3.0:      # la ligne est franchie
			b.vu = false; b.fait = 25.0
			if (b.ordre and b.av > 0.6 and v > 4.2) or v > 16.7: b.ordre = false; motif = "لم تتوقف عند الحاجز"; game.hud.say("هربت من الحاجز! الشرطة تطاردك", Color(1.0, 0.45, 0.35), 4.0); poursuite(2, 800, b)      # l'ordre a ete donne et vu, ou passage au-dela de 60 km/h
			b.ordre = false; b.ctl = {}; pap.coupe()
## controle a pied au barrage : l'agent qui fait la circulation vient au pilote, verifie les papiers et rend la voie
func _controle_poste(b: Dictionary, dt: float) -> bool:
	var a: Dictionary = b.ag[0]
	if a.n == null:      # version legere : un simple arret
		if b.att > 2.6:
			if pap.a_payer(): pap._regle(pap.du_total()); pap.rend(); game.hud.say("خلّصت، هاك أوراقك", Color(0.6, 1.0, 0.7), 3.0)
			else: game.hud.say("تفضل، طريق السلامة", Color(0.6, 1.0, 0.7), 3.0)
			return true
		return false
	if b.ctl.is_empty():
		var s := signf((a.n.global_position - bike.position).dot(bike.fwd().cross(Vector3.UP))); if s == 0.0: s = 1.0
		var but := portiere(s); b.ctl = {n = -1, s = s, but = but, la = false, att = 0.0}
	var C: Dictionary = b.ctl; C.att += dt
	if not C.la: a.but = C.but; a.vite = 1.4; C.la = Vector2(a.n.global_position.x - C.but.x, a.n.global_position.z - C.but.z).length() < 0.16 or C.att > 14.0; return false
	if C.n < 0: C.n = 0; pap.ouvre(a.n, C.s, "الدركي" if b.kind == "gend" else "الشرطي", "السلام عليكم، مراقبة عادية", 0, func(x: String): a.geste = x)
	if not pap.tick(dt): return false
	b.ctl = {}; a.but = a.x0; a.geste = ""; return true

## --- vie du barrage : quatre personnages distincts, chacun son horloge, son regard et ses petites marches ---
const PRES := 46.0
func _vie_posts(dt: float) -> void:
	if not Gfx.PC or not Agent.dispo("pol"): return
	for b in posts:
		var d: float = b.pos.distance_to(bike.position)
		if d > PRES + 14.0:
			for a in b.ag: if a.n != null and not a.parti: a.n.queue_free(); a.n = null
			if d > 150.0: _remet(b)
			continue
		if b.ag[0].n == null and d > PRES: continue
		var suiv = null; var sd := 60.0      # le prochain vehicule dans la file controlee
		for c in life._near(b.pos - b.dir * 14.0): if c.e == b.e and c.rev == b.rev: var f: float = (b.pos - c.pos).dot(b.dir) - c.hl; if f > -2.0 and f < sd: sd = f; suiv = c
		var fm: float = (b.pos - bike.position).dot(b.dir); var moi: bool = fm > -2.0 and fm < sd and absf((b.pos - bike.position).cross(b.dir).y) < 6.0; if moi: sd = fm
		for i in b.ag.size():
			var a: Dictionary = b.ag[i]; if a.parti or a.get("tenu", false): continue
			if a.n == null:
				a.n = Agent.new(); add_child(a.n); a.n.batir(_ty(b.kind), a.f); a.n.global_transform = a.x; a.but = a.x0; if a.arme != "" and mm_ar.has(a.arme): a.n.armer(mm_ar[a.arme].mesh)
			var n: Agent = a.n; var cap: Vector3 = a.x.basis.z * -1.0; var libre := true
			if i == 0:      # il fait la circulation : regard sur le vehicule suivant, geste selon la situation
				if b.ctl.is_empty():
					var cible: Vector3 = bike.position + Vector3.UP * 1.4 if moi else suiv.pos + Vector3.UP * 1.1 if suiv != null else Vector3.INF; n.regard = cible; a.geste = ("stop" if b.signe == "stop" and sd < 17.0 else "lent" if sd > 13.0 and sd < 34.0 else "va" if sd < 13.0 else "mains") if cible != Vector3.INF else "mains"; a.but = a.x0
				else: n.regard = bike.position + Vector3.UP * 1.45; cap = bike.position - n.global_position; libre = b.ctl.la
			else:
				a.tb -= dt; if a.tb <= 0.0:      # il change d'appui, parle a son voisin, consulte sa radio, fait quelques pas
					a.tb = 5.0 + rng.randf() * 11.0; var z := rng.randi() % 5; a.act = z; a.geste = "radio" if z == 0 else "arme" if a.arme != "" else "mains"; if z in [1, 2]: a.but = a.x0 + b.dir * rng.randf_range(-1.3, 1.3) + b.r * rng.randf_range(-0.35, 0.35)
				var vo: Dictionary = b.ag[1 + i % 3]; n.regard = vo.n.global_position + Vector3.UP * 1.6 if a.act == 3.0 and vo.n != null and vo.n != n else bike.position + Vector3.UP * 1.4 if fm > -8.0 and fm < 26.0 and a.act != 4.0 else suiv.pos + Vector3.UP if suiv != null and a.act == 4.0 else Vector3.INF
			var to: Vector3 = a.but - n.global_position; to.y = 0.0; var L := to.length(); var vv := 0.0
			if L > 0.10: vv = minf(a.get("vite", 0.8), 0.2 + L * 2.0); cap = to
			else: a.vite = 0.8
			var ec := wrapf(atan2(-cap.x, -cap.z) - n.rotation.y, -PI, PI); n.rotation = Vector3(0, n.rotation.y + clampf(ec, -dt * 3.6, dt * 3.6), 0); if absf(ec) > 0.9: vv = 0.0
			var q := n.global_position + to.normalized() * minf(vv * dt, L); q.y = city.ground_y(q + Vector3.UP * 0.5); n.global_position = q; n.geste = a.geste if vv < 0.3 and libre else ("arme" if a.arme != "" else ""); if n.arme != null: n.arme.visible = n.g0 == "arme" and n.gk > 0.4
			a.cad = a.get("cad", 0) + 1; if d < 26.0 or a.cad % 2 == 0: n.anime(dt if d < 26.0 else dt * 2.0, vv)
## l'agent a pied voit la fuite : il previent, rejoint la voiture du barrage, s'installe, ferme et part
func _embarque(b: Dictionary) -> void:
	var a: Dictionary = b.ag[1]; if a.n == null or a.parti or not Patrouille.possible(b.kind): return
	for c in b.autos:
		if c.e != -2: continue
		var q := {c = c, i = 0, u = 0.0, o = 0.0, w = 0.0, rang = 2, p = null}; var p := Patrouille.new(self, c, q, a.n); p.post = b; q.p = p; a.parti = true; p.suite = "poursuit"; a.n.geste = "radio"; if a.n.arme != null: a.n.arme.visible = false
		p.depart = 1.1; equipe.append(p); return
func _remet(b: Dictionary) -> void:      # loin du joueur, le barrage retrouve son monde
	for a in b.ag: if a.parti and not equipe.any(func(p): return p.post == b) and not libres.any(func(p): return p.post == b): a.parti = false; a.n = null
	for c in b.autos: if c.e != -2 and not c.chase and not libres.any(func(p): return is_same(p.c, c)) and not equipe.any(func(p): return is_same(p.c, c)): life._out(c); c.fix = true; c.e = -2; c.sir = false; c.pos = c.x0.origin; c.tilt = c.x0.basis; c.dir = -c.tilt.z; c.v = 0.0

# ---------------------------------------------------------------- poursuite
var chase: Array = []; var trail := PackedVector3Array(); var faute := 0; var ch_t := 0.0; var loin_t := 0.0; var pris_t := 0.0; var arret := 0.0; var stop_ag = null
var libres: Array = []; var equipe: Array = []; var repliques: Array = []      # patrouilles reparties, patrouilles qui embarquent, phrases dites
var stop_t := 0.0; var stop_ok := false; var stop_p := Vector3.ZERO; var bouge_t := 0.0; var cause := ""; var ctl := {}; var evades := 0
var der_p := Vector3.INF; var bande: Array = []      # voitures de la bande (intrigue.gd) : elles suivent la meme trace
func _trail() -> void:
	var p := bike.position; if trail.is_empty() or (chase.is_empty() and bande.is_empty() and equipe.is_empty() and der_p.distance_to(p) > 40.0): trail = PackedVector3Array([_rue(p)]); der_p = p; return
	if der_p.distance_to(p) > 1.5: der_p = p; var z := _rue(p); if trail[-1].distance_to(z) > 0.6: trail.append(z)
	var mx := 260 if equipe.is_empty() else 900
	if trail.size() > mx:
		var cut := trail.size() - mx + 40; trail = trail.slice(cut); for q in chase + bande: q.i -= cut

func poursuite(n: int, f: int, b = null) -> void:
	if chase.is_empty(): fui = 0.0
	acquitte = false; faute = maxi(faute, f); ch_t = 0.0; loin_t = 0.0; ctl = {}
	var roc := lim_now >= 100; var want: Array = ["gend", "patrol"] if roc else ["police", "patrol"]; if b != null: want = [b.kind, "patrol" if b.kind != "patrol" else "police"]
	if trail.is_empty(): trail = PackedVector3Array([bike.position])
	if b != null: _embarque(b)
	for k in n:
		if chase.size() >= 2: return
		for c in life.cars:
			if c.kind != want[k % 2] or c.fix: continue
			life._out(c); life._calm(c); var i := -1; var L := 0.0; var recule := 78.0 + 16.0 * k
			for j in range(trail.size() - 1, 0, -1): L += trail[j].distance_to(trail[j - 1]); if L > recule: i = j - 1; break
			var P: Vector3; var d: Vector3
			if i >= 0: P = trail[i]; d = (trail[i + 1] - trail[i]).normalized()
			else:      # trace trop courte : elle arrive par la rue, derriere
				i = 0; P = trail[0]; d = bike.fwd(); var q := life._along(-(recule + 8.0))
				if not q.is_empty():
					var h := life.pfw; P = game._sur(q[0], q[1], q[2]); d = life.pfw; life.pfw = h; var T := PackedVector3Array(); var nb := int(trail[0].distance_to(P) / 2.0)
					for m in nb: T.append(P.lerp(trail[0], m / float(nb)))
					for x in chase: x.i += T.size()
					T.append_array(trail); trail = T; if trail.size() > 1: d = (trail[1] - trail[0]).normalized()
			c.v = maxf(9.0, absf(bike.v) * 0.8); var fw := Vector2(d.x, d.z).normalized(); c.pos = P; c.fp = Vector2(P.x, P.z); c.rp = c.fp - fw * (c.zf + c.za); life._pose(c, c.fp, fw); _engage(c, i); break
	if not chase.is_empty(): life.alerte = ""
func _engage(c, i: int, p = null) -> void:
	c.e = -3; c.fix = true; c.chase = true; c.sir = true; c.muet = false; var q := {c = c, i = i, u = 0.0, o = 0.0, w = 0.0, rang = chase.size(), p = p}
	if p != null: p.q = q
	elif Patrouille.possible(c.kind): q.p = Patrouille.new(self, c, q)
	chase.append(q)
func fin(ok: bool) -> void:
	var du := plaque; var libre_ := acquitte; force = false; colle = 0.0; motif = ""
	for q in chase.duplicate():
		if q.p != null: repart(q.p); q.p.suite = "repart"; q.p._va("libre")
		else: life.rejoin(q.c)
	chase.clear(); faute = 0; pris_t = 0.0; loin_t = 0.0; stop_ok = false; stop_t = 0.0; ctl = {}
	if ok and not libre_:
		if du > 0: motif = "مخالفة رادار"; payer(du); motif = ""; game.hud.say("أفلتّ من الدورية، بصح الرادار صوّر النمرة", Color(1.0, 0.8, 0.5), 3.5)
		else: game.hud.say("أفلتّ من الشرطة", Color(0.6, 1.0, 0.7), 3.0)
	plaque = 0; acquitte = false; fui = 0.0
func neuf(n: int) -> void:      # detection d'arret et barrages comme au premier passage
	rng.seed = n; stop_t = 0.0; stop_ok = false; bouge_t = 0.0; cause = ""; ctl = {}; ch_t = 0.0; loin_t = 0.0; dit_t = 0.0; faute = 0; trail.clear(); flash_t = 0.0
	for r in radars: r.t = 0.0; r.x = 1e9
	for b in posts: b.ordre = false; b.att = 0.0; b.vu = false; b.fait = 0.0; b.lib = 0.0; b.t = 0.0; b.ctl = {}
func vide() -> void:
	if pap != null: pap.ferme()
	for q in chase:
		if q.p != null: q.p.libere()
		life._out(q.c); q.c.fix = false; q.c.chase = false; q.c.sir = false
	for p in libres + equipe: if not p.fini: p.libere(); life._out(p.c); p.c.fix = false; p.c.chase = false; p.c.sir = false
	libres.clear(); equipe.clear()
	for b in posts:
		for a in b.ag:
			if a.n != null and is_instance_valid(a.n) and not a.parti: a.n.queue_free()
			a.n = null; a.parti = false; a.but = a.x0
		b.ctl = {}; _remet(b)
func remise() -> void:
	if fouille != null: fouille._fin(); fouille = null
	force = false; colle = 0.0; motif = ""; vide(); chase.clear(); trail = PackedVector3Array(); faute = 0; arret = 0.0; stop_ag = null; pris_t = 0.0; stop_ok = false; stop_t = 0.0; ctl = {}; acquitte = false; plaque = 0; fui = 0.0; for b in posts: b.vu = false; b.ordre = false; b.fait = 0.0

## --- le joueur s'est-il vraiment arrete pour la police ? ---
func en_controle() -> bool:      # le chronometre de la livraison s'arrete pendant un controle
	return fouille != null or not ctl.is_empty() or stop_ok and not chase.is_empty() or posts.any(func(b): return not b.ctl.is_empty())
func _attente() -> String:      # feu rouge ou file : ce n'est pas un arret volontaire
	if not life.pe.is_empty():
		var e: int = life.pe[0]; var rev: bool = life.pe[1]; var n := K.en[e * 2 + (0 if rev else 1)]; var rest: float = K.elen[e] - life.pe[2]
		if K.feux.has(n) and rest < 22.0 and City.phase(n, city.sig_arm.get(e * 2 + (0 if rev else 1), 0), game.t) != 0: return "feu"
	var f := bike.fwd()
	for c in life._near(bike.position):
		if c.e < 0: continue
		var d: Vector3 = c.pos - bike.position; var x := d.dot(f); if x > 0.0 and x < 6.0 + c.hl and absf(d.cross(f).y) < 1.7 and c.dir.dot(f) > 0.6 and c.v < 1.5: return "file"
	return ""
func _bord() -> bool:      # range sur le cote de la chaussee
	var A := K.nearest(Vector2(bike.position.x, bike.position.z), [], bike.position.y); return A.is_empty() or A[4] > K.half(A[0]) - 2.4 or K.half(A[0]) < 3.0
func _detecte(dt: float) -> void:
	var v := absf(bike.v)
	if not stop_ok:
		cause = _attente() if v < 1.4 else ""
		if v < 0.55 and (cause == "" or bike.fall > 0.0): stop_t += dt * (1.0 if _bord() else 0.62)
		elif v > 1.2 or cause != "": stop_t = 0.0
		if stop_t >= 2.0: stop_ok = true; stop_p = bike.position; bouge_t = 0.0
	elif v > 1.7 and bike.position.distance_to(stop_p) > 2.2:      # seuils differents a l'arret et au depart
		bouge_t += dt; if bouge_t > 0.35: stop_ok = false; stop_t = 0.0
	else: bouge_t = 0.0

## place de l'agent a cote du pilote ; en voiture, devant la vitre du conducteur ou du passager
func portiere(s: float) -> Vector3:
	var A: Auto = bike.auto; return bike.position + bike.fwd().cross(Vector3.UP) * s * (1.18 if A == null else A.hw + 0.50) + bike.fwd() * (0.22 if A == null else 0.20 - float(A.I.seat.z))
func mur(a: Vector3, b: Vector3) -> bool:      # mur, voiture garee ou parapet entre deux points
	var p := Vector2(a.x, a.z); var q := Vector2(b.x, b.z)
	for z in [q, (p + q) * 0.5]:
		for w in city.cell(z)[0]:
			if w[3] == 5 and Geometry2D.get_closest_point_to_segment(z, w[0], w[1]).distance_to(z) < w[2] + 0.25: return true
			if w[3] != 5 and Geometry2D.segment_intersects_segment(p, q, w[0], w[1]) != null: return true
	if not K.tab.is_empty(): var t := K.tablier(b.x, b.y + 0.4, b.z); if not t.is_empty() and absf(t[1]) > t[2] - 0.35: return true
	return false
func voiture_a(p: Vector3, sauf) -> bool:
	for o in life._near(p):
		if is_same(o, sauf) or o.v > 1.0: continue
		var d: Vector3 = p - o.pos; if absf(d.y) < 2.5 and absf(d.dot(o.dir)) < o.hl + 0.4 and absf(d.dot(o.dir.cross(Vector3.UP))) < o.hw + 0.4: return true
	return false
func voie_libre(c) -> bool:      # reinsertion : personne n'arrive par derriere, rien devant
	for o in life._near(c.pos):
		if is_same(o, c) or o.e < 0: continue
		var d: Vector3 = o.pos - c.pos; var f := d.dot(c.dir); var s := absf(d.cross(c.dir).y); if s > 4.6 or absf(d.y) > 3.0: continue
		if f > -14.0 - o.v * 2.0 and f < 9.0 and o.dir.dot(c.dir) > 0.3 and (f > -6.0 or o.v > 1.0): return false
	return true

## une seule patrouille mene le controle ; l'amende n'est appliquee qu'une fois, au verdict
func controle(p, dt: float) -> bool:
	var qui: String = "الدركي" if p.c.kind == "gend" else "الشرطي"; var neuf_ := ctl.is_empty()
	if neuf_: ctl = {p = p, n = -1, t = 0.0, f = montant(), paye = false}
	if p.et != "voix":      # de la main a la main
		if neuf_: pap.ouvre(p.ag, p.cote, qui, "السلام عليكم، شرطة المرور" if p.c.kind != "gend" else "السلام عليكم، الدرك الوطني", ctl.f, func(x: String): p.ag.geste = x)
		var fini := pap.tick(dt); if fini or pap.C.juge: ctl.paye = true
		if fini and not acquitte and pap.retenus().is_empty(): quitte()
		if fini: ctl = {}; stop_ok = true
		return fini
	ctl.t -= dt; if ctl.t > 0.0: return false
	ctl.n += 1; var S := [["", "السلام عليكم، ابق في مكانك", 2.2], ["", "راك فتّ القانون، عندك مخالفة %d دج" % ctl.f, 3.0], ["", "تقدر تروح. ربي يحفظك", 2.0]]
	if ctl.n >= S.size(): ctl = {}; stop_ok = true; return true
	var q: Array = S[ctl.n]; ctl.t = q[2]; p.ag.geste = q[0]; if q[1] != "": game.hud.dit(qui, q[1], q[2] + 0.3); repliques.append(q[1])
	if str(q[1]).contains("مخالفة") and not ctl.paye: ctl.paye = true; payer(ctl.f); quitte(); if not game.headless: game.snd.sifflet.play()
	return false
func interrompt(p) -> void:      # il repart avant la fin : la sanction deja prononcee n'est pas appliquee deux fois
	var paye: bool = ctl.get("paye", false); ctl = {}; evades += 1; game.hud.dit("", "", 0.0); pap.coupe()
	if paye or acquitte: p.suite = "repart"
	else: faute = maxi(faute, 200) + 200; game.hud.say("هربت من المراقبة! الشرطة تطاردك", Color(1.0, 0.45, 0.35), 3.0)
func reprend(p) -> void:      # remonte et porte fermee : la poursuite repart
	if acquitte: p.suite = "repart"; equipe.erase(p); repart(p); p._va("libre"); return
	ch_t = 0.0; loin_t = 0.0; var b := 0; var bd := 1e9
	for i in trail.size(): var d: float = trail[i].distance_to(p.c.pos); if d < bd: bd = d; b = i
	if equipe.has(p):
		equipe.erase(p); if chase.is_empty() or faute == 0: p.suite = "repart"; repart(p); p._va("libre"); return
		_engage(p.c, b, p); p.c.fp = Vector2(p.c.pos.x, p.c.pos.z) + Vector2(p.c.dir.x, p.c.dir.z) * p.c.zf; p.c.rp = Vector2(p.c.pos.x, p.c.pos.z) - Vector2(p.c.dir.x, p.c.dir.z) * p.c.za
	else: p.q.i = mini(b, maxi(0, trail.size() - 2)); p.q.u = 0.0
func repart(p) -> void:
	chase = chase.filter(func(q): return q.p != p); for i in chase.size(): chase[i].rang = i
	var v: float = p.c.v; life.rejoin(p.c); p.c.v = minf(p.c.v, v); if not libres.has(p): libres.append(p)
	if chase.is_empty(): stop_ok = false; stop_t = 0.0; faute = 0; acquitte = false; plaque = 0; motif = ""
	elif faute == 0: fin(false)      # la seconde patrouille reprend aussi sa route

func conduit(q: Dictionary, dt: float, keep: float, gare: bool) -> void:
	if not q.has("vol"): q.vol = Volant.new(self, q)
	q.vol.tick(dt, keep, gare)
## le trace du joueur, ramene sur la chaussee : trottoirs, places et rebonds ne regardent pas la voiture
func _rue(p: Vector3) -> Vector3:
	var a := Vector2(p.x, p.z); var A := K.nearest(a, [], p.y); if A.is_empty() or float(A[4]) > 22.0: return p
	var m := maxf(0.6, K.half(A[0]) - 1.35); if float(A[4]) <= m: return p
	var z: Vector2 = (A[3] as Vector2) + (a - (A[3] as Vector2)).normalized() * m; return Vector3(z.x, p.y, z.y)

func _tick_chase(dt: float) -> void:
	for p in equipe.duplicate(): p.tick(dt)
	for p in libres.duplicate():
		p.tick(dt)
		if p.fini: libres.erase(p); if p.post != null: _remet(p.post)
	if arret > 0.0:      # version legere (telephone et site) : arret court, sans descente
		arret -= dt; for q in chase: q.c.v = 0.0
		if arret <= 0.0: stop_ag = null; fin(false); game.hud.say("انطلق، واحترم السرعة", Color.WHITE, 2.5)
		return
	if chase.is_empty(): force = false; colle = 0.0; return
	_detecte(dt); var near := 1e9; var roule := true; var leger := true
	for q in chase.duplicate():
		if q.p != null: q.p.tick(dt); leger = false; roule = roule and q.p.et in ["conduite", "gare"]
		else: conduit(q, dt, 8.5 + 9.0 * q.rang, false)
		near = minf(near, q.c.pos.distance_to(bike.position))
	near_ = near; if absf(bike.v) > 3.0 and not stop_ok: fui += dt
	if chase.is_empty() or not roule or acquitte: return
	ch_t += dt
	if leger:
		if near < 13.0 and stop_ok: pris_t += dt
		if pris_t > 0.3: _pris(); return
	elif near < 45.0 and not stop_ok and absf(bike.v) > 3.0: dit_t -= dt; if dit_t <= 0.0: dit_t = 7.0; game.hud.dit("مكبر الصوت", "السلام عليكم، حبّس على اليمين من فضلك", 3.0); repliques.append("السلام عليكم، حبّس على اليمين من فضلك")
	if not leger:
		if near < 17.0 + 0.25 * absf(bike.v) + (0.0 if bike.auto == null else 1.5) and not stop_ok and absf(bike.v) > 1.0 and bike.fall <= 0.0: colle += dt * (1.5 if absf(bike.v) < 9.0 else 1.0)
		else: colle = maxf(0.0, colle - dt * 0.6)
		if colle >= COLLE and not force: force = true; game.hud.say("الشرطة أوقفتك", Color(1.0, 0.6, 0.4), 3.0)
		if force and absf(bike.v) < 0.35: force = false; colle = 0.0; stop_ok = true; stop_p = bike.position; bouge_t = 0.0
	loin_t = loin_t + dt if near > 135.0 else 0.0
	if loin_t > 7.0 or ch_t > 90.0 and near > 40.0: fin(true)
var dit_t := 0.0; var motif := ""; var colle := 0.0; var force := false; var near_ := 1e9; const COLLE := 12.0      # colle : temps passe avec la patrouille juste derriere ; au bout, elle le range de force
func _pris() -> void:
	var f := montant(); payer(f); plaque = 0; game.hud.say("أوقفتك الشرطة   غرامة %d دج" % f, Color(1.0, 0.5, 0.4), 4.5); arret = 4.2; pris_t = 0.0; faute = 0; if not game.headless: game.snd.sifflet.play()
	var c = chase[0].c; var r := Vector3(-bike.fwd().z, 0, bike.fwd().x); var p := bike.position + bike.fwd() * 1.3 - r * 1.25; p.y = city.base_y(p); var l := bike.position - p; l.y = 0.0; stop_ag = {k = _ty(c.kind), x = Transform3D(Basis.looking_at(l.normalized(), Vector3.UP), p)}

var fouilles := 0
func tick(dt: float) -> void:
	_tick_mobile(dt)
	kmh = absf(bike.v) * 3.6; _limite(); _trail(); _tick_radars(dt); _tick_posts(dt); _tick_chase(dt); _vie_posts(dt); _place(bike.position)
