class_name Telephone
extends Dessin
## Telephone de la campagne : dix-sept applications qui lisent et changent vraiment la partie. Tab pour l'ouvrir ; souris, ou fleches et Entree.
const APPS := [["messages", "الرسائل", "Messages", Color(0.20, 0.70, 0.35)], ["contacts", "جهات الاتصال", "Contacts", Color(0.90, 0.55, 0.15)], ["appels", "المكالمات", "Appels", Color(0.15, 0.62, 0.42)], ["gps", "GPS", "GPS", Color(0.18, 0.48, 0.92)],
	["banque", "البنكة", "Banque", Color(0.08, 0.30, 0.52)], ["livraison", "توصيل", "Livraison", Color(0.94, 0.42, 0.10)], ["marche", "السوق", "Marketplace", Color(0.55, 0.32, 0.80)], ["camera", "الكاميرا", "Caméra", Color(0.30, 0.32, 0.36)],
	["galerie", "الصور", "Galerie", Color(0.86, 0.30, 0.48)], ["garage", "الكراج", "Garage", Color(0.36, 0.40, 0.46)], ["meteo", "الطقس", "Météo", Color(0.30, 0.66, 0.90)], ["reseau", "حومتنا", "Réseau social", Color(0.76, 0.20, 0.60)],
	["missions", "المهمات", "Missions", Color(0.95, 0.72, 0.18)], ["immo", "العقار", "Immobilier", Color(0.46, 0.60, 0.24)], ["docs", "الوثائق", "Documents", Color(0.50, 0.44, 0.36)], ["assur", "الأسيرونس", "Assurance", Color(0.12, 0.55, 0.62)], ["param", "الإعدادات", "Paramètres", Color(0.42, 0.44, 0.48)]]
const EQUIP := {pont = ["بونطة", "Pont élévateur", 7000], compresseur = ["كومبريسور", "Compresseur", 5000], outils = ["علبة مفاتيح", "Outillage", 3000], banc = ["بون ديساي", "Banc d’essai", 16000], vitrine = ["ڤيترينة", "Vitrine et enseigne", 9000]}
const L_ := 380.0; const H_ := 760.0; const FOND := Color(0.055, 0.065, 0.085); const CARTE := Color(0.115, 0.13, 0.165)
var h: Node; var P: Partie; var app := ""; var page := ""; var arg = null; var y0 := 0.0; var haut_c := 0.0; var sel := -1; var neufs := 0; var o_k := 0.0; var tf := Transform2D.IDENTITY; var souris := Vector2(-1, -1); var info := ""; var info_t := 0.0; var tex := {}; var onglet := "p"
func _ready() -> void: mouse_filter = MOUSE_FILTER_IGNORE; visible = false
func compte() -> void: neufs = 0; for m in P.d.msgs: if not bool(m.lu): neufs += 1
func bascule() -> void:
	if visible: ferme(); return
	if h.game.hud.mode != "play" or h.bike.fall > 0.0: return
	if absf(h.bike.v) > 14.0: h.game.hud.say("خفّف قبل ما تحل التيليفون", Color(1, 0.7, 0.4), 2.0); return      # pas au guidon a pleine vitesse
	P = h.P; app = ""; page = ""; y0 = 0.0; sel = -1; o_k = 0.0; visible = true; h.game.hud.mode = "tel"; compte()
func ouvre_sur(a: String) -> void:      # depuis un commerce : l'application correspondante
	bascule(); if visible: app = a; o_k = 0.6; if a == "marche": onglet = "a"
func ferme() -> void: visible = false; if h.game.hud.mode == "tel": h.game.hud.mode = "play"
func dis(t: String) -> void: info = t; info_t = 2.6
func _process(dt: float) -> void:
	if not visible: return
	if h.game.hud.mode != "tel": visible = false; return
	size = get_viewport_rect().size; o_k = minf(1.0, o_k + dt * 5.0); info_t -= dt; queue_redraw()
func _input(e: InputEvent) -> void:
	if not visible: return
	if e is InputEventMouseMotion: souris = tf.affine_inverse() * e.position; sel = -1
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: y0 = maxf(0.0, y0 - 56.0)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: y0 = minf(maxf(0.0, haut_c - 560.0), y0 + 56.0)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			var p: Vector2 = tf.affine_inverse() * e.position
			if not Rect2(-10, -10, L_ + 20, H_ + 20).has_point(p): ferme()
			else: fais(touche(p))
		get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.pressed:
		match e.physical_keycode:
			KEY_ESCAPE, KEY_BACKSPACE: retour()
			KEY_TAB: if not e.echo: ferme()
			KEY_DOWN, KEY_RIGHT, KEY_UP, KEY_LEFT: _deplace(e.physical_keycode)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E: if sel >= 0 and sel < zones.size() and not e.echo: fais(zones[sel][1])
			_: return
		get_viewport().set_input_as_handled()
func _deplace(k: int) -> void:
	if zones.is_empty(): return
	var pas := 1 if k in [KEY_DOWN, KEY_RIGHT] else -1; if app == "" and k in [KEY_DOWN, KEY_UP]: pas *= 4
	if app == "" and k in [KEY_LEFT, KEY_RIGHT]: pas = -pas      # la grille se lit de droite a gauche
	sel = clampi(sel + pas, 0, zones.size() - 1); var r: Rect2 = zones[sel][0]
	if app != "" and r.position.y < 100.0: y0 = maxf(0.0, y0 - 70.0)
	elif app != "" and r.end.y > H_ - 40.0: y0 = minf(maxf(0.0, haut_c - 560.0), y0 + 70.0)
func retour() -> void:
	y0 = 0.0; sel = -1
	if page != "": page = ""; arg = null
	elif app != "": app = ""
	else: ferme()

## ---------------------------------------------------------------- dessin
func zone(r: Rect2, id: String) -> bool: zones.append([r, id]); return r.has_point(souris) or zones.size() - 1 == sel
func _draw() -> void:
	if not visible or P == null: return
	zones.clear(); var k := minf(size.y * 0.94 / H_, 1.15); var o := Vector2(size.x - (L_ + 60.0) * k, size.y * 0.5 - H_ * k * 0.5 + (1.0 - smoothstep(0.0, 1.0, o_k)) * size.y * 0.8); tf = Transform2D(0.0, Vector2(k, k), 0.0, o); draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.35 * o_k)); draw_set_transform_matrix(tf)
	pan(Rect2(-12, -12, L_ + 24, H_ + 24), Color(0.01, 0.01, 0.014), 44); pan(Rect2(0, 0, L_, H_), FOND, 34)
	if app == "": _accueil()
	else: _app()
	# barre d'etat, toujours au-dessus du contenu
	pan(Rect2(0, 0, L_, 34), Color(FOND, 0.96) if app != "" else Color(0, 0, 0, 0), 30); texte(Vector2(26, 18), h.vie.montre(), 15, Color.WHITE, 0); texte(Vector2(L_ - 24, 18), "4G   %d%%" % clampi(96 - int(float(P.d.temps) / 14.0), 12, 96), 14, Color(1, 1, 1, 0.85), 2); pan(Rect2(L_ / 2 - 34, 10, 68, 15), Color(0, 0, 0), 8)
	pan(Rect2(L_ / 2 - 55, H_ - 14, 110, 5), Color(1, 1, 1, 0.7), 3)
	if info_t > 0.0: var a := clampf(info_t * 3.0, 0.0, 1.0); var hh := haut(info, 17, L_ - 70.0) + 20.0; pan(Rect2(20, H_ - 48 - hh, L_ - 40, hh), Color(0.16, 0.19, 0.25, a), 14); para(Rect2(35, H_ - 38 - hh, L_ - 70, 0), info, 17, Color(1, 1, 1, a))
	draw_set_transform_matrix(Transform2D.IDENTITY)
func _accueil() -> void:
	texte(Vector2(L_ / 2, 82), h.vie.montre(), 54, Color.WHITE); texte(Vector2(L_ / 2, 122), "اليوم %d   ·   %s" % [int(P.d.jour), h.vie.moment()], 16, Color(1, 1, 1, 0.75))
	for i in APPS.size():
		var c := Vector2(L_ - 54.0 - (i % 4) * 90.0, 186.0 + (i / 4) * 106.0); var r := Rect2(c - Vector2(31, 31), Vector2(62, 62)); var so := zone(r.grow_individual(8, 6, 8, 26), "app:" + APPS[i][0]); pan(r.grow(3.0 if so else 0.0), APPS[i][3].lightened(0.15) if so else APPS[i][3], 17); _icone(APPS[i][0], c); texte(c + Vector2(0, 44), APPS[i][1], 13, Color.WHITE)
		var n: int = neufs if APPS[i][0] == "messages" else P.d.amendes.size() if APPS[i][0] == "docs" else 0; if n > 0: draw_circle(c + Vector2(27, -27), 10.0, Color(0.92, 0.18, 0.14)); texte(c + Vector2(27, -27), str(n), 13, Color.WHITE)
	texte(Vector2(L_ / 2, H_ - 34), "Tab / Esc : fermer", 12, Color(1, 1, 1, 0.45))
func _icone(a: String, c: Vector2) -> void:
	var w := Color.WHITE; var l := func(L: Array, e := 3.0): draw_polyline(PackedVector2Array(L.map(func(q): return c + q)), w, e, true)
	match a:
		"messages": pan(Rect2(c + Vector2(-16, -13), Vector2(32, 22)), w, 7); draw_colored_polygon(PackedVector2Array([c + Vector2(-8, 7), c + Vector2(2, 7), c + Vector2(-9, 16)]), w)
		"contacts": draw_circle(c + Vector2(0, -7), 8.0, w); pan(Rect2(c + Vector2(-14, 4), Vector2(28, 13)), w, 7)
		"appels": draw_arc(c + Vector2(10, -10), 24.0, PI * 0.55, PI * 0.95, 14, w, 8.0, true)
		"gps": draw_circle(c + Vector2(0, -5), 11.0, w); draw_colored_polygon(PackedVector2Array([c + Vector2(-9, 1), c + Vector2(9, 1), c + Vector2(0, 17)]), w); draw_circle(c + Vector2(0, -5), 4.5, Color(0.18, 0.48, 0.92))
		"banque": l.call([Vector2(-16, -6), Vector2(0, -16), Vector2(16, -6), Vector2(-16, -6)]); for x in [-11, 0, 11]: draw_rect(Rect2(c + Vector2(x - 2, -4), Vector2(4, 13)), w)
		"livraison": draw_rect(Rect2(c + Vector2(-14, -12), Vector2(28, 24)), w, false, 3.0); l.call([Vector2(-14, -3), Vector2(14, -3)]); l.call([Vector2(0, -12), Vector2(0, -3)])
		"marche": l.call([Vector2(-16, -12), Vector2(-11, -12), Vector2(-6, 7), Vector2(11, 7), Vector2(15, -6), Vector2(-9, -6)]); draw_circle(c + Vector2(-4, 13), 3.0, w); draw_circle(c + Vector2(9, 13), 3.0, w)
		"camera": pan(Rect2(c + Vector2(-17, -10), Vector2(34, 23)), w, 6); draw_circle(c + Vector2(0, 1), 8.0, Color(0.30, 0.32, 0.36)); draw_circle(c + Vector2(0, 1), 4.5, w)
		"galerie": draw_rect(Rect2(c + Vector2(-15, -13), Vector2(30, 26)), w, false, 3.0); draw_colored_polygon(PackedVector2Array([c + Vector2(-12, 10), c + Vector2(-3, -3), c + Vector2(4, 5), c + Vector2(8, 1), c + Vector2(12, 10)]), w); draw_circle(c + Vector2(7, -6), 3.0, w)
		"garage": l.call([Vector2(-17, -4), Vector2(0, -16), Vector2(17, -4)]); for y in 3: draw_rect(Rect2(c + Vector2(-12, -2 + y * 6), Vector2(24, 4)), w)
		"meteo": draw_circle(c + Vector2(-6, -6), 8.0, Color(1.0, 0.85, 0.3)); draw_circle(c + Vector2(-5, 5), 8.0, w); draw_circle(c + Vector2(6, 3), 10.0, w); draw_rect(Rect2(c + Vector2(-6, 5), Vector2(13, 8)), w)
		"reseau": draw_circle(c + Vector2(-9, 0), 5.5, w); draw_circle(c + Vector2(9, -9), 5.5, w); draw_circle(c + Vector2(9, 9), 5.5, w); l.call([Vector2(9, -9), Vector2(-9, 0), Vector2(9, 9)], 2.5)
		"missions": l.call([Vector2(-9, 16), Vector2(-9, -15)]); draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -15), c + Vector2(14, -9), c + Vector2(-8, 1)]), w)
		"immo": draw_colored_polygon(PackedVector2Array([c + Vector2(-17, -2), c + Vector2(0, -16), c + Vector2(17, -2)]), w); draw_rect(Rect2(c + Vector2(-12, -2), Vector2(24, 16)), w); draw_rect(Rect2(c + Vector2(-3, 4), Vector2(7, 10)), Color(0.46, 0.60, 0.24))
		"docs": pan(Rect2(c + Vector2(-12, -16), Vector2(24, 32)), w, 3); for y in 4: draw_rect(Rect2(c + Vector2(-8, -10 + y * 6), Vector2(16, 2)), Color(0.50, 0.44, 0.36))
		"assur": draw_colored_polygon(PackedVector2Array([c + Vector2(0, -17), c + Vector2(14, -11), c + Vector2(12, 6), c + Vector2(0, 17), c + Vector2(-12, 6), c + Vector2(-14, -11)]), w); draw_polyline(PackedVector2Array([c + Vector2(-6, 0), c + Vector2(-1, 5), c + Vector2(7, -5)]), Color(0.12, 0.55, 0.62), 3.5, true)
		"param": draw_arc(c, 9.0, 0, TAU, 24, w, 5.0, true); for i in 8: var d := Vector2.from_angle(i * TAU / 8.0); draw_line(c + d * 10.0, c + d * 16.0, w, 5.0, true)
var y := 0.0
func _app() -> void:
	y = 104.0 - y0; call("_" + app); haut_c = y + y0 - 60.0
	var A: Array = APPS.filter(func(q): return q[0] == app)[0]; draw_rect(Rect2(0, 30, L_, 62), FOND); pan(Rect2(0, 34, L_, 58), Color(A[3], 0.30), 0); texte(Vector2(L_ - 22, 56), titre_page() if page != "" else A[1], 24, Color.WHITE, 2); texte(Vector2(L_ - 22, 79), A[2], 13, Color(1, 1, 1, 0.6), 2)
	var so := zone(Rect2(8, 40, 60, 46), "retour"); draw_polyline(PackedVector2Array([Vector2(40, 52), Vector2(28, 63), Vector2(40, 74)]), OR if so else Color.WHITE, 3.0, true)
func titre_page() -> String: return str(arg) if arg is String and app != "contacts" else Pnj.nom(str(arg)) if app == "contacts" else page
func vu(hh: float) -> bool: return y + hh > 92.0 and y < H_
## une ligne : titre, sous-titre, texte a gauche ; cliquable si id non vide
func rang(t: String, s := "", g := "", id := "", c := CARTE, cg := OR) -> void:
	var hh := 46.0 + (18.0 if s != "" else 0.0); if s != "" and larg(s, 14) > L_ - 60.0: hh += haut(s, 14, L_ - 60.0) - 17.0
	if vu(hh): var r := Rect2(12, y, L_ - 24, hh); var so := zone(r, id) if id != "" and y > 80.0 else false; pan(r, c.lightened(0.10) if so else c, 13); texte(Vector2(L_ - 26, y + 23), coupe(t, 19, L_ - 60.0 - larg(g, 17)), 19, Color.WHITE, 2); if g != "": texte(Vector2(26, y + 23), g, 17, cg, 0)
	if s != "" and vu(hh): para(Rect2(30, y + 38, L_ - 60, 0), s, 14, Color(1, 1, 1, 0.66), 2)
	y += hh + 7.0
func bouton(t: String, id: String, c := OR) -> void:
	if vu(46.0): var r := Rect2(12, y, L_ - 24, 44); var so := zone(r, id) if y > 80.0 else false; pan(r, c.lightened(0.15) if so else c, 14); texte(r.get_center(), t, 19, ENCRE)
	y += 52.0
func duo(L: Array) -> void:
	     # plusieurs petits boutons sur une ligne
	var w := (L_ - 24.0 - 6.0 * (L.size() - 1)) / L.size(); var x := L_ - 12.0 - w
	for q in L:
		var r := Rect2(x, y, w, 38); x -= w + 6.0
		if not vu(40.0): continue
		var act: bool = q.size() > 2 and q[2]; var so := zone(r, q[1]) if y > 80.0 else false; pan(r, OR if act else CARTE.lightened(0.22 if so else 0.10), 12); texte(r.get_center(), coupe(q[0], 15, w - 8.0), 15, ENCRE if act else Color.WHITE)
	y += 45.0
func sec(t: String) -> void:
	if vu(26.0): texte(Vector2(L_ - 18, y + 12), t, 15, Color(1, 1, 1, 0.55), 2)
	y += 26.0
func txt(t: String, sz := 16, c := Color(1, 1, 1, 0.8)) -> void:
	var hh := haut(t, sz, L_ - 40.0); if vu(hh): para(Rect2(20, y, L_ - 40, 0), t, sz, c, 2)
	y += hh + 8.0

## ---------------------------------------------------------------- applications
func _messages() -> void:
	if page == "m": var m: Dictionary = P.d.msgs[int(arg)]; sec("اليوم %d" % int(m.j)); txt(m.a, 21, Color.WHITE); txt(m.f, 16); if Pnj.GENS.has(m.q): bouton("عيّط لـ " + Pnj.nom(m.q), "appel:" + m.q, VERT)
	if page == "m": return
	if P.d.msgs.is_empty(): txt("ما كاين حتى رسالة دروك")
	for i in P.d.msgs.size(): var m: Dictionary = P.d.msgs[i]; rang(Pnj.nom(m.q), m.a.left(60) + ("…" if m.a.length() > 60 else ""), "" if m.lu else "جديد", "msg:%d" % i, CARTE if m.lu else CARTE.lightened(0.08), VERT)
func _contacts() -> void:
	if page == "c":
		var q := str(arg); var G: Array = Pnj.GENS[q]; var r := P.rel(q); txt(G[3] + "  ·  " + G[4], 16); sec("العلاقة  %d" % r); jauge(Rect2(20, y, L_ - 40, 10), (r + 10.0) / 30.0, VERT if r >= 3 else OR if r >= 0 else ROUGE); y += 24.0
		txt(Gens.avis(P, q), 17, Color.WHITE); txt(Gens.avis_fr(P, q), 14); rang("وين تلقاه دروك", Gens.ou_fr(P, q), Gens.ou(P, q).name, ""); bouton("عيّطلو", "appel:" + q, VERT); bouton("روح ليه (GPS)", "gpsq:" + q); return
	for q in Gens.LISTE: var r := P.rel(q); rang(Pnj.nom(q), Pnj.GENS[q][3] + "  ·  " + Pnj.GENS[q][4], "+%d" % r if r > 0 else str(r) if r < 0 else "", "contact:" + q, CARTE, VERT if r > 0 else ROUGE)
func _appels() -> void:
	sec("خدمات"); rang("القاطرة تاع مراد", "Dépannage jusqu’à l’atelier (%d DZD)" % Atelier.REMORQUE, "", "remorque"); rang("جاري يجيبلي ليسانس", "Un litre et demi, 90 DZD — gratuit si tu n’as rien", "", "litre")
	sec("عيّط لواحد"); for q in Gens.LISTE: rang(Pnj.nom(q), Pnj.GENS[q][3], "اتصل", "appel:" + q, CARTE, VERT)
func _gps() -> void:
	if h.game.gps != null: rang("راك رايح لـ: " + h.game.gps.name, "Itinéraire en cours", "حبّس", "gps:-1", CARTE, ROUGE)
	duo([["كل", "ong:p", onglet == "p"], ["خدمات", "ong:s", onglet == "s"], ["حوانت", "ong:c", onglet == "c"]])
	var L: Array = h.city.places; for i in L.size():
		var q: Dictionary = L[i]; var g: String = q.get("genre", ""); if onglet == "s" and not g in ["lv", "as", "bq", "ag", "cl", "fo", "ph"] or onglet == "c" and (q.main or g == "im"): continue
		rang(q.name, "%s  ·  %d m" % [q.get("fr", "") if q.get("fr", "") != "" else q.quarter, int(h.loin(q.pos))], "", "gps:%d" % i)
	if onglet != "c": rang("محطة البنزين", "Station-service du quai", "", "gps:st"); rang("أقرب ورشة", "Atelier le plus proche", "", "gps:at"); rang("ساحة الموتو", "Cour fermée : courses et défis", "", "gps:co")
func _banque() -> void:
	rang("الرصيد في البنكة", "Compte bancaire", da(int(P.d.banque)), ""); rang("في الجيب", "Espèces", da(P.cash()), ""); if int(P.d.pret) > 0: rang("القرض الباقي", "Prêt restant, prélevé chaque jour", da(int(P.d.pret)), "", CARTE, ROUGE)
	sec("حط في البنكة  ·  Déposer"); duo([["1 000", "dep:1000"], ["5 000", "dep:5000"], ["كلش", "dep:0"]]); sec("خرّج  ·  Retirer"); duo([["1 000", "ret:1000"], ["5 000", "ret:5000"], ["كلش", "ret:0"]])
	if int(P.d.pret) > 0: duo([["رجّع 5 000", "remb:5000"], ["رجّع كلش", "remb:0"]])
	else: rang("قرض صغير: %s" % da(plafond()), "Remboursé un peu chaque jour ; plafond selon ton niveau et ta réputation", "خذ", "pret")
	sec("آخر الحركات  ·  Relevé"); for q in P.d.releve: rang(q[2], q[3] + "  ·  يوم %d" % int(q[0]), da(int(q[1])), "", CARTE, VERT if int(q[1]) > 0 else ROUGE)
func plafond() -> int: return int((8000 + P.niveau() * 2600 + int(P.d.sante) * 120) / 1000.0) * 1000
func _livraison() -> void:
	if not h.libre.is_empty(): rang("عندك طلبية في الطريق", h.libre.n + " ← " + h.libre.b.name, "حبّس", "libre:stop", CARTE, ROUGE)
	elif not h.M.is_empty(): txt("كمّل المهمة تاعك قبل ما تاخذ طلبية أخرى"); return
	rang("الخدمة المتواصلة", "Les courses s’enchaînent toutes seules (touche J)", "حبّس" if h.service else "ابدا", "service", CARTE, ROUGE if h.service else VERT)
	rang("وصّلت %d طلبية" % int(P.d.livr), "Livraisons libres terminées", "", ""); var L: Array = h.vie.offres()
	for i in L.size(): var o: Dictionary = L[i]; rang("%s: %s ← %s" % [o.n, o.a.name, o.b.name], "%s · %d m%s%s" % [o.f, o.d, " · chaud" if o.chaud else "", " · fragile" if o.fragile else ""], da(o.prix), "cmd:%d" % i)
func _marche() -> void:
	if page == "v" and int(arg) >= P.d.annonces.size(): page = ""
	if page == "v":
		var a: Dictionary = P.d.annonces[int(arg)]; var n: String = Bike.MOTOS[a.m].nom; txt(n, 24, Color.WHITE); txt("%s · %d km · état annoncé : bon" % [Pnj.nom_fr(a.q), int(a.km)]); if a.vu: rang("الحالة الحقيقية", "Défaut trouvé : " + str(Degats.C[a.defaut][3]), "%d%%" % int(a.e * 100), "", CARTE, VERT if a.e > 0.7 else OR if a.e > 0.5 else ROUGE)
		rang("السعر", "Prix demandé", da(int(a.px)), ""); if not a.vu: bouton("افحص الموتو (200 دج)", "insp:%s" % arg, BLEU)
		if int(a.neg) < 3: bouton("ناقش السعر", "neg:%s" % arg, Color(0.85, 0.85, 0.88))
		bouton("اشريها", "ach:%s" % arg); return
	duo([["شرا موتو", "ong:p", onglet != "v" and onglet != "a"], ["بيع موتو", "ong:v", onglet == "v"], ["كاسكات", "ong:a", onglet == "a"]])
	if onglet == "v":
		for m in P.d.motos: rang(Bike.MOTOS[m].nom, "Reprise immédiate par Sofiane", da(int(h.vie.cote(m) * 0.86)), "vend:" + m if P.d.motos.size() > 1 else "")
		if P.d.motos.size() == 1: txt("ما تقدرش تبيع الموتو الوحيدة تاعك")
	elif onglet == "a":
		for c in Vie.CASQUES: var q: Array = Vie.CASQUES[c]; rang(q[0], q[1], "لابسو" if P.d.casque == c else "البس" if P.d.casques.has(c) else da(q[2]), "casque:" + c, CARTE, VERT if P.d.casques.has(c) else OR)
		for c in Rider.SHOES: rang(Rider.SHOES[c], "Chaussures", "لابسها" if h.bike.chaussure == c else "البس", "chau:" + c, CARTE, VERT)
	else: var L: Array = h.vie.annonces(); for i in L.size(): var a: Dictionary = L[i]; rang(Bike.MOTOS[a.m].nom, "%s · %d km" % [Pnj.nom_fr(a.q), int(a.km)], da(int(a.px)), "ann:%d" % i)
func _camera() -> void: txt("صوّر الحومة: دوّر بالفأرة، Enter باش تصوّر، Esc باش تخرج"); txt("Prends une photo : la souris tourne, Entrée déclenche, Échap quitte."); bouton("حل الكاميرا", "photo")
func _galerie() -> void:
	if P.d.photos.is_empty(): txt("ما كاين حتى صورة. صوّر بالكاميرا")
	for i in P.d.photos.size():
		var q: Dictionary = P.d.photos[i]; var t := _tex(q.f); if vu(236.0): if t != null: draw_texture_rect(t, Rect2(12, y, L_ - 24, 200), false)
		if vu(236.0): if t == null: pan(Rect2(12, y, L_ - 24, 200), CARTE); texte(Vector2(L_ / 2, y + 100), "الصورة ما لقيناهاش", 16, Color(1, 1, 1, 0.5))
		if vu(236.0): texte(Vector2(L_ - 20, y + 216), q.t, 15, Color.WHITE, 2); texte(Vector2(20, y + 216), "نشر" if not q.get("pub", false) else "منشورة", 15, OR, 0); if not q.get("pub", false): zone(Rect2(12, y + 202, 90, 28), "pub:%d" % i)
		y += 240.0
func _tex(f: String) -> Texture2D:
	if not tex.has(f): var im := Image.load_from_file(f) if FileAccess.file_exists(f) else null; tex[f] = ImageTexture.create_from_image(im) if im != null else null
	return tex[f]
func _garage() -> void:
	for m in P.d.motos:
		var ici: bool = m == h.bike.modele; var f: float = float(P.d.essence.get(m, 0.0)) / Partie.RESERVOIR[m]; rang(Bike.MOTOS[m].nom, "Essence %d%% · usure %d%% · propreté %d%% · %s" % [int(f * 100), int(float(P.d.usure.get(m, 0.0)) * 100), int(100 - float(P.d.sale.get(m, 0.0)) * 100), "assurée" if h.vie.assuree(m) else "non assurée"], "راكبها" if ici else "فوريار" if P.d.fourriere.has(m) else "اركب", "" if ici else "monte:" + m, CARTE, VERT if ici else ROUGE if P.d.fourriere.has(m) else OR)
	sec("الموتو تاعك دروك"); var D: Degats = h.bike.deg; var L := D.liste(); if L.is_empty(): txt("كلش مليح، ما كاين والو مكسور")
	for z in L: rang(Degats.C[z][3], "Réparable à l’atelier", "%d%%" % int(D.g(z) * 100), "", CARTE, ROUGE if D.g(z) > 0.6 else OR)
	bouton("روح للورشة (GPS)", "gps:at"); bouton("روح للمغسلة (GPS)", "gps:lv", BLEU)
	if P.d.local != "":
		for e in EQUIP: rang(EQUIP[e][0], EQUIP[e][1], "كاين" if P.d.equip.has(e) else da(EQUIP[e][2]), "" if P.d.equip.has(e) else "equip:" + e, CARTE, VERT if P.d.equip.has(e) else OR)
		rang("زيد ميكانيسيان", "Embaucher : 2 clients de plus par jour, 1 100 DZD de salaire", str(P.d.perso.size()), "embauche:0" if P.d.perso.size() < 4 else "")
	if P.d.local != "": var S: Array = P.d.stats.get("garage", [0, 0, 0]); sec("كراجك"); rang("سمعة الكراج", "Réputation : clients satisfaits", "%d%%" % int(P.d.sante), ""); rang("آخر يوم: %d كليان" % int(S[2]), "Recettes %s · charges %s" % [da(int(S[0])), da(int(S[1]))], da(int(S[0]) - int(S[1])), "", CARTE, VERT if int(S[0]) >= int(S[1]) else ROUGE)
func _meteo() -> void:
	var N := [["صافي", "Ciel dégagé"], ["شوية مطر", "Pluie faible"], ["مطر قوي", "Forte pluie"], ["متقلب", "Variable"]]; var q: int = h.game.meteo.niveau; txt("وسط العاصمة", 16); txt(N[q][0], 40, Color.WHITE); txt(N[q][1], 17); rang("الطريق", "État de la chaussée", "جافة" if h.game.meteo.H < 0.08 else "مبلولة %d%%" % int(h.game.meteo.H * 100), "", CARTE, BLEU); rang("الالتصاق", "Adhérence des pneus", "%d%%" % int(h.bike.adherence() / 1.3 * 100), "", CARTE, VERT)
	sec("من بعد  ·  Prévisions"); for i in range(1, mini(4, P.d.prev.size())): var m := (int(P.d.heure) + i) % 3; var n := int(P.d.prev[i]); rang(["الصباح", "المغرب", "الليل"][m], N[n][1], N[n][0], "", CARTE, BLEU if n > 0 else OR)
func _reseau() -> void:
	rang("المتابعين", "Abonnés de ton compte", str(int(P.d.suivis)), "", CARTE, BLEU); txt("باش يزيدو المتابعين: كمّل مهمات وانشر صور من الأستوديو"); if P.d.posts.is_empty(): txt("ما كاين والو جديد")
	for p in P.d.posts: rang(Pnj.nom(p.q), p.a + "\n" + p.f, "%d ♥" % int(p.n), "", CARTE, ROUGE)
func _missions() -> void:
	duo([["القصة", "ong:p", onglet == "p"], ["ثانوية", "ong:s", onglet == "s"], ["ضحك", "ong:r", onglet == "r"], ["تحديات", "ong:d", onglet == "d"]])
	if not h.M.is_empty(): rang("دروك: " + h.M.t, h.M.f, "حبّس", "aban", CARTE.lightened(0.06), ROUGE)
	var L := Contenu.liste(onglet if onglet in ["p", "s", "r", "d"] else "p")
	if onglet == "p" or not onglet in ["s", "r", "d"]:
		var A: Dictionary = P.d.axe; sec("النهاية تتبع قراراتك"); rang("عماد الحومة %d  ·  رجل أعمال %d  ·  بطل %d" % [int(A.quart), int(A.ent), int(A.cond)], "La note la plus haute décide de la fin. À égalité : ton dernier grand choix, puis quartier, entreprise, conduite.", "", "")
	var ch := -1
	for i in L.size():
		var m := Contenu.mission(L[i]); var f: bool = P.d.fait.has(L[i]) or P.d.defis.has(L[i]); var ok := Contenu.ouverte(P, L[i])
		if L[i][0] == "p" and i / 8 != ch: ch = i / 8; sec("%d. %s  ·  %s" % [ch + 1, Contenu.CHAP[ch][0], Contenu.CHAP[ch][1]])
		if not ok and not f and L[i][0] == "p" and i > P.d.fait.size() + 1 and ch > 0: rang("؟؟؟", "", "مغلقة", "", CARTE, Color(1, 1, 1, 0.35)); continue
		var md := int(P.d.defis.get(L[i], {}).get("m", 0)); var s: String = m.f + ("  ·  " + ["", "Bronze", "Argent", "Or"][md] + " : " + str(P.d.defis[L[i]].s) if md > 0 else ""); rang(m.t, s, ["", "برونز", "فضة", "ذهب"][md] if md > 0 else "تمّت" if f else "ابدا" if ok else "مغلقة", ("mis:" + L[i]) if ok and (not f or L[i][0] != "p") else "", CARTE, VERT if f else OR if ok else Color(1, 1, 1, 0.35))
func _immo() -> void:
	var q: Array = Vie.LOGIS[P.d.logement]; rang("داري: " + q[0], q[1], "", ""); var d: float = h.loin(h.lieu(q[4]).pos); if d < 30.0: bouton("ارقد حتى الصباح", "dort", BLEU)
	else: rang("ارقد", "Rentre chez toi pour dormir (%d m)" % int(d), "GPS", "gpsn:" + q[4])
	sec("للكراء والبيع"); for k in Vie.LOGIS: if k != P.d.logement: var z: Array = Vie.LOGIS[k]; rang(z[0], z[1] + (" · loyer %s par jour" % da(z[2]) if z[2] > 0 else ""), da(z[3]) if z[3] > 0 else "ارجع", "logis:" + k)
	sec("محلات تجارية"); if P.d.local != "": rang("محلّك: " + P.d.local, "Ton local commercial", "GPS", "gpsn:" + P.d.local)
	else: txt("المحلات يتحلّو مع الفصل الخامس من القصة"); txt("Les locaux s’ouvrent au chapitre 5 de la campagne.", 14)
func _docs() -> void:
	var pr: Dictionary = P.d.papiers; if not pr.is_empty(): rang("الأوراق عند الشرطة", "Papiers retenus : paie au guichet de la fourrière ou à un barrage", da(h.game.garde.pap.du_total()), "gpsn:فورْيان البلدية", CARTE, ROUGE)
	rang("رخصة السياقة", "Permis A, valable", "صالحة", "", CARTE, VERT); for m in P.d.motos: rang("بطاقة رمادية: " + Bike.MOTOS[m].nom, "Carte grise à ton nom · " + ("assurance jusqu’au jour %d" % int(P.d.assure[m].fin) if h.vie.assuree(m) else "sans assurance"), "كاينة", "", CARTE, VERT)
	sec("المخالفات (أموال اللعبة)  ·  Contraventions"); if P.d.amendes.is_empty(): txt("ما عندك حتى مخالفة")
	for i in P.d.amendes.size(): var a: Dictionary = P.d.amendes[i]; rang(a.m, "Jour %d · majorée et fourrière après 6 jours" % int(a.j), da(int(a.n)), "pv:%d" % i, CARTE, ROUGE)
	if P.d.amendes.size() > 1: bouton("خلّص كلش", "pv:-1")
	for m in P.d.fourriere: rang("الفوريار: " + Bike.MOTOS[m].nom, "Sortie de fourrière", da(3500), "four:" + m, CARTE, ROUGE)
func _assur() -> void:
	for m in P.d.motos:
		var a: Dictionary = P.d.assure.get(m, {}); rang(Bike.MOTOS[m].nom, (Vie.ASSUR[a.t][1] + " jusqu’au jour %d" % int(a.fin)) if not a.is_empty() else "Non assurée : amende doublée au contrôle", "مؤمّنة" if not a.is_empty() else "بلا أسيرونس", "", CARTE, VERT if not a.is_empty() else ROUGE); if a.is_empty(): duo([["ضد الغير %d" % Vie.ASSUR.tiers[2], "ass:tiers:" + m], ["كل الأخطار %d" % Vie.ASSUR.tous[2], "ass:tous:" + m]])
	txt("« كل الأخطار » تخلّص نص التصليح في الورشة"); txt("« Tous risques » prend en charge la moitié des réparations pendant 7 jours.", 14)
func _param() -> void:
	var p: Dictionary = P.d.param; rang("ترجمة فرنسية", "Sous-titres français", "نعم" if p.fr else "لا", "par:fr"); rang("المخالفات", "Amendes fictives", ["بلا", "خفيفة", "عادية", "قاسية"][int(p.amende)], "par:amende"); rang("الجوع والتعب", "Faim et fatigue", "نعم" if p.vie else "لا", "par:vie")
	rang("قطرات الخوذة", "Gouttes sur la visière", ["كاملة", "خفيفة", "بدون"][h.game.meteo.visiere], "par:vis"); rang("جودة الصورة", "Qualité graphique", h.game.quality_name(), "par:qual"); bouton("سجّل اللعبة", "par:sauve", VERT); txt("الحفظ يصرا وحدو بعد كل مرحلة. النسخة القديمة تبقى محفوظة."); txt("Sauvegarde automatique après chaque étape, avec copie de secours.", 14)

## ---------------------------------------------------------------- actions
func fais(id: String) -> void:
	if id == "": return
	var q := id.split(":"); var a := q[1] if q.size() > 1 else ""; sel = -1; if not h.game.headless: h.game.snd.coin.play()
	match q[0]:
		"retour": retour()
		"app": app = a; page = ""; y0 = 0.0; onglet = "p"
		"ong": onglet = a; y0 = 0.0
		"msg": page = "m"; arg = a; P.d.msgs[int(a)].lu = true; compte(); y0 = 0.0
		"contact": page = "c"; arg = a; y0 = 0.0
		"ann": page = "v"; arg = a; y0 = 0.0
		"appel": ferme(); h.appelle(a)
		"gpsq": _gps_vers(Gens.ou(P, a))
		"gpsn": _gps_vers(h.lieu(a))
		"gps":
			if a == "-1": h.game.gps = null; h.refait_route()
			else: _gps_vers({name = "محطة البنزين", pos = h.game.atelier.pompe_pres(h.bike.position)} if a == "st" else h.lieu("cour") if a == "co" else {name = "ورشة الدراجات", pos = h._proche(h.game.atelier.lieux)} if a == "at" else h.lieu(a) if a == "lv" else h.city.places[int(a)])
		"dep": var n := P.cash() if a == "0" else mini(int(a), P.cash()); h.game.money -= n; P.d.banque = int(P.d.banque) + n; dis("حطّيت " + da(n))
		"ret": var n := int(P.d.banque) if a == "0" else mini(int(a), int(P.d.banque)); h.game.money += n; P.d.banque = int(P.d.banque) - n; dis("خرّجت " + da(n))
		"pret": var n := plafond(); P.d.pret = int(n * 1.12); P.gagne(n, "قرض من البنكة", "Prêt bancaire", true); dis("القرض وصل للبنكة")
		"remb": var n := mini(int(P.d.pret), P.total() if a == "0" else mini(int(a), P.total())); if P.depense(n, "ترجيع القرض", "Remboursement"): P.d.pret = int(P.d.pret) - n
		"cmd" when int(a) < h.vie.commandes.size(): var o: Dictionary = h.vie.commandes[int(a)]; h.vie.commandes.remove_at(int(a)); ferme(); h.commande(o)
		"libre": h.libre = {}; h._nettoie(); dis("حبّست الطلبية")
		"insp":
			if P.depense(200, "فحص موتو", "Inspection"): P.d.annonces[int(a)].vu = true
			else: dis("ما عندكش الدراهم")
		"neg": _negocie(int(a))
		"ach": _achete(int(a))
		"vend":
			var n := int(h.vie.cote(a) * 0.86); P.d.motos.erase(a); P.gagne(n, "بيع " + Hud.COURT[a], "Vente " + Hud.COURT[a], true); if h.bike.modele == a: h.monte(P.d.motos[0])
			dis("تباعت بـ " + da(n))
		"casque":
			if P.d.casques.has(a) or P.depense(Vie.CASQUES[a][2], Vie.CASQUES[a][0], Vie.CASQUES[a][1]):
				if not P.d.casques.has(a): P.d.casques.append(a)
				P.d.casque = a; h.casque()
			else: dis("ما عندكش الدراهم")
		"chau": h.bike.chaussure = a; h.bike.build(h.bike.modele); h.casque()
		"photo": ferme(); h.photo_libre()
		"pub": var f: Dictionary = P.d.photos[int(a)]; f.pub = true; var n := 6 + int(20.0 * float(f.get("k", 0.5))); P.d.suivis = int(P.d.suivis) + n; h.vie.publie("moi", f.t, "Photo publiée"); dis("+%d متابع" % n)
		"monte": _monte(a)
		"mis": ferme(); h.lance(a)
		"service": ferme(); h.bascule_service()
		"aban": h.abandonne(); ferme()
		"dort": ferme(); h.vie.dort()
		"logis":
			var z: Array = Vie.LOGIS[a]; if P.depense(z[3], z[0], z[1]): P.d.logement = a; dis("مبروك عليك!")
			else: dis("ما عندكش الدراهم")
		"pv": _paie_pv(int(a))
		"four":
			if P.depense(3500, "الفوريار", "Fourrière"): P.d.fourriere.erase(a); dis("خرّجت الموتو")
			else: dis("ما عندكش الدراهم")
		"ass":
			if P.depense(Vie.ASSUR[a][2], "أسيرونس " + Hud.COURT[q[2]], "Assurance " + Hud.COURT[q[2]]): P.d.assure[q[2]] = {t = a, fin = int(P.d.jour) + Vie.ASSUR[a][3]}; dis("الموتو مؤمّنة")
			else: dis("ما عندكش الدراهم")
		"equip":
			if P.depense(EQUIP[a][2], EQUIP[a][0], EQUIP[a][1]): P.d.equip.append(a); P.d.sante = mini(100, int(P.d.sante) + 4); dis("تجهيز جديد في الورشة")
			else: dis("ما عندكش الدراهم")
		"embauche":
			if P.depense(1500, "توظيف", "Embauche"): P.d.perso.append("aide"); dis("مرحبا بيه في الفريق")
			else: dis("ما عندكش الدراهم")
		"remorque": ferme(); h.game.atelier.remorque()
		"litre": ferme(); h.depanne()
		"par": _regle(a)
	if q[0] in ["dep", "ret", "pret", "remb", "ach", "vend", "casque", "logis", "pv", "four", "ass", "monte", "par", "pub", "chau", "equip", "embauche"]: h.sauve()
func _gps_vers(l: Dictionary) -> void: h.game.gps = l; h.game._reroute(); ferme(); h.game.hud.say("الطريق إلى: " + l.name, Hud.GOLD)
func _regle(a: String) -> void:
	match a:
		"fr": P.d.param.fr = not P.d.param.fr
		"vie": P.d.param.vie = not P.d.param.vie
		"amende": P.d.param.amende = (int(P.d.param.amende) + 1) % 4
		"vis": h.game._on_button("vis")
		"qual": h.game._on_button("qual")
		"sauve": h.sauve(true); dis("اللعبة تسجّلت")
	h.applique_param()
func _negocie(i: int) -> void:
	var a: Dictionary = P.d.annonces[i]; a.neg = int(a.neg) + 1; var k := 0.55 if a.vu else 0.35; k += 0.03 * P.rel(a.q)
	if int(a.px) <= int(a.min): dis("هذا آخر سعر يا خو")
	elif randf() < k: a.px = maxi(int(a.min), int(a.px * 0.94 / 500.0) * 500); dis("ايه، نقّصتلك. " + da(a.px))
	else: dis("لا لا، ما يساعدنيش")
func _achete(i: int) -> void:
	var a: Dictionary = P.d.annonces[i]; if P.d.motos.has(a.m): dis("عندك وحدة كيفها"); return
	if not P.depense(int(a.px), "شرا " + Hud.COURT[a.m], "Achat " + Hud.COURT[a.m]): dis("ما عندكش الدراهم"); return
	P.d.motos.append(a.m); P.d.essence[a.m] = Partie.RESERVOIR[a.m] * 0.25; P.d.usure[a.m] = 1.0 - float(a.e); P.d.sale[a.m] = 0.4; P.d.annonces.remove_at(i); P.d.deg[a.m] = {g = {a.defaut: 0.6}, m = [], f = {}, s = 1.0}; h.recharge_deg(a.m); page = ""; h.vie.publie("sofiane", "ولد الحومة شرى %s! مبروك" % Hud.COURT[a.m], "Le gamin du quartier a acheté une %s !" % Hud.COURT[a.m]); dis("مبروك! راهي في الكراج تاعك")
func _monte(m: String) -> void:
	if P.d.fourriere.has(m): dis("راهي في الفوريار"); return
	if not h.M.is_empty() or not h.libre.is_empty(): dis("كمّل الخدمة تاعك قبل"); return
	var pres: bool = h.loin(h.lieu(Vie.LOGIS[P.d.logement][4]).pos) < 40.0 or P.d.local != "" and h.loin(h.lieu(P.d.local).pos) < 40.0 or h.game.atelier.ici >= 0
	if not pres: dis("بدّل الموتو قدّام الدار ولا الورشة"); return
	h.sauve(); h.monte(m); h.casque(); dis("ركبت " + Hud.COURT[m])
func _paie_pv(i: int) -> void:
	var n := 0; for k in P.d.amendes.size(): if i < 0 or k == i: n += int(P.d.amendes[k].n)
	if not P.depense(n, "مخالفات", "Contraventions"): dis("ما عندكش الدراهم"); return
	if i < 0: P.d.amendes = []
	else: P.d.amendes.remove_at(i)
	dis("خلّصت")
func nouvelle(_id: String) -> void: compte()
func photo(t: String, _f: String, k := 0.7) -> void:
	if h.game.headless: P.d.photos.push_front({f = "", t = t, k = k, j = int(P.d.jour)}); return
	h.recit.visible = false; h.game.hud.visible = false; await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image(); h.recit.visible = true; h.game.hud.visible = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://photos")); im.resize(712, 400, Image.INTERPOLATE_LANCZOS); var f := "user://photos/p%d.jpg" % (Time.get_ticks_msec() + int(P.d.jour) * 100000000); im.save_jpg(f, 0.88); P.d.photos.push_front({f = f, t = t, k = k, j = int(P.d.jour)}); if P.d.photos.size() > 40: P.d.photos.resize(40)
	h.game.hud.say("الصورة راهي في الأستوديو", Hud.GOLD, 2.0)
