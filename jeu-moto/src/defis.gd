class_name Defis
## Epreuves mesurees : slalom, equilibre, stationnement, freinage, pente, autonomie, tour chrono (pluie, nuit).
## o : {k, or_ : [or, argent, bronze], ...}. Plus petit est meilleur, sauf pour l'equilibre. Le resultat est une medaille de 0 a 3.
const NOM := {slalom = ["سلالوم بين الأقماع", "Slalom entre les cônes"], equilibre = ["التوازن بالشوية", "Équilibre à basse vitesse"], parking = ["ركن في المربع", "Stationnement précis"], frein = ["الفرانات في الخط", "Freinage sur la ligne"], pente = ["الوقوف في الطلعة", "Arrêt précis en pente"], eco = ["اقتصد ليسانس", "Autonomie"], tour = ["دورة بالوقت", "Tour chronométré"]}
const Z := 34.0      # ligne droite au sud de la cour
static func _a(x: float, z: float) -> Vector2: return Centre.COUR.get_center() + Vector2(x, z)
static func medaille(o: Dictionary, s: float) -> int:
	var T: Array = o.seuils; var plus: bool = o.k == "equilibre"
	for q in 3: if (s >= float(T[q]) if plus else s <= float(T[q])): return 3 - q
	return 0
static func debut(h: Node, o: Dictionary) -> void:
	var p := depart(h, o); h.st.dep = p[0]; h.st.cap = p[1]; h.st.ph = "va"; h._cible({name = NOM[o.k][0], fr = NOM[o.k][1], pos = Vector3(p[0].x, h.city.base_y(Vector3(p[0].x, 0, p[0].y)) if o.k != "pente" else h.K.height(p[0].x, p[0].y), p[0].y), quarter = ""})
	if h.decor != null: h.decor.queue_free()      # nouvel essai : la piste est refaite, avec les reperes dont l'epreuve a besoin
	h.decor = Node3D.new(); h.add_child(h.decor); _decor(h, o)
static func depart(h: Node, o: Dictionary) -> Array:
	match o.k:
		"tour": var T := Centre.trace(); return [T[0], (T[1] - T[0]).normalized()]
		"pente":
			var l: Dictionary = h.lieu(o.l); h.K.ouvertes = true; var A: Array = h.K.nearest(Vector2(l.pos.x, l.pos.z), [], l.pos.y); h.K.ouvertes = false; var d: Vector2 = A[6]; var c: Vector2 = A[3]; if h.K.height(c.x + d.x * 8.0, c.y + d.y * 8.0) < h.K.height(c.x - d.x * 8.0, c.y - d.y * 8.0): d = -d
			return [c - d * 14.0 + Vector2(-d.y, d.x) * minf(1.5, h.K.half(A[0]) * 0.45), d]
	return [_a(-46.0, Z), Vector2.RIGHT]
static func _cone(h: Node, p: Vector2) -> void: var g := Geo.new(); h.game.garde._cone(g, Vector3(p.x, h.city.base_y(Vector3(p.x, 5.0, p.y)) + 0.03, p.y)); g.node(h.decor, true, 200.0)
static func _ligne(h: Node, a: Vector2, b: Vector2, c: Color, w := 0.12) -> void:
	var d := (b - a).normalized(); var r := Vector2(-d.y, d.x) * w; var g := Geo.new(); var y := func(q: Vector2) -> Vector3: return Vector3(q.x, h.K.height(q.x, q.y) + 0.055, q.y)
	g.quad(h.city.M.paint, y.call(a + r), y.call(b + r), y.call(b - r), y.call(a - r), Rect2(0, 0, 1, 1), c); g.node(h.decor, false, 200.0)
static func _decor(h: Node, o: Dictionary) -> void:
	var j := Color(0.85, 0.60, 0.02); var A: Vector2 = h.st.dep; var d: Vector2 = h.st.cap; var r := Vector2(-d.y, d.x)
	match o.k:
		"slalom":
			h.st.portes = []
			for i in int(o.n): var p := A + d * (10.0 + i * float(o.pas)); h.st.portes.append(p); _cone(h, p)
			var L0 := 10.0 + int(o.n) * float(o.pas); var xx := 2.0      # la trajectoire est peinte au sol : bon cote de chaque cone
			while xx < L0 - 1.0:
				var c0 := A + d * xx + r * 1.7 * cos(PI * (xx - 10.0) / float(o.pas)); var c1 := A + d * (xx + 0.9) + r * 1.7 * cos(PI * (xx - 9.1) / float(o.pas)); _ligne(h, c0, c1, Color(0.92, 0.90, 0.80), 0.07); xx += 1.7
			_ligne(h, A + d * (10.0 + int(o.n) * float(o.pas)) - r * 4, A + d * (10.0 + int(o.n) * float(o.pas)) + r * 4, j)
		"equilibre": for s in [-1.0, 1.0]: _ligne(h, A + d * 4.0 + r * s * float(o.larg) * 0.5, A + d * (4.0 + float(o.long)) + r * s * float(o.larg) * 0.5, j)
		"parking":
			var c := A + Vector2(float(o.x), float(o.z)); var q := Vector2.RIGHT.rotated(float(o.ang)); var w := Vector2(-q.y, q.x); h.st.box = c; h.st.axe = q; var P := [c - q * 1.5 - w * 0.75, c + q * 1.5 - w * 0.75, c + q * 1.5 + w * 0.75, c - q * 1.5 + w * 0.75]
			for i in 4: _ligne(h, P[i], P[(i + 1) % 4], j)
			for i in 4: _cone(h, P[i] + (P[i] - c).normalized() * 0.5)
		"frein", "pente":
			var L := float(o.get("dist", 14.0)); h.st.fin = A + d * L; _ligne(h, h.st.fin - r * 1.6, h.st.fin + r * 1.6, Color(0.85, 0.05, 0.03), 0.16)
			if o.k == "frein": _ligne(h, A + d * (L - float(o.zone)) - r * 1.6, A + d * (L - float(o.zone)) + r * 1.6, j)
static func fin(h: Node) -> void: if h.st.has("ph"): h.st.erase("ph")
static func _resultat(h: Node, s: float) -> void:
	var o: Dictionary = h.S[1]; var m := medaille(o, s); var kx: float = Dosage.SEUIL[h.rang()]; if m == 0 and kx > 1.0 and (s >= float(o.seuils[2]) / kx if o.k == "equilibre" else s <= float(o.seuils[2]) * kx): m = 1      # campagne : le bronze est plus accessible au debut
	h.V().medaille = m; h.V().score = snappedf(s, 0.01); h.st.ph = "fini"
	if m < int(o.get("mini", 1)): h.rate("ما كفاش: %s. عاود جرّب" % valeur(o, s), "Pas suffisant : %s. Réessaie" % valeur(o, s)); return
	h.game.hud.say(["", "برونز", "فضة", "ذهب"][m] + "   " + valeur(o, s), [Color.WHITE, Color(0.85, 0.55, 0.3), Color(0.85, 0.87, 0.92), Hud.GOLD][m], 3.0); h._suite()
static func valeur(o: Dictionary, s: float) -> String:
	match o.k:
		"frein", "pente": return "%.2f m" % s
		"eco": return "%.3f L" % s
	return "%.1f s" % s
static func tick(h: Node, dt: float) -> void:
	var o: Dictionary = h.S[1]; var B: Bike = h.bike; var st: Dictionary = h.st; var p := Vector2(B.position.x, B.position.z); var A: Vector2 = st.dep; var d: Vector2 = st.cap; var r := Vector2(-d.y, d.x); var x := (p - A).dot(d); var z := (p - A).dot(r)
	if st.ph == "va":
		var direct: bool = h.V().get("direct", false) and p.distance_to(A) < 160.0      # nouvel essai : retour immediat a la ligne de depart
		if not direct and p.distance_to(A) < 16.0 and absf(B.v) >= 2.5 and h.game.hud.msg_t <= 0.0: h.game.hud.say("احبس هنا باش نبداو", Color.WHITE, 0.6)
		if B.fall <= 0.0 and (direct or p.distance_to(A) < 9.0 and absf(B.v) < 2.5):
			h.V().erase("direct")
			if o.has("moto") and B.modele != o.moto: h.game.hud.say("هذا التحدي بـ " + Bike.MOTOS[o.moto].nom, Color(1, 0.6, 0.4), 1.0); return
			h.recit.voile = 1.0; h.recit.voile_txt = ""; B.reset_to(Vector3(A.x, h.city.base_y(Vector3(A.x, B.position.y + 0.5, A.y)), A.y), atan2(-d.x, -d.y)); h.game.cam_yaw = B.yaw; h.game.life.clear_near(B.position, 8.0)
			h.game.target = null; h.game.beacon.visible = false; h.game.route = PackedVector3Array(); h.game.route_node.mesh = null; st.ph = "pret"; st.t = 0.0; st.i = 0; st.touches = 0; st.v = 0.0; st.pied = 0.0; st.lit = 0.0; h.game.hud.say("انطلق كي تكون واجد", Hud.GOLD, 2.0)
		return
	if st.ph == "fini": return
	if B.fall > 0.0: h.rate("طحت! عاود من الأول", "Chute ! On recommence"); return
	if st.ph == "pret":
		if absf(B.v) > 0.8: st.ph = "jeu"; st.t = 0.0; st.e0 = float(h.P.d.essence[B.modele]); st.d0 = float(h.P.d.km); st.k = 0
		return
	st.v = maxf(st.v, B.v)
	if not o.k in ["eco", "tour", "pente"]:      # jamais bloque : quitter la piste ou trainer relance l'epreuve
		var fin := 10.0 + int(o.get("n", 0)) * float(o.get("pas", 0.0)) if o.k == "slalom" else float(o.get("dist", 0.0)) if o.k == "frein" else 4.0 + float(o.get("long", 0.0)) if o.k == "equilibre" else 30.0
		if x < -12.0 or x > fin + 34.0 or absf(z) > 26.0: h.rate("خرجت من المسار", "Tu as quitté la piste"); return
		if st.t > maxf(60.0, float(o.seuils[2]) * (2.5 if o.k != "frein" else 0.0)): h.rate("طوّلت بزاف", "Trop long"); return
	match o.k:
		"slalom":
			var C: Array = st.portes
			for c in C: if p.distance_to(c) < 0.42 and st.get("der", null) != c: st.der = c; st.touches += 1; h.game.hud.say("+2 ثا", Color(1, 0.5, 0.4), 1.0)
			if int(st.i) < C.size():
				var xi: float = (C[st.i] - A).dot(d)
				if x > xi:
					var cote := 1.0 if int(st.i) % 2 == 0 else -1.0
					if o.get("doux", false) and z * cote < 0.0 and absf(z) <= 6.0: st.touches += 1; h.game.hud.say("+2 ثا، تبع الخط الأبيض", Color(1, 0.6, 0.4), 1.4)      # premiere lecon : une penalite, pas un echec
					elif z * cote < 0.0 or absf(z) > 6.0: h.rate("فتّ القمع من الجهة الغالطة", "Mauvais côté du cône"); return
					st.i += 1
			elif x > 10.0 + int(o.n) * float(o.pas): _resultat(h, st.t + 2.0 * st.touches)
		"equilibre":
			var dedans := x > 4.0 and x < 4.0 + float(o.long)
			if dedans:
				st.lit += dt; if absf(z) > float(o.larg) * 0.5 + 0.12: h.rate("خرجت من الخط", "Tu es sorti du couloir"); return
				st.pied = st.pied + dt if absf(B.v) < 0.45 else 0.0
				if st.pied > 0.7: h.rate("حطّيت رجلك في الأرض", "Pied posé à terre"); return
			elif x >= 4.0 + float(o.long): _resultat(h, st.lit)
		"parking":
			if h.arrete() and p.distance_to(st.box) < 2.2:
				st.pied += dt; if st.pied > 0.8:
					var e: Vector2 = p - st.box; var w := Vector2(-st.axe.y, st.axe.x); var f := Vector2(B.fwd().x, B.fwd().z); var an := acos(clampf(absf(f.dot(st.axe)), 0.0, 1.0))
					if absf(e.dot(st.axe)) > 0.85 or absf(e.dot(w)) > 0.45 or rad_to_deg(an) > 16.0: h.rate("ماشي مليح في المربع", "Mal placé dans la case"); return
					_resultat(h, st.t)
			else: st.pied = 0.0
		"frein":
			var facile: bool = h.rang() == 0
			if st.v * 3.6 < float(o.vmin) * (0.8 if facile else 1.0) and x > float(o.dist) - float(o.zone): h.rate("لازم توصل %d كم/س قبل الخط الأصفر" % int(o.vmin), "Il faut atteindre %d km/h avant la ligne jaune" % int(o.vmin)); return
			if B.in_brake > 0.0 and x < float(o.dist) - float(o.zone) - (6.0 if facile else 0.0): st.tot = true
			if st.get("tot", false): h.rate("فرانيت قبل الخط الأصفر", "Freinage avant la ligne jaune"); return
			if h.arrete() and x > 5.0: _resultat(h, absf((p - st.fin).dot(d) - B.FZ))
		"pente":
			if h.arrete() and x > 5.0:
				st.pied += dt; if st.pied > 1.0: _resultat(h, absf((p - st.fin).dot(d) - B.FZ))
			else: st.pied = 0.0
		"eco":
			var q: float = float(st.e0) - float(h.P.d.essence[B.modele]); if (float(h.P.d.km) - float(st.d0)) * 1000.0 >= float(o.dist): _resultat(h, q)
			elif st.t > float(o.temps): h.rate("بطيت بزاف", "Trop lent"); return
		"tour":
			var T := Centre.trace(); var n := T.size(); var k: int = st.k
			for j in range(1, 9): if p.distance_to(T[(k + j) % n]) < 7.0: st.k = k + j
			if int(st.k) >= n * int(o.get("tours", 1)): _resultat(h, st.t)
static func texte(h: Node) -> Dictionary:
	var o: Dictionary = h.S[1]; var st: Dictionary = h.st; var N: Array = NOM[o.k]; var ph: String = st.get("ph", "va")
	if ph == "va": return {ar = N[0] + ": روح لنقطة البداية", fr = N[1] + " : va au départ" + (" avec " + str(Bike.MOTOS[o.moto].nom) if o.has("moto") else "")}
	var T: Array = o.seuils; var q := {ar = N[0], fr = "Or %s · Argent %s · Bronze %s" % [valeur(o, T[0]), valeur(o, T[1]), valeur(o, T[2])]}
	match o.k:
		"slalom": q.ar = "القمع %d من %d" % [mini(int(st.get("i", 0)) + 1, int(o.n)), int(o.n)] + (" (على اليمين)" if int(st.get("i", 0)) % 2 == 0 else " (على اليسار)")
		"equilibre": q.ar = "امشي بالشوية بلا ما تحبس: %.1f ثا" % float(st.get("lit", 0.0))
		"frein": q.ar = "سرّع لـ %d كم/س وفراني بعد الخط الأصفر" % int(o.vmin)
		"pente": q.ar = "احبس العجلة القدامية فوق الخط الأحمر"
		"eco": q.barres = [["المسافة", (float(h.P.d.km) - float(st.get("d0", h.P.d.km))) * 1000.0 / float(o.dist), Dessin.VERT]]; q.ar = "امشي %d م بأقل ليسانس" % int(o.dist)
		"tour": q.ar = "دورة كاملة: %.1f ثا" % float(st.t)
	return q
