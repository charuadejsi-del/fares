extends SceneTree
# parcours complet conduit par le pilote automatique : nouvelle partie, CUXi, pizza sous la pluie, controle de police, paiement, chute, reparation partielle, sauvegarde, reprise
var g; var h; var R; var pb := 0; var tm := 0.0; const D := 1.0 / 30.0
func _init() -> void: _go()
func dit(s) -> void: print("PARC ", snappedf(tm, 1.0), "s ", s)
func bon(c: bool, s: String) -> void:
	if not c: pb += 1
	print("PARC ", "ok    " if c else "ECHEC ", s)
func pas() -> void: g._process(D); R._process(D); tm += D
func roule(id: String, mx := 900.0) -> bool:
	var t0 := tm; g.auto = true; var n := 0
	while h.M.has("id") and tm - t0 < mx:
		if R.choix.size() > 0 and R.ch_t > 0.6:
			if h.echec: dit("rate : " + R.ch_fr); R.repond(0)
			else: R.repond(int(h.S[1].bon) if h.S[0] == "diag" and h.st.phase == "verdict" else 0)
		if h.S.size() > 0 and h.S[0] == "cherche" and g.target == null and not h.st.has("joint"): g.target = {name = "x", pos = h.st.bon.pos, quarter = "", main = false}; g._reroute()
		if h.S.size() > 0 and h.S[0] == "cherche" and g.target != null and g.target.name == "x" and h.loin(g.target.pos) < 6.0 and absf(g.bike.v) < 1.0: g.auto = false; g.bike.in_gas = 0.0
		elif h.S.size() > 0 and h.S[0] in ["va", "cherche"]: g.auto = true
		else: g.auto = false
		if h.S.size() > 0 and h.S[0] == "defi" and h.st.get("ph", "") == "pret": Defis._resultat(h, h.S[1].seuils[1])
		if h.S.size() > 0 and h.S[0] == "defi" and h.st.get("ph", "") == "va": g.auto = true
		pas(); n += 1; if n % 90 == 0: await process_frame
	g.auto = false; return not h.M.has("id")
func _go() -> void:
	seed(5); g = load("res://main.tscn").instantiate(); root.add_child(g); await process_frame; g.set_process(false); h = g.hawma; R = h.recit; R.set_process(false); g.campagne(true); var P = h.P
	bon(g.bike.modele == "cuxi" and Centre.dans3(g.bike.position) and P.total() == 1200, "nouvelle partie : CUXi, 1200 DZD, dans le secteur")
	for id in ["p01", "p02"]: h.lance(id); var ok: bool = await roule(id); bon(ok and P.d.fait.has(id), "%s conduite de bout en bout, argent %d, chutes %d" % [id, P.total(), P.d.chutes])
	g.meteo.choisit(2, true); g.apply_time(); h.lance("p03"); var a0: int = P.total(); var ok3: bool = await roule("p03"); bon(ok3, "pizza livree sous la pluie (humidite %.2f, adherence %.2f), +%d DZD" % [g.meteo.H, g.bike.adherence(), P.total() - a0])
	var a1: int = P.total(); h.ferme(); h.ouvre(false); bon(P.total() == a1 and not P.d.cours.has("id"), "recharger apres la remise ne paie pas deux fois (%d)" % P.total())
	# controle de police au barrage, jusqu'au bout
	h._nettoie(); h.M = {}; h.attente = 999.0; var b: Dictionary = g.garde.posts[0]; var p: Vector3 = b.pos - b.dir * 60.0; g.place_bike(p, atan2(-b.dir.x, -b.dir.z)); b.oblige = true; b.fait = 0.0; b.vu = false; h.sauve(); g.garde.repliques.clear(); g.target = {name = "barrage", pos = b.pos - b.dir * 2.0, quarter = "", main = false}; g._reroute(); g.auto = true; var t0 := tm; var fini := false; var nb := {}
	while tm - t0 < 150.0 and not fini:
		pas(); if not b.ctl.is_empty(): nb.vu = true
		if nb.has("vu") and b.ctl.is_empty(): fini = true
	g.auto = false; b.oblige = false; bon(fini and g.garde.repliques.size() >= 3 and g.garde.chase.is_empty(), "controle au barrage complet en %d s : %d phrases" % [int(tm - t0), g.garde.repliques.size()])
	# chute controlee, cote droit, reparation d'une seule piece
	g.target = null; g.bike.deg.repare_tout(); g.place_bike(g.dep, g.dep_yaw); g.bike.v = 14.0; g.bike.lean = 0.5; g.bike.crash(Vector2(0.4, 0.0), true); t0 = tm
	while g.bike.fall > 0.0 and tm - t0 < 40.0: pas()
	var L: Array = g.bike.deg.liste(); var dr := 0; var ga := 0; for m in g.bike.deg.etat().m: dr += 1 if float(m[1]) > 0.05 else 0; ga += 1 if float(m[1]) < -0.05 else 0
	bon(g.bike.fall <= 0.0 and (dr > ga), "chute a droite puis reprise en %d s : marques droite %d, gauche %d, pieces abimees %s" % [int(tm - t0), dr, ga, L])
	g.bike.deg.abime("retro_d", 0.7, Vector3(0.3, 1.0, -0.4), Vector3.RIGHT); g.bike.deg.abime("coque_d", 0.6, Vector3(0.25, 0.6, 0.0), Vector3.RIGHT); var nx: int = g.bike.deg.liste().size(); h.sauve(true); h.ferme(); h.ouvre(false); bon(g.bike.deg.liste().size() == nx and g.bike.deg.g("coque_d") >= 0.55, "degats retrouves apres reprise : %d pieces" % nx)
	var l: Dictionary = g.atelier.lieux[0]; g.place_bike(l.pos, l.yaw); g.atelier.tick(); g.atelier.entre(); var a2: int = P.total(); L = g.bike.deg.liste(); var z: String = L[0]; var px: int = g.bike.deg.prix(z); g.atelier.action("rep_0"); bon(g.bike.deg.g(z) <= 0.0 and g.bike.deg.liste().size() == L.size() - 1 and P.total() == a2 - px, "reparation d'une seule piece (%s, %d DZD), les autres restent" % [z, px]); g.atelier.action("sortir")
	# panne seche sans argent : toujours une solution
	P.d.essence.cuxi = 0.0; g.money = 0; P.d.banque = 0; for i in 40: pas()
	bon(g.bike.sec, "reservoir vide : moteur coupe"); await h.depanne(); for i in 10: pas()
	bon(not g.bike.sec and P.total() == 0 and float(P.d.essence.cuxi) > 1.0, "depannage gratuit sans argent")
	h.sauve(true); var e: float = P.d.essence.cuxi; h.ferme(); h.ouvre(false); bon(absf(float(P.d.essence.cuxi) - e) < 0.01 and P.d.fait.size() == 3, "sauvegarde et reprise : essence, 3 missions faites")
	print("PARC fin : %d probleme(s), %d s de jeu" % [pb, int(tm)]); quit(1 if pb > 0 else 0)
