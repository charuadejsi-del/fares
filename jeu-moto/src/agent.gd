class_name Agent
extends Rider
## Policier ou gendarme avec squelette complet : marche, attente, gestes, regard, entree et sortie de voiture.
## Le noeud regarde vers -Z, pieds a y = 0. Meme personnage du depart au retour : il n'est jamais remplace en route.
static var CL := {}                 # marche, attente, assis (models/agents/gestes.bin)
const CYCLE := 1.22                 # metres par cycle de marche : les pieds ne glissent pas
const FACE := ["Eye", "Lip", "lip", "Mouth", "Cheek", "Caninus", "Masseter", "Tongue", "Jaw", "Nose", "brow"]
var genre := "pol"; var act := PackedInt32Array(); var noms := {}
var ph := 0.0; var t := 0.0; var pas_k := 0.0; var allure := 0.0      # phase de marche, horloge propre, melange marche
var geste := ""; var g0 := ""; var gk := 0.0; var gt := 0.0           # geste demande, geste joue, poids, duree
var regard := Vector3.INF; var rg_k := 0.0; var rg_d := Vector3.FORWARD
var main_d := Vector3.INF; var main_g := Vector3.INF; var md_k := 0.0; var mg_k := 0.0; var md_p := Vector3.ZERO; var mg_p := Vector3.ZERO      # mains posees sur un point du monde (poignee, porte)
var u := -1.0                       # voiture : 0 assis au volant, 1 debout dehors ; -1 : a pied
var car = null; var info := {}      # voiture et reperes
var sans_papier := false            # l'objet echange est dessine par Papiers
var arme: Node3D; var papier: MeshInstance3D; var lent := 0.0
static var NUIT := 0.0; var torche: SpotLight3D; var baton: MeshInstance3D      # de nuit : lampe torche, baton lumineux, bandes reflechissantes
var pen_a := 0.0; var pen_r := 0.0; var v_0 := 0.0; var y_0 := 0.0      # le buste suit l'acceleration et les virages
var penche := 0.0                   # 0 debout, 1 accroupi, buste vers l'avant
var humeur := 0.0                   # decalage propre : deux agents ne bougent jamais ensemble

static func dispo(k := "pol") -> bool: return Gfx.PIED and ResourceLoader.exists("res://models/agents/%s.scn" % k)
static func clips() -> void:
	if not CL.is_empty(): return
	var f := FileAccess.open("res://models/agents/gestes.bin", FileAccess.READ); var n := f.get_32(); CL = bytes_to_var(f.get_buffer(f.get_length() - 4).decompress(n, FileAccess.COMPRESSION_ZSTD))
const ATLAS := {body = [0.0, 0.0, 0.5, 1.0], head = [0.5, 0.0, 0.25, 0.5], helmet = [0.75, 0.5, 0.25, 0.5], pistol = [0.5, 0.5, 0.25, 0.5], equipment = [0.75, 0.0, 0.25, 0.5], opacity = [0.75, 0.0, 0.25, 0.5]}
static var _mats := {}
const UNIF := ["pol", "gen", "brg"]      # en uniforme ; les autres sont des habitants
func batir(k: String, h: float) -> void:      # k : pol, gen (gendarme) ou brg
	clips(); genre = k; humeur = h; t = h * 17.0; ph = h; var s: Node3D = (load("res://models/agents/%s.scn" % ({brg = "brg", pol = "pol", gen = "pol"}.get(k, k))) as PackedScene).instantiate(); add_child(s); s.rotation.y = PI; sk = s.get_node("Os")
	var mi: MeshInstance3D = sk.get_node("Corps"); mi.extra_cull_margin = 1.2
	for i in mi.mesh.get_surface_count():
		var nm: String = mi.mesh.surface_get_material(i).resource_name; var z := nm.get_slice("_", 1); var q := k + z
		if not _mats.has(q):
			var o := StandardMaterial3D.new(); var a: Array = ATLAS.get(z, ATLAS.body); o.albedo_texture = load("res://models/peds/%s_color.png" % k); o.normal_enabled = true; o.normal_texture = load("res://models/peds/%s_normal.png" % k); o.uv1_offset = Vector3(a[0], a[1], 0); o.uv1_scale = Vector3(a[2], a[3], 1); o.roughness = 0.72; o.metallic_specular = 0.35; o.rim_enabled = true; o.rim = 0.12; o.rim_tint = 0.4
			if Gfx.PC and z == "head": o.subsurf_scatter_enabled = true; o.subsurf_scatter_strength = 0.24; o.subsurf_scatter_skin_mode = true; o.roughness = 0.56; o.metallic_specular = 0.42      # la lumiere entre un peu dans la peau
			elif Gfx.PC and z == "opacity": o.roughness = 0.46; o.anisotropy_enabled = true; o.anisotropy = 0.5
			elif Gfx.PC: o.rim = 0.34; o.rim_tint = 0.6; o.roughness = 0.84
			if z == "opacity" and not k in UNIF: o.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; o.alpha_scissor_threshold = 0.42; o.cull_mode = BaseMaterial3D.CULL_DISABLED
			elif z == "opacity": o.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; o.alpha_scissor_threshold = 0.99; o.albedo_color = Color(0, 0, 0, 0)
			if z == "body" and k in ["pol", "gen"]: o.emission_enabled = true; o.emission_texture = load("res://models/peds/pol_refl.png"); o.emission = Color(0.92, 0.95, 1.0); o.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY; o.emission_energy_multiplier = 0.55 * NUIT
			_mats[q] = o
		mi.set_surface_override_material(i, _mats[q])
	for i in sk.get_bone_count():
		rest.append(sk.get_bone_rest(i)); par.append(sk.get_bone_parent(i)); var n := sk.get_bone_name(i); if FACE.all(func(x): return not n.contains(x)): act.append(i)
	gp.resize(rest.size()); for i in act: noms[sk.get_bone_name(i).replace("Bip01 ", "").replace("Bip01", "Racine")] = i
	papier = MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.10, 0.004, 0.145); papier.mesh = bm; var pm := StandardMaterial3D.new(); pm.albedo_color = Color(0.86, 0.80, 0.62); pm.roughness = 0.7; papier.material_override = pm; papier.visible = false; add_child(papier)
	torche = SpotLight3D.new(); torche.spot_range = 9.0; torche.spot_angle = 30.0; torche.spot_attenuation = 0.9; torche.light_color = Color(1.0, 0.97, 0.90); torche.shadow_enabled = false; torche.visible = false; add_child(torche)
	baton = MeshInstance3D.new(); var cy := CapsuleMesh.new(); cy.radius = 0.021; cy.height = 0.40; baton.mesh = cy; var bo := StandardMaterial3D.new(); bo.albedo_color = Color(0.5, 0.08, 0.02); bo.emission_enabled = true; bo.emission = Color(1.0, 0.16, 0.03); bo.emission_energy_multiplier = 3.2; baton.material_override = bo; baton.visible = false; add_child(baton)
static func nuit(n: float) -> void:
	NUIT = n
	for q in _mats: if _mats[q].emission_enabled: _mats[q].emission_energy_multiplier = 0.55 * n
func _lampes() -> void:      # la torche suit le regard ; le baton prolonge la main qui fait signe
	var on: bool = NUIT > 0.3 and u < 0.0 and genre in ["pol", "gen"]; torche.visible = on and arme == null and regard != Vector3.INF
	if torche.visible: var o := Vector3(-0.20, 1.18, -0.24); var c := to_local(regard) + Vector3(0, -0.45, 0) - o; torche.transform = Transform3D(Basis.looking_at(c.normalized(), Vector3.UP), o); torche.light_energy = 6.0 * NUIT * clampf(c.length() / 3.0, 0.35, 1.0)
	baton.visible = on and g0 in ["stop", "va", "lent", "montre"] and gk > 0.15
	if baton.visible: var h := gp[bi("R Hand")]; var x := _s(h.basis.x).normalized(); baton.transform = Transform3D(Basis(Quaternion(Vector3.UP, x)), _s(h.origin) + x * 0.26)
func armer(m: Mesh) -> void:
	arme = MeshInstance3D.new(); arme.mesh = m; arme.transform = Transform3D(Basis.looking_at(Garde.CANON.normalized(), Vector3.UP), Garde.GRIP); add_child(arme)

func _habille() -> void: pass      # ni casque ni chaussures rapportees
func bi(n: String) -> int: return noms.get(n, -1) if not noms.is_empty() else super.bi(n)
func _fk(i0 := 0) -> void:      # seulement les os utiles, pas le visage
	for i in act: if i >= i0: gp[i] = _loc(i) if par[i] < 0 else gp[par[i]] * _loc(i)
static func _q(c: Dictionary, b: String, f: float) -> Quaternion:
	var r: PackedFloat32Array = c.os[b]; var n: int = c.n; var i := int(f) % n; var j := (i + 1) % n; var k := f - floorf(f); var a := Quaternion(r[i * 4], r[i * 4 + 1], r[i * 4 + 2], r[i * 4 + 3]); return a if n == 1 else a.slerp(Quaternion(r[j * 4], r[j * 4 + 1], r[j * 4 + 2], r[j * 4 + 3]), k)

## avance le personnage. v : vitesse au sol (m/s)
func anime(dt: float, v := 0.0) -> void:
	t += dt * (0.92 + 0.16 * fposmod(humeur * 7.3, 1.0)); allure = lerpf(allure, v, 1.0 - exp(-dt * 9.0)); ph = fposmod(ph + v * dt / CYCLE, 1.0); pas_k = move_toward(pas_k, clampf(allure / 0.55, 0.0, 1.0), dt * 5.0)
	if dt > 0.0 and is_inside_tree():
		var ya := global_rotation.y; var e_ := 1.0 - exp(-dt * 7.0); pen_a = lerpf(pen_a, clampf((v - v_0) / dt * 0.06, -0.16, 0.18) + 0.018 * v, e_); pen_r = lerpf(pen_r, clampf(wrapf(ya - y_0, -PI, PI) / dt * v / 9.81, -0.15, 0.15), e_); v_0 = v; y_0 = ya
	if geste != g0:
		gk = move_toward(gk, 0.0, dt * 3.6)
		if gk <= 0.0: g0 = geste; gt = 0.0
	elif geste != "": gk = move_toward(gk, 1.0, dt * 2.6)
	gt += dt
	for z in 2:
		var on: bool = (main_d if z == 0 else main_g) != Vector3.INF
		if z == 0:
			md_k = move_toward(md_k, 1.0 if on else 0.0, dt * 3.4)
			if on: md_p = main_d
		else:
			mg_k = move_toward(mg_k, 1.0 if on else 0.0, dt * 3.4)
			if on: mg_p = main_g
	rg_k = move_toward(rg_k, 1.0 if regard != Vector3.INF else 0.0, dt * 2.2)
	if visible: _pose_corps(dt); _visage(dt); _lampes()

func _bras(S: String, w: float, p: Vector3, fd: Vector3, pal: Vector3, doigts: float, coude := Vector3(0.7, -0.75, 0.0)) -> void:      # poignet, sens des doigts, sens de la paume, en repere du personnage
	if w <= 0.001: return
	var sg := 1.0 if S == "L " else -1.0; var h := bi(S + "Hand"); var W0 := gp[h].origin; var b0 := gp[h].basis.orthonormalized(); var T := W0.lerp(_s(p), w); _limb(bi(S + "UpperArm"), bi(S + "Forearm"), h, T, Vector3(coude.x * sg, coude.y, coude.z))
	var fx := _s(fd).normalized(); var fy := _s(pal); fy = (fy - fx * fy.dot(fx)).normalized(); var B1 := Basis(fx, fy, fx.cross(fy)); _set_global_basis(h, Basis(b0.get_rotation_quaternion().slerp(B1.get_rotation_quaternion(), w))); _fk(h)
	for f in range(1, 5):
		for j in 3: var b := bi(S + "Finger%d%s" % [f, ["", "1", "2"][j]]); if b >= 0: sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b).slerp(rest[b].basis.get_rotation_quaternion() * Quaternion(Vector3.BACK, doigts * [0.9, 1.1, 0.7][j]), w))
func _vers(p: Vector3) -> Vector3: return to_local(p)

func _pose_corps(dt: float) -> void:
	var A: Dictionary = CL.attente; var M: Dictionary = CL.marche; var Z: Dictionary = CL.assis; var fa := fposmod(t * A.fps, A.n - 1.0); var fm: float = ph * (M.n - 1); var as_k := 0.0 if u < 0.0 else 1.0 - smoothstep(0.25, 0.85, u)
	for i in act: sk.set_bone_pose_position(i, rest[i].origin); sk.set_bone_pose_rotation(i, rest[i].basis.get_rotation_quaternion())
	for b in noms:
		if b == "Racine": continue
		var q := Quaternion.IDENTITY; if not A.os.has(b): continue
		q = _q(A, b, fa); if pas_k > 0.0 and M.os.has(b): q = q.slerp(_q(M, b, fm), pas_k)
		if as_k > 0.0 and Z.os.has(b): q = q.slerp(_q(Z, b, 0.0), as_k)
		sk.set_bone_pose_rotation(noms[b], q)
	sk.set_bone_pose_rotation(0, _q(A, "Racine", 0.0)); var hy: float = lerpf(A.pos[int(fa)].y, M.pos[int(fm)].y, pas_k); var tr := sin(t * 0.31 + humeur * 9.0) * 0.018 * (1.0 - pas_k)
	if u >= 0.0: hy = _voiture_bassin()
	if u < 0.0: hy -= 0.34 * penche
	sk.set_bone_pose_position(0, Vector3(tr if u < 0.0 else 0.0, hy, -0.10 * penche)); _fk()
	if u >= 0.0: _voiture_corps()
	elif pas_k < 0.6: _pieds_sol(hy)
	if penche > 0.0 and u < 0.0: _turn(bi("Spine"), Quaternion(Vector3.RIGHT, 0.42 * penche)); _turn(bi("Spine1"), Quaternion(Vector3.RIGHT, 0.30 * penche))
	if u < 0.0 and absf(pen_a) + absf(pen_r) > 0.004: _turn(bi("Spine"), Quaternion(Vector3.RIGHT, pen_a) * Quaternion(Vector3.BACK, -pen_r))
	# geste : le buste accompagne un peu, puis les mains
	if gk > 0.0 and g0 != "": _geste(smoothstep(0.0, 1.0, gk))
	if md_k > 0.0: var p := _vers(md_p); _bras("R ", smoothstep(0.0, 1.0, md_k), p + Vector3(0, 0.02, 0.07), Vector3(-0.1, 0.05, -1.0), Vector3(-0.7, -0.6, 0.0), 0.75, Vector3(0.8, -0.8, -0.1))
	if mg_k > 0.0: var p := _vers(mg_p); _bras("L ", smoothstep(0.0, 1.0, mg_k), p + Vector3(0, 0.02, 0.07), Vector3(0.1, 0.05, -1.0), Vector3(0.7, -0.6, 0.0), 0.75, Vector3(0.8, -0.8, -0.1))
	if rg_k > 0.0: _tete(dt)
	elif u < 0.0 and pas_k < 0.3: _turn(bi("Head"), Quaternion(Vector3.UP, 0.32 * sin(t * 0.37 + humeur * 5.0) * smoothstep(0.2, 0.8, sin(t * 0.21 + humeur * 11.0))))      # il surveille autour de lui
## visage : paupieres, machoire et levres quand il parle
var parle := false; var vi := [-2]; var cl_t := 1.0; var ma := 0.0
func _visage(dt: float) -> void:
	if vi[0] == -2: vi = [sk.find_bone("Bip01 MJaw"), sk.find_bone("Bip01 REyeBlinkTop"), sk.find_bone("Bip01 LEyeBlinkTop"), sk.find_bone("Bip01 LMouthCorner"), sk.find_bone("Bip01 RMouthCorner")]
	cl_t -= dt; if cl_t < -0.13: cl_t = randf_range(1.6, 5.5)
	var f := clampf(1.0 - absf(cl_t + 0.065) / 0.065, 0.0, 1.0) if cl_t < 0.0 else 0.0; var so := 0.0
	if parle: so = clampf(0.35 + 0.45 * sin(t * 11.3) + 0.35 * sin(t * 17.9 + 1.3) + 0.25 * sin(t * 6.1), 0.0, 1.0) * (0.35 if fposmod(t, 2.7) > 2.35 else 1.0)
	ma = lerpf(ma, so, 1.0 - exp(-dt * 26.0))
	if vi[0] >= 0: sk.set_bone_pose_rotation(vi[0], rest[vi[0]].basis.get_rotation_quaternion() * Quaternion(Vector3.BACK, 0.17 * ma))
	for k in [1, 2]: if vi[k] >= 0: sk.set_bone_pose_rotation(vi[k], rest[vi[k]].basis.get_rotation_quaternion() * Quaternion(Vector3.BACK, 0.42 * f))
## les pieds restent plantes quand il est debout
func _pieds_sol(hy: float) -> void:
	if hy < 0.5: return
	for k in 2:
		var S: String = ["L ", "R "][k]; var f := bi(S + "Foot"); var sg := 1.0 if k == 0 else -1.0; var w := 1.0 - pas_k / 0.6; var C := gp[f].origin; var P := Vector3(0.115 * sg, _rest_global(f).origin.y, 0.03 * sg); var fr := gp[f].basis.orthonormalized()
		_limb(bi(S + "Thigh"), bi(S + "Calf"), f, C.lerp(P, w), Vector3(0.12 * sg, 0.1, 1.0)); _set_global_basis(f, Basis(fr.get_rotation_quaternion().slerp((Basis(Vector3.UP, 0.16 * sg) * _rest_global(f).basis).get_rotation_quaternion(), w))); _fk(f)
func _tete(dt: float) -> void:
	var n := bi("Neck"); var h := bi("Head"); var d := _s(_vers(regard) if regard != Vector3.INF else rg_d) - gp[h].origin - Vector3(0, 0.09, 0) if regard != Vector3.INF else _s(rg_d); d = d.normalized(); if regard != Vector3.INF: rg_d = rg_d.lerp(_s(d), 1.0 - exp(-dt * 7.0)).normalized(); d = _s(rg_d)
	var yaw_ := clampf(atan2(d.x, d.z), -1.15, 1.15) * rg_k; var pit := clampf(asin(clampf(d.y, -1.0, 1.0)), -0.6, 0.5) * rg_k; var fwd0 := Quaternion(Vector3.UP, yaw_ * 0.42) * Quaternion(Vector3.RIGHT, -pit * 0.4)
	_turn(n, fwd0); var q := Quaternion(Vector3.UP, yaw_) * Quaternion(Vector3.RIGHT, -pit); var cur := gp[h].basis.orthonormalized(); var goal := Basis(q) * _rest_global(h).basis.orthonormalized(); _set_global_basis(h, Basis(cur.get_rotation_quaternion().slerp(goal.get_rotation_quaternion(), rg_k))); _fk(h)
func _geste(w: float) -> void:
	var c := t * 1.0; papier.visible = false
	match g0:
		"stop": _bras("R ", w, Vector3(0.24, 1.44 + 0.012 * sin(c * 3.0), -0.50), Vector3(0, 1, -0.10), Vector3(0, 0.1, -1), 0.05, Vector3(0.7, -0.7, 0.0))
		"va":      # l'avant-bras balaie devant la poitrine ; l'autre bras montre la voie
			var k := (1.0 - cos(gt * 4.4)) * 0.5; _bras("R ", w, Vector3(0.46 - 0.42 * k, 1.25 + 0.10 * sin(k * PI), -0.36 - 0.08 * sin(k * PI)), Vector3(-0.55 + 0.2 * k, 0.75, -0.35), Vector3(-1, -0.2, -0.1), 0.12, Vector3(0.8, -0.6, 0.1))
		"montre": _bras("R ", w, Vector3(0.58, 1.18 + 0.02 * sin(c * 2.0), -0.30), Vector3(0.9, -0.25, -0.35), Vector3(-0.1, -1, 0), 0.25, Vector3(0.6, -0.9, 0.0))      # designe le bord de la route
		"lent":      # paume vers le bas : ralentir
			_bras("R ", w, Vector3(0.40, 1.16 + 0.09 * sin(gt * 4.0), -0.44), Vector3(0.15, 0.05, -1), Vector3(0, -1, 0), 0.06, Vector3(0.7, -0.8, 0.0))
		"salut": _bras("R ", w, Vector3(0.235, 1.60, -0.105), Vector3(-0.62, 0.66, 0.02), Vector3(-0.25, -0.45, -0.75), 0.04, Vector3(1.0, -0.15, 0.1))
		"demande": _bras("R ", w, Vector3(0.17, 1.13 + 0.01 * sin(c * 2.2), -0.42), Vector3(-0.05, 0.12, -1), Vector3(0, 1, 0), 0.12, Vector3(0.6, -0.9, -0.1))
		"rend", "lit":
			var lit := g0 == "lit"; var pr := Vector3(0.115, 1.17, -0.27) if lit else Vector3(0.14, 1.16, -0.46); _bras("R ", w, pr, Vector3(-0.55, 0.35, -0.75) if lit else Vector3(-0.1, 0.15, -1), Vector3(-0.5, 0.8, 0.2) if lit else Vector3(-0.2, 1, 0), 0.40, Vector3(0.7, -0.9, 0.0))
			if lit: _bras("L ", w, Vector3(-0.115, 1.17, -0.27), Vector3(0.55, 0.35, -0.75), Vector3(0.5, 0.8, 0.2), 0.40, Vector3(0.7, -0.9, 0.0))
			papier.visible = w > 0.5 and not sans_papier; papier.transform = Transform3D(Basis(Vector3.RIGHT, 0.75), Vector3(0.0, 1.235, -0.345)) if lit else Transform3D(Basis(Vector3.RIGHT, 0.12), _s(gp[bi("R Hand")].origin) + Vector3(-0.02, 0.035, -0.15))
		"radio": _bras("L ", w, Vector3(-0.15, 1.40, -0.17), Vector3(0.35, 0.75, 0.25), Vector3(0.3, -0.1, 0.8), 0.7, Vector3(0.9, -0.7, 0.0)); _turn(bi("Head"), Quaternion(Vector3.UP, 0.35 * w))
		"mains": _bras("R ", w, Vector3(0.10, 0.96, -0.24), Vector3(-0.8, -0.2, -0.45), Vector3(-0.2, 0.1, 1), 0.3, Vector3(0.9, -0.6, -0.2)); _bras("L ", w, Vector3(-0.08, 0.99, -0.26), Vector3(0.8, -0.2, -0.45), Vector3(0.2, 0.1, 1), 0.3, Vector3(0.9, -0.6, -0.2))
		"arme":
			var gr: Vector3 = Garde.GRIP; var d: Vector3 = Garde.CANON.normalized(); var fo := gr + d * 0.29 + Vector3(0, 0.055, 0); var br := Vector3(0, 0.006 * sin(c * 1.3), 0)
			_bras("R ", w, gr + br + Vector3(0.075, -0.01, 0.055), Vector3(-0.75, -0.12, -0.62), Vector3(-0.45, 0.25, 0.85), 0.9, Vector3(0.8, -0.5, 0.45)); _bras("L ", w, fo + br + Vector3(-0.075, -0.055, 0.05), Vector3(0.55, 0.30, -0.75), Vector3(0.35, 0.80, 0.45), 0.85, Vector3(0.8, -0.6, 0.2))
		"signe":      # bras leve, il appelle de loin
			_bras("R ", w, Vector3(0.40 + 0.13 * sin(gt * 7.0), 1.86, -0.12), Vector3(0.25 * sin(gt * 7.0), 1.0, -0.05), Vector3(0, 0.05, -1), 0.04, Vector3(1.0, 0.1, 0.1))
		"tel": _bras("R ", w, Vector3(0.115, 1.56, -0.045), Vector3(-0.15, 0.75, -0.62), Vector3(-0.95, 0.1, 0.1), 0.55, Vector3(0.9, -0.8, -0.1)); _turn(bi("Head"), Quaternion(Vector3.BACK, 0.10 * w))
		"parle":      # il explique avec les mains
			var a := sin(gt * 3.1) * 0.5 + 0.5; var b := sin(gt * 2.3 + 1.7) * 0.5 + 0.5; _bras("R ", w, Vector3(0.28 + 0.06 * a, 1.08 + 0.13 * a, -0.34), Vector3(-0.25, 0.35 * a, -1), Vector3(-0.5, 0.75, 0), 0.22, Vector3(0.7, -0.9, 0.0)); _bras("L ", w * 0.8, Vector3(-0.27 - 0.05 * b, 1.05 + 0.10 * b, -0.32), Vector3(0.25, 0.3 * b, -1), Vector3(0.5, 0.75, 0), 0.22, Vector3(0.7, -0.9, 0.0))
		"merci": _bras("R ", w, Vector3(-0.045, 1.33, -0.155), Vector3(-0.95, 0.25, -0.10), Vector3(0, 0.05, 1), 0.05, Vector3(0.9, -0.7, 0.0)); _turn(bi("Spine2"), Quaternion(Vector3.RIGHT, 0.10 * w))
		"donne": _bras("R ", w, Vector3(0.14, 1.12, -0.48), Vector3(-0.1, 0.10, -1), Vector3(-0.1, 1, 0), 0.30, Vector3(0.7, -0.9, 0.0)); _bras("L ", w, Vector3(-0.14, 1.12, -0.48), Vector3(0.1, 0.10, -1), Vector3(0.1, 1, 0), 0.30, Vector3(0.7, -0.9, 0.0))
		"volant": pass

## --- voiture : trajet du bassin, des pieds et du buste entre le siege (u = 0) et le trottoir (u = 1), en repere de la voiture ---
## siege H ; la porte est a gauche ; la voiture regarde vers -Z
func siege(c, I: Dictionary) -> void: car = c; info = I
func _u(a: float, b: float) -> float: return smoothstep(0.0, 1.0, clampf((u - a) / (b - a), 0.0, 1.0))
func bassin_u() -> Vector3:
	var H: Vector3 = info.seat; var s := H.lerp(Vector3(-0.60, H.y - 0.02, H.z + 0.02), _u(0.0, 0.32)); return s.lerp(Vector3(-1.22, 0.90, H.z + 0.06), _u(0.34, 0.86))
func lacet_u() -> float: return lerpf(lerpf(0.0, 1.25, _u(0.02, 0.36)), 1.45, _u(0.5, 1.0))      # il pivote vers la porte avant de se lever
## place le noeud : sous le bassin, a la hauteur du sol
func suit_voiture(sol: float) -> void:
	var X := Transform3D(car.tilt, car.pos); var p := bassin_u(); var w: Vector3 = X * p; var f: Vector3 = X.basis * Vector3(-sin(lacet_u()), 0, -cos(lacet_u())); var y := lerpf((X * Vector3(p.x, 0.0, p.z)).y, sol, _u(0.45, 0.85)); f.y = 0.0
	global_transform = Transform3D(Basis.looking_at(f.normalized(), Vector3.UP), Vector3(w.x, y, w.z))
func _voiture_bassin() -> float: return bassin_u().y
func _voiture_corps() -> void:
	var H: Vector3 = info.seat; var X := Transform3D(car.tilt, car.pos); var inv := global_transform.affine_inverse() * X; var pen := 0.16 * (1.0 - _u(0.1, 0.4)) * -1.0 + 0.62 * sin(PI * clampf((u - 0.18) / 0.66, 0.0, 1.0))      # dossier, puis buste en avant pour sortir sous le toit
	_turn(bi("Spine"), Quaternion(Vector3.RIGHT, pen * 0.55)); _turn(bi("Spine2"), Quaternion(Vector3.RIGHT, pen * 0.45)); _turn(bi("Neck"), Quaternion(Vector3.RIGHT, -pen * 0.5))
	for k in 2:
		var S: String = ["L ", "R "][k]; var sg := -1.0 if k == 0 else 1.0; var ped := Vector3(H.x + 0.10 * sg, H.y - 0.34, H.z - 0.66); var sol := Vector3(-1.10 if k == 0 else -1.06, 0.09, H.z + (-0.16 if k == 0 else 0.20)); var a := 0.04 if k == 0 else 0.26; var b := 0.32 if k == 0 else 0.56; var q := _u(a, b); var p := ped.lerp(sol, q) + Vector3(0, 0.20 * sin(PI * q), 0)
		if u > 0.86: p = p.lerp(Vector3(-1.22 + 0.0, 0.09, H.z + 0.06 + 0.115 * sg), _u(0.86, 1.0))
		var f := bi(S + "Foot"); var w := inv * p; var fwd := (inv.basis * Vector3(0, 0, -1)).lerp(Vector3(0, 0, -1), q); _limb(bi(S + "Thigh"), bi(S + "Calf"), f, _s(w), _s(Vector3(0.25 * sg, 0.9, 0.0) + fwd)); _set_global_basis(f, Basis(Vector3.UP, atan2(_s(fwd).x, _s(fwd).z)) * Basis(Vector3.RIGHT, -0.5 * (1.0 - q)) * _rest_global(f).basis); _fk(f)
	var vk := 1.0 - _u(0.04, 0.22)      # les mains quittent le volant en dernier
	if vk > 0.0:
		var c := H + Vector3(0, 0.33, -0.47)
		for k in 2: var sg := -1.0 if k == 0 else 1.0; _bras(["L ", "R "][k], vk, inv * (c + Vector3(0.185 * sg, 0.0, 0.05)), inv.basis * Vector3(-0.15 * sg, 0.60, -0.75), inv.basis * Vector3(-sg, 0, 0), 0.8, Vector3(0.55, -0.8, -0.1))
