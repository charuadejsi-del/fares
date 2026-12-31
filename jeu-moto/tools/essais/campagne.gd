extends SceneTree
# robot : joue les missions demandees (CH=p01,p02 ou p, s, r, d, tout), verifie les trajets dans le secteur, le paiement unique et la reprise a chaque etape
var g; var h; var R; var pb := 0
func _init() -> void: _go()
func dit(s) -> void: print("CAMP ", s)
func echec(s) -> void: pb += 1; print("CAMP ECHEC ", s)
func pas(dt := 0.033) -> void: g._process(dt); R._process(dt)
func va(p: Vector3) -> void:      # verifie le trajet puis pose la moto au but, arretee
	var L = g.K.route(Vector2(g.bike.position.x, g.bike.position.z), Vector2(p.x, p.z), Vector2(g.bike.fwd().x, g.bike.fwd().z), g.bike.position.y); var hors := 0
	for q in L: if not Centre.dans(q): hors += 1
	if hors > 0: echec("%s etape %d : trajet hors secteur (%d points)" % [h.M.get("id", "?"), h.i, hors])
	if L.is_empty(): echec("pas de trajet vers %s" % p)
	elif L[-1].distance_to(Vector2(p.x, p.z)) > 55.0: echec("%s : le trajet s'arrete a %d m du but %s" % [h.M.get("id", "?"), int(L[-1].distance_to(Vector2(p.x, p.z))), p])
	var y: float = g.bike.yaw; g.bike.reset_to(Vector3(p.x, g.city.base_y(p + Vector3.UP), p.z), y); g.city.stream(g.bike.position, true); g.life.clear_near(g.bike.position, 9.0)
func reprise(id: String) -> void:      # sauver, tout oublier, recharger : meme etape, meme argent
	h.sauve(true); var c: Dictionary = h.P.d.cours.duplicate(true); var a: int = h.P.total(); h.ferme(); h.ouvre(false)
	if not h.P.d.cours.has("id") or h.P.d.cours.id != id or int(h.P.d.cours.i) != int(c.i): echec("%s : reprise a l'etape %s au lieu de %s" % [id, h.P.d.cours, c.i])
	if h.P.total() != a: echec("%s : argent %d -> %d apres reprise" % [id, a, h.P.total()])
func joue(id: String, ch := 0) -> bool:
	h._nettoie(); h.M = {}; if h.P.total() < 60000: h.P.gagne(60000, "essai", "essai")
	var avant: int = h.P.total(); if not h.lance(id): echec(id + " introuvable"); return false
	var n := 0; var vu := {}; var der := -1; var lent := 0
	while h.M.has("id") and n < 9000:
		n += 1; lent += 1; if h.i != der: der = h.i; lent = 0
		if lent > 2400: echec("%s bloque a l'etape %d %s ph=%s ctl=%s poursuite=%d loin=%.1f v=%.1f chute=%.1f fige=%s" % [id, h.i, str(h.S).left(120), h.st.get("ph", h.st.get("phase", "")), g.garde.en_controle(), g.garde.chase.size(), h.loin(g.target.pos) if g.target != null else -1.0, g.bike.v, g.bike.fall, h.fige]); return false
		if not R.choix.is_empty():
			if R.ch_t > 0.3:
				if h.echec: echec("%s rate a l'etape %d : %s" % [id, h.i, R.ch_ar]); return false
				var k: int = mini(ch, R.choix.size() - 1); if h.S[0] == "diag" and h.st.phase == "verdict": k = int(h.S[1].bon)
				if h.S[0] == "achat": k = 0
				if h.S[0] == "ordre": for z in h.st.R.size(): if int(h.st.R[z]) == int(h.st.k): k = z
				R.repond(k)
			pas(); continue
		if R.parle(): R.t = maxf(R.t, 0.3); R.passe()
		if h.S.is_empty(): pas(); continue
		var t: String = h.S[0]
		if t in h.REPRISE and not vu.has(h.i): vu[h.i] = true; if not t in ["choix", "diag", "achat", "ordre", "finance"]: reprise(id); pas(); continue
		match t:
			"va", "travaux", "poursuite", "controle", "cherche", "sonnerie", "photo", "course", "defi", "atelier":
				if t == "atelier": for z in g.bike.deg.liste(): g.bike.deg.repare(z)
				if t == "atelier": g.bike.deg.repeint()
				if t == "defi" and h.S[1].has("moto") and g.bike.modele != h.S[1].moto: h.P.d.motos.append(h.S[1].moto); h.monte(h.S[1].moto)
				if t == "controle" and lent in [4, 40]:
					var b: Dictionary = h._barrage(); var q: Vector3 = b.pos - b.dir * (70.0 if lent == 4 else 9.0); g.bike.reset_to(Vector3(q.x, g.city.base_y(q + Vector3.UP), q.z), atan2(-b.dir.x, -b.dir.z)); g.city.stream(g.bike.position, true); g.life.clear_near(g.bike.position, 9.0)
				elif t == "controle": pass
				elif t == "photo" and h.photo: h.S[2] = h.S[2].duplicate(); h.S[2].tol = 400.0; h.declenche()
				elif t == "course" and h.st.phase == "course" and lent > 200: h.st.k = int(h.S[1].get("tours", 2)) * Centre.trace().size()
				elif t == "poursuite":
					if lent % 30 == 9: g.bike.reset_to(h.fuyard.position + Vector3(0, 0.2, 5), g.bike.yaw); g.city.stream(g.bike.position, true)
					h.fuyard.allure = 25.0
				elif t == "defi" and h.st.get("ph", "") == "pret": Defis._resultat(h, h.S[1].seuils[0])
				elif t == "cherche" and g.target == null and lent % 60 == 59: va(h.st.bon.pos)
				elif t == "sonnerie" and g.target == null and lent % 20 == 19: va(h.st.but)
				elif g.target != null and lent % 12 == 5 and t != "controle": va(g.target.pos)
		pas(); if n % 60 == 0: await process_frame
	if h.M.has("id"): echec(id + " trop long"); return false
	if not h.P.d.fait.has(id): echec(id + " non notee"); return false
	var fin: int = h.P.total(); h.ferme(); h.ouvre(false); if h.P.total() != fin or not h.P.d.fait.has(id) or h.P.d.cours.has("id"): echec("%s : etat final perdu a la reprise (%d, %d)" % [id, fin, h.P.total()])
	dit("%s ok  gain=%d  images=%d  niveau=%d" % [id, fin - avant, n, h.P.niveau()]); return true
func _go() -> void:
	g = load("res://main.tscn").instantiate(); root.add_child(g); await process_frame; g.set_process(false); h = g.hawma; R = h.recit; R.set_process(false)
	var q := OS.get_environment("CH"); var L := []
	Contenu.tout()
	for x in (q if q != "" else "p").split(","):
		if x == "tout": L = Contenu.ordre.duplicate()
		elif x.length() == 1: L.append_array(Contenu.liste(x))
		else: L.append(x)
	g.campagne(true); var a0: Vector3 = g.bike.position; dit("nouvelle partie : %s dans le secteur=%s argent=%d moto=%s" % [a0.snapped(Vector3.ONE), Centre.dans3(a0), h.P.total(), g.bike.modele])
	var ok := 0; for id in L: if await joue(id, int(OS.get_environment("OPT"))): ok += 1
	dit("%d/%d missions, problemes=%d, niveau %d, axes %s" % [ok, L.size(), pb, h.P.niveau(), h.P.d.axe]); quit(1 if pb > 0 else 0)
