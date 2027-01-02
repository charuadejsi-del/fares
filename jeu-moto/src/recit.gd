class_name Recit
extends Dessin
## Recit de la campagne : objectif en haut, dialogue sous-titre (arabe, puis francais), choix numerotes, bilan de mission, voile.
var h: Node      # Hawma
var qui := ""; var ar := ""; var fr := ""; var t := 0.0; var dur := 0.0; var appel := false; var file: Array = []
var choix: Array = []; var ch_ar := ""; var ch_fr := ""; var ch_qui := ""; var ch_t := 0.0; var sel := -1; signal choisi(i: int)
var noir_t := 0.0; var generique: Array = []; var gen_t := 0.0; var img := {}
var bilan := {}; var voile := 0.0; var voile_but := 0.0; var voile_v := 2.0; var voile_txt := ""
var fr_on := true
func _ready() -> void: mouse_filter = MOUSE_FILTER_IGNORE
static func duree(s: String) -> float: return clampf(1.5 + s.length() * 0.062, 2.2, 9.0)
func dit(q: String, a: String, f: String, tel := false, d := 0.0) -> void: qui = q; ar = a; fr = f; t = 0.0; dur = d if d > 0.0 else duree(a); appel = tel
func parle() -> bool: return ar != "" and t < dur
func tais() -> void: ar = ""; fr = ""; dur = 0.0
func passe() -> void: if parle() and t > 0.25: t = dur
var nb := 0      # nombre de reponses de la derniere question
func demande(q: String, a: String, f: String, L: Array) -> void: nb = L.size(); ch_qui = q; ch_ar = a; ch_fr = f; choix = L; ch_t = 0.0; sel = -1; tais()
func retire() -> void: choix = []
var carton := {}      # titre de la mission, au depart
func annonce(M: Dictionary, id: String) -> void:
	var n := int(id.substr(1)); var c: Array = {"p": ["الفصل %d" % ((n - 1) / 8 + 1), "Chapitre %d" % ((n - 1) / 8 + 1)], "s": ["مهمة جانبية", "Mission secondaire"], "r": ["من حكايات الحومة", "Histoire du quartier"], "d": ["تحدي", "Défi"]}.get(id.left(1), ["", ""]); carton = {a = M.t, f = M.f, ca = c[0], cf = c[1], t = 0.0, l = [], d = 3.5}
	if id.begins_with("p"): carton.ca += "   ·   المهمة %d من 8" % ((n - 1) % 8 + 1); carton.cf += " · mission %d sur 8" % ((n - 1) % 8 + 1)
	var z: Array = M.get("lien", []); if not z.is_empty(): carton.l = z; carton.d = 4.5 + duree(z[0])      # ce qui s'est passe, et pourquoi on y va maintenant
func _lignes(x: String, sz: int, w: float) -> Array:
	var L: Array = []; var c := ""
	for m in x.split(" "):
		var y := m if c == "" else c + " " + m
		if larg(y, sz) > w and c != "": L.append(c); y = m
		c = y
	if c != "": L.append(c)
	return L
func _carton() -> void:
	if carton.is_empty(): return
	var u: float = h.game.hud.u; var a := smoothstep(0.0, 0.45, carton.t) * (1.0 - smoothstep(2.9, 3.5, carton.t)); var s1 := roundi(17 * u); var s2 := roundi(44 * u); var s3 := roundi(19 * u); var c: String = carton.ca + ("   ·   " + carton.cf if fr_on else "")
	if carton.t > 3.5: _rappel(u); return
	while s2 > 20 and larg(carton.a, s2) > size.x - 160.0 * u: s2 -= 1
	var w := maxf(maxf(larg(carton.a, s2), larg(c, s1)), larg(carton.f, s3) if fr_on else 0.0) + 90.0 * u; var hh := (150.0 if fr_on else 118.0) * u; var y := size.y * 0.33 + (1.0 - a) * 22.0 * u; gl(Rect2(size.x / 2 - w / 2, y, w, hh), 44.0 * u, 0, a)
	texte(Vector2(size.x / 2, y + 30.0 * u), c, s1, Color(CITRON, a)); texte(Vector2(size.x / 2, y + 73.0 * u), carton.a, s2, Color(1, 1, 1, a)); if fr_on: texte(Vector2(size.x / 2, y + 119.0 * u), carton.f, s3, Color(1, 1, 1, 0.84 * a))
func _rappel(u: float) -> void:      # ce qui s'est passe avant et pourquoi on y va maintenant : une bande etroite sous l'objectif, la route reste visible
	var fin_: float = carton.d; var a := smoothstep(3.5, 3.9, carton.t) * (1.0 - smoothstep(fin_ - 0.5, fin_, carton.t)); var s4 := roundi(21 * u); var s3 := roundi(16 * u); var mx := minf(size.x - 120.0 * u, 820.0 * u)
	var A: Array = _lignes(carton.l[0], s4, mx); var F: Array = _lignes(carton.l[1], s3, mx) if fr_on else []; var w := 0.0
	for x in A: w = maxf(w, larg(x, s4))
	for x in F: w = maxf(w, larg(x, s3))
	w += 60.0 * u; var hh := (26.0 + A.size() * 30.0 + F.size() * 23.0) * u; var y: float = maxf(h.game.hud.bas_h + 12.0 * u, size.y * 0.15); gl(Rect2(size.x / 2 - w / 2, y, w, hh), 26.0 * u, 0, a)
	var yl := y + 28.0 * u
	for x in A: texte(Vector2(size.x / 2, yl), x, s4, Color(1, 1, 1, a)); yl += 30.0 * u
	yl -= 4.0 * u
	for x in F: texte(Vector2(size.x / 2, yl), x, s3, Color(1, 1, 1, 0.82 * a)); yl += 23.0 * u
func repond(i: int) -> void:
	if i < 0 or i >= choix.size() or ch_t < 0.25: return
	choix = []; choisi.emit(i)
func fondu(a: float, v := 2.0, txt := "") -> void: voile_but = a; voile_v = v; if txt != "" or a <= 0.0: voile_txt = txt if a > 0.0 else voile_txt
func _process(dt: float) -> void:
	size = get_viewport_rect().size; visible = h != null and h.actif and h.game.hud.mode == "play" or voile > 0.0
	if h == null or not visible: return
	noir_t = noir_t + dt if voile >= 1.0 else 0.0; if noir_t > 4.0: voile_but = 0.0      # jamais bloque dans le noir
	t += dt; ch_t += dt; voile = move_toward(voile, voile_but, dt * voile_v)
	gen_t += dt; if not carton.is_empty(): carton.t += dt; if carton.t > float(carton.d): carton = {}
	if not bilan.is_empty(): bilan.t += dt; if bilan.t > bilan.d: bilan = {}
	queue_redraw()
func _input(e: InputEvent) -> void:
	if h == null or not h.actif or h.game.hud.mode != "play": return
	if e is InputEventKey and e.pressed and not e.echo:
		var k: int = e.physical_keycode
		if not choix.is_empty() and k >= KEY_1 and k <= KEY_4: repond(k - KEY_1); get_viewport().set_input_as_handled()
		elif not choix.is_empty() and k >= KEY_KP_1 and k <= KEY_KP_4: repond(k - KEY_KP_1); get_viewport().set_input_as_handled()
		elif k in [KEY_E, KEY_ENTER] and parle() and choix.is_empty(): passe(); get_viewport().set_input_as_handled()
	elif e is InputEventScreenTouch and e.pressed or e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var id := touche(e.position); if id.begins_with("ch"): repond(int(id.substr(2))); get_viewport().set_input_as_handled()
func _draw() -> void:
	zones.clear(); if vr != null: vr.debut()
	if h != null and h.actif and h.game.hud.mode == "play": _bandes(); _indice(); _carton(); _dialogue(); _bilan(); _generique()
	if h != null and h.actif and bool(h.P.d.param.vie) and float(h.P.d.fatigue) > 0.6:      # fatigue : les bords de l'image s'assombrissent
		var a := (float(h.P.d.fatigue) - 0.6) * 1.6; var w := size.x * 0.22; var n := Color(0, 0, 0, a); var z := Color(0, 0, 0, 0); draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, size.y), Vector2(0, size.y)]), PackedColorArray([n, z, z, n])); draw_polygon(PackedVector2Array([Vector2(size.x, 0), Vector2(size.x - w, 0), Vector2(size.x - w, size.y), size]), PackedColorArray([n, z, z, n]))
	if voile > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.012, 0.02, voile)); if voile_txt != "": texte(size / 2, voile_txt, 40, Color(1, 1, 1, voile))
func _bandes() -> void:      # format cinema pendant les scenes
	var k: float = h.cine.k if h.cine != null else 0.0; if k <= 0.0: return
	var e := size.y * 0.085 * smoothstep(0.0, 1.0, k); draw_rect(Rect2(0, 0, size.x, e), Color.BLACK); draw_rect(Rect2(0, size.y - e, size.x, e), Color.BLACK)
func _indice() -> void:      # la vieille photo qui sert d'indice
	if h.M.is_empty() or h.S.size() < 2 or not h.S[1] is Dictionary or not h.S[1].has("image"): return
	var f: String = h.S[1].image; if not img.has(f): img[f] = load(f) if ResourceLoader.exists(f) else null
	if img[f] == null: return
	draw_set_transform(Vector2(190, 372), -0.04); draw_rect(Rect2(-166, -108, 332, 232), Color(0.93, 0.90, 0.82)); draw_texture_rect(img[f], Rect2(-156, -98, 312, 194), false); texte(Vector2(0, 112), h.S[1].get("legende", ""), 16, Color(0.2, 0.15, 0.1)); draw_set_transform(Vector2.ZERO, 0.0)
func _generique() -> void:
	if generique.is_empty(): return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.012, 0.02, clampf(gen_t, 0.0, 0.72))); var k := int(gen_t / 2.4); if k >= generique.size(): return
	var a := sin(clampf(fposmod(gen_t, 2.4) / 2.4, 0.0, 1.0) * PI); texte(size / 2 - Vector2(0, 20), generique[k][0], 54 if k == 0 else 38, Color(OR if k == 0 else Color.WHITE, a)); texte(size / 2 + Vector2(0, 32), generique[k][1], 22, Color(1, 1, 1, 0.75 * a))

func _dialogue() -> void:      # en bas sur ordinateur ; sur telephone, sous la carte de mission, loin des commandes
	var H: Hud = h.game.hud; var u: float = H.u; var w := minf(820.0 * u, size.x - 80.0 * u); var x := size.x / 2 - w / 2; var s1 := roundi(24 * u); var s2 := roundi(16 * u); var bas := size.y - 30.0 * u; if h.cine != null and h.cine.k > 0.05: bas = size.y - size.y * 0.085 * h.cine.k - 16.0 * u
	if not choix.is_empty():
		if H.desk: w = minf(w, size.x - 560.0); x = size.x / 2 - w / 2      # laisse le compteur et les touches visibles
		var hs := []; var tot := 0.0; var sc := roundi(21 * u); var sf := roundi(15 * u); var lc := w - 110.0 * u
		for c in choix: var q := haut(c[0], sc, lc) + (haut(c[1], sf, lc) if fr_on else 0.0) + 16.0 * u; hs.append(maxf(q, 46.0 * u)); tot += hs[-1] + 7.0 * u
		var ha := haut(ch_ar, s1, w - 60.0 * u); var hf := haut(ch_fr, s2, w - 60.0 * u) if fr_on else 0.0; var y := bas - tot - ha - hf - 54.0 * u; gl(Rect2(x, y, w, bas - y), 34.0 * u)
		texte(Vector2(size.x / 2, y + 24.0 * u), Pnj.nom(ch_qui) if ch_qui != "" else "اختار", s2, CIEL); para(Rect2(x + 30 * u, y + 36.0 * u, w - 60 * u, 0), ch_ar, s1, Color.WHITE); if fr_on: para(Rect2(x + 30 * u, y + 37.0 * u + ha, w - 60 * u, 0), ch_fr, s2, Color(1, 1, 1, 0.84))
		var yy := y + 46.0 * u + ha + hf
		for i in choix.size():
			var r := Rect2(x + 14 * u, yy, w - 28 * u, hs[i]); var so := zone(r, "ch%d" % i) or i == sel; gl(r, 23.0 * u, Verre.TUILE); if so: gl(r, 23.0 * u, Verre.TUILE)
			var p := Vector2(r.end.x - 26 * u, r.get_center().y); gl(Rect2(p - Vector2(15, 15) * u, Vector2(30, 30) * u), 15.0 * u, Verre.CITRON); texte(p, str(i + 1), roundi(17 * u), NUIT)
			var q := para(Rect2(x + 30 * u, yy + 7 * u, lc, 0), choix[i][0], sc, Color.WHITE, 2); if fr_on: para(Rect2(x + 30 * u, yy + 8 * u + q, lc, 0), choix[i][1], sf, Color(1, 1, 1, 0.80), 2)
			yy += hs[i] + 7.0 * u
		return
	if not parle(): return
	var a := clampf(minf(t * 6.0, (dur - t) * 5.0), 0.0, 1.0); if not H.desk: w = minf(w, size.x - 420.0 * u)
	var w2 := clampf(maxf(larg(ar, s1), larg(fr, s2) if fr_on else 0.0) + 60.0 * u, 260.0 * u, w); x = size.x / 2 - w2 / 2; var ha := haut(ar, s1, w2 - 56.0 * u); var hf := haut(fr, s2, w2 - 56.0 * u) if fr_on else 0.0; var hh := ha + hf + 46.0 * u; var y := bas - hh if H.desk or h.cine != null and h.cine.k > 0.05 else H.position.y + H.bas_h + 10.0 * u
	gl(Rect2(x, y, w2, hh), 30.0 * u, 0, a); var nom: String = Pnj.nom(qui); texte(Vector2(size.x / 2 - (10.0 * u if appel else 0.0), y + 22.0 * u), nom, s2, Color(CIEL if qui != "moi" else CITRON, a)); if appel: Verre.icone(self, "appel", Vector2(size.x / 2 + larg(nom, s2) / 2 + 6.0 * u, y + 22.0 * u), 16.0 * u, Color(CITRON, a))
	para(Rect2(x + 28 * u, y + 33.0 * u, w2 - 56 * u, 0), ar, s1, Color(1, 1, 1, a)); if fr_on: para(Rect2(x + 28 * u, y + 34.0 * u + ha, w2 - 56 * u, 0), fr, s2, Color(1, 1, 1, 0.86 * a))
func _bilan() -> void:
	if bilan.is_empty(): return
	var u: float = h.game.hud.u; var a := clampf(minf(bilan.t * 3.0, (bilan.d - bilan.t) * 2.0), 0.0, 1.0); var L: Array = bilan.lignes; var w := 440.0 * u; var hh := (118.0 + L.size() * 40.0) * u; var r := Rect2(size.x / 2 - w / 2, maxf(size.y * 0.5 - hh * 0.5, (150.0 if h.game.hud.desk else 100.0) * u) - (1.0 - a) * 24.0 * u, w, hh); gl(r, 38.0 * u, 0, a)
	var s1 := roundi(32 * u); while s1 > 16 and larg(bilan.ar, s1) > w - 50.0 * u: s1 -= 1
	texte(Vector2(size.x / 2, r.position.y + 42 * u), bilan.ar, s1, Color((bilan.c as Color).lerp(CITRON, 0.0), a)); texte(Vector2(size.x / 2, r.position.y + 76 * u), bilan.fr, roundi(16 * u), Color(1, 1, 1, 0.84 * a))
	for i in L.size():
		var q := Rect2(r.position.x + 20 * u, r.position.y + (98 + i * 40) * u, w - 40 * u, 35 * u); gl(q, 17.0 * u, Verre.TUILE, a); var s2 := roundi(17 * u); var lg := larg(L[i][1], s2); texte(Vector2(q.end.x - 16 * u, q.get_center().y), coupe(L[i][0], s2, q.size.x - lg - 46.0 * u), s2, Color(1, 1, 1, a), 2); texte(Vector2(q.position.x + 16 * u, q.get_center().y), L[i][1], s2, Color(ARGENT, a), 0)
