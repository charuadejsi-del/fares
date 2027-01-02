class_name Marcheur
extends RefCounted
## PC : le joueur a pied. Mouvements reels (captures Microsoft Rocketbox, licence MIT, tools/pc/agents/marche.gd) enchaines selon ce qu'il fait :
## repos, demarrage, marche, trot, course, arret sur le bon pied, demi-tour sur place. L'avance vient du mouvement lui-meme : les pieds ne glissent pas.
## Par-dessus : poids du corps (il penche au demarrage, au freinage, dans les virages), regard, pieds poses sur le vrai sol (trottoirs, pentes).
static var C := {}
const BOUCLES := ["marche", "vite", "trot", "court"]
static func charge() -> bool:
	if not C.is_empty(): return true
	var f := FileAccess.open("res://models/rider/marche.bin", FileAccess.READ)
	if f == null: return false
	var n := f.get_32(); C = bytes_to_var(f.get_buffer(f.get_length() - 4).decompress(n, FileAccess.COMPRESSION_ZSTD))
	for k in C: _prepare(C[k])
	return true
## vitesse du bassin, chevilles par rapport a lui, appuis au sol, rotation totale
static func _prepare(c: Dictionary) -> void:
	var n: int = c.n; var v := PackedFloat32Array(); var R := [PackedVector3Array(), PackedVector3Array()]; var S := [PackedByteArray(), PackedByteArray()]; var cp := PackedFloat32Array([0.0]); var av := 0; var mx := -9.0
	c.L = float(c.pos[n - 1].z - c.pos[0].z)
	for i in n:
		var a := maxi(i - 1, 0); var z := mini(i + 1, n - 1); v.append((c.pos[z].z - c.pos[a].z) * 30.0 / float(z - a))
		for k in 2:
			var P: PackedVector3Array = c.pieds[k]; var q := P[i]; var vp := Vector2(P[z].x - P[a].x, P[z].z - P[a].z).length() * 30.0 / float(z - a)
			S[k].append(1 if q.y < 0.135 and vp < 0.38 else 0); R[k].append(Vector3(q.x - c.pos[i].x, q.y, q.z - c.pos[i].z))
		if R[0][i].z > mx: mx = R[0][i].z; av = i
		if i > 0: cp.append(cp[i - 1] + wrapf(c.cap[i] - c.cap[i - 1], -PI, PI))
	c.v = v; c.rel = R; c.plat = S; c.av = float(av) / (n - 1); c.cap = cp; c.deb = 0; c.fin = n - 1      # partie utile d'un demi-tour
	var t := cp[n - 1]
	if absf(t) > 0.5:
		for i in n: if absf(cp[i]) < absf(t) * 0.03: c.deb = i
		for i in range(n - 1, -1, -1): if absf(cp[i]) > absf(t) * 0.93: c.fin = i

var r: Rider; var sk: Skeleton3D; var nb := 0; var noms: PackedStringArray = []; var repo: Array[Quaternion] = []; var _tab := {}
var et := "repos"; var nm := "repos"; var fr := 0.0; var ph := 0.0; var v := 0.0; var om := 0.0; var yaw := 0.0; var cad := 1.0; var ech := 1.0
var rot: Array[Quaternion] = []; var prec: Array[Quaternion] = []; var hp := Vector3.ZERO; var prec_h := Vector3.ZERO; var dq: Array[Quaternion] = []; var dh := Vector3.ZERO; var racc := 0.0; var rt := 9.0; var rd := 1.0
var rel := [Vector3.ZERO, Vector3.ZERO]; var vrel := [Vector3.ZERO, Vector3.ZERO]; var plat := [true, true]
var pen := Vector2.ZERO; var pv := Vector2.ZERO; var v1 := 0.0; var acc := 0.0; var tors := 0.0; var tete := Vector2.ZERO
var gk := [0.0, 0.0]; var inc := [0.0, 0.0]; var lk := [Vector2.ZERO, Vector2.ZERO]; var li := [false, false]; var lo := [Vector2.ZERO, Vector2.ZERO]; var bas := 0.0; var dy := 0.0
var air := 0.0; var flex := 0.0; var fv := 0.0; var souf := 0.0; var rph := 0.0; var vie_t := 0.0      # en l'air, flexion des genoux, essoufflement, respiration
var bal := Vector3.ZERO      # balancement du bassin, pour la camera
var pas := Callable()      # a chaque pose de pied : (pied, force)
var I := {}
func _init(r_: Rider) -> void:
	charge(); r = r_; sk = r.sk; nb = r.rest.size()
	for i in nb:
		var n: String = sk.get_bone_name(i).replace("Bip01 ", "").replace("Bip01", "Racine"); noms.append(n); var q := r.rest[i].basis.get_rotation_quaternion()
		if n.contains("Finger"): q = q * Quaternion(Vector3.BACK, 0.10 if n.contains("Finger0") else 0.34)
		repo.append(q); rot.append(q); prec.append(q); dq.append(Quaternion.IDENTITY)
	for n in ["Spine1", "Spine2", "Neck", "Head", "L Thigh", "L Calf", "L Foot", "R Thigh", "R Calf", "R Foot"]: I[n] = r.bi(n)
## part de la pose affichee, quelle qu'elle soit (il vient de sortir de la voiture, de descendre de la moto)
func prend(cap_: float) -> void:
	for i in nb: prec[i] = sk.get_bone_pose_rotation(i).normalized()
	prec_h = sk.get_bone_pose_position(0); yaw = cap_; et = "repos"; nm = "repos"; fr = 0.0; v = 0.0; v1 = 0.0; om = 0.0; pen = Vector2.ZERO; pv = Vector2.ZERO; racc = 0.35; li = [false, false]; lo = [Vector2.ZERO, Vector2.ZERO]; gk = [0.0, 0.0]; bas = 0.0; tete = Vector2.ZERO; tors = 0.0

## ---- ce qu'il fait ----
func _va(e: String, n: String, f: float, d: float) -> void: et = e; nm = n; fr = f; racc = d
func _part(vt: float) -> void:
	if vt < 1.2: _va("part", "part", 6.0, 0.18); cad = 1.55; return
	ph = fposmod(0.02 if randf() < 0.5 else 0.52, 1.0); v = maxf(v, 0.55); _va("boucle", "marche", 0.0, 0.17)      # il part tout de suite : le corps penche, les jambes suivent la vitesse
func _pivote(er: float) -> void:
	var a := absf(er); var n := ("g" if er > 0.0 else "d") + ("60" if a < 1.3 else "90" if a < 2.2 else "180"); var c: Dictionary = C[n]; _va("pivot", n, float(c.deb), 0.16); cad = (c.fin - c.deb) / 30.0 / (0.26 + 0.10 * a)
## l'arret part de l'image ou les pieds sont comme maintenant
func _arrete() -> void:
	var best := 1e9; var bn := ""; var bi := 0
	for n in (["arrete", "arrete_m"] if v < 2.0 else ["arrete_c", "arrete_c_m"]):
		var c: Dictionary = C[n]
		for i in range(0, int(c.n * 0.60)):
			var s: float = (c.v[i] - v) * (c.v[i] - v) * 0.05 + 0.0022 * (c.n - i)
			for k in 2: s += (c.rel[k][i] - rel[k]).length_squared() * 1.6 + ((c.rel[k][i + 1] - c.rel[k][i]) * 30.0 - vrel[k]).length_squared() * 0.010
			if s < best: best = s; bn = n; bi = i
	var v_: float = C[bn].v[bi]; cad = clampf(v / maxf(v_, 0.3), 1.25, 1.90); ech = clampf(v / maxf(v_ * cad, 0.2), 0.4, 1.6); _va("arret", bn, float(bi), 0.20)
## reprend la marche a la bonne phase
func _reprend() -> void:
	var n := "marche" if v < 1.9 else "trot"; var c: Dictionary = C[n]; var best := 1e9; var b := 0
	for i in c.n - 1:
		var s := 0.0; for k in 2: s += (c.rel[k][i] - rel[k]).length_squared() * 1.6 + ((c.rel[k][i + 1] - c.rel[k][i]) * 30.0 - vrel[k]).length_squared() * 0.010
		if s < best: best = s; b = i
	ph = fposmod(float(b) / (c.n - 1) - float(c.av) + float(C.marche.av), 1.0); _va("boucle", "marche", 0.0, 0.20)
## veut : direction voulue dans le monde (nulle : il s'arrete) ; vt : allure ; pente : tangente de la montee. Rend le deplacement de cette image.
func avance(dt: float, veut: Vector3, vt: float, pente := 0.0) -> Vector3:
	var a := veut.length() > 0.05; var er := wrapf(atan2(-veut.x, -veut.z) - yaw, -PI, PI) if a else 0.0; var c: Dictionary = C[nm]; var ot := 0.0
	vt *= 1.0 - clampf(pente * 0.9, -0.08, 0.45)
	match et:
		"repos":
			v = move_toward(v, 0.0, dt * 6.0); fr += dt * 30.0
			if fr >= c.n - 1: _va("repos", "repos2" if nm == "repos" and randf() < 0.6 else "repos", 0.0, 0.6)
			if a:
				if absf(er) > 1.9: _pivote(er)
				else: _part(vt)
		"pivot":      # demi-tour sur place : les pas de la capture, ajustes pour finir face a la direction voulue
			v = move_toward(v, 0.0, dt * 6.0); var f2 := minf(fr + dt * 30.0 * cad, c.fin); var q: float = _lit(c.cap, f2) - _lit(c.cap, fr); var reste: float = c.cap[c.fin] - _lit(c.cap, fr); var k := 1.0
			if a and absf(reste) > 0.06: k = clampf(er / reste, 0.0, 1.9)
			yaw += q * k; fr = f2; om = 0.0
			if a and absf(wrapf(er - q * k, -PI, PI)) < 0.16: _part(vt)
			elif fr >= c.fin - 0.01:
				if a: _part(vt)
				else: _va("repos", "repos", 0.0, 0.35)
		"part":
			if nm == "part": cad = lerpf(1.60, clampf(vt / 1.2, 1.0, 1.35), fr / (c.n - 1))
			fr = minf(fr + dt * 30.0 * cad, c.n - 1); v = maxf(maxf(_lit(c.v, fr), 0.0) * cad, minf(v, 2.0) if nm == "part_c" else 0.0); v = minf(v, maxf(vt * 1.04, 0.3)); ot = clampf(er * 7.0, -5.2, 5.2)
			if not a:
				if fr < 11.0: _va("repos", "repos", 0.0, 0.30)
				else: _arrete()
			elif fr >= c.n - 1.5: ph = 0.0; et = "boucle"; racc = 0.14
		"boucle":
			var vv := vt * (1.0 - 0.74 * smoothstep(0.7, 2.5, absf(er))); v = move_toward(v, vv, dt * ((5.0 if vt < 2.0 else lerpf(6.5, 3.6, clampf(v / 5.0, 0.0, 1.0))) if vv > v else 7.0)); ot = clampf(er * 6.5, -1.0, 1.0) * lerpf(6.4, 4.2, clampf(v / 5.0, 0.0, 1.0)) if absf(er) > 0.15 else er * 6.5 * 0.6
			if not a: _arrete()
		"arret":
			fr = minf(fr + dt * 30.0 * cad, c.n - 1); ech = lerpf(ech, 1.0, 1.0 - exp(-dt * 4.0)); cad = lerpf(cad, 1.75, 1.0 - exp(-dt * 4.0)); v = minf(maxf(_lit(c.v, fr), 0.0) * cad * ech, maxf(0.0, v - dt * (3.4 + 0.9 * v)))
			if a:
				if v > 0.55: _reprend()
				elif absf(er) > 1.9: _pivote(er)
				else: _part(vt)
			elif fr >= c.n - 1.5: _va("repos", "repos", 0.0, 0.35)
	if et != "pivot": om = move_toward(om, ot, dt * 42.0); var t := om * dt; yaw += t if not a or absf(t) < absf(er) or t * er < 0.0 else er
	return Vector3(-sin(yaw), 0, -cos(yaw)) * v * dt
static func _lit(t: PackedFloat32Array, f: float) -> float: var i := clampi(int(f), 0, t.size() - 1); return lerpf(t[i], t[mini(i + 1, t.size() - 1)], clampf(f - i, 0.0, 1.0))
## un mur, une voiture, quelqu'un : il ne continue pas a courir sur place, le buste encaisse
func bute(reel: float) -> void:
	var p := v - reel
	if p > 0.7: pv += Vector2(clampf(p * 1.3, 0.0, 3.4), 0.0)
	v = reel
	if et in ["part", "boucle", "arret"] and reel < 0.25: _va("repos", "repos", 0.0, 0.28)
## il amortit : les genoux plient selon la vitesse de la chute
func recoit(vy: float) -> void: fv += clampf(vy * 0.62, 0.0, 2.6); pv += Vector2(clampf(vy * 0.35, 0.0, 1.4), 0.0); li = [false, false]; racc = 0.16
func pousse(x: float, z: float) -> void: pv += Vector2(z, x)      # coup d'epaule : lateral, avant

## ---- la pose ----
func _table(n: String) -> Array:
	if not _tab.has(n):
		var c: Dictionary = C[n]; var T := []
		for b in nb:
			if not c.os.has(noms[b]): T.append(null); continue
			var w: PackedFloat32Array = c.os[noms[b]]; var Q: Array[Quaternion] = []
			for i in c.n: Q.append(Quaternion(w[i * 4], w[i * 4 + 1], w[i * 4 + 2], w[i * 4 + 3]).normalized())
			T.append(Q)
		_tab[n] = T
	return _tab[n]
func _echant(n: String, f: float, w: float) -> void:      # w = 1 : remplace ; sinon melange a la pose deja lue
	var c: Dictionary = C[n]; var T := _table(n); var i := clampi(int(f), 0, c.n - 1); var j := mini(i + 1, c.n - 1); var k := clampf(f - i, 0.0, 1.0)
	for b in nb:
		var q: Quaternion = repo[b]; var t = T[b]
		if t != null: q = (t[i] as Quaternion).slerp(t[j], k)
		rot[b] = q if w >= 1.0 else rot[b].slerp(q, w)
	var u: float = f / (c.n - 1); var p: Vector3 = (c.pos[i] as Vector3).lerp(c.pos[j], k); p.x -= (c.pos[-1].x - c.pos[0].x) * u; p.z = p.z - c.pos[0].z - c.L * u if n in BOUCLES else 0.0
	hp = p if w >= 1.0 else hp.lerp(p, w)
	for z in 2:
		var l: Vector3 = (c.rel[z][i] as Vector3).lerp(c.rel[z][j], k); rel[z] = l if w >= 1.0 else (rel[z] as Vector3).lerp(l, w)
		if w >= 0.5: plat[z] = c.plat[z][j if k > 0.5 else i] == 1
## sprint : les cuisses et les bras vont plus loin de part et d'autre de leur position moyenne
var fo := 1.0; var _moy: Array = []
func _allonge(a: float) -> void:
	if _moy.is_empty():
		var T := _table("court")
		for n in ["L Thigh", "R Thigh", "L UpperArm", "R UpperArm", "L Calf", "R Calf"]:
			var i := r.bi(n); if i < 0 or T[i] == null: continue
			var q: Quaternion = T[i][0]; var w := 1.0
			for x: Quaternion in T[i]: w += 1.0; q = q.slerp(x if q.dot(x) >= 0.0 else -x, 1.0 / w).normalized()
			_moy.append([i, q, 1.0 if n.contains("Thigh") else 0.75 if n.contains("Arm") else 0.45])
	for z in _moy:
		var q: Quaternion = z[1]; var x := rot[z[0]]; if q.dot(x) < 0.0: x = -x
		var d := (q.inverse() * x).normalized(); var ax := Vector3(d.x, d.y, d.z); if ax.length() < 0.002: continue
		rot[z[0]] = (q * Quaternion(ax.normalized(), 2.0 * acos(clampf(d.w, -1.0, 1.0)) * (1.0 + (a - 1.0) * float(z[2])))).normalized()
	for z in 2: rel[z] = Vector3(rel[z].x, rel[z].y, rel[z].z * a)
## pa : distance vraiment parcourue ; T : ou il est, droit ; sol : hauteur du sol en un point ; vue : regard voulu (lacet par rapport au corps, hauteur)
func pose(dt: float, pa: float, T: Transform3D, sol: Callable, vue: Vector2) -> void:
	var ar := rel.duplicate()
	if dt > 0.0:
		souf = clampf(souf + dt * (0.085 if v > 3.4 else -0.05), 0.0, 1.0); rph = fposmod(rph + dt * lerpf(1.35, 3.6, souf), TAU); vie_t += dt
		var na := maxi(1, ceili(dt / 0.01)); for i in na: fv += (-flex * 150.0 - fv * 17.0) * dt / na; flex = clampf(flex + fv * dt / na, -0.03, 0.34)
	if et == "boucle":
		var V := [1.01, 1.50, 2.39, 2.90]; var s := 0 if v < V[1] else 1 if v < V[2] else 2; var k := clampf((v - V[s]) / (V[s + 1] - V[s]), 0.0, 1.0); if s == 1: k = smoothstep(0.15, 0.75, k)      # entre marcher et courir, on ne reste pas
		var A: Dictionary = C[BOUCLES[s]]; var B: Dictionary = C[BOUCLES[s + 1]]; fo = 1.0 + 0.42 * smoothstep(2.7, 5.2, v); ph = fposmod(ph + pa / (lerpf(A.L, B.L, k) * fo), 1.0); var r0: float = C.marche.av
		_echant(BOUCLES[s], fposmod(ph + A.av - r0, 1.0) * (A.n - 1), 1.0)
		if k > 0.001: _echant(BOUCLES[s + 1], fposmod(ph + B.av - r0, 1.0) * (B.n - 1), k)
		if fo > 1.001: _allonge(fo)
	else: _echant(nm, fr, 1.0)
	if et == "pivot": var q := Quaternion(Vector3.UP, -_lit(C[nm].cap, fr)); rot[0] = q * rot[0]; hp = q * hp; for z in 2: rel[z] = q * (rel[z] as Vector3)
	if dt > 0.0: for z in 2: vrel[z] = (vrel[z] as Vector3).lerp(((rel[z] - ar[z]) / dt).limit_length(8.0), 0.6)
	# raccord : l'ecart avec la pose precedente s'efface en douceur
	if racc > 0.0:
		for b in nb: dq[b] = (prec[b] * rot[b].inverse()).normalized()
		dh = prec_h - hp; rd = racc; rt = 0.0; racc = 0.0
	if rt < rd:
		rt += dt; var u := clampf(rt / rd, 0.0, 1.0); var w := 1.0 - u * u * u * (u * (u * 6.0 - 15.0) + 10.0)
		for b in nb: rot[b] = (Quaternion.IDENTITY.slerp(dq[b], w) * rot[b]).normalized()
		hp += dh * w
	for b in nb: prec[b] = rot[b]
	prec_h = hp; bal = Vector3(-hp.x, hp.y - 0.90, 0.0)
	# le poids du corps : un ressort, pas une consigne
	var e := 1.0 - exp(-dt * 12.0); acc = lerpf(acc, clampf((v - v1) / maxf(dt, 0.004), -9.0, 7.0), e); v1 = v
	var but := Vector2(clampf(acc * (0.026 if et == "boucle" else 0.006), -0.12, 0.15) + 0.012 * v + 0.05 * smoothstep(2.9, 5.0, v), clampf(v * om / 9.81 * 0.70, -0.17, 0.17)); var n2 := maxi(1, ceili(dt / 0.012)); var h := dt / n2
	for i in n2: pv += ((but - pen) * 105.0 - pv * 11.5) * h; pen += pv * h
	pen = pen.clamp(Vector2(-0.16, -0.30), Vector2(0.42, 0.30)); var Le := Basis(Vector3.RIGHT, -pen.x) * Basis(Vector3.BACK, pen.y); var TL := T * Transform3D(Le, Vector3.ZERO); r.global_transform = TL; r.fondu_k = 1.0
	bas = lerpf(bas, clampf(minf(minf(gk[0], gk[1]), 0.0), -0.22, 0.0), 1.0 - exp(-dt * 9.0))
	for b in nb: sk.set_bone_pose_rotation(b, rot[b]); sk.set_bone_pose_position(b, r.rest[b].origin)
	sk.set_bone_pose_position(0, hp + Vector3.UP * (bas - flex)); r._fk()
	# le buste prepare le virage, la tete regarde ou il va
	tors = lerpf(tors, clampf(om * 0.085, -0.24, 0.24), 1.0 - exp(-dt * 7.0)); tete = tete.lerp(Vector2(clampf(vue.x, -1.05, 1.05), clampf(vue.y, -0.45, 0.45)), 1.0 - exp(-dt * 5.0)); var U := Vector3.UP; var X := Vector3.RIGHT
	var resp := sin(rph) * lerpf(0.011, 0.034, souf) * (1.0 - 0.5 * clampf(v / 3.0, 0.0, 1.0)); var reg := Vector2(0.10 * sin(vie_t * 0.31) + 0.07 * sin(vie_t * 0.83 + 1.0), 0.05 * sin(vie_t * 0.47 + 2.0)) * (1.0 - air)      # il respire, il regarde autour de lui
	r._turn(I["Spine1"], Quaternion(X, resp * 0.5 + souf * 0.05 * (1.0 - clampf(v, 0.0, 1.0)))); r._turn(I["Neck"], Quaternion(U, reg.x) * Quaternion(X, reg.y - resp * 0.6))
	r._turn(I["Spine1"], Quaternion(U, tors * 0.5) * Quaternion(X, pen.x * 0.35)); r._turn(I["Spine2"], Quaternion(U, tors * 0.5 + tete.x * 0.14)); r._turn(I["Neck"], Quaternion(U, tete.x * 0.33) * Quaternion(X, -tete.y * 0.4 - pen.x * 0.5)); r._turn(I["Head"], Quaternion(U, tete.x * 0.45) * Quaternion(X, -tete.y * 0.5 - pen.x * 0.5))
	# les pieds : poses sur le vrai sol, et tenus en place tant qu'ils portent
	var TI := TL.affine_inverse(); var Lk := Basis(U, PI) * Le * Basis(U, -PI)
	for k in 2:
		var S: String = ["L ", "R "][k]; var f: int = I[S + "Foot"]; var P0: Vector3 = r.gp[f].origin - Vector3.UP * (bas - flex); var w := T * r._s(P0); var B0: Basis = r.gp[f].basis.orthonormalized(); var x := Vector2(w.x, w.z)
		if plat[k] and air < 0.05:
			if not li[k]: li[k] = true; lk[k] = x + lo[k]; if pas.is_valid() and (v > 0.35 or et == "pivot"): pas.call(k, clampf(v / 3.6, 0.15, 1.0))
			lo[k] = (lk[k] as Vector2) - x
			if lo[k].length() > 0.16: lo[k] = (lo[k] as Vector2).limit_length(0.16); lk[k] = x + lo[k]
		else: li[k] = false; lo[k] = (lo[k] as Vector2) * exp(-dt * 13.0)
		x += lo[k]; var av := Vector3(-sin(yaw), 0, -cos(yaw)); var hs: float = sol.call(Vector3(x.x, T.origin.y, x.y)) - T.origin.y; if absf(hs) > 0.45 or air > 0.0: hs = 0.0
		if not plat[k] and air <= 0.0: var h2: float = sol.call(Vector3(x.x, T.origin.y, x.y) + av * 0.20) - T.origin.y; if absf(h2) < 0.45: hs = maxf(hs, h2)      # il leve le pied avant la bordure
		gk[k] = lerpf(gk[k], hs, 1.0 - exp(-dt * (16.0 if not plat[k] else 11.0)))
		var pt := 0.0; var hb: float = sol.call(Vector3(x.x, T.origin.y, x.y) + av * 0.13) - sol.call(Vector3(x.x, T.origin.y, x.y) - av * 0.07); if absf(hb) < 0.07: pt = atan(hb / 0.20)
		inc[k] = lerpf(inc[k], pt, 1.0 - exp(-dt * 10.0)); if air > 0.0: w.y += air * (0.17 if k == 0 else 0.25); x += Vector2(av.x, av.z) * air * (0.10 if k == 0 else -0.16)      # jambes repliees, l'une devant l'autre
		var cib := r._s(TI * Vector3(x.x, w.y + gk[k], x.y)); var A: Vector3 = r.gp[I[S + "Thigh"]].origin; var G: Vector3 = r.gp[I[S + "Calf"]].origin
		r._limb(I[S + "Thigh"], I[S + "Calf"], f, cib, (G - A.lerp(r.gp[f].origin, 0.5)) + Vector3(0, 0, 0.05)); r._set_global_basis(f, Lk.inverse() * Basis(X, -inc[k]) * B0); r._fk(f)
	r._habille()
