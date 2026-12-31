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
	var n := int(id.substr(1)); var c: Array = {"p": ["الفصل %d" % ((n - 1) / 8 + 1), "Chapitre %d" % ((n - 1) / 8 + 1)], "s": ["مهمة جانبية", "Mission secondaire"], "r": ["من حكايات الحومة", "Histoire du quartier"], "d": ["تحدي", "Défi"]}.get(id.left(1), ["", ""]); carton = {a = M.t, f = M.f, ca = c[0], cf = c[1], t = 0.0}
func _carton() -> void:
	if carton.is_empty(): return
	var a := smoothstep(0.0, 0.5, carton.t) * (1.0 - smoothstep(2.9, 3.5, carton.t)); var y := size.y * 0.36; draw_rect(Rect2(0, y - 78, size.x, 168), Color(0.02, 0.025, 0.035, 0.55 * a)); var g := lerpf(0.0, size.x * 0.17, smoothstep(0.1, 1.1, carton.t)); draw_rect(Rect2(size.x / 2 - g, y + 30, g * 2.0, 2), Color(OR, a))
	texte(Vector2(size.x / 2, y - 48), carton.ca + ("   ·   " + carton.cf if fr_on else ""), 20, Color(OR, a)); texte(Vector2(size.x / 2, y - 2), carton.a, 52, Color(1, 1, 1, a)); if fr_on: texte(Vector2(size.x / 2, y + 58), carton.f, 22, Color(1, 1, 1, 0.8 * a))
func repond(i: int) -> void:
	if i < 0 or i >= choix.size() or ch_t < 0.25: return
	choix = []; choisi.emit(i)
func fondu(a: float, v := 2.0, txt := "") -> void: voile_but = a; voile_v = v; if txt != "" or a <= 0.0: voile_txt = txt if a > 0.0 else voile_txt
func _process(dt: float) -> void:
	size = get_viewport_rect().size; visible = h != null and h.actif and h.game.hud.mode == "play" or voile > 0.0
	if h == null or not visible: return
	noir_t = noir_t + dt if voile >= 1.0 else 0.0; if noir_t > 4.0: voile_but = 0.0      # jamais bloque dans le noir
	t += dt; ch_t += dt; voile = move_toward(voile, voile_but, dt * voile_v)
	gen_t += dt; if not carton.is_empty(): carton.t += dt; if carton.t > 3.5: carton = {}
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
	zones.clear()
	if h != null and h.actif and h.game.hud.mode == "play": _bandes(); _objectif(); _indice(); _carton(); _dialogue(); _bilan(); _generique()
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
func _objectif() -> void:
	var O: Dictionary = h.objectif(); if O.is_empty() or h.cine != null and h.cine.k > 0.4: return
	var w := 560.0; var B: Array = O.get("barres", []); var hh := 78.0 + (22.0 if not B.is_empty() else 0.0); var r := Rect2(size.x / 2 - w / 2, 14, w, hh); pan(r, Color(ENCRE, 0.76), 14)
	texte(Vector2(r.end.x - 18, r.position.y + 17), O.titre, 17, Color(OR, 0.95), 2); if O.has("chrono"): var c: float = O.chrono; texte(Vector2(r.position.x + 18, r.position.y + 36), "%d:%02d" % [int(maxf(0.0, c)) / 60, int(maxf(0.0, c)) % 60], 36, ROUGE if c < 12.0 else Color.WHITE, 0)
	texte(Vector2(r.end.x - 18, r.position.y + 40), coupe(O.ar, 24, w - (150.0 if O.has("chrono") else 36.0)), 24, Color.WHITE, 2)
	var bas: String = O.get("dist", ""); if fr_on and O.fr != "": texte(Vector2(r.end.x - 18, r.position.y + 63), coupe(O.fr, 16, w - 190.0), 16, Color(1, 1, 1, 0.70), 2)
	if bas != "": texte(Vector2(r.position.x + (18.0 if not O.has("chrono") else 112.0), r.position.y + 63), bas, 19, OR, 0)
	var x := r.end.x - 18.0; var bw := (w - 36.0 - 14.0 * (B.size() - 1)) / maxf(1.0, B.size())
	for b in B: texte(Vector2(x, r.position.y + 86), b[0], 14, Color(1, 1, 1, 0.85), 2); var lt := larg(b[0], 14) + 8.0; jauge(Rect2(x - bw, r.position.y + 83, bw - lt, 7), b[1], b[2]); x -= bw + 14.0
func _dialogue() -> void:
	var w := minf(880.0, size.x - 80.0); var x := size.x / 2 - w / 2; var bas := size.y - (64.0 if h.game.hud.desk else 40.0)
	if not choix.is_empty():
		var hs := []; var tot := 0.0
		for c in choix: var q := haut(c[0], 23, w - 90.0) + (haut(c[1], 15, w - 90.0) if fr_on else 0.0) + 14.0; hs.append(q); tot += q + 6.0
		var ha := haut(ch_ar, 27, w - 40.0); var hf := haut(ch_fr, 17, w - 40.0) if fr_on else 0.0; var y := bas - tot - ha - hf - 44.0; pan(Rect2(x, y, w, bas - y), Color(ENCRE, 0.86), 18)
		texte(Vector2(size.x / 2, y + 17), Pnj.nom(ch_qui) if ch_qui != "" else "اختار", 18, BLEU); para(Rect2(x + 20, y + 30, w - 40, 0), ch_ar, 27, Color.WHITE); if fr_on: para(Rect2(x + 20, y + 32 + ha, w - 40, 0), ch_fr, 17, Color(1, 1, 1, 0.72))
		var yy := y + 40.0 + ha + hf
		for i in choix.size():
			var r := Rect2(x + 12, yy, w - 24, hs[i]); var so := zone(r, "ch%d" % i) or i == sel; pan(r, Color(OR, 0.30) if so else Color(1, 1, 1, 0.08), 12); draw_circle(Vector2(r.end.x - 24, r.get_center().y), 14.0, OR); texte(Vector2(r.end.x - 24, r.get_center().y), str(i + 1), 18, ENCRE)
			var q := para(Rect2(x + 24, yy + 6, w - 90, 0), choix[i][0], 23, Color.WHITE, 2); if fr_on: para(Rect2(x + 24, yy + 7 + q, w - 90, 0), choix[i][1], 15, Color(1, 1, 1, 0.70), 2)
			yy += hs[i] + 6.0
		return
	if not parle(): return
	var a := clampf(minf(t * 6.0, (dur - t) * 5.0), 0.0, 1.0); var w2 := minf(w, maxf(larg(ar, 28), larg(fr, 18) if fr_on else 0.0) + 70.0); w2 = maxf(w2, 300.0); x = size.x / 2 - w2 / 2; var ha := haut(ar, 28, w2 - 40.0); var hf := haut(fr, 18, w2 - 40.0) if fr_on else 0.0; var y := bas - ha - hf - 40.0
	pan(Rect2(x, y, w2, bas - y), Color(ENCRE, 0.82 * a), 16); texte(Vector2(size.x / 2, y + 16), ("☎  " if false else "") + Pnj.nom(qui) + ("   ·   مكالمة" if appel else ""), 18, Color(BLEU if qui != "moi" else OR, a))
	para(Rect2(x + 20, y + 28, w2 - 40, 0), ar, 28, Color(1, 1, 1, a)); if fr_on: para(Rect2(x + 20, y + 30 + ha, w2 - 40, 0), fr, 18, Color(1, 1, 1, 0.72 * a))
	texte(Vector2(x + 14, bas - 11), "E", 13, Color(1, 1, 1, 0.45 * a), 0)
func _bilan() -> void:
	if bilan.is_empty(): return
	var a := clampf(minf(bilan.t * 3.0, (bilan.d - bilan.t) * 2.0), 0.0, 1.0); var L: Array = bilan.lignes; var w := 520.0; var hh := 128.0 + L.size() * 30.0; var r := Rect2(size.x / 2 - w / 2, size.y * 0.20 - (1.0 - a) * 20.0, w, hh); pan(r, Color(ENCRE, 0.88 * a), 20)
	texte(Vector2(size.x / 2, r.position.y + 36), bilan.ar, 36, Color(bilan.c, a)); texte(Vector2(size.x / 2, r.position.y + 70), bilan.fr, 18, Color(1, 1, 1, 0.75 * a)); draw_rect(Rect2(r.position.x + 40, r.position.y + 92, w - 80, 1), Color(1, 1, 1, 0.18 * a))
	for i in L.size(): texte(Vector2(r.end.x - 40, r.position.y + 114 + i * 30), L[i][0], 20, Color(1, 1, 1, 0.9 * a), 2); texte(Vector2(r.position.x + 40, r.position.y + 114 + i * 30), L[i][1], 20, Color(OR, a), 0)
