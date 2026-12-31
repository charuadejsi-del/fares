extends SceneTree
# declenche les cinquante evenements pres du joueur, repond, puis verifie le retour a la normale
var g; var h; var pb := 0
func _init() -> void: _go()
func pas(n: int) -> void: for i in n: g._process(0.033); h.recit._process(0.033)
func _go() -> void:
	g = load("res://main.tscn").instantiate(); root.add_child(g); await process_frame; g.set_process(false); h = g.hawma; h.recit.set_process(false); g.campagne(true); h.attente = 1e9; h.vie.P.d.temps = -1e9; var E = h.evts; var faits := 0; pas(30)
	var fixes: int = g.life.cars.filter(func(c): return c.fix).size(); var libres0 := 0; for x in Centre.libre: libres0 += x
	for q in Evts.L:
		E.t = 1e9; h.recit.tais(); h.recit.retire(); g.bike.v = 8.0; if q[1] == "noir": g.time_i = 2; g.apply_time()
		var ok := false; var essais := 0
		while not ok and essais < 25:
			essais += 1; if q[1] in ["auto", "pnj", "foule", "secours"]: var L: Dictionary = h.city.places[(essais * 7 + faits) % h.city.places.size()]; var z: Array = h.devant(L.pos, 0.0); g.place_bike(z[0], z[1]); g.life._player_edge(g.bike.position); g.life.view = g.bike.fwd()
			if h.voisin != "": h._enleve(h.voisin); h.voisin = ""
			ok = E.lance(q)
		if not ok: pb += 1; print("EVT ECHEC pas de place pour ", q[0]); continue
		faits += 1; var or0: int = h.P.d.xp
		if q[1] in ["pnj", "auto"]:
			var n = h.pnjs["evt"]; g.bike.reset_to(n.position + Vector3(0, 0, 3.0), 0.0); var k := 0
			while h.recit.choix.is_empty() and k < 200: k += 1; h.recit.passe(); g._process(0.033); h.recit._process(0.033); g.bike.v = 0.0
			if h.recit.choix.is_empty(): pb += 1; print("EVT ECHEC pas de question ", q[0])
			else: h.recit.ch_t = 1.0; h.recit.repond(0); pas(5)
			if h.fige: pb += 1; print("EVT ECHEC joueur bloque ", q[0])
		else: E.a["klaxon"] = true; if q[1] == "foule": g.bike.reset_to(E.a.pos, 0.0)
		pas(20); E.a.t = 900.0; if E.a.has("rue"): var z: Array = h.devant(h.city.places[0].pos); g.place_bike(z[0], z[1]); 
		pas(3); if not E.ev.is_empty(): E.arrete()
		var f1: int = g.life.cars.filter(func(c): return c.fix).size(); var l1 := 0; for x in Centre.libre: l1 += x
		var restes: Array = h.pnjs.keys().filter(func(z): return str(z).begins_with("evt"))
		if f1 != fixes or l1 != libres0 or not restes.is_empty() or h.city.courant < 1.0: pb += 1; print("EVT ECHEC retour a la normale ", q[0], " voitures fixes ", f1, "/", fixes, " rues ", l1, "/", libres0, " ", restes)
		if faits % 5 == 0: await process_frame
	print("EVT ", faits, "/", Evts.L.size(), " evenements, problemes=", pb, " xp=", h.P.d.xp, " total=", h.P.total()); quit(1 if pb > 0 else 0)
