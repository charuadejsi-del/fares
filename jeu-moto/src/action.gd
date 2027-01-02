class_name Action
extends Node3D
## Ce qui se JOUE dans les missions, au-dela du trajet et des paroles.
## ["roule", {qui, m, b, l}] : rouler a cote de quelqu'un qui raconte en chemin      ["tournee", {l, ...}] : plusieurs adresses, dans l'ordre que l'on veut, klaxon devant chaque porte
## ["attaque", {nb, b | temps}] : deux motos de la bande veulent arracher la marchandise      ["rattrape", {qui, b}] : prendre en chasse une moto qui s'enfuit
## ["decharge", lieu, {n, f, l}] : porter des cartons a pied      « pile » dans « prend » : des boites empilees a garder en equilibre
const ETAPES := ["roule", "tournee", "attaque", "rattrape", "decharge"]
var h: Node; var g: Node; var S: Array = []; var o := {}; var t := 0.0; var fini := false; var pret := false; var li := 0; var pa := 1.0
var ms: Array = []; var garees: Array = []; var reps: Array = []; var pts: Array = []
func setup(H: Node) -> void: h = H; g = H.game
func actif() -> bool: return not S.is_empty()
func debut(E: Array) -> void: fin(); S = E; o = E[-1]; t = 0.0; fini = false; pret = false; li = 0; pa = 1.0
func fin() -> void:
	for m in ms: m.queue_free()
	ms.clear(); for n in reps: if is_instance_valid(n): n.queue_free()
	reps.clear(); pts.clear(); if porte: _lache()
	for n in caisses: if is_instance_valid(n): n.queue_free()
	caisses.clear(); S = []
func _flash() -> void: h.recit.voile = 1.0; h.recit.voile_txt = ""      # noir tres bref : l'autre est deja en selle quand l'image revient
func _libre_route() -> void: g.target = null; g.beacon.visible = false; g.route = PackedVector3Array(); g.route_node.mesh = null
func _dit(x: Array) -> void: h.recit.dit(x[0], x[1], x[2])
func _process(dt: float) -> void:
	for m in garees.duplicate(): if h.loin(m.b.position) > 130.0: garees.erase(m); m.queue_free()
	_pile(dt)
func tick(dt: float) -> void:
	if S.is_empty(): return
	t += dt; if not pret: pret = true; call("_%s_debut" % S[0])
	if not fini: call("_" + str(S[0]), dt)
	if fini and not h.echec: fini = false; fin(); h._suite()

## ---------------------------------------------------------------- rouler avec quelqu'un : l'histoire se raconte en roulant
var loin_t := 0.0
func _roule_debut() -> void:
	loin_t = 0.0; var l: Dictionary = h.lieu(o.b); var m := Motard.new(); add_child(m); m.prepare(h, str(o.get("m", "cuxi")), int(o.get("teinte", 2))); m.L = h.intr._trace(g.bike.position, l.pos, 1.9); h._enleve(o.qui); h._cible(l)
	if m.L.size() < 14: m.queue_free(); fini = true; h.amene(o.qui, l.pos); return
	ms.append(m); m.pose_a(6.0, -1.1, g.bike.position.y); _flash()
func _roule(dt: float) -> void:
	var m: Motard = ms[0]; var l: Dictionary = h.lieu(o.b); var B: Bike = g.bike; var q := m.projette(B.position); var av: float = m.s - q[0]; var d: float = h.loin(m.b.position); var vt := 0.0; var ici: bool = h.loin(l.pos) < h.rayon(l.pos) + 6.0
	if t < 1.6 or absf(B.v) < 1.0 and av > 4.0: vt = 0.0      # il attend que tu demarres
	elif float(q[1]) > 42.0: vt = 0.0; loin_t += dt
	else: loin_t = 0.0; vt = clampf(absf(B.v) + (7.0 - av) * 0.6, 0.0, 20.0); if av > 30.0: vt = minf(vt, 3.5)
	if av > 55.0: vt = 0.0
	if m.s > m.lg() - 14.0: vt = minf(vt, maxf(0.0, (m.lg() - m.s) * 0.6))
	if loin_t > 4.0 and d > 75.0: loin_t = 0.0; m.L = h.intr._trace(B.position, l.pos, 1.9); m.pj = 0.0; if m.L.size() > 8: m.pose_a(9.0, -1.1, B.position.y)      # autre rue : il le rejoint
	m.avance(dt, vt, -1.1 if absf(av) < 9.0 else 0.0)
	if li < o.l.size() and not h.recit.parle():
		if d < 26.0:
			pa -= dt; if pa <= 0.0: pa = 1.1; _dit(o.l[li]); li += 1
		elif g.hud.msg_t <= 0.0: g.hud.say("قرّب لـ%s باش تسمعو واش راه يقول" % Pnj.nom(o.qui), Color.WHITE, 1.2)
	if ici and h.arrete():
		if li < o.l.size() and d > 26.0: m.s = maxf(m.s, m.lg() - 2.0); m.avance(dt, 0.0)      # il arrive aussi : la fin de la phrase se dit sur place
		if li >= o.l.size() and not h.recit.parle(): _gare(m); fini = true
	elif ici and g.hud.msg_t <= 0.0: g.hud.say("احبس هنا", Color.WHITE, 0.6)
func _gare(m: Motard) -> void:      # il descend : la moto reste la, lui aussi
	m.descend(); ms.erase(m); garees.append(m); var n: Pnj = h.amene(o.qui, h.lieu(o.b).pos); n.regard = g.bike.position

## ---------------------------------------------------------------- tournee : toutes les adresses d'un coup, l'ordre est au joueur
var reste := 0.0; var tot := 0; var cib := -1; var cib_t := 0.0; var dlv := {}
func _tournee_debut() -> void:
	dlv = {}; cib = -1; cib_t = 0.0; var p: Vector3 = g.bike.position; var R: Array = []; var lg := 0.0
	for z in o.l: var l: Dictionary = h.lieu(z.l); var n := _borne(l.pos, pts.size() + 1); reps.append(n); pts.append({l = l, q = str(z.get("q", "client")), dit = z.get("dit", []), fait = false, n = n}); R.append(l.pos)
	tot = pts.size()
	while not R.is_empty():      # duree : du plus proche au plus proche, en ville
		var b := 0; for k in R.size(): if p.distance_to(R[k]) < p.distance_to(R[b]): b = k
		lg += p.distance_to(R[b]) * 1.45; p = R[b]; R.remove_at(b)
	var kt: float = Dosage.TEMPS[h.rang()]; reste = (lg / 8.0 + 24.0 * tot) * (kt if kt > 0.0 else 1.8)
	var c: Dictionary = h.P.d.cours; c.charge = {n = "%d %s" % [tot, o.get("n", "طلبيات")], f = str(o.get("f", "carton")), chaud = o.get("chaud", false), fragile = o.get("fragile", false), temp = 82.0, choc = 0.0, lourd = 0.0}; g.bike.box_case.visible = true
func _borne(p: Vector3, k: int) -> Node3D:      # numero de l'adresse, visible de loin dans la rue
	var n := Node3D.new(); add_child(n); n.position = h.trottoir(p)[0]; n.position.y = g.city.ground_y(n.position + Vector3.UP * 0.5) + 2.9; var m := StandardMaterial3D.new(); m.albedo_color = Color(0.863, 1.0, 0.439); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var d := MeshInstance3D.new(); var y := CylinderMesh.new(); y.top_radius = 0.40; y.bottom_radius = 0.40; y.height = 0.09; y.radial_segments = 28; y.rings = 0; d.mesh = y; d.material_override = m; d.rotation.x = PI / 2.0; d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(d)
	for f in 2: var x := Label3D.new(); x.text = str(k); x.font = load("res://assets/Tajawal-Bold.ttf"); x.font_size = 140; x.pixel_size = 0.0038; Gfx.police(x); x.outline_size = 0; x.modulate = Color(0.05, 0.05, 0.07); x.position.z = 0.052 if f == 0 else -0.052; x.rotation.y = 0.0 if f == 0 else PI; x.double_sided = false; n.add_child(x)
	return n
func _tournee(dt: float) -> void:
	reste = maxf(0.0, reste - dt); for z in pts: if not z.fait: z.n.rotation.y = t * 1.3
	if not dlv.is_empty(): _remise(dt); return
	cib_t -= dt
	if cib_t <= 0.0:      # la route mene a la plus proche, mais elles comptent toutes
		cib_t = 0.8; var b := -1; for k in pts.size(): if not pts[k].fait and (b < 0 or h.loin(pts[k].l.pos) < h.loin(pts[b].l.pos)): b = k
		if b < 0:
			if h.recit.parle(): return
			var c: Dictionary = h.P.d.cours; var w: Array = o.get("puis", []); _libre_route(); fini = true      # « puis » : ce qui reste dans le coffre pour l'etape suivante
			if w.is_empty(): c.charge = {}; g.bike.box_case.visible = false
			else: c.charge.n = w[0]; c.charge.f = w[1]
			return
		if cib < 0 or pts[cib].fait or b != cib and h.loin(pts[b].l.pos) + 45.0 < h.loin(pts[cib].l.pos): cib = b; h._cible(pts[b].l)
	for z in pts:
		if z.fait or h.loin(z.l.pos) > h.rayon(z.l.pos) + 2.0: continue
		if not h.arrete():
			if g.hud.msg_t <= 0.0: g.hud.say("احبس هنا", Color.WHITE, 0.6)
			return
		if g.hon_on: dlv = {z = z, t = 0.0, et = 0}; return
		if g.hud.msg_t <= 0.2: g.hud.say("H: كلاكسوني باش يخرج الزبون" if g.hud.desk else "كلاكسوني باش يخرج الزبون", Color(0.863, 1.0, 0.439), 0.9)
func _remise(dt: float) -> void:      # il sort, vient jusqu'a la moto, prend son colis et paie
	dlv.t += dt; var z: Dictionary = dlv.z
	match int(dlv.et):
		0:
			if h._pnj(z.q) != null and h._pnj(z.q).position.distance_to(z.l.pos) > 16.0: h._laisse(z.q)
			var n: Pnj = h.amene(z.q, z.l.pos); var T: Array = h.trottoir(z.l.pos); var p: Vector3 = T[0] - T[1] * 2.4; if h.loin(T[0]) < 9.0 and not g.city.blocked(Vector2(T[0].x, T[0].z), Vector2(p.x, p.z)): p.y = g.city.ground_y(p + Vector3.UP * 0.6); n.position = p
			n.maison = Vector3.INF; n.geste = ""; n.va(h._cote(1.15), 2.1); dlv.n = n; dlv.et = 1; dlv.t = 0.0
		1:
			var n: Pnj = dlv.n; if not is_instance_valid(n): dlv = {}; return
			if not h.arrete(): n.va(h.trottoir(z.l.pos)[0]); dlv = {}; return      # reparti trop tot
			if n.arrive or dlv.t > 7.0:
				var c: Dictionary = h.charge(); var k: float = h.note_charge(c) if not c.is_empty() else 1.0; var tip := int(roundf(float(o.get("tip", 130)) * k * (1.0 if reste > 0.0 else 0.35) / 10.0)) * 10; h.V().tip = int(h.V().get("tip", 0)) + tip; dlv.tip = tip; n.regard = h.lui()
				if not h.cine.echange(n, "remet", tip > 0): n.geste = "donne"; if not g.headless: g.snd.pick.play()
				var w: Array = z.dit if not z.dit.is_empty() else ([["يعطيك الصحة، وصلت في وقتها!", "Merci, pile à l’heure !"], ["بارك الله فيك خويا", "Que Dieu te bénisse, frère"], ["هاك، خلّي الباقي ليك", "Tiens, garde la monnaie"]][randi() % 3] if reste > 0.0 else ["كنت راح نطلب من بلاصة أخرى...", "J’allais commander ailleurs…"]); h.recit.dit(z.q, w[0], w[1]); dlv.et = 2; dlv.t = 0.0
		2:
			if h.recit.parle() or not h.cine.X.is_empty() and dlv.t < 9.0: return
			z.fait = true; z.n.visible = false; cib_t = 0.0; var nb := pts.filter(func(x): return x.fait).size(); g.hud.pop("+%d دج" % int(dlv.tip)); if is_instance_valid(dlv.n): h._sen_va(z.q)
			if nb < tot: g.hud.say("باقي %d" % (tot - nb), Hud.GOLD, 1.8); g.bike.box_case.visible = true
			dlv = {}

## ---------------------------------------------------------------- deux motos de la bande autour de lui
const ARRACHE := [0.08, 0.12, 0.16, 0.20, 0.22]; const ALLURE := [0.80, 0.86, 0.92, 0.98, 1.0]; const REPIT := [2.0, 1.5, 1.2, 1.0, 0.9]      # part arrachee a chaque fois, vitesse, temps entre deux attaques
var prise := 0.0; var der := Vector2.ZERO; var vus := 0; var tm := 0.0; var lent_t := 0.0
func _attaque_debut() -> void:
	prise = 0.0; vus = 0; lent_t = 0.0; tm = float(o.get("temps", 50.0)); loin_t = 0.0; if o.has("b"): h._cible(h.lieu(o.b))
	else: _libre_route()
func _surgit() -> void:
	var B: Bike = g.bike; var p := B.position; var Q := PackedVector2Array(); var e: Array = g.life._along(-58.0) if not g.life.pe.is_empty() else []
	if not e.is_empty(): var pf: Vector3 = g.life.pfw; var P: Vector3 = g._sur(e[0], e[1], e[2]); g.life.pfw = pf; Q = h.intr._trace(P, p, 1.6)
	if Q.size() < 12: Q = PackedVector2Array(); for k in range(28, -1, -1): var z := p - B.fwd() * 2.0 * k; Q.append(Vector2(z.x, z.z))
	der = Q[-1]
	for k in int(o.get("nb", 2)): var m := Motard.new(); add_child(m); m.prepare(h, ["tmax", "r15", "cuxi"][k % 3], 3 if k != 1 else 2); m.L = Q.duplicate(); m.set_meta("x", {et = "suit", t = 1.5 + 2.4 * k, c = 1.0 if k % 2 == 0 else -1.0, pv = 2, k = k}); m.evite = false; m.style = 0.9; m.pose_a(maxf(2.0, 14.0 - 7.0 * k), 0.0, p.y); m.v = absf(B.v) + 4.0; ms.append(m)
	t = 0.0; g.hud.say(o.get("cri", "زوج موتوات وراك! راهم حابين السلعة"), Color(1.0, 0.42, 0.32), 3.5)
func _attaque(dt: float) -> void:
	var B: Bike = g.bike; var p := Vector2(B.position.x, B.position.z)
	if ms.is_empty():
		if vus == 0:
			if absf(B.v) > 4.0 and t > 1.0: vus = 1; _surgit()
			elif g.hud.msg_t <= 0.0 and t > 3.0: g.hud.say("ازرب! كاين موتوات جايين موراك", Color(1, 0.65, 0.4), 1.4)
		else: _sauf("طاحو لزوج! صحّيت")
		return
	tm -= dt; while der.distance_to(p) >= 2.0: der += (p - der).normalized() * 2.0; for m in ms: m.L.append(der)
	var f := Vector2(B.fwd().x, B.fwd().z); var reste_ := der.distance_to(p); var proche := 1e9; var av := absf(B.v)
	for m: Motard in ms.duplicate():
		var x: Dictionary = m.get_meta("x"); m.bout = f; var but := m.lg() + reste_; var e: float = but - m.s; x.t -= dt; var ec := 9.0 + 6.0 * int(x.k); var la := 0.0; var vm := maxf(8.0, B.VMAX * float(ALLURE[h.rang()])); proche = minf(proche, h.loin(m.b.position))
		match str(x.et):
			"suit":
				if x.t <= 0.0 and av > 2.5 and e < 22.0 and not ms.any(func(w): return w != m and w.get_meta("x").et == "monte"): x.et = "monte"; x.t = 6.0; x.d = 0.0; if vus < 4: vus += 1; g.hud.say("راه يلحقك من %s! دور عليه ولا افرن" % ("ليمين" if x.c > 0.0 else "ليسار"), Color(1, 0.65, 0.4), 2.4)
			"monte":
				ec = 0.15; la = (1.45 if B.auto == null else B.auto.hw + 0.62) * float(x.c); var contact := absf(e) < 1.5 and absf(m.o - la) < 0.45; x.d = float(x.d) + dt if contact else 0.0
				if e < -2.3: x.et = "devant"; x.t = 2.2; m.tit = 0.8; h.P.d.xp = int(h.P.d.xp) + 2; g.hud.say("تفاديتو! فات عليك", Color(0.6, 1.0, 0.7), 1.6)      # le joueur a freine : il passe devant
				elif contact and (B.lean if B.auto == null else B.in_steer * 0.3) * float(x.c) > 0.15 and av > 4.0: _repousse(m, x)
				elif float(x.d) > 0.75: _frappe(m, x)
				elif x.t <= 0.0: x.et = "suit"; x.t = 1.5
			"devant": ec = 6.0; if x.t <= 0.0: x.et = "suit"; x.t = 2.5
			"recule": ec = 15.0; if x.t <= 0.0: x.et = "suit"; x.t = randf_range(1.2, 2.8) * float(REPIT[h.rang()])
			"tombe":
				m.avance(dt, 0.0); if x.t <= 0.0 and h.loin(m.b.position) > 45.0: ms.erase(m); m.queue_free()
				continue
		if e < -4.0: m.s = but + 4.0
		m.avance(dt, clampf(av + (e - ec) * 0.9, 0.0, vm), la, 6.5)
	lent_t = lent_t + dt if av < 2.0 and proche < 9.0 else maxf(0.0, lent_t - dt * 2.0)      # un feu ou un bouchon ne suffit pas : il faut rester sur place
	if lent_t > 2.5: prise += dt * (0.04 if h.rang() == 0 else 0.09); if g.hud.msg_t <= 0.0: g.hud.say("ما تحبسش! راهم يجبدو في السلعة", Color(1, 0.5, 0.4), 1.2)
	loin_t = loin_t + dt if proche > 85.0 else 0.0; if prise >= 1.0: h.rate(o.get("pris", "خطفو السلعة وهربو"), o.get("pris_fr", "Ils ont arraché la marchandise")); return
	if o.has("b") and h.loin(h.lieu(o.b).pos) < 30.0: _sauf("وصلت لبلاصة عامرة، هربو!"); return
	if not o.has("b") and tm <= 0.0: _sauf("ملّو منك وولاّو!"); return
	if loin_t > 4.0 or g.garde.posts.any(func(b): return b.pos.distance_to(B.position) < 40.0) and t > 14.0: _sauf("ضيّعتهم!")
func _sauf(x: String) -> void: g.hud.say(x, Color(0.6, 1.0, 0.7), 2.6); h.V().prise = prise; fini = true
func _frappe(m: Motard, x: Dictionary) -> void:
	var B: Bike = g.bike; x.et = "recule"; x.t = randf_range(3.0, 5.0) * float(REPIT[h.rang()]); prise += float(ARRACHE[h.rang()]); B.lean_v -= 1.5 * float(x.c); B.secousse = 1.0; h._choc(9.0); m.b.lean_v = 0.0; m.tit = 0.35; g.hud.say("جبد السلعة!", Color(1, 0.45, 0.35), 1.3)
	if not g.headless and g.snd.has("choc"): g.snd.choc.volume_db = -6.0; g.snd.choc.play()
func _repousse(m: Motard, x: Dictionary) -> void:
	x.pv = int(x.pv) - 1; m.tit = 1.4; h._choc(2.0); g.bike.secousse = 0.5; if not g.headless and g.snd.has("choc"): g.snd.choc.volume_db = -10.0; g.snd.choc.play()
	if int(x.pv) <= 0: x.et = "tombe"; x.t = 2.0; h.P.d.xp = int(h.P.d.xp) + 8; g.hud.say("واحد حبس! صحّيت", Color(0.6, 1.0, 0.7), 2.0)
	else: x.et = "recule"; x.t = randf_range(3.5, 5.5); g.hud.say("دفعتو! راه يتمايل", Color(0.6, 1.0, 0.7), 1.6)

## ---------------------------------------------------------------- rattraper une moto qui s'enfuit
const FUITE := [0.56, 0.63, 0.70, 0.76, 0.78]
var colle := 0.0; var perdu := 0.0; var rendu := false
func _rattrape_debut() -> void:
	colle = 0.0; perdu = 0.0; rendu = false; _libre_route(); var m := Motard.new(); add_child(m); m.prepare(h, str(o.get("m", "r15")), int(o.get("teinte", 2))); m.style = 1.0; m.L = h.intr._trace(g.bike.position, h.lieu(o.b).pos, 1.6); if m.L.size() < 30: m.queue_free(); fini = true; return
	h._enleve(o.qui); ms.append(m); m.pose_a(20.0, 0.0, g.bike.position.y); _flash(); g.hud.say(o.get("cri", "راه هارب! الحقو"), Color(1.0, 0.74, 0.12), 3.0)
func _rattrape(dt: float) -> void:
	var m: Motard = ms[0]; var B: Bike = g.bike; var d: float = h.loin(m.b.position); var vt := minf(22.0, B.VMAX * float(FUITE[h.rang()]))
	if rendu:
		m.avance(dt, 0.0, 1.3); if m.v < 0.3 and d < 16.0 and h.arrete(): m.descend(); ms.erase(m); garees.append(m); h._enleve(o.qui); var n: Pnj = h.amene(o.qui, m.b.position); n.regard = B.position; fini = true
		elif m.v < 0.3 and g.hud.msg_t <= 0.0: g.hud.say("حبس! احبس قدّامو", Hud.GOLD, 1.0)
		return
	if t < 2.5 and absf(B.v) < 2.0: vt *= 0.45      # le temps de demarrer
	if d > 120.0: vt *= 0.35
	elif d > 62.0: vt *= 0.62
	elif d < 12.0: vt *= 1.10
	if m.s > m.lg() - 70.0:      # il continue ailleurs : jamais de bout de route
		var L: Array = g.city.places.filter(func(q): return q.pos.distance_to(m.b.position) > 260.0 and q.pos.distance_to(m.b.position) < 900.0); if not L.is_empty(): var e := m.a(m.lg()); var W: PackedVector2Array = h.intr._trace(Vector3(e.x, m.b.position.y, e.y), L[randi() % L.size()].pos, 1.6); if W.size() > 8: m.L.append_array(W.slice(1))
	m.avance(dt, vt, 0.0, 5.0); var pr: Array = Dosage.PERDU[h.rang()]; colle = clampf(colle + (dt / [5.0, 6.0, 7.0, 8.0, 9.0][h.rang()] * (1.0 if d < 7.5 else 0.55) if d < 13.0 else -dt * 0.035), 0.0, 1.0); perdu = perdu + dt if d > float(pr[0]) else maxf(0.0, perdu - dt)
	if perdu > float(pr[1]): h.rate("ضيّعتو! دخل في الزحمة", "Tu l’as perdu dans la circulation"); return
	if colle >= 1.0: rendu = true; m.tit = 1.0; g.hud.say("استسلم! راه يحبس", Color(0.6, 1.0, 0.7), 2.4)

## ---------------------------------------------------------------- decharger a pied
var caisses: Array = []; var tas := Vector3.ZERO; var depot := Vector3.ZERO; var porte := false; var poses := 0; var a_prendre := 0; var genre := "carton"
func _decharge_debut() -> void:
	poses = 0; porte = false; var l: Dictionary = h.lieu(S[1]); if not Gfx.PIED: fini = true; return
	genre = str(o.get("genre", "carton")); a_prendre = int(o.get("n", 4)); var T: Array = h.trottoir(l.pos); var d := Vector3(T[1].z, 0, -T[1].x); depot = T[0] - T[1] * 0.35 + d * 1.2; tas = Vector3.INF
	for e: float in [float(o.get("ecart", 10.0)), -float(o.get("ecart", 10.0)), 7.0, -7.0, 5.0, -5.0]: var z: Vector3 = T[0] + d * e; if not g.city.blocked(Vector2(T[0].x, T[0].z), Vector2(z.x, z.z)) and h._hors_chaussee(Vector2(z.x, z.z), T[0].y) and not g._in_car(z + Vector3.UP * 0.4): tas = z; break
	if tas == Vector3.INF: tas = T[0] + d * 5.0
	for z: Vector3 in [tas, depot]: reps.append(h.intr._repere(Vector3(z.x, g.city.ground_y(z + Vector3.UP * 0.6), z.z)))
	tas.y = reps[0].position.y; depot.y = reps[1].position.y
	for k in a_prendre: var m := MeshInstance3D.new(); m.mesh = Colis.modele(genre); add_child(m); caisses.append(m); _range(k, k, tas + d * 0.55)
	if h.loin(l.pos) > 20.0: h._cible(l)
	else: _libre_route()
func _range(c: int, k: int, p: Vector3) -> void:      # deux par deux, l'une sur l'autre
	var z: Vector3 = Colis.TAILLE[genre]; var y: float = g.city.ground_y(p + Vector3.UP * 0.6); caisses[c].global_transform = Transform3D(Basis(Vector3.UP, 0.25 * sin(k * 2.7)), Vector3(p.x + (k % 2) * (z.x + 0.03), y + z.y * (0.5 + k / 2), p.z + 0.02 * (k % 3))); caisses[c].visible = true
func _lache() -> void:
	porte = false; var v = g.vis
	if not v is Balade: return
	v.ou = ""; if is_instance_valid(v.colis): v.colis.queue_free()
func _decharge(dt: float) -> void:
	var v = g.vis; var pied: bool = v is Balade and v.et == "libre" and not v.retour
	if g.target != null and h.loin(g.target.pos) < 24.0: _libre_route()
	reps[0].visible = not porte and a_prendre > 0; reps[1].visible = porte; for n in reps: n.rotation.y += dt * 2.0
	if porte and (not pied or v.ou != "pilote"): porte = false; a_prendre += 1; _range(a_prendre - 1, a_prendre - 1, tas); if v is Balade: v.ou = ""      # bouscule ou remonte en selle : le carton retourne au tas
	if not pied:
		if g.hud.msg_t <= 0.0 and h.arrete() and v == null and g.target == null: g.hud.say("F: اهبط باش تهز السلعة", Color.WHITE, 1.2)
	elif not porte and a_prendre > 0 and Vector2(v.pos.x - tas.x, v.pos.z - tas.z).length() < 1.25 and not h.recit.choix.size() > 0:
		porte = true; a_prendre -= 1; caisses[a_prendre].visible = false; if is_instance_valid(v.colis): v.colis.queue_free()
		v.colis = MeshInstance3D.new(); v.colis.mesh = Colis.modele(genre); v.colis.top_level = true; g.add_child(v.colis); v.tz = Colis.TAILLE[genre]; v.c = Vector3(0, 1.10, -0.335); v.pk = 0.0; v.lie = 1.0; v.ou = "pilote"; if not g.headless: g.snd.pick.play()
	elif porte and Vector2(v.pos.x - depot.x, v.pos.z - depot.z).length() < 1.25:
		_lache(); _range(a_prendre, poses, depot + Vector3(0.3, 0, 0.3)); poses += 1; if not g.headless: g.snd.pick.play()
		if li < o.get("l", []).size() and not h.recit.parle(): _dit(o.l[li]); li += 1
	if poses >= int(o.get("n", 4)) and not porte:
		if h.recit.parle(): return
		if li < o.get("l", []).size(): _dit(o.l[li]); li += 1; return
		for n in caisses: tombe.append({n = n, v = Vector3.ZERO, t = -400.0, sol = true})      # elles restent devant la porte
		caisses.clear(); fini = true
## ---------------------------------------------------------------- une pile de boites derriere lui
var pile: Array = []; var px := 0.0; var pvx := 0.0; var pz := 0.0; var pvz := 0.0; var tombe: Array = []; var trop_t := 0.0; var bk := 0
func equilibre() -> float: return clampf(1.0 - Vector2(px, pz).length(), 0.0, 1.0)
func _pile(dt: float) -> void:
	for q in tombe.duplicate():      # celles qui tombent roulent un peu puis restent sur la route
		q.t += dt; if not q.sol: q.v.y -= 9.8 * dt; q.n.position += q.v * dt; q.n.rotate_x(dt * 5.0); var y: float = g.city.ground_y(q.n.position + Vector3.UP * 0.5) + 0.03; if q.n.position.y < y: q.n.position.y = y; q.sol = true; q.n.rotation = Vector3(0, q.n.rotation.y, 0)
		if q.t > 40.0 or h.loin(q.n.position) > 90.0: tombe.erase(q); q.n.queue_free()
	var c: Dictionary = h.charge() if h.actif else {}; var nb := int(c.get("pile", 0)); var B: Bike = g.bike
	if nb <= 0 or B.auto != null or not B.box_case.visible:
		if not pile.is_empty(): _ote()
		return
	if bk != B.chassis.get_instance_id() and not pile.is_empty(): _ote()
	if pile.size() != nb: _ote(); var k0 := Colis.genre(str(c.f)); bk = B.chassis.get_instance_id(); for k in nb: var m := MeshInstance3D.new(); m.mesh = Colis.modele(k0); B.chassis.add_child(m); pile.append(m)
	if dt > 0.0 and B.fall <= 0.0:
		var hx := minf(dt, 0.03); var km: float = [0.72, 0.85, 0.95, 1.05, 1.1][h.rang()]
		pvx += (-22.0 * px - 1.9 * pvx + B.lean_v * 8.5 * km + (randf_range(-7.0, 7.0) * B.secousse if B.secousse > 0.3 else 0.0)) * hx; px += pvx * hx; pvz += (-22.0 * pz - 2.1 * pvz + clampf(B.acc, -10.0, 8.0) * 2.6 * km) * hx; pz += pvz * hx
		var u := Vector2(px, pz).length(); trop_t = trop_t + dt if u > 1.0 else 0.0
		if u > 1.0 and trop_t > 0.16 or B.hit_force > 4.0: trop_t = 0.0; _perd(B, c)
	elif B.fall > 0.0 and not pile.is_empty() and int(c.pile) > int(c.get("pile0", nb)) / 2: _perd(B, c)
	var e: float = (Colis.TAILLE[Colis.genre(str(c.f))] as Vector3).y + 0.002; var ba: Vector3 = (B.D.box as Vector3) + Vector3(0, 0.168, 0)
	for k in pile.size(): var w := pow((k + 1.0) / pile.size(), 1.6); pile[k].transform = Transform3D(Basis(Vector3.BACK, -px * 0.16 * w) * Basis(Vector3.RIGHT, pz * 0.13 * w) * Basis(Vector3.UP, 0.05 * sin(k * 2.1)), ba + Vector3(px * 0.11 * w, e * (k + 0.5), -pz * 0.10 * w))
func _ote() -> void:
	for m in pile: if is_instance_valid(m): m.queue_free()
	pile.clear(); px = 0.0; pz = 0.0; pvx = 0.0; pvz = 0.0; bk = 0
func _perd(B: Bike, c: Dictionary) -> void:
	if int(c.pile) <= 1: px *= 0.4; pz *= 0.4; return      # la derniere reste toujours
	var m: MeshInstance3D = pile.pop_back(); c.pile = int(c.pile) - 1; var n := MeshInstance3D.new(); n.mesh = m.mesh; add_child(n); n.global_transform = m.global_transform; m.queue_free(); tombe.append({n = n, v = B.vel_dir() * B.v * 0.75 + B.fwd().cross(Vector3.UP) * px * 1.6 + Vector3.UP * 0.6, t = 0.0, sol = false}); px *= 0.35; pz *= 0.35; pvx *= 0.3; pvz *= 0.3
	g.hud.say("طاحت وحدة! باقي %d" % int(c.pile), Color(1, 0.55, 0.4), 2.0); if not g.headless and g.snd.has("choc"): g.snd.choc.volume_db = -12.0; g.snd.choc.play()

## ---------------------------------------------------------------- ce que l'ecran affiche
func texte() -> Dictionary:
	var x := {ar = o.get("ar", ""), fr = o.get("fr", ""), barres = []}; if S.is_empty(): return x
	match str(S[0]):
		"roule":
			if x.ar == "": x.ar = "امشي مع %s واسمع واش يقول" % Pnj.nom(o.qui); x.fr = "Roule à côté de %s et écoute-le" % Pnj.nom_fr(o.qui)
		"tournee":
			var nb := pts.filter(func(z): return z.fait).size(); if x.ar == "": x.ar = "وصّل الطلبيات، الترتيب كيما تحب"; x.fr = "Livre toutes les adresses, dans l’ordre que tu veux"
			x.barres = [["وصّلت %d من %d" % [nb, maxi(1, tot)], nb / maxf(1.0, tot), Dessin.VERT]]; x.chrono = reste
		"attaque":
			if x.ar == "": x.ar = "حافظ على السلعة! دور عليهم ولا افرن"; x.fr = "Protège la marchandise : serre-les ou freine"
			x.barres = [["شادين السلعة", clampf(prise, 0.0, 1.0), Dessin.ROUGE]]
		"rattrape":
			if x.ar == "": x.ar = "الحق بيه وابقى لاصق فيه"; x.fr = "Rattrape-le et reste dans sa roue"
			x.barres = [["لحقتو", colle, Dessin.VERT]]; if not ms.is_empty(): x.dist = "%d م" % int(h.loin(ms[0].b.position))
		"decharge":
			if x.ar == "": x.ar = "هز الكراتن ودخّلهم"; x.fr = "Porte les cartons jusqu’à la porte"
			x.barres = [["دخّلت %d من %d" % [poses, int(o.get("n", 4))], poses / maxf(1.0, float(o.get("n", 4))), Dessin.VERT]]
	return x
