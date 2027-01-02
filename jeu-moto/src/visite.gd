class_name Visite
extends RefCounted
## PC : le pilote descend de la moto et va voir la personne a pied. Il sort le colis de la caisse, le remet en main propre, recoit l'argent,
## revient, range ce qu'on lui a donne et remonte en selle. Marche et enjambement viennent des memes captures et calculs que le relevage.
const REPOS := [[Vector3(-0.27, 0.80, -0.03), Vector3(0.05, -1, -0.12), Vector3(1, 0, 0), 0.45], [Vector3(0.27, 0.80, -0.03), Vector3(-0.05, -1, -0.12), Vector3(-1, 0, 0), 0.45]]
const ECART := 1.06
var g: Node; var b: Bike; var r: Rider; var n: Pnj; var m: Releve; var s := 1.0; var h: Node = null
var et := ""; var te := 0.0; var tps := 0.0; var fini := false; var file: Array = []; var pos := Vector3.ZERO; var yaw := 0.0; var caisse := true; var retour := false
var H: Array = REPOS.duplicate(true); var ti := -0.12; var rg := 0.04; var hz := 0.0      # mains, buste, regard, bassin en avant
var colis: MeshInstance3D; var ou := ""; var c := Vector3(0, 1.10, -0.34); var tz := Vector3(0.30, 0.17, 0.24); var lie := 1.0; var de := Transform3D.IDENTITY; var nc := Vector3(0, 1.17, -0.50)
var ch: Array = []; var k := 0; var al := 0.0; var ph := 0.0; var long0 := 0.0; var pk := 0.0; var bq := 0.0; var X := {}; var salut := false; var sens := ""; var journal: Array = []
var ca := 1.0; var pln := ""; var pt := 0.0; var cote := 1.0; var nr := 0; var der := ""; var bi_ou := ""

## ---- peut-il y aller ? ----
static func essaie(jeu: Node, q: Pnj, avec: bool, f := "", lourd := 0.0, box := true) -> Visite:
	if not Gfx.PIED or q == null or q.a == null or q.chute != null or jeu.bike.fall > 0.0 or absf(jeu.bike.v) > 1.4 or not jeu.garde.chase.is_empty() or jeu.garde.en_controle(): return null
	if q.position.distance_to(jeu.bike.position) > 17.0 or absf(q.position.y - jeu.bike.position.y) > 2.2: return null
	var v := Visite.new(jeu, q); var ko := 0; v.prox = jeu.life.cars.filter(func(c_): return c_.pos.distance_squared_to(q.position) < 900.0); var r0: Vector3 = v.b.fwd().cross(Vector3.UP); var s0 := 1.0 if r0.dot(q.position - v.b.position) >= 0.0 else -1.0
	for z: float in [s0, -s0]:
		v.s = z; var p: Vector3 = v._monte_pt(); if jeu.garde.mur(v.b.position, p) or v._dans_auto(p): continue
		var dep := v._caisse_pt() if avec else p; if avec and not v._libre(p, dep): continue
		for a: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
			var d := dep - q.position; d.y = 0.0; var w := q.position + d.normalized().rotated(Vector3.UP, a) * ECART; w.y = jeu.city.ground_y(w + Vector3.UP * 0.5)
			if ko > 2 or Pnj.prise(w, q, 0.75) or v._dans_auto(w) or jeu.garde.mur(q.position, w) or v._sur_moto(w, w): continue
			var L := v._chemin(dep, w)
			if L.is_empty(): ko += 1; continue
			v._pars(avec, L, f, lourd, box); return v
	return null
func _init(jeu: Node, q: Pnj) -> void: g = jeu; b = g.bike; r = b.rider; n = q; h = g.hawma if g.hawma != null and g.hawma.actif else null
func _monte_pt() -> Vector3: var p := b.position + Basis(Vector3.UP, b.yaw) * Vector3(s * 0.67, 0, 0.03); p.y = g.city.ground_y(p + Vector3.UP * 0.6); return p
func _caisse_pt() -> Vector3: var p := b.position + Basis(Vector3.UP, b.yaw) * Vector3(s * 0.72, 0, float(b.D.box.z)); p.y = g.city.ground_y(p + Vector3.UP * 0.6); return p
func _sur_moto(a: Vector3, z: Vector3) -> bool:
	var f := b.fwd() * 0.95; var q := Geometry2D.get_closest_points_between_segments(Vector2(a.x, a.z), Vector2(z.x, z.z), Vector2(b.position.x - f.x, b.position.z - f.z), Vector2(b.position.x + f.x, b.position.z + f.z)); return q[0].distance_to(q[1]) < 0.58
var prox: Array = []      # voitures des alentours, pour chercher un chemin sans tout relire
func _dans_auto(p: Vector3) -> bool:
	for c_ in prox:
		var d: Vector3 = p - c_.pos; if absf(d.y) < 2.2 and absf(d.dot(c_.dir)) < c_.hl + 0.42 and absf(d.dot(c_.dir.cross(Vector3.UP))) < c_.hw + 0.42: return true
	return false
func _libre(a: Vector3, z: Vector3) -> bool:
	if _sur_moto(a, z) or Pnj.entre(a, z, [n], 0.62) != null: return false
	var N := maxi(2, ceili(a.distance_to(z) / 0.6)); var q := a
	for i in range(1, N + 1):
		var p := a.lerp(z, i / float(N)); p.y = g.city.ground_y(p + Vector3.UP * 0.6)
		if absf(p.y - q.y) > 0.45 or g.garde.mur(q, p) or _dans_auto(p): return false
		q = p
	return true
## plus court chemin a pied : tout droit, sinon par les coins de la moto et autour des voitures garees
func _chemin(a: Vector3, z: Vector3) -> Array:
	if _libre(a, z): return [z]
	var R := Basis(Vector3.UP, b.yaw); var P: Array = [a]; for x in [-1.05, 1.05]: for y in [-1.75, 1.75]: P.append(b.position + R * Vector3(x, 0, y))
	for o: float in [2.6, -2.6, 4.6, -4.6, 7.0, -7.0]: P.append(a + R * Vector3(0, 0, o)); P.append(z + R * Vector3(0, 0, o))
	for q: Pnj in Pnj.tous:      # et autour des personnes debout
		if is_same(q, n) or Vector2(q.ici().x - z.x, q.ici().z - z.z).length() > 5.0 or absf(q.ici().y - z.y) > 1.6: continue
		for c in 4: P.append(q.ici() + Vector3(0.9, 0, 0).rotated(Vector3.UP, c * PI * 0.5 + PI * 0.25))
	P.append(z); var F := P.size() - 1; var D: Array = []; var O: Array = []; var V: Array = []
	for i in P.size(): D.append(1e9); O.append(-1); V.append(false)
	D[0] = 0.0
	for t in P.size():
		var i := -1
		for q in P.size():
			if not V[q] and D[q] < 1e8 and (i < 0 or D[q] + P[q].distance_to(z) < D[i] + P[i].distance_to(z)): i = q
		if i < 0: return []
		if i == F: break
		V[i] = true
		for q in P.size():
			if V[q]: continue
			var e: float = D[i] + P[i].distance_to(P[q]) + 0.15
			if e < D[q] and e < 26.0 and _libre(P[i], P[q]): D[q] = e; O[q] = i
	if D[F] > 1e8: return []
	var L: Array = []; var i := F
	while i > 0: L.push_front(P[i]); i = O[i]
	return L

## ---- deroulement ----
func _pars(avec: bool, L: Array, f: String, lourd: float, box: bool) -> void:
	Rider.clips_pilote(); caisse = box; var kd := Colis.genre(f, lourd); tz = Colis.TAILLE[kd]; colis = MeshInstance3D.new(); colis.mesh = Colis.modele(kd, f.contains("édicament") or f.contains("sirop")); colis.top_level = true; colis.visible = false; g.add_child(colis)
	if n.colis != null: nc = n.colis.position; n.pose_colis(); ou = "pnj"; n.geste = "donne"      # il l'attendait, le colis dans les mains
	ch_y = b.chassis.position.y; m = Releve.new(b, Vector3.ZERO); m.et = "visite"; b.fall_dir = s; m.k_moto = 0.0
	file = [["descend"]]; if _a_casque(): file.append(["casque", "ote"])
	if avec: file.append_array([["marche", [_caisse_pt()]], ["coffre", "prend"]])
	file.append_array([["marche", L], ["face"]]); _suivant()
func _suivant() -> void:
	if file.is_empty(): _fin(); return
	var q: Array = file.pop_front(); et = q[0]; te = 0.0; journal.append(et)
	match et:
		"descend":
			r.reparent(b, true); var z0 := m._sol(_monte_pt()); var de0 := -s * 1.15      # il finit debout, deja tourne vers l'endroit ou il va
			if not file.is_empty() and file[0][0] == "casque": de0 = s * 0.55      # a demi tourne vers la selle, ou il posera son casque
			elif not file.is_empty() and file[0][0] == "marche":
				for p_: Vector3 in file[0][1]:
					var dd := p_ - z0; if Vector2(dd.x, dd.z).length() > 0.45: var an := wrapf(atan2(-dd.x, -dd.z) - b.yaw, -PI, PI); de0 = -s * 1.25 if absf(an) > 2.3 else clampf(an, -1.25, 1.25); break
			m.pos = z0; m.yw = b.yaw + de0; m.T0 = Transform3D(Basis(Vector3.UP, m.yw), z0); m.P = _droit(); m.Pa = m._dans_moto(); xm = 1.0; _raccord(0.35)
		"marche": ca = s * (-1.0 if retour else 1.0); ch = q[1]; k = 0; al = 0.0; ph = 0.0; long0 = _reste(0.0); nr_m += 1; _raccord(0.35)
		"coffre": sens = q[1]; _raccord(0.40); m.pl.clear()
		"face": _raccord(0.45); m.pl.clear()
		"casque": sens = q[1]; tc = 0.0; _raccord(0.25); m.pl.clear()
		"tourne": _raccord(0.40); m.pl.clear()
		"remonte": m.pos = pos; m.yw = yaw; m.T0 = _T(); m.Pa = m._dans_moto(); xm = 0.0; r.fondu_k = 1.0; m.fond = 0.3
var pen := Vector2.ZERO; var xm := 1.0; var res_y := 0.0; var res_v := 0.0; var ch_y := 0.0      # avancement de l'enjambement, suspension qui se detend
func _droit() -> Dictionary: return {hip = Vector3(0, 0.915, 0), tilt = -0.12, h = REPOS.duplicate(true), f = [[Vector3(-0.125, 0.10, 0.03), 0.0], [Vector3(0.125, 0.10, -0.03), 0.0]], reg = 0.04, pole = Vector3(0.20, 0.35, 0.9)}
## la moto : bequille a gauche, et la caisse remonte quand il se leve, s'enfonce quand il s'assoit
func _moto(dt: float) -> void:
	bq = smoothstep(0.12, 0.48, te) if et == "descend" else 1.0 - smoothstep(1.72, 2.12, te) if et == "remonte" else 1.0
	var poids := smoothstep(0.70, 0.90, xm) if et in ["descend", "remonte"] else 0.0; var h_ := minf(dt, 0.033); res_v += ((0.026 * (1.0 - poids) - res_y) * 190.0 - res_v * 10.0) * h_; res_y += res_v * h_
	b.root.transform = Transform3D(Basis(Vector3.BACK, 0.10 * bq), Vector3.ZERO); b.chassis.position.y = ch_y + res_y
func _raccord(d: float) -> void: r.fige(); r.fondu_k = 0.0; m.fond = d
func rentre() -> void: pass      # marche libre (balade.gd)
func place() -> bool: return et == "face" and te > 0.5
func occupe() -> bool: return not X.is_empty()
## tout est dit : il range ce qu'il porte et repart
func repart() -> void:
	if retour or et != "face" or not X.is_empty(): return
	retour = true; if n != null: n.regard = b.position; if n.a != null: n.a.main_d = Vector3.INF
	if n != null and ou != "pnj": n.geste = "salut"
	var z := _monte_pt(); var L: Array; file = []; g.plan = {}; prox = g.life.cars.filter(func(c_): return c_.pos.distance_squared_to(pos) < 900.0 and c_.v < 1.0)
	var q := _caisse_pt() if ou == "pilote" else z; L = _chemin(pos, q)
	if L.is_empty(): L = [q]
	file.append(["marche", L])
	if ou == "pilote": file.append_array([["coffre", "range"], ["marche", [z]]])
	if _sans_casque(): file.append(["casque", "met"])
	file.append_array([["tourne"], ["remonte"]]); _suivant()
## remise en selle immediate (changement de moto, remorque, retour au menu)
func coupe() -> void: if not fini: _fin()
func _fin() -> void:
	fini = true; et = ""; X = {}; _recoiffe(); if is_instance_valid(colis): colis.queue_free()
	g.garde.pap.billets.visible = false; if is_instance_valid(n) and n != null and n.a != null: n.a.main_d = Vector3.INF; n.a.parle = false; if n.geste == "salut": n.geste = ""
	b.couvercle(0.0); b.reset_to(b.position, b.yaw); g.plan = {}; g.cam_pos = Vector3.ZERO
func _T() -> Transform3D: return Transform3D(Basis(Vector3.UP, yaw), pos)
func _local(p: Vector3) -> Vector3: return _T().affine_inverse() * p
func _presse() -> bool: return Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_UP) or g.cde("gaz") > 0.5
func _vise(p: Vector3, dt: float, v := 3.4) -> float:
	var d := p - pos; var e := wrapf(atan2(-d.x, -d.z) - yaw, -PI, PI); yaw += clampf(e * minf(1.0, dt * 9.0), -v * dt, v * dt); return absf(e)
func _sol(dt: float) -> void: var y: float = g.city.ground_y(pos + Vector3.UP * 0.6); pos.y = lerpf(pos.y, y, 1.0 - exp(-dt * 16.0)) if absf(pos.y - y) < 0.6 else y
func _reste(L: float) -> float:
	var q: float = L if L > 0.0 else pos.distance_to(ch[k]) if k < ch.size() else 0.0
	for i in range(k + 1, ch.size()): q += (ch[i - 1] as Vector3).distance_to(ch[i])
	return q
## ---- mains ----
func _bords(p: Vector3) -> Array: var x := tz.x * 0.5 + 0.018; return [[p + Vector3(-x, -0.01, 0.0), Vector3(0.05, 0.05, -1), Vector3(1, 0.06, 0), 0.14], [p + Vector3(x, -0.01, 0.0), Vector3(-0.05, 0.05, -1), Vector3(-1, 0.06, 0), 0.14]]
func _plat(p: Vector3, i: int) -> Array: return [p, Vector3(0.15 * (1.0 if i == 0 else -1.0), -0.15, -1), Vector3(0, -1, 0.1), 0.25]
func _mains(dt: float, but: Array, v := 9.0) -> void:
	var e := 1.0 - exp(-dt * v)
	for i in 2: H[i] = [(H[i][0] as Vector3).lerp(but[i][0], e), (H[i][1] as Vector3).normalized().lerp((but[i][1] as Vector3).normalized(), e), (H[i][2] as Vector3).normalized().lerp((but[i][2] as Vector3).normalized(), e), lerpf(H[i][3], but[i][3], e)]
func _debout(dt: float, but: Array, tilt := -0.12, reg := 0.04, v := 9.0) -> void:
	var e := 1.0 - exp(-dt * 6.0); _mains(dt, but, v); ti = lerpf(ti, tilt, e); rg = lerpf(rg, reg, e); _sol(dt); m.pos = pos; m.yw = yaw; var av := maxf(0.0, ti + 0.12)
	m.P = {hip = Vector3(0.014 * sin(tps * 0.8), 0.915 - 0.05 * av, 0.10 * av), tilt = ti + 0.012 * sin(tps * 1.9), h = [H[0], H[1]], f = [[Vector3(-0.125, 0.10, 0.03), 0.0], [Vector3(0.125, 0.10, -0.03), 0.0]], reg = rg, pole = Vector3(0.20, 0.35, 0.9)}
	m._appuis(dt); r.fondu_k = minf(1.0, r.fondu_k + dt / m.fond); m._pose(_T())
## ---- le casque : des qu'il est a pied il l'enleve a deux mains et le pose sur la selle ; il le reprend et le remet avant de repartir ----
var cas: Node3D = null; var tc := 0.0; var cb := AABB(); var c0 := Transform3D.IDENTITY
func _a_casque() -> bool: return Gfx.PC and b.auto == null and is_instance_valid(r) and r.helmet != null and r.helmet.visible
func _sans_casque() -> bool: return is_instance_valid(cas) and is_instance_valid(r) and not r.helmet.visible
func _copie_casque() -> void:
	cas = r.helmet.duplicate(); cb = AABB(); for q in cas.get_children(): if q is MeshInstance3D and q.mesh != null: cb = q.transform * q.mesh.get_aabb() if cb.size == Vector3.ZERO else cb.merge(q.transform * q.mesh.get_aabb())
	cas.visible = true
func _sur_selle() -> Transform3D:      # pose du casque sur la selle, visiere vers l'avant, tourne un peu vers lui
	var e := r.helmet.global_basis.get_scale().x if is_instance_valid(r) else 1.0; var B := Basis(Vector3.UP, 0.35 * s).scaled(Vector3.ONE * e); return b.chassis.global_transform * Transform3D(B, Vector3(0.05 * s, float(b.D.hip.y) - 0.02, float(b.D.hip.z) + 0.10) - B * Vector3(cb.get_center().x, cb.position.y, cb.get_center().z))
func _pose_casque() -> void:
	if not is_instance_valid(cas): return
	cas.top_level = false
	if cas.get_parent() == null: b.chassis.add_child(cas)
	elif cas.get_parent() != b.chassis: cas.reparent(b.chassis, false)
	cas.transform = b.chassis.global_transform.affine_inverse() * _sur_selle()
func _recoiffe() -> void:
	if is_instance_valid(cas): cas.queue_free(); if is_instance_valid(r) and r.helmet != null and b.auto == null: r.helmet.visible = true
	cas = null
func _casque_geste(dt: float) -> bool:
	if sens == "ote" and cas == null and not _a_casque() or sens == "met" and not _sans_casque(): return true
	if cas == null: _copie_casque(); cas.visible = false; g.add_child(cas); cas.top_level = true
	var ote := sens == "ote"; var cc := cb.get_center(); var S := _sur_selle(); var ec_ := _vise(S * cc, dt, 3.4); var I := _T().affine_inverse(); var T0 := I * (r.helmet.global_transform as Transform3D); var T3 := I * S; var K: Array = [T0 * cc, T0 * cc + Vector3(0, 0.215, -0.045), Vector3(0, 1.17, -0.37), T3 * cc]
	# u : 0 sur la tete, 1 au-dessus, 2 devant lui, 3 sur la selle
	var x := tc if ote else 2.30 - tc; if not (ec_ > 0.30 and tc > (1.15 if ote else 0.0) and tc < (1.40 if ote else 0.42)) or te > 4.0: tc += dt
	var u := smoothstep(0.50, 0.98, x) + smoothstep(0.92, 1.42, x) + smoothstep(1.36, 1.94, x); var i := mini(int(u), 2); var f := u - i; var ct: Vector3 = (K[i] as Vector3).lerp(K[i + 1], f)
	var q0 := T0.basis.get_rotation_quaternion(); var q3 := T3.basis.get_rotation_quaternion(); var qm := Quaternion(Vector3.RIGHT, -0.30) * q0; var qt := q0.slerp(qm, clampf(u, 0.0, 1.0)).slerp(q3, clampf(u - 1.2, 0.0, 1.8) / 1.8); var B := Basis(qt).scaled(T0.basis.get_scale())
	var tenu := x > 0.46 and x < 1.98      # le casque est dans ses mains
	if tenu:
		if cas.get_parent() != g:
			cas.reparent(g, true); _son("pick", -10.0)
		cas.top_level = true
		r.helmet.visible = false; cas.visible = true; cas.global_transform = _T() * Transform3D(B, ct - B * cc)
	elif ote and x >= 1.98 and cas.top_level: _pose_casque(); _son("choc", -27.0)
	elif not ote and x <= 0.46 and not r.helmet.visible: r.helmet.visible = true; cas.visible = false; _son("choc", -29.0)
	var w := cb.size.x * 0.5 * B.get_scale().x + 0.008; var k := smoothstep(0.7, 1.6, u); var but: Array = []; var li := smoothstep(0.06, 0.46, x) * (1.0 - smoothstep(1.98, 2.24, x))
	for j in 2:
		var sx := -1.0 if j == 0 else 1.0; var pr: Array = [ct + Vector3(sx * w, -0.050, lerpf(0.005, 0.02, k)), Vector3(-0.12 * sx, 0.92, -0.35).lerp(Vector3(0.0, -0.18, -1.0), k).normalized(), Vector3(-sx, 0.10, 0.0), 0.30]; but.append(Releve._main(REPOS[j], pr, li))
	_debout(dt, but, lerpf(-0.10, 0.34, smoothstep(1.9, 3.0, u) * (1.0 - smoothstep(2.0, 2.3, x))), lerpf(0.04, -0.34, smoothstep(0.35, 0.8, x) * (1.0 - smoothstep(2.0, 2.3, x))), 26.0 if tenu else 15.0)
	if tc < 2.30: return false
	if not ote: _recoiffe()
	return true
## ---- marche ----
var mch: Marcheur = null; var mc_n := -1; var nr_m := 0      # le meme marcheur pour aller voir un client et pour la marche libre
func _marche(dt: float) -> bool:
	var z: Vector3 = ch[k]; var d := Vector2(z.x - pos.x, z.z - pos.z); var L := d.length(); var bout := k == ch.size() - 1; var re := _reste(L); var ec := absf(wrapf(atan2(-d.x, -d.y) - yaw, -PI, PI)) if L > 0.05 else 0.0
	var vm := (2.6 if long0 > 6.5 and re > 1.8 and ou != "pilote" else 1.45) * clampf(re / 0.60, 0.34, 1.0)
	if mch == null: mch = Marcheur.new(r); mc_n = -1
	if mc_n != nr_m: mc_n = nr_m; mch.prend(yaw); mch.v = al
	mch.yaw = yaw; var dep := mch.avance(dt, Vector3(d.x, 0, d.y) / L if L > 0.03 else Vector3(-sin(yaw), 0, -cos(yaw)), vm).length(); al = mch.v; yaw = mch.yaw
	var di := Vector2(-sin(yaw), -cos(yaw)); if L > 0.001: di = di.lerp(d / L, clampf(1.5 - L * 1.4, 0.35, 1.0)).normalized()
	var pa := minf(L, dep); pos.x += di.x * pa; pos.z += di.y * pa; _sol(dt); mch.pose(dt, pa, _T(), func(p_: Vector3) -> float: return g.city.ground_y(p_ + Vector3.UP * 0.5), Vector2.ZERO); var y := mch.hp.y
	pk = move_toward(pk, 1.0 if ou == "pilote" else 0.0, dt * 3.0); c = c.lerp(Vector3(0, 1.10 + (y - 0.93) * 0.8, -0.335), 1.0 - exp(-dt * 7.0)) if ou == "pilote" else c; _mains(dt, _bords(c) if ou == "pilote" else REPOS, 14.0); if pk > 0.0: r.mains(H, smoothstep(0.0, 1.0, pk))
	if L < (0.06 if bout else 0.40): k += 1
	return k >= ch.size() or te > 22.0
## ---- caisse : le couvercle, puis les deux mains dedans ----
func _coffre(dt: float) -> bool:
	var cw: Vector3 = b.chassis.global_transform * (b.D.box as Vector3); _vise(cw, dt); var B := _local(cw); var I := sens == "prend"; var t := te; var ouv: float; var but: Array = REPOS.duplicate(true); var bo := B + Vector3(0.05, 0.19, minf(0.20, -B.z - 0.28)); var tl := 0.10
	if I: ouv = smoothstep(0.45, 1.05, t) * (1.0 - smoothstep(2.35, 2.85, t))
	else: ouv = smoothstep(0.50, 1.05, t) * (1.0 - smoothstep(2.10, 2.65, t))
	b.couvercle(ouv); var cl := _plat(bo + Vector3(0, 0.20 * ouv, 0.02), 1)
	if I:
		if t < 1.05: but[1] = cl; but[0] = _plat(B + Vector3(-0.17, 0.17, 0.19), 0) if t > 0.3 else but[0]
		elif t < 1.55: but = _bords(B + Vector3(0, 0.05, 0.02)); tl = 0.42
		else:
			if ou != "pilote": ou = "pilote"; c = B + Vector3(0, 0.02, 0.02); _son("pick")
			c = c.lerp(B + Vector3(0, 0.33, 0.10) if t < 1.95 else Vector3(-0.03, 1.12, -0.35), 1.0 - exp(-dt * 7.5)); but = _bords(c); tl = 0.25 if t < 1.95 else 0.0
			if t > 2.15 and t < 2.85: but[1] = cl
		_debout(dt, but, tl, -0.42 if t < 2.2 else -0.05, 11.0); return t > 3.1
	if t < 1.0:
		c = c.lerp(Vector3(-0.05, 1.14, -0.33), 1.0 - exp(-dt * 7.0)); but = _bords(c)
		if t > 0.1: but[1] = cl
	elif t < 1.95: c = c.lerp(B + Vector3(0, 0.33, 0.08) if t < 1.4 else B + Vector3(0, tz.y * 0.5 - 0.13, 0.0), 1.0 - exp(-dt * 8.5)); but = _bords(c); tl = 0.15 if t < 1.4 else 0.40
	else:
		if ou == "pilote": _vers("caisse"); _son("pick")
		but[1] = _plat(bo + Vector3(0, 0.16 * ouv - (0.015 if t > 2.7 else 0.0), 0.02), 1); tl = 0.12
		if t > 2.66 and ou == "caisse": ou = ""; _son("choc", -24.0)
	_debout(dt, but, tl, -0.42 if t < 2.3 else -0.1, 11.0); return t > 3.0
func _son(q: String, db := 0.0) -> void:
	if g.headless or not g.snd.has(q): return
	if db != 0.0: g.snd[q].volume_db = db
	g.snd[q].play()
## ---- de la main a la main ----
func echange(se: String, paie := false) -> bool:
	if et != "face" or n == null or n.a == null: return false
	X = {sens = se, et = "tend", t = 0.0, paie = paie}; n.a.sans_papier = true; if se == "prend" and ou != "pnj": ou = "pnj"; nc = Vector3(0.26, 0.86, 0.16)
	return true
func _vers(o: String) -> void: de = colis.global_transform; lie = 0.0; ou = o
func _source(o: String) -> Transform3D:
	match o:
		"pnj": return n.global_transform.orthonormalized() * Transform3D(Basis.IDENTITY, nc)
		"caisse": return b.chassis.global_transform.orthonormalized() * Transform3D(Basis(Vector3.UP, s * PI * 0.5), (b.D.box as Vector3) + Vector3(0, tz.y * 0.5 - 0.13, 0))
	return _T() * Transform3D(Basis(Vector3.RIGHT, 0.0), c)
func _milieu() -> Vector3: return n.to_global(Vector3(0.03, 1.13, -0.50))
func _echange(dt: float) -> Array:      # fait avancer l'echange, rend les mains voulues
	X.t += dt; var t: float = X.t; var A: Agent = n.a; var L := _local(n.to_global(Vector3(0, 1.17, -0.50))); var but: Array = _bords(c) if ou == "pilote" else REPOS.duplicate(true); var pp: Papiers = g.garde.pap; var e := 1.0 - exp(-dt * 7.0)
	match X.sens + "/" + X.et:
		"salam/tend":      # poignee de main
			var q := _milieu() - Vector3(0, 0.05, 0) + Vector3.UP * (0.022 * sin((t - 0.5) * 15.0) if t > 0.5 and t < 1.15 else 0.0); var lo := _local(q)
			if t < 1.25: but[1] = [lo, Vector3(-0.12, 0.05, -1), Vector3(-1, 0.05, 0), 0.45]; A.main_d = q + (n.global_basis * Vector3(0.015, 0, 0))
			else: A.main_d = Vector3.INF
			if t > 1.6: X = {}
		"prend/tend": n.geste = "donne"; nc = nc.lerp(Vector3(0, 1.17, -0.50), 1.0 - exp(-dt * 5.0)); if t > 0.75: X.et = "saisit"; X.t = 0.0
		"prend/saisit": but = _bords(L); if t > 0.60: _vers("pilote"); c = L; n.geste = ""; X.et = "tire"; X.t = 0.0; _son("pick")
		"prend/tire": c = c.lerp(Vector3(0, 1.10, -0.335), e) if t > 0.12 else c; but = _bords(c); if t > 0.75: X = {}
		"remet/tend": c = c.lerp(L, e); but = _bords(c); n.geste = "donne" if t > 0.22 else n.geste; if t > 0.95: X.et = "lache"; X.t = 0.0; _vers("pnj"); nc = Vector3(0, 1.17, -0.50); _son("pick")
		"remet/lache": if t > 0.45: X.et = "cale"; X.t = 0.0; n.geste = ""
		"remet/cale":      # il le cale sous le bras gauche, l'autre main va chercher l'argent
			nc = nc.lerp(Vector3(-0.27, 1.03 + tz.y * 0.1, -0.12), 1.0 - exp(-dt * 6.0)); n.bras = nc + Vector3(-tz.x * 0.25, -tz.y * 0.5 - 0.02, -0.10)
			if X.paie: A.main_d = n.to_global(Vector3(0.21, 0.92, -0.02))
			if t > 0.85:
				if X.paie: X.et = "compte"; X.t = 0.0; bi_ou = "pnj"
				else: _garde_colis(); X = {}
		"remet/compte": A.main_d = _milieu(); if t > 0.55: X.et = "prix"; X.t = 0.0
		"remet/prix": A.main_d = _milieu(); but[1] = [_local(_milieu()) + Vector3(0, -0.015, 0.05), Vector3(-0.15, 0.10, -1), Vector3(-0.45, 0.85, 0), 0.35]; if t > 0.55: bi_ou = "pilote"; X.et = "poche"; X.t = 0.0; A.main_d = Vector3.INF; n.geste = "merci"
		"remet/poche": but[1] = [Vector3(0.05, 1.24, -0.19) if t > 0.3 else Vector3(0.14, 1.16, -0.34), Vector3(-0.85, 0.15, 0.25), Vector3(0.1, 0.1, 1), 0.35]; if t > 0.80: bi_ou = ""; _son("coin"); _garde_colis(); X = {}
	pp.billets.visible = bi_ou != ""; if bi_ou != "": pp.billets.global_transform = Papiers._main(A if bi_ou == "pnj" else r, "R ")
	return but
func _garde_colis() -> void:      # le colis reste sur lui apres notre depart
	n.garde(colis.mesh, nc); ou = ""; colis.visible = false
## ---- chaque image ----
func qui_parle() -> String:
	if h != null: return "" if not h.recit.parle() or h.recit.appel else "moi" if h.recit.qui == "moi" else "pnj"
	return "pnj" if g.hud.rep_t > 0.0 else ""
func tick(dt: float) -> bool:
	if fini: return true
	if not is_instance_valid(n): n = null; X = {}
	if b.fall > 0.0 or not is_instance_valid(r) or not r.is_inside_tree() or r != b.rider:
		fini = true; g.garde.pap.billets.visible = false; _recoiffe()
		if is_instance_valid(colis): colis.queue_free()
		return true
	if _presse() and et != "face": dt *= 2.0
	te += dt; tps += dt; b.v = 0.0; if caisse: b.box_case.visible = true
	_moto(dt)
	if n != null: n.regard = pos if et != "descend" and not (retour and te > 1.0 and file.size() < 3) else b.position
	var ok := false
	match et:
		"descend":
			xm = 1.0 - clampf((te - 0.44) / 1.80, 0.0, 1.0); m.beq = clampf((te - 0.05) / 0.42, 0.0, 1.0); r.fondu_k = minf(1.0, r.fondu_k + dt / m.fond); m.enjambe(xm); ok = te >= 2.24
			if ok: pos = m.T0.origin; yaw = m.yw; m.pos = pos; m.beq = 0.0; m.P = _droit(); r.fondu_k = 1.0; m._pose(_T())      # meme pose, exprimee dans son propre repere : aucun a-coup
		"marche": ok = _marche(dt)
		"coffre": ok = _coffre(dt)
		"casque": ok = _casque_geste(dt)
		"face": _face(dt)
		"tourne":
			var p := b.position + Basis(Vector3.UP, b.yaw) * Vector3(0, 0, -0.05); var ec := _vise(p, dt, 4.2); m.pos = pos; m.yw = yaw; var pr: Dictionary = m._prises(); var mn: Array = pr.h; mn[0 if s > 0.0 else 1] = REPOS[0 if s > 0.0 else 1]; _debout(dt, mn if te > 0.25 else REPOS, 0.06 if te > 0.25 else -0.12, -0.1); ok = te > 0.75 and ec < 0.07 or te > 3.0
		"remonte": xm = clampf(te / 1.85, 0.0, 1.0); m.beq = clampf((te - 1.74) / 0.40, 0.0, 1.0); r.fondu_k = minf(1.0, r.fondu_k + dt / m.fond); m.enjambe(xm); ok = te >= 2.18
	if not fini: _objet(dt)
	if ok: _suivant()
	return fini
func _objet(dt: float) -> void:
	lie = move_toward(lie, 1.0, dt * 4.5); colis.visible = ou != "" and (ou != "pnj" or n != null)
	if colis.visible: var q := _source(ou); colis.global_transform = q if lie >= 1.0 else de.interpolate_with(q, smoothstep(0.0, 1.0, lie))
func _face(dt: float) -> void:
	if n == null: repart(); return
	var v := qui_parle(); var cible := n.position
	if h != null and v == "pnj" and h.recit.qui != n.qui and h.pnjs.has(h.recit.qui) and h.pnjs[h.recit.qui].position.distance_to(pos) < 7.0: cible = h.pnjs[h.recit.qui].position
	_vise(cible, dt, 3.0); if not salut and te > 0.35: salut = true; if ou == "" and X.is_empty() and not str(n.a.genre).begins_with("f") and n.a.genre != "bf1" and n.colis == null: X = {sens = "salam", et = "tend", t = 0.0, paie = false}
	if n.a != null: n.a.parle = v == "pnj" and (h == null or h.recit.qui == n.qui)
	var but: Array = REPOS.duplicate(true); var tl := -0.10; var reg := 0.03 + 0.05 * maxf(0.0, sin(tps * 3.4)) * float(v == "pnj" and fposmod(tps, 4.2) < 1.8)      # il acquiesce en ecoutant
	if not X.is_empty():
		but = _echange(dt); if not X.is_empty() and X.sens != "salam": tl = 0.06 if X.et in ["saisit", "tend", "prix"] else -0.06
	elif ou == "pilote": c = c.lerp(Vector3(0, 1.10, -0.335), 1.0 - exp(-dt * 6.0)); but = _bords(c)
	elif v == "moi": var a := sin(tps * 3.0) * 0.5 + 0.5; var z := sin(tps * 2.1 + 1.4) * 0.5 + 0.5; but = [[Vector3(-0.25 - 0.04 * z, 0.98 + 0.08 * z, -0.27), Vector3(0.25, 0.25 * z, -1), Vector3(0.5, 0.8, 0), 0.25], [Vector3(0.25 + 0.06 * a, 1.08 + 0.15 * a, -0.33), Vector3(-0.25, 0.4 * a, -1), Vector3(-0.5, 0.8, 0), 0.25]]
	_debout(dt, but, tl, reg)
	if te > 90.0 and X.is_empty() and (h == null or h.M.is_empty()): repart()

## direction d'ou l'on voit la scene sans voiture, mur ni passant au milieu ; gardee au moins une seconde
var an_d := 0.0; var an_t := -9.0; var an_e := ""
func _angle(o: Vector3, a: float, dist: float, haut: float) -> float:
	if tps - an_t < (0.5 if an_e == et else 0.0): return a + an_d
	var gens: Array = []
	for q_ in g.life.peds: if q_.et != 9 and q_.pos.distance_squared_to(o) < 20.0: gens.append(q_.pos)
	for q_ in (h.pnjs.values() + h.partis if h != null else g.clis): if q_.position.distance_squared_to(o) < 20.0: gens.append(q_.position)
	var L: Array = g.life._near(o); var pire := 1e9; var mieux := an_d
	for q: float in [an_d if an_e == et else 0.0, 0.0, 0.55, -0.55, 1.1, -1.1, 1.8, -1.8, 2.5, -2.5]:
		var v := Vector3(sin(a + q), 0, cos(a + q)); var p := o + v * dist + Vector3.UP * haut; var co := absf(q) * 0.5 + absf(q - an_d) * 0.25
		if g.city.blocked(Vector2(o.x, o.z), Vector2(p.x, p.z)): co += 8.0
		for c_ in L:
			for f: float in [0.45, 0.75, 1.0, 1.15]:
				var z: Vector3 = o.lerp(p, f) - c_.pos; if absf(z.y) < 2.2 and absf(z.dot(c_.dir)) < c_.hl + 0.35 and absf(z.dot(c_.dir.cross(Vector3.UP))) < c_.hw + 0.35: co += 3.0
		for e_: Vector3 in gens:      # personne entre lui et la camera, ni contre l'objectif
			var z := Vector2(e_.x, e_.z); var w := Geometry2D.get_closest_point_to_segment(z, Vector2(o.x, o.z), Vector2(p.x, p.z)); if w.distance_to(z) < 0.7 and w.distance_to(Vector2(o.x, o.z)) > 0.6 or z.distance_to(Vector2(p.x, p.z)) < 1.25: co += 4.0
		if co < pire - 0.01: pire = co; mieux = q
	an_d = mieux; an_t = tps; an_e = et; return a + an_d
## ---- camera : chaque replique a son plan, l'echange est vu de pres ----
func _plan(o: Vector3, a: float, d: float, haut: float, f: float, dt: float) -> void:
	if g.plan.is_empty() and retour: g.plan = {f = o, a = a, d = d, h = haut, v = f, p = g.cam.position, k = 1.0}      # apres un gros plan : coupe franche, la camera ne traverse personne
	g._cam_plan(o, a, d, haut, f, dt)
func filme(cam: Camera3D, dt: float) -> void:
	if fini: return
	match et:
		"descend", "remonte", "tourne", "casque": var o := b.position.lerp(pos if et != "descend" else b.position, 0.4) + Vector3.UP * 1.0; _plan(o, _angle(o, b.yaw + PI - 0.85 * s, 3.5, 0.35), 3.5, 0.35, 44.0, dt); pln = ""
		"marche":      # derriere son epaule, du cote ou personne ne bouche la vue
			var o := pos + Vector3.UP * 1.12; _plan(o, _angle(o, yaw + 0.50 * ca, 3.0, 0.42), 3.0, 0.42, 48.0, dt); pln = ""
		"coffre": var q: Vector3 = b.chassis.global_transform * (b.D.box as Vector3); q.y += 0.22; _plan(q, _angle(q, b.yaw - 0.75 * s, 2.5, 0.55), 2.5, 0.55, 42.0, dt); pln = ""
		"face": _cadre(cam, dt)
func _veut() -> String:
	if not X.is_empty() and X.sens != "salam": return "mains" if X.et in ["saisit", "tire", "prix", "compte"] or X.et == "tend" and X.t > 0.45 or X.et == "lache" else "deux"
	if h != null and not h.recit.choix.is_empty(): return "deux" if h.recit.ch_t < 2.4 else "lui"
	var v := qui_parle(); var cle: String = h.recit.ar if h != null else g.hud.rep
	if v != "" and cle != der: der = cle; nr += 1
	if v == "moi": return "pilote"
	if v == "pnj": return [["deux", "lui"], ["gros", "gros"], ["lui", "lui"], ["large", "gros"]][nr % 4][0 if (h.recit.t if h != null else 9.0) < 1.9 else 1]
	return pln if pln != "" else "deux"
func _cadre(cam: Camera3D, dt: float) -> void:
	if n == null: return
	pt += dt; var T := pos + Vector3.UP * 1.60; var N := n.position + Vector3.UP * 1.56; var a := N - T; a.y = 0.0; var L := a.length(); a = a.normalized(); var z := a.cross(Vector3.UP); var w := _veut()
	if pln == "": cote = 1.0 if z.dot(cam.position - T) >= 0.0 else -1.0; pln = w; pt = 0.0
	elif w != pln and pt > 1.0: pln = w; pt = 0.0
	var mi := T.lerp(N, 0.5); var p := Vector3.ZERO; var o := Vector3.ZERO; var f := 40.0; var bon := false
	for essai in 4:      # l'autre cote, puis un cadre plus serre si un mur ou une voiture gene
		match pln if essai < 2 else "lui":
			"deux": p = mi + z * cote * (1.75 + L * 0.55) + Vector3.UP * 0.03 - a * 0.25; o = mi - Vector3.UP * 0.24; f = 42.0 - pt * 0.5
			"lui": p = T - a * 0.62 + z * cote * 0.46 + Vector3.UP * 0.10; o = N - Vector3.UP * 0.10 + z * cote * 0.10; f = 34.0 - pt * 0.35
			"gros": p = N - a * 0.92 + z * cote * 0.40 + Vector3.UP * 0.06; o = N + Vector3.UP * 0.035; f = 34.0 - pt * 0.3
			"pilote": p = N + a * 0.62 + z * cote * 0.46 + Vector3.UP * 0.12; o = T - Vector3.UP * 0.06 + z * cote * 0.10; f = 34.0 - pt * 0.35
			"mains": o = mi - Vector3.UP * 0.36; p = o + z * cote * 1.36 + Vector3.UP * 0.36 - a * 0.25; f = 40.0 - pt * 0.5
			"large": o = mi - Vector3.UP * 0.45; p = mi + z * cote * (3.3 - 0.06 * pt) - a * 1.3 + Vector3.UP * 0.25; f = 42.0
		bon = not g.city.blocked(Vector2(mi.x, mi.z), Vector2(p.x, p.z)) and not g._in_car(p) and not g._in_car(p.lerp(o, 0.35)) and Pnj.entre(p, o, [n], 0.42) == null; if bon: break
		cote = -cote
	p.y = maxf(p.y, g.city.base_y(p) + 0.4); cam.position = p + Vector3(sin(tps * 0.9) * 0.006, sin(tps * 1.3) * 0.005, 0); cam.look_at(o); cam.fov = maxf(f, 26.0); cam.h_offset = 0.0; cam.v_offset = 0.0
