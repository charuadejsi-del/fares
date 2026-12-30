class_name Veh
## Vehicules reels : charge les modeles prepares par tools/veh.py et leur donne leurs matieres.
const DIR := "res://models/"
const FILE := {gend = "patrol"}      # meme modele, autre livree
## gyrophares : demi-ecart, hauteur, position z
const BEACON := {police = Vector3(0.46, 1.92, 0.05), patrol = Vector3(0.42, 2.07, -0.02), gend = Vector3(0.42, 2.07, -0.02), ambu = Vector3(0.52, 2.70, -0.35), bri = Vector3(0.40, 2.06, -0.35)}
## avant : z des phares ; longueur ; portee des roues
const INFO := {
	logan = {L = 4.35, r = 0.33, hw = 0.86}, symbol = {L = 4.35, r = 0.31, hw = 0.86}, golf4 = {L = 4.15, r = 0.30, hw = 0.84}, rv = {L = 4.64, r = 0.33, hw = 0.90},
	sav = {L = 4.47, r = 0.30, hw = 0.86}, skoda = {L = 4.36, r = 0.32, hw = 0.90}, police = {L = 4.76, r = 0.34, hw = 0.95}, ambu = {L = 5.95, r = 0.36, hw = 1.02},
	bri = {L = 4.87, r = 0.41, hw = 1.0}, patrol = {L = 5.05, r = 0.41, hw = 0.98}, gend = {L = 5.05, r = 0.41, hw = 0.98},
	vanhool = {L = 11.9, r = 0.47, hw = 1.27}, toyota = {L = 7.0, r = 0.38, hw = 1.05}}
## rugosite des textures secondaires (sans vernis)
const ROUGH := {logan_t4 = 0.8, golf4_t0 = 0.5, golf4_t1 = 0.35, golf4_t2 = 0.15, golf4_t3 = 0.85, golf4_t5 = 0.5, golf4_t6 = 0.4, golf4_t8 = 0.7, police_t0 = 0.6, police_t4 = 0.8, police_t9 = 0.85, vanhool_t2 = 0.3, plate = 0.4}
static var _m := {}
static func mat(nm: String, veh: String) -> Material:
	var k := nm if nm in ["op", "pt", "gl", "plate"] else veh + "_" + nm
	if _m.has(k): return _m[k]
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/veh_%s.gdshader" % (nm if nm in ["op", "pt", "gl"] else "tx"))
	if not nm in ["op", "pt", "gl"]:
		m.set_shader_parameter("tex", load(DIR + "tex/%s.png" % k)); m.set_shader_parameter("rough", ROUGH.get(k, 0.26)); m.set_shader_parameter("gloss", 0.0 if ROUGH.has(k) else 1.0)
		if k == "logan_t0": m.set_shader_parameter("rmt", load(DIR + "tex/logan_t0_m.png")); m.set_shader_parameter("nrm", load(DIR + "tex/logan_t0_n.png")); m.set_shader_parameter("use_m", 1.0); m.set_shader_parameter("use_n", 1.0); m.set_shader_parameter("gloss", 0.0)
		if k == "bri_t0": m.set_shader_parameter("cadre", Vector4(0.38073, 0.37037, 0.60521, 0.58796))
		if k == "vanhool_t2": m.set_shader_parameter("glow", 1.0)
	_m[k] = m; return m
static func mesh(veh: String, lod: int) -> ArrayMesh:
	var sc: Node = (load(DIR + "%s_%d.glb" % [FILE.get(veh, veh), lod]) as PackedScene).instantiate(); var src: Mesh
	for n in [sc] + sc.find_children("*", "MeshInstance3D", true, false): if n is MeshInstance3D: src = n.mesh; break
	var o: ArrayMesh = src.duplicate()
	for i in o.get_surface_count(): o.surface_set_material(i, mat(src.surface_get_material(i).resource_name, veh))
	sc.free(); return o
