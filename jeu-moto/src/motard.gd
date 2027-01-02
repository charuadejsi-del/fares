class_name Motard
extends Node3D
## Une autre moto dans la circulation. Il conduit vraiment : il lit la route devant lui (virages, voitures, joueur), choisit sa ligne, freine avant, contre-braque,
## penche selon la force qu'il subit, passe ses rapports, met le clignotant et pose le pied a l'arret.
var h: Node; var g: Node; var b: Bike; var L := PackedVector2Array(); var s := 0.0; var o := 0.0; var v := 0.0; var bout := Vector2.ZERO; var pj := 0.0; var gare := false; var serre := 0.0
var tit := 0.0; var t := 0.0; var bloc := 0.0; var son: AudioStreamPlayer3D
var ov := 0.0; var oa := 0.0; var ps := 0.0; var ac := 0.0; var lv := 0.0; var ligne := 0.0; var rap := 0; var coupe := 0.0; var deh := 0.0; var evite := true; var style := 0.5; var veh := {}      # vitesse et force laterales, lacet, acceleration, inclinaison, ligne choisie, rapport, deballe
const RAP := [0.0, 6.5, 11.5, 17.0, 23.5, 31.0, 45.0]
static var tous: Array = []
func prepare(H: Node, m: String, teinte: int, jeu: Node = null) -> void:
	h = H; g = jeu if jeu != null else H.game; b = Bike.new(); b.city = g.city; b.life = g.life; b.sans_fx = true; add_child(b); if not Bike.dispo(m) or Auto.AUTOS.has(m): m = "cuxi"
	b.teintes[m] = clampi(teinte, 0, (Bike.MOTOS[m].paints as Array).size() - 1); b.build(m); b.deg.actif = false; b.set_light(g.night); b.visible = false; var no := ["%05d" % (1000 + randi() % 88000), "%d%02d 16" % [randi_range(1, 4), randi_range(8, 26)]]; var k := 0
	for x in b.find_children("*", "Label3D", true, false): if x.text in ["02947", "126 06"]: x.text = no[k % 2]; k += 1      # sa propre immatriculation
	if not g.headless and Gfx.PC: son = AudioStreamPlayer3D.new(); son.stream = Life.loop_wav("mot_%s_1c" % m); son.unit_size = 7.0; son.max_distance = 90.0; son.volume_db = -6.0; b.add_child(son)
	if Gfx.PC: veh = g.life._new_car("logan"); veh.hl = 1.02; veh.hw = 0.40; veh.len = 2.04; veh.e = -3; veh.masse = 240.0; veh.motard = self; tous.append(self)
func _exit_tree() -> void: _retire(); tous.erase(self)
func _retire() -> void: if not veh.is_empty() and g != null and g.life != null: g.life.motos.erase(veh)
func _declare() -> void:      # la circulation le voit comme un vehicule
	if veh.is_empty(): return
	veh.pos = b.position; veh.dir = b.fwd(); veh.v = v; if not g.life.motos.any(func(q): return is_same(q, veh)): g.life.motos.append(veh)
func lg() -> float: return maxf(0.0, (L.size() - 1) * 2.0)
func a(x: float) -> Vector2:      # point du trajet a x metres ; au-dela, tout droit dans le sens du bout
	var n := L.size(); if n == 0: return Vector2.ZERO
	if x >= (n - 1) * 2.0: return L[n - 1] + bout * (x - (n - 1) * 2.0)
	var i := clampi(int(x / 2.0), 0, n - 1); return L[i].lerp(L[mini(i + 1, n - 1)], clampf(x / 2.0 - i, 0.0, 1.0))
func sens(x: float) -> Vector2: var d := a(x + 2.0) - a(x - 1.0); return d.normalized() if d.length() > 0.05 else (bout if bout != Vector2.ZERO else Vector2.UP)
func _lisse(x: float) -> Vector2: return (a(x - 2.4) + a(x - 1.0) * 2.0 + a(x) * 2.0 + a(x + 1.0) * 2.0 + a(x + 2.4)) / 8.0
func _dir(x: float) -> Vector2: var d := _lisse(x + 1.8) - _lisse(x - 1.8); return d.normalized() if d.length() > 0.05 else sens(x)
## courbure du trajet, positive a droite
var _cb := PackedFloat32Array()
func _courbe(x: float) -> float:
	var i := maxi(0, int(x / 2.0)); while _cb.size() < i + 2: _cb.append(NAN)
	return lerpf(_c(i), _c(i + 1), clampf(x / 2.0 - i, 0.0, 1.0))
func _c(i: int) -> float:
	if not is_nan(_cb[i]): return _cb[i]
	var k := wrapf(_dir(i * 2.0 + 3.0).angle() - _dir(i * 2.0 - 3.0).angle(), -PI, PI) / 6.0
	if i < L.size() - 4: _cb[i] = k
	return k
## coins arrondis comme un vrai pilote les prend, sans sortir de la rue
func adoucit() -> void:
	if L.size() < 8: return
	for p_ in 4:
		var W := L.duplicate(); for i in range(2, L.size() - 2): W[i] = (L[i - 2] + L[i - 1] * 2.0 + L[i] * 2.0 + L[i + 1] * 2.0 + L[i + 2]) / 8.0
		L = W
	_cb.clear()
func pose_a(x: float, ec: float, y: float) -> void:
	if evite: adoucit()
	_cb.clear(); s = x; o = ec; ligne = ec; ov = 0.0; var d := sens(s); var p := _lisse(s) + Vector2(-d.y, d.x) * o; var z := Vector3(p.x, y, p.y); b.reset_to(z, atan2(-d.x, -d.y)); b.visible = true; if son != null and not son.playing: son.play()
	_declare()
## ou en est le joueur sur ce trajet : [metres, ecart]
func projette(p: Vector3) -> Array:
	var q := Vector2(p.x, p.z); var bi := 0; var bd := 1e9; var i0 := maxi(0, int(pj / 2.0) - 12); var i1 := mini(L.size() - 1, int(pj / 2.0) + 45)
	for i in range(i0, i1 + 1): var d := L[i].distance_to(q); if d < bd: bd = d; bi = i
	pj = bi * 2.0; return [pj, bd]
## ce qu'il voit : [avance, ecart a la ligne du trajet, vitesse le long de sa route, demi-largeur, demi-longueur]
func _voit(d3: Vector3, r3: Vector3, vt: float) -> Array:
	var O := []; var loin := 14.0 + maxf(v, vt * 0.6) * 2.6
	for z in g.life._near(b.position) + g.life.motos:
		if is_same(z, veh): continue
		var e: Vector3 = z.pos - b.position; if absf(e.y) > 2.2: continue
		var f := e.dot(d3); if f < -z.hl - 1.6 or f > loin + z.hl: continue
		var la: float = (z.pos as Vector3 - Vector3(_lisse(s + f).x, 0, _lisse(s + f).y)).dot(Vector3(-_dir(s + f).y, 0, _dir(s + f).x)) if f > 6.0 else e.dot(r3) + o
		if absf(la) < 6.5: var al := absf(z.dir.dot(d3)); O.append([f, la, z.v * z.dir.dot(d3), lerpf(z.hl, z.hw, al), lerpf(z.hw, z.hl, al)])
	var B: Bike = g.bike; var ej := B.position - b.position; var fj := ej.dot(d3)
	if evite and B.visible and absf(ej.y) < 2.2 and fj > -2.2 and fj < loin: O.append([fj, ej.dot(r3) + o, B.v * B.fwd().dot(d3), 0.42 if B.auto == null else B.auto.hw, 1.0 if B.auto == null else B.auto.hl])
	for z: Vector3 in g.life.gens: var e := z - b.position; var f := e.dot(d3); if absf(e.y) < 2.0 and f > -0.5 and f < loin: O.append([f, e.dot(r3) + o, 0.0, 0.35, 0.35])
	return O
## la meilleure ligne : pres de celle qu'il veut, libre, sans mordre en face plus que necessaire
func _choisit(O: Array, veut: float, vt: float) -> float:
	var best := ligne; var bc := 1e9
	for i in 16:
		var c := -3.9 + i * 0.42 if i < 15 else veut; var co := absf(c - veut) * 0.55 + absf(c - o) * 0.30 + absf(c - ligne) * 0.35 + (maxf(0.0, -c - 1.0) * 0.35)
		for z in O:
			var e: float = absf(c - z[1]) - z[3] - 0.48; var f: float = z[0] - z[4] - 1.05; var vr: float = maxf(vt, v) - z[2]
			if e < 0.0:
				if f < 0.0: co += 14.0 if absf(z[0]) < z[4] + 1.0 else 0.0
				elif vr > 0.4: var tp := f / vr; co += 9.0 * clampf(1.0 - (tp - 0.6) / 3.2, 0.0, 1.0) * (1.8 if z[2] < -1.0 else 1.0)
			elif e < 0.35: co += 0.9 * clampf(1.0 - f / 14.0, 0.0, 1.0)
			if z[0] > -z[4] - 1.4 and z[0] < z[4] + 1.4 and (z[1] - o) * (z[1] - c) < 0.0: co += 20.0      # il ne passe pas a travers celui qui est a cote
		if co < bc: bc = co; best = c
	return best
## le joueur le frole ou le pousse : les deux s'ecartent, il se rattrape
func _touche(d3: Vector3, r3: Vector3, dt: float) -> void:
	var B: Bike = g.bike; if not evite or not B.visible or not B.sans_fx and B.fall > 0.0: return
	var e := b.position - B.position; if absf(e.y) > 1.6: return
	var hw: float = 0.40 if B.auto == null else B.auto.hw; var hl: float = 1.0 if B.auto == null else B.auto.hl; var f := B.fwd(); var r := f.cross(Vector3.UP); var x := e.dot(r); var z := e.dot(f); var pl := hw + 0.38 - absf(x); var pz := hl + 0.95 - absf(z)
	if pl <= 0.0 or pz <= 0.0: return
	if pl < pz: var c := 1.0 if x >= 0.0 else -1.0; var n := r * c; o += n.dot(r3) * pl * 0.7; ov += n.dot(r3) * 1.1; B.position -= n * pl * 0.3; B.lean_v -= c * 0.5; B.secousse = maxf(B.secousse, 0.35)
	else:
		var u := B.v * f.dot(d3) - v; if z > 0.0 and u > 0.0: v += u * 0.55; B.v -= u * 0.45
		elif z < 0.0 and u < 0.0: v += u * 0.6
		s += signf(z) * pz * 0.6 * signf(f.dot(d3)); B.secousse = maxf(B.secousse, minf(1.0, absf(u) * 0.15))
	if t - tch > 0.5 and not g.headless and g.snd.has("choc"): g.snd.choc.volume_db = -14.0; g.snd.choc.play()
	if t - tch > 0.5: tit = maxf(tit, 0.8)
	tch = t
var tch := -9.0; var im := 0; var vus_: Array = []
## trajet du plan, decale a droite, coins arrondis, un point tous les deux metres
static func trace(K: Carte, a_: Vector3, z_: Vector3, f: Vector3, dec := 1.9) -> PackedVector2Array:
	var P: PackedVector2Array = K.route(Vector2(a_.x, a_.z), Vector2(z_.x, z_.z), Vector2(f.x, f.z), a_.y); var Q := PackedVector2Array()
	for i in P.size(): var d := (P[mini(i + 1, P.size() - 1)] - P[maxi(i - 1, 0)]).normalized(); Q.append(P[i] + Vector2(-d.y, d.x) * dec)
	for p_ in 2:
		if Q.size() < 3: break
		var W := PackedVector2Array([Q[0]])
		for i in Q.size() - 1: W.append(Q[i].lerp(Q[i + 1], 0.25)); W.append(Q[i].lerp(Q[i + 1], 0.75))
		W.append(Q[-1]); Q = W
	var O := PackedVector2Array(); var r := 0.0
	for i in Q.size() - 1:
		var l := Q[i].distance_to(Q[i + 1]); while r < l: O.append(Q[i].lerp(Q[i + 1], r / l)); r += 2.0
		r -= l
	return O
func avance(dt: float, vt: float, veut := 0.0, amax := 4.2) -> void:
	if dt <= 0.0 or L.size() < 2: return
	if absf(b.nuit - g.night) > 0.06: b.set_light(g.night)
	dt = minf(dt, 0.05); t += dt; var d0 := _dir(s); var d3 := Vector3(d0.x, 0, d0.y); var r3 := Vector3(-d0.y, 0, d0.x); im += 1; if im % 3 == 1: vus_ = _voit(d3, r3, vt)
	var O := vus_; var gl := 9.5 if b.wet < 0.4 else 7.0
	# 1. la ligne
	var ap := _courbe(s + 4.0 + v * 0.35); if im % 3 == 1: ligne = _choisit(O, veut + (clampf(ap * 12.0, -0.45, 0.0) if ap < 0.0 else -clampf(ap * 16.0, 0.0, 1.0)), vt)      # a droite, il s'ecarte de la bordure avant de plonger
	elif not evite: ligne = move_toward(ligne, veut, dt * 1.5)
	for z in O: z[0] += (z[2] - v) * dt
	var cible := ligne + 0.10 * sin(t * 0.9 + style * 20.0)
	# 2. l'allure : virages a venir, puis ce qui reste devant sur sa ligne
	var vx := vt; var at := lerpf(4.4, 6.8, style) * (1.0 if b.wet < 0.4 else 0.7); var fr := lerpf(4.0, 5.8, style); var k := 0.0
	while k < 10.0 + v * v / (2.0 * fr):
		var cu := absf(_courbe(s + k)); if cu > 0.004: vx = minf(vx, sqrt(at / cu + 2.0 * fr * maxf(0.0, k - 1.5)))
		k += 3.0
	for z in O:
		var f: float = z[0] - z[4] - 1.15; if z[0] < 0.0 or absf(o + ov * 0.25 - z[1]) > z[3] + 0.46 and absf(ligne - z[1]) > z[3] + 0.42: continue
		vx = minf(vx, maxf(0.0, z[2]) + sqrt(maxf(0.0, f - 0.5) * 2.0 * fr * 0.8) if f > 0.0 else maxf(0.0, z[2] - 1.0))
	bloc = bloc + dt if vx < 0.5 and vt > 3.0 else maxf(0.0, bloc - dt)
	if bloc > 4.0: vx = maxf(vx, 1.6)      # file fermee : il se faufile au pas
	_touche(d3, r3, dt)
	# 3. gaz, freins, rapports
	if coupe > 0.0: coupe -= dt
	var vit := b.modele in ["cuxi", "tmax"]; var nr := 0; while nr < RAP.size() - 2 and v > RAP[nr + 1] * (1.0 if nr >= rap else 0.82): nr += 1
	if not vit and nr != rap: if nr > rap: coupe = 0.17
	rap = nr; var dv := vx - v; var pu := amax * lerpf(1.15, 0.45, clampf(v / 30.0, 0.0, 1.0)); var ax := clampf(dv * 2.4, -minf(gl, maxf(fr, -dv * 1.1)), pu if coupe <= 0.0 else 0.2); ac = move_toward(ac, ax, dt * (16.0 if ax < ac else 9.0)); v = maxf(0.0, v + ac * dt); if absf(dv) < 0.05 and vx < 0.05: v = 0.0
	# 4. le deport : une force, pas un glissement
	var w := lerpf(1.5, 2.5, clampf(v / 9.0, 0.0, 1.0)); oa = clampf((cible - o) * w * w - ov * 2.0 * 0.92 * w, -3.6, 3.6) * clampf(v / 2.5, 0.0, 1.0); ov = clampf(ov + oa * dt, -v * 0.42, v * 0.42); o += ov * dt
	var c0 := _courbe(s); s += v * dt / clampf(1.0 - c0 * o, 0.6, 1.5)
	# 5. la moto sur la route
	var p0 := b.position; d0 = _dir(s); var p := _lisse(s) + Vector2(-d0.y, d0.x) * o; var q := Vector3(p.x, p0.y + 0.9, p.y); q.y = g.city.ground_y(q); if absf(q.y - p0.y) > 1.6: q.y = lerpf(p0.y, q.y, 1.0 - exp(-dt * 6.0))
	var cap := atan2(-d0.x, -d0.y) - atan2(ov, maxf(v, 1.0)); if v > 0.25: b.yaw = lerp_angle(b.yaw, cap, 1.0 - exp(-dt * 11.0))
	b.position = q; var fo := clampf(v * v * _courbe(s + v * 0.16) + oa, -lerpf(6.0, 8.6, style), lerpf(6.0, 8.6, style)); var bl := atan(fo / 9.81); var n := maxi(1, ceili(dt / 0.012))
	for i in n: lv += ((bl - b.lean) * 88.0 - lv * 14.0) * dt / n; b.lean = clampf(b.lean + lv * dt / n, -0.86, 0.86)
	tit = maxf(0.0, tit - dt * 0.8); deh = sin(t * 11.0) * 0.24 * tit; b.lean = clampf(b.lean + deh * dt * 6.0, -0.9, 0.9); b.lean_v = lv
	b.acc = lerpf(b.acc, clampf(ac, -7.5, 4.5), 1.0 - exp(-dt * 9.0)); b.steer = clampf(b.lean * 1.15 - lv * 0.10 + (c0 * 6.0 if v < 4.0 else 0.0), -1.0, 1.0); b.v = v; b.shown = v
	b.slope = lerpf(b.slope, clampf((g.city.base_y(q + b.fwd()) - g.city.base_y(q - b.fwd())) * 0.5, -0.4, 0.4), 1.0 - exp(-dt * 8.0)); b.in_brake = clampf(-ac / 5.0, 0.0, 1.0) if ac < -0.7 else 0.0
	var re := clampf((v - RAP[rap]) / (RAP[rap + 1] - RAP[rap]), 0.0, 1.0); var tr := (0.34 + 0.60 * clampf(v / 26.0, 0.0, 1.0) + 0.10 * clampf(ac / 4.0, 0.0, 1.0)) if vit else lerpf(0.42 if rap > 0 else 0.18, 0.92, re) * (0.8 if coupe > 0.0 else 1.0)
	b.rpm = lerpf(b.rpm, tr if v > 0.4 else 0.16, 1.0 - exp(-dt * 14.0)); b._visual(dt); b.update_tail(g.night); _declare()
	if son != null: son.pitch_scale = clampf(0.45 + b.rpm * 1.10, 0.45, 1.7); son.volume_db = -11.0 + 7.0 * clampf(0.35 * b.rpm + 0.65 * clampf(ac / 3.0, 0.0, 1.0), 0.0, 1.0)
func descend() -> void:      # garee : le pilote n'est plus dessus
	gare = true; v = 0.0; b.v = 0.0; b.lean = -0.10; b.steer = 0.25; b._visual(0.016); b.rider.visible = false; b.set_light(0.0); _declare(); if son != null: son.stop()
