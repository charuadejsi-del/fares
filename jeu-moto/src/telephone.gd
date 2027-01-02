class_name Telephone
extends Dessin
## Telephone de la campagne : dix-sept applications qui lisent et changent vraiment la partie. Tab pour l'ouvrir ; souris, ou fleches et Entree.
const APPS := [["messages", "الرسائل", "Messages", Color(0.20, 0.70, 0.35)], ["contacts", "جهات الاتصال", "Contacts", Color(0.90, 0.55, 0.15)], ["appels", "المكالمات", "Appels", Color(0.15, 0.62, 0.42)], ["gps", "GPS", "GPS", Color(0.18, 0.48, 0.92)],
	["banque", "البنكة", "Banque", Color(0.08, 0.30, 0.52)], ["livraison", "توصيل", "Livraison", Color(0.94, 0.42, 0.10)], ["marche", "السوق", "Marketplace", Color(0.55, 0.32, 0.80)], ["camera", "الكاميرا", "Caméra", Color(0.30, 0.32, 0.36)],
	["galerie", "الصور", "Galerie", Color(0.86, 0.30, 0.48)], ["garage", "الكراج", "Garage", Color(0.36, 0.40, 0.46)], ["meteo", "الطقس", "Météo", Color(0.30, 0.66, 0.90)], ["reseau", "حومتنا", "Réseau social", Color(0.76, 0.20, 0.60)],
	["missions", "المهمات", "Missions", Color(0.95, 0.72, 0.18)], ["immo", "العقار", "Immobilier", Color(0.46, 0.60, 0.24)], ["docs", "الوثائق", "Documents", Color(0.50, 0.44, 0.36)], ["assur", "الأسيرونس", "Assurance", Color(0.12, 0.55, 0.62)], ["param", "الإعدادات", "Paramètres", Color(0.42, 0.44, 0.48)]]
const EQUIP := {pont = ["بونطة", "Pont élévateur", 7000], compresseur = ["كومبريسور", "Compresseur", 5000], outils = ["علبة مفاتيح", "Outillage", 3000], banc = ["بون ديساي", "Banc d’essai", 16000], vitrine = ["ڤيترينة", "Vitrine et enseigne", 9000]}
const L_ := 380.0; const H_ := 760.0; const FOND := Color(0.035, 0.040, 0.058); const CARTE := Color(0.105, 0.118, 0.155)
const DOCK := ["appels", "messages", "gps", "camera"]
var h: Node; var P: Partie; var app := ""; var page := ""; var arg = null; var y0 := 0.0; var haut_c := 0.0; var sel := -1; var neufs := 0; var o_k := 0.0; var tf := Transform2D.IDENTITY; var souris := Vector2(-1, -1); var info := ""; var info_t := 0.0; var tex := {}; var onglet := "p"
var yb := 0.0; var actif := false; var app_k := 0.0; var app_r := Rect2(); var app_d := ""; var ap := 0.0; var al_ := 1.0; var li := 0; var t_ := 0.0; var onde := Vector2(-1, -1); var onde_t := 1.0; var sens_p := 1.0; var masque: Control; var dessus: Control; var fond_e: Texture2D; var tx_i: ImageTexture; var plan_r: Array = []; var plan_p := Vector3.INF
func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE; visible = false; fond_e = load("res://assets/cover.jpg"); _tx_icone()
## le contenu est decoupe par l'ecran arrondi ; le cadre est dessine par-dessus
func monte_dans(p: Node) -> void:
	masque = Control.new(); masque.mouse_filter = MOUSE_FILTER_IGNORE; masque.clip_children = CanvasItem.CLIP_CHILDREN_ONLY; p.add_child(masque); masque.add_child(self); dessus = Control.new(); dessus.mouse_filter = MOUSE_FILTER_IGNORE; p.add_child(dessus)
	masque.draw.connect(func(): if visible: masque.draw_set_transform_matrix(tf); masque.draw_style_box(_boite(Color.WHITE, 46, 0), Rect2(0, 0, L_, H_)))
	dessus.draw.connect(_cadre)
func compte() -> void: neufs = 0; for m in P.d.msgs: if not bool(m.lu): neufs += 1
func bascule() -> void:
	if actif: ferme(); return
	if h.game.hud.mode != "play" or h.bike.fall > 0.0: return
	if absf(h.bike.v) > 14.0: h.game.hud.say("خفّف قبل ما تحل التيليفون", Color(1, 0.7, 0.4), 2.0); return      # pas au guidon a pleine vitesse
	P = h.P; app = ""; app_d = ""; app_k = 0.0; page = ""; y0 = 0.0; yb = 0.0; sel = -1; o_k = 0.0; ap = 0.0; visible = true; actif = true; h.game.hud.mode = "tel"; compte(); _son(1.25)
func ouvre_sur(a: String) -> void:      # depuis un commerce : l'application correspondante
	bascule(); if actif: _lance(a, Rect2(L_ * 0.5 - 31, H_ * 0.5, 62, 62)); o_k = 0.4; if a == "marche": onglet = "a"
func ferme() -> void:
	actif = false; if h.game.hud.mode == "tel": h.game.hud.mode = "play"
	if h.game.headless: visible = false
func _son(p: float) -> void: if not h.game.headless and h.game.snd.has("papier"): h.game.snd.papier.pitch_scale = p; h.game.snd.papier.volume_db = -16.0; h.game.snd.papier.play()
func dis(t: String) -> void: info = t; info_t = 2.6
func _lance(a: String, r: Rect2) -> void: app = a; app_d = a; app_r = r; app_k = 0.0; page = ""; y0 = 0.0; yb = 0.0; onglet = "p"; ap = 0.0; sel = -1; plan_p = Vector3.INF
func _vers_page() -> void: y0 = 0.0; yb = 0.0; ap = 0.0
func _process(dt: float) -> void:
	if not visible: return
	if actif and h.game.hud.mode != "tel": actif = false
	size = get_viewport_rect().size; t_ += dt; ap += dt; onde_t = minf(1.0, onde_t + dt * 2.8); info_t -= dt; o_k = move_toward(o_k, 1.0 if actif else 0.0, dt * (2.6 if actif else 4.2)); app_k = move_toward(app_k, 1.0 if app != "" else 0.0, dt * 3.8); y0 = lerpf(y0, yb, 1.0 - exp(-dt * 15.0))
	if app == "" and app_k <= 0.0: app_d = ""
	if not actif and o_k <= 0.0: visible = false
	queue_redraw(); if masque != null: masque.queue_redraw(); dessus.queue_redraw()
func _input(e: InputEvent) -> void:
	if not actif: return
	if e is InputEventMouseMotion: souris = tf.affine_inverse() * e.position; sel = -1
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: yb = maxf(0.0, yb - 84.0)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: yb = minf(maxf(0.0, haut_c - 560.0), yb + 84.0)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			var p: Vector2 = tf.affine_inverse() * e.position
			if not Rect2(-14, -14, L_ + 28, H_ + 28).has_point(p): ferme()
			else: onde = p; onde_t = 0.0; fais(touche(p))
		get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.pressed:
		match e.physical_keycode:
			KEY_ESCAPE, KEY_BACKSPACE: retour()
			KEY_TAB: if not e.echo: ferme()
			KEY_DOWN, KEY_RIGHT, KEY_UP, KEY_LEFT: _deplace(e.physical_keycode)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E: if sel >= 0 and sel < zones.size() and not e.echo: onde = zones[sel][0].get_center(); onde_t = 0.0; fais(zones[sel][1])
			_: return
		get_viewport().set_input_as_handled()
func _deplace(k: int) -> void:
	if zones.is_empty(): return
	var pas := 1 if k in [KEY_DOWN, KEY_RIGHT] else -1; if app == "" and k in [KEY_DOWN, KEY_UP]: pas *= 4
	if app == "" and k in [KEY_LEFT, KEY_RIGHT]: pas = -pas      # la grille se lit de droite a gauche
	sel = clampi(sel + pas, 0, zones.size() - 1); var r: Rect2 = zones[sel][0]
	if app != "" and r.position.y < 130.0: yb = maxf(0.0, yb - 80.0)
	elif app != "" and r.end.y > H_ - 60.0: yb = minf(maxf(0.0, haut_c - 560.0), yb + 80.0)
func retour() -> void:
	sel = -1; sens_p = -1.0
	if page != "": page = ""; arg = null; _vers_page()
	elif app != "": app = ""; yb = 0.0
	else: ferme()

## ---------------------------------------------------------------- dessin
func zone(r: Rect2, id: String) -> bool: zones.append([r, id]); return r.has_point(souris) or zones.size() - 1 == sel
func pan(r: Rect2, c: Color, ray := 14) -> void: super.pan(r, Color(c, c.a * al_), ray)
func texte(p: Vector2, t: String, sz: int, c: Color, al := 1, ombre := false) -> void: super.texte(p, t, sz, Color(c, c.a * al_), al, ombre)
func para(r: Rect2, t: String, sz: int, c: Color, al := 1, lignes := -1) -> float: return super.para(r, t, sz, Color(c, c.a * al_), al, lignes)
func _boite(c: Color, ray: int, ombre: int, bord := 0.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = c; s.set_corner_radius_all(ray); s.corner_detail = 12; s.anti_aliasing = true
	if ombre > 0: s.shadow_color = Color(0, 0, 0, 0.34 * c.a); s.shadow_size = ombre; s.shadow_offset = Vector2(0, ombre * 0.4)
	if bord > 0.0: s.border_color = Color(1, 1, 1, bord); s.set_border_width_all(1); s.border_blend = true
	return s
func verre(r: Rect2, c: Color, ray := 20, ombre := 8) -> void: draw_style_box(_boite(Color(c, c.a * al_), ray, ombre, 0.13 * al_), r)
## carre arrondi en degrade, colore a la demande : une seule texture pour toutes les icones
func _tx_icone() -> void:
	if DisplayServer.get_name() == "headless": return
	var im := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for py in 128:
		for px in 128:
			var u := absf(px - 63.5) / 63.5; var v := absf(py - 63.5) / 63.5; var d := pow(pow(u, 4.6) + pow(v, 4.6), 1.0 / 4.6); var a := clampf((1.0 - d) * 42.0, 0.0, 1.0); var k := lerpf(1.0, 0.60, py / 127.0) + 0.16 * clampf(1.0 - absf(d - 0.955) * 30.0, 0.0, 1.0) * (1.0 - py / 127.0); im.set_pixel(px, py, Color(k, k, k, a))
	im.generate_mipmaps(); tx_i = ImageTexture.create_from_image(im)
func degrade(r: Rect2, a: Color, b: Color) -> void: draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([Color(a, a.a * al_), Color(a, a.a * al_), Color(b, b.a * al_), Color(b, b.a * al_)]))
func _fond_photo(k: float) -> void:
	var q := fond_e.get_size(); var w := q.y * L_ / H_; var z := 1.0 + 0.10 * (1.0 - k); var s := Vector2(w, q.y) / z; draw_texture_rect_region(fond_e, Rect2(0, 0, L_, H_), Rect2(Vector2(q.x * 0.60 - s.x * 0.5, (q.y - s.y) * 0.5), s), Color(0.80, 0.80, 0.86))
	degrade(Rect2(0, 0, L_, 300), Color(0.02, 0.03, 0.07, 0.72), Color(0.02, 0.03, 0.07, 0.12)); degrade(Rect2(0, 300, L_, H_ - 300), Color(0.02, 0.03, 0.07, 0.12), Color(0.02, 0.03, 0.07, 0.80))
func _draw() -> void:
	if not visible or P == null: return
	zones.clear(); al_ = 1.0; li = 0; var e := o_k; var re := 1.0 - pow(1.0 - e, 3.0) + 0.06 * sin(e * PI) * (1.0 - e); var k := minf(size.y * 0.92 / H_, 1.15) * lerpf(0.86, 1.0, re); var w := Vector2(L_, H_) * k
	var c := Vector2(size.x - w.x * 0.5 - 74.0 * k, size.y * 0.5 + (1.0 - re) * size.y * 0.95); tf = Transform2D((1.0 - re) * 0.16, Vector2(k, k), 0.0, Vector2.ZERO); tf.origin = c - tf.basis_xform(Vector2(L_, H_) * 0.5)
	draw_set_transform_matrix(tf)
	# accueil : il recule quand une application s'ouvre
	var x := smoothstep(0.0, 1.0, app_k); x = 1.0 - pow(1.0 - x, 2.0)
	if x < 1.0:
		_fond_photo(re); var z := lerpf(1.0, 0.90, x); draw_set_transform_matrix(tf * Transform2D(0.0, Vector2(z, z), 0.0, Vector2(L_, H_) * 0.5 * (1.0 - z))); var n := zones.size(); al_ = 1.0 - x; _accueil()
		if app != "": zones.resize(n)
		al_ = 1.0; draw_set_transform_matrix(tf)
	if app_d != "" and x > 0.0:
		var a := app; app = app_d; var R := Rect2(app_r.position.lerp(Vector2.ZERO, x), app_r.size.lerp(Vector2(L_, H_), x)); var s := Vector2(R.size.x / L_, R.size.y / H_); draw_set_transform_matrix(tf * Transform2D(0.0, s, 0.0, R.position)); al_ = clampf(x * 2.4, 0.0, 1.0); pan(Rect2(0, 0, L_, H_), FOND, int(lerpf(90.0, 46.0, x))); al_ = smoothstep(0.35, 0.95, x); var n := zones.size(); _app(); if a == "": zones.resize(n)
		app = a; al_ = 1.0; draw_set_transform_matrix(tf)
	if onde_t < 1.0: draw_circle(onde, lerpf(6.0, 46.0, sqrt(onde_t)), Color(1, 1, 1, 0.20 * (1.0 - onde_t)))
	_etat()
	if info_t > 0.0: var a := clampf(info_t * 3.0, 0.0, 1.0); var ar := clampf((2.6 - info_t) * 5.0, 0.0, 1.0); al_ = a; var hh := haut(info, 17, L_ - 110.0) + 24.0; var r := Rect2(24, lerpf(20.0, 50.0, ar), L_ - 48, hh); verre(r, Color(0.14, 0.16, 0.22, 0.97), 22, 14); draw_circle(Vector2(r.end.x - 24, r.get_center().y), 7.0, Color(VERT, a)); para(Rect2(44, r.position.y + 11, L_ - 110.0, 0), info, 17, Color.WHITE, 2); al_ = 1.0
	draw_set_transform_matrix(Transform2D.IDENTITY)
func _etat() -> void:      # barre d'etat et barre du bas
	texte(Vector2(40, 26), h.vie.montre(), 16, Color.WHITE, 0); var bt := clampi(96 - int(float(P.d.temps) / 14.0), 12, 96); var b := Rect2(L_ - 62, 19, 26, 13); draw_style_box(_boite(Color(1, 1, 1, 0.28), 4, 0), b); draw_style_box(_boite(Color.WHITE if bt > 20 else ROUGE, 3, 0), Rect2(b.position + Vector2(2, 2), Vector2(22.0 * bt / 100.0, 9))); draw_rect(Rect2(b.end.x + 1, 23, 2, 5), Color(1, 1, 1, 0.5))
	for i in 4: draw_rect(Rect2(L_ - 98 + i * 6, 30 - 4 - i * 2.6, 4, 4 + i * 2.6), Color(1, 1, 1, 0.95 if i < 3 else 0.4))
	pan(Rect2(L_ / 2 - 62, H_ - 15, 124, 5), Color(1, 1, 1, 0.85), 3)
func _cadre() -> void:      # chassis metal, boutons, ilot de la camera, reflet
	if not visible: return
	dessus.draw_rect(Rect2(Vector2.ZERO, Vector2.ZERO), Color.WHITE); dessus.draw_set_transform_matrix(tf); var s := _boite(Color(0, 0, 0, 0), 56, 0); s.draw_center = false; s.border_color = Color(0.008, 0.008, 0.012); s.set_border_width_all(11); dessus.draw_style_box(s, Rect2(-10, -10, L_ + 20, H_ + 20))
	var m := _boite(Color(0, 0, 0, 0), 59, 0); m.draw_center = false; m.border_color = Color(0.52, 0.53, 0.56); m.set_border_width_all(3); m.shadow_color = Color(0, 0, 0, 0.45 * o_k); m.shadow_size = 0; dessus.draw_style_box(m, Rect2(-13, -13, L_ + 26, H_ + 26)); m.border_color = Color(0.86, 0.87, 0.90, 0.7); m.set_border_width_all(1); dessus.draw_style_box(m, Rect2(-12, -12, L_ + 24, H_ + 24))
	for q in [[L_ + 12.0, 190.0, 84.0], [-15.0, 160.0, 34.0], [-15.0, 214.0, 58.0], [-15.0, 284.0, 58.0]]: dessus.draw_style_box(_boite(Color(0.46, 0.47, 0.50), 2, 0), Rect2(q[0], q[1], 4, q[2]))
	var on: bool = h.game.gps != null or not h.M.is_empty(); var lw := lerpf(112.0, 150.0, smoothstep(0.0, 1.0, minf(1.0, t_ * 1.0))) if on else 112.0; var il := Rect2(L_ / 2 - lw / 2, 12, lw, 29); dessus.draw_style_box(_boite(Color.BLACK, 15, 0), il); dessus.draw_circle(Vector2(il.end.x - 15, 26.5), 6.0, Color(0.05, 0.06, 0.10)); dessus.draw_circle(Vector2(il.end.x - 16, 25.5), 2.0, Color(0.20, 0.26, 0.45))
	if on: var k := 0.5 + 0.5 * sin(t_ * 4.0); dessus.draw_circle(Vector2(il.position.x + 15, 26.5), 4.0 + k, Color(OR if not h.M.is_empty() else BLEU, 0.6 + 0.4 * k)); dessus.draw_string(font, Vector2(il.position.x + 26, 32), "%d m" % int(h.loin(h.game.dest())) if h.game.target != null or h.game.gps != null else "مهمة", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	dessus.draw_polygon(PackedVector2Array([Vector2(L_ * 0.55, 0), Vector2(L_ * 0.86, 0), Vector2(L_ * 0.40, H_), Vector2(L_ * 0.10, H_)]), PackedColorArray([Color(1, 1, 1, 0.045), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.02)])); dessus.draw_set_transform_matrix(Transform2D.IDENTITY)
func _ic(a: Array, c: Vector2, d: float, so: bool) -> void:
	var v := d * (1.07 if so else 1.0); var r := Rect2(c - Vector2(v, v) * 0.5, Vector2(v, v)); pan(Rect2(r.position + Vector2(2, 6), r.size - Vector2(4, 4)), Color(0, 0, 0, 0.28), 18)
	if tx_i != null: draw_texture_rect(tx_i, r, false, Color((a[3] as Color).lightened(0.24), al_))
	else: pan(r, a[3], 17)
	_icone(a[0], c)
func _accueil() -> void:
	var a0 := al_; texte(Vector2(L_ / 2, 88), h.vie.montre(), 62, Color.WHITE, 1, true); texte(Vector2(L_ / 2, 130), "اليوم %d   ·   %s" % [int(P.d.jour), h.vie.moment()], 17, Color(1, 1, 1, 0.88), 1, true)
	# deux widgets : mission en cours, argent et temps qu'il fait
	var g1 := Rect2(16, 156, 170, 92); var g2 := Rect2(194, 156, 170, 92); verre(g1, Color(0.10, 0.12, 0.18, 0.62), 24, 10); verre(g2, Color(0.10, 0.12, 0.18, 0.62), 24, 10)
	var so1 := zone(g1, "app:banque"); texte(Vector2(g1.end.x - 16, 178), "الجيب", 14, Color(1, 1, 1, 0.66), 2); texte(Vector2(g1.end.x - 16, 204), da(P.cash()), 23, OR if so1 else Color.WHITE, 2); var q: int = h.game.meteo.niveau; texte(Vector2(g1.end.x - 16, 230), ["صافي", "شوية مطر", "مطر قوي", "متقلب"][q], 14, Color(1, 1, 1, 0.75), 2); _ciel_i(Vector2(g1.position.x + 30, 226), 0.55, q)
	var so2 := zone(g2, "app:missions"); texte(Vector2(g2.end.x - 16, 178), "المهمة", 14, Color(1, 1, 1, 0.66), 2); texte(Vector2(g2.end.x - 16, 203), coupe(h.M.t if not h.M.is_empty() else "ما كاين والو", 19, 138.0), 19, OR if so2 else Color.WHITE, 2); var fa := clampf(float(P.d.fait.size()) / 39.0, 0.0, 1.0); pan(Rect2(g2.position.x + 16, 226, 138, 6), Color(1, 1, 1, 0.18), 3); pan(Rect2(g2.end.x - 16 - maxf(6.0, 138.0 * fa), 226, maxf(6.0, 138.0 * fa), 6), OR, 3)
	var G: Array = APPS.filter(func(z): return not z[0] in DOCK)
	for i in G.size():
		var u := clampf((t_a() - 0.10 - i * 0.022) / 0.26, 0.0, 1.0); u = 1.0 - pow(1.0 - u, 3.0); al_ = a0 * u; var c := Vector2(L_ - 56.0 - (i % 4) * 89.3, 300.0 + (i / 4) * 92.0 + (1.0 - u) * 26.0); _case(G[i], c, true)
	al_ = a0; verre(Rect2(14, 660, L_ - 28, 76), Color(0.20, 0.23, 0.32, 0.50), 30, 6)
	for i in 4: var z: Array = APPS.filter(func(w): return w[0] == DOCK[i])[0]; _case(z, Vector2(L_ - 56.0 - i * 89.3, 698.0), false)
func t_a() -> float: return o_k / 2.6 * 1.6 if actif else 9.0
func _case(a: Array, c: Vector2, nom: bool) -> void:
	var r := Rect2(c - Vector2(31, 31), Vector2(62, 62)); var so := zone(r.grow_individual(10, 6, 10, 24 if nom else 6), "app:" + a[0]); _ic(a, c, 60.0, so); if nom: texte(c + Vector2(0, 43), a[1], 13, Color.WHITE, 1, true)
	var n: int = neufs if a[0] == "messages" else P.d.amendes.size() if a[0] == "docs" else 0; if n > 0: draw_circle(c + Vector2(27, -27), 11.0, Color(0.95, 0.20, 0.18, al_)); texte(c + Vector2(27, -27), str(n), 13, Color.WHITE)
## petit ciel anime : soleil, nuage, pluie
func _ciel_i(c: Vector2, k: float, n: int) -> void:
	if n == 0 or n == 3: draw_circle(c, 17.0 * k, Color(1.0, 0.82, 0.28, al_)); for i in 8: var d := Vector2.from_angle(i * TAU / 8.0 + t_ * 0.4); draw_line(c + d * 23.0 * k, c + d * 31.0 * k, Color(1.0, 0.82, 0.28, al_), 3.5 * k, true)
	if n > 0: var o := c + Vector2(6, 6) * k; for q in [[-14, 4, 13], [0, -5, 17], [15, 3, 13]]: draw_circle(o + Vector2(q[0], q[1]) * k, q[2] * k, Color(0.90, 0.93, 0.98, al_))
	if n in [1, 2]: for i in 5: var f := fposmod(t_ * 1.6 + i * 0.37, 1.0); draw_line(c + Vector2(-16 + i * 11, 24 + f * 20) * k, c + Vector2(-18 + i * 11, 31 + f * 20) * k, Color(0.45, 0.72, 1.0, al_ * (1.0 - f)), 2.6 * k, true)
func _icone(a: String, c: Vector2) -> void:
	var w := Color(1, 1, 1, al_); var l := func(L: Array, e := 3.0): draw_polyline(PackedVector2Array(L.map(func(q): return c + q)), w, e, true)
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
	var a0 := al_; var A: Array = APPS.filter(func(q): return q[0] == app)[0]; degrade(Rect2(0, 0, L_, 210), Color(A[3], 0.42), Color(A[3], 0.0)); li = 0; var pk := clampf(ap / 0.24, 0.0, 1.0); pk = 1.0 - pow(1.0 - pk, 3.0)
	y = 138.0 - y0; var t0 := tf; call("_" + app); haut_c = y + y0 - 96.0; al_ = a0
	# en-tete : il se condense quand on fait defiler
	var d := clampf(y0 / 46.0, 0.0, 1.0); degrade(Rect2(0, 0, L_, 92), Color(FOND.lerp(A[3], 0.24 * (1.0 - d * 0.6)), 1.0), Color(FOND.lerp(A[3], 0.20 * (1.0 - d * 0.6)), 1.0)); degrade(Rect2(0, 92, L_, 26), Color(FOND.lerp(A[3], 0.20 * (1.0 - d * 0.6)), 1.0), Color(FOND, 0.0))
	texte(Vector2(L_ - 24, 76), titre_page() if page != "" else A[1], int(lerpf(30.0, 23.0, d)), Color.WHITE, 2); texte(Vector2(L_ - 24, 100), A[2], 13, Color(1, 1, 1, 0.55 * (1.0 - d)), 2)
	var r := Rect2(16, 56, 42, 42); var so := zone(r.grow(6), "retour"); verre(r, Color(1, 1, 1, 0.20 if so else 0.10), 21, 0); draw_polyline(PackedVector2Array([Vector2(41, 68), Vector2(32, 77), Vector2(41, 86)]), Color(OR if so else Color.WHITE, al_), 3.0, true)
func titre_page() -> String: return str(arg) if arg is String and app != "contacts" and app != "messages" else Pnj.nom(str(arg)) if app == "contacts" else Pnj.nom(P.d.msgs[int(arg)].q) if app == "messages" else page
func vu(hh: float) -> bool: return y + hh > 100.0 and y < H_
## chaque ligne arrive a son tour, en glissant
func _entree() -> float:
	var u := clampf((ap - 0.03 - li * 0.030) / 0.24, 0.0, 1.0) if app_k >= 0.55 else 0.0; li += 1; u = 1.0 - pow(1.0 - u, 3.0); al_ = u; return (1.0 - u) * 20.0
## une ligne : titre, sous-titre, texte a gauche ; cliquable si id non vide
func rang(t: String, s := "", g := "", id := "", c := CARTE, cg := OR) -> void:
	var a0 := al_; var hh := 50.0 + (18.0 if s != "" else 0.0); if s != "" and larg(s, 14) > L_ - 64.0: hh += haut(s, 14, L_ - 64.0) - 17.0
	var dy := _entree()
	if vu(hh): var r := Rect2(14, y + dy, L_ - 28, hh); var so := zone(r, id) if id != "" and y > 90.0 else false; verre(r.grow(1.5 if so else 0.0), Color(c.lightened(0.10) if so else c, 0.94), 18, 5); var gl := larg(g, 16) + 20.0 if g != "" else 0.0; texte(Vector2(r.end.x - 16, r.position.y + 25), coupe(t, 19, L_ - 72.0 - gl), 19, Color.WHITE, 2); if g != "": var z := Rect2(r.position.x + 12, r.position.y + 12, gl, 27); pan(z, Color(cg, 0.16 if id == "" else 0.24), 13); texte(z.get_center(), g, 16, cg)
	if s != "" and vu(hh): para(Rect2(30, y + dy + 42, L_ - 62, 0), s, 14, Color(1, 1, 1, 0.62), 2)
	y += hh + 9.0; al_ = a0
func bouton(t: String, id: String, c := CITRON) -> void:
	var a0 := al_; var dy := _entree(); if vu(50.0): var r := Rect2(14, y + dy, L_ - 28, 50); var so := zone(r, id) if y > 90.0 else false; draw_style_box(_boite(Color(c.lightened(0.16) if so else c, al_), 25, 8 if so else 4, 0.2), r.grow(1.5 if so else 0.0)); texte(r.get_center(), t, 19, ENCRE)
	y += 60.0; al_ = a0
func duo(L: Array) -> void:      # plusieurs petits boutons sur une ligne
	var a0 := al_; var dy := _entree(); pan(Rect2(14, y + dy, L_ - 28, 42), Color(1, 1, 1, 0.07), 21); var w := (L_ - 36.0) / L.size(); var x := L_ - 18.0 - w
	for q in L:
		var r := Rect2(x, y + dy + 4, w, 34); x -= w
		if not vu(40.0): continue
		var act: bool = q.size() > 2 and q[2]; var so := zone(r, q[1]) if y > 90.0 else false; if act or so: pan(r.grow_individual(-1, 0, -1, 0), CITRON if act else Color(1, 1, 1, 0.14), 17)
		texte(r.get_center(), coupe(q[0], 15, w - 8.0), 15, ENCRE if act else Color.WHITE)
	y += 52.0; al_ = a0
func sec(t: String) -> void:
	var a0 := al_; var dy := _entree(); if vu(30.0): texte(Vector2(L_ - 22, y + dy + 16), t, 15, Color(1, 1, 1, 0.52), 2)
	y += 32.0; al_ = a0
func txt(t: String, sz := 16, c := Color(1, 1, 1, 0.8)) -> void:
	var a0 := al_; var dy := _entree(); var hh := haut(t, sz, L_ - 48.0); if vu(hh): para(Rect2(24, y + dy, L_ - 48, 0), t, sz, c, 2)
	y += hh + 10.0; al_ = a0
func inter(t: String, s: String, on: bool, id: String) -> void:      # interrupteur
	var a0 := al_; var dy := _entree(); var r := Rect2(14, y + dy, L_ - 28, 64)
	if vu(64.0): var so := zone(r, id) if y > 90.0 else false; verre(r, CARTE.lightened(0.08) if so else CARTE, 18, 5); texte(Vector2(r.end.x - 16, r.position.y + 24), t, 19, Color.WHITE, 2); texte(Vector2(r.end.x - 16, r.position.y + 46), s, 14, Color(1, 1, 1, 0.6), 2); var k: float = bascules.get(id, 1.0 if on else 0.0); k = move_toward(k, 1.0 if on else 0.0, 0.09); bascules[id] = k; var z := Rect2(r.position.x + 16, r.position.y + 17, 54, 30); pan(z, Color(0.28, 0.30, 0.36).lerp(VERT, k), 15); draw_circle(Vector2(lerpf(z.position.x + 15, z.end.x - 15, k), z.get_center().y), 12.0, Color(1, 1, 1, al_))
	y += 73.0; al_ = a0
var bascules := {}
func medaillon(q: String, c: Vector2, d: float) -> void:      # portrait rond : couleur propre a chacun, premiere lettre
	var k := fposmod(hash(q) * 0.000123, 1.0); var col := Color.from_hsv(k, 0.52, 0.78); draw_circle(c, d * 0.5, Color(col.darkened(0.25), al_)); draw_circle(c + Vector2(0, -1), d * 0.5 - 1.5, Color(col, al_)); texte(c, Pnj.nom(q).replace("الـ", "").left(1) if Pnj.nom(q) != "" else "؟", int(d * 0.46), Color.WHITE)
func rang_p(q: String, t: String, s: String, g: String, id: String, c := CARTE, cg := OR, point := false) -> void:      # ligne avec portrait
	var a0 := al_; var dy := _entree(); var hh := 72.0
	if vu(hh): var r := Rect2(14, y + dy, L_ - 28, hh - 8); var so := zone(r, id) if id != "" and y > 90.0 else false; verre(r.grow(1.5 if so else 0.0), Color(c.lightened(0.10) if so else c, 0.94), 20, 5); medaillon(q, Vector2(r.end.x - 34, r.get_center().y), 44.0); texte(Vector2(r.end.x - 66, r.position.y + 22), coupe(t, 19, 190.0), 19, Color.WHITE, 2); texte(Vector2(r.end.x - 66, r.position.y + 45), coupe(s, 14, L_ - 150.0), 14, Color(1, 1, 1, 0.62 if not point else 0.92), 2); texte(Vector2(r.position.x + 16, r.position.y + 22), g, 15, cg, 0); draw_circle(Vector2(r.position.x + 22, r.position.y + 45), 5.0 if point else 0.01, Color(BLEU, al_))
	y += hh + 1.0; al_ = a0
func bulle(t: String, moi: bool, sz := 18) -> void:      # bulle de conversation
	var a0 := al_; var dy := _entree(); var w := minf(larg(t, sz) + 4.0, 262.0); var hh := haut(t, sz, w) + 22.0; var x := 16.0 if moi else L_ - 16.0 - w - 28.0; var c := Color(0.16, 0.52, 0.96) if moi else Color(0.19, 0.21, 0.27)
	if vu(hh): pan(Rect2(x, y + dy, w + 28, hh), c, 20); draw_colored_polygon(PackedVector2Array([Vector2(x + w + 16, y + dy + hh - 16), Vector2(x + w + 35, y + dy + hh + 1), Vector2(x + w + 8, y + dy + hh - 2)] if not moi else [Vector2(x + 12, y + dy + hh - 16), Vector2(x - 7, y + dy + hh + 1), Vector2(x + 20, y + dy + hh - 2)]), Color(c, c.a * al_)); para(Rect2(x + 14, y + dy + 10, w, 0), t, sz, Color.WHITE, 2)
	y += hh + 10.0; al_ = a0
## carte du quartier, orientee nord en haut : rues, trajet, position
func carte_vive(hh: float) -> void:
	var a0 := al_; var dy := _entree(); var r := Rect2(14, y + dy, L_ - 28, hh); var o: Vector3 = h.bike.position; var R := 330.0; var K: Carte = h.city.K
	if plan_p == Vector3.INF or plan_p.distance_to(o) > 60.0:
		plan_p = o; plan_r.clear()
		for e in K.elen.size():
			var A := K.edge_pts(e, false); var m := A[A.size() / 2]; if absf(m.x - o.x) > R * 1.5 or absf(m.y - o.z) > R * 1.2: continue
			plan_r.append([A, K.half(e) * 2.0])
	if vu(hh):
		pan(r, Color(0.075, 0.090, 0.125), 22); var k := r.size.x / (R * 2.0); var c := r.get_center(); var cl := r.grow(-4.0)
		for q in plan_r:
			var V := PackedVector2Array(); for p in q[0]: V.append(c + (p - Vector2(o.x, o.z)) * k)
			for i in V.size() - 1: var s := _coupe_seg(V[i], V[i + 1], cl); if not s.is_empty(): draw_line(s[0], s[1], Color(0.30, 0.34, 0.42, al_), maxf(1.4, q[1] * k), true)
		var T: PackedVector3Array = h.game.route; for i in range(h.game.r_i, T.size() - 1): var s := _coupe_seg(c + Vector2(T[i].x - o.x, T[i].z - o.z) * k, c + Vector2(T[i + 1].x - o.x, T[i + 1].z - o.z) * k, cl); if not s.is_empty(): draw_line(s[0], s[1], Color(0.25, 0.62, 1.0, al_), 5.0, true)
		for q in h.city.places: if q.main: var z := c + Vector2(q.pos.x - o.x, q.pos.z - o.z) * k; if cl.grow(-30).has_point(z): draw_circle(z, 4.0, Color(OR, al_)); texte(z + Vector2(0, -13), coupe(q.name, 12, 110.0), 12, Color(1, 1, 1, 0.9), 1, true)
		var f: Vector3 = h.bike.fwd(); var d := Vector2(f.x, f.z); var n := d.orthogonal(); var u := fposmod(t_ * 0.8, 1.0); draw_circle(c, 9.0 + 26.0 * u, Color(0.25, 0.62, 1.0, 0.28 * (1.0 - u) * al_)); draw_circle(c, 11.0, Color(1, 1, 1, al_)); draw_colored_polygon(PackedVector2Array([c + d * 9.0, c - d * 6.0 + n * 6.0, c - d * 3.0, c - d * 6.0 - n * 6.0]), Color(0.16, 0.50, 0.96, al_))
	y += hh + 10.0; al_ = a0
static func _coupe_seg(a: Vector2, b: Vector2, r: Rect2) -> Array:      # segment borne au cadre
	var t0 := 0.0; var t1 := 1.0; var d := b - a
	for q in [[-d.x, a.x - r.position.x], [d.x, r.end.x - a.x], [-d.y, a.y - r.position.y], [d.y, r.end.y - a.y]]:
		if absf(q[0]) < 0.0001:
			if q[1] < 0.0: return []
			continue
		var t: float = q[1] / q[0]
		if q[0] < 0.0: t0 = maxf(t0, t)
		else: t1 = minf(t1, t)
	return [a + d * t0, a + d * t1] if t0 < t1 else []

## ---------------------------------------------------------------- applications
func _messages() -> void:
	if page == "m":
		var m: Dictionary = P.d.msgs[int(arg)]; sec("اليوم %d" % int(m.j)); medaillon(m.q, Vector2(L_ / 2, y + 30), 62.0); y += 74.0; bulle(m.a, false); bulle(m.f, false, 14); bulle("مليح، راني فاهم", true, 16)
		if Pnj.GENS.has(m.q): bouton("عيّط لـ " + Pnj.nom(m.q), "appel:" + m.q, VERT)
		return
	if P.d.msgs.is_empty(): txt("ما كاين حتى رسالة دروك")
	for i in P.d.msgs.size(): var m: Dictionary = P.d.msgs[i]; rang_p(m.q, Pnj.nom(m.q), m.a, "يوم %d" % int(m.j), "msg:%d" % i, CARTE if m.lu else CARTE.lightened(0.07), Color(1, 1, 1, 0.5), not bool(m.lu))
func _contacts() -> void:
	if page == "c":
		var q := str(arg); var G: Array = Pnj.GENS[q]; var r := P.rel(q); medaillon(q, Vector2(L_ / 2, y + 44), 88.0); y += 104.0; txt(G[3] + "  ·  " + G[4], 16); sec("العلاقة  %d" % r); jauge(Rect2(20, y, L_ - 40, 10), (r + 10.0) / 30.0, VERT if r >= 3 else OR if r >= 0 else ROUGE); y += 24.0
		txt(Gens.avis(P, q), 17, Color.WHITE); txt(Gens.avis_fr(P, q), 14); rang("وين تلقاه دروك", Gens.ou_fr(P, q), Gens.ou(P, q).name, ""); bouton("عيّطلو", "appel:" + q, VERT); bouton("روح ليه (GPS)", "gpsq:" + q); return
	for q in Gens.LISTE: var r := P.rel(q); rang_p(q, Pnj.nom(q), Pnj.GENS[q][3], "+%d" % r if r > 0 else str(r) if r < 0 else "", "contact:" + q, CARTE, VERT if r > 0 else ROUGE)
func _appels() -> void:
	sec("خدمات"); rang("القاطرة تاع مراد", "Dépannage jusqu’à l’atelier (%d DZD)" % Atelier.REMORQUE, "", "remorque"); rang("جاري يجيبلي ليسانس", "Un litre et demi, 90 DZD — gratuit si tu n’as rien", "", "litre")
	sec("عيّط لواحد"); for q in Gens.LISTE: rang_p(q, Pnj.nom(q), Pnj.GENS[q][3], "اتصل", "appel:" + q, CARTE, VERT)
func _gps() -> void:
	carte_vive(226.0)
	if h.game.gps != null: rang("راك رايح لـ: " + h.game.gps.name, "Itinéraire en cours", "حبّس", "gps:-1", CARTE, ROUGE)
	duo([["كل", "ong:p", onglet == "p"], ["خدمات", "ong:s", onglet == "s"], ["حوانت", "ong:c", onglet == "c"]])
	var L: Array = h.city.places; for i in L.size():
		var q: Dictionary = L[i]; var g: String = q.get("genre", ""); if onglet == "s" and not g in ["lv", "as", "bq", "ag", "cl", "fo", "ph"] or onglet == "c" and (q.main or g == "im"): continue
		rang(q.name, "%s  ·  %d m" % [q.get("fr", "") if q.get("fr", "") != "" else q.quarter, int(h.loin(q.pos))], "", "gps:%d" % i)
	if onglet != "c": rang("محطة البنزين", "Station-service du quai", "", "gps:st"); rang("أقرب ورشة", "Atelier le plus proche", "", "gps:at"); rang("ساحة الموتو", "Cour fermée : courses et défis", "", "gps:co")
func _banque() -> void:
	var a0 := al_; var dy := _entree(); var r := Rect2(18, y + dy, L_ - 36, 190)
	if vu(190.0):
		verre(r, Color(0.06, 0.22, 0.38), 24, 14); for i in 5: draw_arc(r.position + Vector2(r.size.x * 0.2, r.size.y + 30), 90.0 + i * 46.0, -PI * 0.48, -0.02, 40, Color(1, 1, 1, 0.045 * al_), 20.0, true)
		verre(Rect2(r.position + Vector2(20, 62), Vector2(44, 32)), Color(0.88, 0.74, 0.40), 7, 0); for i in 3: draw_arc(r.position + Vector2(78, 78), 8.0 + i * 6.0, -0.8, 0.8, 12, Color(1, 1, 1, 0.8 * al_), 2.4, true)
		texte(Vector2(r.end.x - 20, r.position.y + 28), "بنكة الحومة", 17, Color(1, 1, 1, 0.9), 2); texte(Vector2(r.position.x + 20, r.position.y + 28), "CIB", 20, Color.WHITE, 0); texte(Vector2(r.end.x - 20, r.position.y + 96), da(int(P.d.banque)), 31, Color.WHITE, 2); texte(Vector2(r.position.x + 20, r.position.y + 136), "6280  ••••  ••••  1605", 17, Color(1, 1, 1, 0.82), 0); texte(Vector2(r.position.x + 20, r.position.y + 164), "OULD EL HOUMA", 14, Color(1, 1, 1, 0.7), 0); texte(Vector2(r.end.x - 20, r.position.y + 164), "12/29", 14, Color(1, 1, 1, 0.7), 2)
	y += 204.0; al_ = a0; rang("في الجيب", "Espèces", da(P.cash()), ""); if int(P.d.pret) > 0: rang("القرض الباقي", "Prêt restant, prélevé chaque jour", da(int(P.d.pret)), "", CARTE, ROUGE)
	_dettes(); sec("حط في البنكة  ·  Déposer"); duo([["1 000", "dep:1000"], ["5 000", "dep:5000"], ["كلش", "dep:0"]]); sec("خرّج  ·  Retirer"); duo([["1 000", "ret:1000"], ["5 000", "ret:5000"], ["كلش", "ret:0"]])
	if int(P.d.pret) > 0: duo([["رجّع 5 000", "remb:5000"], ["رجّع كلش", "remb:0"]])
	else: rang("قرض صغير: %s" % da(plafond()), "Remboursé un peu chaque jour ; plafond selon ton niveau et ta réputation", "خذ", "pret")
	sec("العمليات المالية  ·  Opérations"); for q in P.d.releve: rang(q[2], q[3] + "  ·  يوم %d" % int(q[0]), da(int(q[1])), "", CARTE, VERT if int(q[1]) > 0 else ROUGE)
func _dettes() -> void:      # dettes de l'histoire, separees du pret de la banque
	var K := int(P.d.dettes.get("kader", 0)); if K > 0: rang("دين بابا عند سي قادر", "Dette de la famille, montant réclamé  ·  versé : %d DZD%s" % [P.verse_total("kader"), "  ·  reste %d mois" % int(P.d.mois) if int(P.d.mois) > 0 else ""], da(K), "", CARTE, ROUGE)
	var A := int(P.d.dettes.get("adel", 0)); if A > 0: rang("تسبيق عادل", "Avance sur le contrat : 20 % de chaque course jusqu’au remboursement", da(A), "", CARTE, ROUGE)
	var W := int(P.d.dettes.get("avances", 0)); if W > 0: rang("خدمة مخلوصة مسبقا", "Avances des clients : 30 % de chaque course jusqu’au solde", da(W), "", CARTE, OR)
	if int(P.d.caisse) > 0: rang("صندوق التبرعات", "Collecte pour les patients, séparée de ton argent", da(int(P.d.caisse)), "", CARTE, VERT)
	for q in ["pere", "mourad"]:
		var n := int(P.d.dettes.get(q, 0)); if n > 0: rang("سلفة من بابا" if q == "pere" else "سلفة من مراد", "Emprunté à " + ("papa" if q == "pere" else "Mourad") + ", sans intérêt  ·  " + da(n), "رجّعها", "rend:" + q)
func plafond() -> int: return int((8000 + P.niveau() * 2600 + int(P.d.sante) * 120) / 1000.0) * 1000
func _livraison() -> void:
	if not h.libre.is_empty(): rang("عندك طلبية في الطريق", h.libre.n + " ← " + h.libre.b.name, "حبّس", "libre:stop", CARTE, ROUGE)
	elif not h.M.is_empty(): txt("كمّل المهمة تاعك قبل ما تاخذ طلبية أخرى"); return
	rang("الخدمة المتواصلة", "Les courses s’enchaînent toutes seules (touche J)", "حبّس" if h.service else "ابدا", "service", CARTE, ROUGE if h.service else VERT)
	if int(P.d.choix.get("vip", 0)) > 0: rang("عقد VIP", "Payé d’avance : encore %d livraisons à faire" % int(P.d.choix.vip), "", "", CARTE, OR)
	if int(P.d.choix.get("nego_ouverte", 0)) == 1:
		var nn := int(P.d.choix.get("nego_n", 0)); rang("عاود ناقش 15 % مع عادل", "Après 10 livraisons : %d / 10" % mini(nn, 10), "ناقش" if nn >= 10 else "", "nego" if nn >= 10 else "", CARTE, VERT)
	rang("وصّلت %d طلبية" % int(P.d.livr), "Livraisons libres terminées", "", ""); var L: Array = h.vie.offres()
	for i in L.size(): var o: Dictionary = L[i]; rang("%s: %s ← %s" % [o.n, o.a.name, o.b.name], "%s · %d m%s%s" % [o.f, o.d, " · chaud" if o.chaud else "", " · fragile" if o.fragile else ""], da(o.prix), "cmd:%d" % i)
func _marche() -> void:
	if page == "v" and int(arg) >= P.d.annonces.size(): page = ""
	if page == "v":
		var a: Dictionary = P.d.annonces[int(arg)]; var n: String = Bike.MOTOS[a.m].nom; txt(n, 24, Color.WHITE); txt("%s · %d km · état annoncé : bon" % [Pnj.nom_fr(a.q), int(a.km)]); if a.vu: rang("الحالة الحقيقية", "Défaut trouvé : " + str(Degats.C[a.defaut][3]), "%d%%" % int(a.e * 100), "", CARTE, VERT if a.e > 0.7 else OR if a.e > 0.5 else ROUGE)
		rang("السعر", "Prix demandé", da(int(a.px)), ""); if not a.vu: bouton("افحص الموتو (200 دج)", "insp:%s" % arg, BLEU)
		if int(a.neg) < 3: bouton("ناقش السعر", "neg:%s" % arg, Color(0.85, 0.85, 0.88))
		bouton("اشريها", "ach:%s" % arg); return
	duo([["شراء موتو", "ong:p", onglet != "v" and onglet != "a"], ["بيع موتو", "ong:v", onglet == "v"], ["كاسكات", "ong:a", onglet == "a"]])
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
	var N := [["صافي", "Ciel dégagé"], ["شوية مطر", "Pluie faible"], ["مطر قوي", "Forte pluie"], ["متقلب", "Variable"]]; var q: int = h.game.meteo.niveau; _ciel_i(Vector2(92, y + 62), 1.9, q); txt("وسط العاصمة", 16); txt(N[q][0], 40, Color.WHITE); txt(N[q][1], 17); y += 24.0; rang("الطريق", "État de la chaussée", "جافة" if h.game.meteo.H < 0.08 else "مبلولة %d%%" % int(h.game.meteo.H * 100), "", CARTE, BLEU); rang("الالتصاق", "Adhérence des pneus", "%d%%" % int(h.bike.adherence() / 1.3 * 100), "", CARTE, VERT)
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
	var p: Dictionary = P.d.param; inter("ترجمة فرنسية", "Sous-titres français", p.fr, "par:fr"); rang("المخالفات", "Amendes fictives", ["بلا", "خفيفة", "عادية", "قاسية"][int(p.amende)], "par:amende"); inter("الجوع والتعب", "Faim et fatigue", p.vie, "par:vie")
	rang("قطرات الخوذة", "Gouttes sur la visière", ["كاملة", "خفيفة", "بدون"][h.game.meteo.visiere], "par:vis"); rang("جودة الصورة", "Qualité graphique", h.game.quality_name(), "par:qual"); bouton("سجّل اللعبة", "par:sauve", VERT); txt("الحفظ يصرا وحدو بعد كل مرحلة. النسخة القديمة تبقى محفوظة."); txt("Sauvegarde automatique après chaque étape, avec copie de secours.", 14)

## ---------------------------------------------------------------- actions
func fais(id: String) -> void:
	if id == "": return
	var q := id.split(":"); var a := q[1] if q.size() > 1 else ""; sel = -1; if not h.game.headless: h.game.snd.coin.play()
	match q[0]:
		"retour": retour()
		"app":
			var z: Array = zones.filter(func(w): return w[1] == id); sens_p = 1.0; _lance(a, z[0][0] if not z.is_empty() else Rect2(L_ * 0.5 - 31, H_ * 0.5, 62, 62)); _son(1.5)
		"ong": onglet = a; _vers_page()
		"msg": page = "m"; arg = a; P.d.msgs[int(a)].lu = true; compte(); _vers_page()
		"contact": page = "c"; arg = a; _vers_page()
		"ann": page = "v"; arg = a; _vers_page()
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
		"nego": P.d.choix.nego_ouverte = 0; P.d.choix.tarif15 = 1; P.lie("adel", 1); dis("عادل قبل: +15 % من الطلبية الجاية")
		"rend":
			var n := int(P.d.dettes.get(a, 0)); if n <= 0: return
			if P.depense(n, "ترجيع السلفة", "Prêt rendu"): P.verse("rendu-%s-%d-%d" % [a, int(P.d.jour), P.d.registre.size()], a, n); P.lie(a, 2); if a == "pere": P.d.choix.pret_pere = 2
			dis("رجّعت السلفة، صحّيت" if int(P.d.dettes.get(a, 0)) == 0 else "ما عندكش الدراهم الكافية")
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
	if not P.depense(int(a.px), "شراء " + Hud.COURT[a.m], "Achat " + Hud.COURT[a.m]): dis("ما عندكش الدراهم"); return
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
	dis("خلّصت"); h.game.garde.reglee()
func nouvelle(_id: String) -> void: compte()
func photo(t: String, _f: String, k := 0.7) -> void:
	if h.game.headless: P.d.photos.push_front({f = "", t = t, k = k, j = int(P.d.jour)}); return
	h.recit.visible = false; h.game.hud.visible = false; await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image(); h.recit.visible = true; h.game.hud.visible = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://photos")); im.resize(712, 400, Image.INTERPOLATE_LANCZOS); var f := "user://photos/p%d.jpg" % (Time.get_ticks_msec() + int(P.d.jour) * 100000000); im.save_jpg(f, 0.88); P.d.photos.push_front({f = f, t = t, k = k, j = int(P.d.jour)}); if P.d.photos.size() > 40: P.d.photos.resize(40)
	h.game.hud.say("الصورة راهي في الأستوديو", Hud.GOLD, 2.0)
