class_name Patrouille
extends RefCounted
## Une patrouille : une voiture, sa porte, son conducteur. Le meme agent conduit, descend, controle, remonte et repart.
## Chaque etape attend son resultat (porte ouverte, agent arrive) ; un delai ne sert qu'a detecter un blocage.
const OUVERT := 1.08; const LOIN := 68.0
var g: Garde; var c; var q := {}; var ag: Agent; var P: Dictionary; var no: Array = []
var et := "conduite"; var te := 0.0; var porte := 0.0; var chemin: Array = []; var k := 0; var u := 0.0; var recul := 0.0; var essais := 0; var but := Vector3.ZERO; var cote := 1.0
var suite := ""                    # ce qu'il fera une fois remonte : "poursuit" ou "repart"
var journal: Array = []; var tv := 0.0; var pres := true; var chef := true; var fini := false; var post = null; var idn := 0
static var compte := 0

var depart := 0.0      # delai avant de bouger (appel radio)
func _init(garde: Garde, car, chasse: Dictionary, deja: Agent = null) -> void:
	compte += 1; idn = compte; g = garde; c = car; q = chasse; P = Veh.porte(car.kind); c.muet = false
	if deja != null: ag = deja; ag.siege(c, {seat = P.seat}); _retour(); _caisse(); return      # il etait a pied : il rejoint sa voiture
	ag = Agent.new(); g.add_child(ag); ag.batir(g._ty(car.kind), fposmod(car.fr * 3.7 + 0.11, 1.0)); ag.siege(c, {seat = P.seat}); ag.u = 0.0; _caisse()
static func possible(kd: String) -> bool: return Gfx.PC and not Veh.porte(kd).is_empty() and Agent.dispo("pol") and Agent.dispo("brg")
static var _moules := {}
func _caisse() -> void:
	if g.game.headless: return
	if not _moules.has(c.kind): _moules[c.kind] = Veh.deux(g.life.mm_car[c.kind][0].mesh, P.ch)
	var M: Array = _moules[c.kind]; if M.is_empty(): return
	for m in M: var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = m; mm.instance_count = 1; var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 5, 8)); mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; mi.top_level = true; g.add_child(mi); no.append(mi)
func libere() -> void:
	if is_instance_valid(ag): ag.queue_free()
	for n in no: n.queue_free()
	no.clear(); c.sep = false; c.muet = false; fini = true
func _va(e: String) -> void: et = e; te = 0.0; tv = 0.0; journal.append(e); if journal.size() > 60: journal.pop_front()
func X() -> Transform3D: return Transform3D(c.tilt, c.pos)
func sol(p: Vector3) -> float: return g.city.ground_y(Vector3(p.x, p.y + 0.5, p.z))
func pt(v: Vector3) -> Vector3: var w := X() * v; w.y = sol(w); return w
func dehors() -> bool: return ag.u < 0.0 or ag.u > 0.5
func assis() -> bool: return ag.u == 0.0 and porte <= 0.0

## la porte peut-elle s'ouvrir et l'agent descendre ? mur, voiture garee, parapet
func porte_libre() -> bool:
	for z in [P.ch.z + 0.35, P.seat.z, P.ch.z + P.L]:
		var a := X() * Vector3(-c.hw, 0.6, z); var b := X() * Vector3(-c.hw - 1.05, 0.6, z); if g.mur(a, b): return false
		if absf(sol(b) - sol(a)) > 0.7: return false      # vide au bord d'un pont
	for o in g.life._near(c.pos):
		if is_same(o, c) or o.v > 1.0: continue
		var d: Vector3 = (X() * Vector3(-c.hw - 0.75, 0, P.seat.z)) - o.pos; if absf(d.y) < 2.5 and absf(d.dot(o.dir)) < o.hl + 0.9 and absf(d.dot(o.dir.cross(Vector3.UP))) < o.hw + 0.5: return false
	return true
## une voiture arrive-t-elle sur ce point dans les deux secondes ?
func danger(p: Vector3) -> bool:
	for o in g.life._near(p):
		if is_same(o, c) or o.v < 1.8 or o.chase: continue
		var d: Vector3 = p - o.pos; var f := d.dot(o.dir); if f > -1.0 and f < o.hl + 1.0 + o.v * 2.1 and absf(d.dot(o.dir.cross(Vector3.UP))) < o.hw + 0.65 and absf(d.y) < 2.5: return true
	return false

func _marche(dt: float, b: Vector3, v := 1.35, garde_dist := 0.07) -> bool:
	var p := ag.global_position; var d := b - p; d.y = 0.0; var L := d.length(); if L < garde_dist: ag.anime(dt, 0.0); return true
	d /= L; var vv := minf(v, 0.25 + L * 2.4); if danger(p + d * 0.9) and not danger(p): vv = 0.0; tv += dt
	var yaw := atan2(-d.x, -d.z); var ec := wrapf(yaw - ag.rotation.y, -PI, PI); ag.rotation = Vector3(0, ag.rotation.y + clampf(ec, -dt * 5.5, dt * 5.5), 0); vv *= clampf(1.25 - absf(ec) * 1.1, 0.0, 1.0)
	p += d * minf(vv * dt, L); p.y = lerpf(p.y, sol(p), 1.0 - exp(-dt * 14.0)); ag.global_position = p; ag.anime(dt, vv); return false
func _tourne(dt: float, vers: Vector3) -> bool:
	var d := vers - ag.global_position; var ec := wrapf(atan2(-d.x, -d.z) - ag.rotation.y, -PI, PI); ag.rotation = Vector3(0, ag.rotation.y + clampf(ec, -dt * 3.2, dt * 3.2), 0); ag.anime(dt, 0.22 if absf(ec) > 0.25 else 0.0); return absf(ec) < 0.12
func _suit(dt: float, v: float) -> bool:      # suit la liste de points
	if k >= chemin.size(): ag.anime(dt, 0.0); return true
	if _marche(dt, chemin[k], v, 0.35 if k < chemin.size() - 1 else 0.07): k += 1
	return k >= chemin.size()

## point de dialogue : 1,2 a 1,8 m du pilote, du cote accessible (le trottoir d'abord)
func choisit_but() -> bool:
	var b: Bike = g.bike; var f := b.fwd(); var r := f.cross(Vector3.UP); var nez := pt(Vector3(-c.hw - 0.45, 0, -c.hl - 0.55)); var coin := pt(Vector3(c.hw + 0.2, 0, -c.hl - 0.75))
	for s: float in ([1.0, -1.0] if b.auto == null else [-1.0, 1.0]):      # en voiture, d'abord la portiere du conducteur
		var a := g.portiere(s); a.y = sol(a); if absf(a.y - b.position.y) > 0.7: continue
		var via := [nez, coin] if s > 0.0 else [nez]; var z: Vector3 = via[-1]; var ok := not g.mur(z, a) and not g.mur(b.position, a) and not g.voiture_a(a, c)
		if ok: but = a; cote = s; chemin = via + [a]; k = 0; return true
	return false
func _retour() -> void:
	var nez := pt(Vector3(-c.hw - 0.45, 0, -c.hl - 0.55)); var coin := pt(Vector3(c.hw + 0.2, 0, -c.hl - 0.75)); var D := X().affine_inverse() * ag.global_position; chemin = []
	if D.z < -c.hl - 0.3 and D.x > 0.0: chemin.append(coin)
	if D.z < P.poi.z - 0.6: chemin.append(nez)
	chemin.append(pt(Vector3(-c.hw - 0.62, 0, P.poi.z + 0.42))); k = 0; _va("retour")
func dit(t: String, d: float) -> void: g.game.hud.dit("الشرطي" if c.kind != "gend" else "الدركي", t, d); g.repliques.append(t)

## renvoie true tant que la voiture doit etre conduite par la poursuite
func tick(dt: float) -> bool:
	if depart > 0.0: depart -= dt; ag.regard = g.bike.position; ag.anime(dt); return true
	te += dt; var b: Bike = g.bike; var tete := b.position + Vector3(0, 1.45, 0) + b.fwd() * -0.1; var a_pied: bool = et in ["descend", "referme", "approche", "controle", "retour", "rouvre", "remonte"]
	pres = g.game.headless or c.pos.distance_to(g.game.cam.position) < LOIN or a_pied; ag.visible = pres; ag.main_d = Vector3.INF; ag.main_g = Vector3.INF
	# il s'enfuit pendant le controle : chacun remonte par le bon cote, puis la poursuite reprend si une sanction reste due
	if a_pied and not g.stop_ok and suite == "" and not et in ["retour", "rouvre", "remonte"]:
		g.interrompt(self); if suite == "": suite = "poursuit"      # une seule fois par fuite
		if et == "descend":
			if ag.u < 0.5: _va("remonte")      # a peine sorti : il se rassoit ; sinon il finit son mouvement
		else: ag.geste = "stop"; _retour()
	if et == "ouvre" and not g.stop_ok: g.interrompt(self); _va("ferme")
	match et:
		"conduite": g.conduit(q, dt, 8.5 + 9.0 * q.rang + recul, false); ag.regard = tete if c.pos.distance_to(b.position) < 30.0 else Vector3.INF; if g.stop_ok and q.rang == 0 and c.pos.distance_to(b.position) < 26.0: _va("gare")
		"gare":      # il se range derriere, puis verifie que sa porte peut s'ouvrir
			g.conduit(q, dt, 7.0 + recul, true); ag.regard = tete
			if not g.stop_ok: _va("conduite")
			elif absf(c.v) < 0.06 and absf(q.get("ecart", 9.0)) < 0.9 and te > 0.6:
				if porte_libre() and choisit_but(): c.muet = true; _va("frein")
				elif essais < 3: essais += 1; recul += 2.6; te = 0.0; journal.append("recule")
				else: _va("voix")
			elif te > 14.0: _va("voix")
		"frein":
			c.v = 0.0; c.fre = 0.5; if te > 0.7: ag.regard = X() * Vector3(-3.0, 1.2, 6.0)      # il regarde derriere avant d'ouvrir
			if te > 1.5 and (not danger(pt(Vector3(-c.hw - 0.7, 0, P.seat.z))) or te > 9.0): _va("ouvre")
		"ouvre":
			c.v = 0.0; porte = move_toward(porte, OUVERT, dt * 1.25); ag.main_g = X() * poignee(true); if porte >= OUVERT: ag.regard = Vector3.INF; _va("descend")
		"descend":
			ag.u = minf(1.0, ag.u + dt / 2.3); if ag.u < 0.30: ag.main_g = X() * poignee(true)
			ag.suit_voiture(sol(ag.global_position))
			if ag.u >= 1.0:
				ag.u = -1.0; ag.rotation = Vector3(0, ag.global_rotation.y, 0); chemin = [pt(Vector3(-c.hw - 0.62, 0, P.ch.z + P.L + 0.42))]; k = 0
				if suite == "": _va("referme")
				else: _retour()      # il s'est enfui entre-temps : retour direct au volant, porte encore ouverte
		"referme":
			if k < chemin.size(): _suit(dt, 1.1)
			elif _tourne(dt, X() * Vector3(-c.hw, 0, P.ch.z + 0.2)) or te > 4.0:
				porte = move_toward(porte, 0.0, dt * 1.5); ag.main_d = X() * poignee(false)
				if porte <= 0.0:
					ag.regard = tete
					if choisit_but(): _va("approche")
					else: suite = "repart"; _retour()
		"approche":
			ag.regard = tete; if b.position.distance_to(g.stop_p) > 0.8 and te > 0.5 and k < chemin.size(): var r := b.fwd().cross(Vector3.UP); chemin[-1] = b.position + r * cote * 1.18 + b.fwd() * 0.22; chemin[-1].y = sol(chemin[-1])
			if _suit(dt, 1.4): _va("controle")
			elif te > 22.0: suite = "repart"; _retour()      # chemin bloque : il renonce au lieu de traverser
		"controle":
			if Vector2(ag.global_position.x - b.position.x, ag.global_position.z - b.position.z).length() > 1.95 and te > 0.4 and choisit_but(): chemin = [but]; k = 0; ag.geste = ""; _va("approche"); return true      # la moto a ete poussee : il se rapproche avant de continuer
			ag.regard = tete; _tourne(dt, b.position); if g.controle(self, dt): suite = "repart"; ag.geste = ""; ag.regard = Vector3.INF; _retour()
		"retour":
			if te > 0.5: ag.geste = ""
			if _suit(dt, 1.4 if suite == "repart" else 2.3): _va("rouvre")
			elif te > 25.0: ag.global_position = chemin[-1]; _va("rouvre")      # blocage : hors de portee du joueur, jamais a travers un mur
		"rouvre":
			if _tourne(dt, X() * Vector3(-c.hw, 0, P.poi.z - 0.5)) or te > 2.0 or porte > 0.0:
				ag.main_g = X() * poignee(false); if te > 0.45: porte = move_toward(porte, OUVERT, dt * 1.35)
			if porte >= OUVERT: chemin = [pt(Vector3(-1.22, 0, P.seat.z + 0.06))]; k = 0; _va("remonte")
		"remonte":
			if ag.u < 0.0:
				if _suit(dt, 1.0) or te > 4.0: ag.u = 1.0; te = 0.0
			else:
				var r0 := ag.global_transform; ag.u = maxf(0.0, ag.u - dt / 2.3); ag.suit_voiture(sol(ag.global_position)); if te < 0.35: ag.global_transform = r0.interpolate_with(ag.global_transform, te / 0.35)      # derniers centimetres
				ag.anime(0.0); if ag.u <= 0.0: _va("ferme")
		"ferme":
			porte = move_toward(porte, 0.0, dt * 1.5); ag.main_g = X() * poignee(true); if porte <= 0.0: ag.regard = Vector3.INF; _va("demarre")
		"demarre":      # assis, porte fermee : jamais avant
			c.muet = suite == "repart"
			if suite != "repart": suite = ""; recul = 0.0; essais = 0; g.reprend(self); _va("conduite")
			else:
				c.sir = false; c.cl = 1; ag.regard = X() * Vector3(-4.0, 1.2, 8.0); if te > 1.8 and (g.voie_libre(c) or te > 14.0): g.repart(self); _va("libre")
		"voix":      # aucune place pour descendre : il reste au volant et parle au haut-parleur
			c.v = 0.0; c.muet = true; ag.regard = tete
			if not g.stop_ok: c.muet = false; _va("conduite")
			elif g.controle(self, dt): suite = "repart"; _va("demarre")
		"libre":      # il a repris la circulation ; on garde l'agent au volant tant qu'on le voit
			if c.pos.distance_to(b.position) > LOIN * 1.3 or c.e == -1: libere(); return false
	if et in ["conduite", "gare", "frein", "ouvre", "ferme", "demarre", "voix", "libre"]: ag.u = 0.0; ag.suit_voiture(0.0); ag.anime(dt)
	elif et == "descend": ag.anime(dt)
	dessine(); return true
func poignee(dedans: bool) -> Vector3:      # suit la porte
	var v: Vector3 = P.poi - P.ch; if dedans: v = Vector3(0.10, 1.0, P.L * 0.62)
	return P.ch + Basis(Vector3.UP, -porte) * v
func dessine() -> void:
	c.sep = pres and not no.is_empty(); if no.is_empty(): return
	var cu: Color = g.life._cu(c); for i in 2: no[i].visible = pres
	if pres: no[0].multimesh.set_instance_transform(0, Transform3D.IDENTITY); no[0].global_transform = X(); no[1].global_transform = X() * Transform3D(Basis(Vector3.UP, -porte), P.ch); no[1].multimesh.set_instance_transform(0, Transform3D.IDENTITY); for i in 2: no[i].multimesh.set_instance_custom_data(0, cu)
