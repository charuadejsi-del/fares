class_name Hill
extends Node3D
## Route en lacets jusqu'au Maqam Echahid : trace, talus, murs, esplanade et monument.
const X0 := -258.5          # a l'ouest de cette ligne, le sol est celui de la colline
const HW := 5.0             # demi-largeur roulable
const SWK := 1.6            # trottoir
const SH := 16.5            # bord exterieur du talus construit avec la route
const EC := Vector2(-562.0, 100.0)
const EH := 60.0
const ER := 40.0
const MR := 21.0
const MH := 92.0
var city: City
var pts := PackedVector3Array()
var arc := PackedFloat32Array()
var tan := PackedVector3Array()
var off_l := PackedFloat32Array()
var off_r := PackedFloat32Array()
var bb := Rect2()
var total := 0.0
var chunks: Array = []
var exit_i := 0             # dernier point de la route avant l'esplanade
var _last := 0
var rng := RandomNumberGenerator.new()

func setup(c: City) -> void:
	city = c; rng.seed = 31
	var ctrl := [Vector2(-258.5, 42), Vector2(-272, 42), Vector2(-300, 42), Vector2(-328, 48), Vector2(-350, 82), Vector2(-360, 140), Vector2(-365, 195),
		Vector2(-372, 216), Vector2(-388, 222), Vector2(-404, 216), Vector2(-411, 198), Vector2(-415, 150), Vector2(-421, 80), Vector2(-429, 10), Vector2(-436, -38),
		Vector2(-443, -60), Vector2(-458, -66), Vector2(-473, -60), Vector2(-480, -42), Vector2(-486, 0), Vector2(-497, 45), Vector2(-512, 80), Vector2(-524, 96), Vector2(-534, 100)]
	var flat := PackedVector2Array()
	for i in ctrl.size() - 1:
		var p0: Vector2 = ctrl[maxi(i - 1, 0)]; var p1: Vector2 = ctrl[i]; var p2: Vector2 = ctrl[i + 1]; var p3: Vector2 = ctrl[mini(i + 2, ctrl.size() - 1)]
		var n := maxi(2, ceili(p1.distance_to(p2) / 3.0))
		for k in n: flat.append(p1.cubic_interpolate(p2, p0, p3, float(k) / n))
	flat.append(ctrl[-1])
	var s := 0.0
	for i in flat.size():
		if i > 0: s += flat[i].distance_to(flat[i - 1])
		arc.append(s)
	total = s
	var raw := PackedFloat32Array(); var s0 := 44.0; var s1 := total - 54.0
	for i in flat.size(): raw.append(EH * clampf((arc[i] - s0) / (s1 - s0), 0.0, 1.0))
	for i in flat.size():
		var acc := 0.0
		for k in range(-6, 7): acc += raw[clampi(i + k, 0, flat.size() - 1)]
		pts.append(Vector3(flat[i].x, acc / 13.0, flat[i].y))
	for i in pts.size():
		var a := pts[maxi(i - 1, 0)]; var b := pts[mini(i + 1, pts.size() - 1)]; tan.append(Vector3(b.x - a.x, 0, b.z - a.z).normalized())
	exit_i = pts.size() - 2
	while exit_i > 0 and Vector2(pts[exit_i].x, pts[exit_i].z).distance_to(EC) < ER + 6.0: exit_i -= 1
	bb = Rect2(flat[0], Vector2.ZERO)
	for p in flat: bb = bb.expand(p)
	var a0 := 0
	while a0 < pts.size() - 1:      # groupes de segments, pour accelerer les projections
		var b0 := mini(a0 + 12, pts.size() - 1); var cc := Vector2.ZERO
		for i in range(a0, b0 + 1): cc += Vector2(pts[i].x, pts[i].z)
		cc /= float(b0 - a0 + 1); var rad := 0.0
		for i in range(a0, b0 + 1): rad = maxf(rad, cc.distance_to(Vector2(pts[i].x, pts[i].z)))
		chunks.append([cc, rad, a0, b0 - 1]); a0 = b0
	# talus de chaque cote : mur si la colline monte, parapet si elle descend
	var rl := PackedFloat32Array(); var rr := PackedFloat32Array()
	for i in pts.size():
		var p := pts[i]; var r := right(i)
		for sd in [-1.0, 1.0]:
			var q: Vector2 = Vector2(p.x, p.z) + r * sd * 24.0; var o := clampf(city.base_hill(q.x, q.y) - p.y, -1.0, 5.5)
			if p.x > -292.0: o = 0.0
			if Vector2(p.x, p.z).distance_to(EC) < ER + 14.0: o = -0.3
			if sd < 0.0: rl.append(o)
			else: rr.append(o)
	for i in pts.size():
		var a := 0.0; var b := 0.0
		for k in range(-4, 5):
			var j := clampi(i + k, 0, pts.size() - 1); a += rl[j]; b += rr[j]
		off_l.append(a / 9.0); off_r.append(b / 9.0)

func right(i: int) -> Vector2: return Vector2(-tan[i].z, tan[i].x)
func width(i: int) -> float: return lerpf(6.5, HW, smoothstep(8.0, 30.0, arc[i]))
func off(i: int, sd: float) -> float: return off_l[i] if sd < 0.0 else off_r[i]

## projection sur l'axe : [segment, t, ecart lateral signe, hauteur, distance, droite]
func proj(p: Vector2, local := true) -> Array:
	var best := 0; var bd := 1e18; var bt := 0.0
	if local:
		for i in range(maxi(0, _last - 14), mini(pts.size() - 2, _last + 14) + 1):
			var A := Vector2(pts[i].x, pts[i].z); var e := Vector2(pts[i + 1].x, pts[i + 1].z) - A
			var t := clampf((p - A).dot(e) / e.length_squared(), 0.0, 1.0); var d := p.distance_squared_to(A + e * t)
			if d < bd: bd = d; best = i; bt = t
	if not local or bd > 100.0:
		for ch in chunks:
			var lim: float = sqrt(bd) + ch[1]
			if p.distance_squared_to(ch[0]) > lim * lim: continue
			for i in range(ch[2], ch[3] + 1):
				var A := Vector2(pts[i].x, pts[i].z); var e := Vector2(pts[i + 1].x, pts[i + 1].z) - A
				var t := clampf((p - A).dot(e) / e.length_squared(), 0.0, 1.0); var d := p.distance_squared_to(A + e * t)
				if d < bd: bd = d; best = i; bt = t
	if local: _last = best
	var c := pts[best].lerp(pts[best + 1], bt); var tg := tan[best].lerp(tan[best + 1], bt).normalized(); var r := Vector2(-tg.z, tg.x)
	return [best, bt, (p - Vector2(c.x, c.z)).dot(r), c.y, sqrt(bd), r]

func height(p: Vector2) -> float:
	if p.distance_squared_to(EC) < (ER + 5.0) * (ER + 5.0): return EH
	return proj(p)[3]

## repousse la moto dans la chaussee ou sur l'esplanade : [normale, penetration] ou []
func push(p: Vector2) -> Array:
	var de := p.distance_to(EC)
	if de < ER - 0.6: return []
	var q := proj(p); var lim: float = width(q[0]) - 0.45; var lat: float = q[2]
	if absf(lat) <= lim: return []
	if de < ER + 8.0 and de - (ER - 0.6) < absf(lat) - lim: return [(EC - p).normalized(), de - (ER - 0.6)]
	var r: Vector2 = q[5]
	return [-r * signf(lat), absf(lat) - lim]

## aplanissement du relief autour de la route : (poids, hauteur cible)
func flat(x: float, z: float) -> Vector2:
	var p := Vector2(x, z); var w := 0.0; var h := 0.0
	if bb.grow(SH + 30.0).has_point(p):
		var q := proj(p, false); var i: int = q[0]; var sd := signf(q[2])
		w = 1.0 - smoothstep(SH - 0.5, SH + 26.0, q[4]); h = q[3] + lerpf(off(i, sd), off(i + 1, sd), q[1]) - 0.25
		if q[4] < 13.5 and Vector2(pts[i].x, pts[i].z).distance_to(EC) < ER + 24.0: h = minf(h, q[3] - 0.35)      # jamais au-dessus de la chaussee pres de la place
	var we := 1.0 - smoothstep(ER + 8.0, ER + 26.0, p.distance_to(EC))
	if we > w: w = we; h = EH - 0.3
	return Vector2(w, h)

## vrai si le point est sous la route, ses talus ou l'esplanade
func inner(x: float, z: float, margin := 0.0) -> bool:
	var p := Vector2(x, z)
	if p.distance_to(EC) < ER + 5.5 + margin: return true
	if not bb.grow(SH + 2.0 + margin).has_point(p): return false
	var q := proj(p, false); var i: int = q[0]
	if margin == 0.0 and minf(Vector2(pts[i].x, pts[i].z).distance_to(EC), Vector2(pts[i + 1].x, pts[i + 1].z).distance_to(EC)) < ER + 15.5: return false
	return q[4] < SH - 0.6 + margin

# ---------------------------------------------------------------- construction
func _strip(g: Geo, mat, ai: Vector3, bi: Vector3, aj: Vector3, bj: Vector3, sd: float, uv: Rect2, col := Color.WHITE) -> void:
	# bande horizontale : a = bord interieur, b = bord exterieur
	if sd > 0.0: g.quad(mat, ai, bi, bj, aj, uv, col)
	else: g.quad(mat, bi, ai, aj, bj, uv, col)

func _face(g: Geo, mat, bi: Vector3, bj: Vector3, ti: Vector3, tj: Vector3, sd: float, ui: float, uj: float, vh: float, col := Color.WHITE) -> void:
	# face verticale tournee vers la chaussee
	if sd > 0.0: g.quad(mat, bj, bi, ti, tj, Rect2(uj, 0, ui - uj, vh), col)
	else: g.quad(mat, bi, bj, tj, ti, Rect2(ui, 0, uj - ui, vh), col)

func _setuv(g: Geo, mat, a: Array) -> void:      # remplace les UV du dernier quadrilatere (bas-gauche, bas-droite, haut-droite, haut-gauche)
	var u: PackedVector2Array = g.s[mat].u; for k in 4: u[u.size() - 4 + k] = a[k]
	g.s[mat].u = u
func _uv2(g: Geo, mat, a: Array) -> void:
	var u: PackedVector2Array = g.s[mat].w; for k in 4: u[u.size() - 4 + k] = a[k]
	g.s[mat].w = u
func _uv(g: Geo, mat, sd: float, ai: float, aj: float, v0: float, v1: float) -> void:
	_setuv(g, mat, [Vector2(aj, v0), Vector2(ai, v0), Vector2(ai, v1), Vector2(aj, v1)] if sd > 0.0 else [Vector2(ai, v0), Vector2(aj, v0), Vector2(aj, v1), Vector2(ai, v1)])

func build() -> void:
	var n := pts.size(); var a := 0
	while arc[a] < 24.0: a += 1
	while a < n - 1:
		var b := mini(a + 40, n - 1); var fg := Geo.new(); var sg := Geo.new()
		for i in range(a, b): _segment(fg, sg, i)
		if not fg.s.is_empty(): fg.node(self, false)
		if not sg.s.is_empty(): sg.node(self, true)
		a = b
	_esplanade(); _decor(); _wear()

func _segment(g: Geo, sg: Geo, i: int) -> void:
	var M := city.M; var j := i + 1; var up := Vector3.UP
	var pi := pts[i]; var pj := pts[j]; var ri := Vector3(right(i).x, 0, right(i).y); var rj := Vector3(right(j).x, 0, right(j).y)
	var wi := width(i); var wj := width(j); var dei := Vector2(pi.x, pi.z).distance_to(EC); var dej := Vector2(pj.x, pj.z).distance_to(EC)
	if maxf(dei, dej) < ER + 4.0: return
	var k := 0.46
	g.quad(M.road, pi - ri * wi, pi + ri * wi, pj + rj * wj, pj - rj * wj, Rect2(0, arc[j] * k, wi * 2.0 * k, (arc[i] - arc[j]) * k)); _uv2(g, M.road, [Vector2(-wi, wi), Vector2(wi, wi), Vector2(wj, wj), Vector2(-wj, wj)])
	var lift := up * 0.022
	if i % 2 == 0 and arc[i] > 30.0: g.quad(M.mark, pi - ri * 0.07 + lift, pi + ri * 0.07 + lift, pj + rj * 0.07 + lift, pj - rj * 0.07 + lift, Rect2(0, 0, 0.1, 1.5), Color(0.60, 0.59, 0.55))
	for sd in [-1.0, 1.0]:
		var e := 0.38
		_strip(g, M.mark, pi + ri * sd * (wi - e - 0.12) + lift, pi + ri * sd * (wi - e) + lift, pj + rj * sd * (wj - e - 0.12) + lift, pj + rj * sd * (wj - e) + lift, sd, Rect2(0, 0, 0.1, 1.5), Color(0.60, 0.59, 0.55))
		if minf(dei, dej) < ER + 5.0: continue
		var oi := off(i, sd); var oj := off(j, sd); var cu := up * City.CURB
		var e0 = pi + ri * sd * wi; var e1 = pj + rj * sd * wj
		var s0 = pi + ri * sd * (wi + SWK) + cu; var s1 = pj + rj * sd * (wj + SWK) + cu
		_face(g, M.curb, e0, e1, e0 + cu, e1 + cu, sd, arc[i], arc[j], 1.0); _uv(g, M.curb, sd, arc[i], arc[j], 0.0, 0.16)
		if sd > 0.0: g.quad(M.curb, e0 + cu, e0 + cu + ri * 0.25, e1 + cu + rj * 0.25, e1 + cu)
		else: g.quad(M.curb, e0 + cu - ri * 0.25, e0 + cu, e1 + cu, e1 + cu - rj * 0.25)
		var qv := [Vector2(arc[i], 0.16), Vector2(arc[i], 0.41), Vector2(arc[j], 0.41), Vector2(arc[j], 0.16)] if sd > 0.0 else [Vector2(arc[i], 0.41), Vector2(arc[i], 0.16), Vector2(arc[j], 0.16), Vector2(arc[j], 0.41)]
		_setuv(g, M.curb, qv)
		_strip(g, M.walk, e0 + cu + ri * sd * 0.25, s0, e1 + cu + rj * sd * 0.25, s1, sd, Rect2(0, arc[j] * 0.3, 0.42, (arc[i] - arc[j]) * 0.3))
		var ti = pi + ri * sd * (wi + SWK) + up * maxf(oi, City.CURB); var tj = pj + rj * sd * (wj + SWK) + up * maxf(oj, City.CURB)
		if maxf(oi, oj) > 0.22:
			_face(sg, M.wall, s0, s1, ti, tj, sd, 0.0, 1.0, 1.0, Color(0.70, 0.695, 0.69)); var hi: float = ti.y - s0.y; var hj: float = tj.y - s1.y
			# UV en metres : les assises suivent le couronnement, le pied est coupe par le trottoir
			_setuv(sg, M.wall, [Vector2(arc[j], hj), Vector2(arc[i], hi), Vector2(arc[i], 0), Vector2(arc[j], 0)] if sd > 0.0 else [Vector2(arc[i], hi), Vector2(arc[j], hj), Vector2(arc[j], 0), Vector2(arc[i], 0)])
			_uv2(sg, M.wall, [Vector2(0, 0), Vector2(0, 0), Vector2(hi, 0), Vector2(hj, 0)] if sd > 0.0 else [Vector2(0, 0), Vector2(0, 0), Vector2(hj, 0), Vector2(hi, 0)])
			# couronnement : dalle en debord, chant, dessous dans l'ombre
			var cs := Color(0.60, 0.555, 0.48); var c0 = ti - ri * sd * 0.07; var c1 = tj - rj * sd * 0.07; var ch := up * 0.13
			_face(sg, M.plaster, c0 - up * 0.02, c1 - up * 0.02, c0 + ch, c1 + ch, sd, arc[i] * 0.35, arc[j] * 0.35, 0.05, cs)
			_strip(sg, M.plaster, c0 + ch, ti + ri * sd * 0.42 + ch, c1 + ch, tj + rj * sd * 0.42 + ch, sd, Rect2(arc[i] * 0.35, 0, (arc[j] - arc[i]) * 0.35, 0.2), cs * 1.05)
			_face(sg, M.paint, ti - up * 0.10 - ri * sd * 0.012, tj - up * 0.10 - rj * sd * 0.012, c0 - up * 0.02, c1 - up * 0.02, sd, 0, 1, 1, Color(0.16, 0.13, 0.10))
		if minf(oi, oj) < 0.55 and pi.x < -284.0:
			var h := up * 1.0; var q0 = s0 - ri * sd * 0.12; var q1 = s1 - rj * sd * 0.12
			sg.quad(M.rail, q0, q1, q1 + h, q0 + h, Rect2(arc[i] / 2.0, 0, (arc[j] - arc[i]) / 2.0, 1))
		if minf(dei, dej) > ER + 12.0 and pi.x < -284.0:
			var ou = pi + ri * sd * SH + up * (oi - 0.5); var ov = pj + rj * sd * SH + up * (oj - 0.5)
			_strip(g, M.ground, ti, ou, tj, ov, sd, Rect2(arc[i] * 0.12, 0, (arc[j] - arc[i]) * 0.12, 1.2), Color(0.86, 0.9, 0.78))

func _ring_pts(c: Vector3, r: float, n: int) -> PackedVector3Array:
	var o := PackedVector3Array()
	for i in n: o.append(c + Vector3(cos(TAU * i / n), 0, sin(TAU * i / n)) * r)
	return o

func _esplanade() -> void:
	var M := city.M; var c := Vector3(EC.x, EH, EC.y); var g := Geo.new(); var stone := Color(0.72, 0.69, 0.63)
	var c1 := c + Vector3.UP * 0.015
	g.grid(M.walk, [_ring_pts(c1, 0.05, 48), _ring_pts(c1, 18.0, 48), _ring_pts(c1, ER + 6.0, 48)], Color(1.05, 1.03, 0.98), Vector2.ONE, true, 0.3)
	g.grid(M.ground, [_ring_pts(c + Vector3.DOWN * 0.07, ER + 5.9, 48), _ring_pts(c + Vector3.DOWN * 0.8, ER + 13.0, 48)], Color(0.86, 0.9, 0.78), Vector2.ONE, true, 0.12)
	g.node(self, false)
	# monument : socle, trois palmes de beton, tourelle
	var m := Geo.new(); var conc := Color(0.57, 0.54, 0.48)
	for k in 3: m.tube(M.plaster, c + Vector3.UP * (k * 0.5 - 0.05), c + Vector3.UP * (k * 0.5 + 0.5), MR - k * 1.6, MR - k * 1.6, 40, stone, Vector2(18, 0.2))
	# les trois palmes : modele du monument
	var sc: Node = (load("res://models/maqam_%d.glb" % (0 if Gfx.PC else 1)) as PackedScene).instantiate(); var mq := MeshInstance3D.new()
	for q in [sc] + sc.find_children("*", "MeshInstance3D", true, false): if q is MeshInstance3D: mq.mesh = q.mesh
	sc.free(); var cm := StandardMaterial3D.new(); cm.albedo_texture = City.tx("plaster"); cm.normal_enabled = true; cm.normal_texture = City.tx("plaster_n"); cm.normal_scale = 0.8; cm.uv1_triplanar = true; cm.uv1_world_triplanar = true; cm.uv1_scale = Vector3.ONE * 0.12; cm.albedo_color = Color(0.86, 0.83, 0.77); cm.roughness = 0.88
	mq.material_override = cm; mq.position = c + Vector3.UP * 1.3; mq.scale = Vector3(1.0, 1.12, 1.0); mq.rotation.y = 0.3; add_child(mq)
	if Gfx.PC:      # projecteurs au pied des palmes, la nuit
		for k in 3:
			var an := TAU * k / 3.0 + 0.9; var l := SpotLight3D.new(); l.position = c + Vector3(cos(an) * 24.0, 1.0, sin(an) * 24.0); l.spot_range = 95.0; l.spot_angle = 34.0; l.spot_attenuation = 0.55; l.light_color = Color(1.0, 0.86, 0.66); l.light_energy = 0.0; l.visible = false; l.set_meta("e", 26.0); add_child(l)
			l.transform = l.transform.looking_at(c + Vector3(0, 38, 0), Vector3.UP); city.st_lights.append(l)
	m.node(self, true)
	city.circles.append(Vector3(EC.x, EC.y, MR))
	# balustrade, lampadaires, palmiers, voitures garees
	var b := Geo.new(); var nseg := 120; var rr := ER + 1.6; var ie := pts.size() - 2
	while ie > 0 and Vector2(pts[ie].x, pts[ie].z).distance_to(EC) < rr: ie -= 1
	var ga := atan2(pts[ie].z - EC.y, pts[ie].x - EC.x)      # direction par laquelle la route arrive
	for i in nseg:
		var a0 := TAU * i / nseg; var a1 := TAU * (i + 1) / nseg
		if absf(wrapf((a0 + a1) * 0.5 - ga, -PI, PI)) < 0.185: continue      # entree de la route
		var p0 := c + Vector3(cos(a0), 0, sin(a0)) * rr; var p1 := c + Vector3(cos(a1), 0, sin(a1)) * rr; var up := Vector3.UP
		b.quad(M.plaster, p1, p0, p0 + up * 0.32, p1 + up * 0.32, Rect2(0, 0, 0.6, 0.1), stone); b.quad(M.plaster, p0, p1, p1 + up * 0.32, p0 + up * 0.32, Rect2(0, 0, 0.6, 0.1), stone)
		b.quad(M.rail, p1 + up * 0.3, p0 + up * 0.3, p0 + up * 1.28, p1 + up * 1.28, Rect2(0, 0, 1, 1))
		if i % 6 == 0: b.box(M.plaster, p0 + up * 0.75, Vector3(0.5, 1.5, 0.5), stone, 0.4, -a0)
	b.node(self, true)
	for i in 12:
		var an := TAU * (i + 0.5) / 12.0
		if absf(wrapf(an - ga, -PI, PI)) < 0.24: continue
		var dir := Vector3(cos(an), 0, sin(an)); var p := c + dir * (ER + 0.7)
		city.hill_lamps.append(Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.z)), p))
		city.hill_pools.append(Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.z)), p + Vector3.UP * 0.04))
		if i % 2 == 0: city.palms.append(c + Vector3(cos(an + 0.26), 0, sin(an + 0.26)) * (ER - 1.5))
	for i in 6:
		var an := PI + (i - 2.5) * 0.19; var dir := Vector3(cos(an), 0, sin(an))
		city._park(c + dir * 34.5, atan2(dir.x, dir.z) + (0.0 if i % 2 == 0 else PI))
	city.places.append({name = "مقام الشهيد", pos = c + Vector3(15, 0, 26)})

func _villa(g: Geo, c: Vector3, yaw: float, w: float, d: float, tint: Color) -> void:
	var bs := Basis(Vector3.UP, yaw); var h := 6.8; var up := Vector3.UP
	for s in 4:
		var n: Vector3 = bs * [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0)][s]; var r := Vector3(n.z, 0, -n.x); var L := w if s % 2 == 0 else d
		var o := c + n * ((d if s % 2 == 0 else w) * 0.5) - r * L * 0.5 - up * 1.2
		g.quad(city.M.colonial, o, o + r * L, o + r * L + up * (h + 1.2), o + up * (h + 1.2), Rect2(0, -2.0 / 3.0, maxf(1.0, roundf(L / 3.1)) / 5.0, 2.0 / 3.0 + 0.12), tint, tint, Vector2(s * 3 + int(c.x) % 7, int(c.z) % 11))
	g.box(city.M.paint, c + up * (h + 0.12), Vector3(w + 0.7, 0.3, d + 0.7), Color(0.6, 0.3, 0.2), 1.0, yaw, true)

## repere sur la route a l'abscisse s : [centre, droite, avant, indice]
func at(s: float) -> Array:
	var i := clampi(int(s / total * (pts.size() - 1)), 0, pts.size() - 2)
	while i > 0 and arc[i] > s: i -= 1
	while i < pts.size() - 2 and arc[i + 1] < s: i += 1
	var t := clampf((s - arc[i]) / maxf(0.01, arc[i + 1] - arc[i]), 0.0, 1.0); var c := pts[i].lerp(pts[i + 1], t); var fw := (pts[i + 1] - pts[i]).normalized(); var r2 := right(i).lerp(right(i + 1), t).normalized()
	return [c, Vector3(r2.x, 0, r2.y), fw, i]

## usure de la chaussee, herbes au pied des murs, bougainvilliers retombants, grands arbres
func _wear() -> void:
	var M := city.M; var q := RandomNumberGenerator.new(); q.seed = 77; var up := Vector3.UP; var s := 28.0; var end := arc[exit_i] - 2.0
	while s < end:
		var g := Geo.new(); var pg := Geo.new(); var s1 := minf(s + 60.0, end); var x := s
		while x < s1:
			var A := at(x); var w := width(A[3]); var c: Vector3 = A[0]; var r: Vector3 = A[1]; var f: Vector3 = A[2]; var lift := up * q.randf_range(0.006, 0.014)
			var k := q.randf(); var lt := q.randf_range(-w + 1.0, w - 1.0); var fl := 1.0 if q.randf() < 0.5 else -1.0
			if k < 0.30: city.decal(g, c + r * lt + lift, r * fl, f, q.randf_range(1.6, 3.0), q.randf_range(2.6, 4.6), [0, 1, 14, 3][q.randi() % 4], Color(1, 1, 1, 0.85))
			elif k < 0.42: city.decal(g, c + r * lt + lift, r * fl, f, q.randf_range(1.2, 2.2), q.randf_range(1.2, 2.2), 2, Color(1, 1, 1, 0.8))
			elif k < 0.56: city.decal(g, c + r * lt + lift, r * fl, f, q.randf_range(1.0, 2.6), q.randf_range(1.4, 3.6), [4, 5, 15][q.randi() % 3], Color(1.25, 1.25, 1.25, 0.8))
			elif k < 0.70: city.decal(g, c + r * (signf(lt) * w * 0.5) + lift, r * fl, f, q.randf_range(0.7, 1.6), q.randf_range(0.9, 2.4), 9, Color(1, 1, 1, 0.55))
			elif k < 0.78: city.decal(g, c + r * (signf(lt) * w * 0.5) + lift, r * fl, f, 1.5, q.randf_range(3.0, 6.0), 10, Color(1, 1, 1, 0.6))
			else: city.decal(g, c + r * (fl * (w - 0.55)) + lift, r * fl, f, 1.1, q.randf_range(2.0, 4.0), 13 if q.randf() < 0.6 else 11, Color(1, 1, 1, 0.9))
			x += q.randf_range(1.6, 3.4)
		x = s + 9.0
		while x < s1:      # plaque d'egout et avaloir tous les 30 m environ
			var A := at(x); var w := width(A[3]); city.decal(g, A[0] + A[1] * w * 0.42 + up * 0.016, A[1], A[2], 0.86, 0.86, 6); var B := at(x + 6.0); for sd in [-1.0, 1.0]: city.decal(g, B[0] + B[1] * sd * (w - 0.24) + up * 0.016, B[2], B[1], 0.72, 0.44, 8)
			x += 30.0
		x = s
		while x < s1:      # vegetation spontanee
			var A := at(x); var i: int = A[3]; var w := width(i); var r: Vector3 = A[1]; var f: Vector3 = A[2]
			for sd in [-1.0, 1.0]:
				var o := off(i, sd); if o < 0.25 or Vector2(A[0].x, A[0].z).distance_to(EC) < ER + 6.0: continue
				if q.randf() < 0.62:
					var b: Vector3 = A[0] + r * sd * (w + SWK - 0.06) + up * City.CURB; var sz := q.randf_range(0.16, 0.42); var u0 := 0.0 if q.randf() < 0.55 else 0.5; var tn := Color(1, 1, 1) * q.randf_range(0.75, 1.05)
					for a in [q.randf_range(-0.3, 0.3), q.randf_range(1.1, 1.7)]:
						var h := (f * cos(a) + r * sin(a)) * sz * 0.62; pg.quad(M.tuft, b - h, b + h, b + h + up * sz * 1.15 - r * sd * sz * 0.2, b - h + up * sz * 1.15 - r * sd * sz * 0.2, Rect2(u0, 0, 0.5, 1), tn * 0.72, tn, Vector2(0.35, 1))
						for m in 4: pg.s[M.tuft].n[pg.s[M.tuft].n.size() - 1 - m] = (up * 0.8 - r * sd * 0.6).normalized()
				if o > 1.6 and (q.randf() < 0.055 or absf(x - 66.0) < 0.5 or absf(x - 100.0) < 0.5):
					var top: Vector3 = A[0] + r * sd * (w + SWK - 0.10) + up * (o + 0.34); var L := q.randf_range(1.7, 2.6); var H2 := minf(o * 0.86, q.randf_range(1.7, 2.7)); var u0 := q.randf_range(0.0, 0.25)
					for m in 3:
						var pt = top + f * q.randf_range(-0.9, 0.9) - r * sd * (0.05 + 0.10 * m); var hh = H2 * [1.0, 0.8, 0.62][m]; var ww = f * L * [0.62, 0.55, 0.42][m] * (1.0 if m % 2 == 0 else -1.0); var out = -r * sd * 0.10
						pg.quad(M.drape, pt - ww - up * hh + out, pt + ww - up * hh + out, pt + ww, pt - ww, Rect2(0, 0, 1, 1), Color(1, 1, 1) * [0.62, 0.84, 1.0][m], Color(1, 1, 1) * [0.75, 0.95, 1.08][m], Vector2(0.5, -1))
						for nn in 4: pg.s[M.drape].n[pg.s[M.drape].n.size() - 1 - nn] = (-r * sd + up * 0.45 + f * q.randf_range(-0.3, 0.3)).normalized()
					for m in 5: city.shrubs.append(top + f * q.randf_range(-L, L) * 0.6 + r * sd * q.randf_range(0.0, 0.7) - up * 0.45)
					city.decal(g, A[0] + r * sd * (w + 0.9) + up * (City.CURB + 0.008), f, r, 2.6, 1.5, 12); city.decal(g, A[0] + r * sd * (w - 0.7) + up * 0.018, f, r, 2.6, 1.6, 12)
			x += 1.05
		g.node(self, false, 90.0); if not pg.s.is_empty(): pg.node(self, false, 110.0)
		s = s1
	# grands ficus derriere les murets : leur ombre tombe sur la route
	for tr in [[46.0, 1], [58.0, 1], [71.0, 1], [88.0, 1], [52.0, -1], [80.0, -1], [97.0, -1], [118.0, 1], [141.0, -1], [168.0, 1], [204.0, -1], [330.0, 1], [372.0, -1], [420.0, 1], [610.0, 1]]:
		var A := at(tr[0]); var i: int = A[3]; var sd: float = tr[1]; var o := off(i, sd); var sc := q.randf_range(0.85, 1.12)
		city.big_trees.append(Transform3D(Basis(Vector3.UP, q.randf() * TAU).scaled(Vector3(sc, sc * q.randf_range(0.92, 1.1), sc)), A[0] + A[1] * sd * (width(i) + SWK + (2.6 if o < 1.5 else 3.4)) + up * (maxf(o, 0.0) - 0.3)))

func _decor() -> void:
	var n := pts.size(); var vg := Geo.new(); var last_villa := 60.0
	for i in range(0, n - 1):
		var p := pts[i]; var r3 := Vector3(right(i).x, 0, right(i).y); var w := width(i)
		if p.x > -288.0 or Vector2(p.x, p.z).distance_to(EC) < ER + 16.0: continue
		for sd in [-1.0, 1.0]:
			var o := off(i, sd); var top := maxf(o, City.CURB)
			if i % 3 == 0 and rng.randf() < 0.6 and arc[i] < total * 0.78:      # le haut reste degage pour la vue
				var lat := rng.randf_range(10.0, 14.5); var y := lerpf(top, o - 0.5, (lat - w - SWK) / (SH - w - SWK))
				var sc := rng.randf_range(0.8, 1.35); city.pines.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.9, 1.25), sc)), p + r3 * sd * lat + Vector3.UP * (y - 0.3)))
			if i % 2 == 0 and o > 1.1 and rng.randf() < 0.75: city.shrubs.append(p + r3 * sd * (w + SWK + rng.randf_range(0.3, 0.9)) + Vector3.UP * (o - 0.25))
			if o > 2.2 and arc[i] - last_villa > 70.0 and sd == (1.0 if off(i, 1.0) > off(i, -1.0) else -1.0):
				last_villa = arc[i]; var dir = -r3 * sd
				_villa(vg, p + r3 * sd * 12.2 + Vector3.UP * (o - 0.4), atan2(dir.x, dir.z), 9.0, 6.5, City.TINT_C[i % 5])
		if i % 9 == 4:
			var sd := -1.0 if off(i, -1.0) < off(i, 1.0) else 1.0; var dir := -r3 * sd
			var j := mini(i + 1, n - 1); var t3 := (pts[j] - pts[maxi(i - 1, 0)]).normalized(); var nrm := dir.cross(t3)
			if nrm.y < 0.0: nrm = -nrm
			var base := p + r3 * sd * (w + 0.75) + Vector3.UP * City.CURB
			city.hill_lamps.append(Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), base))
			city.hill_pools.append(Transform3D(Basis(nrm.cross(dir).normalized(), nrm, dir), p + r3 * sd * (w + 0.75) + nrm * 0.05))
	if not vg.s.is_empty(): vg.node(self, true)
	# une adresse de livraison a mi-pente
	var k := 0
	while arc[k] < total * 0.5: k += 1
	var sdv := 1.0 if off(k, 1.0) > off(k, -1.0) else -1.0
	city.places.append({name = "فيلا الصنوبر", pos = pts[k] + Vector3(right(k).x, 0, right(k).y) * sdv * (HW - 1.3)})
