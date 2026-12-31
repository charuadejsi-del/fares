extends SceneTree
# controle de papiers : de la main a la main, amende payee, papiers retenus sans argent, puis rendus au guichet et au barrage
var g; var G; var R := {}
func _init() -> void: _go()
func scene(argent: int, faute: int) -> Dictionary:
	g.garde.remise(); g.hawma.P.d.cash = argent; g.money = argent; g.hawma.P.d.banque = 0; g.hawma.P.d.amendes = []; var a := Agent.new(); g.add_child(a); a.batir("pol", 0.3); var b = g.bike; var r: Vector3 = b.fwd().cross(Vector3.UP); a.global_position = b.position + r * 1.18 + b.fwd() * 0.22; a.look_at(Vector3(b.position.x, a.global_position.y, b.position.z), Vector3.UP); G.pap.ouvre(a, 1.0, "الشرطي", "السلام عليكم", faute, func(x: String): a.geste = x)
	var t := 0.0; var o := {ordre = [], saut = 0.0, ecart = 9.0, a = a}; var p0 := Vector3.INF; var ou0 := ""
	while not G.pap.tick(1.0 / 60.0) and t < 60.0:
		a.anime(1.0 / 60.0); b.pose_rider(1.0 / 60.0); t += 1.0 / 60.0; var P = G.pap
		if P.ou != ou0: ou0 = P.ou; if ou0 != "poche" or not o.ordre.is_empty(): o.ordre.append(P.ou)
		if P.carte.visible and p0 != Vector3.INF: o.saut = maxf(o.saut, P.xf.origin.distance_to(p0))
		p0 = P.xf.origin if P.carte.visible else Vector3.INF
		if P.C.get("et", "") in ["tend", "rend"]: o.ecart = minf(o.ecart, P._ecart())
	o.t = snappedf(t, 0.1); a.queue_free(); return o
func _go() -> void:
	g = load("res://main.tscn").instantiate(); root.add_child(g); await process_frame; g.set_process(false); G = g.garde; g.campagne(true); var P = g.hawma.P
	for m in Bike.ORDRE:
		if not Bike.dispo(m): continue
		g.bike.build(m); g.bike.reset_to(g.bike.position, g.bike.yaw); P.d.papiers = {}; var o := scene(5000, 0); print("PAP ", m, " ", o.t, " s, main a main ", snappedf(o.ecart, 0.02), " m, plus grand saut ", snappedf(o.saut, 0.01), " m, ", o.ordre); R["%s : rendus" % m] = o.ordre == ["pilote", "agent", "lecture", "agent", "pilote", "poche"] and o.ecart < 0.18 and o.saut < 0.12 and P.d.papiers.is_empty()
	g.bike.build("cuxi"); g.bike.reset_to(g.bike.position, g.bike.yaw)
	var o := scene(5000, 400); R["amende payee sur place"] = g.money < 5000 and P.d.papiers.is_empty() and o.ordre[-1] == "poche"; print("PAP amende : reste ", g.money, " ", o.ordre)
	o = scene(50, 400); R["sans argent : papiers retenus"] = not P.d.papiers.is_empty() and g.money == 50 and o.ordre == ["pilote", "agent", "lecture", "agent", "garde"]; var du: int = G.pap.du_total(); print("PAP retenus ", P.d.papiers, " du ", du, " ", o.ordre)
	o = scene(50, 0); R["toujours sans argent : ils y restent"] = not P.d.papiers.is_empty() and G.pap.du_total() == du
	o = scene(5000, 0); R["paye au barrage : rendus"] = P.d.papiers.is_empty() and g.money == 5000 - du; print("PAP rendus, reste ", g.money, " ", o.ordre)
	P.d.papiers = {n = 700}; g.money = 3000; var h = g.hawma; h._nettoie(); h.M = {}; h.recit.tais(); h.recit.retire(); h.offre = ""; h.attente = 1e9; var q = null; for z in g.city.places: if z.get("genre", "") == "fo": q = z
	var z: Array = h.devant(q.pos); g.place_bike(z[0], z[1]); h.srv_t = 0.0; h._services(0.1); var srv: String = h.srv; h.sert(); var t := 0.0
	while not h.guichet.is_empty() and t < 60.0: h.tick(1.0 / 60.0); g.bike.pose_rider(1.0 / 60.0); t += 1.0 / 60.0
	R["guichet de la fourriere : rendus"] = srv == "fo" and P.d.papiers.is_empty() and g.money == 2300; print("PAP guichet ", srv, " en ", snappedf(t, 0.1), " s, reste ", g.money)
	var ok := true; for k in R: print("PAP   ", k, " = ", R[k]); ok = ok and R[k]
	print("PAP tout=", ok); quit()
