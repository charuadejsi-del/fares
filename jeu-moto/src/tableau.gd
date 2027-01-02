class_name Tableau
extends Node3D
## Tableau de bord vivant : compteur et ecran GPS dessines en direct, poses sur ceux du modele. Rien n'est calcule quand la camera est dehors.
## c : centre, n : normale vers le conducteur, l et h : taille en metres, st : style (num, aig), t : teinte
const CPT := {
	rs5 = {c = Vector3(-0.3702, 0.9216, -0.6575), n = Vector3(-0.001, 0.531, 0.847), l = 0.285, h = 0.103, st = "num", t = Color(1.0, 0.16, 0.14), rmax = 8, vmax = 300},
	golfr = {c = Vector3(-0.3484, 0.9451, -0.5566), n = Vector3(0.0, 0.139, 0.99), l = 0.2402, h = 0.1025, st = "num", t = Color(0.20, 0.55, 1.0), rmax = 8, vmax = 300},
	p208 = {c = Vector3(-0.3965, 0.9640, -0.5412), n = Vector3(0.0, 0.13, 0.992), l = 0.288, h = 0.124, st = "num", t = Color(0.10, 0.85, 0.90), rmax = 7, vmax = 240},
	clio5 = {c = Vector3(-0.375, 0.9500, -0.5264), n = Vector3(0.0, 0.13, 0.991), l = 0.292, h = 0.120, st = "num", t = Color(1.0, 0.62, 0.15), rmax = 7, vmax = 240},
	symbol = {c = Vector3(-0.4150, 1.0150, -0.8350), n = Vector3(0.0, 0.25, 0.968), l = 0.300, h = 0.102, st = "aig", t = Color(1.0, 0.42, 0.10), rmax = 7, vmax = 200},
	golf2 = {c = Vector3(-0.3246, 0.9060, -0.5310), n = Vector3(0.0, 0.149, 0.989), l = 0.2674, h = 0.1100, st = "aig", t = Color(1.0, 0.78, 0.12), rmax = 7, vmax = 220}}
const GPS := {
	rs5 = {c = Vector3(0.0113, 0.9559, -0.5860), n = Vector3(0.0, 0.0, 1.0), l = 0.2200, h = 0.1046}, golfr = {c = Vector3(0.0008, 0.9827, -0.4712), n = Vector3(-0.204, 0.139, 0.969), l = 0.2852, h = 0.1774},
	p208 = {c = Vector3(0.010, 1.008, -0.520), n = Vector3(-0.16, 0.12, 0.98), l = 0.220, h = 0.120, cadre = true},
	clio5 = {c = Vector3(-0.030, 0.962, -0.470), n = Vector3(-0.16, 0.13, 0.978), l = 0.140, h = 0.185, cadre = true},
	symbol = {c = Vector3(0.030, 1.018, -0.800), n = Vector3(-0.18, 0.14, 0.974), l = 0.190, h = 0.108, cadre = true}}
const FONTE := "res://assets/Tajawal-Bold.ttf"
var a: Auto; var g: Node = null; var cp: SubViewport; var ec: SubViewport; var dc: Cadran; var de: Carte2; var tt := 0.0; var m: Array = []; var trajet := 0.0
func _init(au: Auto) -> void:
	a = au; var nv := Auto.cabine(a.k)
	if CPT.has(a.k): var q: Dictionary = _pose(CPT[a.k], nv.get("cpt")); dc = Cadran.new(); dc.q = q; dc.a = a; dc.tb = self; cp = _vue(dc, 768, q); _plaque(cp, q)
	if nv.get("gps", 1) != null and GPS.has(a.k) and GPS[a.k].l > 0.0: var q: Dictionary = _pose(GPS[a.k], nv.get("gps")); de = Carte2.new(); de.a = a; de.tb = self; ec = _vue(de, 512 if q.l > q.h else 340, q); _plaque(ec, q)
## place des ecrans dans un habitacle greffe : [centre, normale, largeur, hauteur]
func _pose(q: Dictionary, n) -> Dictionary:
	if not n is Array: return q
	var o := q.duplicate(); o.c = Vector3(n[0], n[1], n[2]); o.n = Vector3(n[3], n[4], n[5]); o.l = float(n[6]); o.h = float(n[7]); o.erase("cadre"); return o
func _vue(c: Control, w: int, q: Dictionary) -> SubViewport:
	var v := SubViewport.new(); v.size = Vector2i(w, roundi(w * float(q.h) / float(q.l))); v.disable_3d = true; v.transparent_bg = false; v.render_target_update_mode = SubViewport.UPDATE_ONCE; v.msaa_2d = Viewport.MSAA_4X; c.size = Vector2(v.size); v.add_child(c); add_child(v); return v
func _plaque(v: SubViewport, q: Dictionary) -> void:
	var n: Vector3 = (q.n as Vector3).normalized(); var x := Vector3.UP.cross(n).normalized(); var T := Transform3D(Basis(x, n.cross(x), n), q.c)
	if q.get("cadre", false):      # tablette : coque noire et bord brillant derriere l'ecran
		var bo := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(float(q.l) + 0.012, float(q.h) + 0.014, 0.010); bo.mesh = b; var nm := StandardMaterial3D.new(); nm.albedo_color = Color(0.012, 0.012, 0.014); nm.roughness = 0.12; bo.material_override = nm; bo.transform = T * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.0060)); bo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(bo)
	var mi := MeshInstance3D.new(); var p := QuadMesh.new(); p.size = Vector2(q.l, q.h); mi.mesh = p; var mt := ShaderMaterial.new(); mt.shader = load("res://shaders/ecran.gdshader"); mt.set_shader_parameter("img", v.get_texture()); mi.material_override = mt; mi.transform = T; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi); m.append(mt)
func tick(dt: float, vu: bool) -> void:
	trajet += absf(a.b.v) * dt / 1000.0; tt -= dt; if not vu or tt > 0.0: return
	tt = 0.033; var k := lerpf(1.0, 0.42, clampf(a.b.nuit, 0.0, 1.0)); for z: ShaderMaterial in m: z.set_shader_parameter("force", k)
	if dc != null: dc.avance(); dc.queue_redraw(); cp.render_target_update_mode = SubViewport.UPDATE_ONCE
	if de != null: de.queue_redraw(); ec.render_target_update_mode = SubViewport.UPDATE_ONCE

class Cadran extends Control:
	var q: Dictionary; var a: Auto; var tb: Tableau; var f: Font = load(FONTE); var vr := 0.0; var vv := 0.0
	func avance() -> void: var z: bool = a.b.sec or a.b.deg != null and a.b.deg.mort; vr = lerpf(vr, 0.0 if z else clampf(a.b.rpm * 0.86 + 0.02, 0.0, 1.0), 0.45); vv = lerpf(vv, absf(a.b.v) * 3.6, 0.5)
	func tx(p: Vector2, s: String, t: float, c: Color, al := 1) -> void: var w := f.get_string_size(s, 0, -1, roundi(t)).x; draw_string(f, p + Vector2(-w * 0.5 if al == 1 else -w if al == 2 else 0.0, t * 0.34), s, 0, -1, roundi(t), c)
	func arc(c: Vector2, r: float, a0: float, a1: float, e: float, col: Color) -> void: draw_arc(c, r, a0, a1, 64, col, e, true)
	func essence() -> float: return tb.g.hud._plein_k() if tb.g != null else 0.7
	func _draw() -> void:
		var S := size; draw_rect(Rect2(Vector2.ZERO, S), Color(0.006, 0.007, 0.010)); if q.st == "num": _num(S)
		else: _aig(S)
		_temoins(S)
	func _jauge(c: Vector2, r: float, k: float, n: int, rouge: float, pas: int, t: float, ai: Color) -> void:      # cadran a aiguille, de 7 h 30 a 4 h 30
		var A0 := PI * 0.75; var A1 := PI * 2.25; arc(c, r, A0, A1, r * 0.022, Color(0.55, 0.58, 0.62)); if rouge < 1.0: arc(c, r * 0.97, lerpf(A0, A1, rouge), A1, r * 0.07, Color(0.85, 0.08, 0.06))
		for i in n * 2 + 1:
			var an := lerpf(A0, A1, i / float(n * 2)); var d := Vector2(cos(an), sin(an)); var gr := i % 2 == 0; draw_line(c + d * r * (0.84 if gr else 0.90), c + d * r * 0.97, Color(0.92, 0.93, 0.95) if i / float(n * 2) < rouge else Color(1.0, 0.25, 0.2), r * (0.030 if gr else 0.016), true)
			if gr and (i / 2) % maxi(1, pas) == 0: tx(c + d * r * 0.67, str(int(i / 2 * t)), r * 0.19, Color(0.95, 0.96, 0.98))
		var an2 := lerpf(A0, A1, clampf(k, 0.0, 1.02)); var d2 := Vector2(cos(an2), sin(an2)); var nn := Vector2(-d2.y, d2.x) * r * 0.035; draw_colored_polygon(PackedVector2Array([c + d2 * r * 0.88, c - d2 * r * 0.16 + nn, c - d2 * r * 0.16 - nn]), ai); draw_circle(c, r * 0.11, Color(0.05, 0.05, 0.055), true, -1.0, true); draw_circle(c, r * 0.11, Color(0.35, 0.36, 0.38), false, r * 0.014, true)
	func _num(S: Vector2) -> void:
		var h := S.y; var t: Color = q.t; var r := h * 0.40; var cl := Vector2(S.x * 0.19, h * 0.52); var cr := Vector2(S.x * 0.81, h * 0.52); var A0 := PI * 0.75; var A1 := PI * 2.25
		for z in [[cl, vr, 0.83], [cr, clampf(vv / float(q.vmax), 0.0, 1.0), 1.1]]:      # deux anneaux lumineux
			arc(z[0], r, A0, A1, r * 0.10, Color(0.10, 0.115, 0.14)); var e := lerpf(A0, A1, maxf(z[1], 0.004)); var co: Color = t if z[1] < z[2] else Color(1.0, 0.12, 0.08); arc(z[0], r, A0, e, r * 0.10, co); arc(z[0], r * 1.09, A0, e, r * 0.035, Color(co, 0.35)); var d := Vector2(cos(e), sin(e)); draw_line(z[0] + d * r * 0.72, z[0] + d * r * 1.07, Color.WHITE, r * 0.035, true)
		for i in int(q.rmax) + 1: var an := lerpf(A0, A1, i / float(q.rmax)); tx(cl + Vector2(cos(an), sin(an)) * r * 0.74, str(i), r * 0.17, Color(0.80, 0.83, 0.88) if i < int(q.rmax) - 1 else Color(1.0, 0.35, 0.3))
		for i in 7: var an := lerpf(A0, A1, i / 6.0); tx(cr + Vector2(cos(an), sin(an)) * r * 0.72, str(int(q.vmax) / 6 * i), r * 0.135, Color(0.80, 0.83, 0.88))
		tx(cl + Vector2(0, r * 0.02), _rapport(), r * 0.52, Color.WHITE); tx(cl + Vector2(0, r * 0.62), "x1000", r * 0.13, Color(0.55, 0.60, 0.68))
		var fu := essence(); tx(cr + Vector2(0, -r * 0.06), "%d" % roundi(fu * float(a.D.res)), r * 0.38, Color.WHITE if fu > 0.15 else Color(1.0, 0.55, 0.1)); tx(cr + Vector2(0, r * 0.26), "L", r * 0.17, Color(0.60, 0.65, 0.72)); var wb := r * 0.72; draw_rect(Rect2(cr + Vector2(-wb * 0.5, r * 0.52), Vector2(wb, r * 0.085)), Color(0.12, 0.135, 0.16)); draw_rect(Rect2(cr + Vector2(-wb * 0.5, r * 0.52), Vector2(wb * fu, r * 0.085)), t if fu > 0.15 else Color(1.0, 0.45, 0.1))
		var c := Vector2(S.x * 0.5, h * 0.45); tx(c, str(roundi(vv)), h * 0.40, Color.WHITE); tx(c + Vector2(0, h * 0.25), "km/h", h * 0.085, Color(0.62, 0.67, 0.74)); draw_line(Vector2(S.x * 0.38, h * 0.83), Vector2(S.x * 0.62, h * 0.83), Color(t, 0.55), h * 0.008, true); tx(Vector2(S.x * 0.5, h * 0.91), "%.1f km" % tb.trajet, h * 0.075, Color(0.70, 0.74, 0.80))
		if tb.g != null:
			if tb.g.temps != null: tx(Vector2(S.x * 0.395, h * 0.10), tb.g.temps.texte(), h * 0.085, Color(0.82, 0.85, 0.90))
			if tb.g.garde != null: var l: int = tb.g.garde.lim_now; var p := Vector2(S.x * 0.615, h * 0.115); var de_: bool = vv > l + 4.0; draw_circle(p, h * 0.088, Color(0.86, 0.06, 0.05), true, -1.0, true); draw_circle(p, h * 0.064, Color.WHITE if not de_ or fposmod(Time.get_ticks_msec() * 0.002, 1.0) < 0.5 else Color(1.0, 0.75, 0.7), true, -1.0, true); tx(p, str(l), h * 0.075, Color(0.02, 0.02, 0.03))
	func _rapport() -> String: return "R" if a.ar else "P" if a.hb > 0.5 and absf(a.b.v) < 0.5 else "N" if absf(a.b.v) < 0.3 and a.b.thr < 0.05 else str(a.rap)
	func _aig(S: Vector2) -> void:
		var h := S.y; var r := minf(h * 0.455, S.x * 0.20); var y := h * 0.52; _jauge(Vector2(S.x * 0.235, y), r, vr, int(q.rmax), 0.86, 1, 10.0, q.t); _jauge(Vector2(S.x * 0.765, y), r, vv / float(q.vmax), int(q.vmax) / 20, 1.1, 2, 20.0, q.t); tx(Vector2(S.x * 0.235, y + r * 0.45), "1/min x100", r * 0.13, Color(0.65, 0.68, 0.72)); tx(Vector2(S.x * 0.765, y + r * 0.45), "km/h", r * 0.15, Color(0.65, 0.68, 0.72))
		var c := Vector2(S.x * 0.5, h * 0.40); var rr := r * 0.42; var fu := essence(); arc(c, rr, PI * 1.05, PI * 1.95, rr * 0.07, Color(0.60, 0.63, 0.67)); arc(c, rr, PI * 1.05, PI * 1.19, rr * 0.13, Color(0.9, 0.15, 0.1)); var an := lerpf(PI * 1.05, PI * 1.95, fu); draw_line(c, c + Vector2(cos(an), sin(an)) * rr * 0.95, q.t, rr * 0.08, true); tx(c + Vector2(-rr * 0.95, rr * 0.28), "0", rr * 0.34, Color(0.9, 0.9, 0.92)); tx(c + Vector2(rr * 0.95, rr * 0.28), "1", rr * 0.34, Color(0.9, 0.9, 0.92))
		draw_rect(Rect2(S.x * 0.425, h * 0.60, S.x * 0.15, h * 0.26), Color(0.16, 0.15, 0.09)); tx(Vector2(S.x * 0.5, h * 0.675), "%05.1f" % tb.trajet, h * 0.11, Color(1.0, 0.78, 0.35)); tx(Vector2(S.x * 0.5, h * 0.79), tb.g.temps.texte() if tb.g != null and tb.g.temps != null else "12:00", h * 0.09, Color(1.0, 0.78, 0.35))
	func _fleche(c: Vector2, r: float, s: float, on: bool) -> void: draw_colored_polygon(PackedVector2Array([c + Vector2(s * r, 0), c + Vector2(0, -r * 0.8), c + Vector2(0, -r * 0.35), c + Vector2(-s * r * 0.8, -r * 0.35), c + Vector2(-s * r * 0.8, r * 0.35), c + Vector2(0, r * 0.35), c + Vector2(0, r * 0.8)]), Color(0.10, 0.95, 0.25) if on else Color(0.05, 0.09, 0.06))
	func _temoins(S: Vector2) -> void:
		var h := S.y; var bl := fposmod(Time.get_ticks_msec() * 0.00145, 1.0) < 0.55; var num: bool = q.st == "num"; var y := h * 0.10 if num else h * 0.085; var r := h * 0.055; _fleche(Vector2(S.x * (0.335 if num else 0.43), y), r, -1.0, a.clig == 1 and bl); _fleche(Vector2(S.x * (0.68 if num else 0.57), y), r, 1.0, a.clig == 2 and bl)
		var L := []; if a.hb > 0.3: L.append(["P", Color(1.0, 0.12, 0.08)])
		if a.b.nuit > 0.05: L.append(["ph", Color(0.15, 0.9, 0.3)])
		if a.b.deg != null and a.b.deg.g("moteur") > 0.25: L.append(["!", Color(1.0, 0.62, 0.08)])
		if essence() < 0.12: L.append(["E", Color(1.0, 0.62, 0.08)])
		if absf(a.b.slip) > 0.10 and a.gl < 0.1: L.append(["~", Color(1.0, 0.62, 0.08)])
		var x := S.x * 0.5 - (L.size() - 1) * h * 0.075; var yy := h * 0.76 if num else h * 0.945
		for z in L:
			var p := Vector2(x, yy); if z[0] == "ph": for i in 3: draw_line(p + Vector2(-h * 0.045, (i - 1) * h * 0.026), p + Vector2(-h * 0.010, (i - 1) * h * 0.026 - h * 0.008), z[1], h * 0.010, true)
			if z[0] == "ph": draw_circle(p + Vector2(h * 0.016, 0), h * 0.030, z[1], true, -1.0, true)
			else: draw_circle(p, h * 0.042, z[1], false, h * 0.010, true); tx(p, z[0], h * 0.062, z[1])
			x += h * 0.15

class Carte2 extends Control:      # navigation : le plan du jeu, cap en haut
	var a: Auto; var tb: Tableau; var f: Font = load(FONTE)
	func tx(p: Vector2, s: String, t: float, c: Color, al := 1) -> void: var w := f.get_string_size(s, 0, -1, roundi(t)).x; draw_string(f, p + Vector2(-w * 0.5 if al == 1 else -w if al == 2 else 0.0, t * 0.34), s, 0, -1, roundi(t), c)
	func _draw() -> void:
		var S := size; draw_rect(Rect2(Vector2.ZERO, S), Color(0.012, 0.018, 0.030)); var g: Node = tb.g; if g == null: return
		var hd_: Node = g.hud; var b: Bike = a.b; var ph := S.y * 0.17 if S.x > S.y else S.y * 0.13; var c := Vector2(S.x * 0.5, (S.y - ph) * 0.66); var o := Vector2(b.position.x, b.position.z); var sc := S.x / lerpf(210.0, 420.0, clampf(absf(b.v) / 24.0, 0.0, 1.0)); var R := Transform2D(b.yaw, Vector2.ZERO); var Ri := R.affine_inverse()
		var P := PackedVector2Array([Vector2.ZERO, Vector2(S.x, 0), S, Vector2(0, S.y)]); var V := PackedVector2Array(); for p in P: V.append(hd_._uvp(o + Ri * (p - c) / sc))
		draw_polygon(P, PackedColorArray([Color(1.35, 1.35, 1.35)]), V, hd_.plan); var rt: PackedVector3Array = g.route; var L := PackedVector2Array(); for i in range(g.r_i, mini(rt.size(), g.r_i + 90)): L.append(c + R * ((Vector2(rt[i].x, rt[i].z) - o) * sc))
		if L.size() > 1: draw_polyline(L, Color(0.10, 0.45, 1.0, 0.45), S.x * 0.034, true); draw_polyline(L, Color(0.35, 0.72, 1.0), S.x * 0.016, true)
		var k := S.x / 512.0 if S.x > S.y else S.x / 330.0; draw_circle(c, 26.0 * k, Color(0.25, 0.6, 1.0, 0.25), true, -1.0, true); draw_colored_polygon(Transform2D(0.0, Vector2(k, k) * 1.35, 0.0, c) * PackedVector2Array([Vector2(0, -14), Vector2(10, 11), Vector2(0, 5), Vector2(-10, 11)]), Color.WHITE)
		draw_rect(Rect2(0, S.y - ph, S.x, ph), Color(0.02, 0.026, 0.040, 0.94)); draw_line(Vector2(0, S.y - ph), Vector2(S.x, S.y - ph), Color(0.25, 0.6, 1.0, 0.7), 2.0 * k); var y := S.y - ph * 0.5; var t := 25.0 * k
		if g.temps != null: tx(Vector2(14.0 * k, y), g.temps.texte(), t, Color.WHITE, 0)
		if g.zone != null: tx(Vector2(S.x - 14.0 * k, y), str(g.zone.name), t, Color(0.80, 0.86, 0.95), 2)
		if L.size() > 1 and S.x > S.y: tx(Vector2(S.x * 0.5, y), ("%d m" % (int(g.route_left / 10.0) * 10)) if g.route_left < 1000.0 else "%.1f km" % (g.route_left / 1000.0), t, Color(0.45, 0.78, 1.0))
