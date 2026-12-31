extends SceneTree
# commerces du quartier (touche B), gestion du garage, assurance et amendes
func _init() -> void: _go()
func _go() -> void:
	var g = load("res://main.tscn").instantiate(); root.add_child(g); await process_frame; g.set_process(false); var h = g.hawma; g.campagne(true); h.P.gagne(90000, "essai", "essai"); var mal := 0; var vus := []
	h._nettoie(); h.M = {}; h.recit.ar = ""; h.recit.choix = []; h.offre = ""
	for q in g.city.places:
		if not q.has("genre") or not h.SERVICES.has(q.genre) or vus.has(q.genre) or (q.genre == "im" and q.name != Vie.LOGIS[h.P.d.logement][4]): continue
		vus.append(q.genre); g.bike.position = q.pos; g.bike.v = 0.0; h.srv_t = 0.0; h.P.d.faim = 0.8; h.P.d.fatigue = 0.8; h.P.d.sale[g.bike.modele] = 0.9; h._services(0.1); var a := int(h.P.total())
		if h.srv != q.genre: print("SRV ", q.genre, " ", q.name, " non reconnu : ", h.srv, " arrete=", h.arrete(), " M=", h.M.size()); mal += 1; continue
		h.sert(); var app: String = h.tel.app if h.tel.visible else ""; print("SRV ", q.genre, " ", q.name, " cout=", a - int(h.P.total()), " appli=", app, " faim=", h.P.d.faim, " fatigue=", snappedf(h.P.d.fatigue, 0.01), " sale=", h.P.d.sale[g.bike.modele])
		if h.tel.visible: h.tel.ferme()
	print("SRV genres absents de la carte : ", h.SERVICES.keys().filter(func(k): return not vus.has(k) and k != "at"))
	h.P.d.usure[g.bike.modele] = 0.7; g.bike.usure = 0.7; h.srv = "at"; h.sert(); if g.bike.usure > 0.01: mal += 1; print("SRV revision sans effet")
	h.P.d.amendes = []; h.P.d.assure = {}; h.verbalise(1000, "essai"); h.P.d.assure = {g.bike.modele: {t = "tiers", j = 99}}; h.verbalise(1000, "essai"); print("SRV amendes sans puis avec assurance : ", h.P.d.amendes.map(func(x): return x.n))
	h.P.d.local = "كراج قديم"
	for e in h.tel.EQUIP: h.tel.fais("equip:" + e)
	for k in 2: h.tel.fais("embauche:0")
	h.vie._garage(); print("SRV equipe ", h.P.d.perso, " clients ", h.P.d.clients)
	print("SRV equipements ", h.P.d.equip, " sante ", h.P.d.sante); print("SRV fin problemes=", mal); quit()
