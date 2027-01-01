class_name Rider
extends Node3D
## Pilote reel (avatar Rocketbox, squelette complet) : assis, pieds sur le plancher, mains sur les poignees.
## Repere du squelette : regard vers +Z ; le noeud est tourne de 180 degres pour regarder vers l'avant du scooter (-Z).
const B := "Bip01 "
var sk: Skeleton3D
var rest: Array[Transform3D] = []
var gp: Array[Transform3D] = []      # pose globale en cours
var par: PackedInt32Array
var helmet: Node3D
var kids := {}
var ecart := Vector2.ZERO; var pole := Vector3(0.42, 0.75, 0.55)      # direction des genoux, repere du squelette : x vers l'exterieur, y vers le haut, z vers l'avant

func build(mat_helm: Material, mat_visor: Material, mat_glove: Material, shoe := "") -> void:
	var s: Node3D = (load("res://models/rider/rider.fbx") as PackedScene).instantiate(); add_child(s); s.rotation.y = PI
	sk = s.find_children("*", "Skeleton3D", true, false)[0]
	for a in s.find_children("*", "AnimationPlayer", true, false): a.queue_free()
	for m in s.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var nm: String = m.mesh.surface_get_material(i).resource_name; var o := StandardMaterial3D.new(); var d := "res://models/rider/"
			if nm.contains("opacity"): o.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; o.alpha_scissor_threshold = 0.99; o.albedo_color = Color(0, 0, 0, 0); m.set_surface_override_material(i, o); continue
			o.albedo_texture = load(d + nm + "_color.png"); o.normal_enabled = true; o.normal_texture = load(d + nm + "_normal.png"); o.normal_scale = 1.1; o.roughness = 0.74; o.metallic_specular = 0.35
			if Gfx.PC: o.rim_enabled = true; o.rim = 0.18; o.rim_tint = 0.4
			m.set_surface_override_material(i, o)
		m.extra_cull_margin = 1.0
	for i in sk.get_bone_count(): rest.append(sk.get_bone_rest(i)); par.append(sk.get_bone_parent(i))
	gp.resize(rest.size()); helmet = Node3D.new(); s.add_child(helmet)
	for q in [["pi_helmet", mat_helm], ["pi_visor", mat_visor]]:
		var mi := MeshInstance3D.new(); mi.mesh = load("res://assets/" + q[0] + ".obj"); mi.material_override = q[1]; helmet.add_child(mi)
	_shoes(s, shoe)

## chaussures en 3D posees sur les chevilles ; le pied d'origine est reduit et reste cache dedans
const SHOES := {tn = "Nike TN", nike = "Nike Blazer"}
var shoes: Array = []
func _shoes(s: Node3D, k: String) -> void:
	if k == "": return
	if not ResourceLoader.exists("res://models/ch_%s_1.glb" % k): k = "tn"      # version telephone : une seule paire
	var f := "res://models/ch_%s_0.glb" % k; if not Gfx.PC or not ResourceLoader.exists(f): f = "res://models/ch_%s_1.glb" % k
	if not ResourceLoader.exists(f): return
	var sc: Node = (load(f) as PackedScene).instantiate(); var me: Mesh; for n in sc.find_children("*", "MeshInstance3D", true, false): me = n.mesh
	sc.free(); var m := StandardMaterial3D.new(); m.albedo_texture = load("res://models/tex/ch_%s.png" % k); m.roughness = 0.62; m.metallic_specular = 0.35; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	for q in 2:
		var mi := MeshInstance3D.new(); mi.mesh = me; mi.material_override = m; s.add_child(mi); var F := _rest_global(bi(["L ", "R "][q] + "Foot")); var sg := 1.0 if q == 0 else -1.0
		shoes.append([mi, F.affine_inverse() * Transform3D(Basis(Vector3.UP, 0.12 * sg) * Basis.from_scale(Vector3(sg, 1.0, 1.0)), Vector3(F.origin.x, 0.0, F.origin.z))])
func bi(n: String) -> int: return sk.find_bone(B + n)
func _loc(i: int) -> Transform3D: return sk.get_bone_pose(i)
## recalcule la pose globale a partir de i (les os sont ranges parent avant enfant)
func _fk(i0 := 0) -> void:
	for i in range(i0, rest.size()): gp[i] = _loc(i) if par[i] < 0 else gp[par[i]] * _loc(i)
func _set_global_basis(i: int, b: Basis) -> void:
	var pb := gp[par[i]].basis; sk.set_bone_pose_rotation(i, (pb.orthonormalized().inverse() * b.orthonormalized()).get_rotation_quaternion())
func _turn(i: int, q: Quaternion) -> void:      # rotation dans le repere du squelette, autour de l'os
	_set_global_basis(i, Basis(q) * gp[i].basis); _fk(i)
static func _arc(a: Vector3, b: Vector3) -> Quaternion:
	a = a.normalized(); b = b.normalized(); return Quaternion.IDENTITY if a.dot(b) > 0.99999 else Quaternion(a, b)

func _limb(a: int, b: int, c: int, t: Vector3, pole: Vector3) -> void:
	var A := gp[a].origin; var l0 := A.distance_to(gp[b].origin); var l1 := gp[b].origin.distance_to(gp[c].origin)
	var d := t - A; var L := clampf(d.length(), 0.08, l0 + l1 - 0.004); d = d.normalized(); var x := (l0 * l0 + L * L - l1 * l1) / (2.0 * L); var h := sqrt(maxf(0.0, l0 * l0 - x * x)); var p := (pole - d * pole.dot(d)).normalized(); var K := A + d * x + p * h
	# plan de flexion : l'axe de l'articulation suit le plan (epaule, coude, main)
	var n0 := (gp[b].origin - A).cross(gp[c].origin - gp[b].origin); _turn(a, _arc(gp[b].origin - A, K - A))
	var n1 := (gp[b].origin - A).cross(gp[c].origin - gp[b].origin); var want := (K - A).cross(A + d * L - K); var ax := (K - A).normalized()
	if n1.length() > 0.002 and want.length() > 0.002: _turn(a, Quaternion(ax, (n1 - ax * n1.dot(ax)).signed_angle_to(want - ax * want.dot(ax), ax)))
	_turn(b, _arc(gp[c].origin - gp[b].origin, A + d * L - gp[b].origin))

## conversion repere du scooter -> squelette
func _s(p: Vector3) -> Vector3: return Vector3(-p.x, p.y, -p.z)

## doigts et paume d'une main posee sur une poignee d'axe ax (repere du scooter). k : 0 gauche, 1 droite
static func prise(a: Vector3, k: int) -> Array:
	var ax := Vector3(-a.x, a.y, -a.z).normalized() * (1.0 if k == 0 else -1.0); var fwd := ax.cross(Vector3.UP).normalized(); if fwd.z < 0.0: fwd = -fwd
	var fx := (fwd * 0.93 - Vector3.UP * 0.34).normalized(); var fy := (-Vector3.UP + fx * fx.dot(Vector3.UP)).normalized(); return [Vector3(-fx.x, fx.y, -fx.z), Vector3(-fy.x, fy.y, -fy.z)]
var genoux := []; var hanche := Vector3.ZERO      # enjambement : un pole par genou, bascule du bassin
var coude := Vector3(0.80, -0.75, -0.25)      # ou pointe le coude
## hip : bassin ; tilt : buste vers l'avant ; gl, gr : poignees [centre, axe] ; ft : chevilles ; look : regard
func pose(hip: Vector3, tilt: float, roll: float, hands: Array, ft: Array, look: Basis) -> void:
	for i in rest.size(): sk.set_bone_pose_rotation(i, rest[i].basis.get_rotation_quaternion()); sk.set_bone_pose_position(i, rest[i].origin)
	sk.set_bone_pose_position(0, _s(hip)); _fk()
	var X := Vector3.RIGHT; var Z := Vector3.BACK      # +X : pencher vers l'avant (+Z du squelette)
	_turn(bi("Pelvis"), Quaternion(X, -0.22 + tilt * 0.3)); if hanche != Vector3.ZERO: _turn(bi("Pelvis"), Quaternion(Vector3.UP, hanche.y) * Quaternion(Z, hanche.z))
	_turn(bi("Spine"), Quaternion(X, 0.20 + tilt * 0.35) * Quaternion(Z, roll * 0.3))
	_turn(bi("Spine1"), Quaternion(X, 0.12 + tilt * 0.25) * Quaternion(Z, roll * 0.3)); _turn(bi("Spine2"), Quaternion(X, 0.06 + tilt * 0.10)); _turn(bi("Neck"), Quaternion(X, -0.06 - tilt * 0.45))
	# tete : regard horizontal
	var hd := bi("Head"); var lb := Basis(Vector3(look.x.x, look.x.y, -look.x.z), Vector3(-look.y.x, look.y.y, -look.y.z), Vector3(-look.z.x, -look.z.y, look.z.z)) if false else Basis(Vector3.UP, PI) * look * Basis(Vector3.UP, -PI)
	_set_global_basis(hd, lb * _rest_global(hd).basis); _fk(hd)
	for k in 2:
		var S: String = ["L ", "R "][k]; var sg := 1.0 if k == 0 else -1.0
		# epaules legerement avancees
		_turn(bi(S + "Clavicle"), Quaternion(Vector3.UP, -0.16 * sg) * Quaternion(Z, -0.05 * sg))
		var g: Vector3 = _s(hands[k][0]); var H: Array = [hands[k][1], hands[k][2]] if hands[k].size() > 2 else prise(hands[k][1], k); var serre: float = hands[k][3] if hands[k].size() > 2 else 1.0
		var fx := _s(H[0]).normalized(); var fy := _s(H[1]); fy = (fy - fx * fy.dot(fx)).normalized(); var fz := fx.cross(fy)
		var wr := g - fx * 0.082 - fy * 0.030
		_limb(bi(S + "UpperArm"), bi(S + "Forearm"), bi(S + "Hand"), wr, Vector3(coude.x * sg, coude.y, coude.z))
		_set_global_basis(bi(S + "Hand"), Basis(fx, fy, fz)); _fk(bi(S + "Hand"))
		for f in range(1, 5):
			for j in 3: var b := bi(S + "Finger%d%s" % [f, ["", "1", "2"][j]]); sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b) * Quaternion(Vector3.BACK, [0.78, 1.15, 0.80][j] * serre))
		for j in 3: var b := bi(S + "Finger0" + ["", "1", "2"][j]); sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b) * Quaternion(Vector3.BACK, [0.25, 0.35, 0.45][j]))
		# jambes
		_limb(bi(S + "Thigh"), bi(S + "Calf"), bi(S + "Foot"), _s(ft[k][0]), Vector3((pole.x + (ecart.x if k == 0 else ecart.y)) * sg, pole.y, pole.z) if genoux.is_empty() else Vector3(genoux[k].x * sg, genoux[k].y, genoux[k].z))      # le genou s'ouvre du cote du virage
		var fr := _rest_global(bi(S + "Foot")).basis; _set_global_basis(bi(S + "Foot"), Basis(Vector3.UP, 0.12 * sg + (float(ft[k][2]) if ft[k].size() > 2 else 0.0)) * Basis(X, ft[k][1]) * fr); _fk(bi(S + "Foot"))
	if fondu_k < 1.0: _fondre()
	_habille()
## pose seulement les mains par-dessus une marche enregistree : porter un colis, montrer du doigt
func mains(H: Array, w: float) -> void:
	for k in 2:
		var S: String = ["L ", "R "][k]; var sg := 1.0 if k == 0 else -1.0; var i := bi(S + "Hand"); var fx := _s(H[k][1]).normalized(); var fy := _s(H[k][2]); fy = (fy - fx * fy.dot(fx)).normalized(); var b0 := gp[i].basis.orthonormalized()
		_limb(bi(S + "UpperArm"), bi(S + "Forearm"), i, gp[i].origin.lerp(_s(H[k][0]) - fx * 0.082 - fy * 0.030, w), Vector3(0.80 * sg, -0.75, -0.25)); _set_global_basis(i, Basis(b0.get_rotation_quaternion().slerp(Basis(fx, fy, fx.cross(fy)).get_rotation_quaternion(), w))); _fk(i)
## casque et chaussures suivent la tete et les chevilles, quelle que soit la pose
func _habille() -> void:
	var hd := bi("Head"); sk.set_bone_pose_scale(hd, Vector3.ONE * 0.86)
	for k in shoes.size(): var i := bi(["L ", "R "][k] + "Foot"); shoes[k][0].transform = Transform3D(gp[i].basis.orthonormalized(), gp[i].origin) * shoes[k][1]; sk.set_bone_pose_scale(i, Vector3.ONE * 0.62)
	var lb := gp[hd].basis.orthonormalized() * _rest_global(hd).basis.orthonormalized().inverse(); helmet.transform = Transform3D(lb * Basis(Vector3.UP, PI), gp[hd].origin + lb * HELM)
const HELM := Vector3(0, 0.088, 0.024)

var _rg := {}
func _rest_global(i: int) -> Transform3D:
	if not _rg.has(i): _rg[i] = sk.get_bone_global_rest(i)
	return _rg[i]

## --- mouvements reels (captures CMU et Rocketbox) : se relever, marcher, trottiner ---
static var CLR := {}
static func clips_pilote() -> void:
	if not CLR.is_empty(): return
	var f := FileAccess.open("res://models/rider/chute.bin", FileAccess.READ); var n := f.get_32(); CLR = bytes_to_var(f.get_buffer(f.get_length() - 4).decompress(n, FileAccess.COMPRESSION_ZSTD))
static func _quat(c: Dictionary, b: String, f: float) -> Quaternion:
	var r: PackedFloat32Array = c.os[b]; var n: int = c.n; var i := clampi(int(f), 0, n - 1); var j := mini(i + 1, n - 1); var k := clampf(f - i, 0.0, 1.0); var a := Quaternion(r[i * 4], r[i * 4 + 1], r[i * 4 + 2], r[i * 4 + 3]).normalized(); return a.slerp(Quaternion(r[j * 4], r[j * 4 + 1], r[j * 4 + 2], r[j * 4 + 3]).normalized(), k)
static func bassin(c: Dictionary, f: float) -> Vector3: var i := clampi(int(f), 0, c.n - 1); return (c.pos[i] as Vector3).lerp(c.pos[mini(i + 1, c.n - 1)], clampf(f - i, 0.0, 1.0))
var _os: Array = []; var instant: Array[Quaternion] = []; var instant_p := Vector3.ZERO; var fondu_k := 1.0
## garde la pose actuelle : la suivante s'y raccorde (fondu_k de 0 a 1)
func fige() -> void:
	instant.clear(); for i in rest.size(): instant.append(sk.get_bone_pose_rotation(i))
	instant_p = sk.get_bone_pose_position(0)
func _fondre() -> void:
	if instant.is_empty(): return
	for i in rest.size(): sk.set_bone_pose_rotation(i, instant[i].slerp(sk.get_bone_pose_rotation(i), fondu_k))
	sk.set_bone_pose_position(0, instant_p.lerp(sk.get_bone_pose_position(0), fondu_k)); _fk()
## A au temps fa (image), melange a B au temps fb selon k ; hp : bassin dans le repere du squelette
func joue(A: Dictionary, fa: float, hp: Vector3, B := {}, fb := 0.0, k := 0.0) -> void:
	if _os.is_empty(): for i in rest.size(): _os.append(sk.get_bone_name(i).replace("Bip01 ", "").replace("Bip01", "Racine"))
	for i in rest.size():
		var n: String = _os[i]; var q := rest[i].basis.get_rotation_quaternion(); if n.contains("Finger"): q = q * Quaternion(Vector3.BACK, 0.10 if n.contains("Finger0") else 0.34)
		if A.os.has(n): q = _quat(A, n, fa)
		if k > 0.0 and B.os.has(n): q = q.slerp(_quat(B, n, fb), k)
		sk.set_bone_pose_rotation(i, q); sk.set_bone_pose_position(i, rest[i].origin)
	sk.set_bone_pose_position(0, hp); _fk()
	if fondu_k < 1.0: _fondre()
	_habille()
func pied(k: int) -> Vector3: var o := gp[bi(["L ", "R "][k] + "Foot")].origin; return global_transform * Vector3(-o.x, o.y, -o.z)      # cheville dans le monde
