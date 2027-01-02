class_name PlanVue
extends RefCounted
## Ce qui se pose sur la carte en relief (PC) : noms, reperes par genre, missions, joueur. Le verre et les boutons restent dans hud.gd.
var h: Hud
var p: Plan3D
var px := 1.0                      # pixels de la vue par unite de l'interface
var poses: Array = []              # reperes dessines : {c, r, d, ge}
var vus: Array = []
var ancre := Vector2.ZERO
var aw := Vector2.ZERO
var cible := 3.0                   # zoom voulu, rejoint en douceur
var elan := Vector2.ZERO
var droit := false                 # retour au nord
var sq := -1
const INKC := Color(0.043, 0.075, 0.11)

static func pour(hud: Hud) -> PlanVue:
	if not Gfx.PC or hud.game.headless or not FileAccess.file_exists(Carte.DIR + "plan3d.bin"): return null
	var v := PlanVue.new(); v.h = hud; v.p = Plan3D.new(); hud.add_child(v.p); v.p.setup(hud.game.K); v.p.cadre(Vector2(-2900, -1900), 0.5, Vector2(320, 180)); v.p.vp.render_target_update_mode = SubViewport.UPDATE_ONCE; return v
func ouvre() -> void:
	p.qualite(h.game.quality); p.cap = 0.0; p.pente = -26.0; p.montee = 0.0; elan = Vector2.ZERO; droit = true; h.mz = 3.4; cible = 4.6; var b: Vector3 = h.game.bike.position; p.foyer(Vector2(b.x, b.z)); ancre = h.size * 0.5; aw = h.mc_; p._rt = -1
	var el: float = h.game.temps.el if h.game.temps != null else 40.0; p.lumiere(smoothstep(5.0, -7.0, el)); _place()
func ferme() -> void: p.vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; p.vp.size = Vector2i(64, 64)      # rend la memoire video
func _place() -> void:
	h._vue(); var w := Vector2(h.get_window().size); px = w.y / maxf(h.ecran.y, 1.0); p.cadre(h.mc_, h._km() * px, w)
func tick(dt: float) -> void:
	if p.vp.render_target_update_mode != SubViewport.UPDATE_ALWAYS: p.vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if p.montee < 1.0: p.montee = minf(1.0, p.montee + dt * 0.75); p._tous("montee", p.montee)
	if droit: p.cap = lerp_angle(p.cap, 0.0, 1.0 - exp(-dt * 5.0)); p.pente = lerpf(p.pente, 0.0, 1.0 - exp(-dt * 3.2)); droit = absf(p.cap) > 0.002 or absf(p.pente) > 0.05
	if absf(h.mz / cible - 1.0) > 0.0005: h.mz = lerpf(h.mz, cible, 1.0 - exp(-dt * 11.0)); _place(); h.mc_ += aw - sol(ancre)
	elif elan.length() > 4.0 and h.touches.is_empty(): glisse(elan * dt, h.size * 0.5, false); elan *= exp(-dt * 5.5)
	if not h.touches.is_empty(): elan *= exp(-dt * 12.0)
	_place()
func pousse(d: Vector2) -> void: h.fv = 0.0; cible = h.mz; elan = d * 6.0      # fleches : un pas, en glissant
func ecran(q: Vector3) -> Vector2: return p.ecran(q) / px
func sol(q: Vector2) -> Vector2: return p.sol(q * px)
func zoom(f: float, q: Vector2) -> void: h.fv = 0.0; elan = Vector2.ZERO; ancre = q; aw = sol(q); cible = clampf(cible * f, 1.0, 17.0)
func glisse(d: Vector2, q: Vector2, garde := true) -> void:
	if garde: h.fv = 0.0; elan = elan.lerp(d / maxf(h.get_process_delta_time(), 0.008), 0.35); cible = h.mz
	h.mc_ += sol(q - d) - sol(q); _place()
func tourne(d: Vector2) -> void: droit = false; h.fv = 0.0; p.cap = wrapf(p.cap - d.x * 0.0055, -PI, PI); p.pente = clampf(p.pente + d.y * 0.14, -34.0, 24.0); _place()

func centre() -> void: elan = Vector2.ZERO; cible = h.mz; _place()

## ---- dessin
func dessine() -> void:
	var cv: CanvasItem = h.cv; var u: float = h.u; var G: Node = h.game; var km := h._km() / u; var W: Hawma = G.hawma; var f: String = h.filtre
	p.route(G.route, G.r_i); cv.draw_texture_rect(p.vp.get_texture(), h.plein(), false); poses.clear(); vus.clear(); var E := Rect2(Vector2.ZERO, h.size)
	var F := h.plein(); var n := Color(INKC, 0.0); var o := Color(INKC, 0.50)      # bords plus sombres : le verre et les noms s'y lisent
	cv.draw_polygon(PackedVector2Array([F.position, Vector2(F.end.x, 0), Vector2(F.end.x, 130 * u), Vector2(0, 130 * u)]), PackedColorArray([o, o, n, n])); cv.draw_polygon(PackedVector2Array([Vector2(0, F.end.y - 120 * u), Vector2(F.end.x, F.end.y - 120 * u), F.end, Vector2(0, F.end.y)]), PackedColorArray([n, n, o, o]))
	_mer(km)
	# ce qui compte d'abord : il prend la place, le reste s'ecarte
	var J: Array = []      # [priorite, position, dessin, couleur, rayon, lieu, genre, nom toujours, mat]
	if W.marques.libre() and f in ["t", "m"]: for q in W.marques.L: J.append([0, q.l.pos, "!", h.C_MIS if q.g != "p" else h.LIME, 15.0 if q.g != "p" else 18.0, {name = "تحديات الساحة" if q.g == "d" else Contenu.mission(q.ids[0]).t, pos = q.l.pos, quarter = ""}, "مهمة   ·   " + Marques.NOM[q.g], true, true])
	if G.repaire != null and f in ["t", "w"]: J.append([0, G.repaire.devant, "garage", h.LIME, 16.0, G.repaire.lieu(), "القراج: بدّل وعدّل", true, true])
	if f in ["t", "e"]: for z in G.atelier.pompes: J.append([2, z, "essence", Color(0.90, 0.56, 0.0), 12.0, {name = "محطة البنزين", pos = z, quarter = ""}, "بنزين", false, false])
	if f in ["t", "w"]: for l in G.atelier.lieux: J.append([2, l.pos, "cle", h.C_ATE, 12.0, {name = "ورشة الدراجات", pos = l.pos, quarter = ""}, "ورشة", false, false])
	if f in ["t", "f", "c"]:
		for q in G.city.places:
			var k := Reperes.genre(q); var g: Array = Reperes.G[k]; if g[0] == "": continue
			if f != "t" and Reperes.famille(k) != f: continue
			if not q.main and f == "t" and km < 0.42: continue
			J.append([1 if q.main else 3, q.pos, g[0], g[1], 13.5 if q.main else 11.0, q, g[2] + ("   ·   " + str(q.quarter) if str(q.get("quarter", "")) != "" and str(q.quarter) != str(q.name) else ""), q.main or km > 0.88, false])
	J.sort_custom(func(x, y): return x[0] < y[0])
	if f == "t": _quartiers(km, E)
	if Centre.en_cours() and km > 0.40: _rues(E, km)
	var ms := h.get_local_mouse_position(); var b: Bike = G.bike; var m := ecran(b.position); vus.append(Rect2(m - Vector2(16, 16) * u, Vector2(32, 32) * u)); var ch := Vector2(-999, -999)
	if not h.choisi.is_empty(): ch = ecran(h.choisi.d.pos); vus.append(Rect2(ch - Vector2(20, 56) * u, Vector2(40, 60) * u))
	var L := []
	for q in J:
		var c := ecran(q[1]); if not E.grow(24.0).has_point(c) or q[5].get("pos", Vector3.ZERO) == (h.choisi.d.pos if not h.choisi.is_empty() else Vector3.INF): continue
		var r: float = q[4] * u; var t := c - Vector2(0, 30.0 * u) if q[8] else c; var z := Rect2(t - Vector2(r, r), Vector2(r, r) * 2.0)
		var plein_ := vus.any(func(x): return x.intersects(z)); if plein_ and q[0] > 0: if q[0] < 3 or km > 0.65: L.append([c, q, 0.0]); poses.append({c = c, r = 7.0 * u, d = q[5], ge = q[6]})
		if plein_ and q[0] > 0: continue
		vus.append(z.grow(1.5 * u)); L.append([t, q, r]); poses.append({c = t, r = r, d = q[5], ge = q[6]})
	var su = null; var bd := 1e9
	for q in poses: var d: float = q.c.distance_to(ms); if d < q.r + 7.0 * u and d < bd: bd = d; su = q
	L.reverse()
	for q in L:
		var d: Array = q[1]
		if q[2] == 0.0: cv.draw_circle(q[0], 5.4 * u, Color.WHITE, true, -1.0, true); cv.draw_circle(q[0], 3.9 * u, d[3], true, -1.0, true); continue
		if d[8]: _mat(q[0] + Vector2(0, 30.0 * u), q[0], d[3])
		badge(q[0], d[2], d[3], q[2] * (1.14 if su != null and su.d == d[5] else 1.0))
	L.reverse()
	for q in L:      # les noms apres tous les reperes, la ou il reste de la place
		var d: Array = q[1]; if q[2] == 0.0 or not d[7] or d[2] == "!" and km < 0.22: continue
		_nomme(q[0], q[2], str(d[5].name), 15 if d[0] < 3 else 13, d[0] == 0)
	if not h.choisi.is_empty(): _mat(ch, ch - Vector2(0, 38.0 * u), h.LIME); cv.draw_circle(ch, (7.0 + 3.0 * sin(Time.get_ticks_msec() * 0.005)) * u, Color(h.LIME, 0.35), true, -1.0, true); _choisi_i(ch - Vector2(0, 38.0 * u)); h._nom(ch - Vector2(0, 70.0 * u), h.choisi.d.name, roundi(18 * u), Color.WHITE)
	elif G.target != null: var g := ecran(G.dest()); _mat(g, g - Vector2(0, 34.0 * u), h.LIME); badge(g - Vector2(0, 34.0 * u), "arrivee", h.LIME, 15.0 * u)
	_moi(b, m); if su != null: _bulle(su)
	_echelle(h._km())
func badge(c: Vector2, ic: String, col: Color, r: float, a := 1.0) -> void:
	var cv: CanvasItem = h.cv; var clair: bool = col.get_luminance() > 0.62
	cv.draw_circle(c + Vector2(0, r * 0.16), r * 1.17, Color(0.0, 0.02, 0.05, 0.30 * a), true, -1.0, true); cv.draw_circle(c, r * 1.13, Color(1, 1, 1, a), true, -1.0, true); cv.draw_circle(c, r, Color(col, a), true, -1.0, true)
	var k := Color(h.NUIT if clair else Color.WHITE, a)
	if ic == "!": h.text(c, "!", int(r * 1.35), k, 1, false)
	elif ic == "garage": var s := r * 0.50; cv.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 1.20), c + Vector2(s * 1.2, -s * 0.35), c + Vector2(s * 1.2, s), c + Vector2(-s * 1.2, s), c + Vector2(-s * 1.2, -s * 0.35)]), k); for i in 3: cv.draw_rect(Rect2(c + Vector2(-s * 0.75, -s * 0.12 + i * s * 0.36), Vector2(s * 1.5, s * 0.19)), Color(col, a))
	else: Verre.icone(cv, ic, c, r * 1.26, k)
func _choisi_i(c: Vector2) -> void:
	var u: float = h.u; var i := "ici"; var col: Color = h.LIME
	if h.choisi.d.has("name") and h.game.city.places.has(h.choisi.d): var g: Array = Reperes.G[Reperes.genre(h.choisi.d)]; if g[0] != "": i = g[0]
	elif h.game.repaire != null and h.choisi.d.pos == h.game.repaire.devant: i = "garage"
	badge(c, i, col, 18.0 * u)
func _mat(bas: Vector2, haut: Vector2, col: Color) -> void:
	var u: float = h.u; h.cv.draw_line(bas, haut, Color(INKC, 0.55), 5.0 * u, true); h.cv.draw_line(bas, haut, Color.WHITE, 2.4 * u, true); h.cv.draw_circle(bas, 4.2 * u, Color(INKC, 0.6), true, -1.0, true); h.cv.draw_circle(bas, 2.9 * u, col, true, -1.0, true)
func _nomme(c: Vector2, r: float, t: String, s: int, fort: bool) -> void:
	var u: float = h.u; var z := roundi(s * u); var w: float = h._lg(t, z); var hh := (s + 3.0) * u; var g := r * 1.15 + 8.0 * u
	for o in [Vector2(g, -hh * 0.5), Vector2(-w - g, -hh * 0.5), Vector2(-w * 0.5, g - 2.0 * u), Vector2(-w * 0.5, -g - hh + 2.0 * u)]:
		var B := Rect2(c + o, Vector2(w, hh)); if not fort and vus.any(func(x): return x.intersects(B)): continue
		vus.append(B); h._nom(B.get_center(), t, z, Color.WHITE); return
func _bulle(q: Dictionary) -> void:      # souris sur un repere : nom et genre
	var u: float = h.u; var t := str(q.d.name); var s := roundi(17 * u); var s2 := roundi(13 * u); var w := maxf(h._lg(t, s), h._lg(q.ge, s2)) + 30.0 * u; var R := Rect2(q.c + Vector2(-w * 0.5, -q.r - 64.0 * u), Vector2(w, 52.0 * u)); if R.position.y < 84.0 * u: R.position.y = q.c.y + q.r + 12.0 * u
	h.panel(R, Color(0.035, 0.060, 0.095, 0.92), int(16 * u)); h.text(R.position + Vector2(w * 0.5, 18.0 * u), t, s, Color.WHITE, 1, false); h.text(R.position + Vector2(w * 0.5, 38.0 * u), q.ge, s2, Color(1, 1, 1, 0.75), 1, false)
func _quartiers(km: float, E: Rect2) -> void:
	var u: float = h.u; var a := 1.0 - smoothstep(0.9, 1.6, km)
	if a <= 0.01: return
	for q in h.game.city.places:
		if not q.main or Reperes.genre(q) != "qu": continue
		var c := ecran(q.pos); var z := roundi(lerpf(16.0, 25.0, smoothstep(0.15, 0.6, km)) * u); var w: float = h._lg(q.name, z); var B := Rect2(c - Vector2(w * 0.5, z * 0.6), Vector2(w, z * 1.2)); if not E.intersects(B): continue
		vus.append(B); h._nom(c, q.name, z, Color(1.0, 0.95, 0.80, 0.96 * a)); poses.append({c = c, r = z * 0.8, d = q, ge = "حي"})
func _rues(E: Rect2, km: float) -> void:
	var u: float = h.u; var z := roundi(clampf(11.0 + km * 3.0, 12.0, 16.0) * u); var a := smoothstep(0.40, 0.50, km)
	for q in Centre.RUES:
		if str(q.n).begins_with("ساحة"): continue
		var w: float = h._lg(q.n, z); var der := Vector2(-9999, -9999)
		for i in q.p.size() - 1:
			var A := ecran(Vector3(q.p[i].x, 0, q.p[i].y)); var B := ecran(Vector3(q.p[i + 1].x, 0, q.p[i + 1].y)); var c := (A + B) * 0.5; if A.distance_to(B) < w * 0.95 or not E.grow(-20.0).has_point(c) or c.distance_to(der) < 420.0 * u: continue
			var an := (B - A).angle(); if absf(an) > PI / 2.0: an -= PI * signf(an)
			der = c; var di := Vector2(cos(an), sin(an)) * w * 0.2; for k in range(-2, 3): vus.append(Rect2(c + di * k - Vector2(z, z) * 0.6, Vector2(z, z) * 1.2))
			h.cv.draw_set_transform(c, an); h._nom(Vector2.ZERO, q.n, z, Color(1, 1, 1, a)); h.cv.draw_set_transform(Vector2.ZERO, 0.0)
func _mer(km: float) -> void:
	var u: float = h.u; var c := ecran(Vector3(900, 0, -1500)); var z := roundi(clampf(km * 120.0, 20.0, 46.0) * u); var a := 0.62 * (1.0 - smoothstep(0.7, 1.4, km))
	if a > 0.01: h._nom(c, "البحر الأبيض المتوسط", z, Color(0.66, 0.90, 1.0, a)); h._nom(ecran(Vector3(-950, 0, -1150)), "خليج الجزائر", roundi(z * 0.62), Color(0.70, 0.92, 1.0, a))
func _moi(b: Bike, m: Vector2) -> void:
	var cv: CanvasItem = h.cv; var u: float = h.u; var w: Vector3 = b.fwd(); var d := (ecran(b.position + w * 30.0) - ecran(b.position - w * 30.0)).normalized(); var an := d.angle() + PI * 0.5; var t := fmod(Time.get_ticks_msec() * 0.0006, 1.0)
	cv.draw_circle(m, (14.0 + 26.0 * t) * u, Color(0.20, 0.58, 1.0, 0.34 * (1.0 - t)), true, -1.0, true); cv.draw_circle(m + Vector2(0, 2.0 * u), 15.0 * u, Color(0, 0.02, 0.06, 0.35), true, -1.0, true); cv.draw_circle(m, 14.0 * u, Color.WHITE, true, -1.0, true); cv.draw_circle(m, 11.6 * u, Color(0.10, 0.47, 0.97), true, -1.0, true)
	cv.draw_colored_polygon(Transform2D(an, Vector2(u, u), 0.0, m) * PackedVector2Array([Vector2(0, -8.0), Vector2(5.6, 5.5), Vector2(0, 2.3), Vector2(-5.6, 5.5)]), Color.WHITE)
func _echelle(km: float) -> void:
	var u: float = h.u; var l := 100.0; for x in [200.0, 500.0, 1000.0, 2000.0]: if x * km < 150.0 * u: l = x
	var y: float = h.size.y - 30.0 * u; var x0 := 24.0 * u; var w := l * km; h.cv.draw_line(Vector2(x0, y), Vector2(x0 + w, y), Color(INKC, 0.8), 5.0 * u); h.cv.draw_line(Vector2(x0, y), Vector2(x0 + w, y), Color.WHITE, 2.4 * u)
	h.text(Vector2(x0, y - 14.0 * u), "%d كم" % int(l / 1000.0) if l >= 1000.0 else "%d متر" % int(l), roundi(13 * u), Color.WHITE, 0); h.text(Vector2(x0, y + 15.0 * u), "© OpenStreetMap", roundi(11 * u), Color(1, 1, 1, 0.7), 0)
func boussole(c: Vector2, r: float, a: float) -> void:
	var t := Transform2D(p.cap, c); var k := r * 0.34; h.cv.draw_colored_polygon(t * PackedVector2Array([Vector2(0, -r), Vector2(k, 0), Vector2(-k, 0)]), Color(1.0, 0.36, 0.36, a)); h.cv.draw_colored_polygon(t * PackedVector2Array([Vector2(0, r), Vector2(-k, 0), Vector2(k, 0)]), Color(1, 1, 1, a))
func touche(q: Vector2) -> Dictionary:
	var b := {}; var bd := 1e9
	for x in poses: var d: float = x.c.distance_to(q); if d < x.r + 9.0 * h.u and d < bd: bd = d; b = x
	return b
