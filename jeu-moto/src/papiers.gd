class_name Papiers
extends Node3D
## Papiers de la moto : un seul objet, qui sort de la poche du pilote, passe dans sa main, puis dans celle de l'agent, et fait le chemin inverse.
## Sans argent pour l'amende, il reste dans la poche de l'agent : on le recupere en payant a un barrage ou au guichet.
var g: Garde; var bike: Bike
var carte: MeshInstance3D; var billets: MeshInstance3D
var ou := "poche"; var xf := Transform3D.IDENTITY; var de := Transform3D.IDENTITY; var lie := 1.0      # poche, pilote, agent, gauche, lecture, garde ; raccord d'une main a l'autre
var bi_ou := ""; var bi_xf := Transform3D.IDENTITY; var bi_de := Transform3D.IDENTITY; var bi_lie := 1.0
var C := {}                 # scene en cours
var retenus_ := {}          # mode libre ; en campagne la partie enregistree fait foi
const PRISE := Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3(0.135, 0.030, 0.0))      # objet tenu : sa longueur suit les doigts
const DUREE := {salut = 1.9, demande = 1.9, sort = 1.15, tend = 0.95, lit = 2.5, verdict = 2.8, paie = 1.9, encaisse = 1.0, rend = 1.15, range = 1.35, va = 1.7, dette = 2.8, retient = 3.2}

func setup(garde: Garde) -> void:
	g = garde; bike = g.bike; carte = _objet("papiers", Vector3(0.10, 0.004, 0.145)); billets = _objet("billets", Vector3(0.072, 0.006, 0.150))
func _objet(t: String, s: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new(); var G := Geo.new(); var o := StandardMaterial3D.new(); var f := "res://models/tex/%s.png" % t; if ResourceLoader.exists(f): o.albedo_texture = load(f)
	else: o.albedo_color = Color(0.86, 0.80, 0.62)
	o.roughness = 0.62; o.cull_mode = BaseMaterial3D.CULL_DISABLED; var h := s * 0.5
	G.quad(o, Vector3(-h.x, h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z), Rect2(0, 0, 1, 0.5)); G.quad(o, Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z), Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Rect2(0, 0.5, 1, 0.5))
	for k in [-1.0, 1.0]: G.quad(o, Vector3(k * h.x, -h.y, k * h.z), Vector3(k * h.x, -h.y, -k * h.z), Vector3(k * h.x, h.y, -k * h.z), Vector3(k * h.x, h.y, k * h.z), Rect2(0.02, 0.02, 0.02, 0.02)); G.quad(o, Vector3(-k * h.x, -h.y, k * h.z), Vector3(k * h.x, -h.y, k * h.z), Vector3(k * h.x, h.y, k * h.z), Vector3(-k * h.x, h.y, k * h.z), Rect2(0.02, 0.02, 0.02, 0.02))
	m.mesh = G.mesh(); m.visible = false; m.top_level = true; add_child(m); return m

## ---- papiers retenus ----
func retenus() -> Dictionary: return g.game.hawma.P.d.papiers if g.game.hawma != null and g.game.hawma.actif else retenus_
func rend() -> void: _ecrit({}); ou = "poche"
func retient(n: int) -> void: _ecrit({n = n}); ou = "garde"      # n : amendes du jour ; les proces-verbaux deja recus restent comptes a part
func _ecrit(d: Dictionary) -> void:
	if g.game.hawma != null and g.game.hawma.actif: g.game.hawma.P.d.papiers = d
	else: retenus_ = d
func bourse() -> int: return g.game.hawma.P.total() if g.game.hawma != null and g.game.hawma.actif else g.game.money
func du_total() -> int:      # ce que l'agent lit dans le dossier : la somme due avec les papiers, et les proces-verbaux impayes
	var n := int(retenus().get("n", 0)); if g.game.hawma != null and g.game.hawma.actif: for a in g.game.hawma.P.d.amendes: n += int(a.n)
	return n
func a_payer() -> bool: return not retenus().is_empty() and bourse() >= du_total()
func _regle(n: int) -> void:
	if g.game.hawma != null and g.game.hawma.actif: g.game.hawma.P.depense(n, "مخالفة", "Contravention"); g.game.hawma.P.d.amendes = []
	else: g.game.money = maxi(0, g.game.money - n)
	g.game.hud.pop("-%d دج" % n); if not g.game.headless: g.game.snd.coin.play()

## ---- scene ---- ag : agent debout pres du pilote ; s : son cote (1 a droite) ; f : amende du jour ; geste : ou ecrire son geste
func actif() -> bool: return not C.is_empty()
func ouvre(ag: Agent, s: float, qui: String, salut: String, f: int, geste: Callable) -> void:
	var r := not retenus().is_empty(); C = {ag = ag, s = s, qui = qui, f = f, geste = geste, n = -1, t = 0.0, et = "", E = ["salut", "dette"] if r else ["salut", "demande", "sort", "tend", "lit", "verdict"], salut = salut, du = 0, ret = 0, juge = false, vu = 0.0}
	ag.sans_papier = true; bike.main = {k = 1 if s > 0.0 else 0, p = _poche(), fx = Vector3.FORWARD, fy = Vector3.UP, serre = 0.5, w = 0.0}
func _dis(t: String, d: float) -> void: g.game.hud.dit(C.qui, t, d); g.repliques.append(t)
func _entre() -> void:
	C.n += 1; C.t = 0.0
	if C.n >= C.E.size(): return
	C.et = C.E[C.n]; var d: float = DUREE[C.et]
	match C.et:
		"salut": C.geste.call("salut"); _dis(C.salut, d + 0.2)
		"demande": C.geste.call("demande"); _dis("ورّيني أوراق الموتو من فضلك", d + 1.4)
		"tend": g.game.hud.dit("أنت", "تفضّل خويا", 1.6)
		"lit": C.geste.call("lit")
		"verdict", "dette":
			var n := 0
			if C.f > 0: n = int(C.f * Garde.BAREME[g.bareme]) * (1 if g.game.hawma == null or not g.game.hawma.actif or g.game.hawma.vie.assuree(bike.modele) else 2); g.amendes += 1; g.total += n; g.faute = 0; if not g.game.headless: g.game.snd.sifflet.play()
			C.juge = true; C.ret = n + int(retenus().get("n", 0)); C.du = n + du_total(); C.geste.call("lit" if C.et == "verdict" else "parle")
			if C.du <= 0: _dis("كلش في بلاصتو، أوراقك ملاح", d); C.E.append_array(["rend", "range", "va"])
			elif bourse() >= C.du: _dis(((g.motif + "، الغرامة %d دج" if g.motif != "" else "راك فتّ القانون، عندك مخالفة %d دج") if n > 0 else "راك جيت تخلّص؟ عليك %d دج" if C.et == "dette" else "عندك مخالفات ما خلّصتهمش: %d دج") % C.du, d); C.E.append_array(["paie", "encaisse", "rend", "range", "va"])
			elif C.et == "dette": retient(C.ret); _dis("أوراقك مازالو عندنا. كي يكونو عندك %d دج ولّي تدّيهم" % C.du, d); C.E.append("va")
			else: _dis("المخالفة %d دج وما عندكش باش تخلّص؟" % C.du, d); C.E.append_array(["retient", "va"])
		"paie": C.geste.call("demande")
		"rend": C.geste.call(""); _dis("هاك أوراقك", d + 0.3)
		"retient": C.geste.call(""); _ecrit({n = C.ret}); _dis("الأوراق يبقاو عندنا. كي تخلّص %d دج ترجّعهم" % C.du, d); g.game.hud.say("الأوراق عند الشرطة: خلّص %d دج باش ترجّعهم" % C.du, Color(1.0, 0.7, 0.4), 5.0)
		"va": C.geste.call("va"); _dis("صحّيت، تقدر تروح. ربي يحفظك", d + 0.6)
func tick(dt: float) -> bool:      # vrai quand la scene est terminee
	if C.is_empty(): return true
	if not is_instance_valid(C.ag): coupe(); return true
	if C.n < 0: _entre()
	C.t += dt; var t: float = C.t; var ag: Agent = C.ag; var B: Dictionary = bike.main; var et: String = C.et; var M := rencontre(); var libre := true; var but := _poche(); bike.vers = ag.global_position + Vector3.UP * 1.55; ag.main_d = Vector3.INF
	var ouverte := [Vector3(0.80 * C.s, 0.06, -0.55).normalized(), Vector3(-0.12 * C.s, 0.98, 0.10).normalized()]; var dedans := [Vector3(-0.86 * C.s, 0.20, 0.42).normalized(), Vector3(0.15 * C.s, 0.05, 0.98).normalized()]; var pose := dedans
	match et:
		"sort": libre = false; if t > 0.62: _vers("pilote")
		"tend": libre = false; but = M; pose = ouverte; ag.main_d = to_monde(M)
		"lit": if ou != "lecture" and ag.g0 == "lit" and ag.gk > 0.3: _vers("lecture")      # la main attend que les deux bras soient en place
		"paie":
			libre = false; if ou != "garde": _vers("gauche")
			if t > 0.55 and bi_ou == "": bi_ou = "pilote"; bi_lie = 1.0
			if t > 0.75: but = M; pose = ouverte; ag.main_d = to_monde(M)
		"encaisse": ag.main_d = ag.to_global(Vector3(-0.02, 1.20, -0.20)); if t > 0.55: bi_ou = ""
		"rend":
			libre = false; but = M; pose = ouverte; ag.main_d = to_monde(M) if t > 0.25 or ou != "garde" else ag.to_global(Vector3(-0.02, 1.24, -0.18))
			if ou in ["lecture", "gauche", "garde", "poche"]: _vers("agent")
		"range": libre = t > 0.85; if t > 0.70: ou = "poche"
		"retient":
			ag.main_d = ag.to_global(Vector3(-0.02, 1.24, -0.18)) if t < 1.1 else Vector3.INF
			if t > 0.95: ou = "garde"
			elif ou in ["lecture", "gauche"]: _vers("agent")
	# la main du pilote quitte la poignee, va a la poche ou vers l'agent, puis revient
	B.w = move_toward(B.w, 0.0 if libre else 1.0, dt * (2.4 if libre else 2.9)); if B.w <= 0.02: B.p = but; B.fx = pose[0]; B.fy = pose[1]
	else: var k := 1.0 - exp(-dt * 8.0); B.p = B.p.lerp(but, k); B.fx = (B.fx as Vector3).lerp(pose[0], k); B.fy = (B.fy as Vector3).lerp(pose[1], k)
	if bike.auto != null: bike.auto.vitre_but = 1.0; bike.auto.vitre_t = 0.5; bike.auto.cote_v = C.s
	B.serre = 0.42; bike.main = B; _dessine(dt)
	var fin: float = DUREE[et]; var pret := true
	if et in ["tend", "paie", "rend"]: pret = _ecart() < 0.17 or t > fin + 1.2      # l'echange se fait quand les deux mains se touchent
	if t < fin or not pret: return false
	match et:
		"tend": _vers("agent")
		"paie": bi_de = bi_xf; bi_lie = 0.0; bi_ou = "agent"; _regle(C.du); g.quitte()      # payee : plus personne ne le cherche
		"rend": _vers("pilote"); rend(); ou = "pilote"
	_entre()
	if C.n < C.E.size(): return false
	ferme(); return true
func ferme() -> void:
	if not C.is_empty() and is_instance_valid(C.ag): C.ag.main_d = Vector3.INF; C.ag.sans_papier = false
	C = {}; bi_ou = ""; carte.visible = false; billets.visible = false; bike.vers = Vector3.INF; if ou != "garde": ou = "poche"
## il repart en pleine scene : ce qui est dans la main de l'agent y reste
func coupe() -> void:
	if C.is_empty(): return
	if ou in ["agent", "lecture", "gauche"] and not g.acquitte:
		retient(int(C.ret) if C.juge else maxi(200, int(C.f * Garde.BAREME[g.bareme]))); g.game.hud.say("هربت والأوراق عند الشرطي! عليك %d دج" % du_total(), Color(1.0, 0.5, 0.4), 4.5)
	ferme()

## ---- positions ----
func _poche() -> Vector3:      # poche interieure du blouson, repere de la moto
	var a: float = bike.D.tilt + 0.10; var h: Vector3 = bike.D.hip; var s: float = C.get("s", 1.0); return h + Vector3(-0.035 * s, 0.36 * cos(a), -0.36 * sin(a) - 0.17)
func rencontre() -> Vector3:      # point ou les deux mains se rejoignent, repere de la moto
	var h: Vector3 = bike.D.hip; var p: Vector3 = bike.chassis.global_transform.affine_inverse() * (C.ag.to_global(Vector3(0.10, 1.12, -0.50))); if bike.auto != null: return Vector3((bike.auto.hw + 0.05) * C.s, h.y + 0.56, h.z - 0.30)      # par la fenetre
	return Vector3(clampf(absf(p.x), 0.50, 0.74) * C.s, clampf(p.y, 1.02, 1.20), clampf(p.z, h.z - 0.62, h.z - 0.12))
func to_monde(p: Vector3) -> Vector3: return bike.chassis.global_transform * p
static func _main(r: Rider, S: String) -> Transform3D:      # la feuille repose sur le bout des doigts, le pouce a cote : jamais a travers la main
	var x := r.gp[r.bi(S + "Hand")]; var G := r.sk.global_transform; var h := G * x.origin; var hb := (G.basis * x.basis).orthonormalized(); var np := hb.y; var i1 := r.bi(S + "Finger12"); var i2 := r.bi(S + "Finger22"); var i3 := r.bi(S + "Finger32"); var po := r.bi(S + "Finger02")
	if i1 < 0 or i2 < 0 or i3 < 0 or po < 0: var w := G * Transform3D(x.basis.orthonormalized(), x.origin) * PRISE; return Transform3D(w.basis.orthonormalized(), w.origin)
	var a1 := G * r.gp[i1].origin; var a2 := G * r.gp[i2].origin; var a3 := G * r.gp[i3].origin; var la := (a1 - a3).normalized(); var A := (a1 + a2 + a3) / 3.0 + np * 0.020; var d := A - (h + np * 0.048); d = (d - la * d.dot(la)).normalized(); var n := la.cross(d).normalized(); if n.dot(np) < 0.0: n = -n
	for q: Vector3 in [a1, a2, a3]: A += n * maxf(0.0, (q - A).dot(n) + 0.016)      # tous les bouts de doigts dessous
	var zz := -d; var xx := n.cross(zz).normalized(); return Transform3D(Basis(xx, n, zz), A + d * 0.018 - la * 0.006)
## a deux mains, pour lire : posee sur les doigts des deux mains, le texte vers les yeux
static func _lecture(r: Rider) -> Transform3D:
	var G := r.sk.global_transform; var R: Array = []; var Lg: Array = []
	for k in ["12", "22", "32"]:
		var i := r.bi("R Finger" + k); var j := r.bi("L Finger" + k); if i < 0 or j < 0: return r.global_transform * r.get("papier").transform
		R.append(G * r.gp[i].origin); Lg.append(G * r.gp[j].origin)
	var mr: Vector3 = (R[0] + R[1] + R[2]) / 3.0; var ml: Vector3 = (Lg[0] + Lg[1] + Lg[2]) / 3.0; var xx := (mr - ml).normalized(); var haut: Vector3 = ((R[0] - R[2]) + (Lg[0] - Lg[2])).normalized(); haut = (haut - xx * haut.dot(xx)).normalized(); var n := haut.cross(-xx).normalized()
	var oeil := r.global_transform.basis.z.normalized() * 0.55 + Vector3.UP; if n.dot(oeil) < 0.0: n = -n
	n = (n + oeil.normalized() * 0.8).normalized(); n = (n - xx * n.dot(xx)).normalized(); var zz := xx.cross(n).normalized(); var c := (mr + ml) * 0.5
	var mx := -1.0
	for q: Vector3 in R + Lg: mx = maxf(mx, (q - c).dot(n))
	return Transform3D(Basis(xx, n, zz), c + n * (mx + 0.026) - zz * 0.012)
func _source(o: String) -> Transform3D:
	match o:
		"pilote": return _main(bike.rider, "R " if C.s > 0.0 else "L ")
		"agent": return _main(C.ag, "R ")
		"gauche": return _main(C.ag, "L ")
		"lecture": return _lecture(C.ag)
	return xf
func _ecart() -> float: return _source("pilote").origin.distance_to(_source("agent").origin)
func _vers(o: String) -> void:
	if ou == o: return
	if ou in ["poche", "garde"]: lie = 1.0
	else: de = xf; lie = 0.0
	ou = o; if not g.game.headless and not o in ["lecture"]: g.game.snd.papier.pitch_scale = randf_range(0.9, 1.15); g.game.snd.papier.volume_db = -9.0; g.game.snd.papier.play()
func _dessine(dt: float) -> void:
	lie = move_toward(lie, 1.0, dt * 5.0); bi_lie = move_toward(bi_lie, 1.0, dt * 5.0); carte.visible = not ou in ["poche", "garde"]; billets.visible = bi_ou != ""
	if carte.visible: var q := _source(ou); xf = q if lie >= 1.0 else de.interpolate_with(q, smoothstep(0.0, 1.0, lie)); carte.global_transform = xf
	if billets.visible: var q := _source(bi_ou); bi_xf = q if bi_lie >= 1.0 else bi_de.interpolate_with(q, smoothstep(0.0, 1.0, bi_lie)); billets.global_transform = bi_xf
