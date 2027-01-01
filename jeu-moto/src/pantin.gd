class_name Pantin
extends RefCounted
## Corps physique : seize points (articulations) relies par des longueurs fixes, soumis a la pesanteur, au frottement, aux murs et aux voitures.
## Il part de la pose et de la vitesse exactes du personnage au moment du choc ; rien n'est joue d'avance. Le squelette suit les points.
## Sert au pilote ejecte et aux passants renverses (squelettes « Bip01 », voir Rider).
enum {BA, TH, CO, TE, EG, CG, MG, ED, CD, MD, HG, GG, PG, HD_, GD, PD}      # bassin, thorax, cou, tete ; epaule, coude, main ; hanche, genou, pied (gauche, droite)
const ARTS := ["Pelvis", "Spine2", "Neck", "Head", "L UpperArm", "L Forearm", "L Hand", "R UpperArm", "R Forearm", "R Hand", "L Thigh", "L Calf", "L Foot", "R Thigh", "R Calf", "R Foot"]
const RAY := [0.125, 0.145, 0.08, 0.135, 0.085, 0.055, 0.045, 0.085, 0.055, 0.045, 0.10, 0.070, 0.060, 0.10, 0.070, 0.060]
const MAS := [13.0, 20.0, 3.0, 6.5, 3.5, 2.2, 1.2, 3.5, 2.2, 1.2, 8.0, 4.2, 2.0, 8.0, 4.2, 2.0]
## [a, b, raideur] : longueur gardee. Les diagonales souples laissent le buste plier et se tordre.
const TIGES := [[BA, TH, 1.0], [TH, CO, 1.0], [CO, TE, 1.0], [TH, EG, 1.0], [TH, ED, 1.0], [EG, ED, 1.0], [CO, EG, 1.0], [CO, ED, 1.0], [BA, HG, 1.0], [BA, HD_, 1.0], [HG, HD_, 1.0], [EG, CG, 1.0], [CG, MG, 1.0], [ED, CD, 1.0], [CD, MD, 1.0], [HG, GG, 1.0], [GG, PG, 1.0], [HD_, GD, 1.0], [GD, PD, 1.0],
	[TH, HG, 0.45], [TH, HD_, 0.45], [EG, HG, 0.10], [ED, HD_, 0.10], [EG, HD_, 0.10], [ED, HG, 0.10], [TE, TH, 0.30], [TE, EG, 0.10], [TE, ED, 0.10]]
## [a, b, part minimale de la longueur depliee] : butees des articulations
const BUTEES := [[EG, MG, 0.34], [ED, MD, 0.34], [HG, PG, 0.36], [HD_, PD, 0.36], [GG, GD, 0.20], [PG, PD, 0.14], [TH, GG, 0.42], [TH, GD, 0.42], [MG, TH, 0.36], [MD, TH, 0.36], [TE, BA, 0.80], [CO, BA, 0.84]]
const PAS := 1.0 / 120.0; const G := 9.81
var x := PackedVector3Array(); var p := PackedVector3Array(); var lon := PackedFloat32Array(); var mini := PackedFloat32Array(); var iw := PackedFloat32Array()
var ville: City; var vie: Life; var mu := 0.80; var t := 0.0; var calme := 0.0; var reste := 0.0; var choc := 0.0; var chocs := 0; var sol := PackedFloat32Array(); var vmax := 0.0; var haut := -1e9
var joueur: Array = []      # sa voiture, en plus de celles de la circulation : on roule sur le capot au lieu de la traverser
var evite = null      # [centre, avant, demi-longueur] : la moto couchee

static func points(r: Rider) -> PackedVector3Array:
	var o := PackedVector3Array(); var T := r.global_transform
	for n in ARTS:
		var q: Vector3 = r.gp[r.bi(n)].origin
		if n == "Head": q += (q - r.gp[r.bi("Neck")].origin).normalized() * 0.09
		o.append(T * Vector3(-q.x, q.y, -q.z))
	return o
## v : vitesse d'ensemble ; w : rotation d'ensemble (rad/s, axe monde) autour du bassin
func _init(c: City, l: Life, depart: PackedVector3Array, v: Vector3, w := Vector3.ZERO, mouille := 0.0) -> void:
	ville = c; vie = l; x = depart.duplicate(); mu = lerpf(0.82, 0.58, mouille)
	for i in x.size(): p.append(x[i] - (v + w.cross(x[i] - x[BA])) * PAS); iw.append(1.0 / MAS[i]); sol.append(0.0)
	for q in TIGES: lon.append(maxf(0.04, x[q[0]].distance_to(x[q[1]])))
	var L := func(a: int, b: int) -> float: return x[a].distance_to(x[b])
	for q in BUTEES:
		var d := 0.0
		match q[0]:
			EG: d = L.call(EG, CG) + L.call(CG, MG)
			ED: d = L.call(ED, CD) + L.call(CD, MD)
			HG: d = L.call(HG, GG) + L.call(GG, PG)
			HD_: d = L.call(HD_, GD) + L.call(GD, PD)
			TE: d = L.call(TE, CO) + L.call(CO, TH) + L.call(TH, BA)
			CO: d = L.call(CO, TH) + L.call(TH, BA)
			TH: d = L.call(TH, BA) + L.call(HG, GG)
			_: d = 0.9
		mini.append(d * q[2])
	_sols()
func pousse(v: Vector3, i0 := 0, i1 := 15) -> void: for i in range(i0, i1 + 1): p[i] -= v * PAS
func vitesse(i: int) -> Vector3: return (x[i] - p[i]) / PAS
func centre() -> Vector3: return (x[BA] + x[TH]) * 0.5
func _sols() -> void:      # hauteur du sol sous chaque partie du corps, une fois par image
	var h := func(i: int) -> float: return ville.ground_y(x[i] + Vector3.UP * 0.45)
	var a: float = h.call(BA); var b: float = h.call(TH); var c: float = h.call(TE); var d: float = h.call(MG); var e: float = h.call(MD); var f: float = h.call(PG); var g: float = h.call(PD)
	for q in [[BA, a], [HG, a], [HD_, a], [TH, b], [CO, b], [EG, b], [ED, b], [TE, c], [MG, d], [CG, d], [MD, e], [CD, e], [PG, f], [GG, f], [PD, g], [GD, g]]: sol[q[0]] = q[1]
func avance(dt: float) -> void:
	reste = minf(reste + dt, 0.05); _sols(); choc = 0.0; var V := _voitures(); haut = -1e9
	while reste >= PAS: reste -= PAS; t += PAS; _pas(V)
	_murs(); vmax = 0.0
	for i in x.size(): vmax = maxf(vmax, vitesse(i).length()); haut = maxf(haut, x[i].y - sol[i])
	calme = calme + dt if vmax < (0.55 if t < 3.0 else 0.9) else 0.0
func _pas(V: Array) -> void:
	var n := x.size(); var g := Vector3(0, -G * PAS * PAS, 0); var vc := (x[BA] - p[BA]) * 0.4 + (x[TH] - p[TH]) * 0.6
	for i in n:
		var d := x[i] - p[i]; d = d.lerp(vc, 0.012 if t < 2.2 else 0.06); p[i] = x[i]; x[i] += d * 0.9992 + g      # les muscles retiennent un peu les membres
	if t < 1.2: _reflexe(vc, g)
	for k in 7:
		for j in TIGES.size():
			var q: Array = TIGES[j]; var a: int = q[0]; var b: int = q[1]; var d := x[b] - x[a]; var L := d.length(); if L < 0.0001: continue
			var s := iw[a] + iw[b]; var c := d * ((L - lon[j]) / (L * s) * float(q[2])); x[a] += c * iw[a]; x[b] -= c * iw[b]
		for j in BUTEES.size():
			var q: Array = BUTEES[j]; var a: int = q[0]; var b: int = q[1]; var d := x[b] - x[a]; var L := d.length(); if L >= mini[j] or L < 0.0001: continue
			var s := iw[a] + iw[b]; var c := d * ((L - mini[j]) / (L * s) * 0.6); x[a] += c * iw[a]; x[b] -= c * iw[b]
		_plis()
	for i in n:
		for o in V: _voiture(i, o)
		if evite != null: _moto(i)
		var y := sol[i] + float(RAY[i]); if x[i].y >= y: continue
		var pen := y - x[i].y; var vy := (x[i].y - p[i].y) / PAS; x[i].y = y
		if vy < -1.2: choc = maxf(choc, -vy); chocs += 1; p[i].y = y + vy * PAS * 0.16      # rebond faible : un corps n'est pas une balle
		else: p[i].y = y
		var f := Vector3(x[i].x - p[i].x, 0, x[i].z - p[i].z); var L := f.length(); if L < 0.000001: continue
		var m := (mu if i != TE else mu * 0.6) * (pen + G * PAS * PAS * 0.8); x[i] -= f * minf(1.0, m / L)
## reflexe de chute : les mains vont chercher le sol dans le sens de la chute et la nuque retient la tete ; la force vient du buste
func _reflexe(vc: Vector3, g: Vector3) -> void:
	var w := 1.0 - smoothstep(0.7, 1.2, t); x[TE] -= g * 0.8 * w; var d := Vector3(vc.x, 0, vc.z); if d.length() < 0.5 * PAS: return
	d = d.normalized(); var c := (x[ED] - x[EG]).normalized(); var kf := 85.0 * PAS * PAS * w
	for q in [[MG, -0.16], [MD, 0.16]]:
		var i: int = q[0]; var e := (x[TH] + d * 0.44 + c * float(q[1]) + Vector3.DOWN * 0.30 - x[i]).limit_length(0.5); x[i] += e * kf; x[TH] -= e * kf * MAS[i] / MAS[TH]
## genoux et coudes ne plient que dans un sens
func _plis() -> void:
	var l := x[HG] - x[HD_]; var u := x[TH] - x[BA]; var av := l.cross(u).normalized(); if av == Vector3.ZERO: return      # avant du corps
	for q in [[HG, GG, PG, 1.0], [HD_, GD, PD, 1.0], [EG, CG, MG, -0.7], [ED, CD, MD, -0.7]]:
		var a: int = q[0]; var b: int = q[1]; var c: int = q[2]; var ax := (x[c] - x[a]).normalized(); var n := (av - ax * av.dot(ax)) * signf(q[3]); if n.length() < 0.25: continue
		n = n.normalized(); var h := (x[b] - (x[a] + x[c]) * 0.5).dot(n); if h > 0.012: continue
		var c2 := n * (0.012 - h) * 0.30; x[b] += c2 * 1.2; x[a] -= c2 * 0.5; x[c] -= c2 * 0.5
func _voitures() -> Array:
	var V := []; if not joueur.is_empty(): V.append(joueur)
	if vie == null: return V
	var o := centre()
	for c in vie._near(o):
		if c.pos.distance_squared_to(o) > 64.0 or absf(c.pos.y - o.y) > 3.0: continue
		V.append([c.pos, c.dir, Vector3(-c.dir.z, 0, c.dir.x), c.hl, c.hw, 1.45 if not c.big else 2.9, c.dir * c.v * PAS, c.big])
	return V
## caisse : capot bas a l'avant, pavillon au milieu ; on glisse dessus ou on bute contre
func _voiture(i: int, o: Array) -> void:
	var d := x[i] - (o[0] as Vector3); var f := d.dot(o[1]); var s := d.dot(o[2]); var r: float = RAY[i]; var ex: float = o[3] + r - absf(f); if ex <= 0.0: return
	var ey: float = o[4] + r - absf(s); if ey <= 0.0: return
	var k: float = f / o[3]; var h: float = o[5]; if not o[7]: h = lerpf(1.45, 0.88, smoothstep(0.28, 0.50, k)) if k > 0.0 else lerpf(1.45, 1.02, smoothstep(0.55, 0.82, -k))
	var ez := h + r - d.y; if ez <= 0.0: return
	var m := minf(ex, minf(ey, ez)); var n: Vector3 = Vector3.UP if m == ez else (o[1] * signf(f) if m == ex else o[2] * signf(s)); var v0 := x[i] - p[i]; x[i] += n * m
	var rel: Vector3 = v0 - o[6]; var vn := rel.dot(n); if vn < 0.0: choc = maxf(choc, -vn / PAS * 0.8)
	var tg := rel - n * vn; p[i] = x[i] - (o[6] + n * maxf(0.0, -vn * 0.10) + tg * 0.988)
func _moto(i: int) -> void:
	var d := x[i] - (evite[0] as Vector3); var a: Vector3 = evite[1]; var f := clampf(d.dot(a), -float(evite[2]), float(evite[2])); var q := d - a * f; var L := q.length(); var r := 0.27 + float(RAY[i]); if L >= r or L < 0.001: return
	x[i] += q / L * (r - L) * 0.5
func _murs() -> void:
	for i in [BA, TH, TE, MG, MD, GG, GD, PG, PD]:
		var r: float = RAY[i]; var a := Vector2(x[i].x, x[i].z)
		for w in ville.cell(a)[0]:
			var q := Geometry2D.get_closest_point_to_segment(a, w[0], w[1]); var d := a - q; var L := d.length(); var lim := r + (float(w[2]) if w.size() > 3 and w[3] == 5 else 0.0); if L >= lim or L < 0.0005: continue
			var n := Vector3(d.x / L, 0, d.y / L); var v := x[i] - p[i]; var vn := v.dot(n); x[i] += n * (lim - L); if vn < 0.0: choc = maxf(choc, -vn / PAS); v -= n * vn * 1.15
			p[i] = x[i] - v * 0.96; a = Vector2(x[i].x, x[i].z)
	# un mur mince ne se traverse pas, meme vite : le bassin sert de garde
	var b := Vector2(x[BA].x, x[BA].z)
	if garde_b != Vector2.INF and ville.blocked(garde_b, b):
		var back := Vector3(garde_b.x - b.x, 0, garde_b.y - b.y); for i in x.size(): x[i] += back; p[i] = x[i] - (x[i] - p[i]) * Vector3(-0.12, 1.0, -0.12)
		choc = maxf(choc, back.length() / PAS * 0.1); b = garde_b
	garde_b = b
var garde_b := Vector2.INF
func sur_le_ventre() -> bool: return (x[HG] - x[HD_]).cross(x[TH] - x[BA]).y < 0.0
func cap_tete() -> Vector3: var d := x[CO] - x[BA]; d.y = 0.0; return d.normalized() if d.length() > 0.05 else Vector3.FORWARD
func fini() -> bool: return calme > 0.40 or t > 9.0

## --- le squelette suit les points ---
static func _rep(cote: Vector3, h: Vector3) -> Basis: var y := h.normalized(); var z := cote.cross(y).normalized(); return Basis(y.cross(z), y, z)
func applique(r: Rider) -> void:
	var I := r.global_transform.affine_inverse(); var s := PackedVector3Array(); for q in x: var l := I * q; s.append(Vector3(-l.x, l.y, -l.z))
	for i in r.rest.size():
		var q := r.rest[i].basis.get_rotation_quaternion(); var nm := r.sk.get_bone_name(i); if nm.contains("Finger"): q = q * Quaternion(Vector3.BACK, 0.12 if nm.contains("Finger0") else 0.42)
		r.sk.set_bone_pose_rotation(i, q); r.sk.set_bone_pose_position(i, r.rest[i].origin)
	r._fk()
	var R := func(n: String) -> Vector3: return r.gp[r.bi(n)].origin
	var b0 := _rep(R.call("L Thigh") - R.call("R Thigh"), R.call("Spine2") - R.call("Pelvis")); var t0 := _rep(R.call("L UpperArm") - R.call("R UpperArm"), R.call("Neck") - R.call("Pelvis"))
	var db := _rep(s[HG] - s[HD_], s[TH] - s[BA]) * b0.inverse(); var dt := _rep(s[EG] - s[ED], s[CO] - s[BA].lerp(s[TH], 0.35)) * t0.inverse(); var qb := db.orthonormalized().get_rotation_quaternion(); var qt := dt.orthonormalized().get_rotation_quaternion()
	var pv := r.bi("Pelvis"); var rp := r.gp[pv]; r.sk.set_bone_pose_position(0, r.rest[0].origin + s[BA] - rp.origin); r._fk()
	var g := func(n: String, q: Quaternion) -> void: var i := r.bi(n); r._set_global_basis(i, Basis(q) * r._rest_global(i).basis); r._fk(i)
	g.call("Pelvis", qb); g.call("Spine", qb.slerp(qt, 0.30)); g.call("Spine1", qb.slerp(qt, 0.65)); g.call("Spine2", qt)
	var tn := _rep(s[EG] - s[ED], s[TE] - s[CO]) * _rep(Vector3.RIGHT, Vector3(0, 1, 0.12)).inverse(); var qn := tn.orthonormalized().get_rotation_quaternion(); g.call("Neck", qt.slerp(qn, 0.5)); g.call("Head", qt.slerp(qn, 0.9))
	for k in 2:
		var S: String = ["L ", "R "][k]; var e: int = EG + k * 3; var h: int = HG + k * 3
		r._limb(r.bi(S + "UpperArm"), r.bi(S + "Forearm"), r.bi(S + "Hand"), s[e + 2], s[e + 1] - (s[e] + s[e + 2]) * 0.5 + Vector3(0, 0, -0.01))
		r._limb(r.bi(S + "Thigh"), r.bi(S + "Calf"), r.bi(S + "Foot"), s[h + 2], s[h + 1] - (s[h] + s[h + 2]) * 0.5 + Vector3(0, 0, 0.01))
	r._habille()
