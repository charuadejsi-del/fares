class_name Atelier
extends Node3D
## Ateliers de reparation dans la ville, et depanneuse quand la moto est loin de tout.
const REMORQUE := 150; const PEINTURE := 200
var game: Node
var lieux: Array = []      # {pos : chaussee devant l'atelier, yaw}
var pompes: Array[Vector3] = []      # la station du quai et une pompe a cote de chaque atelier hors du centre
var ici := -1              # atelier devant lequel la moto est arretee
var page := 0
func setup(g: Node) -> void:
	game = g; var K: Carte = g.city.K; var P: Array = g.city.places; var dep: Vector3 = g.dep; var pris: Array = []
	pompes.clear(); if Centre.en_cours(): pompes.append(Centre.POMPE)
	# un atelier pres du depart, puis trois autres bien repartis ; ville ouverte : huit de plus dans les autres quartiers
	for k in (12 if Centre.en_cours() and not Centre.borne() else 4):
		var b = null; var bd := -1e9
		for q in P:
			if (k < 4) != Centre.interieur(Vector2(q.pos.x, q.pos.z)) and Centre.en_cours(): continue
			var A := K.nearest(Vector2(q.pos.x, q.pos.z), [0, 2, 4, 6, 7]); if A.is_empty() or A[4] > 25.0 or K.elen[A[0]] < 45.0: continue
			var d: float = q.pos.distance_to(dep); var s := -absf(d - 160.0) if k == 0 else 0.0
			if k > 0: s = minf(1e9, 2600.0 - d * 0.35) if k < 4 else 1e9; for z in pris: s = minf(s, z.distance_to(q.pos))
			if s > bd and not pris.has(q.pos): bd = s; b = q
		if b != null: pris.append(b.pos); _pose(K, b.pos, k >= 4)
## ecart au bord theorique ou le panneau et la pompe tiennent en entier sur le trottoir, devant la facade : mesure sur les ilots de la carte (tools/carte/bords.gd)
const E_LONG := {8: -15.0}      # recul le long de la rue : cet atelier tombait au milieu du carrefour
const E_PAN := [0.5, 0.5, 0.5, 0.6, 0.5, 1.0, 1.7, 1.0, 5.1, 1.4, 5.1, 0.7]; const E_POMPE := [2.8, 1.5, 2.1, 1.3, 5.6, 1.5, 5.7, 1.8]
func _bord(T: Array, i: int, defaut: float) -> float: return T[i] if Centre.en_cours() and not Centre.borne() and i < T.size() else defaut
func _pose(K: Carte, p: Vector3, pompe := false) -> void:
	var A := K.nearest(Vector2(p.x, p.z), [0, 2, 4, 6, 7]); var d: Vector2 = A[6].normalized(); var c: Vector2 = A[3]; var s := signf((Vector2(p.x, p.z) - c).dot(Vector2(-d.y, d.x))); if s == 0.0: s = 1.0
	var r := Vector2(-d.y, d.x) * s; var h: float = K.half(A[0]); var av: float = 9.0 + (s * float(E_LONG.get(lieux.size(), 0.0)) if Centre.en_cours() and not Centre.borne() else 0.0); var q := c + r * (h + _bord(E_PAN, lieux.size(), 1.1)) + d * av; var ch := c + r * maxf(1.2, h - 2.3) + d * av; var yh := K.height(ch.x, ch.y); var fw := d * s; lieux.append({pos = Vector3(ch.x, yh, ch.y), yaw = atan2(-fw.x, -fw.y)})
	var n := Node3D.new(); add_child(n); n.set_meta("pan", true); n.position = Vector3(q.x, K.height(q.x, q.y) + 0.12, q.y); n.rotation.y = atan2(-r.x, -r.y) + PI; var g := Geo.new(); var bleu := _m(Color(0.012, 0.075, 0.22), 0.4); var gris := _m(Color(0.30, 0.31, 0.32), 0.45)
	g.box(gris, Vector3(-0.8, 1.15, 0), Vector3(0.07, 2.3, 0.07)); g.box(gris, Vector3(0.8, 1.15, 0), Vector3(0.07, 2.3, 0.07)); g.box(bleu, Vector3(0, 1.95, 0), Vector3(1.9, 0.72, 0.06), Color.WHITE, 1.0, 0.0, true); g.box(_m(Color(0.75, 0.42, 0.02), 0.4), Vector3(0, 1.545, 0), Vector3(1.9, 0.09, 0.064)); g.node(n)
	for f in 2:
		for l in [["ورشة الدراجات", 1.99, 78], ["REPARATION MOTO", 1.72, 40]]:
			var t := Label3D.new(); t.text = l[0]; t.font = load("res://assets/Tajawal-Bold.ttf"); t.font_size = l[2]; t.pixel_size = 0.0032; t.outline_size = 0; t.position = Vector3(0, l[1], 0.034 if f == 0 else -0.034); t.rotation.y = 0.0 if f == 0 else PI; t.double_sided = false; t.shaded = false; t.modulate = Color(0.92, 0.92, 0.9); t.visibility_range_end = 70.0; n.add_child(t)
	for x in [-0.8, 0.8]: var w := n.transform * Vector3(x, 0, 0); game.city.circles.append(Vector3(w.x, w.z, 0.06))
	if pompe: _pompe(K, c, d, r, h)
## pompe de trottoir : deux distributeurs et un totem jaune et bleu, a quelques metres du panneau de l'atelier
func _pompe(K: Carte, c: Vector2, d: Vector2, r: Vector2, h: float) -> void:
	var q := c + r * (h + _bord(E_POMPE, pompes.size() - 1, 1.0)) - d * 5.0; var n := Node3D.new(); add_child(n); n.position = Vector3(q.x, K.height(q.x, q.y) + 0.12, q.y); n.rotation.y = atan2(-r.x, -r.y) + PI; pompes.append(n.position)
	var g := Geo.new(); var j := _m(Color(0.80, 0.52, 0.02), 0.4); var bl := _m(Color(0.02, 0.05, 0.22), 0.4); var gr := _m(Color(0.62, 0.62, 0.60), 0.6); var nr := _m(Color(0.02, 0.02, 0.022), 0.5); var pa: StandardMaterial3D = game.city._pic("pompe_a", 0.4); var pb: StandardMaterial3D = game.city._pic("pompe_b", 0.45)
	g.box(gr, Vector3(0, 0.03, 0), Vector3(3.0, 0.14, 0.95))
	for x in [-0.75, 0.75]:
		g.box(bl, Vector3(x, 0.80, 0), Vector3(0.62, 1.42, 0.46), Color.WHITE, 1.0, 0.0, true); g.box(j, Vector3(x, 1.60, 0), Vector3(0.66, 0.20, 0.50), Color.WHITE, 1.0, 0.0, true); for fz in [1.0, -1.0]: g.quad(pa, Vector3(x - 0.27 * fz, 1.02, 0.236 * fz), Vector3(x + 0.27 * fz, 1.02, 0.236 * fz), Vector3(x + 0.27 * fz, 1.47, 0.236 * fz), Vector3(x - 0.27 * fz, 1.47, 0.236 * fz)); g.quad(pb, Vector3(x - 0.27 * fz, 0.16, 0.236 * fz), Vector3(x + 0.27 * fz, 0.16, 0.236 * fz), Vector3(x + 0.27 * fz, 0.98, 0.236 * fz), Vector3(x - 0.27 * fz, 0.98, 0.236 * fz))
		if Gfx.PC: var di := Pompe.new(); n.add_child(di); di.position = Vector3(x, 0.10, 0); di.monte(0.31, 0.236, 0.86, 1.285, 0.475, 0.46); di.sol = n.position.y + 0.10; game.city.distrib.append(di); continue
		g.box(nr, Vector3(x + 0.34, 0.95, 0.06), Vector3(0.07, 0.24, 0.12)); g.tube(nr, Vector3(x + 0.36, 0.85, 0.06), Vector3(x + 0.38, 0.28, 0.14), 0.018, 0.018, 6)
	g.box(gr, Vector3(1.75, 1.45, 0), Vector3(0.09, 2.9, 0.09)); g.box(j, Vector3(1.75, 2.75, 0), Vector3(1.05, 0.62, 0.08), Color.WHITE, 1.0, 0.0, true); g.box(bl, Vector3(1.75, 2.38, 0), Vector3(1.05, 0.12, 0.084)); g.node(n)
	for f in 2:
		var t := Label3D.new(); t.text = "بنزين"; t.font = load("res://assets/Tajawal-Bold.ttf"); t.font_size = 96; t.pixel_size = 0.0040; t.outline_size = 0; t.position = Vector3(1.75, 2.78, 0.045 if f == 0 else -0.045); t.rotation.y = 0.0 if f == 0 else PI; t.double_sided = false; t.shaded = false; t.modulate = Color(0.02, 0.05, 0.22); t.visibility_range_end = 90.0; n.add_child(t)
	for x in [-0.75, 0.0, 0.75]: var w := n.transform * Vector3(x, 0, 0); game.city.circles.append(Vector3(w.x, w.z, 0.42))
## ---- PC : le plein avec un pompiste (plein.gd) ; en mode libre la moto a aussi un reservoir, qui ne tombe jamais tout a fait a sec ----
var pompiste: Pnj = null; var poste := Vector3.ZERO; var poste_y := 0.0; var poste_p: Pompe = null; var libre := {}
func _camp() -> bool: return game.hawma != null and game.hawma.actif
func cuve() -> float: return Partie.RESERVOIR[game.bike.modele]
func essence() -> float:
	var m: String = game.bike.modele; if _camp(): return float(game.hawma.P.d.essence.get(m, 1.0))
	if not libre.has(m): libre[m] = Partie.RESERVOIR[m] * 0.45
	return float(libre[m])
func niveau() -> float: return essence() / cuve()
func place_essence() -> float: return maxf(0.0, cuve() - essence())
func met_essence(l: float) -> void:
	var q := minf(cuve(), essence() + l); if _camp(): game.hawma.P.d.essence[game.bike.modele] = q
	else: libre[game.bike.modele] = q
	game.bike.sec = false
func bourse() -> int: return game.hawma.P.total() if _camp() else int(game.money)
func regle_essence(n: int) -> void:
	if _camp(): game.hawma.P.depense(n, "ليسانس", "Carburant"); game.hawma.sauve()
	else: game.money = maxi(0, int(game.money) - n)
	game.hud.pop("-%d دج" % n)
func a_portee() -> bool: return not pompes.is_empty() and pompe_pres(game.bike.position).distance_to(game.bike.position) < 9.0
## E devant une pompe : vrai si la touche est prise
func sert_pompe() -> bool:
	if game.vis is Plein: game.vis.arrete_toi(); return true
	if not Gfx.PC or game.vis != null or game.auto or game.hud.mode != "play" or absf(game.bike.v) > 1.2 or game.bike.fall > 0.0 or pompes.is_empty(): return false
	var d: float = pompe_pres(game.bike.position).distance_to(game.bike.position); if d > 9.0 or _camp() and game.hawma.recit.parle(): return false
	if place_essence() < 0.15: game.hud.say("الخزان عامر", Hud.GOLD, 1.6); return true
	if Plein.proche(game) == null: game.hud.say("قرّب شوية للبومبة باش يلحق التيّو", Hud.GOLD, 2.2); return true
	if bourse() < 20 and _camp(): game.hud.say("ما عندكش الدراهم الكافية", Color(1, 0.5, 0.4), 2.0); return true
	_poste(); game.vis = Plein.lance(game, pompiste) if game.bike.auto == null else PleinAuto.lance(game, pompiste); return game.vis != null
func _poste() -> void:      # le pompiste attend devant l'appareil le plus proche
	var m: Pompe = null; var bd := 70.0
	for p: Pompe in game.city.distrib: var d := p.global_position.distance_to(game.bike.position); if d < bd: bd = d; m = p
	if m == null:
		if pompiste != null and not game.vis is Plein and pompiste.position.distance_to(game.bike.position) > 95.0: pompiste.queue_free(); pompiste = null
		return
	if pompiste != null and (game.vis is Plein or poste.distance_to(m.global_position) < 14.0): return
	var z := m.global_basis.z.normalized(); var v := m.global_position + m.global_basis.x.normalized() * 1.15 + z * (m.bord + 0.30); v.y = game.city.ground_y(v + Vector3.UP * 0.5); poste = v; poste_y = atan2(-z.x, -z.z)
	if pompiste != null: pompiste.queue_free()
	pompiste = Pnj.new(); game.add_child(pompiste); pompiste.pose(game.city, "pompiste", v, poste_y)
func rentre() -> void:      # il retourne a sa place
	if pompiste == null or not is_instance_valid(pompiste): return
	pompiste.va(poste, 1.1)
var _pt := 0.0
func vit(dt: float) -> void:
	if not Gfx.PC: return
	_pt -= dt; if _pt <= 0.0: _pt = 0.5; _poste()
	if not _camp() and game.hud.mode == "play" and game.bike.fall <= 0.0: var m: String = game.bike.modele; libre[m] = maxf(Partie.RESERVOIR[m] * 0.06, essence() - absf(game.bike.shown) * dt * Partie.CONSO[m] / 100000.0 * Partie.ACCELERE * 0.9)
	if pompiste == null or not is_instance_valid(pompiste): return
	var d := pompiste.position.distance_to(game.bike.position)
	if not game.vis is Plein: pompiste.regard = game.bike.position if d < 9.0 else Vector3.INF; if pompiste.arrive and d >= 9.0: pompiste.cap = poste_y
	pompiste.tick(dt, d)
	if not _camp() and game.vis == null and game.hud.msg_t <= 0.0 and absf(game.bike.v) < 1.2 and place_essence() > cuve() * 0.06 and Plein.proche(game) != null: game.hud.say("اضغط E باش تعمّر", Hud.GOLD, 1.0)
func pompe_pres(p: Vector3) -> Vector3:
	var b := Vector3.INF; var bd := 1e18
	for q in pompes: var e := p.distance_squared_to(q); if e < bd: bd = e; b = q
	return b
func _m(c: Color, r: float) -> StandardMaterial3D: var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = r; m.vertex_color_use_as_albedo = true; return m
func tick() -> void:
	ici = -1; var b: Bike = game.bike; if absf(b.v) > 1.2 or b.fall > 0.0: return
	for i in lieux.size(): if absf(lieux[i].pos.y - b.position.y) < 3.0 and Vector2(lieux[i].pos.x - b.position.x, lieux[i].pos.z - b.position.z).length() < 8.0: ici = i
func entre() -> void:
	if game.vis != null: return      # il est a pied, en pleine discussion
	if ici < 0 or game.garde.arret > 0.0 or not game.garde.chase.is_empty(): if ici >= 0: game.hud.say("الشرطة هنا، ارجع لاحقا", Color(1, 0.5, 0.4)); return
	page = 0; game.bike.v = 0.0; game.hud.mode = "garage"; game.orb = 0.0; game.orp = 0.0; game.zoom = 1.0; game.show_a = 0.0
func sort() -> void: game.hud.mode = "play"; game._save()
## paye si possible ; sinon rien ne change
func _paye(p: int) -> bool:
	var camp: bool = game.hawma != null and game.hawma.actif
	if camp and str(game.hawma.P.d.assure.get(game.bike.modele, {}).get("t", "")) == "tous": p = ceili(p * 0.5); game.hud.say("الأسيرونس خلّصت النص", Hud.GOLD, 2.0)      # tous risques : la moitie est prise en charge
	if camp and game.hawma.P.depense(p, "الورشة", "Atelier"): return true      # poche, puis carte bancaire
	if not camp and game.money >= p: game.money -= p; return true
	game.hud.say("رصيدك لا يكفي", Color(1, 0.5, 0.4), 1.6); return false
func _lave() -> void: if game.bike.auto != null: game.bike.auto.lave()
func action(id: String) -> void:
	var D: Degats = game.bike.deg; var L := D.liste()
	if id.begins_with("rep_"):
		var i := page * 7 + int(id.substr(4)); if i < L.size() and _paye(D.prix(L[i])): D.repare(L[i])
	else:
		match id:
			"tout":
				if (not L.is_empty() or D.usee()) and _paye(D.total() + (60 if L.is_empty() else 0)): D.repare_tout(); _lave()
				elif L.is_empty() and not D.usee() and game.bike.auto != null and game.bike.auto.sale() > 0.2 and _paye(60): _lave()      # rien a reparer : un lavage
			"peindre": if _paye(PEINTURE): D.repeint(); _lave(); game.bike.repeindre(int(game.bike.teintes.get(game.bike.modele, 0)) + 1)
			"polir": if D.usee() and _paye(PEINTURE / 2): D.repeint()
			"secours": D.secours()
			"suite": page = (page + 1) % maxi(1, ceili(L.size() / 7.0)); return
			"sortir": sort(); return
	page = mini(page, maxi(0, ceili(D.liste().size() / 7.0) - 1)); game._save()
## depanneuse : toujours possible, meme sans argent ; la commande en cours perd du temps
func remorque() -> void:
	game.coupe_visite()
	if game.hud.mode != "play" or game.bike.fall > 0.0 or lieux.is_empty(): return
	if not game.garde.chase.is_empty() or game.garde.arret > 0.0: game.hud.say("لا يمكن الآن: الشرطة تطاردك", Color(1, 0.5, 0.4)); return
	var b = null; var bd := 1e9
	for l in lieux: var d: float = l.pos.distance_to(game.bike.position); if d < bd: bd = d; b = l
	var p := mini(game.money, REMORQUE); game.money -= p; if game.stage == 1: game.time_left -= 20.0
	game.place_bike(b.pos, b.yaw); game.hud.pop("-%d دج" % p); game.hud.say("وصلت إلى الورشة", Hud.GOLD, 3.0)
