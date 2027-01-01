class_name Pompe
extends Node3D
## PC : distributeur de la station. Le pistolet se decroche, le tuyau le suit, le compteur tourne.
## Repere local : x largeur (le pistolet pend du cote +x), y haut, z face ; origine au pied de l'appareil.
const TIRE := 3.9      # longueur de tuyau
const BEC := Vector3(0, -0.01, -0.30)      # bout du bec, repere du pistolet
var rep := Transform3D.IDENTITY; var ancre := Vector3.ZERO; var face := 0.25; var ly := 1.5; var bord := 0.55; var pi: MeshInstance3D; var tu: MeshInstance3D; var tx: Array = []; var tenu := false; var sol := 0.0
static var _mesh: Mesh = null; static var _gaine: StandardMaterial3D = null
static func _mat(c: Color, r: float, me := 0.0) -> StandardMaterial3D: var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = r; m.metallic = me; return m
static func pistolet() -> Mesh:
	if _mesh != null: return _mesh
	var g := Geo.new(); var n := _mat(Color(0.018, 0.018, 0.020), 0.55); var j := _mat(Color(0.80, 0.50, 0.02), 0.45); var f := _mat(Color(0.62, 0.63, 0.65), 0.28, 0.9)
	g.tube(n, Vector3(0, 0.022, 0.085), Vector3(0, 0.036, -0.05), 0.019, 0.024, 10); g.tube(j, Vector3(0, 0.036, -0.045), Vector3(0, 0.038, -0.125), 0.029, 0.027, 12); g.box(n, Vector3(0, -0.005, 0.035), Vector3(0.030, 0.062, 0.095), Color.WHITE, 1.0, 0.0, true)
	g.tube(f, Vector3(0, 0.038, -0.12), Vector3(0, 0.024, -0.235), 0.0125, 0.0115, 10); g.tube(f, Vector3(0, 0.024, -0.235), BEC, 0.0115, 0.0110, 10)
	for q in [[Vector3(0, -0.03, 0.075), Vector3(0, -0.078, 0.062)], [Vector3(0, -0.078, 0.062), Vector3(0, -0.082, -0.030)], [Vector3(0, -0.082, -0.030), Vector3(0, 0.018, -0.062)]]: g.tube(n, q[0], q[1], 0.0055, 0.0055, 6)
	g.tube(f, Vector3(0, -0.040, 0.050), Vector3(0, -0.052, -0.030), 0.0045, 0.0045, 6); _mesh = g.mesh(); return _mesh
## larg : demi-largeur, e : demi-epaisseur, h : hauteur du pistolet, y_ec : centre du compteur
func monte(larg: float, e: float, h: float, y_ec: float, ile: float, l_ec: float) -> void:
	face = e; ly = y_ec; bord = ile; rep = Transform3D(Basis.looking_at(Vector3(-0.10, 0.99, 0.0), Vector3.RIGHT), Vector3(larg + 0.055, h, 0.0)); ancre = Vector3(larg - 0.01, h - 0.42, 0.05)
	pi = MeshInstance3D.new(); pi.mesh = pistolet(); add_child(pi); pi.top_level = true; pi.visibility_range_end = 70.0; pi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tu = MeshInstance3D.new(); tu.mesh = ArrayMesh.new(); add_child(tu); tu.top_level = true; tu.visibility_range_end = 70.0
	if _gaine == null: _gaine = _mat(Color(0.016, 0.016, 0.018), 0.62)
	var po := StandardMaterial3D.new(); po.albedo_color = Color(0.010, 0.012, 0.011); po.roughness = 0.18; var su := _mat(Color(0.02, 0.05, 0.22), 0.5)
	for f in [1.0, -1.0]:
		for z in [[su, Vector2(l_ec + 0.03, 0.20), 0.0015], [po, Vector2(l_ec, 0.17), 0.003]]: var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = z[1]; q.material = z[0]; m.mesh = q; m.position = Vector3(0, ly, f * (face + z[2] + 0.008)); m.rotation.y = 0.0 if f > 0.0 else PI; m.visibility_range_end = 60.0; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m)
		for z in [["0.00", 0.040, 1.0], ["0", -0.040, 1.0], ["لتر", 0.042, -1.0], ["دج", -0.038, -1.0]]:
			var l := Label3D.new(); l.font = load("res://assets/Tajawal-Bold.ttf"); l.text = z[0]; l.font_size = 72 if z[2] > 0.0 else 44; l.pixel_size = 0.0011; l.outline_size = 0; l.shaded = false; l.double_sided = false; l.modulate = Color(1.0, 0.72, 0.16) if z[2] > 0.0 else Color(0.75, 0.78, 0.80); l.visibility_range_end = 22.0; l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if z[2] > 0.0 else HORIZONTAL_ALIGNMENT_LEFT; l.position = Vector3((l_ec * 0.5 - 0.10 if z[2] > 0.0 else l_ec * 0.5 - 0.085) * f, ly + z[1], f * (face + 0.013)); l.rotation.y = 0.0 if f > 0.0 else PI; add_child(l)
			if z[2] > 0.0: tx.append(l)
func _ready() -> void: repose.call_deferred()
func affiche(l: float, d: float) -> void:
	var a := "%.2f" % l; var b := str(int(d))
	for i in tx.size(): var t: String = a if i % 2 == 0 else b; if tx[i].text != t: tx[i].text = t
func repos_g() -> Transform3D: return global_transform.orthonormalized() * rep
func repose() -> void: tenu = false; _pose(repos_g(), 1.35)
func tient(t: Transform3D) -> void: tenu = true; _pose(t, TIRE)
func _pose(t: Transform3D, lg: float) -> void: pi.global_transform = t; _tuyau(global_transform * ancre, t * Vector3(0, 0.020, 0.088), lg, t.basis.z)
## le tuyau pend entre l'appareil et le pistolet ; le surplus traine par terre
func _tuyau(a: Vector3, b: Vector3, lg: float, arr: Vector3) -> void:
	var N := 22; var S := 7; var v := PackedVector3Array(); var n := PackedVector3Array(); var ix := PackedInt32Array(); var d := a.distance_to(b); var fl := 0.72 * sqrt(maxf(0.0, lg * lg - d * d)) * 0.5; var P: Array = []; var bas := sol + 0.02; var cote := global_basis.x.normalized()
	for i in N + 1:
		var t := i / float(N); var p := a.lerp(b, t) + Vector3.DOWN * fl * 4.0 * t * (1.0 - t) + cote * 0.13 * sin(PI * minf(t * 2.2, 1.0)) * (1.0 - t) + arr * 0.10 * sin(PI * t) * t; p.y = maxf(p.y, bas); P.append(p - a)
	for i in N + 1:
		var tg: Vector3 = ((P[mini(i + 1, N)] as Vector3) - P[maxi(i - 1, 0)]).normalized(); var u := tg.cross(Vector3.UP if absf(tg.y) < 0.92 else Vector3.RIGHT).normalized(); var w := u.cross(tg)
		for k in S: var an := TAU * k / S; var q := u * cos(an) + w * sin(an); v.append(P[i] + q * 0.0125); n.append(q)
		if i < N: for k in S: var o := i * S; var k2 := (k + 1) % S; ix.append_array([o + k, o + S + k, o + k2, o + k2, o + S + k, o + S + k2])
	var A := []; A.resize(Mesh.ARRAY_MAX); A[Mesh.ARRAY_VERTEX] = v; A[Mesh.ARRAY_NORMAL] = n; A[Mesh.ARRAY_INDEX] = ix; var m: ArrayMesh = tu.mesh; m.clear_surfaces(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A); m.surface_set_material(0, _gaine); tu.global_transform = Transform3D(Basis.IDENTITY, a)
