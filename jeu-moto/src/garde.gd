class_name Garde
extends Node3D
## Securite routiere : radars fixes, amendes, barrages tenus par des agents, poursuites.
## La police ne sort que pour une raison : un radar declenche ou un barrage force.
var game: Node; var city: City; var life: Life; var K: Carte; var bike: Bike
var radars: Array = []      # {pos, dir, lim, n (noeud), lens, t}
var posts: Array = []       # barrages : {pos (ligne d'arret), dir, r, e, rev, ln, kind, ag (agents), t, ordre, att, fait}
var rng := RandomNumberGenerator.new()
var amendes := 0; var total := 0; var kmh := 0.0
const LIB := {80: "80", 60: "60", 40: "40"}

func setup(g: Node) -> void:
	game = g; city = g.city; life = g.life; K = city.K; bike = g.bike; life.garde = self; rng.seed = 7
	_agents(); _radars(); _posts()
	flash = OmniLight3D.new(); flash.omni_range = 34.0; flash.light_energy = 0.0; flash.visible = false; flash.shadow_enabled = false; add_child(flash)

## vitesse permise : rocade 80, avenues et ponts 60, quartiers 40
func limite(e: int) -> int:
	match K.etype(e):
		1: return 80
		2, 4, 6, 7, 8: return 60
	return 40
var lim_now := 80
func _limite() -> void: if not life.pe.is_empty(): lim_now = limite(life.pe[0])

# ---------------------------------------------------------------- radars
var flash: OmniLight3D; var flash_t := 0.0
func _disc(p: Node3D, txt: String, y: float, s := 0.42) -> void:      # panneau rond de limitation
	var g := Geo.new(); var wh := StandardMaterial3D.new(); wh.albedo_color = Color(0.92, 0.92, 0.9); wh.roughness = 0.45; var rd := StandardMaterial3D.new(); rd.albedo_color = Color(0.72, 0.02, 0.02); rd.roughness = 0.45
	g.tube(rd, Vector3(0, y, 0), Vector3(0, y, 0.03), s, s, 28); g.tube(wh, Vector3(0, y, 0.03), Vector3(0, y, 0.036), s * 0.76, s * 0.76, 28); g.node(p, false, 260.0); _lab(p, txt, Vector3(0, y - 0.02, 0.045), 150, s * 0.0062, Color(0.02, 0.02, 0.02))
func _lab(p: Node3D, txt: String, at: Vector3, fs: int, px: float, c := Color.WHITE) -> void:
	var lb := Label3D.new(); lb.text = txt; lb.font = load("res://assets/Tajawal-Bold.ttf"); lb.font_size = fs; lb.pixel_size = px; lb.outline_size = 0; lb.position = at; lb.shaded = true; lb.visibility_range_end = 150.0; lb.double_sided = false; lb.modulate = c; p.add_child(lb)
func _stand(p: Vector3, d: Vector3) -> Node3D:      # d : sens de marche ; le panneau regarde les conducteurs
	var n := Node3D.new(); n.transform = Transform3D(Basis.looking_at(d, Vector3.UP), p); add_child(n); return n
func _pole(n: Node3D, h: float, x := 0.0) -> void: var g := Geo.new(); g.tube(city.M.metal, Vector3(x, 0, -0.03), Vector3(x, h, -0.03), 0.035, 0.035, 8, Color(0.42, 0.43, 0.44)); g.node(n, false, 200.0)
func _radars() -> void:
	var a := FileAccess.get_file_as_bytes("res://carte/radars.bin").to_float32_array() if Carte.VILLE == 0 else PackedFloat32Array()
	for i in a.size() / 9:
		var q := a.slice(i * 9, i * 9 + 9); var d := Vector3(q[7], 0, q[8]).normalized(); var lim := int(q[2]); var p := Vector3(q[3], K.height(q[3], q[4]) + City.CURB, q[4])
		var n := _stand(p, d); var g := Geo.new(); var gr := Color(0.40, 0.42, 0.44); var dk := Color(0.015, 0.015, 0.018)
		g.box(city.M.paint, Vector3(0, 0.45, 0), Vector3(0.30, 0.90, 0.26), Color(0.20, 0.21, 0.22)); g.box(city.M.paint, Vector3(0, 1.32, 0), Vector3(0.58, 0.86, 0.46), gr); g.box(city.M.paint, Vector3(0, 1.79, 0), Vector3(0.64, 0.06, 0.52), Color(0.22, 0.23, 0.24))
		g.box(city.M.paint, Vector3(0, 1.46, 0.235), Vector3(0.40, 0.24, 0.012), dk); g.box(city.M.paint, Vector3(0, 1.12, 0.235), Vector3(0.40, 0.20, 0.012), dk); g.tube(city.M.chrome if city.M.has("chrome") else city.M.metal, Vector3(-0.09, 1.46, 0.235), Vector3(-0.09, 1.46, 0.27), 0.075, 0.075, 16, Color(0.05, 0.05, 0.07))
		for k in 4: g.box(city.M.paint, Vector3(-0.225 + k * 0.15, 0.955, 0.235), Vector3(0.075, 0.07, 0.012), Color(0.85, 0.62, 0.02))
		g.node(n, true, 260.0); city.circles.append(Vector3(p.x, p.z, 0.4))
		var s := Vector3(q[5], K.height(q[5], q[6]) + City.CURB, q[6]); var m := _stand(s, d); _pole(m, 2.75); _disc(m, str(lim), 2.42); var pg := Geo.new(); pg.box(city.M.paint, Vector3(0, 1.72, 0.012), Vector3(0.78, 0.34, 0.02), Color(0.9, 0.9, 0.88)); pg.node(m, false, 200.0); _lab(m, "رادار", Vector3(0, 1.70, 0.03), 90, 0.0030, Color(0.02, 0.02, 0.02)); city.circles.append(Vector3(s.x, s.z, 0.18))
		radars.append({pos = p, dir = d, lim = lim, x = 1e9, t = 0.0})
func _tick_radars(dt: float) -> void:
	var p := bike.position; var f := bike.fwd()
	for r in radars:
		r.t = maxf(0.0, r.t - dt); var d: Vector3 = p - r.pos
		if absf(d.x) + absf(d.z) > 60.0: r.x = 1e9; continue
		var x: float = d.dot(r.dir) + 5.0; var side: float = absf(d.cross(r.dir).y)      # la photo se prend 5 m avant le boitier
		if r.x < 0.0 and x >= 0.0 and r.x > -8.0 and side < 17.0 and f.dot(r.dir) > 0.5 and r.t <= 0.0 and kmh > r.lim + 4.0 and bike.fall <= 0.0: r.t = 6.0; _photo(r)
		r.x = x
	if flash_t > 0.0: flash_t -= dt; flash.light_energy = 26.0 * clampf(flash_t / 0.16, 0.0, 1.0); flash.visible = flash_t > 0.0
static func amende(over: float) -> int: return 200 if over <= 20.0 else 400 if over <= 40.0 else 800
func _photo(r: Dictionary) -> void:
	var over: float = kmh - r.lim; var f := amende(over); flash.position = r.pos + Vector3.UP * 1.5 - r.dir * 0.6; flash_t = 0.22; game.hud.flash = 1.0; if game.snd.has("flash") and not game.headless: game.snd.flash.play()
	payer(f); game.hud.say("رادار! %d كم/س والحد %d   غرامة %d دج" % [int(kmh), r.lim, f], Color(1.0, 0.55, 0.45), 4.0); poursuite(1 if over <= 40.0 else 2, f)
func payer(f: int) -> void: game.money = maxi(0, game.money - f); amendes += 1; total += f; game.hud.pop("-%d دج" % f)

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
			var d: float = a.x.origin.distance_to(pp); var l := 0 if d < (45.0 if Gfx.HQ else 22.0) else 1; var i: int = n[a.k][l]; if i >= 12: continue
			var ph: float; if a.g: ph = (0.4375 * (0.5 - 0.5 * cos(ft * 1.4))) if q.signe == "stop" else 0.5 + 0.4375 * fposmod(ft * 0.85, 1.0)
			else: ph = fposmod(ft * 0.16 + a.f, 1.0)
			n[a.k][l] = i + 1; mm_ag[a.k][l].set_instance_transform(i, a.x); mm_ag[a.k][l].set_instance_custom_data(i, Color(ph, 0.0 if a.g else 1.0, 0.75, 0.0))
			if a.arme != "": mm_ar[a.arme].set_instance_transform(w[a.arme], a.x * Transform3D(Basis.looking_at(CANON.normalized(), Vector3.UP), GRIP)); mm_ar[a.arme].set_instance_custom_data(w[a.arme], Color(0, 0, 0, 0)); w[a.arme] += 1
	if stop_ag != null:
		var i: int = n[stop_ag.k][0]; if i < 12: n[stop_ag.k][0] = i + 1; mm_ag[stop_ag.k][0].set_instance_transform(i, stop_ag.x); mm_ag[stop_ag.k][0].set_instance_custom_data(i, Color(0.2, 0.0, 0.75, 0.0))
	for k in mm_ag: for l in 2: mm_ag[k][l].visible_instance_count = n[k][l]
	for k in mm_ar: mm_ar[k].visible_instance_count = w[k]

# ---------------------------------------------------------------- barrages dans la rue
func _posts() -> void:
	var a := FileAccess.get_file_as_bytes("res://carte/barrages.bin").to_float32_array() if Carte.VILLE == 0 else PackedFloat32Array(); var per := {}; var kinds := ["gend", "gend", "patrol", "bri", "police"]
	for i in a.size() / 8:
		var q := a.slice(i * 8, i * 8 + 8); var e := int(q[0]); var rev := q[1] > 0.5; var d := Vector3(q[5], 0, q[6]).normalized(); var r := Vector3(-d.z, 0, d.x); var roc := K.etype(e) == 1; var ln := 1 if roc else 0; var px := K.lane(e, rev, ln); var bd := q[7]; var kd: String = kinds[i % kinds.size()]
		var at := func(x: float, f: float, up := 0.0) -> Vector3: var z := Vector2(q[3], q[4]) + Vector2(r.x, r.z) * x + Vector2(d.x, d.z) * f; return Vector3(z.x, K.height(z.x, z.y) + up, z.y)
		# vehicules en chicane, poses en travers des files fermees
		var V := [[3.7, 5.0, 0.62], [12.0, -5.0, -0.62]] if roc else [[px + 5.0, 4.0, -0.62], [bd - 1.25, -10.0, 0.0]]
		for v in V:
			var c := life._new_car(kd); c.fix = true; c.e = -2; c.pos = at.call(v[0], v[1]); c.tilt = Basis.looking_at(d.rotated(Vector3.UP, v[2]), Vector3.UP); c.dir = -c.tilt.z; life.cars.append(c)
		var g := Geo.new(); var L := []
		for k in 8: L.append([lerpf(15.0 if roc else bd - 0.5, px + 2.15, k / 7.0), -44.0 + k * 3.9]); if roc: L.append([lerpf(2.0, px - 2.15, k / 7.0), -44.0 + k * 3.9])
		for k in 8: L.append([px + 2.15, -12.5 + k * 4.0]); if roc: L.append([px - 2.15, -12.5 + k * 4.0])
		if not roc: for k in 10: L.append([maxf(0.15, px - 1.95), -34.0 + k * 5.0])
		for c in L: _cone(g, at.call(c[0], c[1], 0.01))
		var nd := Node3D.new(); add_child(nd); g.node(nd, true, 240.0)
		# panneaux d'approche et STOP
		for k in 2:
			var p: Vector3 = at.call(bd + 0.7, [-82.0, -52.0][k], City.CURB); var n := _stand(p, d); _pole(n, 2.6, -0.55); _pole(n, 2.6, 0.55); var pg := Geo.new(); var bl := Color(0.0, 0.12, 0.05) if kd == "gend" else Color(0.01, 0.05, 0.30); pg.box(city.M.paint, Vector3(0, 1.95, 0.0), Vector3(1.62, 1.02, 0.03), Color(0.88, 0.88, 0.85)); pg.box(city.M.paint, Vector3(0, 1.95, 0.012), Vector3(1.52, 0.92, 0.02), bl); pg.node(n, false, 260.0); _lab(n, ["حاجز أمني\nخفف السرعة", "الدرك الوطني\nاستعد للتوقف" if kd == "gend" else "الشرطة\nاستعد للتوقف"][k], Vector3(0, 1.94, 0.03), 60, 0.0046); city.circles.append(Vector3(p.x, p.z, 0.5))
		var sp: Vector3 = at.call(px + 2.75, -16.5); var sn := _stand(sp, d); _pole(sn, 1.75); var sg := Geo.new(); var rd := StandardMaterial3D.new(); rd.albedo_color = Color(0.70, 0.015, 0.02); rd.roughness = 0.4; var wh := StandardMaterial3D.new(); wh.albedo_color = Color(0.92, 0.92, 0.9); sg.tube(wh, Vector3(0, 1.75, 0), Vector3(0, 1.75, 0.02), 0.40, 0.40, 8); sg.tube(rd, Vector3(0, 1.75, 0.02), Vector3(0, 1.75, 0.03), 0.365, 0.365, 8); sg.box(city.M.metal, Vector3(0, 0.03, 0), Vector3(0.5, 0.06, 0.5), Color(0.1, 0.1, 0.1)); sg.node(sn, false, 200.0); _lab(sn, "STOP\nقف", Vector3(0, 1.74, 0.04), 80, 0.0030); city.circles.append(Vector3(sp.x, sp.z, 0.3))
		var ty := _ty(kd); var ar := "ak" if kd != "police" and kd != "bri" else "fort"; var ag := []
		var F := [[px + 2.72, -13.0, true, "", 0.10], [px + 3.3, -5.5, false, ar, 0.35], [(px - 2.9) if roc else bd - 1.6, -2.0 if roc else -16.0, false, ar, -0.3 if roc else 0.4], [(px - 3.4) if roc else px + 3.4, 9.0, false, ar, 2.6]]
		for w in F: var p: Vector3 = at.call(w[0], w[1]); ag.append({k = ty, g = w[2], arme = w[3], x = Transform3D(Basis.looking_at(-d, Vector3.UP) * Basis(Vector3.UP, w[4]), p), f = rng.randf()}); city.circles.append(Vector3(p.x, p.z, 0.34))
		var b := {id = i, pos = at.call(px, -12.0), dir = d, r = r, e = e, rev = rev, ln = ln, kind = kd, ag = ag, signe = "va", tient = false, t = 0.0, ordre = false, att = 0.0, vu = false, fait = 0.0, lib = 0.0, mg = null}
		posts.append(b); life.barr.append(b)
func _cone(g: Geo, o: Vector3) -> void:
	var or_ := Color(0.95, 0.20, 0.02); var wh := Color(0.85, 0.85, 0.82); var m = city.M.paint
	g.box(m, o + Vector3.UP * 0.02, Vector3(0.36, 0.04, 0.36), Color(0.03, 0.03, 0.03)); g.tube(m, o, o + Vector3.UP * 0.24, 0.15, 0.105, 10, or_); g.tube(m, o + Vector3.UP * 0.24, o + Vector3.UP * 0.42, 0.105, 0.065, 10, wh); g.tube(m, o + Vector3.UP * 0.42, o + Vector3.UP * 0.66, 0.065, 0.022, 10, or_)
## le joueur au barrage : ralentir ; parfois on lui demande de s'arreter, puis on le laisse passer. Forcer le passage declenche la poursuite.
func _tick_posts(dt: float) -> void:
	var p := bike.position; var v := absf(bike.v)
	for b in posts:
		b.fait = maxf(0.0, b.fait - dt); b.lib = maxf(0.0, b.lib - dt); b.signe = "stop" if b.tient or b.ordre else "va"
		var d: Vector3 = b.pos - p; var f := d.dot(b.dir)
		if absf(f) > 130.0 or absf(d.cross(b.dir).y) > 18.0: b.vu = false; b.ordre = false; b.att = 0.0; continue
		if f > 0.0 and f < 95.0 and not b.vu and bike.fwd().dot(b.dir) > 0.5 and b.fait <= 0.0:
			b.vu = true; b.ordre = chase.is_empty() and rng.randf() < 0.45; b.att = 0.0; game.hud.say("حاجز أمني، خفف السرعة", Color(0.55, 0.78, 1.0), 3.0)
		if not b.vu: continue
		if f > 0.0 and f < 42.0 and v > 12.5 and b.t <= 0.0: b.t = 6.0; b.ordre = true; if not game.headless: game.snd.sifflet.play()
		b.t = maxf(0.0, b.t - dt)
		if b.ordre and f < 34.0 and f > -3.0:
			if game.hud.msg_t <= 0.3: game.hud.say("قف! مراقبة", Color(1.0, 0.75, 0.35), 1.0)
			if v < 1.0 and f < 16.0: b.att += dt
			if b.att > 2.6: b.ordre = false; b.lib = 6.0; game.hud.say("تفضل، طريق السلامة", Color(0.6, 1.0, 0.7), 3.0)
		if f <= -3.0:      # la ligne est franchie
			b.vu = false; b.fait = 25.0
			if (b.ordre and v > 3.0) or v > 13.9: b.ordre = false; game.hud.say("هربت من الحاجز! الشرطة تطاردك", Color(1.0, 0.45, 0.35), 4.0); poursuite(2, 800, b)
			b.ordre = false

# ---------------------------------------------------------------- poursuite
var chase: Array = []; var trail := PackedVector3Array(); var faute := 0; var ch_t := 0.0; var loin_t := 0.0; var pris_t := 0.0; var arret := 0.0; var stop_ag = null
func _trail() -> void:
	var p := bike.position; if trail.is_empty() or (chase.is_empty() and trail[-1].distance_to(p) > 40.0): trail = PackedVector3Array([p]); return
	if trail[-1].distance_to(p) > 1.5: trail.append(p)
	if trail.size() > 260:
		var cut := trail.size() - 220; trail = trail.slice(cut); for q in chase: q.i -= cut
func poursuite(n: int, f: int, b = null) -> void:
	faute = maxi(faute, f); ch_t = 0.0; loin_t = 0.0
	var roc := lim_now == 80; var want: Array = ["gend", "patrol"] if roc else ["police", "patrol"]; if b != null: want = [b.kind, "patrol" if b.kind != "patrol" else "police"]
	for k in n:
		if chase.size() >= 2: return
		for c in life.cars:
			if c.kind != want[k % 2] or c.fix: continue
			life._out(c); life._calm(c); var i := -1; var L := 0.0
			for j in range(trail.size() - 1, 0, -1): L += trail[j].distance_to(trail[j - 1]); if L > 62.0 + 16.0 * k: i = j - 1; break
			var P: Vector3; var d: Vector3
			if i >= 0: P = trail[i]; d = (trail[i + 1] - trail[i]).normalized()
			else:      # trace trop courte : elle arrive par la rue, derriere
				i = 0; P = trail[0]; d = bike.fwd(); var q := life._along(-(70.0 + 16.0 * k))
				if not q.is_empty():
					var h := life.pfw; P = game._sur(q[0], q[1], q[2]); d = life.pfw; life.pfw = h; var T := PackedVector3Array(); var nb := int(trail[0].distance_to(P) / 2.0)
					for m in nb: T.append(P.lerp(trail[0], m / float(nb)))
					for x in chase: x.i += T.size()
					T.append_array(trail); trail = T; if trail.size() > 1: d = (trail[1] - trail[0]).normalized()
			c.e = -3; c.fix = true; c.chase = true; c.sir = true; c.v = maxf(9.0, absf(bike.v) * 0.8); var fw := Vector2(d.x, d.z).normalized(); c.fp = Vector2(P.x, P.z); c.rp = c.fp - fw * (c.zf + c.za); life._pose(c, c.fp, fw); chase.append({c = c, i = i, u = 0.0, o = 0.0, w = 0.0}); break
	if not chase.is_empty(): life.alerte = ""
func fin(ok: bool) -> void:
	for q in chase: life.rejoin(q.c)
	chase.clear(); faute = 0; pris_t = 0.0; loin_t = 0.0
	if ok: game.hud.say("أفلتّ من الشرطة", Color(0.6, 1.0, 0.7), 3.0)
func vide() -> void: for q in chase: life._out(q.c); q.c.fix = false; q.c.chase = false; q.c.sir = false
func remise() -> void: vide(); chase.clear(); trail = PackedVector3Array(); faute = 0; arret = 0.0; stop_ag = null; pris_t = 0.0; for b in posts: b.vu = false; b.ordre = false; b.fait = 0.0
func _tick_chase(dt: float) -> void:
	if arret > 0.0:
		arret -= dt; for q in chase: q.c.v = 0.0
		if arret <= 0.0: stop_ag = null; fin(false); game.hud.say("انطلق، واحترم السرعة", Color.WHITE, 2.5)
		return
	if chase.is_empty(): return
	ch_t += dt; var pv := absf(bike.v); var near := 1e9
	for q in chase:
		var c = q.c; var gap := 0.0; var n := trail.size()
		if n < 2: continue
		q.i = clampi(q.i, 0, n - 2)
		for j in range(q.i, n - 1): gap += trail[j].distance_to(trail[j + 1])
		gap += trail[-1].distance_to(bike.position) - q.u; var keep := 8.5 + 9.0 * chase.find(q); var want := clampf(pv + (gap - keep) * 0.42, 0.0, 39.0); if gap < keep - 2.0: want = 0.0
		# circulation devant : on deborde du cote libre, sinon on suit
		var off := 0.0; var fw: Vector3 = c.dir; var r := Vector3(-fw.z, 0, fw.x)
		for o in life._near(c.pos):
			if is_same(o, c) or o.chase: continue
			var d: Vector3 = o.pos - c.pos; var f := d.dot(fw); var s := d.dot(r) + 0.0; if f < 0.0 or f > 10.0 + c.v * 1.1 or absf(s - q.o * 0.0) > 2.2: continue
			off = -2.5 if s >= 0.0 else 2.5; if f < c.hl + o.hl + 2.5 and absf(s) < c.hw + o.hw + 0.1: want = minf(want, maxf(2.5, o.v))
		q.o = move_toward(q.o, off, dt * 3.2); var v0: float = c.v; c.v = move_toward(c.v, want, (6.5 if want > c.v else 10.0) * dt); c.dive = lerpf(c.dive, clampf((c.v - v0) / maxf(dt, 0.004) * 0.0042, -0.034, 0.016), minf(1.0, dt * 6.0))
		var ds: float = c.v * dt; q.u += ds; c.spin = fposmod(c.spin - ds / c.r, TAU)
		while q.i < n - 2 and q.u > trail[q.i].distance_to(trail[q.i + 1]): q.u -= trail[q.i].distance_to(trail[q.i + 1]); q.i += 1
		var a := trail[q.i]; var b := trail[q.i + 1]; var L := maxf(0.01, a.distance_to(b)); var pt := a.lerp(b, clampf(q.u / L, 0.0, 1.0)); var t := trail[mini(n - 1, q.i + 3)] - trail[maxi(0, q.i - 2)]; t.y = 0.0; t = t.normalized() if t.length() > 0.1 else c.dir
		q.w = lerpf(q.w, q.o, minf(1.0, dt * 4.0)); var tr := Vector3(-t.z, 0, t.x); var F := Vector2(pt.x + tr.x * q.w, pt.z + tr.z * q.w); var F0: Vector2 = c.fp; F = F0.lerp(F, minf(1.0, dt * 14.0)) if F0.distance_to(F) < 6.0 else F; c.fp = F
		var wb: float = c.zf + c.za; var rv: Vector2 = (F - c.rp).normalized(); if rv.dot(Vector2(t.x, t.z)) < 0.0: rv = Vector2(t.x, t.z)
		c.rp = F - rv * wb; life._pose(c, F, rv); near = minf(near, c.pos.distance_to(bike.position))
	if near < 13.0 and (pv < 2.0 or bike.fall > 0.0): pris_t += dt
	else: pris_t = maxf(0.0, pris_t - dt)
	if pris_t > 1.4: _pris(); return
	loin_t = loin_t + dt if near > 135.0 else 0.0
	if loin_t > 7.0 or ch_t > 80.0: fin(true)
func _pris() -> void:
	var f := faute * 2; payer(f); game.hud.say("أوقفتك الشرطة   غرامة %d دج" % f, Color(1.0, 0.5, 0.4), 4.5); arret = 4.2; pris_t = 0.0; faute = 0; if not game.headless: game.snd.sifflet.play()
	var c = chase[0].c; var r := Vector3(-bike.fwd().z, 0, bike.fwd().x); var p := bike.position + bike.fwd() * 1.3 - r * 1.25; p.y = city.base_y(p); var l := bike.position - p; l.y = 0.0; stop_ag = {k = _ty(c.kind), x = Transform3D(Basis.looking_at(l.normalized(), Vector3.UP), p)}

func tick(dt: float) -> void:
	kmh = absf(bike.v) * 3.6; _limite(); _trail(); _tick_radars(dt); _tick_posts(dt); _tick_chase(dt); _place(bike.position)
