class_name City
extends Node3D
## Alger : la ville est decoupee en tuiles de 160 m chargees autour du joueur. Donnees : carte/ville.bin (tools/carte).
const CURB := 0.16
const T := 160.0
const CATS := ["bat", "trot", "mark", "rue", "grand", "pin", "palm", "shrub", "lamp", "park", "sign", "mur", "rond", "banc", "ilot", "cap", "cont", "bal", "born"]
const TINT_C := [Color(1, 1, 1), Color(0.98, 0.95, 0.88), Color(0.93, 0.95, 0.98), Color(1.0, 0.93, 0.82), Color(0.9, 0.9, 0.88)]
var K: Carte
var M := {}
var U := {}                       # maillages unitaires des instances
var rng := RandomNumberGenerator.new()
var places: Array = []            # {name, pos, quarter}
var hillroad: Hill
var hill_lamps: Array = []
var hill_pools: Array = []
var pines: Array = []
var palms: Array = []
var shrubs: Array = []
var big_trees: Array = []
var circles: Array = []           # obstacles ronds ajoutes par le jeu
var walls: Array = []             # murs ajoutes : [a, b]
var st_lights: Array = []
var night_nodes: Array = []
var lamp_pts: Array = []

## --- tuiles ---
class Tuile:
	var i := 0; var j := 0; var o := Vector3.ZERO; var node: Node3D; var stage := 0; var raw: PackedByteArray; var cnt: PackedInt32Array; var ofs: PackedInt32Array
	var sol: MeshInstance3D; var detail: Node3D; var park := PackedFloat32Array(); var lamps: Array = []; var trees := {}; var mur := PackedFloat32Array(); var rond := PackedFloat32Array(); var polys: Array = []; var cells := {}; var ymin := 0.0; var ymax := 0.0
	func arr(c: int) -> PackedFloat32Array: return raw.slice(ofs[c], ofs[c] + cnt[c] * 4).to_float32_array() if cnt[c] > 0 else PackedFloat32Array()
var tiles := {}
var facades: Facades
var _f: FileAccess
var _idx: PackedInt32Array
var _mask: Image
var _mask_t: ImageTexture
var _dirty := false
var jobs: Array = []
var r_far := 1000.0              # rayon des immeubles detailles, regle par la qualite
var r_near := 250.0
var far_k := 1.0

static func tx(n: String) -> Texture2D: return load("res://assets/" + n + ".png")
func std(t := "", n := "", sc := 1.0, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true; m.roughness = rough; m.metallic_specular = 0.3
	if t != "": m.albedo_texture = tx(t)
	if n != "": m.normal_enabled = true; m.normal_texture = tx(n); m.normal_scale = 1.0
	m.uv1_scale = Vector3(sc, sc, sc)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m
func shm(sh: String, p: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/" + sh + ".gdshader")
	for k in p: m.set_shader_parameter(k, p[k])
	return m
func _materials() -> void:
	for f in ["colonial"]:      # villas de la montee
		M[f] = shm("facade", {tex = tx("fac_" + f), nrm = tx("fac_" + f + "_n"), msk = tx("fac_" + f + "_m"), noise = tx("noise"), white = {colonial = 0.5, modern = 0.92, arcade = 0.5}[f], cells = {colonial = Vector2(5, 3), modern = Vector2(4, 3), arcade = Vector2(5, 2)}[f]})
	if Gfx.PC:
		for f in ["colonial"]: M[f].shader = load("res://shaders/facade_pc.gdshader"); M[f].set_shader_parameter("hgt", tx("fac_" + f + "_h")); M[f].set_shader_parameter("size", {colonial = Vector2(15.5, 10.2), modern = Vector2(13.2, 9.15), arcade = Vector2(13.5, 10.4)}[f]); M[f].set_shader_parameter("plain", {colonial = Color(0.80, 0.77, 0.70), modern = Color(0.80, 0.68, 0.52), arcade = Color(0.78, 0.74, 0.66)}[f])
	M.road = shm("road", {tex = tx("asphalt"), nrm = tx("asphalt_n"), noise = tx("noise"), dark = 0.90, flat_mix = 0.5, mean_col = Color(0.40, 0.40, 0.405), depth = 0.42})
	M.walk = shm("road", {tex = tx("sidewalk"), nrm = tx("sidewalk_n"), noise = tx("noise"), dark = 0.58, flat_mix = 0.12, mean_col = Color(0.60, 0.56, 0.50), depth = 0.8})
	M.wall = shm("wall", {tex = tx("wall"), nrm = tx("wall_n"), noise = tx("noise")}); M.curb = shm("curb", {tex = tx("curb")})
	M.plaster = std("plaster", "plaster_n")
	M.ground = std("ground", "ground_n"); M.ground.albedo_color = Color(0.60, 0.66, 0.60)
	M.paint = std("", "", 1.0, 0.65)
	M.metal = std("", "", 1.0, 0.4); M.metal.metallic = 0.5
	M.bark = std("bark", "bark_n")
	M.leaf = shm("foliage", {tex = tx("palm_leaf"), cut = 0.38, sway = 0.55, sat = 0.85, gain = 0.92, vary = 0.7})
	M.rail = std("rail"); M.rail.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; M.rail.alpha_scissor_threshold = 0.42; M.rail.cull_mode = BaseMaterial3D.CULL_DISABLED
	M.mark = std("mark", "", 0.6, 0.75)
	M.leaves = shm("foliage", {tex = tx("leaves")}); M.pine = shm("foliage", {tex = tx("pine")}); M.bougain = shm("foliage", {tex = tx("bougain"), vary = 0.35})
	M.tuft = shm("foliage", {tex = tx("tuft"), vary = 0.0, cut = 0.35}); M.drape = shm("foliage", {tex = tx("drape"), vary = 0.0})
	M.decal = std("decals", "", 1.0, 0.92); M.decal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; M.decal.metallic_specular = 0.2; M.decal.render_priority = -1
	M.flag = shm("flag", {tex = tx("flag")})
	M.lamp = std("", "", 1.0, 0.4); M.lamp.emission_enabled = true; M.lamp.emission = Color(1.0, 0.78, 0.5); M.lamp.emission_energy_multiplier = 0.0
	M.pool = StandardMaterial3D.new(); M.pool.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; M.pool.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; M.pool.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	M.pool.albedo_texture = tx("glow"); M.pool.albedo_color = Color(1.0, 0.66, 0.32, 0.0); M.pool.disable_receive_shadows = true

func mm_node(p: Node, mesh: Mesh, buf: PackedFloat32Array, col: bool, cust: bool, box: AABB, shadow: bool, far := 0.0) -> MultiMeshInstance3D:
	var st := 12 + (4 if col else 0) + (4 if cust else 0); if buf.is_empty(): return null
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = col; mm.use_custom_data = cust; mm.mesh = mesh; mm.instance_count = buf.size() / st; mm.buffer = buf
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.custom_aabb = box
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC if mesh == U.get("bat") else GeometryInstance3D.GI_MODE_DISABLED      # seuls le sol et les immeubles renvoient la lumiere
	if not shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if far > 0.0: mi.visibility_range_end = far * far_k; mi.set_meta("r0", far)
	p.add_child(mi); return mi

var pas := Callable()      # ecran de chargement : (part faite 0..1, texte), une image est affichee entre deux etapes
func _pas(f: float, t := "") -> void:
	if pas.is_valid(): await pas.call(f, t)
func build(_sd := 5) -> void:
	rng.seed = 5
	if pas.is_valid() and not Gfx.WEB:      # lecture de la carte sur une autre tache : la barre continue de bouger
		var th := Thread.new(); th.start(func() -> Carte: return Carte.new()); var f := 0.0
		while th.is_alive(): f = minf(f + 0.008, 0.30); await _pas(f, "خريطة العاصمة")
		K = th.wait_to_finish()
	else: await _pas(0.02, "خريطة العاصمة"); K = Carte.new()
	Carte_I = K; Gfx.marque("carte"); await _pas(0.34, "الطرقات والأرصفة"); _materials(); await _pas(0.40); _materials2(); Gfx.marque("matieres"); await _pas(0.48, "الأشجار والأضواء"); _units(); Gfx.marque("mobilier"); await _pas(0.56, "طلعة مقام الشهيد")
	var vus := {}
	for q in K.J.places:
		if not Centre.dans(Vector2(q.x, q.z)): continue
		if vus.has(q.n): q.n = "%s %s" % [q.n, q.get("d", "")]      # meme enseigne dans un autre quartier : le nom du quartier la distingue
		vus[q.n] = true; places.append({name = q.n, pos = Vector3(q.x, K.height(q.x, q.z), q.z), main = q.m > 0.5, quarter = q.get("d", q.n), fr = q.f, c = Vector2(q.get("cx", q.x), q.get("cz", q.z))})
	_f = FileAccess.open(Carte.DIR + "ville.bin", FileAccess.READ); _f.seek(16); _idx = _f.get_buffer(Carte.TX * Carte.TZ * 12).to_int32_array()
	_mask = Image.create(Carte.TX, Carte.TZ, false, Image.FORMAT_RG8); _mask.fill(Color.BLACK); _mask_t = ImageTexture.create_from_image(_mask); M.loin.set_shader_parameter("charge", _mask_t); M.terre.set_shader_parameter("charge", _mask_t)
	for q in K.J.get("trous", []): trous[int(q[1]) * 100000 + int(q[0])] = true
	if Gfx.PC and Carte.VILLE == 0: facades = Facades.new(); add_child(facades); facades.setup(self)
	hillroad = Hill.new(); add_child(hillroad); hillroad.setup(self); hillroad.build(); Gfx.marque("colline"); await _pas(0.66, "البحر والجبال")
	if Carte.VILLE == 0: _pools(); _sea(); Gfx.marque("arbres"); await _pas(0.70); _far(); Gfx.marque("lointain"); await _pas(0.82, "البريد المركزي والجامع"); _monuments(); Gfx.marque("monuments"); await _pas(0.88, "المرسى ومحطة البنزين"); _port(); _signals(); Gfx.marque("port"); await _pas(0.92); _station(); _superette(); Gfx.marque("station"); await _pas(0.95); _people(); _extra_plants(); Gfx.marque("plantes")
	if Centre.en_cours(): Centre.adresses(self); centre = Centre.new(); add_child(centre); centre.setup(self)
	else: _pools(); _far(); _cirta(); _signals(); _galeries()
static var Carte_I: Carte

func _materials2() -> void:
	var L := func(n: String) -> Texture: return load((Carte.DIR if n == "sol.png" else "res://carte/") + n)
	M.imm = shm("imm_pc" if Gfx.PC else "imm", {tex = L.call("imm.png"), nrm = L.call("imm_n.png"), hgt = L.call("imm_h.png"), noise = tx("noise")})
	M.coque = shm("coque", {tex = tx("plaster"), noise = tx("noise")})
	M.trot_b = shm("trot_b", {tex = tx("curb"), dal = tx("sidewalk"), noise = tx("noise")}); M.trot_d = shm("trot_d", {tex = tx("sidewalk"), nrm = tx("sidewalk_n"), noise = tx("noise")})
	M.sol = shm("sol", {clair = 0.84 if Gfx.PC else 0.98, detail_ = 1.0 if Gfx.PC else 0.0, usure = tx("decals"), carte = L.call("sol.png"), tex = tx("asphalt"), nrm = tx("asphalt_n"), dal = tx("sidewalk"), dal_n = tx("sidewalk_n"), her = tx("ground"), her_n = tx("ground_n"), noise = tx("noise")})
	if Carte.VILLE == 1: M.sol.set_shader_parameter("zone", Vector4(Carte.X0, Carte.Z0, Carte.X1 - Carte.X0, Carte.Z1 - Carte.Z0)); M.sol.set_shader_parameter("roche", 1.0); M.sol.set_shader_parameter("roc", load("res://carte/cst/roche.png"))
	M.marque = shm("marque", {noise = tx("noise")}); M.marque.render_priority = -1
	M.loin = shm("loin", {tex = L.call("imm.png")}); M.terre = shm("terre", {carte = L.call("sol.png"), noise = tx("noise")})
	M.ens = shm("enseigne", {tex = L.call("enseignes.png")}); M.cont = shm("conteneur", {noise = tx("noise")}); M.halo = shm("halo", {tex = tx("glow")})
	var wt := std("plaster", "plaster_n", 0.35, 0.9); wt.uv1_triplanar = true; wt.uv1_world_triplanar = true; wt.albedo_color = Color(0.80, 0.77, 0.70); M.quai = wt
	var ct: StandardMaterial3D = wt.duplicate(); ct.albedo_color = Color(0.45, 0.445, 0.43); ct.uv1_scale = Vector3.ONE * 0.16; M.beton = ct
	var sd: StandardMaterial3D = std("ground", "ground_n", 0.3, 0.95); sd.uv1_triplanar = true; sd.uv1_world_triplanar = true; sd.albedo_color = Color(1.0, 0.86, 0.62); M.sable = sd
	M.pelouse = shm("sol", {usure = tx("decals"), carte = _flat_tex(Color(1, 1, 0)), tex = tx("asphalt"), nrm = tx("asphalt_n"), dal = tx("sidewalk"), dal_n = tx("sidewalk_n"), her = tx("ground"), her_n = tx("ground_n"), noise = tx("noise")})
	M.pave = M.pelouse.duplicate(); M.pave.set_shader_parameter("carte", _flat_tex(Color(1, 0, 1)))
	if not Gfx.PC: M.pelouse.set_shader_parameter("clair", 1.28); M.sol.set_shader_parameter("clair", 1.28)
	M.asph = M.pelouse.duplicate(); M.asph.set_shader_parameter("carte", _flat_tex(Color(1, 0, 0)))
func _flat_tex(c: Color) -> ImageTexture: var i := Image.create(4, 4, false, Image.FORMAT_RGB8); i.fill(c); return ImageTexture.create_from_image(i)

## petit assembleur pour les maillages unitaires (attributs libres)
class Piece:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var t := PackedFloat32Array(); var u := PackedVector2Array(); var w := PackedVector2Array(); var c := PackedFloat32Array(); var i := PackedInt32Array()
	func quad(p: Array, nn: Vector3, uv: Array, uv2: Array, o: Array = []) -> void:      # coins bas-gauche, bas-droite, haut-droite, haut-gauche vus de face
		var k := v.size(); var r: Vector3 = (p[1] - p[0]); r = r.normalized() if r.length() > 0.0001 else Vector3.RIGHT
		for q in 4:
			v.append(p[q]); n.append(nn); t.append_array([r.x, r.y, r.z, 1.0]); u.append(uv[q]); w.append(uv2[q]); var e: Vector3 = o[q] if not o.is_empty() else Vector3.ZERO; c.append_array([e.x, e.y, e.z])
		i.append_array([k, k + 2, k + 1, k, k + 3, k + 2])
	func add(m: ArrayMesh, mat: Material, cust := false) -> void:
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TANGENT] = t; a[Mesh.ARRAY_TEX_UV] = u; a[Mesh.ARRAY_TEX_UV2] = w; a[Mesh.ARRAY_INDEX] = i
		if cust: a[Mesh.ARRAY_CUSTOM0] = c
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) if cust else 0); m.surface_set_material(m.get_surface_count() - 1, mat)

func _units() -> void:
	var U0 := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]; var Z4 := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	# immeuble : facade (z = 0) puis enveloppe
	var m := ArrayMesh.new(); var f := Piece.new(); f.quad([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(0, 1, 0)], Vector3.BACK, U0, Z4); f.add(m, M.imm)
	var s := Piece.new(); var A := func(x, y, z): return Vector3(x, y, z)
	var k2 := func(k: float, a: float, b: float): return [Vector2(k, a), Vector2(k, a), Vector2(k, b), Vector2(k, b)]
	s.quad([A.call(0, 0, -1), A.call(0, 0, 0), A.call(0, 1, 0), A.call(0, 1, -1)], Vector3.LEFT, U0, k2.call(0, 1, 0), [Vector3(0.05, 0, 0), Vector3(0.05, 0, -0.02), Vector3(0.05, 0, -0.02), Vector3(0.05, 0, 0)])
	s.quad([A.call(1, 0, 0), A.call(1, 0, -1), A.call(1, 1, -1), A.call(1, 1, 0)], Vector3.RIGHT, U0, k2.call(0, 1, 0), [Vector3(-0.05, 0, -0.02), Vector3(-0.05, 0, 0), Vector3(-0.05, 0, 0), Vector3(-0.05, 0, -0.02)])
	s.quad([A.call(1, 0, -1), A.call(0, 0, -1), A.call(0, 1, -1), A.call(1, 1, -1)], Vector3.FORWARD, U0, k2.call(0, 1, 0))
	s.quad([A.call(0, 1, 0), A.call(1, 1, 0), A.call(1, 1, -1), A.call(0, 1, -1)], Vector3.UP, U0, k2.call(1, 0, 0), [Vector3(0, -0.06, 0), Vector3(0, -0.06, 0), Vector3(0, -0.06, 0), Vector3(0, -0.06, 0)])
	s.quad([A.call(0, 0, 0), A.call(1, 0, 0), A.call(1, 0, 0), A.call(0, 0, 0)], Vector3.BACK, U0, k2.call(3, 1, 0), [Vector3(0, 0, 0.03), Vector3(0, 0, 0.03), Vector3(0, 0.02, 0.03), Vector3(0, 0.02, 0.03)])
	var bx := func(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, kd: float, yb: float):      # boite accrochee au toit, en metres
		var P := func(x: int, y: int, z: int) -> Array: return [Vector3(x, yb, 0), Vector3([x0, x1][x], [y0, y1][y], [z0, z1][z])]
		for q in [[[0, 0, 1], [1, 0, 1], [1, 1, 1], [0, 1, 1], Vector3.BACK], [[1, 0, 0], [0, 0, 0], [0, 1, 0], [1, 1, 0], Vector3.FORWARD], [[0, 0, 0], [0, 0, 1], [0, 1, 1], [0, 1, 0], Vector3.LEFT], [[1, 0, 1], [1, 0, 0], [1, 1, 0], [1, 1, 1], Vector3.RIGHT], [[0, 1, 1], [1, 1, 1], [1, 1, 0], [0, 1, 0], Vector3.UP], [[0, 0, 0], [1, 0, 0], [1, 0, 1], [0, 0, 1], Vector3.DOWN]]:
			var c := []; var o := []; for e in 4: var r: Array = P.call(q[e][0], q[e][1], q[e][2]); c.append(r[0]); o.append(r[1])
			s.quad(c, q[4], U0, k2.call(kd, 0, 0), o)
	bx.call(-0.10, 0.10, -0.02, 0.22, -0.3, 0.30, 2.0, 1.0); bx.call(0.0, 0.0, 0.2, 0.95, -0.28, 0.0, 0.0, 1.0)
	s.add(m, M.coque, true); U.bat = m
	# trottoir : bordure (face + dessus) puis dalles et levre interieure
	m = ArrayMesh.new(); var b := Piece.new()
	b.quad([Vector3(1, -0.15, 0), Vector3(0, -0.15, 0), Vector3(0, 0.16, 0), Vector3(1, 0.16, 0)], Vector3.FORWARD, [Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.16), Vector2(0, 0.16)], Z4)
	b.quad([Vector3(1, 0.16, 0), Vector3(0, 0.16, 0), Vector3(0, 0.16, 0.25), Vector3(1, 0.16, 0.25)], Vector3.UP, [Vector2(0, 0.16), Vector2(1, 0.16), Vector2(1, 0.41), Vector2(0, 0.41)], Z4); b.add(m, M.trot_b)
	var d := Piece.new(); d.quad([Vector3(1, 0.16, 0.25), Vector3(0, 0.16, 0.25), Vector3(0, 0.16, 1), Vector3(1, 0.16, 1)], Vector3.UP, U0, [Vector2.ZERO, Vector2.ZERO, Vector2(1, 1), Vector2(1, 1)])
	d.quad([Vector3(0, -0.12, 1), Vector3(1, -0.12, 1), Vector3(1, 0.16, 1), Vector3(0, 0.16, 1)], Vector3.BACK, U0, [Vector2(2, 1), Vector2(2, 1), Vector2(1, 1), Vector2(1, 1)]); d.add(m, M.trot_d); U.trot = m
	m = ArrayMesh.new(); var q := Piece.new(); q.quad([Vector3(0, 0, 1), Vector3(1, 0, 1), Vector3(1, 0, 0), Vector3(0, 0, 0)], Vector3.UP, U0, Z4); q.add(m, M.marque); U.mark = m
	# enseigne, conteneur
	m = ArrayMesh.new(); var e := Piece.new(); _pbox(e, Vector3(0, 0, 0), Vector3(1, 1, 1), 0.0); e.add(m, M.ens); U.sign = m
	m = ArrayMesh.new(); e = Piece.new(); _pbox(e, Vector3(-0.5, 0, -0.5), Vector3(0.5, 1, 0.5), 0.0); e.add(m, M.cont); U.cont = m
	# balustrade de 3 m
	var g := Geo.new(); var st := Color(0.93, 0.90, 0.84); g.box(M.plaster, Vector3(1.5, 0.11, 0), Vector3(3.0, 0.22, 0.46), st, 0.3); g.box(M.plaster, Vector3(1.5, 0.98, 0), Vector3(3.0, 0.15, 0.42), st, 0.3, 0.0, true); g.box(M.plaster, Vector3(0, 0.56, 0), Vector3(0.44, 1.12, 0.52), st, 0.4)
	for i in 7: var x := 0.42 + i * 0.36; g.tube(M.plaster, Vector3(x, 0.22, 0), Vector3(x, 0.56, 0), 0.06, 0.10, 5, st, Vector2.ONE, false); g.tube(M.plaster, Vector3(x, 0.56, 0), Vector3(x, 0.91, 0), 0.10, 0.055, 5, st, Vector2.ONE, false)
	U.bal = g.mesh()
	g = Geo.new(); var wd := Color(0.24, 0.13, 0.06)      # banc
	for i in 4: g.box(M.paint, Vector3(0, 0.46, -0.18 + i * 0.12), Vector3(1.9, 0.045, 0.10), wd); 
	for i in 3: g.box(M.paint, Vector3(0, 0.62 + i * 0.13, 0.27 + i * 0.03), Vector3(1.9, 0.10, 0.04), wd)
	for x in [-0.75, 0.75]: g.box(M.metal, Vector3(x, 0.22, 0.02), Vector3(0.07, 0.44, 0.46), Color(0.04, 0.042, 0.045)); g.box(M.metal, Vector3(x, 0.66, 0.30), Vector3(0.05, 0.5, 0.05), Color(0.04, 0.042, 0.045))
	U.banc = g.mesh(); g = Geo.new(); var k := Color(0.035, 0.037, 0.04)
	g.tube(M.metal, Vector3(0, 0, 0), Vector3(0, 0.1, 0), 0.09, 0.085, 6, k); g.tube(M.metal, Vector3(0, 0.1, 0), Vector3(0, 0.82, 0), 0.055, 0.05, 6, k); g.tube(M.metal, Vector3(0, 0.82, 0), Vector3(0, 0.9, 0), 0.075, 0.07, 6, k); U.born = g.mesh()
	U.lamp = _lamp_mesh(); U.palm = _palm_mesh(); U.palm_c = _palm_card(); U.shrub = _shrub_mesh(); U.rue_c = _card_mesh(_ficus_card()); U.grand_c = _card_mesh(big_tree()[1]); U.pin_c = _card_mesh(_pine_card()); U.drap = _flag_mesh()
	g = Geo.new(); g.top(M.halo, -7.5, -5.5, 7.5, 9.5, 0.0); g.s[M.halo].u = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]); U.halo = g.mesh()
	# toits : cage d'escalier, citernes, antenne
	g = Geo.new(); g.box(M.plaster, Vector3(0, 1.15, 0), Vector3(2.9, 2.4, 2.6), Color(0.78, 0.74, 0.66), 0.3); g.box(M.plaster, Vector3(0, 2.4, 0), Vector3(3.2, 0.14, 2.9), Color(0.7, 0.67, 0.6), 0.3); g.box(M.paint, Vector3(0.5, 0.95, 1.31), Vector3(0.8, 1.9, 0.04), Color(0.12, 0.2, 0.26)); U.cage = g.mesh()
	g = Geo.new(); g.tube(M.paint, Vector3(0, 0.5, 0), Vector3(0, 1.75, 0), 0.6, 0.6, 9, Color(0.08, 0.17, 0.42)); g.tube(M.paint, Vector3(0, 1.75, 0), Vector3(0, 1.95, 0), 0.6, 0.18, 9, Color(0.08, 0.17, 0.42)); g.box(M.metal, Vector3(0, 0.25, 0), Vector3(1.0, 0.5, 1.0), Color(0.25, 0.24, 0.23))
	g.tube(M.paint, Vector3(1.5, 0.2, 0.2), Vector3(1.5, 1.3, 0.2), 0.52, 0.52, 9, Color(0.72, 0.72, 0.70)); U.cuve = g.mesh()
	g = Geo.new(); g.tube(M.metal, Vector3.ZERO, Vector3(0, 3.2, 0), 0.03, 0.02, 4, Color(0.3, 0.3, 0.3)); for i in 5: g.box(M.metal, Vector3(0, 2.4 + i * 0.16, 0), Vector3(1.1 - i * 0.12, 0.02, 0.02), Color(0.4, 0.4, 0.4))
	g.tube(M.paint, Vector3(0.7, 0.7, 0), Vector3(0.78, 0.86, 0.05), 0.42, 0.40, 10, Color(0.80, 0.80, 0.78)); g.tube(M.metal, Vector3(0.7, 0, 0), Vector3(0.7, 0.75, 0), 0.03, 0.03, 4, Color(0.3, 0.3, 0.3)); U.ant = g.mesh()

func _pbox(e: Piece, a: Vector3, b: Vector3, kd: float) -> void:
	var U0 := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]; var P := func(x: int, y: int, z: int) -> Vector3: return Vector3([a.x, b.x][x], [a.y, b.y][y], [a.z, b.z][z])
	var n := 0
	for q in [[[0, 0, 1], [1, 0, 1], [1, 1, 1], [0, 1, 1], Vector3.BACK], [[1, 0, 0], [0, 0, 0], [0, 1, 0], [1, 1, 0], Vector3.FORWARD], [[0, 0, 0], [0, 0, 1], [0, 1, 1], [0, 1, 0], Vector3.LEFT], [[1, 0, 1], [1, 0, 0], [1, 1, 0], [1, 1, 1], Vector3.RIGHT], [[0, 1, 1], [1, 1, 1], [1, 1, 0], [0, 1, 0], Vector3.UP], [[0, 0, 0], [1, 0, 0], [1, 0, 1], [0, 0, 1], Vector3.DOWN]]:
		var c := []; for i in 4: c.append(P.call(q[i][0], q[i][1], q[i][2]))
		e.quad(c, q[4], U0, [Vector2(kd + n, 0), Vector2(kd + n, 0), Vector2(kd + n, 0), Vector2(kd + n, 0)]); n += 1

## vegetation et mobilier : memes modeles que la premiere ville
func _card_mesh(src: ArrayMesh) -> ArrayMesh:      # version lointaine, effacee quand le vrai arbre prend le relais
	var m: ArrayMesh = src.duplicate()
	for i in m.get_surface_count():
		var o := m.surface_get_material(i)
		if o is ShaderMaterial: m.surface_set_material(i, o.duplicate())
		else: m.surface_set_material(i, shm("tronc", {tint = Color(0.95, 0.94, 0.9) if o == M.plaster else Color(0.62, 0.56, 0.50)}))
	return m
func _hide(m: ArrayMesh, d: float) -> void: for i in m.get_surface_count(): (m.surface_get_material(i) as ShaderMaterial).set_shader_parameter("hide", d)
func _ficus_card() -> ArrayMesh:
	var g := Geo.new(); var lod := Geo.new(); var c := Vector3(0, 4.3, 0)
	g.tube(M.plaster, Vector3(0, -0.1, 0), Vector3(0.02, 1.25, 0), 0.19, 0.145, 8, Color(0.95, 0.94, 0.9), Vector2(1, 1), false); g.tube(M.bark, Vector3(0.02, 1.25, 0), Vector3(0.05, 2.3, 0.03), 0.145, 0.13, 8, Color(0.62, 0.56, 0.5), Vector2(1, 0.5), false)
	for i in 4:
		var a := i * 1.7; g.tube(M.bark, Vector3(0.05, 2.25, 0.03), Vector3(cos(a) * 1.1, 3.9 + 0.3 * (i % 2), sin(a) * 1.1), 0.085, 0.04, 5, Color(0.55, 0.5, 0.45), Vector2(1, 0.5), false)
	var q := RandomNumberGenerator.new(); q.seed = 4
	for i in 0:
		var a := i * 2.39996; var h := 1.0 - 2.0 * (i + 0.5) / 26.0; var rr := sqrt(1.0 - h * h); var d := Vector3(cos(a) * rr, h, sin(a) * rr)
		var pos := c + d * Vector3(1.45, 0.72, 1.45); var x := d.cross(Vector3(q.randf_range(-1, 1), 1, q.randf_range(-1, 1))).normalized(); var y := x.cross(d).normalized().lerp(d, 0.35).normalized(); var sz := q.randf_range(0.75, 1.0)
		_card(g, pos, x * sz, y * sz, Color(0.92, 1.0, 0.78) * q.randf_range(0.8, 1.15), c - Vector3.UP * 0.6)
	lod.tube(M.plaster, Vector3(0, -0.1, 0), Vector3(0, 1.25, 0), 0.19, 0.145, 5, Color(0.95, 0.94, 0.9), Vector2(1, 1), false); lod.tube(M.bark, Vector3(0, 1.25, 0), Vector3(0, 3.6, 0), 0.145, 0.1, 5, Color(0.6, 0.55, 0.5), Vector2(1, 1), false)
	for i in 4: var a := i * PI / 4; _card(lod, c + Vector3(0, 0.1, 0), Vector3(cos(a), 0, sin(a)) * 2.15, Vector3.UP * 1.5, Color(0.85, 0.95, 0.72), c - Vector3.UP)
	_card(lod, c + Vector3(0, 0.5, 0), Vector3(2, 0, 0), Vector3(0, 0, -2), Color(0.95, 1.05, 0.8), c - Vector3.UP * 2)
	return lod.mesh()
func _pine_card() -> ArrayMesh:
	var fg := Geo.new()
	for i in 5:
		var yw := i * 1.257; var d := Vector3(cos(yw), 0, sin(yw)); var o := Vector3(0, 5.0 + (i % 2) * 1.2, 0) + d.cross(Vector3.UP) * 1.2
		_card(fg, o, d * 4.4, Vector3.UP * 3.0, Color(0.7, 0.78, 0.68), Vector3.INF, M.pine)
	_card(fg, Vector3(0, 6.6, 0), Vector3(4.2, 0, 0), Vector3(0, 0, 4.2), Color(0.8, 0.88, 0.74), Vector3.INF, M.pine)
	fg.tube(M.bark, Vector3.ZERO, Vector3(0, 4.6, 0), 0.32, 0.2, 5, Color(0.5, 0.4, 0.34), Vector2(1, 1.5), false)
	return fg.mesh()
func _palm_mesh() -> ArrayMesh:
	var g := Geo.new(); var pr := Vector3.ZERO
	for i in 9:
		var t := (i + 1) / 9.0; var p := Vector3(sin(t * 1.5) * 0.35, t * 7.2, 0)
		g.tube(M.bark, pr, p, lerpf(0.34, 0.24, (i) / 9.0) + (0.1 if i == 0 else 0.0), lerpf(0.34, 0.24, t), 9, Color(0.85, 0.82, 0.78), Vector2(1, 0.8), false); pr = p
	g.tube(M.bark, pr, pr + Vector3(0, 0.7, 0), 0.24, 0.4, 9, Color(0.7, 0.66, 0.5), Vector2(1, 0.8))
	pr.y += 0.5
	for i in 24:
		var an := i * 2.39996; var ring := i / 24.0
		var up := lerpf(1.25, -0.45, ring); var ln := lerpf(2.6, 3.5, sin(ring * PI)); var d := Vector3(cos(an), 0, sin(an)); var sd := Vector3(-d.z, 0, d.x)
		var a := pr; var ang := up; var seg := 5; var cc := Color(0.8, 0.9, 0.62).lerp(Color(0.95, 0.86, 0.55), ring * ring)
		for k in seg:
			var b := a + (d * cos(ang) + Vector3.UP * sin(ang)) * ln / seg
			var wd := sd * 0.52
			g.quad(M.leaf, a - wd, a + wd, b + wd, b - wd)      # UV reecrites ci-dessous
			var s = g.s[M.leaf]; var q: int = s.u.size() - 4; var u0 := k / float(seg); var u1 := (k + 1) / float(seg)
			s.u[q] = Vector2(u0, 1); s.u[q + 1] = Vector2(u0, 0); s.u[q + 2] = Vector2(u1, 0); s.u[q + 3] = Vector2(u1, 1)
			for e in 4: s.n[q + e] = (Vector3.UP * 0.8 + d * 0.5).normalized(); s.c[q + e] = cc
			a = b; ang -= lerpf(0.28, 0.42, ring)
	return g.mesh()
func _palm_card() -> ArrayMesh:
	var g := Geo.new(); g.tube(M.bark, Vector3.ZERO, Vector3(0.33, 7.6, 0), 0.34, 0.24, 5, Color(0.85, 0.82, 0.78), Vector2(1, 6), false); var pr := Vector3(0.33, 7.7, 0)
	for i in 13:
		var an := i * 2.39996; var ring := i / 13.0; var d := Vector3(cos(an), 0, sin(an)); var sd := Vector3(-d.z, 0, d.x) * 0.55; var a := pr; var ang := lerpf(1.1, -0.5, ring)
		for k in 2:
			var b := a + (d * cos(ang) + Vector3.UP * sin(ang)) * 1.55; g.quad(M.leaf, a - sd, a + sd, b + sd, b - sd); var s = g.s[M.leaf]; var q: int = s.u.size() - 4; var u0 := k / 2.0; var u1 := (k + 1) / 2.0
			s.u[q] = Vector2(u0, 1); s.u[q + 1] = Vector2(u0, 0); s.u[q + 2] = Vector2(u1, 0); s.u[q + 3] = Vector2(u1, 1)
			for e in 4: s.n[q + e] = (Vector3.UP * 0.8 + d * 0.5).normalized(); s.c[q + e] = Color(0.85, 0.9, 0.62)
			a = b; ang -= 0.85
	return _card_mesh(g.mesh())
func _shrub_mesh() -> ArrayMesh:
	var sg := Geo.new()
	for i in 5: var a := i * PI / 5; _card(sg, Vector3(0, 0.5, 0), Vector3(cos(a), 0, sin(a)) * 0.9, Vector3.UP * 0.62, Color(0.9, 1.0, 0.75) if i % 2 else Color(1.06, 1.0, 1.06), Vector3(0, -0.5, 0), M.leaves if i % 2 else M.bougain)
	return sg.mesh()
func _lamp_mesh() -> ArrayMesh:
	var lg := Geo.new(); var iron := Color(0.03, 0.034, 0.036); var gold := Color(0.42, 0.27, 0.07)
	lg.tube(M.metal, Vector3.ZERO, Vector3(0, 0.22, 0), 0.2, 0.17, 7, iron); lg.tube(M.metal, Vector3(0, 0.22, 0), Vector3(0, 0.95, 0), 0.115, 0.095, 7, iron); lg.tube(M.metal, Vector3(0, 0.95, 0), Vector3(0, 1.03, 0), 0.13, 0.13, 7, gold); lg.tube(M.metal, Vector3(0, 1.03, 0), Vector3(0, 5.6, 0), 0.07, 0.045, 6, iron)
	for y in [2.4, 4.9]: lg.tube(M.metal, Vector3(0, y, 0), Vector3(0, y + 0.09, 0), 0.08, 0.08, 6, gold)
	var pv := Vector3(0, 5.55, 0)
	for i in 6:
		var an := PI * (1.0 - (i + 1) / 6.0); var p := Vector3(0, 5.55 + sin(an) * 0.72, 0.72 + cos(an) * 0.72); lg.tube(M.metal, pv, p, 0.034, 0.03, 4, iron, Vector2.ONE, false); pv = p
	for i in 6:
		var an := PI * 1.75 * i / 6.0; var a2 := PI * 1.75 * (i + 1) / 6.0; var f := func(q: float) -> Vector3: return Vector3(0, 5.78 + sin(q) * (0.3 - q * 0.035), 0.55 - cos(q) * (0.3 - q * 0.035))
		lg.tube(M.metal, f.call(an), f.call(a2), 0.016, 0.016, 3, iron, Vector2.ONE, false)
	lg.tube(M.metal, Vector3(0, 5.55, 1.44), Vector3(0, 5.42, 1.44), 0.03, 0.09, 6, iron, Vector2.ONE, false); lg.tube(M.metal, Vector3(0, 5.42, 1.44), Vector3(0, 5.3, 1.44), 0.09, 0.24, 8, iron, Vector2.ONE, false)
	lg.tube(M.lamp, Vector3(0, 5.3, 1.44), Vector3(0, 5.02, 1.44), 0.17, 0.11, 8, Color(0.9, 0.87, 0.78))
	return lg.mesh()
func _flag_mesh() -> ArrayMesh:
	var iron := Color(0.03, 0.034, 0.036)
	var dg := Geo.new(); dg.tube(M.metal, Vector3(0, 4.35, 0), Vector3(-0.75, 4.75, 0), 0.015, 0.012, 4, iron); _flag(dg, Vector3(-0.72, 4.72, 0), Vector3(-0.35, -0.94, 0).normalized(), 1.35, 0.0001)
	var ds = dg.s[M.flag]; ds.v.clear(); ds.n.clear(); ds.t.clear(); ds.u.clear(); ds.w.clear(); ds.c.clear(); ds.i.clear()
	for sgn in 1:      # drapeau pendant le long du mat
		for i in 5:
			var y := func(t: float, w: float) -> Vector3: return Vector3(-0.08 - w * (0.78 - 0.25 * t), 4.75 - t * 1.25 + w * 0.02 - (1.0 - w) * 0.42, sin(t * 4.0 + w * 2.0) * 0.07)
			dg.quad(M.flag, y.call((i + 1) / 5.0, 0.0), y.call((i + 1) / 5.0, 1.0), y.call(i / 5.0, 1.0), y.call(i / 5.0, 0.0), Rect2(0, 0, 1, 1))
			var k2: int = ds.u.size() - 4; ds.u[k2] = Vector2((i + 1) / 5.0, 1); ds.u[k2 + 1] = Vector2((i + 1) / 5.0, 0); ds.u[k2 + 2] = Vector2(i / 5.0, 0); ds.u[k2 + 3] = Vector2(i / 5.0, 1)
	return dg.mesh()

func _card(g: Geo, c: Vector3, u: Vector3, v: Vector3, col: Color, center := Vector3.INF, mat = null) -> void:
	if mat == null: mat = M.leaves
	g.quad(mat, c - u - v, c + u - v, c + u + v, c - u + v, Rect2(0, 0, 1, 1), col * 0.80, col * 1.12, Vector2(1, 0))
	var s = g.s[mat]; var k: int = s.n.size() - 4; var o := center if center != Vector3.INF else c - Vector3.UP * 2.0
	for i in 4: s.n[k + i] = (s.v[k + i] - o).normalized()

## decalque de chaussee : case de decals.png posee a plat (p = centre, rt = droite, fw = avant)
## decalque de chaussee : case de decals.png posee a plat (p = centre, rt = droite, fw = avant)
func decal(g: Geo, p: Vector3, rt: Vector3, fw: Vector3, w: float, l: float, cell: int, col := Color.WHITE) -> void:
	var u := rt * w * 0.5; var v := fw * l * 0.5; var e := 0.006
	g.quad(M.decal, p - u - v, p + u - v, p + u + v, p - u + v, Rect2((cell % 4) * 0.25 + e, floorf(cell / 4.0) * 0.25 + e, 0.25 - 2 * e, 0.25 - 2 * e), col)
## grand ficus : tronc noueux, charpentieres, houppier en trois masses
func big_tree() -> Array:
	var q := RandomNumberGenerator.new(); q.seed = 11; var g := Geo.new(); var bk := Color(0.60, 0.55, 0.49); var tips := []
	var a0 := Vector3(0, -0.4, 0); var a1 := Vector3(0.12, 1.3, 0.05); var a2 := Vector3(0.05, 2.5, 0.12)
	g.tube(M.bark, a0, Vector3(0.02, 0.35, 0), 0.62, 0.40, 10, bk, Vector2(2, 0.5), false); g.tube(M.bark, Vector3(0.02, 0.35, 0), a1, 0.40, 0.34, 10, bk, Vector2(2, 0.7), false); g.tube(M.bark, a1, a2, 0.34, 0.30, 10, bk, Vector2(2, 0.8), false)
	for i in 6:
		var an := i * 1.047 + q.randf_range(-0.25, 0.25); var d := Vector3(cos(an), 0, sin(an)); var m := a2 + d * q.randf_range(0.9, 1.3) + Vector3.UP * q.randf_range(0.9, 1.5); var t := m + d * q.randf_range(0.9, 1.6) + Vector3.UP * q.randf_range(0.7, 1.5)
		g.tube(M.bark, a2 - Vector3.UP * 0.25, m, 0.19, 0.12, 7, bk * 0.95, Vector2(1, 1), false); g.tube(M.bark, m, t, 0.12, 0.05, 6, bk * 0.9, Vector2(1, 1), false); tips.append(t)
	var lod := Geo.new(); lod.tube(M.bark, a0, a2, 0.42, 0.30, 6, bk, Vector2(2, 2), false)
	var lobes := [[Vector3(0, 5.7, 0), Vector3(2.7, 1.5, 2.7), 30]]
	for t in tips: lobes.append([t + Vector3.UP * 0.3, Vector3(1.55, 1.0, 1.55), 11])
	for lb in lobes:
		for i in lb[2]:
			var h: float = 1.0 - 1.75 * (i + 0.5) / lb[2]; var an = i * 2.39996 + q.randf() * 0.5; var rr := sqrt(maxf(0.0, 1.0 - h * h)); var d := Vector3(cos(an) * rr, h, sin(an) * rr); var pos: Vector3 = lb[0] + d * lb[1]
			var x := d.cross(Vector3(q.randf_range(-1, 1), 1, q.randf_range(-1, 1))).normalized(); var y := x.cross(d).normalized().lerp(d, 0.45).normalized(); var sz := q.randf_range(0.95, 1.4)
			var lum := lerpf(0.62, 1.22, clampf((pos.y - 3.2) / 4.0, 0.0, 1.0)) * q.randf_range(0.88, 1.1); _card(g, pos, x * sz, y * sz, Color(1.0, 1.0, 0.94) * lum, Vector3(0, 3.6, 0))
	for i in 5: var a := i * PI / 5; _card(lod, Vector3(0, 5.1, 0), Vector3(cos(a), 0, sin(a)) * 4.0, Vector3.UP * 2.3, Color(0.92, 0.95, 0.86), Vector3(0, 3.6, 0))
	_card(lod, Vector3(0, 5.6, 0), Vector3(3.6, 0, 0), Vector3(0, 0, -3.6), Color(1.0, 1.02, 0.92), Vector3(0, 3.2, 0))
	return [g.mesh(), lod.mesh()]

## vrais arbres (branches et feuilles modelisees)
var _tm := {}
func _tree_mesh(n: String, lod: int, lime: float) -> ArrayMesh:
	var m: ArrayMesh = (load("res://models/trees/%s_%d.res" % [n, lod]) as ArrayMesh).duplicate(); var k := n.substr(0, 3)
	if not _tm.has(k):
		var pin := k == "pin"; var b := shm("bark", {tex = load("res://models/trees/%s.png" % ("ecorcep" if pin else "ecorce")), nrm = load("res://models/trees/%s_n.png" % ("ecorcep" if pin else "ecorce")), lime = lime, tige = 1.0 if Gfx.PC else 0.0, tint = Color(0.78, 0.70, 0.62) if pin else Color(0.62, 0.58, 0.54)})
		var l := shm("foliage", {tex = load("res://models/trees/feuille_%s.png" % ("pin" if pin else "rue" if k == "rue" else "grand")), cut = 0.34, tige = 1.0 if Gfx.PC else 0.0, sat = 0.66 if not pin else 0.58, gain = 0.70 if not pin else 0.66, vary = 0.75}); _tm[k] = [b, l]
	for i in 2: m.surface_set_material(i, _tm[k][i])
	return m
func _flag(g: Geo, o: Vector3, d: Vector3, w: float, h: float) -> void:
	var n := 14; var sd := d.cross(Vector3.UP); var f := func(t: float) -> Vector3: return o + d * w * t + sd * sin(t * 5.0) * 0.12 * w * t + Vector3.DOWN * t * t * h * 0.22
	for i in n:
		var a: Vector3 = f.call(i / float(n)); var b: Vector3 = f.call((i + 1) / float(n)); g.quad(M.flag, a - Vector3.UP * h, b - Vector3.UP * h, b, a, Rect2(i / float(n), 0, 1.0 / n, 1))

## --- chargement des tuiles ---
func _tile_open(i: int, j: int) -> Tuile:
	var k := (j * Carte.TX + i) * 3; if _idx[k] == 0: return null
	_f.seek(_idx[k]); var t := Tuile.new(); t.i = i; t.j = j; t.o = Vector3(Carte.X0 + i * T, 0, Carte.Z0 + j * T); t.raw = _f.get_buffer(_idx[k + 1]).decompress(_idx[k + 2], FileAccess.COMPRESSION_ZSTD); t.cnt = t.raw.slice(0, CATS.size() * 4).to_int32_array(); var o := CATS.size() * 4
	for c in CATS.size(): t.ofs.append(o); o += t.cnt[c] * 4
	t.node = Node3D.new(); t.node.position = t.o; add_child(t.node); return t

var trous := {}      # mailles du relief retirees
func _terrain(t: Tuile, st := 1, par: Node3D = null) -> MeshInstance3D:      # st : un point sur st (sol lointain allege)
	var G := Carte.G * st; var nc := int(T / G); var n := nc + 1; var V := PackedVector3Array(); var N := PackedVector3Array(); var I := PackedInt32Array(); var tan := PackedFloat32Array(); var g := K.hv; var i0 := t.i * nc * st; var j0 := t.j * nc * st; var lo := 1e9; var hi := -1e9; var hmax := -1e9
	for j in n:
		for i in n:
			var a := i0 + i * st; var b := j0 + j * st; var k := b * Carte.NX + a; var h := g[k]; V.append(Vector3(i * G, h, j * G)); lo = minf(lo, h); hi = maxf(hi, h); hmax = maxf(hmax, K.hp[k])
			var hx := g[k + (1 if a < Carte.NX - 1 else 0)] - g[k - (1 if a > 0 else 0)]; var hz := g[k + (Carte.NX if b < Carte.NZ - 1 else 0)] - g[k - (Carte.NX if b > 0 else 0)]
			N.append(Vector3(-hx, 2.0 * Carte.G, -hz).normalized()); var q := Vector3(2.0 * Carte.G, hx, 0).normalized(); tan.append_array([q.x, q.y, q.z, 1.0])
	if st == 1 or par == null: t.ymin = lo; t.ymax = hmax
	if hi < -10.0: return null
	for j in n - 1:
		for i in n - 1:
			if not trous.is_empty():      # entrees des galeries
				var ouvert := false
				for u in st: for v in st: if trous.has((j0 + j * st + v) * 100000 + i0 + i * st + u): ouvert = true
				if ouvert: continue
			var k := j * n + i; if V[k].y < -10.0 and V[k + 1].y < -10.0 and V[k + n].y < -10.0 and V[k + n + 1].y < -10.0: continue
			I.append_array([k, k + 1, k + n + 1, k, k + n + 1, k + n])
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = V; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_TANGENT] = tan; a[Mesh.ARRAY_INDEX] = I
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); m.surface_set_material(0, M.sol); var mi := MeshInstance3D.new(); mi.mesh = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.layers = 5; (par if par else t.node).add_child(mi); return mi

func _box(t: Tuile) -> AABB: return AABB(Vector3(-20, minf(t.ymin, t.ymax) - 6.0 if t.ymin > -10.0 else -6.0, -20), Vector3(T + 40, 0, T + 40)).expand(Vector3(0, t.ymax + 42.0, 0))
func _caps(t: Tuile) -> void:
	var a := t.arr(15); if a.is_empty(): return
	var by := {}; var n := a.size() / 4
	for i in range(0, n, 3):
		var m := int(a[i * 4 + 3]); if not by.has(m): by[m] = [PackedVector3Array(), PackedVector3Array(), PackedFloat32Array()]
		var p := Vector3(a[i * 4], a[i * 4 + 1], a[i * 4 + 2]); var q := Vector3(a[i * 4 + 4], a[i * 4 + 5], a[i * 4 + 6]); var r := Vector3(a[i * 4 + 8], a[i * 4 + 9], a[i * 4 + 10]); var nn := (r - p).cross(q - p).normalized(); var s: Array = by[m]
		s[0].append_array([p, q, r]); s[1].append_array([nn, nn, nn]); for e in 3: s[2].append_array([1.0, 0.0, 0.0, 1.0])
	var ms := ArrayMesh.new()
	for m in by:
		var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = by[m][0]; ar[Mesh.ARRAY_NORMAL] = by[m][1]; ar[Mesh.ARRAY_TANGENT] = by[m][2]
		ms.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar); ms.surface_set_material(ms.get_surface_count() - 1, [M.asph, M.asph, M.pave, M.pelouse, M.beton, M.beton, M.sable, M.quai][m])
	var mi := MeshInstance3D.new(); mi.mesh = ms; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.layers = 5; t.node.add_child(mi)      # couche 3 : la chaussee mouillee recoit aussi les reflets de la rue

## etape 1 : sol, immeubles, silhouettes des arbres
func _stage1(t: Tuile) -> void:
	t.sol = _terrain(t, 2 if Carte.G < 8.0 else 1); _caps(t); var b := _box(t); t.stage = 1; _mask.set_pixel(t.i, t.j, Color(0, 1, 0)); _dirty = true
	mm_node(t.node, U.bat, t.arr(0), true, true, b, true)
	for q in [["rue", 3, U.rue_c, 520.0], ["grand", 4, U.grand_c, 700.0], ["pin", 5, U.pin_c, 900.0], ["palm", 6, U.palm_c, 700.0]]: mm_node(t.node, q[2], _hors_route(t.arr(q[1]), 12, 3, 11, t.o), false, false, b, false, q[3])
	mm_node(t.node, U.cont, Centre.degage(t.arr(16), 16, 3, 11, t.o), false, true, b, true)
	_mask.set_pixel(t.i, t.j, Color(1, 1, 0)); _dirty = true

## etape 2 : tout ce qui se voit de pres, et les obstacles
## potelets et arbres que la carte avait plantes au milieu d'une chaussee (releve sur les 1 269 tuiles) : on ne les pose pas
const ROUTE_LIBRE := [Vector2(-2945.04, -1993.61), Vector2(-2927.21, -1955.35), Vector2(-2928.61, -1955.89), Vector2(-2930.02, -1956.42), Vector2(-2931.42, -1956.96), Vector2(-2932.82, -1957.49), Vector2(-2934.22, -1958.02), Vector2(-2935.62, -1958.56), Vector2(2563.03, 2010.64), Vector2(2572.74, 2008.52)]
func _hors_route(a: PackedFloat32Array, n: int, ix: int, iz: int, o := Vector3.ZERO) -> PackedFloat32Array:
	if Carte.VILLE != 0 or a.is_empty(): return a
	var z := Rect2(a[ix] + o.x, a[iz] + o.z, 0, 0).grow(260.0); var L := ROUTE_LIBRE.filter(func(q): return z.has_point(q)); var ga: bool = Repaire.possible() and z.has_point(Repaire.LIEU); if L.is_empty() and not ga: return a
	var r := PackedFloat32Array()
	for i in a.size() / n: var p := Vector2(a[i * n + ix] + o.x, a[i * n + iz] + o.z); if not L.any(func(q): return p.distance_squared_to(q) < 0.06) and not (ga and Repaire.occupe(K, p)): r.append_array(a.slice(i * n, i * n + n))
	return r
func _stage2(t: Tuile) -> void:
	var d := Node3D.new(); t.detail = d; var b := _box(t); t.stage = 2
	if Carte.G < 8.0 and t.sol: _terrain(t, 1, d); t.sol.visible = false      # de pres : sol fin
	mm_node(d, U.trot, t.arr(1), false, true, b, false); mm_node(d, U.mark, t.arr(2), false, true, b, false)
	mm_node(d, U.shrub, _hors_route(t.arr(7), 12, 3, 11, t.o), false, false, b, false); mm_node(d, U.lamp, t.arr(8), false, false, b, true); if facades == null: mm_node(d, U.sign, t.arr(10), false, true, b, false)
	mm_node(d, U.banc, t.arr(13).slice(0, 0) if t.cnt[13] == 0 else _hors_route(_strip4(t.arr(13)), 12, 3, 11, t.o), false, false, b, true)
	mm_node(d, U.bal, t.arr(17), false, false, b, true); mm_node(d, U.born, _hors_route(t.arr(18), 12, 3, 11, t.o), false, false, b, false)
	var h := mm_node(d, U.halo, t.arr(8), false, false, b, false); if h: h.visible = _night > 0.05; h.add_to_group("halo")
	_roofs(t, d, b); t.node.add_child(d)
	t.park = _free_parks(t.arr(9), t); t.mur = Centre.degage(t.arr(11), 6, 0, 1); t.rond = _hors_route(Centre.degage(t.arr(12), 3, 0, 1), 3, 0, 1); var L := t.arr(8)
	for i in L.size() / 12: var k := i * 12; t.lamps.append(Vector3(L[k + 3] + L[k + 2] * 1.44, L[k + 7] + 5.0 * L[k + 5], L[k + 11] + L[k + 10] * 1.44) + t.o)
	for q in [["rue", 3], ["grand", 4], ["pin", 5], ["palm", 6]]: t.trees[q[0]] = _hors_route(t.arr(q[1]), 12, 3, 11, t.o)
	var I := t.arr(14); var p := 0
	while p < I.size(): var n := int(I[p]); t.polys.append([int(I[p + 1]), I.slice(p + 2, p + 2 + n * 2).to_byte_array().to_vector2_array()]); p += 2 + n * 2
func _strip4(a: PackedFloat32Array) -> PackedFloat32Array:
	var o := PackedFloat32Array(); for i in a.size() / 16: o.append_array(a.slice(i * 16, i * 16 + 12))
	return o

## pas de voiture garee devant une adresse de livraison
func _free_parks(a: PackedFloat32Array, t: Tuile) -> PackedFloat32Array:
	var L := places.filter(func(q): return Rect2(t.o.x, t.o.z, T, T).grow(9.0).has_point(Vector2(q.pos.x, q.pos.z))); if L.is_empty(): return a
	var o := PackedFloat32Array()
	for i in a.size() / 8: if not L.any(func(q): return Vector2(q.pos.x - a[i * 8], q.pos.z - a[i * 8 + 2]).length() < 8.0): o.append_array(a.slice(i * 8, i * 8 + 8))
	return o

func _roofs(t: Tuile, d: Node3D, b: AABB) -> void:
	var a := t.arr(0); var A := PackedFloat32Array(); var B := PackedFloat32Array(); var C := PackedFloat32Array(); b = b.grow(2.0)
	for i in a.size() / 20:
		var k := i * 20; if a[k + 19] < 0.95: continue
		var r := Vector3(a[k], a[k + 4], a[k + 8]); var n := Vector3(a[k + 2], a[k + 6], a[k + 10]); var L := r.length(); var D := n.length(); var o := Vector3(a[k + 3], a[k + 7] + a[k + 5], a[k + 11]); var h := absi(hash(Vector2i(int(a[k + 18]), i))); r /= L; n /= D
		if h % 10 < 6: _tf(A, o + r * L * (0.3 + (h % 7) * 0.06) - n * D * 0.62, r, n)
		if (h >> 4) % 10 < 7: _tf(B, o + r * L * (0.12 + ((h >> 8) % 7) * 0.05) - n * D * 0.4, r, n)
		if (h >> 12) % 10 < 5: _tf(C, o + r * L * (0.6 + ((h >> 16) % 5) * 0.06) - n * D * 0.25, r, n)
	mm_node(d, U.cage, A, false, false, b, true); mm_node(d, U.cuve, B, false, false, b, false); mm_node(d, U.ant, C, false, false, b, false)
func _tf(a: PackedFloat32Array, o: Vector3, r: Vector3, n: Vector3) -> void: a.append_array([r.x, 0.0, n.x, o.x, 0.0, 1.0, 0.0, o.y, r.z, 0.0, n.z, o.z])

func _drop(t: Tuile) -> void: t.node.queue_free(); tiles.erase(t.j * Carte.TX + t.i); _mask.set_pixel(t.i, t.j, Color.BLACK); _dirty = true
var _cx := 1e9
var _cz := 1e9
## met a jour la ville autour de p ; tout = charge tout de suite (depart, teleportation)
func stream(p: Vector3, all := false) -> void:
	if all or absf(p.x - _cx) + absf(p.z - _cz) > 20.0:
		_cx = p.x; _cz = p.z; jobs.clear(); var ci := floori((p.x - Carte.X0) / T); var cj := floori((p.z - Carte.Z0) / T); var R := ceili(r_far / T) + 1
		for t in tiles.values():
			var d := _dist(t.i, t.j, p); if d > r_far + 130.0: _drop(t)
			elif t.stage == 2 and d > r_near + 90.0: t.detail.queue_free(); t.detail = null; t.stage = 1; if t.sol: t.sol.visible = true
			if t.stage == 1 and t.detail == null: t.cells.clear(); t.polys.clear(); t.lamps.clear(); t.park = PackedFloat32Array(); t.mur = PackedFloat32Array(); t.rond = PackedFloat32Array(); t.trees.clear()
		for i in range(maxi(0, ci - R), mini(Carte.TX - 1, ci + R) + 1):
			for j in range(maxi(0, cj - R), mini(Carte.TZ - 1, cj + R) + 1):
				if _idx[(j * Carte.TX + i) * 3] == 0: continue
				var d := _dist(i, j, p); var t: Tuile = tiles.get(j * Carte.TX + i)
				if t == null and d < r_far: jobs.append([d, i, j, 1])
				if (t == null or t.stage == 1) and d < r_near: jobs.append([d + 0.5, i, j, 2])
		jobs.sort_custom(func(a, b): return a[0] < b[0])
	var t0 := Time.get_ticks_usec(); var lim := 2200 if Gfx.PC else 3500
	while not jobs.is_empty():
		var q: Array = jobs.pop_front(); var k: int = q[2] * Carte.TX + q[1]
		if q[3] == 1: 
			var t := _tile_open(q[1], q[2]); if t: tiles[k] = t; _stage1(t)
		elif tiles.has(k): _stage2(tiles[k])
		if not all and Time.get_ticks_usec() - t0 > lim: break
	if facades: _habille(p, all)
	if _dirty: _dirty = false; _mask_t.update(_mask)
## relief des facades : tuiles a moins de 120 m
var _hx := Vector3.INF
func _habille(p: Vector3, all: bool) -> void:
	facades.tick(); if not all and _hx.distance_squared_to(p) < 100.0: return
	_hx = p
	for k in facades.lots.keys(): if not tiles.has(k) or _dist(tiles[k].i, tiles[k].j, p) > 200.0: facades.ferme(k)
	for k in tiles: var d := _dist(tiles[k].i, tiles[k].j, p); if d < 125.0: facades.ouvre(k, tiles[k], all)
func _dist(i: int, j: int, p: Vector3) -> float:
	var x := Carte.X0 + i * T; var z := Carte.Z0 + j * T; return Vector2(maxf(maxf(x - p.x, p.x - x - T), 0.0), maxf(maxf(z - p.z, p.z - z - T), 0.0)).length()
func tile_at(x: float, z: float) -> Tuile: return tiles.get(floori((z - Carte.Z0) / T) * Carte.TX + floori((x - Carte.X0) / T))
func near_tiles(p: Vector3, r: float) -> Array: return tiles.values().filter(func(t): return t.stage == 2 and _dist(t.i, t.j, p) < r)

## --- arbres proches : vrais modeles, choisis chaque fois que la camera avance ---
var pool := {}
const POOL := {rue = [["rue0", "rue1"], 24.0, 78.0, 1.3], grand = [["grand0"], 38.0, 105.0, 0.0], pin = [["pin0", "pin1"], 28.0, 95.0, 0.0], palm = [[""], 0.0, 95.0, 0.0]}
func _pools() -> void:
	for k in POOL:
		var P: Array = POOL[k]; var L := []
		for n in P[0]:
			var o := []
			for l in 3:      # complet, moyen, ombre seule des complets
				if (l != 1 and (not Gfx.PC or k == "palm")): o.append(null); continue
				var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = U.palm if k == "palm" else _tree_mesh(n, 0 if l == 0 else 1, P[3]); mm.instance_count = 60 if l != 1 else 260
				var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; mi.custom_aabb = AABB(Vector3(-6000, -20, -4000), Vector3(12000, 250, 8000)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if l == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON if l == 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				add_child(mi); Gfx.suit(mm, mi); o.append(mm)
			L.append(o)
		pool[k] = L
	_pool_range()
var tree_k := 1.0 if Gfx.PC else 0.62
func _pool_range() -> void:
	for q in [["rue", U.rue_c], ["grand", U.grand_c], ["pin", U.pin_c], ["palm", U.palm_c]]: _hide(q[1], POOL[q[0]][2] * tree_k - 4.0)
var _pp := Vector3.INF
func tick_trees(p: Vector3, force := false) -> void:
	if not force and p.distance_squared_to(_pp) < 9.0: return
	_pp = p; var T2 := near_tiles(p, 110.0)
	for k in pool:
		var P: Array = POOL[k]; var r0: float = P[1] * tree_k; var r1: float = P[2] * tree_k; var nv: int = P[0].size(); var n := []; for i in nv: n.append([0, 0])
		var S := []; if k == "grand" or k == "pin" or k == "rue": S = hill_trees.get(k, [])
		for t in T2:
			var a: PackedFloat32Array = t.trees[k]; var px: float = p.x - t.o.x; var pz: float = p.z - t.o.z
			for i in a.size() / 12:
				var q := i * 12; var d := Vector2(a[q + 3] - px, a[q + 11] - pz).length(); if d > r1: continue
				_put_tree(k, i % nv, d < r0 and Gfx.PC, n, Transform3D(Vector3(a[q], a[q + 4], a[q + 8]), Vector3(a[q + 1], a[q + 5], a[q + 9]), Vector3(a[q + 2], a[q + 6], a[q + 10]), Vector3(a[q + 3], a[q + 7], a[q + 11]) + t.o))
		for i in S.size():
			var x: Transform3D = S[i]; var d := Vector2(x.origin.x - p.x, x.origin.z - p.z).length(); if d < r1: _put_tree(k, i % nv, d < r0 and Gfx.PC, n, x)
		for v in nv:
			for l in 3: if pool[k][v][l] != null: Gfx.compte(pool[k][v][l], n[v][1 if l == 1 else 0])
func _put_tree(k: String, v: int, full: bool, n: Array, x: Transform3D) -> void:
	var L: Array = pool[k][v]
	if full and n[v][0] < 60: L[0].set_instance_transform(n[v][0], x); L[2].set_instance_transform(n[v][0], x); n[v][0] += 1
	elif n[v][1] < 260: L[1].set_instance_transform(n[v][1], x); n[v][1] += 1
var hill_trees := {}

## arbres, lampadaires et bougainvilliers poses par la route du Maqam
func _extra_plants() -> void:
	hill_trees = {pin = pines, grand = big_trees, rue = []}
	var big := AABB(Vector3(-2300, 0, 200), Vector3(1300, 140, 1000))
	for q in [[pines, U.pin_c, false, 900.0], [big_trees, U.grand_c, false, 700.0], [shrubs, U.shrub, false, 0.0], [hill_lamps, U.lamp, true, 0.0], [hill_pools, U.halo, false, 0.0], [palms, U.palm, true, 0.0]]:
		var a := PackedFloat32Array(); for x in q[0]:
			var t: Transform3D = x if x is Transform3D else Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.2)), x); a.append_array([t.basis.x.x, t.basis.y.x, t.basis.z.x, t.origin.x, t.basis.x.y, t.basis.y.y, t.basis.z.y, t.origin.y, t.basis.x.z, t.basis.y.z, t.basis.z.z, t.origin.z])
		var mi := mm_node(self, q[1], a, false, false, big, q[2]); if mi and q[1] == U.halo: mi.add_to_group("halo"); mi.visible = false
	for t in hill_lamps: lamp_pts.append(t * Vector3(0, 5.0, 1.44))

## --- mer, lointain ---
func _sea() -> void:
	var sea := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(26000, 22000) if Gfx.PC else Vector2(12000, 9000); sea.mesh = pm; sea.position = Vector3(1500, float(K.J.sea), -5200 if Gfx.PC else -1000)
	sea.material_override = shm("sea", {nrm = tx("water_n")}); sea.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(sea); M.sea = sea.material_override
	# le fond ne montre pas la mer sous la ville : elle passe sous le relief (cote 0), visible seulement au large, au port et dans l'oued
func _far() -> void:
	var b := Carte.unpack(Carte.DIR + "loin.bin"); var n := b.decode_u32(0); var o := 4 + n * 12
	for i in n:
		var c := b.decode_u32(4 + i * 12 + 8); var f := b.slice(o, o + c * 24).to_float32_array(); o += c * 24; var V := PackedVector3Array(); var A := PackedVector2Array(); var B := PackedVector2Array(); V.resize(c); A.resize(c); B.resize(c)
		for k in c: var q := k * 6; V[k] = Vector3(f[q], f[q + 1], f[q + 2]); A[k] = Vector2(f[q + 3], f[q + 4]); B[k] = Vector2(f[q + 5], 0)
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = V; a[Mesh.ARRAY_TEX_UV] = A; a[Mesh.ARRAY_TEX_UV2] = B; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); m.surface_set_material(0, M.loin)
		var mi := MeshInstance3D.new(); mi.mesh = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; add_child(mi)
	# relief : 40 m dans la carte, 56 m autour
	var st := int(40.0 / Carte.G); var nx := (Carte.NX - 1) / st + 1; var nz := (Carte.NZ - 1) / st + 1
	_grid_mesh(nx, nz, func(i, j): return Vector3(Carte.X0 + i * st * Carte.G, K.hp[mini(j * st, Carte.NZ - 1) * Carte.NX + mini(i * st, Carte.NX - 1)], Carte.Z0 + j * st * Carte.G), func(_p): return false)
	var f := FileAccess.open(Carte.DIR + "relief_loin.bin", FileAccess.READ); var w := f.get_32(); var h := f.get_32(); var rx := float(f.get_32() as int if Carte.VILLE == 1 else -6800); var rz := float(f.get_32() as int if Carte.VILLE == 1 else -5600); var rs := float(f.get_32() if Carte.VILLE == 1 else 56); f.seek(24); var R := f.get_buffer(w * h * 4).to_float32_array()
	var pas := 1 if Gfx.PC else 2      # collines du fond : une maille sur deux hors du programme PC
	_grid_mesh((w - 1) / pas + 1, (h - 1) / pas + 1, func(i, j): return Vector3(rx + i * pas * rs, R[j * pas * w + i * pas], rz + j * pas * rs), func(p): return p.x > Carte.X0 + 30 and p.x < Carte.X1 - 30 and p.z > Carte.Z0 + 30 and p.z < Carte.Z1 - 30)
func _grid_mesh(nx: int, nz: int, f: Callable, skip: Callable) -> void:
	var V := PackedVector3Array(); var N := PackedVector3Array(); var I := PackedInt32Array(); V.resize(nx * nz); N.resize(nx * nz)
	for j in nz: for i in nx: V[j * nx + i] = f.call(i, j)
	for j in nz:
		for i in nx: var k := j * nx + i; var a := V[k + (1 if i < nx - 1 else 0)] - V[k - (1 if i > 0 else 0)]; var c := V[k + (nx if j < nz - 1 else 0)] - V[k - (nx if j > 0 else 0)]; N[k] = c.cross(a).normalized()
	for j in nz - 1:
		for i in nx - 1:
			var k := j * nx + i; if maxf(maxf(V[k].y, V[k + 1].y), maxf(V[k + nx].y, V[k + nx + 1].y)) < -8.0: continue
			if skip.call(V[k]) and skip.call(V[k + 1]) and skip.call(V[k + nx]) and skip.call(V[k + nx + 1]): continue
			I.append_array([k, k + 1, k + nx + 1, k, k + nx + 1, k + nx])
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = V; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_INDEX] = I; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); m.surface_set_material(0, M.terre)
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; add_child(mi)

## --- Constantine : monuments, ponts et oued du modele fourni ---
func _cirta() -> void:
	M.terre.set_shader_parameter("zone", Vector4(Carte.X0, Carte.Z0, Carte.X1 - Carte.X0, Carte.Z1 - Carte.Z0)); M.loin.set_shader_parameter("dim", Vector2(Carte.TX, Carte.TZ))
	var sc: PackedScene = load("res://carte/cst/monuments.glb"); if sc == null: return
	var n := sc.instantiate(); add_child(n)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = mi.mesh; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		for s in m.get_surface_count():
			var mt := m.surface_get_material(s) as StandardMaterial3D; if mt == null: continue
			mt.vertex_color_use_as_albedo = true; mt.vertex_color_is_srgb = true; mt.cull_mode = BaseMaterial3D.CULL_DISABLED
			if mt.resource_name in ["eau", "lm_water"]: mt.albedo_color = Color(0.42, 0.50, 0.44); mt.roughness = 0.08; mt.metallic = 0.2

## galeries creusees dans le rocher : voute, entrees maconnees, eclairage permanent
func _galeries() -> void:
	for t in K.tab:
		if not t[4]: continue
		var Q: PackedVector3Array = t[1]; var w: float = t[0]; var S := [Vector2(-w, -0.3), Vector2(-w, 3.3), Vector2(-w * 0.88, 4.6), Vector2(-w * 0.55, 5.6), Vector2(0, 6.0), Vector2(w * 0.55, 5.6), Vector2(w * 0.88, 4.6), Vector2(w, 3.3), Vector2(w, -0.3)]
		var b: StandardMaterial3D = M.beton.duplicate(); b.cull_mode = BaseMaterial3D.CULL_DISABLED; b.albedo_color = Color(0.40, 0.385, 0.35); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_material(b)
		var P := Q.slice(1, Q.size() - 1); var R := []; for i in P.size(): var d := P[mini(i + 1, P.size() - 1)] - P[maxi(i - 1, 0)]; R.append(Vector3(-d.z, 0, d.x).normalized())
		var q := func(A: Vector3, B: Vector3, C: Vector3, D: Vector3, n: Vector3): for p in [A, B, C, A, C, D]: st.set_normal(n); st.set_tangent(Plane(Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.BACK, 1.0)); st.add_vertex(p)
		for i in P.size() - 1:
			for k in S.size() - 1:
				var a: Vector2 = S[k]; var c: Vector2 = S[k + 1]; var ax: Vector3 = R[i]; var n: Vector3 = (ax * (a.y - c.y) + Vector3.UP * (c.x - a.x)).normalized() * -1.0; if n.dot(ax * (a.x + c.x) * 0.5 + Vector3.UP * ((a.y + c.y) * 0.5 - 2.5)) > 0.0: n = -n
				q.call(P[i] + R[i] * a.x + Vector3.UP * a.y, P[i + 1] + R[i + 1] * a.x + Vector3.UP * a.y, P[i + 1] + R[i + 1] * c.x + Vector3.UP * c.y, P[i] + R[i] * c.x + Vector3.UP * c.y, n)
		for e in 2:      # facade d'entree
			var o: Vector3 = P[0] if e == 0 else P[-1]; var r: Vector3 = R[0] if e == 0 else R[-1]; var f := r.cross(Vector3.UP).normalized() * (1.0 if e == 0 else -1.0); if f.dot(o - P[P.size() / 2]) < 0.0: f = -f
			var X := 13.0; var H := 9.4
			for z in [0.0, -0.9]:
				var u: Vector3 = o + f * z; var nn := f if z == 0.0 else -f
				for sd: float in [-1.0, 1.0]: q.call(u + r * sd * w + Vector3.UP * -1.2, u + r * sd * X + Vector3.UP * -1.2, u + r * sd * X + Vector3.UP * H, u + r * sd * w + Vector3.UP * H, nn)
				for k in range(1, S.size() - 2): q.call(u + r * S[k].x + Vector3.UP * S[k].y, u + r * S[k + 1].x + Vector3.UP * S[k + 1].y, u + r * S[k + 1].x + Vector3.UP * H, u + r * S[k].x + Vector3.UP * H, nn)
			q.call(o - r * X + Vector3.UP * H, o + r * X + Vector3.UP * H, o + r * X - f * 0.9 + Vector3.UP * H, o - r * X - f * 0.9 + Vector3.UP * H, Vector3.UP)
			for sd: float in [-1.0, 1.0]: var g0 := o + r * sd * (w - 0.1) + Vector3.UP * -0.03; q.call(g0, o + r * sd * X + Vector3.UP * -0.03, o + r * sd * X + f * 7.0 + Vector3.UP * -0.03, g0 + f * 7.0, Vector3.UP); walls.append([Vector2(g0.x, g0.z), Vector2((o + r * sd * X).x, (o + r * sd * X).z)])
		var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; add_child(mi)
		var lm := StandardMaterial3D.new(); lm.albedo_color = Color(0.9, 0.85, 0.7); lm.emission_enabled = true; lm.emission = Color(1.0, 0.80, 0.50); lm.emission_energy_multiplier = 3.0; var g := Geo.new(); var L := 0.0; var nx := 5.0
		for i in P.size() - 1:
			var ln := P[i].distance_to(P[i + 1])
			while nx < L + ln:
				var p := P[i].lerp(P[i + 1], (nx - L) / ln); var dy := atan2(-(P[i + 1] - P[i]).x, -(P[i + 1] - P[i]).z); for sd in [-1.0, 1.0]: g.box(lm, p + R[i] * sd * w * 0.72 + Vector3.UP * 4.95, Vector3(0.22, 0.10, 1.3), Color.WHITE, 1.0, dy, true)
				var l := OmniLight3D.new(); l.position = p + Vector3.UP * 4.4; l.omni_range = 13.0; l.omni_attenuation = 1.1; l.light_energy = 2.6; l.light_color = Color(1.0, 0.80, 0.52); l.light_specular = 0.4; l.distance_fade_enabled = true; l.distance_fade_begin = 80.0; l.distance_fade_length = 20.0; add_child(l); nx += 11.0
			L += ln
		g.node(self, false)

## --- monuments ---
func _mon_mat(n: String) -> Material:
	var P := {"Stuc sculpté": [Color(0.93, 0.91, 0.85), 0.72, 0.0, "s"], "Chaux ivoire": [Color(0.90, 0.88, 0.82), 0.82, 0.0, "s"], "Marbre veiné": [Color(0.86, 0.81, 0.72), 0.38, 0.0, "s"], "Calcaire": [Color(0.78, 0.70, 0.58), 0.8, 0.0, "s"], "Travertin clair": [Color(0.80, 0.74, 0.63), 0.7, 0.0, "s"], "Dallage de toiture": [Color(0.60, 0.57, 0.52), 0.85, 0.0, "s"], "Marbre du parvis": [Color(0.82, 0.80, 0.76), 0.22, 0.0, "s"], "Béton rugueux": [Color(0.62, 0.60, 0.57), 0.88, 0.0, "s"], "Granit gris": [Color(0.50, 0.49, 0.46), 0.5, 0.0, "s"],
		"Bronze": [Color(0.52, 0.34, 0.16), 0.42, 0.7, ""], "Résille de bronze": [Color(0.50, 0.36, 0.20), 0.45, 0.6, ""], "Laiton doré": [Color(0.86, 0.62, 0.24), 0.3, 0.8, ""], "Coupole • or satiné": [Color(0.86, 0.64, 0.24), 0.30, 0.8, ""], "Aluminium champagne": [Color(0.76, 0.68, 0.52), 0.34, 0.55, ""], "Aluminium brossé": [Color(0.72, 0.73, 0.72), 0.35, 0.7, ""], "Fer forgé": [Color(0.10, 0.105, 0.115), 0.45, 0.6, ""],
		"Verre bleu pétrole": [Color(0.10, 0.30, 0.42), 0.10, 0.5, ""], "Verre fumé": [Color(0.06, 0.10, 0.14), 0.12, 0.4, ""], "Eau turquoise": [Color(0.08, 0.40, 0.46), 0.05, 0.2, ""], "Cèdre foncé": [Color(0.22, 0.12, 0.07), 0.6, 0.0, ""], "Cèdre": [Color(0.38, 0.20, 0.11), 0.55, 0.0, ""], "Ombre": [Color(0.05, 0.055, 0.065), 0.7, 0.0, "f"], "Pelouses": [Color(0.24, 0.32, 0.12), 0.95, 0.0, ""]}
	if n == "LED": return M.lamp
	if n == "Pelouses": return M.pelouse
	if n == "Marbre du parvis" or n == "Dallage de toiture": return M.pave
	if n == "Résille de bronze" or n == "Aluminium champagne": return shm("resille", {metal_c = Color(0.62, 0.42, 0.20) if n[0] == "R" else Color(0.66, 0.56, 0.42)})
	if n.begins_with("Alger"): var a := std("", "", 1.0, 0.8); a.albedo_texture = load("res://carte/mon_fac.png"); a.vertex_color_use_as_albedo = false; return a
	var q: Array = P.get(n, [Color(0.8, 0.78, 0.72), 0.8, 0.0, "s"]); var m := StandardMaterial3D.new(); m.albedo_color = q[0]; m.roughness = q[1]; m.metallic = q[2]
	if q[3] == "s": m.albedo_texture = tx("plaster"); m.normal_enabled = true; m.normal_texture = tx("plaster_n"); m.normal_scale = 0.55; m.uv1_triplanar = true; m.uv1_world_triplanar = true; m.uv1_scale = Vector3.ONE * 0.16; m.albedo_color = Color(q[0].r * 1.16, q[0].g * 1.16, q[0].b * 1.14)
	if q[3] == "f": m.emission_enabled = true; m.emission = Color(1.0, 0.66, 0.32); m.emission_energy_multiplier = 0.0; mon_win.append(m)
	return m
var mon_win: Array = []
func _mon(path: String, pos: Vector3) -> void:
	var sc: Node = (load(path) as PackedScene).instantiate(); var src: Mesh
	for n in [sc] + sc.find_children("*", "MeshInstance3D", true, false): if n is MeshInstance3D: src = n.mesh; break
	var m: ArrayMesh = src.duplicate(); for i in m.get_surface_count(): m.surface_set_material(i, _mon_mat(src.surface_get_material(i).resource_name))
	sc.free(); var mi := MeshInstance3D.new(); mi.mesh = m; mi.position = pos; add_child(mi)
func _flood(o: Vector3, to: Vector3, e: float, r: float, ang: float, col := Color(1.0, 0.86, 0.66)) -> void:      # projecteur de monument, la nuit
	if not Gfx.PC: return
	var l := SpotLight3D.new(); l.spot_range = r; l.spot_angle = ang; l.spot_attenuation = 0.55; l.light_color = col; l.light_energy = 0.0; l.visible = false; l.set_meta("e", e); l.distance_fade_enabled = true; l.distance_fade_begin = 700.0; l.distance_fade_length = 100.0; add_child(l); l.transform = Transform3D(Basis.IDENTITY, o).looking_at(to, Vector3.UP); st_lights.append(l)
func _monuments() -> void:
	_mon("res://carte/poste.glb", Vector3(-2937.158, 0, -2062.131)); var q := K.rocade(24.0, 43.5)
	for s in [-8.0, 12.0, 36.0, 56.0]: var a := K.rocade(s, 27.0); var b := K.rocade(s, 60.0); _flood(Vector3(a[0].x, 0.4, a[0].y), Vector3(b[0].x, 13, b[0].y), 9.0, 46.0, 48.0)
	var g := Geo.new(); var fp := Vector3(q[0].x, 26.0, q[0].y); g.tube(M.metal, fp, fp + Vector3(0, 8.0, 0), 0.06, 0.04, 6, Color(0.8, 0.8, 0.8)); _flag(g, fp + Vector3(0, 7.9, 0), Vector3(q[1].x, 0, q[1].y), 3.4, 2.3)
	var o := Vector3(K.J.mosq[0], 0, K.J.mosq[1]); _mon("res://carte/mosquee.glb", o)
	for a in [Vector3(-85, 2.4, -58), Vector3(-148, 2.4, -62), Vector3(-85, 2.4, 4), Vector3(-146, 2.4, 6)]: _flood(o + a, o + Vector3(-115, 130, -31), 40.0, 300.0, 24.0)
	for a in [Vector3(96, 47, 40), Vector3(192, 47, 40), Vector3(144, 47, -58)]: _flood(o + a, o + Vector3(144, 62, 0), 8.0, 90.0, 50.0)
	g.node(self)

## port : portiques a conteneurs, cargos ; phare au bout de la jetee
func _port() -> void:
	var g := Geo.new(); var y := Color(0.72, 0.46, 0.04); var dk := Color(0.10, 0.11, 0.12); var bl := Color(0.08, 0.16, 0.30)
	for x in [-9.0, 9.0]:
		for z in [-15.0, 15.0]: g.box(M.paint, Vector3(x, 17, z), Vector3(1.1, 34, 1.3), y); g.box(M.paint, Vector3(x, 0.8, z), Vector3(2.4, 1.2, 4.4), dk)
		g.box(M.paint, Vector3(x, 14, 0), Vector3(0.9, 1.3, 30), y); g.box(M.paint, Vector3(x, 33.6, 0), Vector3(1.0, 1.6, 31), y); g.box(M.paint, Vector3(x * 0.45, 36, -14), Vector3(1.0, 1.6, 88), y); g.tube(M.metal, Vector3(x, 14, -15), Vector3(x, 33, 15), 0.28, 0.28, 6, y, Vector2.ONE, false)
	for z in [-15.0, 15.0]: g.box(M.paint, Vector3(0, 33.6, z), Vector3(19, 1.6, 1.0), y); g.box(M.paint, Vector3(0, 14, z), Vector3(19, 1.2, 0.9), y)
	for z in range(-54, 30, 9): g.box(M.paint, Vector3(0, 36, z), Vector3(8.4, 0.5, 0.5), y)
	g.box(M.paint, Vector3(0, 40, 12), Vector3(7, 5.5, 13), Color(0.75, 0.75, 0.72)); g.box(M.paint, Vector3(0, 50, -6), Vector3(1.2, 13, 1.2), y); for x in [-4.0, 4.0]: g.tube(M.metal, Vector3(0, 56, -6), Vector3(x, 36.8, -52), 0.12, 0.12, 5, dk, Vector2.ONE, false); g.tube(M.metal, Vector3(0, 56, -6), Vector3(x, 37, 26), 0.12, 0.12, 5, dk, Vector2.ONE, false)
	g.box(M.paint, Vector3(2.5, 33.5, -30), Vector3(2.4, 2.6, 3.2), Color(0.8, 0.8, 0.8)); g.box(M.paint, Vector3(0, 25, -30), Vector3(12.2, 0.5, 2.5), y); for x in [-3.0, 3.0]: g.tube(M.metal, Vector3(x, 25, -30), Vector3(x, 36, -30), 0.05, 0.05, 4, dk, Vector2.ONE, false)
	var crane := g.mesh(); g = Geo.new()      # cargo de 170 m
	var hull := PackedVector2Array([Vector2(-13, 85), Vector2(-13, -60), Vector2(-9, -78), Vector2(0, -92), Vector2(9, -78), Vector2(13, -60), Vector2(13, 85)])
	for i in 6: var a := hull[i]; var b := hull[i + 1]; g.quad(M.paint, Vector3(b.x * 0.9, -2, b.y * 0.97), Vector3(a.x * 0.9, -2, a.y * 0.97), Vector3(a.x, 11, a.y), Vector3(b.x, 11, b.y), Rect2(0, 0, 1, 1), Color(0.30, 0.03, 0.025), bl)
	g.quad(M.paint, Vector3(-12, -2, 82), Vector3(12, -2, 82), Vector3(13, 11, 85), Vector3(-13, 11, 85), Rect2(0, 0, 1, 1), bl); g.box(M.paint, Vector3(0, 10.8, 10), Vector3(25.6, 0.4, 150), Color(0.28, 0.10, 0.07)); g.box(M.paint, Vector3(0, 20, 68), Vector3(24, 19, 11), Color(0.82, 0.82, 0.80)); g.box(M.paint, Vector3(0, 30.5, 66), Vector3(27, 2.6, 8), Color(0.82, 0.82, 0.80)); g.box(M.paint, Vector3(0, 27.5, 62.3), Vector3(22, 1.6, 0.2), Color(0.03, 0.05, 0.07)); g.box(M.paint, Vector3(0, 33, 72), Vector3(6, 6, 6), Color(0.70, 0.10, 0.06))
	var ship := g.mesh(); var cb := PackedFloat32Array(); var C := func(x: Transform3D, kd: float): cb.append_array([x.basis.x.x, x.basis.y.x, x.basis.z.x, x.origin.x, x.basis.x.y, x.basis.y.y, x.basis.z.y, x.origin.y, x.basis.x.z, x.basis.y.z, x.basis.z.z, x.origin.z, kd, rng.randf(), 0.0, 0.0])
	# quais : [debut, fin, navires, portiques] (fractions le long du quai) ; le large est a droite en allant du debut vers la fin
	for q in [[Vector2(-2436, -920), Vector2(-1936, -806), [0.42], [0.2, 0.5, 0.72]], [Vector2(-1970, -634), Vector2(-2434, -776), [0.45], [0.3, 0.62]], [Vector2(-1880, -254), Vector2(-1450, -606), [0.5], [0.3, 0.5, 0.75]], [Vector2(-1312, -486), Vector2(-1636, -94), [], [0.35, 0.6]], [Vector2(-1636, -94), Vector2(-970, -200), [0.3, 0.72], [0.2, 0.38, 0.62, 0.8]]]:
		var u: Vector2 = (q[1] - q[0]).normalized(); var w := Vector2(u.y, -u.x)
		for f in q[2]:
			var e: Vector2 = q[0].lerp(q[1], f) + w * 19.0; var x := Transform3D(Basis(Vector3.UP, atan2(-u.x, -u.y)), Vector3(e.x, K.J.sea, e.y)); var mi := MeshInstance3D.new(); mi.mesh = ship; mi.transform = x; add_child(mi)
			for z in range(-5, 5):
				for c in 9: for l in rng.randi_range(1, 4): C.call(x * Transform3D(Basis(Vector3.UP, PI / 2).scaled(Vector3(12.19, 2.59, 2.44)), Vector3(-10.0 + c * 2.5, 11.0 + l * 2.6 - 2.6, z * 12.6)), float(rng.randi() % 7))
		for f in q[3]:
			var e: Vector2 = q[0].lerp(q[1], f) - w * 20.5; var mi := MeshInstance3D.new(); mi.mesh = crane; mi.transform = Transform3D(Basis(Vector3.UP, atan2(-w.x, -w.y)), Vector3(e.x, 0.02, e.y)); add_child(mi)
			for sx in [-9.0, 9.0]: for sz in [-15.0, 15.0]: circles.append(Vector3(e.x + u.x * sx + w.x * sz, e.y + u.y * sx + w.y * sz, 1.6))
	mm_node(self, U.cont, cb, false, true, AABB(Vector3(-2600, -5, -1200), Vector3(2000, 60, 1400)), true)
	for q in [Vector3(300, 0, -1500), Vector3(1500, 0, -900), Vector3(2600, 0, -300)]: var mi := MeshInstance3D.new(); mi.mesh = ship; mi.transform = Transform3D(Basis(Vector3.UP, 1.4 + q.x * 0.0003), Vector3(q.x, K.J.sea, q.z)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

func _pic(t: String, rough := 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_texture = load("res://models/tex/" + t + ".png"); m.roughness = rough; m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC; return m
## station-service : boutique ancienne (modele), auvent, pompes et totem ; cour ouverte sur la rue

## station-service Naftal : cote port de la rocade, avant la porte du port
var distrib: Array[Pompe] = []      # PC : distributeurs dont le pistolet se decroche
func _station() -> void:
	var A := K.rocade(1235.0, -57.0) if not Centre.en_cours() else [Vector2(-2885, -1607), Vector2(0, 1)]; var bx3 := Vector3(-A[1].y, 0, A[1].x); var N := Node3D.new(); N.transform = Transform3D(Basis(bx3, Vector3.UP, bx3.cross(Vector3.UP)), Vector3(A[0].x, 0, A[0].y)); add_child(N); var T2 := N.transform
	var W2 := func(q: Vector2) -> Vector2: var w := T2 * Vector3(q.x, 0, q.y); return Vector2(w.x, w.z)
	var C2 := func(x: float, z: float, rad: float): var w := T2 * Vector3(x, 0, z); circles.append(Vector3(w.x, w.z, rad))
	var r := Rect2(-24.0, -13.5, 36.0, 27.0)
	var g := Geo.new(); var y := 0.03; var x1 := r.end.x + 13.0; var zc := r.get_center().y; var yel := Color(0.80, 0.52, 0.02); var blu := Color(0.02, 0.05, 0.22); var wh := Color(0.75, 0.75, 0.72)
	g.top(M.road, r.position.x - 1.0, r.position.y - 0.5, x1 + 3.7, r.end.y + 0.5, y + 0.012, 0.34)
	var s: Node3D = (load("res://models/station/station.glb") as PackedScene).instantiate(); N.add_child(s); s.scale = Vector3.ONE * 1.3; s.rotation.y = PI / 2; s.position = Vector3(r.position.x + 20.5, y + 0.03, zc); s.name = "station"
	if not Gfx.PC: for m in ([s] + s.find_children("*", "MeshInstance3D", true, false)): if m is MeshInstance3D: m.visibility_range_end = 380.0
	var bx := Rect2(r.position.x + 12.4, zc - 9.4, 14.6, 18.8); var P := [bx.position, Vector2(bx.end.x, bx.position.y), bx.end, Vector2(bx.position.x, bx.end.y)]; for k in 4: var u: Vector2 = P[k]; var v: Vector2 = P[(k + 1) % 4]; walls.append([W2.call(u), W2.call(v)])
	var cx := r.end.x - 1.0; var W := 15.0; var D := 10.5; var H := 5.1      # auvent
	g.box(M.paint, Vector3(cx, y + H + 0.3, zc), Vector3(D, 0.6, W), wh, 1.0, 0.0, true)
	for q in [[Vector3(cx, y + H + 0.36, zc + W / 2), Vector3(D + 0.1, 0.46, 0.08)], [Vector3(cx, y + H + 0.36, zc - W / 2), Vector3(D + 0.1, 0.46, 0.08)], [Vector3(cx + D / 2, y + H + 0.36, zc), Vector3(0.08, 0.46, W + 0.1)], [Vector3(cx - D / 2, y + H + 0.36, zc), Vector3(0.08, 0.46, W + 0.1)]]: g.box(M.paint, q[0], q[1], yel, 1.0, 0.0, true); g.box(M.paint, q[0] - Vector3(0, 0.29, 0), Vector3(q[1].x * 1.004, 0.12, q[1].z * 1.004), blu, 1.0, 0.0, true)
	var pa := _pic("pompe_a", 0.4); var pb := _pic("pompe_b", 0.45); var blk := Color(0.02, 0.02, 0.022)
	for sz in [-1.0, 1.0]:
		var iz: float = zc + sz * 4.0
		g.box(M.plaster, Vector3(cx, y + 0.09, iz), Vector3(6.4, 0.18, 1.1), Color(0.7, 0.68, 0.62), 0.4)
		for sx in [-1.0, 1.0]:
			g.tube(M.paint, Vector3(cx + sx * 2.7, y + 0.1, iz), Vector3(cx + sx * 2.7, y + H, iz), 0.13, 0.13, 12, wh); C2.call(cx + sx * 2.7, iz, 0.2)
			g.box(M.lamp, Vector3(cx + sx * 2.4, y + H - 0.02, iz), Vector3(1.1, 0.06, 0.5), Color(1, 0.97, 0.9), 1.0, 0.0, true)
			var p := Vector3(cx + sx * 1.0, y + 0.18, iz); g.box(M.paint, p + Vector3(0, 0.85, 0), Vector3(0.78, 1.7, 0.5), yel); g.box(M.paint, p + Vector3(0, 1.73, 0), Vector3(0.84, 0.08, 0.56), blu)
			for sd in [-1.0, 1.0]:
				var n := Vector3(0, 0, sd); var rt := Vector3(sd, 0, 0); var o: Vector3 = p + n * 0.256
				g.quad(pa, o - rt * 0.36 + Vector3(0, 1.08, 0), o + rt * 0.36 + Vector3(0, 1.08, 0), o + rt * 0.36 + Vector3(0, 1.66, 0), o - rt * 0.36 + Vector3(0, 1.66, 0)); g.quad(pb, o - rt * 0.36 + Vector3(0, 0.12, 0), o + rt * 0.36 + Vector3(0, 0.12, 0), o + rt * 0.36 + Vector3(0, 1.02, 0), o - rt * 0.36 + Vector3(0, 1.02, 0))
			C2.call(p.x, p.z, 0.55)
			if Gfx.PC: var di := Pompe.new(); N.add_child(di); di.position = p; di.monte(0.39, 0.256, 1.22, 1.545, 0.55, 0.58); di.sol = y + 0.19; distrib.append(di); continue      # pistolet mobile (pompe.gd)
			var hp := p + Vector3(0.40, 1.35, 0)      # pistolet et tuyau
			g.box(M.paint, hp + Vector3(0.05, -0.05, 0), Vector3(0.09, 0.26, 0.07), blk); var last := hp + Vector3(0.05, 0.05, 0)
			for k in range(1, 11): var t := k / 10.0; var nx := hp + Vector3(0.06 + 0.10 * sin(t * PI), 0.05 - 1.05 * sin(t * PI) + 0.35 * t, 0.16 * t); g.tube(M.paint, last, nx, 0.016, 0.016, 7, blk, Vector2.ONE, false); last = nx
	# marquage, arbres et voitures de la cour
	for k in 6: g.top(M.mark, r.position.x + 1.0, r.position.y + 3.0 + k * 2.7, r.position.x + 6.0, r.position.y + 3.1 + k * 2.7, y + 0.03, 0.6, Color(0.6, 0.59, 0.55))
	# totem
	var tp := Vector3(x1 + 2.2, y, r.position.y + 3.0); C2.call(tp.x, tp.z, 0.8)
	if ResourceLoader.exists("res://models/naftal.glb"):      # vrai totem Naftal, tourne vers la rocade
		var nf: Node3D = (load("res://models/naftal.glb") as PackedScene).instantiate(); nf.position = tp; nf.rotation.y = 0.55; N.add_child(nf); g.box(M.beton, tp + Vector3(0, 0.06, 0), Vector3(1.6, 0.24, 2.6), Color(0.6, 0.59, 0.56))
		for m in nf.find_children("*", "MeshInstance3D", true, false): m.visibility_range_end = 420.0
		var sp := SpotLight3D.new(); sp.position = tp + Vector3(3.2, 0.4, 2.0); N.add_child(sp); sp.look_at(T2 * (tp + Vector3(0, 4.2, 0))); sp.spot_range = 11.0; sp.spot_angle = 38.0; sp.light_energy = 0.0; sp.visible = false; sp.set_meta("e", 7.0); sp.distance_fade_enabled = true; sp.distance_fade_begin = 90.0; st_lights.append(sp)
	else:
		g.box(M.paint, tp + Vector3(0, 2.9, 0), Vector3(0.28, 5.8, 1.7), yel); g.box(M.paint, tp + Vector3(0, 0.4, 0), Vector3(0.3, 0.8, 1.72), blu)
		for sd in [-1.0, 1.0]: var o := tp + Vector3(sd * 0.146, 4.6, 0); var rt := Vector3(0, 0, -sd); g.quad(pb, o - rt * 0.75 - Vector3(0, 0.75, 0), o + rt * 0.75 - Vector3(0, 0.75, 0), o + rt * 0.75 + Vector3(0, 0.75, 0), o - rt * 0.75 + Vector3(0, 0.75, 0))
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0, 0, 0); g.node(N)
	for sz in [-1.0, 1.0]:
		var l := OmniLight3D.new(); l.position = Vector3(cx, y + H - 0.6, zc + sz * 4.0); l.omni_range = 13.0; l.light_color = Color(1.0, 0.95, 0.85); l.light_energy = 0.0; l.visible = false; N.add_child(l); st_lights.append(l)

## superette ouverte 24 h sur 24, 45 m apres la station : vraie boutique avec ses rayons, robe en vitrine ; adresse de livraison
func _superette() -> void:
	if not ResourceLoader.exists("res://models/superette.glb"): return
	var A := K.rocade(1280.0, -57.0) if not Centre.en_cours() else [Vector2(-2838, -1616), Vector2(1, 0)]; var bx := Vector3(-A[1].y, 0, A[1].x); var N := Node3D.new(); N.name = "superette"; N.transform = Transform3D(Basis(bx, Vector3.UP, bx.cross(Vector3.UP)), Vector3(A[0].x, 0, A[0].y)); add_child(N); var T2 := N.transform
	var g := Geo.new(); g.top(M.road, -8.0, -13.0, 28.7, 13.0, 0.042, 0.34); g.top(M.walk, 3.2, -11.6, 6.4, 11.6, 0.19, 0.3); g.box(M.beton, Vector3(4.9, 0.09, 0), Vector3(3.3, 0.18, 23.3), Color(0.62, 0.60, 0.56))
	for k in 7: g.top(M.mark, 7.6, -9.6 + k * 2.8, 12.4, -9.48 + k * 2.8, 0.06, 0.6, Color(0.6, 0.59, 0.55))
	var b: Node3D = (load("res://models/superette.glb") as PackedScene).instantiate(); b.position = Vector3(0, 0.16, 0); N.add_child(b)
	for m in b.find_children("*", "MeshInstance3D", true, false): var ray: bool = str(m.name).begins_with("rayons"); m.visibility_range_end = 60.0 if ray else 480.0; m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; if ray: m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if ResourceLoader.exists("res://models/robe.glb"):      # robe de velours sur son pied, derriere la deuxieme vitrine
		var rb: Node3D = (load("res://models/robe.glb") as PackedScene).instantiate(); rb.position = Vector3(2.45, 0.98, 3.15); rb.rotation.y = 0.12; N.add_child(rb); for m in rb.find_children("*", "MeshInstance3D", true, false): m.visibility_range_end = 45.0
		g.tube(M.metal, Vector3(2.45, 0.30, 3.15), Vector3(2.45, 1.86, 3.15), 0.014, 0.014, 6, Color(0.5, 0.42, 0.25)); g.tube(M.metal, Vector3(2.45, 0.28, 3.15), Vector3(2.45, 0.31, 3.15), 0.17, 0.15, 14, Color(0.5, 0.42, 0.25)); g.box(M.paint, Vector3(2.45, 0.22, 3.15), Vector3(0.7, 0.12, 0.9), Color(0.7, 0.68, 0.64))
	g.node(N, true, 420.0)
	var P := [Vector2(-6.4, -10.3), Vector2(3.4, -10.3), Vector2(3.4, 10.0), Vector2(-6.4, 10.0)]
	for k in 4: var u: Vector3 = T2 * Vector3(P[k].x, 0, P[k].y); var v: Vector3 = T2 * Vector3(P[(k + 1) % 4].x, 0, P[(k + 1) % 4].y); walls.append([Vector2(u.x, u.z), Vector2(v.x, v.z)])
	for q in [[Vector3(5.4, 3.0, -5.0), 9.0, 2.2], [Vector3(5.4, 3.0, 5.0), 9.0, 2.2], [Vector3(-1.0, 2.6, 3.0), 9.0, 3.0], [Vector3(-1.0, 2.6, -5.0), 9.0, 3.0]]:
		var l := OmniLight3D.new(); l.position = q[0]; l.omni_range = q[1]; l.light_color = Color(1.0, 0.95, 0.86); l.light_energy = 0.0; l.visible = false; l.set_meta("e", q[2]); l.distance_fade_enabled = true; l.distance_fade_begin = 80.0; N.add_child(l); st_lights.append(l)
	var pp := T2 * Vector3(17.0, 0, 0); var qr := ""; var bd := 1e9
	for z in places: if z.pos.distance_to(pp) < bd: bd = z.pos.distance_to(pp); qr = z.quarter
	places.append({name = "سوبيرات 24/7", pos = Vector3(pp.x, K.height(pp.x, pp.z), pp.z), main = false, quarter = qr, fr = "Supérette 24/7", c = Vector2(pp.x, pp.z)})

## --- feux de circulation ---
var sig: Array = []                 # [noeud, groupe, couleur]
var lights_mm: MultiMesh
var sig_arm := {}                   # rue * 2 + bout -> groupe
static func phase(n: int, g: int, t: float) -> int:
	var c := fposmod(t + (n % 5) * 3.1, 18.0); if g == 1: c = fposmod(c + 9.0, 18.0)
	return 0 if c < 7.0 else (1 if c < 8.4 else 2)
func _signals() -> void:
	var g := Geo.new(); var dk := Color(0.07, 0.07, 0.07); var lamps := []; g.tube(M.paint, Vector3.ZERO, Vector3.UP * 3.0, 0.06, 0.06, 6, dk); g.box(M.paint, Vector3.UP * 3.35, Vector3(0.34, 0.95, 0.26), dk, 1.0, 0.0, true); var pole := g.mesh(); var zones := {}
	var fx := FileAccess.get_file_as_bytes(Carte.DIR + "feux.bin").to_float32_array(); var pos_feux := {}      # emplacements sur le trottoir (outil voirie.py)
	for i in fx.size() / 5: pos_feux[int(fx[i * 5])] = fx.slice(i * 5 + 1, i * 5 + 5)
	for n in K.feux:
		var arms: Array = []; var ref := Vector2.ZERO
		for e in K.adj[n]:
			var rev: bool = K.en[e * 2] != n; var p := K.edge_pts(e, rev); var d := (p[1] - p[0]).normalized(); if ref == Vector2.ZERO: ref = d
			arms.append([e, 1 if rev else 0, d, p])
		for a in arms:
			var gr := 0 if absf(a[2].dot(ref)) > 0.72 else 1; sig_arm[a[0] * 2 + a[1]] = gr; var ty := K.etype(a[0]); if ty == 6 or ty == 5: continue
			var w: PackedFloat32Array = pos_feux.get(a[0] * 2 + a[1], PackedFloat32Array()); if w.is_empty(): continue      # pas de place sur le trottoir : pas de poteau
			var q := Vector2(w[0], w[1]); var d := Vector2(w[2], w[3]); var pos := Vector3(q.x, K.height(q.x, q.y) + CURB, q.y); var yaw := atan2(d.x, d.y); circles.append(Vector3(q.x, q.y, 0.2))
			var zk := Vector2i(floori(q.x / 320.0), floori(q.y / 320.0)); if not zones.has(zk): zones[zk] = []
			zones[zk].append(Transform3D(Basis(Vector3.UP, yaw), pos))
			for k in 3: sig.append([n, gr, k, pos]); lamps.append(Transform3D(Basis(Vector3.UP, yaw), pos + Vector3.UP * (3.05 + 0.3 * k) + Vector3(d.x, 0, d.y) * 0.135))
	for z in zones:
		var a := PackedFloat32Array(); for t in zones[z]: _tf(a, t.origin, t.basis.x, t.basis.z)
		mm_node(self, pole, a, false, false, AABB(Vector3(z.x * 320.0 - 10, -2, z.y * 320.0 - 10), Vector3(340, 160 if Carte.VILLE == 0 else 460, 340)), false, 420.0)
	var qm := QuadMesh.new(); qm.size = Vector2(0.24, 0.24)
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.vertex_color_use_as_albedo = true; m.albedo_texture = tx("glow"); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; m.alpha_scissor_threshold = 0.05; qm.material = m
	lights_mm = MultiMesh.new(); lights_mm.transform_format = MultiMesh.TRANSFORM_3D; lights_mm.use_colors = true; lights_mm.mesh = qm; lights_mm.instance_count = lamps.size()
	for i in lamps.size(): lights_mm.set_instance_transform(i, lamps[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = lights_mm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
var _sigt := 0.0
var _sigp := {}
func update_signals(t: float) -> void:
	if t - _sigt < 0.25 and t > 0.3: return
	_sigt = t
	for i in sig.size():
		var s: Array = sig[i]; var ph := phase(s[0], s[1], t); if _sigp.get(i, -1) == ph: continue
		_sigp[i] = ph; var on: bool = s[2] == ph; var c: Color = [Color(0.1, 1.0, 0.35), Color(1.0, 0.62, 0.05), Color(1.0, 0.08, 0.05)][s[2]]; lights_mm.set_instance_color(i, c * 1.6 if on else c * 0.12)

var _night := 0.0
func set_time(night: float, wet: float) -> void:
	_night = night; var nuit := night; night *= courant; if lueurs != null and night <= 0.05: lueurs.force(0.0)
	RenderingServer.global_shader_parameter_set("night", night); RenderingServer.global_shader_parameter_set("wet", wet)
	M.lamp.emission_energy_multiplier = night * 3.0; M.halo.set_shader_parameter("force", 0.8 * night)
	for n in get_tree().get_nodes_in_group("halo") if is_inside_tree() else []: n.visible = night > 0.05
	for l in st_lights: l.visible = night > 0.05 and Gfx.PC; l.light_energy = float(l.get_meta("e", 2.6)) * night
	for m in mon_win: m.emission_energy_multiplier = night * 1.1
	for k in ["plaster", "paint", "mark", "ground"]: M[k].roughness = lerpf(0.88, 0.45, wet)
	if M.has("sea"): M.sea.set_shader_parameter("deep", (Color(0.018, 0.17, 0.30) if Gfx.PC else Color(0.02, 0.13, 0.2)).lerp(Color(0.004, 0.012, 0.03), nuit).lerp(Color(0.07, 0.11, 0.13), wet * (1.0 - nuit)))

## nuit, version PC : de vraies lampes suivent les lampadaires les plus proches
var lueurs: Lueurs = null; var spots: Array = []; var lampes: Array = []      # lampadaires proches (reflets sur la chaussee mouillee)
func tick_lamps(p: Vector3, f: Vector3, night: float) -> void:
	if spots.is_empty():
		for i in 32:
			var l := OmniLight3D.new(); l.omni_range = 23.0; l.omni_attenuation = 1.0; l.light_color = Color(1.0, 0.76, 0.50); l.light_specular = 0.5; l.light_volumetric_fog_energy = 0.8; l.shadow_enabled = false; l.distance_fade_enabled = true; l.distance_fade_begin = 90.0; l.distance_fade_length = 20.0; add_child(l); spots.append(l)
	var c := p + f * 24.0; var L := lamp_pts.filter(func(q): return q.distance_squared_to(c) < 7000.0)
	for t in near_tiles(c, 80.0): for q in t.lamps: if q.distance_squared_to(c) < 7000.0: L.append(q)
	L.sort_custom(func(a, b): return a.distance_squared_to(c) < b.distance_squared_to(c)); lampes = L.slice(0, 14)
	for i in spots.size():
		spots[i].visible = i < L.size() and night > 0.05
		if spots[i].visible: spots[i].position = L[i]; spots[i].light_energy = 7.5 * night
	if lueurs == null: lueurs = Lueurs.new(); add_child(lueurs); lueurs.setup(self)
	lueurs.tick(p, night)

## --- obstacles et sol ---
const CELL := 20.0
var _more := {}      # cellule -> murs et ronds ajoutes par le jeu
func index_extra() -> void:
	for c in circles: _more_add(Vector2(c.x, c.y), Vector2(c.x, c.y), 1, c)
	for w in walls: _more_add(w[0], w[1], 0, w)
func _more_add(a: Vector2, b: Vector2, k: int, o) -> void:
	for x in range(floori((minf(a.x, b.x) - 3.0) / CELL), floori((maxf(a.x, b.x) + 3.0) / CELL) + 1):
		for z in range(floori((minf(a.y, b.y) - 3.0) / CELL), floori((maxf(a.y, b.y) + 3.0) / CELL) + 1):
			var q := Vector2i(x, z); if not _more.has(q): _more[q] = [[], []]
			_more[q][k].append(o)
## murs provisoires (travaux, deviations) : les cellules deja calculees autour sont refaites
func mur_ajoute(a: Vector2, b: Vector2) -> Array: var w := [a, b]; _more_add(a, b, 0, w); _oublie(a); _oublie(b); return w
func rond_ajoute(p: Vector2, r: float) -> void: _more_add(p, p, 1, Vector3(p.x, p.y, r)); _oublie(p)
func mur_retire(w: Array) -> void:
	for q in _more: _more[q][0].erase(w)
	_oublie(w[0]); _oublie(w[1])
func _oublie(p: Vector2) -> void:
	for t in tiles.values(): if t.stage >= 2 and _dist(t.i, t.j, Vector3(p.x, 0, p.y)) < 40.0: t.cells.clear()
var centre: Centre = null; var courant := 1.0      # 0 : coupure d'electricite, lampadaires et vitrines eteints
## contenu d'une cellule : [murs [a, b, largeur, genre], ronds, polygones sureleves]
func cell(p: Vector2) -> Array:
	var t := tile_at(p.x, p.y); if t == null or t.stage < 2: return [[], [], []]
	var q := Vector2i(floori(p.x / CELL), floori(p.y / CELL)); if t.cells.has(q): return t.cells[q]
	var r := Rect2(Vector2(q) * CELL, Vector2(CELL, CELL)).grow(3.0); var A := []; var B := []; var C := []
	for n in [t] + _around(t, r):
		var m: PackedFloat32Array = n.mur
		for i in m.size() / 6:
			var k := i * 6; var x0 := m[k]; var z0 := m[k + 1]; var x1 := m[k + 2]; var z1 := m[k + 3]
			if maxf(x0, x1) < r.position.x or minf(x0, x1) > r.end.x or maxf(z0, z1) < r.position.y or minf(z0, z1) > r.end.y: continue
			A.append([Vector2(x0, z0), Vector2(x1, z1), m[k + 4], int(m[k + 5])])
		var o: PackedFloat32Array = n.rond
		for i in o.size() / 3: if r.has_point(Vector2(o[i * 3], o[i * 3 + 1])): B.append(Vector3(o[i * 3], o[i * 3 + 1], o[i * 3 + 2]))
	for n in [t] + _around(t, r):      # voitures garees : capsule
		var k: PackedFloat32Array = n.park
		for i in k.size() / 8:
			var q2 := Vector2(k[i * 8], k[i * 8 + 2]); if r.has_point(q2): var d := Vector2(-sin(k[i * 8 + 3]), -cos(k[i * 8 + 3])) * 1.35; A.append([q2 - d, q2 + d, 0.80, 5])
	for a in t.polys:
		var b := Rect2(a[1][0], Vector2.ZERO); for v in a[1]: b = b.expand(v)
		if b.intersects(r): C.append(a[1])
	if _more.has(q): for w in _more[q][0]: A.append([w[0], w[1], 0.0, 2])
	if _more.has(q): B.append_array(_more[q][1])
	t.cells[q] = [A, B, C]; return t.cells[q]
func _around(t: Tuile, r: Rect2) -> Array:
	var o := []
	for d in [Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]: var n := tile_at(d.x, d.y); if n != null and n != t and n.stage == 2 and not n in o: o.append(n)
	return o

func base_y(p: Vector3) -> float:
	if not K.tab.is_empty(): var d := K.tablier(p.x, p.y, p.z); if not d.is_empty(): return d[0]
	var v := Vector2(p.x, p.z); return hillroad.proj(v)[3] if hillroad.owns(v) else maxf(K.height(p.x, p.z), -1.0)
func ground_y(p: Vector3) -> float:
	if not K.tab.is_empty(): var d := K.tablier(p.x, p.y, p.z); if not d.is_empty(): return d[0]
	var v := Vector2(p.x, p.z); if hillroad.owns(v): return hillroad.height(v)
	var y := maxf(K.height(p.x, p.z), -1.0)
	for c in cell(v)[2]: if Geometry2D.is_point_in_polygon(v, c): return y + CURB
	return y
## vrai si un mur d'immeuble coupe le segment (camera)
## part du trajet a -> b libre de murs, 0 a 1, au centimetre : la camera suit sans a-coups
func degage(a: Vector2, b: Vector2) -> float:
	var L := a.distance_to(b); if L < 0.01: return 1.0
	var o := 1.0; var vus := []; var n := maxi(1, ceili(L / 3.0))
	for i in range(1, n + 1):
		if float(i - 1) / n > o: break
		var W: Array = cell(a.lerp(b, float(i) / n))[0]; if vus.any(func(z): return is_same(z, W)): continue
		vus.append(W)
		for w in W:
			if not w[3] in [0, 2]: continue
			var q = Geometry2D.segment_intersects_segment(a, b, w[0], w[1]); if q != null: o = minf(o, a.distance_to(q) / L)
	return o
func blocked(a: Vector2, b: Vector2) -> bool:
	for w in cell(b)[0]: if w[3] in [0, 2] and Geometry2D.segment_intersects_segment(a, b, w[0], w[1]) != null: return true
	return false

## personnes scannees, immobiles : telephone, agent de nettoyage
func _people() -> void:
	var lod := 0 if Gfx.PC else 1
	var at := func(s: float, v: float) -> Vector3: var a: Vector2 = K.rocade(s, v)[0]; return Vector3(a.x, K.height(a.x, a.y), a.y)
	var mq := Vector3(Hill.EC.x, Hill.EH, Hill.EC.y)
	for q in [["phone", "phone", at.call(12.0, 35.0), 1.4], ["phone", "phone", mq + Vector3(30, 0, 22), -1.2], ["worker", "worker_a", at.call(60.0, 30.0), 2.0], ["worker", "worker_a", at.call(1212.0, -44.0), -1.9], ["phone", "phone", Vector3(4120, 0.9, 2196), 0.4]]:
		var sc: Node = (load("res://models/%s_%d.glb" % [q[0], lod]) as PackedScene).instantiate(); var mi := MeshInstance3D.new()
		for c in [sc] + sc.find_children("*", "MeshInstance3D", true, false): if c is MeshInstance3D: mi.mesh = c.mesh
		sc.free(); var m := _pic(q[1], 0.8); m.metallic_specular = 0.3
		if q[0] == "worker": m.normal_enabled = true; m.normal_texture = load("res://models/tex/worker_b.png")
		mi.material_override = m; mi.position = q[2] + Vector3.UP * CURB; mi.rotation.y = q[3]; mi.visibility_range_end = 120.0; add_child(mi); circles.append(Vector3(q[2].x, q[2].z, 0.3))
