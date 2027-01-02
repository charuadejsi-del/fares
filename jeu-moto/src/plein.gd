class_name Plein
extends Visite
## PC : le plein. Le pilote coupe le moteur et descend ; le pompiste decroche le pistolet, le tuyau suit jusqu'au reservoir, le compteur tourne,
## puis il raccroche, encaisse de la main a la main, et le pilote remonte en selle. Marche et mains viennent de visite.gd.
const RES := {tmax = Vector3(0, 0.71, -0.12), s1000 = Vector3(0, 0.98, -0.14), vmax = Vector3(0, 1.05, -0.24), r3 = Vector3(0, 1.00, -0.14), r15 = Vector3(0, 0.94, -0.12), cuxi = Vector3(0, 0.78, 0.13)}      # bouchon du reservoir, repere du chassis
const PRIX := Partie.PRIX_L
const BONJOUR := ["السلام عليكم، نعمّرلك كامل؟", "مرحبا بيك خويا، نعمّرو؟", "أهلا، حبّس المحرك ونعمّرلك"]
const MERCI := ["صحّيت خويا، طريق السلامة", "يعطيك الصحة، بالسلامة", "بارك الله فيك، رد بالك على روحك"]
var P: Pompe; var pe := ""; var pu := 0.0; var F := Vector3.ZERO; var A := Vector3.ZERO; var Q := Vector3.ZERO; var V := Vector3.ZERO; var W := Vector3.ZERO; var litres := 0.0; var da := 0.0; var besoin := 0.0; var bourse := 0; var debit := 0.5; var stop := false; var paye := false; var servi := false; var xf := Transform3D.IDENTITY; var pres: Array = []; var son: AudioStreamPlayer3D; var ui: CanvasLayer; var ec: Control; var pv := ""; var pvt := 0.0; var pc := Vector3.ZERO; var po := Vector3.ZERO; var pf := 40.0; var dit0 := false; var corr := Vector3.ZERO; var col: MeshInstance3D

static var raison := ""
static func res(b: Bike) -> Vector3: return Vector3(b.auto.hw - 0.01, 0.80, b.RZ + 0.06) if b.auto != null else RES.get(b.modele, RES.tmax)      # voiture : trappe a l'arriere droit
static func bouchon(b: Bike) -> Vector3: return b.chassis.global_transform * res(b)
static func proche(jeu: Node) -> Pompe:      # appareil dont le tuyau atteint le reservoir
	var f := bouchon(jeu.bike); var m: Pompe = null; var bd := 3.55
	for p: Pompe in jeu.city.distrib: var d := p.repos_g().origin.distance_to(f); if d < bd and absf(p.global_position.y - jeu.bike.position.y) < 1.5: bd = d; m = p
	return m
static func lance(jeu: Node, n_: Pnj) -> Plein:
	if not Gfx.PC or n_ == null or n_.a == null or jeu.vis != null or jeu.bike.fall > 0.0 or absf(jeu.bike.v) > 1.3 or not jeu.garde.chase.is_empty() or jeu.garde.en_controle(): return null
	var p := proche(jeu); if p == null: return null
	var v := Plein.new(jeu, n_); v.P = p; var b_: Bike = jeu.bike; v.prox = jeu.life.cars.filter(func(c_): return c_.pos.distance_squared_to(b_.position) < 400.0); v.pres = jeu.city.distrib.filter(func(z): return z.global_position.distance_squared_to(b_.position) < 200.0)
	v.F = bouchon(b_); var R := Basis(Vector3.UP, b_.yaw); var sp := 1.0 if (R * Vector3.RIGHT).dot(p.global_position - b_.position) >= 0.0 else -1.0; var nb := p.global_basis.z.normalized(); if nb.dot(b_.position - p.global_position) < 0.0: nb = -nb
	v.Q = v._au_sol(p.global_position + p.global_basis.x.normalized() * (p.rep.origin.x - 0.10) + nb * (p.bord + 0.13)); var ok := false
	for z: float in [sp, -sp]:      # le pompiste se met du cote de l'appareil
		v.A = v._au_sol(Vector3(v.F.x, b_.position.y, v.F.z) + R * Vector3(z * 0.60, 0, 0)); if not v._dans_auto(v.A) and not v._chemin(v.Q, v.A).is_empty(): ok = true; break
	raison = "pompiste"; if not ok: return null
	raison = "pilote"
	for z: float in [-sp, sp]:
		v.s = z; var mp := v._monte_pt(); if jeu.garde.mur(b_.position, mp) or v._dans_auto(mp): continue
		for w0: Vector3 in [Vector3(z * 0.80, 0, 1.35), Vector3(z * 1.25, 0, 0.75), Vector3(z * 0.95, 0, -1.45)]:
			v.W = v._au_sol(b_.position + R * w0); if v._dans_auto(v.W) or v.W.distance_to(v.A) < 0.85: continue
			var L := v._chemin(mp, v.W); if L.is_empty(): raison = "chemin du pilote"; continue
			raison = "paiement"
			var d0 := v.Q - v.W; d0.y = 0.0
			for a: float in [0.0, 0.45, -0.45, 0.9, -0.9, 1.4, -1.4, 2.0, -2.0]:
				v.V = v._au_sol(v.W + d0.normalized().rotated(Vector3.UP, a) * Visite.ECART); if v._dans_auto(v.V) or v._sur_moto(v.V, v.V) or v._chemin(v.Q, v.V).is_empty(): continue
				v._pars(false, L, "", 0.0, false); v._ouvre(); return v
	return null
func _au_sol(p: Vector3) -> Vector3: p.y = g.city.ground_y(p + Vector3.UP * 0.5); return p
func _dans_auto(p: Vector3) -> bool:
	if super(p): return true
	for z: Pompe in pres: if Vector2(p.x - z.global_position.x, p.z - z.global_position.z).length() < 0.56: return true
	return false
func _ouvre() -> void:
	var at: Atelier = g.atelier; besoin = at.place_essence(); bourse = at.bourse(); debit = clampf(besoin / 13.0, 0.33, 0.95); P.affiche(0.0, 0.0); P.sol = Q.y; if g.life != null: n.regard = b.position
	_va(Q); _etape("vient"); if g.headless: return
	col = MeshInstance3D.new(); var go := Geo.new(); var me := Pompe._mat(Color(0.55, 0.56, 0.58), 0.3, 0.9); go.tube(me, Vector3(0, -0.02, 0), Vector3(0, 0.010, 0), 0.036, 0.034, 18); go.tube(Pompe._mat(Color(0.004, 0.004, 0.005), 0.9), Vector3(0, 0.0, 0), Vector3(0, 0.0125, 0), 0.026, 0.026, 16); col.mesh = go.mesh(); b.chassis.add_child(col); col.position = res(b); col.visible = false      # col du reservoir, ouvert pendant le plein
	son = AudioStreamPlayer3D.new(); son.stream = _moteur(); son.unit_size = 5.0; son.volume_db = -60.0; g.add_child(son); son.global_position = P.global_position + Vector3.UP; son.play()
	ui = CanvasLayer.new(); ui.layer = 3; g.add_child(ui); ec = Control.new(); ec.set_anchors_preset(Control.PRESET_FULL_RECT); ec.mouse_filter = Control.MOUSE_FILTER_IGNORE; ui.add_child(ec); ec.draw.connect(_dessine)
## ronronnement de la pompe : secteur a 50 Hz et ecoulement, calcule une fois
static var _wav: AudioStreamWAV = null
static func _moteur() -> AudioStreamWAV:
	if _wav != null: return _wav
	var N := 22050; var D := PackedByteArray(); D.resize(N * 2); var b1 := 0.0; var b2 := 0.0; var r_ := RandomNumberGenerator.new(); r_.seed = 7
	for i in N:
		var t := i / 22050.0; b1 += (r_.randf_range(-1, 1) - b1) * 0.22; b2 += (b1 - b2) * 0.35; var fo := minf(1.0, minf(i, N - i) / 900.0)
		D.encode_s16(i * 2, int(clampf(0.20 * sin(TAU * 50.0 * t) + 0.13 * sin(TAU * 100.0 * t + 0.6) + 0.07 * sin(TAU * 150.0 * t) + 0.03 * sin(TAU * 300.0 * t) + b2 * 0.42 * fo, -1, 1) * 30000.0))
	_wav = AudioStreamWAV.new(); _wav.format = AudioStreamWAV.FORMAT_16_BITS; _wav.mix_rate = N; _wav.data = D; _wav.loop_mode = AudioStreamWAV.LOOP_FORWARD; _wav.loop_begin = 0; _wav.loop_end = N; return _wav
func _va(z: Vector3) -> void:
	var L := _chemin(n.position, z); n.suit(L if not L.is_empty() else [z], 1.35)
func _etape(e: String) -> void: pe = e; pu = 0.0; journal.append("pompe " + e)
func arrete_toi() -> void: stop = true      # E : il en a assez
func repart() -> void: if servi: super()
func _tete_de(a_: Vector3, z: Vector3) -> float: return Vector2(a_.x - z.x, a_.z - z.z).length()
## ---- le pompiste ----
func _prise() -> Transform3D:      # pistolet dans le bouchon
	var h_ := F - n.position; h_.y = 0.0; var di := (h_.normalized() * 0.52 - Vector3.UP * 0.86).normalized(); var B := Basis.looking_at(di, Vector3.UP); return Transform3D(B, F - B * (Pompe.BEC + Vector3(0, 0, 0.055)))
func _pompiste(dt: float) -> void:
	var v := 1.8 if _presse() and pe != "coule" else 1.0; pu += dt * v; var ag: Agent = n.a; var bas := n.to_global(Vector3(0.25, 1.03, -0.36)); var porte := Transform3D(Basis.looking_at(-n.global_basis.z * 0.72 - Vector3.UP * 0.58, Vector3.UP), bas); var rp := P.repos_g(); ag.sans_papier = true; ag.parle = pe == "vient" and g.hud.rep_t > 0.0 or pe == "paie" and g.hud.rep_t > 0.0
	if n.bloque: n.bloque = false; n.position = {"vient": Q, "porte": A, "ramene": Q, "encaisse": V}.get(pe, n.position)
	match pe:
		"vient":
			n.regard = b.position if pu < 0.9 else rp.origin; if not dit0 and pu > 0.25: dit0 = true; g.hud.dit("عامل المحطة", BONJOUR[randi() % 3], 2.6)
			if n.arrive and pu > 0.5 and _tourne_vers(rp.origin): _etape("prend")
		"prend":
			n.regard = rp.origin; ag.main_d = rp.origin
			if pu > 0.60 and not P.tenu: P.tenu = true; xf = rp; _son("choc", -22.0)
			if P.tenu: var k_ := smoothstep(0.60, 1.05, pu); ag.main_d = rp.origin.lerp(bas, k_); xf = rp.interpolate_with(porte, k_)
			if pu > 1.1 and et not in ["descend", "casque"] and (s * _cote(A) < 0.0 or et == "face"): _va(A); _etape("porte")
		"porte":
			n.regard = F; ag.main_d = bas; xf = xf.interpolate_with(porte, 1.0 - exp(-dt * 12.0)); if n.arrive and _tourne_vers(F): _etape("visse")
		"visse":
			var z := _prise(); n.regard = F; var k_ := smoothstep(0.15, 0.95, pu); xf = porte.interpolate_with(z, k_); ag.main_d = bas.lerp(z.origin, k_)
			if pu > 1.15: _son("choc", -20.0); _etape("coule")
		"coule":
			var z := _prise(); xf = z; ag.main_d = z.origin; n.regard = F if fposmod(pu, 5.2) < 3.2 else P.global_position; var c_ := minf(debit * smoothstep(0.0, 0.8, pu) * dt * (3.0 if _presse() else 1.0), besoin - litres); if bourse > 0: c_ = minf(c_, maxf(0.0, (bourse - da) / PRIX))
			litres += c_; da = litres * PRIX; g.atelier.met_essence(c_); P.affiche(litres, ceilf(da))
			if litres >= besoin - 0.002 or bourse > 0 and da >= bourse - 0.5 or stop and pu > 0.6: _son("choc", -16.0); _etape("retire")
		"retire":
			var k_ := 1.0 - smoothstep(0.25, 0.95, pu); var z := _prise(); xf = porte.interpolate_with(z, k_); ag.main_d = bas.lerp(z.origin, k_); n.regard = F; if pu > 1.05: _va(Q); _etape("ramene")
		"ramene":
			n.regard = rp.origin; ag.main_d = bas; xf = xf.interpolate_with(porte, 1.0 - exp(-dt * 12.0)); if n.arrive and _tourne_vers(rp.origin): _etape("raccroche")
		"raccroche":
			n.regard = rp.origin; var k_ := smoothstep(0.05, 0.55, pu); ag.main_d = bas.lerp(rp.origin, k_); xf = porte.interpolate_with(rp, k_)
			if pu > 0.60 and P.tenu: P.repose(); _son("choc", -18.0)
			if pu > 0.85: ag.main_d = Vector3.INF; _va(V); _etape("encaisse")
		"encaisse":
			n.regard = pos; if n.arrive and et == "face" and _tourne_vers(pos): X = {sens = "paie", et = "sort", t = 0.0}; _etape("paie"); g.hud.dit("عامل المحطة", "%d دج خويا" % ceili(da) if bourse > 0 else "خليها عليا هذي المرة", 2.0)
		"paie": n.regard = pos; if X.is_empty(): servi = true; _etape("fin"); n.geste = "salut"; repart()
		"fin": n.regard = pos if pu < 1.6 else Vector3.INF; if pu > 1.6 and n.geste == "salut": n.geste = ""; g.atelier.rentre()
	# la paume rejoint la poignee : l'ecart entre la main voulue et la main obtenue est rattrape image apres image
	if P.tenu and ag.main_d != Vector3.INF:
		var pa: Vector3 = Papiers._main(ag, "R ").origin; var vo: Vector3 = xf * Vector3(0, -0.005, 0.035); corr = (corr + (vo - pa) * minf(1.0, dt * 9.0)).limit_length(0.13); ag.main_d = vo + corr
		if pe in ["porte", "ramene"]: xf.origin = xf.origin.lerp(xf.origin + pa - vo, 0.85)      # en marche, c'est le pistolet qui suit la main
	else: corr = corr.lerp(Vector3.ZERO, minf(1.0, dt * 6.0))
	ag.penche = move_toward(ag.penche, clampf(1.06 - (F.y - n.position.y), 0.0, 0.40) * 1.25 + 0.10 if pe in ["visse", "coule", "retire"] else 0.0, dt * 1.1)      # il se penche vers le reservoir, davantage s'il est bas
	if col != null: col.visible = pe in ["visse", "coule", "retire"]
	if P.tenu: P.tient(xf)
	if son != null: son.volume_db = lerpf(son.volume_db, -13.0 if pe == "coule" else -60.0, 1.0 - exp(-dt * (5.0 if pe == "coule" else 9.0))); son.pitch_scale = lerpf(son.pitch_scale, 1.10 if _presse() and pe == "coule" else 1.0, 1.0 - exp(-dt * 4.0))
func _cote(p: Vector3) -> float: return signf((Basis(Vector3.UP, b.yaw) * Vector3.RIGHT).dot(p - b.position))
func _tourne_vers(p: Vector3) -> bool: var d := p - n.position; return absf(wrapf(atan2(-d.x, -d.z) - n.rotation.y, -PI, PI)) < 0.14 or pu > 3.0
## ---- le pilote ----
func tick(dt: float) -> bool:
	if fini: return true
	if not is_instance_valid(n) or not is_instance_valid(P): _fin(); return true
	F = bouchon(b); var f := super(dt); if fini: return true
	_pompiste(dt); if ec != null: ec.queue_redraw()
	return f
func _face(dt: float) -> void:
	var c_ := n.position if pe in ["vient", "encaisse", "paie", "fin"] else F.lerp(n.position, 0.4); _vise(c_, dt, 2.4); var but: Array = REPOS.duplicate(true); var tl := -0.10
	if not X.is_empty(): but = _regle(dt); tl = 0.0
	elif fposmod(tps, 11.0) < 4.5 and pe == "coule": but = [[Vector3(-0.21, 0.98, -0.02), Vector3(0.75, -0.35, -0.5), Vector3(0.2, 0.3, 1), 0.5], REPOS[1]]      # une main sur la hanche
	_debout(dt, but, tl, 0.03, 7.0)
func _regle(dt: float) -> Array:      # les billets passent du pilote au pompiste
	X.t += dt * (1.8 if _presse() else 1.0); var t: float = X.t; var ag: Agent = n.a; var bi: MeshInstance3D = g.garde.pap.billets; var but: Array = REPOS.duplicate(true); var q := _milieu(); var lo := _local(q) + Vector3(0, -0.01, 0.05)
	if bourse <= 0: bi.visible = false; if t > 1.9: X = {}; paye = true
	if bourse <= 0: return but
	if t < 0.55: but[1] = [Vector3(0.05, 1.22, -0.20), Vector3(-0.85, 0.15, 0.25), Vector3(0.1, 0.1, 1), 0.35]
	elif t < 1.45: but[1] = [lo, Vector3(-0.15, 0.10, -1), Vector3(-0.45, 0.85, 0), 0.30]
	if t > 0.75 and t < 1.75: ag.main_d = q
	elif t >= 1.75 and t < 2.3: ag.main_d = n.to_global(Vector3(0.21, 0.94, -0.06))
	elif t >= 2.3: ag.main_d = Vector3.INF
	bi.visible = t > 0.40 and t < 2.15; if bi.visible: bi.global_transform = Papiers._main(r if t < 1.38 else ag, "R ")
	if t > 1.38 and not paye: _encaisse(); g.hud.dit("عامل المحطة", MERCI[randi() % 3], 2.4)
	if t > 2.5: X = {}
	return but
func _encaisse() -> void:
	if paye: return
	paye = true; if litres > 0.0 and bourse > 0: g.atelier.regle_essence(mini(ceili(da), bourse)); _son("coin")
func _fin() -> void:
	_encaisse(); if is_instance_valid(P) and P.tenu: P.repose()
	if is_instance_valid(son): son.queue_free()
	if is_instance_valid(ui): ui.queue_free()
	if is_instance_valid(col): col.queue_free()
	son = null; ui = null; ec = null; if is_instance_valid(n) and n != null: n.geste = ""; n.regard = Vector3.INF; if n.a != null: n.a.main_d = Vector3.INF; n.a.penche = 0.0
	g.atelier.rentre(); super()
## ---- camera ----
func filme(cam: Camera3D, dt: float) -> void:
	if fini: return
	if et in ["descend", "casque", "tourne", "remonte"] or et == "marche" and retour: pv = ""; super(cam, dt); return
	var w_ := "large"
	match pe:
		"visse": w_ = "main"
		"coule": var re := (besoin - litres) / debit; w_ = "compteur" if re < 2.2 and pu > 3.0 else ["main", "compteur", "large", "compteur"][int(pu / 3.4) % 4]
		"retire": w_ = "main"
		"encaisse": w_ = "deux" if n.arrive else "large"
		"paie", "fin": w_ = "deux"
	pvt += dt; if w_ != pv and (pvt > 1.1 or pv == ""): pv = w_; pvt = 0.0; _vue()
	cam.position = pc + Vector3(sin(tps * 0.9) * 0.008, sin(tps * 1.3) * 0.006, cos(tps * 0.7) * 0.006); cam.look_at(po); cam.fov = pf - minf(pvt, 5.0) * 0.45; cam.h_offset = 0.0; cam.v_offset = 0.0; g.plan = {}; g.cam_pos = Vector3.ZERO
func _vue() -> void:      # place la camera une fois par plan, la ou rien ne bouche
	var D := n.position - F; D.y = 0.0; D = D.normalized(); var o := F; var d := 1.6; var ht := 0.4; var a0 := 0.0; var L: Array = [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3, 3.0]
	if pv == "main": o = F + D * 0.10 + Vector3.UP * 0.10; d = 1.55; ht = 0.42; a0 = atan2(-D.x, -D.z) + 0.75; pf = 42.0
	if pv == "compteur":
		var z := P.global_basis.z.normalized(); if z.dot(b.position - P.global_position) < 0.0: z = -z
		o = P.global_position + Vector3.UP * (P.ly - 0.02) + z * P.face; d = 0.80; ht = 0.03; a0 = atan2(z.x, z.z); L = [0.22, -0.22, 0.6, -0.6, 0.95, -0.95]; pf = 42.0
	elif pv == "large": o = F.lerp(P.global_position + Vector3.UP * 1.0, 0.38); d = 3.5; ht = 0.55; a0 = atan2(-D.x, -D.z) + 0.95; pf = 46.0
	elif pv == "deux": o = pos.lerp(n.position, 0.5) + Vector3.UP * 1.22; d = 2.25; ht = 0.12; var e := (n.position - pos).normalized(); a0 = atan2(e.x, e.z) + PI * 0.5; L = [0.0, PI, 0.5, -0.5, PI + 0.5, PI - 0.5]; pf = 42.0
	var mieux := 1e9
	for q: float in L:
		var p := o + Vector3(sin(a0 + q), 0, cos(a0 + q)) * d + Vector3.UP * ht; var co := absf(q) * 0.4 if pv != "deux" else float(L.find(q)) * 0.2
		if g.city.blocked(Vector2(o.x, o.z), Vector2(p.x, p.z)): co += 9.0
		if g._in_car(p) or g._in_car(p.lerp(o, 0.4)): co += 5.0
		for z: Vector3 in [pos, n.position] + pres.map(func(y): return y.global_position):
			if pv == "compteur" and z.distance_to(P.global_position) < 0.1: continue
			var z2 := Vector2(z.x, z.z); var w := Geometry2D.get_closest_point_to_segment(z2, Vector2(o.x, o.z), Vector2(p.x, p.z)); if w.distance_to(z2) < 0.42 and w.distance_to(Vector2(o.x, o.z)) > (0.5 if pv != "compteur" else 0.25) or z2.distance_to(Vector2(p.x, p.z)) < (0.6 if pv != "compteur" else 0.50): co += 4.0 if pv != "compteur" else 4.0 - z2.distance_to(Vector2(p.x, p.z))
		if pv != "compteur" and _sur_moto(p, p): co += 3.0
		if co < mieux - 0.01: mieux = co; pc = p; po = o
	pc.y = maxf(pc.y, g.city.base_y(pc) + 0.35)
## ---- ce qui s'affiche ----
var vr: Verre = null
func _dessine() -> void:
	if vr == null or not is_instance_valid(vr): vr = Verre.pour(ec)
	vr.debut()
	if pe in ["", "vient", "fin"] and litres <= 0.0 or servi or g.hud.mode != "play": return
	var z := ec.size; var f_: Font = g.hud.font; var u: float = z.y / 720.0; var w := 430.0 * u; var R2 := Rect2(z.x * 0.5 - w * 0.5, z.y * 0.11 * g.hud.bande + 16.0 * u, w, (116.0 if pe == "coule" else 78.0) * u); vr.pose(R2, 34.0 * u)
	var ecris := func(x: float, y: float, t: String, sz: float, c_: Color, al: int): var n_ := roundi(sz * u); var l_ := f_.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, n_).x; ec.draw_string(f_, Vector2(x - l_ * [0.0, 0.5, 1.0][al], y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, n_, c_)
	var y0 := R2.position.y; ecris.call(R2.end.x - 26.0 * u, y0 + 41.0 * u, "لتر", 18, Color(1, 1, 1, 0.84), 2); ecris.call(R2.end.x - 62.0 * u, y0 + 42.0 * u, "%.2f" % litres, 31, Color.WHITE, 2); ecris.call(R2.position.x + 26.0 * u, y0 + 41.0 * u, "دج", 18, Color(1, 1, 1, 0.84), 0); ecris.call(R2.position.x + 126.0 * u, y0 + 42.0 * u, str(ceili(da)), 31, Color(1.0, 0.812, 0.478), 2)
	for q in [[1.0, Color(1, 1, 1, 0.23)], [clampf(g.atelier.niveau(), 0.03, 1.0), Color(1.0, 0.741, 0.259)]]: var sb := StyleBoxFlat.new(); sb.bg_color = q[1]; sb.set_corner_radius_all(4); sb.anti_aliasing = true; ec.draw_style_box(sb, Rect2(R2.position.x + 26.0 * u, y0 + 57.0 * u, (w - 52.0 * u) * q[0], 8.0 * u))
	if pe != "coule": return
	var yy := y0 + 92.0 * u
	for q in [[R2.end.x - 150.0 * u, "E", 36.0 * u, "حبّس"], [R2.position.x + 130.0 * u, "Space", 66.0 * u, "أسرع"]]: vr.pose(Rect2(q[0], yy - 15.0 * u, q[2], 30.0 * u), 11.0 * u, Verre.TUILE); ecris.call(q[0] + q[2] * 0.5, yy + 5.0 * u, q[1], 15, Color.WHITE, 1); ecris.call(q[0] - 10.0 * u, yy + 5.0 * u, q[3], 16, Color.WHITE, 2)
