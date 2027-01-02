class_name Facades extends Node
## Habillage en relief des immeubles proches : balcons, stores, enseignes, linge, jardinieres, perrons, terrasses.
## Une tache par tuile calcule les instances, le fil principal ne fait que les poser.
const GR := 4.35; const FL := 3.25; const CO := 1.0; const CH := 40.0; const DB := 0.52
# garde-corps peints [haut, bas, [x0, x1, ...]] par style (6) et par etage de la texture (4), comme dans imm.gdshaderinc
const BR := [[0.5127, 0.7099, [0.0000, 0.4632, 0.6249, 0.9927]],
	[0.5513, 0.7308, [0.0000, 0.4632, 0.6249, 0.9927]],
	[0.5607, 0.7494, [0.0000, 0.4632, 0.6249, 0.9927]],
	[0.5767, 0.7619, [0.0000, 0.4632, 0.6249, 0.9927]],
	[0.6623, 0.9169, [0.0385, 0.9743]],
	[0.6597, 0.9241, [0.0385, 0.9743]],
	[0.6514, 0.9059, [0.0385, 0.9743]],
	[0.6607, 0.9184, [0.0385, 0.9743]],
	[0.6454, 0.8980, [0.3794, 0.6423]],
	[0.6199, 0.8868, [0.3794, 0.6423]],
	[0.6293, 0.8853, [0.3794, 0.6423]],
	[0.6369, 0.8997, [0.3794, 0.6423]],
	[0.6575, 0.9309, [0.0178, 0.9645]],
	[0.6545, 0.9298, [0.0178, 0.9645]],
	[0.6579, 0.9211, [0.0178, 0.9645]],
	[0.6559, 0.9247, [0.0178, 0.9645]],
	[0.6380, 0.9199, [0.0375, 0.9783]],
	[0.6467, 0.9049, [0.0375, 0.9783]],
	[0.6505, 0.9086, [0.0375, 0.9783]],
	[0.6514, 0.9135, [0.0375, 0.9783]],
	[0.7066, 0.9439, [0.0848, 0.3067, 0.3511, 0.6785, 0.7239, 0.9458]],
	[0.6535, 0.9155, [0.0651, 0.3146, 0.3659, 0.6637, 0.7160, 0.9645]],
	[0.6514, 0.9054, [0.0404, 0.9822]],
	[0.6556, 0.9174, [0.0582, 0.9753]]]
# devantures : [enseigne x0, x1, bas, hauteur], stores [x0, x1, haut, bas, avancee], porte (x), places de terrasse
const DEV := [
	{e = [0.15, 0.68, 3.93, 0.40], s = [[0.119, 0.694, 3.92, 2.80, 1.15]], p = 0.868, t = [0.22, 0.56], pe = 0.75},
	{e = [0.287, 0.941, 2.97, 0.80], s = [], p = 0.153, t = [0.42, 0.80], pe = 0.95},
	{e = [], s = [], p = 0.509, t = [0.18, 0.84], pe = 0.0},
	{e = [0.27, 0.73, 3.70, 0.46], s = [], p = 0.504, t = [0.17, 0.83], pe = 0.55},
	{e = [0.355, 0.665, 2.40, 0.46], s = [[0.025, 0.345, 3.00, 2.36, 0.95], [0.675, 0.985, 3.00, 2.36, 0.95]], p = 0.509, t = [0.20, 0.82], pe = 0.95},
	{e = [0.28, 0.72, 3.18, 0.52], s = [], p = 0.516, t = [0.20, 0.83], pe = 0.8}]
const OMBRE := {bal = true, cord = false, store = true, ens = false, linge = false, jard = false, croix = false, cafe = true, pot = false, caisse = false, bac = false, clim = true, parab = true}
const FIN := ["bal", "cord"]      # decoupes en cases de 40 m ; le reste, plus rare, en cases de 80 m : moins d'appels de dessin
var c: Node; var M: Dictionary; var K: Carte
var U := {}
var lots := {}          # tuile -> tache
var file: Array = []    # noeuds a poser
class Lot:
	var o: Vector3; var bat: PackedFloat32Array; var d := {}; var node: Node3D; var id := -1; var ok := false; var y0 := 1e9; var y1 := -1e9; var murs := PackedFloat32Array()

func setup(city: Node) -> void:
	c = city; M = c.M; K = c.K; _mats(); _meshes()
func _mats() -> void:
	var st: StandardMaterial3D = c.std("plaster", "plaster_n", 0.5, 0.88); st.uv1_triplanar = true; st.uv1_world_triplanar = true; st.vertex_color_use_as_albedo = true; M.pierre = st
	M.bal = c.shm("balcon", {tex = c.tx("plaster"), noise = c.tx("noise")}); M.fer = c.shm("ferron", {fer = c.tx("ferron")})
	M.toile = c.shm("store", {noise = c.tx("noise")}); M.linge = c.shm("linge", {}); M.croix = c.shm("croix", {})

## balcon : contour en 8 points (dos, angles arrondis, face), extrude ; tout est mis a l'echelle par le nuanceur
func _balcon() -> ArrayMesh:
	var P := [[0, 0, -1.0, 0.0], [0, 1, -1.0, 0.0], [0, 1, -0.7071, 0.7071], [0, 1, 0.0, 1.0], [1, 1, 0.0, 1.0], [1, 1, 0.7071, 0.7071], [1, 1, 1.0, 0.0], [1, 0, 1.0, 0.0]]
	var m := ArrayMesh.new()
	for s in 2:
		var V := PackedVector3Array(); var N := PackedVector3Array(); var T := PackedVector2Array(); var W := PackedVector2Array(); var C := PackedFloat32Array(); var I := PackedInt32Array(); var X := PackedFloat32Array()
		var q := func(pts: Array, nn: Array, kd: float, iron: float):      # [x, y, avant, cx, cz, dehors] : bas gauche, bas droite, haut droite, haut gauche
			var k := V.size()
			for i in 4: V.append(Vector3(pts[i][0], pts[i][1], pts[i][2])); N.append(nn[i]); T.append(Vector2(iron, 0)); W.append(Vector2(kd, 0)); C.append_array([pts[i][3], pts[i][4], pts[i][5]]); X.append_array([1, 0, 0, 1])
			I.append_array([k, k + 2, k + 1, k, k + 3, k + 2])
		var at := func(i: int, y: float, o: float) -> Array: return [P[i][0], y, P[i][1], P[i][2], P[i][3], o]
		var nr := func(i: int) -> Vector3: return Vector3(P[i][2], 0, P[i][3])
		if s == 0:
			for i in 7: q.call([at.call(i, -0.25, 0.035), at.call(i + 1, -0.25, 0.035), at.call(i + 1, 0.0, 0.035), at.call(i, 0.0, 0.035)], [nr.call(i), nr.call(i + 1), nr.call(i + 1), nr.call(i)], 0.0, 0.0)
			for i in 7: q.call([at.call(i, -0.25, -0.03), at.call(i + 1, -0.25, -0.03), at.call(i + 1, -0.25, 0.035), at.call(i, -0.25, 0.035)], [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN], 0.0, 0.0)
			for i in 7: q.call([at.call(i, -1.0, -0.03), at.call(i + 1, -1.0, -0.03), at.call(i + 1, -0.25, -0.03), at.call(i, -0.25, -0.03)], [nr.call(i), nr.call(i + 1), nr.call(i + 1), nr.call(i)], 0.0, 0.0)
			for j in 3:
				q.call([at.call(j + 1, 0.0, 0.035), at.call(6 - j, 0.0, 0.035), at.call(7 - j, 0.0, 0.035), at.call(j, 0.0, 0.035)], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP], 0.0, 0.0)
				q.call([at.call(j, -1.0, -0.03), at.call(7 - j, -1.0, -0.03), at.call(6 - j, -1.0, -0.03), at.call(j + 1, -1.0, -0.03)], [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN], 0.0, 0.0)
			for x in [0.05, 0.36, 0.64, 0.95]:      # consoles
				var p := func(sx: float, y: float, z: float) -> Array: return [x, y, 1.0, sx * 0.075, 0.0, z]
				q.call([p.call(-1, -1.36, 0.0), p.call(1, -1.36, 0.0), p.call(1, -1.16, 0.17), p.call(-1, -1.16, 0.17)], [Vector3(0, -0.6, 0.8), Vector3(0, -0.6, 0.8), Vector3(0, -0.5, 0.86), Vector3(0, -0.5, 0.86)], 1.0, 0.0)
				q.call([p.call(-1, -1.16, 0.17), p.call(1, -1.16, 0.17), p.call(1, -1.08, 0.36), p.call(-1, -1.08, 0.36)], [Vector3(0, -0.8, 0.6), Vector3(0, -0.8, 0.6), Vector3(0, -0.5, 0.86), Vector3(0, -0.5, 0.86)], 1.0, 0.0)
				q.call([p.call(-1, -1.08, 0.36), p.call(1, -1.08, 0.36), p.call(1, -1.0, 0.36), p.call(-1, -1.0, 0.36)], [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK], 1.0, 0.0)
				q.call([p.call(-1, -1.36, 0.0), p.call(-1, -1.16, 0.17), p.call(-1, -1.0, 0.17), p.call(-1, -1.0, 0.0)], [Vector3.LEFT, Vector3.LEFT, Vector3.LEFT, Vector3.LEFT], 1.0, 0.0); q.call([p.call(-1, -1.16, 0.17), p.call(-1, -1.08, 0.36), p.call(-1, -1.0, 0.36), p.call(-1, -1.0, 0.17)], [Vector3.LEFT, Vector3.LEFT, Vector3.LEFT, Vector3.LEFT], 1.0, 0.0)
				q.call([p.call(1, -1.16, 0.17), p.call(1, -1.36, 0.0), p.call(1, -1.0, 0.0), p.call(1, -1.0, 0.17)], [Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT], 1.0, 0.0); q.call([p.call(1, -1.08, 0.36), p.call(1, -1.16, 0.17), p.call(1, -1.0, 0.17), p.call(1, -1.0, 0.36)], [Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT], 1.0, 0.0)
		else:
			for i in 7: q.call([at.call(i, 0.0, -0.05), at.call(i + 1, 0.0, -0.05), at.call(i + 1, 1.0, -0.05), at.call(i, 1.0, -0.05)], [nr.call(i), nr.call(i + 1), nr.call(i + 1), nr.call(i)], 0.0, 0.0)
			for i in 7:
				q.call([at.call(i, 1.0, -0.02), at.call(i + 1, 1.0, -0.02), at.call(i + 1, 1.04, -0.02), at.call(i, 1.04, -0.02)], [nr.call(i), nr.call(i + 1), nr.call(i + 1), nr.call(i)], 0.0, -1.0)
				q.call([at.call(i, 1.04, -0.02), at.call(i + 1, 1.04, -0.02), at.call(i + 1, 1.04, -0.08), at.call(i, 1.04, -0.08)], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP], 0.0, -1.0)
				q.call([at.call(i, 1.0, -0.08), at.call(i + 1, 1.0, -0.08), at.call(i + 1, 1.0, -0.02), at.call(i, 1.0, -0.02)], [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN], 0.0, -1.0)
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = V; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_TANGENT] = X; a[Mesh.ARRAY_TEX_UV] = T; a[Mesh.ARRAY_TEX_UV2] = W; a[Mesh.ARRAY_INDEX] = I; a[Mesh.ARRAY_CUSTOM0] = C
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT); m.surface_set_material(s, [M.bal, M.fer][s])
	return m

func _meshes() -> void:
	U.bal = _balcon(); var g := Geo.new(); var W := Color.WHITE
	g.box(M.pierre, Vector3(0.5, 0.5, 0.5), Vector3.ONE, W, 1.0, 0.0, true); U.cord = g.mesh(); U.ens = c.U.sign
	# store : toile inclinee, joues, lambrequin
	var m := ArrayMesh.new(); var p: RefCounted = c.Piece.new(); var U0 := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]; var F := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]; var R := [Vector2.RIGHT, Vector2.RIGHT, Vector2.RIGHT, Vector2.RIGHT]
	for i in 6: var a := i / 6.0; var b := (i + 1) / 6.0; p.quad([Vector3(a, -1, 1), Vector3(b, -1, 1), Vector3(b, 0, 0), Vector3(a, 0, 0)], Vector3(0, 0.72, 0.69), [Vector2(a, 1), Vector2(b, 1), Vector2(b, 0), Vector2(a, 0)], F); p.quad([Vector3(a, -1.22, 1), Vector3(b, -1.22, 1), Vector3(b, -1, 1), Vector3(a, -1, 1)], Vector3.BACK, [Vector2(a, 1), Vector2(b, 1), Vector2(b, 0), Vector2(a, 0)], R)
	for x in [0.0, 1.0]: p.quad([Vector3(x, -1, 0), Vector3(x, -1, 1), Vector3(x, -1, 1), Vector3(x, 0, 0)], Vector3.LEFT if x < 0.5 else Vector3.RIGHT, U0, F)
	p.add(m, M.toile); U.store = m
	m = ArrayMesh.new(); p = c.Piece.new()
	for i in 4: var a := -i / 4.0; var b := -(i + 1) / 4.0; for j in 3: var x := j / 3.0 - 0.5; var y := (j + 1) / 3.0 - 0.5; p.quad([Vector3(x, b, 0), Vector3(y, b, 0), Vector3(y, a, 0), Vector3(x, a, 0)], Vector3.BACK, [Vector2(x + 0.5, -b), Vector2(y + 0.5, -b), Vector2(y + 0.5, -a), Vector2(x + 0.5, -a)], F)
	p.add(m, M.linge); U.linge = m
	# jardiniere fleurie
	g = Geo.new(); g.box(M.paint, Vector3(0, 0.0, 0), Vector3(0.78, 0.17, 0.19), Color(0.36, 0.14, 0.07), 1.0, 0.0, true)
	for i in 3: var x := -0.26 + i * 0.26; c._card(g, Vector3(x, 0.24, 0.02), Vector3(0.30, 0, 0.12 * (i - 1)), Vector3(0, 0.27, 0.07), Color(1.05, 1.0, 1.0), Vector3(0, -0.3, -0.2), M.bougain if i != 1 else M.leaves); c._card(g, Vector3(x, 0.20, 0.0), Vector3(0.10, 0, 0.24), Vector3(0, 0.24, 0), Color(0.85, 0.95, 0.75), Vector3(0, -0.3, -0.2), M.leaves)
	c._card(g, Vector3(0.0, -0.20, 0.11), Vector3(0.40, 0, 0), Vector3(0, 0.30, 0.02), W, Vector3(0, 0, -0.5), M.drape); U.jard = g.mesh()
	# croix de pharmacie sur potence
	m = ArrayMesh.new(); p = c.Piece.new(); var e := 0.105; var L := 0.36
	for zz in [0.06, -0.06]:
		for q in [[-L, L, -e * 1.15, e * 1.15], [-e * 1.15, e * 1.15, e * 1.15, L], [-e * 1.15, e * 1.15, -L, -e * 1.15]]:
			var A := [Vector3(q[0], q[2], zz), Vector3(q[1], q[2], zz), Vector3(q[1], q[3], zz), Vector3(q[0], q[3], zz)]; var T := []; for v in A: T.append(Vector2(v.x / L * 0.5 + 0.5, v.y / L * 0.5 + 0.5))
			p.quad(A, Vector3.BACK, T, F)
	for q in [[-L, L, e * 1.15], [-L, L, -e * 1.15], [-e, e, L], [-e, e, -L]]: p.quad([Vector3(q[0], q[2], 0.06), Vector3(q[1], q[2], 0.06), Vector3(q[1], q[2], -0.06), Vector3(q[0], q[2], -0.06)], Vector3.UP, U0, R)
	p.quad([Vector3(-0.62, -0.02, 0), Vector3(-L, -0.02, 0), Vector3(-L, 0.02, 0), Vector3(-0.62, 0.02, 0)], Vector3.BACK, U0, R); p.add(m, M.croix); U.croix = m
	# terrasse : gueridon et deux chaises
	g = Geo.new(); var fe := Color(0.03, 0.03, 0.032); var bo := Color(0.30, 0.15, 0.06)
	g.tube(M.paint, Vector3(0, 0.72, 0), Vector3(0, 0.75, 0), 0.33, 0.33, 14, Color(0.62, 0.60, 0.56)); g.tube(M.metal, Vector3(0, 0.03, 0), Vector3(0, 0.72, 0), 0.03, 0.03, 6, fe); g.tube(M.metal, Vector3(0, 0, 0), Vector3(0, 0.04, 0), 0.22, 0.05, 8, fe)
	for s in [-1.0, 1.0]:
		var x: float = s * 0.66; g.box(M.paint, Vector3(x, 0.45, 0), Vector3(0.40, 0.035, 0.40), bo)
		for q in [[-0.17, -0.17], [0.17, -0.17], [-0.17, 0.17], [0.17, 0.17]]: g.tube(M.paint, Vector3(x + q[0], 0, q[1]), Vector3(x + q[0] * 0.95, 0.45, q[1] * 0.95), 0.016, 0.016, 4, bo, Vector2.ONE, false)
		var bx: float = x + s * 0.19; g.box(M.paint, Vector3(bx, 0.80, 0), Vector3(0.03, 0.12, 0.38), bo); g.box(M.paint, Vector3(bx, 0.62, 0), Vector3(0.025, 0.06, 0.36), bo)
		for z in [-0.17, 0.17]: g.tube(M.paint, Vector3(bx, 0.45, z), Vector3(bx + s * 0.02, 0.86, z), 0.015, 0.015, 4, bo, Vector2.ONE, false)
	for x in [-0.1, 0.12]: g.tube(M.paint, Vector3(x, 0.75, 0.05 - x * 0.5), Vector3(x, 0.83, 0.05 - x * 0.5), 0.028, 0.035, 7, Color(0.85, 0.84, 0.80))
	U.cafe = g.mesh()
	# pot de terre cuite avec arbuste
	g = Geo.new(); g.tube(M.paint, Vector3.ZERO, Vector3(0, 0.40, 0), 0.17, 0.25, 10, Color(0.40, 0.17, 0.08)); g.tube(M.paint, Vector3(0, 0.38, 0), Vector3(0, 0.45, 0), 0.275, 0.275, 10, Color(0.42, 0.18, 0.085))
	for i in 4: var a := i * PI / 4; c._card(g, Vector3(0, 0.92, 0), Vector3(cos(a), 0, sin(a)) * 0.42, Vector3.UP * 0.52, Color(0.80, 0.95, 0.70), Vector3(0, 0.3, 0), M.leaves)
	U.pot = g.mesh()
	# cageots de fruits et legumes
	g = Geo.new(); var fr := [Color(0.72, 0.25, 0.02), Color(0.55, 0.04, 0.03), Color(0.12, 0.30, 0.05), Color(0.70, 0.48, 0.04)]; var rg := RandomNumberGenerator.new(); rg.seed = 4
	for i in 4:
		for j in 2:
			var o := Vector3(-0.75 + i * 0.5, 0.62 - j * 0.30, -0.12 + j * 0.38); g.box(M.paint, o - Vector3(0, 0.10, 0), Vector3(0.47, 0.18, 0.36), Color(0.42, 0.28, 0.13)); g.box(M.paint, Vector3(o.x, (o.y - 0.19) * 0.5, o.z), Vector3(0.44, o.y - 0.19, 0.30), Color(0.20, 0.13, 0.07)); var col: Color = fr[(i * 2 + j * 3) % 4]
			for u in 4: for v in 3: var ctr := o + Vector3(-0.165 + u * 0.11 + rg.randf_range(-0.01, 0.01), 0.0, -0.11 + v * 0.11); var k := rg.randf_range(0.8, 1.15); g.tube(M.paint, ctr - Vector3(0, 0.03, 0), ctr + Vector3(0, 0.028, 0), 0.055, 0.042, 6, col * k, Vector2.ONE, false); g.tube(M.paint, ctr + Vector3(0, 0.028, 0), ctr + Vector3(0, 0.05, 0), 0.042, 0.012, 6, col * k * 1.1)
	U.caisse = g.mesh()
	# climatiseur sur ses equerres, et antenne parabolique tournee vers le sud : on en voit a chaque immeuble d'Alger
	g = Geo.new(); var gc_ := Color(0.62, 0.61, 0.57); g.box(M.paint, Vector3(0, 0.29, 0.20), Vector3(0.80, 0.56, 0.30), gc_); g.tube(M.paint, Vector3(-0.12, 0.29, 0.351), Vector3(-0.12, 0.29, 0.358), 0.225, 0.225, 16, Color(0.06, 0.06, 0.06)); g.tube(M.paint, Vector3(-0.12, 0.29, 0.356), Vector3(-0.12, 0.29, 0.372), 0.055, 0.050, 8, gc_ * 0.8)
	for q_ in 5: g.box(M.paint, Vector3(-0.12, 0.13 + q_ * 0.08, 0.365), Vector3(0.44, 0.008, 0.008), gc_ * 0.9)
	g.box(M.paint, Vector3(0.28, 0.29, 0.352), Vector3(0.18, 0.44, 0.006), gc_ * 0.85); for x in [-0.28, 0.28]: g.box(M.metal, Vector3(x, 0.0, 0.18), Vector3(0.035, 0.035, 0.36), fe); g.box(M.metal, Vector3(x, -0.13, 0.03), Vector3(0.035, 0.28, 0.03), fe)
	g.tube(M.paint, Vector3(0.36, 0.20, 0.10), Vector3(0.43, -0.55, 0.02), 0.020, 0.020, 5, Color(0.55, 0.54, 0.50), Vector2.ONE, false); U.clim = g.mesh()
	g = Geo.new(); var gp_ := Color(0.58, 0.57, 0.54); g.tube(M.metal, Vector3(0, -0.45, 0), Vector3(0, 0.02, 0), 0.020, 0.020, 6, fe * 4.0, Vector2.ONE, false); var ax_ := Vector3(0, 0.62, 0.78).normalized(); var o_ := Vector3(0, 0.05, 0.05)
	for q_ in [[0.0, 0.05, 0.10, 0.26], [0.05, 0.10, 0.26, 0.36], [0.10, 0.15, 0.36, 0.41]]: g.tube(M.paint, o_ + ax_ * q_[0], o_ + ax_ * q_[1], q_[2], q_[3], 16, gp_, Vector2.ONE, false)
	g.tube(M.paint, o_ + ax_ * 0.085, o_ + ax_ * 0.090, 0.345, 0.345, 16, gp_ * 1.05); g.tube(M.metal, o_ + ax_ * 0.06 - Vector3(0, 0.30, -0.24) * 0.9, o_ + ax_ * 0.52, 0.012, 0.012, 4, fe * 3.0, Vector2.ONE, false); g.tube(M.paint, o_ + ax_ * 0.50, o_ + ax_ * 0.60, 0.030, 0.038, 7, Color(0.25, 0.25, 0.26)); U.parab = g.mesh()
	# bac a ordures vert
	g = Geo.new(); var gv := Color(0.03, 0.16, 0.07); g.box(M.paint, Vector3(0, 0.55, 0), Vector3(0.56, 0.86, 0.62), gv); g.box(M.paint, Vector3(0, 1.02, 0.02), Vector3(0.60, 0.07, 0.70), gv * 0.8); g.box(M.paint, Vector3(0, 0.98, -0.36), Vector3(0.50, 0.05, 0.06), gv * 0.6); for x in [-0.24, 0.24]: g.tube(M.paint, Vector3(x - 0.03, 0.10, -0.26), Vector3(x + 0.03, 0.10, -0.26), 0.10, 0.10, 8, Color(0.02, 0.02, 0.02))
	U.bac = g.mesh()
	for n in range(2, 5): U["escf%d" % n] = _perron(n)
	for n in range(5, 15): for s in 2: U["escl%d_%d" % [n, s]] = _lateral(n, 1.0 if s == 0 else -1.0)
const PC := Color(0.66, 0.62, 0.55)
func _perron(n: int) -> ArrayMesh:      # marches de face
	var g := Geo.new(); var H := n * 0.17
	for i in n: var y := -i * 0.17; var z := 0.42 + i * 0.27; g.box(M.pierre, Vector3(0, (y - H - 0.5) * 0.5, z * 0.5), Vector3(1.55 + i * 0.12, y + H + 0.5, z), PC * (1.0 if i % 2 else 0.96), 1.0)
	return g.mesh()
func _lateral(n: int, s: float) -> ArrayMesh:      # palier puis marches le long du mur, rampe en fer
	var g := Geo.new(); var H := n * 0.17; var D := 0.98; var fe := Color(0.03, 0.032, 0.034)
	for i in n: var y := -i * 0.17; var x0 := (-0.68 if i == 0 else 0.68 + (i - 1) * 0.27); var x1 := 0.68 + i * 0.27; g.box(M.pierre, Vector3(s * (x0 + x1) * 0.5, (y - H - 0.5) * 0.5, D * 0.5), Vector3(x1 - x0, y + H + 0.5, D), PC * (1.0 if i % 2 else 0.96), 1.0); g.box(M.pierre, Vector3(s * ((x0 + x1) * 0.5 + 0.015), y - 0.02, D * 0.5 + 0.012), Vector3(x1 - x0 + 0.03, 0.04, D + 0.025), PC * 1.08, 1.0)
	var z := D - 0.06; var A := Vector3(-s * 0.64, 0.95, z); var B := Vector3(s * 0.62, 0.95, z); var C := Vector3(s * (0.68 + (n - 1) * 0.27), 0.95 - (n - 1) * 0.17, z)
	for q in [[A, B], [B, C], [Vector3(A.x, 0.95, 0.03), A]]: g.tube(M.metal, q[0], q[1], 0.024, 0.024, 6, fe); g.tube(M.metal, q[0] - Vector3(0, 0.82, 0), q[1] - Vector3(0, 0.82, 0), 0.012, 0.012, 4, fe, Vector2.ONE, false)
	for q in [[A, B, 7], [B, C, (n - 1) * 2], [Vector3(A.x, 0.95, 0.03), A, 5]]:
		for i in int(q[2]) + 1: var v: Vector3 = (q[0] as Vector3).lerp(q[1], i / float(q[2])); g.tube(M.metal, v - Vector3(0, 0.95, 0), v, 0.010, 0.010, 3, fe, Vector2.ONE, false)
	return g.mesh()

## tirage de l'etage courant : le meme calcul entier que dans le nuanceur
static func etage(sd: int, bay: int, k: int, nf: int) -> int:
	if k >= nf - 1: return 0
	var s := sd * 131 + bay * 71 + k * 37; s = s ^ (s >> 3); return 1 + (((s * 1103 + 12345) >> 7) % 3)

func ouvre(k: int, t, vite: bool) -> void:
	if lots.has(k): return
	var l := Lot.new(); l.o = t.o; l.bat = t.arr(0); lots[k] = l
	if l.bat.is_empty(): l.ok = true; return
	if vite: _calcule(l); l.ok = true; _pose(k, true)
	else: l.id = WorkerThreadPool.add_task(func(): _calcule(l); l.ok = true)
func ferme(k: int) -> void:
	if not lots.has(k): return
	var l: Lot = lots[k]; if l.id >= 0: WorkerThreadPool.wait_for_task_completion(l.id)
	if l.node: l.node.queue_free()
	lots.erase(k)
func tick() -> void:      # pose au plus une tuile puis quelques noeuds par image
	for k in lots:
		var l: Lot = lots[k]
		if l.id >= 0 and WorkerThreadPool.is_task_completed(l.id): WorkerThreadPool.wait_for_task_completion(l.id); l.id = -1; _pose(k, false); break
	var n := 0
	while not file.is_empty() and n < 6: var q: Array = file.pop_front(); n += 1; if is_instance_valid(q[0]): _noeud(q)
func _pose(k: int, vite: bool) -> void:
	var l: Lot = lots[k]; l.node = Node3D.new(); l.node.position = l.o; add_child(l.node)
	for q in l.d:
		if vite: _noeud([l.node, q, l.d[q], l.y0, l.y1])
		else: file.append([l.node, q, l.d[q], l.y0, l.y1])
	l.d = {}
func _noeud(q: Array) -> void:
	var kd: String = q[1].get_slice(":", 0); var ix := int(q[1].get_slice(":", 1)); var gc := CH if kd in FIN else CH * 2.0; var ch := Vector2(ix % 8, ix / 8) * gc - Vector2(40, 40)
	var mi: MultiMeshInstance3D = c.mm_node(q[0], U[kd], q[2], true, true, AABB(Vector3(ch.x - 5.0, q[3] - 3.0, ch.y - 5.0), Vector3(gc + 10.0, q[4] - q[3] + 6.0, gc + 10.0)), OMBRE.get(kd, true))
	if mi: mi.visibility_range_end = 108.0 if kd in FIN else 145.0 if kd in ["store", "ens", "clim", "parab"] else 118.0 if kd in ["linge", "jard", "croix"] or kd.begins_with("esc") else 96.0; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED

func _met(l: Lot, kd: String, p: Vector3, x: Vector3, y: Vector3, z: Vector3, co: Color, cu: Vector4) -> void:
	var gc := CH if kd in FIN else CH * 2.0; var ix := clampi(floori((p.x + 40.0) / gc), 0, 7) + 8 * clampi(floori((p.z + 40.0) / gc), 0, 7); var k := "%s:%d" % [kd, ix]
	if not l.d.has(k): l.d[k] = PackedFloat32Array()
	l.y0 = minf(l.y0, p.y); l.y1 = maxf(l.y1, p.y); l.d[k].append_array([x.x, y.x, z.x, p.x, x.y, y.y, z.y, p.y, x.z, y.z, z.z, p.z, co.r, co.g, co.b, co.a, cu.x, cu.y, cu.z, cu.w])
func _calcule(l: Lot) -> void:
	var a := l.bat; var up := Vector3.UP; var BL := Color.WHITE
	for i in a.size() / 20:
		var k := i * 20; var cols := int(a[k + 19] + 0.01); if a[k + 19] < 0.95 or a[k + 18] > 999.5: continue
		var o := Vector3(a[k + 3], a[k + 7], a[k + 11]); var r := Vector3(a[k], 0, a[k + 8]); var n := Vector3(a[k + 2], 0, a[k + 10]).normalized(); var W := r.length(); r /= W; var nf := int(a[k + 17] + 0.5); var cu := int(a[k + 16] + 0.5); var st := cu % 8; var gs := cu / 8; var sd := int(a[k + 18] + 0.5)
		var sc := a[k + 5] / (GR + nf * FL + CO); var bw := W / cols; var tn := Color(a[k + 12], a[k + 13], a[k + 14]); var rg := RandomNumberGenerator.new(); rg.seed = sd * 7919 + i * 31 + int(o.x * 10.0); var pl: float = a[k + 15]
		var fer: int = [0, 0, 1, 2, 3, 0, 4][rg.randi() % 7] if st != 1 else [3, 4, 0, 1][rg.randi() % 4]; var yu := up * sc; var pop := st == 1
		_met(l, "cord", o + yu * (GR - 0.10) - n * 0.02, r * W, yu * 0.09, n * 0.12, tn * PC, Vector4.ZERO); _met(l, "cord", o + yu * (GR - 0.01) - n * 0.02, r * W, yu * 0.13, n * 0.20, tn * PC * 1.06, Vector4.ZERO)
		for b in cols:
			var bo := o + r * bw * b
			var rc := RandomNumberGenerator.new(); rc.seed = sd * 131 + b * 17 + i * 7      # tirage a part : le reste de la facade ne change pas
			for f in nf:
				var yf := GR + f * FL
				if rc.randf() < (0.48 if pop else 0.32): _met(l, "clim", bo + r * bw * (0.955 if rc.randf() < 0.5 or b == cols - 1 else 1.0) - r * (0.45 if b == cols - 1 else 0.0) + yu * (yf + rc.randf_range(0.35, 1.9)), r, up, n, Color(1, 1, 1) * rc.randf_range(0.82, 1.05), Vector4.ZERO)
				if rc.randf() < (0.36 if pop else 0.18) and f < nf - 1:
					var sp := rc.randf_range(-0.22, 0.22); _met(l, "parab", bo + r * bw * rc.randf_range(0.15, 0.85) + yu * (yf + 0.35 * FL + 0.55) + n * (DB + 0.22), Vector3(cos(sp), 0, -sin(sp)), up, Vector3(sin(sp), 0, cos(sp)), Color(1, 1, 1) * rc.randf_range(0.72, 1.0), Vector4.ZERO)
				var q: Array = BR[st * 4 + etage(sd, b, f, nf)]; var yb: float = (GR + (f + 1.0 - q[1]) * FL); var hr: float = (q[1] - q[0]) * FL * 1.14; var hs: float = (1.0 - q[1]) * FL; var X: Array = q[2]
				for s in X.size() / 2:
					var x0: float = X[s * 2] * bw; var w: float = (X[s * 2 + 1] - X[s * 2]) * bw; var p := bo + r * x0 + yu * yb; _met(l, "bal", p, r, yu, n, Color(tn.r, tn.g, tn.b, bw * 0.5 - x0), Vector4(w, hr, hs, st + 8 * fer))
					if rg.randf() < (0.30 if w > 3.0 else 0.22):
						for z in rg.randi_range(1, 3 if w > 5.0 else 1): var x := rg.randf_range(0.5, w - 0.5); _met(l, "jard", p + r * x + yu * (hr - 0.16) + n * (DB + 0.09), r, up, n, Color(1, rg.randf_range(0.85, 1.05), 1), Vector4.ZERO)
					elif rg.randf() < (0.45 if pop else 0.05) and w > 1.6:
						var x := rg.randf_range(0.3, 0.9)
						while x < w - 0.6 and rg.randf() < 0.86: var lw := rg.randf_range(0.42, 1.0); _met(l, "linge", p + r * (x + lw * 0.5) + yu * (hr + 0.045) + n * (DB + 0.025), r, up, n, BL, Vector4(lw, rg.randf_range(0.5, 1.05), rg.randi() % 7, rg.randi() % 4)); x += lw + rg.randf_range(0.05, 0.35)
			_boutique(l, bo, r, n, yu, bw, W - bw * b, bw * b, gs, rg, pl, cols * bw)
func _boutique(l: Lot, bo: Vector3, r: Vector3, n: Vector3, yu: Vector3, bw: float, apres: float, avant: float, gs: int, rg: RandomNumberGenerator, pl: float, _w: float) -> void:
	var D: Dictionary = DEV[gs]; var up := Vector3.UP; var ens := -1; var sol := func(x: float, z: float) -> float: var p := l.o + bo + r * x + n * z; return K.height(p.x, p.z) + 0.16 - l.o.y
	for s in D.s:
		_met(l, "store", bo + r * bw * s[0] + yu * s[2] + n * 0.02, r, yu * (s[2] - s[3]), n, Color.WHITE, Vector4((s[1] - s[0]) * bw, s[4], rg.randi() % 6, 1.0 if rg.randf() < 0.55 else 0.0))
	if rg.randf() < D.pe and not D.e.is_empty():
		ens = rg.randi() % 32; var w: float = (D.e[1] - D.e[0]) * bw; var h: float = minf(D.e[3], w / 6.2); _met(l, "ens", bo + r * bw * D.e[0] + yu * (D.e[2] + (D.e[3] - h) * 0.5) - n * 0.02, r * w, yu * h, n * 0.17, Color.WHITE, Vector4(ens, rg.randf(), 0, 0))
		if ens == 2: _met(l, "croix", bo + r * bw * 0.97 + yu * 3.1 + n * 0.66, n, up, -r, Color.WHITE, Vector4.ZERO)
	var xp: float = D.p * bw; var gp: float = sol.call(xp, 0.6); var dh := bo.y - gp
	if dh > 0.27:      # perron
		var m := clampi(ceili(dh / 0.185), 2, 14)
		if m < 5: _met(l, "escf%d" % m, bo + r * xp, r, up * dh / (m * 0.17), n, Color.WHITE, Vector4.ZERO)
		else:
			var L := 0.7 + (m - 1) * 0.27; var s := 0 if apres - xp > L else 1; if s == 0 or avant + xp > L:
				var gx: float = sol.call(xp + (L if s == 0 else -L), 0.6); var d2 := bo.y - gx; m = clampi(ceili(d2 / 0.185), 5, 14); _met(l, "escl%d_%d" % [m, s], bo + r * xp, r, up * clampf(d2 / (m * 0.17), 0.7, 1.35), n, Color.WHITE, Vector4.ZERO)
	for j in D.t.size():
		var x: float = D.t[j] * bw; var y: float = sol.call(x, 0.8); var p := bo + r * x + n * 0.72; p.y = y; if bo.y - y > 0.75: continue
		if ens in [1, 4, 6, 8, 21, 22, 30] or (gs == 3 and rg.randf() < 0.4): _met(l, "cafe", p, r.rotated(up, rg.randf_range(-0.3, 0.3)), up, n, Color.WHITE, Vector4.ZERO)
		elif ens in [7, 17, 26]: _met(l, "caisse", p - n * 0.22, r, up, n, Color.WHITE, Vector4.ZERO)
		elif ens == 5 or rg.randf() < (0.34 if gs in [2, 3] else 0.14): _met(l, "pot", p - n * 0.38, r, up, n, Color.WHITE, Vector4.ZERO)
		elif rg.randf() < 0.07: _met(l, "bac", p - n * 0.30, r, up, n, Color.WHITE, Vector4.ZERO)
