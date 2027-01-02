class_name Studio
extends Node3D
## PC : la salle du garage. Modele, depliage et lumiere : tools/pc/garage.py (carte/garage.bin, assets/garage_froid.exr, assets/garage_chaud.exr).
## Les lampes se dosent en deux familles : « froid » (nid d'abeilles, cadres, ville par la baie) et « chaud » (enseigne, rampes).
const COUCHE := 1 << 10      # la salle a sa couche : les lumieres des vehicules ne l'eclairent pas une deuxieme fois
## matiere -> couleur lineaire, rugosite, metal, motif
const MAT := {sol = [Vector3(.046, .048, .053), .10, 0.0, 1], beton = [Vector3(.30, .30, .305), .80, 0.0, 3], noir = [Vector3(.018, .019, .022), .55, 0.0, 0], panneau = [Vector3(.040, .042, .048), .42, 0.0, 0], bois = [Vector3(.34, .185, .085), .48, 0.0, 2], plan = [Vector3(.42, .25, .12), .38, 0.0, 4], alu = [Vector3(.56, .57, .59), .28, 1.0, 6], acier = [Vector3(.20, .205, .215), .35, 1.0, 0], laque = [Vector3(.022, .023, .026), .14, 0.0, 0], rouge = [Vector3(.27, .014, .013), .18, 0.0, 0],
	gomme = [Vector3(.016, .016, .017), .82, 0.0, 5], plafond = [Vector3(.020, .021, .024), .85, 0.0, 0], verre = [Vector3(.02, .025, .03), .05, 0.0, 0], trait_ = [Vector3(.62, .78, .16), .45, 0.0, 0], bleu = [Vector3(.015, .06, .26), .28, 0.0, 0], blanc = [Vector3(.70, .70, .69), .30, 0.0, 0], bronze = [Vector3(.33, .17, .06), .25, 1.0, 0], or_ = [Vector3(.72, .46, .14), .22, 1.0, 0], cuir = [Vector3(.10, .045, .022), .50, 0.0, 0]}
## ce qui brille -> couleur et force, famille (0 froid, 1 chaud, 2 toujours)
const LUM := {led = [Vector3(.93, .97, 1.0) * 13.0, 0], chaud = [Vector3(1.0, .60, .26) * 9.0, 1], citron = [Vector3(.76, 1.0, .20) * 4.2, 0], neon = [Vector3(1.0, .90, .78) * 7.0, 1], neon2 = [Vector3(1.0, .42, .07) * 9.0, 1]}
const SOL := 0.0
var g: Node; var doses: Array = []; var lueurs: Array = []; var ciel: AreaLight3D; var appoints: Array = []; var bague: MeshInstance3D; var bague_m: ShaderMaterial; var ombre: MeshInstance3D; var ombre_m: ShaderMaterial; var kf := -1.0; var kc := -1.0; var vue_m: ShaderMaterial
func setup(jeu: Node) -> void:
	g = jeu; _salle(); _sol(); _dehors(); _lampes(); dose(1.0, 1.0)
func _mat(genre: int, q: Array) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/garage.gdshader"); m.set_shader_parameter("genre", genre)
	if genre != 2: m.set_shader_parameter("teinte", q[0]); m.set_shader_parameter("rug", q[1]); m.set_shader_parameter("metal", q[2]); m.set_shader_parameter("motif", q[3]); doses.append(m)
	return m
func lueur(c: Vector3, fam: int) -> ShaderMaterial: var m := _mat(2, []); m.set_shader_parameter("lueur", c); lueurs.append([m, c, fam]); return m
func _salle() -> void:
	var f := FileAccess.open("res://carte/garage.bin", FileAccess.READ); if f == null or f.get_buffer(4).get_string_from_ascii() != "DZGA": return
	var tf: Texture2D = load("res://assets/garage_froid.exr"); var tc: Texture2D = load("res://assets/garage_chaud.exr"); var R := [ArrayMesh.new(), ArrayMesh.new(), ArrayMesh.new()]
	for i in f.get_32():
		var t := f.get_buffer(12).get_string_from_ascii().strip_edges(); var nv := f.get_32(); var ni := f.get_32(); var lu := f.get_32(); var D := f.get_buffer(f.get_32()).decompress(lu, FileAccess.COMPRESSION_DEFLATE); var ge := "lve".find(t[0]); var nom := t.substr(2); var o := 0
		var A := []; A.resize(Mesh.ARRAY_MAX); A[Mesh.ARRAY_VERTEX] = D.slice(0, nv * 12).to_vector3_array(); A[Mesh.ARRAY_NORMAL] = D.slice(nv * 12, nv * 24).to_vector3_array(); o = nv * 24; var fl := 0
		if ge == 0: A[Mesh.ARRAY_TEX_UV] = D.slice(o, o + nv * 8).to_vector2_array(); o += nv * 8
		elif ge == 1: A[Mesh.ARRAY_CUSTOM0] = D.slice(o, o + nv * 4); A[Mesh.ARRAY_CUSTOM1] = D.slice(o + nv * 4, o + nv * 8); o += nv * 8; fl = Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
		A[Mesh.ARRAY_INDEX] = D.slice(o, o + ni * 4).to_int32_array(); var me: ArrayMesh = R[ge]; me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A, [], {}, fl)
		var m := lueur(LUM[nom][0], LUM[nom][1]) if ge == 2 else _mat(ge, MAT[nom + "_" if nom in ["or", "trait"] else nom]); me.surface_set_material(me.get_surface_count() - 1, m)
		if ge == 0: m.set_shader_parameter("froid", tf); m.set_shader_parameter("chaud", tc)
	for me: ArrayMesh in R: pose(me)
func pose(me: Mesh, p := Vector3.ZERO) -> MeshInstance3D: var n := MeshInstance3D.new(); n.mesh = me; n.position = p; n.layers = COUCHE; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; add_child(n); return n
## le cercle de lumiere a fleur de sol et l'ombre douce du vehicule
func _sol() -> void:
	bague_m = lueur(Vector3(.76, 1.0, .20) * 3.0, 0); var q := Geo.new(); var n := 128
	for z in [[1.700, 1.726], [1.770, 1.780]]:
		for i in n: var a := TAU * i / n; var b := TAU * (i + 1) / n; q.quad(bague_m, Vector3(cos(a) * z[0], 0.003, sin(a) * z[0]), Vector3(cos(b) * z[0], 0.003, sin(b) * z[0]), Vector3(cos(b) * z[1], 0.003, sin(b) * z[1]), Vector3(cos(a) * z[1], 0.003, sin(a) * z[1]))
	bague = pose(q.mesh()); ombre = pose(null); ombre_m = _ombre(ombre, Vector2(0.3, 1.0), Vector4(0, -0.79, 0.79, 0))
func _ombre(n: MeshInstance3D, d: Vector2, r: Vector4) -> ShaderMaterial:
	var p := PlaneMesh.new(); p.size = (d + Vector2.ONE * 0.9) * 2.0; var m := ShaderMaterial.new(); m.shader = load("res://shaders/ombre_sol.gdshader"); m.set_shader_parameter("demi", d); m.set_shader_parameter("roues", r); m.render_priority = 1; p.material = m; n.mesh = p; n.position.y = 0.006; return m
func sous(b: Bike, n: MeshInstance3D) -> void:
	if b.auto != null: _ombre(n, Vector2(b.auto.hw - 0.02, b.auto.hl - 0.05), Vector4(b.auto.hw - 0.13, b.FZ, b.RZ, 1.0))
	else: _ombre(n, Vector2(0.24, 0.92), Vector4(0.0, b.FZ, b.RZ, 0.0))
## derriere la baie : la ville au crepuscule
func _dehors() -> void:
	var m := ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, shadows_disabled;\nuniform sampler2D vue : source_color, filter_linear_mipmap;\nuniform float force = 1.0;\nvoid fragment() { ALBEDO = texture(vue, UV).rgb * force; }"; vue_m = m
	if ResourceLoader.exists("res://assets/garage_vue.jpg"): m.set_shader_parameter("vue", load("res://assets/garage_vue.jpg"))
	m.set_shader_parameter("force", 1.5); var q := Geo.new(); q.quad(m, Vector3(14.0, -1.6, -13.0), Vector3(14.0, -1.6, 9.5), Vector3(14.0, 6.0, 9.5), Vector3(14.0, 6.0, -13.0)); pose(q.mesh())
func _lampes() -> void:
	ciel = AreaLight3D.new(); ciel.area_size = Vector2(6.6, 5.8); ciel.area_range = 9.0; ciel.area_attenuation = 1.0; ciel.light_color = Color(0.94, 0.97, 1.0); ciel.light_energy = 1.0; ciel.light_specular = 0.0; ciel.shadow_enabled = true; ciel.light_cull_mask = 0xFFFFF & ~COUCHE; ciel.position = Vector3(0, 4.0, 0); ciel.rotation.x = -PI / 2; add_child(ciel)
	for q in [[Vector3(0, 2.6, 6.4), 1.1, Color(1.0, 0.66, 0.34), 9.0, 1], [Vector3(7.6, 2.2, -1.6), 0.9, Color(0.58, 0.66, 1.0), 10.0, 0], [Vector3(-6.8, 2.4, 0.3), 1.0, Color(0.92, 0.96, 1.0), 10.0, 0], [Vector3(0.0, 1.9, -6.6), 0.55, Color(0.94, 0.97, 1.0), 9.0, 0], [Vector3(-7.2, 3.9, 0.3), 1.6, Color(0.95, 0.98, 1.0), 7.0, 0], [Vector3(7.0, 4.0, 0.4), 1.4, Color(0.95, 0.98, 1.0), 6.0, 0]]:
		var o := OmniLight3D.new(); o.position = q[0]; o.omni_range = q[3]; o.omni_attenuation = 1.0; o.light_color = q[2]; o.light_specular = 0.15; o.shadow_enabled = false; o.light_cull_mask = 0xFFFFF & ~COUCHE; add_child(o); appoints.append([o, q[1] * 1.9, q[4]])
## f : lumiere blanche, c : lumiere chaude, 0 a 1
func dose(f: float, c: float) -> void:
	if is_equal_approx(f, kf) and is_equal_approx(c, kc): return
	kf = f; kc = c
	for m: ShaderMaterial in doses: m.set_shader_parameter("kf", f); m.set_shader_parameter("kc", c)
	for q in lueurs: q[0].set_shader_parameter("lueur", q[1] * ([f, c, 1.0][q[2]] as float))
	ciel.light_energy = CIEL * f; for q in appoints: q[0].light_energy = q[1] * ([f, c][q[2]] as float)
const CIEL := 5.6
