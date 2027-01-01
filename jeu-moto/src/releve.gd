class_name Releve
extends RefCounted
## Apres une chute, sans quitter l'endroit : le pilote roule au sol, se releve, rejoint la moto, la redresse et remonte en selle.
## Se relever, marcher et trottiner viennent de captures de mouvement reelles ; saisir, relever et enfourcher la moto sont calcules sur sa position exacte.
## Une pose = bassin, inclinaison du buste, mains [centre, doigts, paume, serrage], chevilles [point, angle], regard ; tout se melange d'une pose a l'autre.
const DEBOUT := {hip = Vector3(0, 0.915, 0), tilt = -0.12, h = [[Vector3(-0.27, 0.80, -0.03), Vector3(0.05, -1, -0.12), Vector3(1, 0, 0), 0.45], [Vector3(0.27, 0.80, -0.03), Vector3(-0.05, -1, -0.12), Vector3(-1, 0, 0), 0.45]], f = [[Vector3(-0.10, 0.10, 0.03), 0.0], [Vector3(0.10, 0.10, -0.03), 0.0]], reg = 0.0}
const FREIN := 7.5      # m/s2, moto couchee sur l'enrobe
var b: Bike; var et := "glisse"; var te := 0.0; var P := {}; var P0 := {}; var yw := 0.0; var pos := Vector3.ZERO; var fl := Vector3.ZERO; var ch: Array = []; var k := 0; var ph := 0.0; var al := 0.0; var k_moto := 0.0
var T0 := Transform3D(); var B0 := Basis(); var fini := false; var echec := false; var journal := ["glisse"]; var saut := 0.0      # saut : plus grand deplacement du pilote en une image une fois arrete (test)

var cap := Vector3.FORWARD
func _init(bk: Bike, vol: Vector3) -> void:
	b = bk; cap = b.fwd(); fl = vol; P = selle() if bk.auto == null else DEBOUT.duplicate(true); P0 = P; pos = b.rider.global_position; yw = b.yaw; B0 = b.rider.global_basis.orthonormalized()
func _va(e: String) -> void: et = e; te = 0.0; att = 0.0; P0 = P; journal.append(e)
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
	var r: Rider = b.rider; r.global_transform = T; r.pole = P.get("pole", Vector3(0.42, 0.75, 0.55)); r.genoux = P.get("genoux", []); r.hanche = P.get("hanche", Vector3.ZERO); r.pose(P.hip, P.tilt, P.get("roul", 0.0), P.h, P.f, Basis(Vector3.RIGHT, P.reg)); r.genoux = []; r.hanche = Vector3.ZERO
func _pied() -> void:
	var q := Vector3(pos.x, b.city.ground_y(pos + Vector3.UP * 0.6), pos.z); pos = q; _pose(Transform3D(Basis(Vector3.UP, yw), q))
func _couche(x: float) -> void: k_moto = x; var Q := Transform3D(Basis(Vector3.RIGHT, -cab), Vector3(0, 0, b.FZ) - Basis(Vector3.RIGHT, -cab) * Vector3(0, 0, b.FZ)) if cab > 0.0 else Transform3D.IDENTITY; b.root.transform = Q * Transform3D(Basis(Vector3.BACK, -b.fall_dir * x * 1.33), Vector3(0, 0.12 * x, 0))
func _monde(p: Vector3) -> Vector3: return b.position + Basis(Vector3.UP, b.yaw) * p
## prises pour relever : guidon d'une main, bas de selle de l'autre. Le pilote est du cote ou la moto est tombee.
func _prises() -> Dictionary:
	var s := b.fall_dir; var X := b.root.global_transform; var I := Transform3D(Basis(Vector3.UP, yw), pos).affine_inverse(); var gu := I * (X * Vector3(lerpf(0.30, -0.26, k_moto) * s, b.D.grip.y, b.D.grip.z)); var se := I * (X * Vector3(0.12 * s, 0.76, 0.52))
	var fx := Vector3(0, -0.45, -0.9); var py := Vector3(0, -0.9, 0.45); var m := [[se, fx, py, 0.8], [gu, fx, py, 0.95]]; if s < 0.0: m = [m[1], m[0]]
	return {hip = Vector3(0, lerpf(0.88, 0.60, k_moto), lerpf(0.06, 0.16, k_moto)), tilt = lerpf(0.30, 0.92, k_moto), h = m, f = [[Vector3(-0.17, 0.10, 0.14), 0.12], [Vector3(0.17, 0.10, -0.16), 0.0]], reg = -0.2}

## --- pose : le noeud du pilote est au sol, a l'aplomb de l'endroit ou il finira debout ---
var clip := {}; var tours := 0.0; var duree := 0.6; var cote := 1.0; var pl := []; var pt := [0.0, 0.0]; var v_marche := 0.0; var fond := 0.3
func _raccord(d: float) -> void: b.rider.fige(); fond = d; b.rider.fondu_k = 0.0
## ---- monter et descendre ----
## x : 0 debout a cote, mains libres ; 1 assis. Le poids passe d'abord sur la jambe d'appui, le bassin se decale au-dessus du pied, puis l'autre jambe
## se plie et passe derriere, au ras de la selle (devant la caisse si elle est montee). Un pied plante ne glisse jamais ; il ne bouge que par un pas.
var beq := 0.0      # 0 a 1 : le pied gauche pousse la bequille
func _base() -> Transform3D: return Transform3D(Basis(Vector3.UP, b.yaw), b.position)
static func _cle(K: Array, x: float):      # courbe douce a travers des poses datees, arret net aux deux bouts
	var i := 0
	while i < K.size() - 2 and x > float(K[i + 1][0]): i += 1
	var p: Array = K[i]; var q: Array = K[i + 1]; var d: float = q[0] - p[0]; var u := clampf((x - float(p[0])) / d, 0.0, 1.0); var m0 = p[1] * 0.0; var m1 = p[1] * 0.0
	if i > 0: m0 = (q[1] - K[i - 1][1]) / (float(q[0]) - float(K[i - 1][0]))
	if i + 2 < K.size(): m1 = (K[i + 2][1] - p[1]) / (float(K[i + 2][0]) - float(p[0]))
	var u2 := u * u; var u3 := u2 * u; return p[1] * (2.0 * u3 - 3.0 * u2 + 1.0) + m0 * (d * (u3 - 2.0 * u2 + u)) + q[1] * (3.0 * u2 - 2.0 * u3) + m1 * (d * (u3 - u2))
static func _bosse(x: float, a: float, z: float) -> float: return sin(clampf((x - a) / (z - a), 0.0, 1.0) * PI)
static func _un_pas(a: Vector3, z: Vector3, u: float, h: float) -> Vector3: return a.lerp(z, smoothstep(0.0, 1.0, u)) + Vector3.UP * h * sin(clampf(u, 0.0, 1.0) * PI)
static func _main(a: Array, z: Array, u: float) -> Array: return [(a[0] as Vector3).lerp(z[0], u), (a[1] as Vector3).normalized().lerp((z[1] as Vector3).normalized(), u), (a[2] as Vector3).normalized().lerp((z[2] as Vector3).normalized(), u), lerpf(a[3], z[3], u)]
func _a_plat(Z: Transform3D, p: Vector3) -> Vector3: var w := Z * p; w.y = b.city.ground_y(w + Vector3.UP * 0.6) + 0.105; return Z.affine_inverse() * w
static func _repere(a: Dictionary, X: Transform3D) -> Dictionary:
	var h := []; var f := []; var Q := X.basis
	for s in 2: h.append([X * (a.h[s][0] as Vector3), Q * (a.h[s][1] as Vector3), Q * (a.h[s][2] as Vector3), a.h[s][3]]); f.append([X * (a.f[s][0] as Vector3), a.f[s][1]])
	return {hip = X * (a.hip as Vector3), tilt = a.tilt, h = h, f = f, reg = a.reg, pole = a.get("pole", Vector3(0.42, 0.75, 0.55))}
func enjambe(x: float) -> void:
	x = clampf(x, 0.0, 1.0); var Z := _base(); var S := _repere(selle(), Z.affine_inverse() * b.chassis.global_transform.orthonormalized()); var sg := b.fall_dir; var s := 0 if sg > 0.0 else 1; var o := 1 - s      # s : jambe qui passe, o : jambe d'appui
	var hs: Vector3 = S.hip; var hz := hs.z; var psi0 := wrapf(T0.basis.get_euler().y - b.yaw, -PI, PI); var psi := psi0 * (1.0 - smoothstep(0.03, 0.36, x)) + sg * 0.10 * _bosse(x, 0.34, 0.72)
	var zc := hz + (0.16 if b.box_case.visible else 0.36); var yc := maxf(hs.y + 0.17, 1.05); var A := _a_plat(Z, Vector3(sg * 0.35, 0, hz - 0.12)); var B1 := _a_plat(Z, Vector3(sg * 0.56, 0, hz + 0.16))
	# bassin, buste, bascule
	var hip: Vector3 = _cle([[0.0, Pa.hip], [0.16, Vector3(sg * 0.52, 0.900, hz - 0.06)], [0.34, Vector3(sg * 0.37, 0.880, hz - 0.08)], [0.50, Vector3(sg * 0.30, 0.945, hz - 0.11)], [0.62, Vector3(sg * 0.22, 0.960, hz - 0.11)], [0.76, Vector3(sg * 0.09, maxf(hs.y + 0.07, 0.95), hz - 0.05)], [0.91, Vector3(hs.x, hs.y - 0.020, hz + 0.004)], [1.0, hs]], x)
	var tilt: float = _cle([[0.0, float(Pa.tilt)], [0.16, 0.16], [0.34, 0.38], [0.50, 0.56], [0.62, 0.50], [0.76, lerpf(0.32, S.tilt, 0.6)], [0.91, float(S.tilt) + 0.05], [1.0, float(S.tilt)]], x)
	var hr: float = sg * float(_cle([[0.0, 0.0], [0.34, -0.05], [0.50, 0.34], [0.62, 0.36], [0.76, 0.12], [0.91, 0.0], [1.0, 0.0]], x))
	# pied d'appui : un pas vers la moto, il porte tout le poids pendant le passage, puis rejoint sa place
	var fo := [Vector3.ZERO, 0.0, 0.0]; var fs := [Vector3.ZERO, 0.0, 0.0]; var u1 := clampf((x - 0.03) / 0.13, 0.0, 1.0); var u2 := clampf((x - 0.86) / 0.12, 0.0, 1.0); var fin: Vector3 = S.f[o][0]; var tal := _bosse(x, 0.42, 0.80)
	fo[0] = _un_pas(Pa.f[o][0], A, u1, 0.06) if u2 <= 0.0 else _un_pas(A, fin, u2, 0.045); fo[0] += Vector3.UP * 0.035 * tal; fo[1] = lerpf(float(Pa.f[o][1]), 0.0, u1) + 0.35 * sin(u1 * PI) + 0.30 * tal + lerpf(0.0, float(S.f[o][1]), u2) + 0.20 * sin(u2 * PI); fo[2] = psi0 * (1.0 - smoothstep(0.03, 0.16, x)) - psi
	# jambe qui passe
	var v1 := clampf((x - 0.15) / 0.14, 0.0, 1.0); var fz: Vector3 = S.f[s][0]; var fa: float = S.f[s][1]
	if x <= 0.34: fs[0] = _un_pas(Pa.f[s][0], B1, v1, 0.06); fs[1] = lerpf(float(Pa.f[s][1]), 0.0, v1) + 0.35 * sin(v1 * PI)
	else:
		fs[0] = _cle([[0.34, B1], [0.45, Vector3(sg * 0.43, 0.48, zc + 0.15)], [0.55, Vector3(sg * 0.12, yc, zc)], [0.66, Vector3(-sg * 0.20, yc - 0.10, zc - 0.08)], [0.81, fz]], x)
		fs[1] = _cle([[0.34, 0.0], [0.45, 0.85], [0.58, 0.95], [0.73, 0.45], [0.83, fa]], x)
	fs[2] = psi0 * (1.0 - smoothstep(0.15, 0.29, x)) - psi * (1.0 - smoothstep(0.34, 0.45, x))
	if beq > 0.0 and x > 0.96: var g0: Array = fs if s == 0 else fo; g0[0] += Vector3(0.05, 0.05, 0.17) * sin(beq * PI)
	# mains : la plus proche tient la poignee du debut a la fin, l'autre s'appuie sur la selle ou le reservoir pendant que la jambe passe
	var sport: bool = (b.D.pole as Vector3).y < 0.5; var app := [Vector3(sg * 0.05, hs.y + (0.05 if sport else -0.04), hz - 0.37), Vector3(-sg * 0.25, -0.30, -1.0), Vector3(0, -1, 0.25), 0.22]
	var H := [[], []]; H[o] = _main(Pa.h[o], S.h[o], smoothstep(0.02, 0.17, x)); H[s] = _main(_main(Pa.h[s], app, smoothstep(0.05, 0.24, x)), S.h[s], smoothstep(0.62, 0.82, x))
	var G := [Vector3.ZERO, Vector3.ZERO]; var pa_: Vector3 = Pa.get("pole", Vector3(0.20, 0.35, 0.9)); var droit := Vector3(0.20, 0.25, 0.95); var base := pa_.lerp(droit, smoothstep(0.04, 0.20, x)); G[o] = base.lerp(S.pole, smoothstep(0.80, 0.98, x)); G[s] = base.lerp(Vector3(1.0, 0.42, 0.20), smoothstep(0.35, 0.50, x)).lerp(S.pole, smoothstep(0.66, 0.86, x))
	# tout passe dans le repere du corps, qui pivote de l'un a l'autre
	var R := Basis(Vector3.UP, -psi); var F := [fs, fo] if s == 0 else [fo, fs]
	for i in 2: F[i][0] = R * (F[i][0] as Vector3); H[i] = [R * (H[i][0] as Vector3), R * (H[i][1] as Vector3), R * (H[i][2] as Vector3), H[i][3]]
	P = {hip = R * hip, tilt = tilt, h = H, f = F, reg = lerpf(Pa.reg, S.reg, smoothstep(0.1, 0.9, x)) + 0.10 * _bosse(x, 0.1, 0.8), pole = S.pole, genoux = G, hanche = Vector3(0, 0, hr), roul = -hr * 0.9}
	_pose(Z * Transform3D(Basis(Vector3.UP, psi), Vector3.ZERO)); pos = _sol(Z * hip)
## --- PC : le pilote est un corps physique, la moto glisse, pivote et se cabre avant de se coucher ---
var corps: Pantin; var mv := Vector3.ZERO; var wz := 0.0; var cab := 0.0; var cabv := 0.0; var tr := 0.0; var film := false; var v_choc := 0.0; var frontal := false
func physique(d: Vector3, n: Vector2, v0: float, glissade: bool) -> void:
	var r: Rider = b.rider; var f := Vector3(d.x, 0, d.z).normalized() if d.length() > 0.5 else b.fwd(); var n3 := Vector3(n.x, 0, n.y); v_choc = v0; film = true; frontal = not glissade
	var w := Vector3.UP.cross(f) * (2.0 + v0 * 0.055) if frontal else f * (-b.fall_dir * 2.2); w += Vector3.UP * b.fall_dir * (1.4 if frontal else 0.6)
	corps = Pantin.new(b.city, b.life, Pantin.points(r), fl, w, minf(b.wet, 1.0))
	if frontal:      # les mains lachent le guidon, les jambes trainent derriere
		for i in [Pantin.PG, Pantin.PD, Pantin.GG, Pantin.GD]: corps.p[i] += f * 1.4 * Pantin.PAS
		var vn := maxf(0.0, -d.dot(n3.normalized())) if n3.length() > 0.1 else 0.0; mv = (d + n3.normalized() * vn) * 0.42 + n3.normalized() * vn * 0.10; cabv = clampf(vn * 0.13, 0.0, 3.6); wz = -b.fall_dir * (0.9 + v0 * 0.045)
	else: mv = d.limit_length(33.0) * 0.72; wz = b.fall_dir * (0.35 + v0 * 0.012)
	mv.y = 0.0; et = "pantin"; te = 0.0; journal = ["pantin"]
func _pantin(dt: float) -> void:
	var r: Rider = b.rider; cabv -= 9.5 * dt; cab = maxf(0.0, cab + cabv * dt); if cab <= 0.0 and cabv < 0.0: cabv = 0.0
	var frein := (8.4 if frontal else 11.0) * lerpf(1.0, 0.70, minf(b.wet, 1.0)); var L := mv.length(); mv = mv.normalized() * maxf(0.0, L - frein * dt); b.position += mv * dt; b.yaw += wz * dt; wz = move_toward(wz, 0.0, dt * (1.2 + 2.6 * float(L < 1.0)))
	b.v = mv.length(); b.rotation.y = b.yaw; b.gy = b.city.ground_y(b.position); b.position.y = b.gy; b._wall_only(); _degage(dt)
	var dc := Basis(Vector3.UP, b.yaw) * Vector3(b.fall_dir, 0, 0); if te > 0.5 and te < 6.0 and b.get_parent().get("garde") != null and b.get_parent().garde.mur(b.position, b.position + dc * 1.40): b.position -= dc * 1.3 * dt      # contre un mur ou une voiture garee : elle rebondit vers la chaussee
	if b.fall > 0.18: b.deg.racle(b.fall_dir, b.v, dt)
	couche_t += dt * (1.0 if cab < 0.05 else 0.35); _couche(1.0 - exp(-pow(maxf(0.0, couche_t - (0.10 if frontal else 0.0)) * 4.2, 1.6)))
	b.spin -= dt * 14.0 * maxf(0.0, 1.0 - b.fall * 0.5); b.rwheel.rotation.x = b.spin
	if te > 3.4: film = false
	corps.evite = [b.position + Vector3.UP * lerpf(0.55, 0.30, k_moto), b.fwd(), 0.75] if b.fall > 0.32 else null; corps.avance(dt)
	if corps.choc > 2.6 and te - bruit > 0.16: bruit = te; coup.emit(corps.centre(), corps.choc)
	pos = Vector3(corps.x[Pantin.BA].x, corps.sol[Pantin.BA], corps.x[Pantin.BA].z); r.global_transform = Transform3D(Basis(Vector3.UP, yw), pos); corps.applique(r)
	if corps.t > 1.0 and corps.t < 7.0 and corps.x[Pantin.BA].y - corps.sol[Pantin.BA] > 0.42:      # reste sur un capot ou un coffre : il glisse du cote le plus proche
		for c in b.life._near(pos):
			var e := corps.x[Pantin.BA] - (c.pos as Vector3); var cr := Vector3(-c.dir.z, 0, c.dir.x); var fe := e.dot(c.dir); var se := e.dot(cr); if absf(fe) > c.hl + 0.9 or absf(se) > c.hw + 0.9 or absf(e.y) > 3.0: continue
			var n: Vector3 = c.dir * signf(fe) if c.hl - absf(fe) < c.hw - absf(se) else cr * signf(se); corps.pousse(n * 7.5 * dt); corps.calme = 0.0; break
	if corps.fini() and b.v < 0.2 and te > 1.0 and not film: b.v = 0.0; _du_sol()
signal coup(p: Vector3, f: float)
var couche_t := 0.0; var bruit := -1.0
## le corps est immobile : la capture « se relever » part exactement de la position ou il est tombe
func _du_sol() -> void:
	var r: Rider = b.rider; Rider.clips_pilote(); clip = Rider.CLR.ventre if corps.sur_le_ventre() else Rider.CLR.dos
	r.fondu_k = 1.0; r.global_transform = Transform3D(Basis.IDENTITY, Vector3.ZERO); r.joue(clip, 0.0, Rider.bassin(clip, 0.0)); var q := Pantin.points(r); var dl := q[Pantin.CO] - q[Pantin.BA]; var dm := corps.cap_tete()
	yw = atan2(-dm.x, -dm.z) - atan2(-dl.x, -dl.z); var h := Basis(Vector3.UP, yw) * q[Pantin.BA]; pos = _sol(Vector3(corps.x[Pantin.BA].x - h.x, corps.sol[Pantin.BA] + 0.2, corps.x[Pantin.BA].z - h.z))
	r.global_transform = Transform3D(Basis(Vector3.UP, yw), pos); corps.applique(r); _raccord(0.75); _va("leve")
func _degage(dt: float) -> void:      # la moto couchee ne reste pas dans une voiture
	for c in b.life._near(b.position) if b.life != null else []:
		if absf(b.position.y - c.pos.y) > 2.5 or b.position.distance_squared_to(c.pos) > 42.0: continue
		var r := Vector3(-c.dir.z, 0, c.dir.x); var bf := b.fwd(); var bc := bf.cross(Vector3.UP) * b.fall_dir * k_moto; var pire := 0.0; var pn := Vector3.ZERO
		for q: Vector3 in [Vector3.ZERO, bf * 0.85, bf * -0.85, bc * 0.55, bc * 0.95 + bf * 0.35, bc * 0.80 - bf * 0.45, bc * 1.32]:
			var d: Vector3 = b.position + q - c.pos; var f := d.dot(c.dir); var s := d.dot(r); var ma := 0.40 if q.length() > 0.1 else 0.50; var ex: float = c.hl + ma - absf(f); var ey: float = c.hw + ma - absf(s); if ex <= 0.0 or ey <= 0.0: continue
			if minf(ex, ey) > pire: pire = minf(ex, ey); pn = c.dir * signf(f) if ex < ey else r * signf(s)
		if pire <= 0.0: continue
		b.position += pn * minf(pire, 9.0 * dt); var vn := mv.dot(pn); if vn < 0.0: mv -= pn * vn * 1.15
## le pilote debout ne traverse jamais une voiture
func _hors_auto(p: Vector3, ma := 0.36) -> Vector3:
	for c in b.life._near(p) if b.life != null else []:
		var d: Vector3 = p - c.pos; if absf(d.y) > 2.2: continue
		var r := Vector3(-c.dir.z, 0, c.dir.x); var f := d.dot(c.dir); var s := d.dot(r); var ex: float = c.hl + ma - absf(f); var ey: float = c.hw + ma - absf(s); if ex > 0.0 and ey > 0.0: return c.dir * signf(f) * ex if ex < ey else r * signf(s) * ey
	return Vector3.ZERO
func _choisit() -> void:      # projete vite vers l'avant : a plat ventre ; sinon sur le dos
	Rider.clips_pilote(); clip = Rider.CLR.ventre if Vector2(fl.x, fl.z).length() > 13.0 else Rider.CLR.dos
	var L := Vector2(fl.x, fl.z).length(); tours = float(clampi(roundi((L - 6.0) / 7.5), 0, 3)); duree = 0.55 + 0.42 * tours; cote = b.fall_dir
func _sol(p: Vector3) -> Vector3: return Vector3(p.x, b.city.ground_y(p + Vector3.UP * 0.6), p.z)
## ancre : du bassin (pos pendant la glissade) vers le point ou il sera debout
func _ancre() -> Vector3: var h: Vector3 = clip.pos[0]; return Basis(Vector3.UP, yw) * Vector3(h.x, 0, h.z)
## appuis : chaque pied reste plante dans le monde et ne bouge que par un vrai pas
func _appuis(dt: float) -> void:
	var I := Transform3D(Basis(Vector3.UP, yw), pos)
	if pl.is_empty(): for s in 2: pl.append({p = b.rider.pied(s), a = b.rider.pied(s), c = b.rider.pied(s), t = 1.0})
	for s in 2:
		var q: Dictionary = pl[s]; var veut: Vector3 = I * (P.f[s][0] as Vector3); var autre: Dictionary = pl[1 - s]
		if q.t >= 1.0 and autre.t >= 0.75 and Vector2(q.p.x - veut.x, q.p.z - veut.z).length() > 0.17: q.a = q.p; q.t = 0.0
		if q.t < 1.0:
			q.t = minf(1.0, q.t + dt / 0.30); var x := smoothstep(0.0, 1.0, q.t); q.c = veut; q.p = (q.a as Vector3).lerp(q.c, x) + Vector3.UP * 0.09 * sin(x * PI)
		P.f[s] = [I.affine_inverse() * (q.p as Vector3), P.f[s][1] + 0.45 * sin(clampf(q.t, 0.0, 1.0) * PI)]
func tick(dt: float) -> void:
	te += dt; var p0 := pos; var r: Rider = b.rider; r.fondu_k = minf(1.0, r.fondu_k + dt / fond)
	match et:
		"pantin": _pantin(dt); return
		"glisse":      # moto et pilote glissent chacun de leur cote et s'arretent a peu pres ensemble
			if clip.is_empty(): _choisit(); _raccord(0.42)
			var d := FREIN * lerpf(1.0, 0.72, minf(b.wet, 1.0)); b.v = move_toward(b.v, 0.0, dt * d); b.position += cap * b.v * dt; b.yaw += b.v * 0.012 * dt;      # elle pivote en glissant, sans devier
			b.rotation.y = b.yaw; b.gy = b.city.ground_y(b.position); b.position.y = b.gy; b._wall_only()
			var dc := Basis(Vector3.UP, b.yaw) * Vector3(b.fall_dir, 0, 0); var gene: bool = b.city.blocked(Vector2(b.position.x, b.position.z), Vector2(b.position.x + dc.x * 1.6, b.position.z + dc.z * 1.6))
			if gene and te > 0.2 and te < 4.0: b.position -= dc * minf(1.6, 0.5 + te) * dt      # couchee contre un mur : elle rebondit vers la chaussee, il faut la place de la relever
			if b.fall > 0.18: b.deg.racle(b.fall_dir, absf(b.v), dt)
			_couche(1.0 - exp(-b.fall * 6.0)); b.spin -= dt * 14.0 * maxf(0.0, 1.0 - b.fall * 0.5); b.rwheel.rotation.x = b.spin
			fl.y -= 9.8 * dt; var g := pos + fl * dt; if b.city.blocked(Vector2(pos.x, pos.z), Vector2(g.x, g.z)): g.x = pos.x; g.z = pos.z; fl.x *= -0.2; fl.z *= -0.2
			var so := b.city.ground_y(Vector3(g.x, maxf(g.y, b.gy) + 0.6, g.z)); var H := Vector2(fl.x, fl.z); var L := H.length()
			if g.y <= so: g.y = so; fl.y = absf(fl.y) * 0.18 if fl.y < -1.2 else 0.0; H = H.normalized() * maxf(0.0, L - dt * clampf(L * L / (2.0 * maxf(0.6, b.v * b.v / (2.0 * d))), 3.5, 15.0)); fl.x = H.x; fl.z = H.y
			pos = g; var h: Vector3 = clip.pos[0]; r.joue(clip, 0.0, Vector3(0, h.y, 0))
			# il roule sur lui-meme : vite au contact du sol, puis le corps se cale
			var u := clampf((te - 0.16) / duree, 0.0, 1.0); var ro := cote * tours * TAU * (1.0 - pow(1.0 - u, 1.9)); var ce := Vector3(0, h.y, 0); var ax := Vector3(-sin(clip.tete), 0, -cos(clip.tete)); var B := Basis(ax.normalized(), ro); var T := Transform3D(Basis(Vector3.UP, yw), pos) * Transform3D(B, ce - B * ce + Vector3.UP * 0.13 * absf(sin(ro)))
			var w := smoothstep(0.0, 0.40, te); r.global_transform = Transform3D(B0.slerp(T.basis.orthonormalized(), w) if te < 0.40 else T.basis, T.origin)
			if te > 0.9 and u >= 1.0 and (not gene or te > 4.0) and L < 0.35 and absf(b.v) < 0.25 and pos.y <= so + 0.05: b.v = 0.0; pos -= Basis(Vector3.UP, yw) * Vector3(-h.x, 0, -h.z); p0 = pos; _va("leve")
			return
		"leve":      # capture reelle : appui sur les mains, un genou, debout
			var f := minf(te * 1.42 * float(clip.fps), clip.n - 1.0); var q := _sol(pos); pos = Vector3(pos.x, q.y, pos.z); r.global_transform = Transform3D(Basis(Vector3.UP, yw), pos); r.joue(clip, f, Rider.bassin(clip, f))
			if Gfx.PC and te > 0.5: var ho := _hors_auto(pos); pos += ho.limit_length(1.3 * dt)
			if te > 0.35 and ch.is_empty() and not echec and te > att: _chemin()
			if f >= clip.n - 7.0 and not ch.is_empty(): _raccord(0.45); _va("marche"); ph = 0.0; al = 0.0; loin0 = _reste(0.0)
		"marche":
			if Gfx.PC and not ch.is_empty():
				ch[-1] = _monde(Vector3(b.fall_dir * 1.30, 0, -0.05)); var de: Vector3 = ch[k] - pos; de.y = 0.0
				if te > att and _hors_auto(pos + de.limit_length(0.55), 0.30) != Vector3.ZERO and de.length() > 0.25:      # une voiture barre le passage : il cherche un autre chemin, sinon il attend qu'elle parte
					att = te + 0.45; var av := ch; var ak := k; ch = []; _chemin(); gene_t += 0.45
					if ch.is_empty(): ch = av; k = ak; stop_m = true
					else: stop_m = false
				elif te > att: stop_m = false
				if stop_m: al = 0.0; r.joue(Rider.CLR.marche, 0.0, Rider.bassin(Rider.CLR.marche, 0.0)); if gene_t < 20.0: return
			var c: Vector3 = ch[k]; var z := Vector2(c.x - pos.x, c.z - pos.z); var L := z.length(); var loin := _reste(L); var fin_ := k >= ch.size() - 1
			var ec := absf(wrapf(atan2(-z.x, -z.y) - yw, -PI, PI)) if L > 0.05 else 0.0; yw += clampf(wrapf(atan2(-z.x, -z.y) - yw, -PI, PI), -dt * 4.2, dt * 4.2) if L > 0.30 else 0.0
			var but := (2.35 if loin0 > 4.5 and loin > 1.6 else 1.18) * clampf(1.25 - ec, 0.18, 1.0) * clampf(loin / 0.45, 0.45, 1.0); al = move_toward(al, but, dt * 4.0)
			var di := Vector2(-sin(yw), -cos(yw)); if L > 0.001: di = di.lerp(z / L, clampf(1.5 - L * 1.4, 0.35, 1.0)).normalized()      # il avance dans le sens ou il regarde
			var pa := minf(L, al * dt); pos.x += di.x * pa; pos.z += di.y * pa; pos = _sol(pos); r.global_transform = Transform3D(Basis(Vector3.UP, yw), pos)
			var M: Dictionary = Rider.CLR.marche if loin0 > 4.5 else Rider.CLR.boite; var C: Dictionary = Rider.CLR.court; var lm: float = absf(M.pos[-1].z - M.pos[0].z); var lc: float = absf(C.pos[-1].z - C.pos[0].z); var kc := smoothstep(1.35, 2.0, al) if loin0 > 4.5 else 0.0
			ph = fposmod(ph + pa / lerpf(lm, lc, kc), 1.0); var fm: float = ph * (M.n - 1.0); var fc: float = fposmod(ph + float(C.get("ph", 0.0)) - float(M.get("ph", 0.0)), 1.0) * (C.n - 1.0); var hm := Rider.bassin(M, fm); var hc := Rider.bassin(C, fc)
			r.joue(M, fm, Vector3(lerpf(hm.x, hc.x, kc), lerpf(hm.y, hc.y, kc), 0.0), C, fc, kc)
			if L < (0.05 if fin_ else 0.40): k += 1
			if k >= ch.size(): al = 0.0; _raccord(0.42); pl.clear(); _va("saisit")
			if te > 15.0 + gene_t: echec = true
		"saisit":      # il se tourne vers la moto a petits pas, se baisse et prend le guidon et la selle
			var ec := _tourne(_monde(Vector3(0, 0, -0.05)), dt, 3.6); var x := smoothstep(0.15, 0.85, te); P = _prises(); var haut := Vector3(0, 0.90, 0.02); P.hip = haut.lerp(P.hip, x); P.tilt = lerpf(0.10, P.tilt, x); _appuis(dt); _pied(); if te > 0.95 and ec < 0.10: _va("redresse")
		"redresse":      # l'effort est lent au depart, puis la moto passe le point d'equilibre ; il pousse sur les jambes et avance d'un pas
			var x := clampf(te / 1.55, 0.0, 1.0); x = x * x * (3.0 - 2.0 * x); var y := x * x * (1.55 - 0.55 * x); _couche(1.0 - y); var c := _monde(Vector3(b.fall_dir * lerpf(0.60, 1.30, k_moto), 0, -0.05)); pos.x = lerpf(pos.x, c.x, minf(1.0, dt * 14.0)); pos.z = lerpf(pos.z, c.z, minf(1.0, dt * 14.0)); yw = lerp_angle(yw, b.yaw + b.fall_dir * PI * 0.5, minf(1.0, dt * 10.0))
			P = _prises(); var ef := sin(clampf(te / 1.3, 0.0, 1.0) * PI); P.tilt += 0.10 * ef; P.reg += 0.12 * ef; _appuis(dt); _pied()
			if te >= 1.62: _couche(0.0); T0 = b.rider.global_transform; Pa = _dans_moto(); b.rider.fondu_k = 1.0; _va("enfourche")      # meme pose, repere de la moto : aucun a-coup
		"enfourche":      # les mains restent au guidon ; une jambe passe par l'arriere, au-dessus de la selle
			enjambe(te / 1.85)
			if te >= 1.90 and r.fondu_k >= 1.0: fini = true
			return
	saut = maxf(saut, Vector2(pos.x - p0.x, pos.z - p0.z).length())
var loin0 := 0.0; var Pa := {}
func _reste(L: float) -> float:
	var s := L if L > 0.0 else (pos.distance_to(ch[k]) if k < ch.size() else 0.0); for i in range(k + 1, ch.size()): s += ch[i - 1].distance_to(ch[i])
	return s
## la pose courante, exprimee dans le repere de la moto (cap et sol, sans la bequille)
func _dans_moto() -> Dictionary: return _repere(P, _base().affine_inverse() * T0)
func _tourne(c: Vector3, dt: float, vit: float) -> float:
	var d := c - pos; if Vector2(d.x, d.z).length() < 0.05: return 0.0
	var e := wrapf(atan2(-d.x, -d.z) - yw, -PI, PI); yw += clampf(e, -vit * dt, vit * dt); return absf(e)
## chemin jusqu'au cote ou la moto est couchee, en contournant l'avant ou l'arriere ; pas de place : remise en selle classique
var att := 0.0; var gene_t := 0.0; var stop_m := false; var essais := 0
func _chemin() -> void:
	if Gfx.PC and b.get_parent() != null and b.get_parent().get("garde") != null:      # le meme chercheur de chemin que pour aller voir un client : il contourne la moto et les voitures
		if pos.distance_to(b.position) > 32.0: echec = true; return
		var v := Visite.new(b.get_parent(), null); v.prox = b.life.cars.filter(func(c_): return c_.pos.distance_squared_to(pos) < 1300.0); var bt := _monde(Vector3(b.fall_dir * 1.30, 0, -0.05)); k = 0
		if v._dans_auto(bt) or b.get_parent().garde.mur(b.position, bt):      # pas la place de se tenir a cote : la moto glisse un peu de l'autre cote
			b.position -= (bt - b.position).limit_length(0.12)
		ch = v._chemin(pos, bt)
		if ch.is_empty(): essais += 1; att = te + 0.4; echec = essais > 26 and et == "leve"      # une dizaine de secondes : les voitures finissent par degager
		return
	var s := b.fall_dir; var l := Basis(Vector3.UP, -b.yaw) * (pos - b.position); var but := Vector3(s * 1.30, 0, -0.05); k = 0; var z0 := signf(l.z) if absf(l.z) > 0.05 else 1.0; echec = true
	if pos.distance_to(b.position) > 26.0: return
	for z: float in [z0, -z0]:
		ch = []
		if l.x * s < 0.9 and absf(l.z) < 1.5 or l.x * s < 0.0: ch.append(_monde(Vector3(clampf(l.x, -0.7, 0.7), 0, z * 1.65))); ch.append(_monde(Vector3(s * 1.25, 0, z * 1.35)))
		ch.append(_monde(but)); var a := pos; var libre := true
		for c in ch: libre = libre and not b.city.blocked(Vector2(a.x, a.z), Vector2(c.x, c.z)); a = c
		if libre: echec = false; return
	if OS.get_environment("DZ_LOG") == "1": print("CHUTE chemin bloque : pilote ", l, " cote ", s, " moto ", b.position)
