class_name Releve
extends RefCounted
## Apres une chute, sans quitter l'endroit : le pilote glisse, s'assoit, se releve, rejoint la moto, la redresse et remonte en selle.
## Une pose = bassin, inclinaison du buste, mains [centre, doigts, paume, serrage], chevilles [point, angle], regard ; tout se melange d'une pose a l'autre.
const COUCHE := {hip = Vector3(0, 0.15, 0), tilt = -1.52, h = [[Vector3(-0.46, 0.09, 0.05), Vector3(-0.35, -0.1, -0.9), Vector3(0, -1, 0), 0.25], [Vector3(0.44, 0.09, 0.16), Vector3(0.45, -0.1, -0.9), Vector3(0, -1, 0), 0.25]], f = [[Vector3(-0.17, 0.12, -0.80), -1.15], [Vector3(0.15, 0.12, -0.72), -1.15]], reg = 1.1}
const ASSIS := {hip = Vector3(0, 0.17, 0), tilt = -0.05, h = [[Vector3(-0.36, 0.08, 0.26), Vector3(-0.35, -0.15, 0.9), Vector3(0, -1, 0), 0.1], [Vector3(0.20, 0.52, -0.38), Vector3(0.0, -0.35, -0.9), Vector3(0, -1, 0), 0.2]], f = [[Vector3(-0.15, 0.10, -0.66), -0.2], [Vector3(0.15, 0.10, -0.46), 0.0]], reg = 0.0}
const ACCROUPI := {hip = Vector3(0, 0.44, 0.10), tilt = 0.80, h = [[Vector3(-0.17, 0.50, -0.32), Vector3(0, -0.4, -0.9), Vector3(0, -1, 0), 0.2], [Vector3(0.17, 0.50, -0.30), Vector3(0, -0.4, -0.9), Vector3(0, -1, 0), 0.2]], f = [[Vector3(-0.13, 0.10, 0.16), 0.35], [Vector3(0.13, 0.10, -0.16), 0.0]], reg = 0.0}
const DEBOUT := {hip = Vector3(0, 0.915, 0), tilt = -0.12, h = [[Vector3(-0.27, 0.80, -0.03), Vector3(0.05, -1, -0.12), Vector3(1, 0, 0), 0.45], [Vector3(0.27, 0.80, -0.03), Vector3(-0.05, -1, -0.12), Vector3(-1, 0, 0), 0.45]], f = [[Vector3(-0.10, 0.10, 0.03), 0.0], [Vector3(0.10, 0.10, -0.03), 0.0]], reg = 0.0}
const FREIN := 7.5      # m/s2, moto couchee sur l'enrobe
var b: Bike; var et := "glisse"; var te := 0.0; var P := {}; var P0 := {}; var yw := 0.0; var pos := Vector3.ZERO; var fl := Vector3.ZERO; var ch: Array = []; var k := 0; var ph := 0.0; var al := 0.0; var k_moto := 0.0
var T0 := Transform3D(); var B0 := Basis(); var fini := false; var echec := false; var journal := ["glisse"]; var saut := 0.0      # saut : plus grand deplacement du pilote en une image une fois arrete (test)

var cap := Vector3.FORWARD
func _init(bk: Bike, vol: Vector3) -> void:
	b = bk; cap = b.fwd(); fl = vol; P = selle(); P0 = P; pos = b.rider.global_position; yw = b.yaw; B0 = b.rider.global_basis.orthonormalized()
func _va(e: String) -> void: et = e; te = 0.0; P0 = P; journal.append(e)
func selle() -> Dictionary:      # la pose de conduite, moto arretee
	var D: Dictionary = b.D; var h := []; var f := []
	for s in 2:
		var sg := -1.0 if s == 0 else 1.0; var ax: Vector3 = b.steer_x.basis * Vector3(D.gax.x, D.gax.y * sg, D.gax.z * sg); var g: Array = Rider.prise(ax, s); h.append([b.steer_x * Vector3(D.grip.x * sg, D.grip.y, D.grip.z), g[0], g[1], 1.0])
		f.append([D.sol if s == 0 else Vector3(D.foot.x, D.foot.y, D.foot.z), 0.0 if s == 0 else D.fa])
	return {hip = D.hip, tilt = D.tilt, h = h, f = f, reg = 0.05, pole = D.pole}
static func mix(a: Dictionary, c: Dictionary, x: float) -> Dictionary:
	var h := []; var f := []
	for s in 2:
		h.append([a.h[s][0].lerp(c.h[s][0], x), a.h[s][1].normalized().lerp(c.h[s][1].normalized(), x), a.h[s][2].normalized().lerp(c.h[s][2].normalized(), x), lerpf(a.h[s][3], c.h[s][3], x)]); f.append([a.f[s][0].lerp(c.f[s][0], x), lerpf(a.f[s][1], c.f[s][1], x)])
	var o := Vector3(0.42, 0.75, 0.55); return {hip = a.hip.lerp(c.hip, x), tilt = lerpf(a.tilt, c.tilt, x), h = h, f = f, reg = lerpf(a.reg, c.reg, x), pole = (a.get("pole", o) as Vector3).lerp(c.get("pole", o), x)}
func _pose(T: Transform3D) -> void:
	var r: Rider = b.rider; r.global_transform = T; r.pole = P.get("pole", Vector3(0.42, 0.75, 0.55)); r.pose(P.hip, P.tilt, 0.0, P.h, P.f, Basis(Vector3.RIGHT, P.reg))
func _pied() -> void:
	var q := Vector3(pos.x, b.city.ground_y(pos + Vector3.UP * 0.6), pos.z); pos = q; _pose(Transform3D(Basis(Vector3.UP, yw), q))
func _couche(x: float) -> void: k_moto = x; b.root.transform = Transform3D(Basis(Vector3.BACK, -b.fall_dir * x * 1.33), Vector3(0, 0.12 * x, 0))
func _monde(p: Vector3) -> Vector3: return b.position + Basis(Vector3.UP, b.yaw) * p
## prises pour relever : guidon d'une main, bas de selle de l'autre. Le pilote est du cote ou la moto est tombee.
func _prises() -> Dictionary:
	var s := b.fall_dir; var X := b.root.global_transform; var I := Transform3D(Basis(Vector3.UP, yw), pos).affine_inverse(); var gu := I * (X * Vector3(lerpf(0.30, -0.26, k_moto) * s, b.D.grip.y, b.D.grip.z)); var se := I * (X * Vector3(0.12 * s, 0.76, 0.52))
	var fx := Vector3(0, -0.45, -0.9); var py := Vector3(0, -0.9, 0.45); var m := [[se, fx, py, 0.8], [gu, fx, py, 0.95]]; if s < 0.0: m = [m[1], m[0]]
	return {hip = Vector3(0, lerpf(0.88, 0.60, k_moto), lerpf(0.06, 0.16, k_moto)), tilt = lerpf(0.30, 0.92, k_moto), h = m, f = [[Vector3(-0.17, 0.10, 0.14), 0.12], [Vector3(0.17, 0.10, -0.16), 0.0]], reg = -0.2}

func tick(dt: float) -> void:
	te += dt; var p0 := pos
	match et:
		"glisse":      # moto et pilote glissent chacun de leur cote et s'arretent a peu pres ensemble
			var d := FREIN * lerpf(1.0, 0.72, minf(b.wet, 1.0)); b.v = move_toward(b.v, 0.0, dt * d); b.position += cap * b.v * dt; b.yaw += b.v * 0.012 * dt;      # elle pivote en glissant, sans devier
			b.rotation.y = b.yaw; b.gy = b.city.ground_y(b.position); b.position.y = b.gy; b._wall_only()
			var dc := Basis(Vector3.UP, b.yaw) * Vector3(b.fall_dir, 0, 0); var gene: bool = b.city.blocked(Vector2(b.position.x, b.position.z), Vector2(b.position.x + dc.x * 1.6, b.position.z + dc.z * 1.6))
			if gene and te > 0.2 and te < 4.0: b.position -= dc * minf(1.6, 0.5 + te) * dt      # couchee contre un mur : elle rebondit vers la chaussee, il faut la place de la relever
			if b.fall > 0.18: b.deg.racle(b.fall_dir, absf(b.v), dt)
			_couche(1.0 - exp(-b.fall * 6.0)); b.spin -= dt * 14.0 * maxf(0.0, 1.0 - b.fall * 0.5); b.rwheel.rotation.x = b.spin
			fl.y -= 9.8 * dt; var g := pos + fl * dt; if b.city.blocked(Vector2(pos.x, pos.z), Vector2(g.x, g.z)): g.x = pos.x; g.z = pos.z; fl.x *= -0.2; fl.z *= -0.2
			var so := b.city.ground_y(Vector3(g.x, maxf(g.y, b.gy) + 0.6, g.z)); var H := Vector2(fl.x, fl.z); var L := H.length()
			if g.y <= so: g.y = so; fl.y = absf(fl.y) * 0.18 if fl.y < -1.2 else 0.0; H = H.normalized() * maxf(0.0, L - dt * clampf(L * L / (2.0 * maxf(0.6, b.v * b.v / (2.0 * d))), 3.5, 15.0)); fl.x = H.x; fl.z = H.y
			pos = g; P = mix(P0, COUCHE, smoothstep(0.0, 0.55, te)); _pose(Transform3D(B0.slerp(Basis(Vector3.UP, yw), smoothstep(0.0, 0.45, te)), pos))
			if te > 0.9 and (not gene or te > 4.0) and L < 0.35 and absf(b.v) < 0.25 and pos.y <= so + 0.05: b.v = 0.0; _va("assis")
			return
		"assis": P = mix(P0, ASSIS, smoothstep(0.08, 0.58, te)); _pied(); if te > 0.64: _va("debout")
		"debout":
			P = mix(P0, ACCROUPI, smoothstep(0.0, 0.4, te)) if te < 0.4 else mix(ACCROUPI, DEBOUT, smoothstep(0.4, 0.84, te))
			if te > 0.35 and ch.is_empty(): _chemin()
			if not ch.is_empty(): _tourne(ch[k], dt, 5.0)
			_pied(); if te > 0.86: _va("marche")
		"marche":
			var c: Vector3 = ch[k]; var z := Vector2(c.x - pos.x, c.z - pos.z); var L := z.length(); var loin := L; for i in range(k + 1, ch.size()): loin += ch[i - 1].distance_to(ch[i])
			var ec := _tourne(c, dt, 7.0); al = move_toward(al, 0.0 if ec > 0.9 else 1.75 if loin < 3.0 else 3.1, dt * 6.0); var pa := minf(L, al * dt); if L > 0.001: pos.x += z.x / L * pa; pos.z += z.y / L * pa
			P = mix(P0, _marche(dt), smoothstep(0.0, 0.25, te)); _pied()
			if L < 0.06: k += 1; if k >= ch.size(): al = 0.0; _va("saisit")
			if te > 15.0: echec = true
		"saisit":
			var ec := _tourne(_monde(Vector3(0, 0, -0.05)), dt, 6.0); P = mix(P0, _prises(), smoothstep(0.05, 0.45, te)); _pied(); if te > 0.5 and ec < 0.12: _va("redresse")
		"redresse":      # l'effort est lent au depart, puis la moto passe le point d'equilibre
			var x := smoothstep(0.0, 1.0, clampf(te / 1.15, 0.0, 1.0)); _couche(1.0 - x * x * (1.6 - 0.6 * x)); var c := _monde(Vector3(b.fall_dir * lerpf(0.60, 1.30, k_moto), 0, -0.05)); pos.x = c.x; pos.z = c.z; yw = b.yaw + b.fall_dir * PI * 0.5; P = _prises() if te > 0.12 else mix(P0, _prises(), te / 0.12); _pied()
			if te >= 1.18: _couche(0.0); T0 = b.rider.global_transform; _va("enfourche")
		"enfourche":
			var x := smoothstep(0.0, 1.0, clampf(te / 0.8, 0.0, 1.0)); P = mix(P0, selle(), x); var s := 0 if b.fall_dir > 0.0 else 1; P.f[s][0] += Vector3(0, 0.62 * sin(x * PI), 0.30 * sin(x * PI))      # la jambe passe par-dessus la selle
			var T1 := b.chassis.global_transform.orthonormalized(); var T := Transform3D(T0.basis.orthonormalized().slerp(T1.basis, x), T0.origin.lerp(T1.origin, x) + Vector3.UP * 0.10 * sin(x * PI)); _pose(T); pos = T.origin
			if te >= 0.82: fini = true
			return
	saut = maxf(saut, Vector2(pos.x - p0.x, pos.z - p0.z).length())
func _tourne(c: Vector3, dt: float, vit: float) -> float:
	var d := c - pos; if Vector2(d.x, d.z).length() < 0.05: return 0.0
	var e := wrapf(atan2(-d.x, -d.z) - yw, -PI, PI); yw += clampf(e, -vit * dt, vit * dt); return absf(e)
## chemin jusqu'au cote ou la moto est couchee, en contournant l'avant ou l'arriere ; pas de place : remise en selle classique
func _chemin() -> void:
	var s := b.fall_dir; var l := Basis(Vector3.UP, -b.yaw) * (pos - b.position); var but := Vector3(s * 1.30, 0, -0.05); k = 0; var z0 := signf(l.z) if absf(l.z) > 0.05 else 1.0; echec = true
	if pos.distance_to(b.position) > 26.0: return
	for z: float in [z0, -z0]:
		ch = []
		if l.x * s < 0.9 and absf(l.z) < 1.5 or l.x * s < 0.0: ch.append(_monde(Vector3(clampf(l.x, -0.7, 0.7), 0, z * 1.65))); ch.append(_monde(Vector3(s * 1.25, 0, z * 1.35)))
		ch.append(_monde(but)); var a := pos; var libre := true
		for c in ch: libre = libre and not b.city.blocked(Vector2(a.x, a.z), Vector2(c.x, c.z)); a = c
		if libre: echec = false; return
	if OS.get_environment("DZ_LOG") == "1": print("CHUTE chemin bloque : pilote ", l, " cote ", s, " moto ", b.position)
func _marche(dt: float) -> Dictionary:
	var pas := lerpf(0.95, 1.75, clampf((al - 1.4) / 1.8, 0.0, 1.0)); ph = fposmod(ph + al * dt / pas, 1.0); var f := []; var am := pas * 0.30; var h := []
	for s in 2:
		var q := fposmod(ph + 0.5 * s, 1.0); var sg := -1.0 if s == 0 else 1.0; var z: float; var y := 0.10; var an := 0.0
		if q < 0.6: z = lerpf(-am, am, q / 0.6); an = 0.55 * smoothstep(0.42, 0.6, q)
		else: var u := (q - 0.6) / 0.4; z = lerpf(am, -am, u * u * (3.0 - 2.0 * u)); y += (0.10 + 0.08 * clampf(al - 1.5, 0.0, 1.5)) * sin(u * PI); an = lerpf(0.55, -0.25, u)
		f.append([Vector3(0.09 * sg, y, z), an]); var w := sin((ph + 0.5 * s) * TAU) * (0.16 + 0.07 * clampf(al - 1.5, 0.0, 1.5)); h.append([Vector3(0.27 * sg, 0.82 + absf(w) * 0.25, -0.05 + w), Vector3(-0.05 * sg, -1.0, -0.25 - w), Vector3(-sg, 0, 0), 0.5])
	return {hip = Vector3(0, 0.895 - 0.02 * cos(ph * TAU * 2.0), 0), tilt = 0.02 + 0.06 * clampf(al - 1.5, 0.0, 1.5), h = h, f = f, reg = 0.0}
