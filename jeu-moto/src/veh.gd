class_name Veh
## Vehicules reels : charge les modeles prepares par tools/veh.py et leur donne leurs matieres.
const DIR := "res://models/"
const FILE := {gend = "gclass"}      # la gendarmerie roule en Classe G
## gyrophares : demi-ecart, hauteur, position z
const BEACON := {police = Vector3(0.46, 1.92, 0.05), patrol = Vector3(0.42, 2.07, -0.02), gend = Vector3(0.48, 2.06, -0.05), ambu = Vector3(0.52, 2.70, -0.35), bri = Vector3(0.40, 2.06, -0.35), pcv1 = Vector3(0.0, 2.62, -0.65), pcv5 = Vector3(0.50, 2.13, -0.55)}
## avant : z des phares ; longueur ; portee des roues
const INFO := {
	logan = {L = 4.35, zf = -1.37, zr = 1.30, r = 0.33, hw = 0.86, seat = Vector3(-0.36, 0.59, -0.02), sc = 0.93}, symbol = {L = 4.35, zf = -1.36, zr = 1.31, r = 0.31, hw = 0.86, seat = Vector3(-0.36, 0.64, -0.06), sc = 0.84}, golf4 = {L = 4.15, zf = -1.21, zr = 1.30, r = 0.30, hw = 0.84, seat = Vector3(-0.36, 0.47, 0.02), sc = 0.90}, rv = {L = 4.64, zf = -1.44, zr = 1.24, r = 0.33, hw = 0.90, seat = Vector3(-0.36, 0.51, 0.03), sc = 0.97},
	sav = {L = 4.47, zf = -1.41, zr = 1.32, r = 0.30, hw = 0.86, seat = Vector3(-0.36, 0.52, 0.05), sc = 0.96}, skoda = {L = 4.36, zf = -1.29, zr = 1.35, r = 0.32, hw = 0.90, seat = Vector3(-0.36, 0.51, 0.03), sc = 0.97}, police = {L = 4.76, zf = -1.62, zr = 1.59, r = 0.34, hw = 0.95, seat = Vector3(-0.36, 0.92, -0.33), sc = 0.93}, ambu = {L = 5.95, zf = -1.93, zr = 1.74, r = 0.36, hw = 1.02, seat = Vector3(-0.45, 1.21, -0.90), sc = 1.00},
	bri = {L = 4.87, zf = -1.52, zr = 1.39, r = 0.41, hw = 1.0}, patrol = {L = 5.05, zf = -1.58, zr = 1.37, r = 0.41, hw = 0.98, seat = Vector3(-0.36, 0.85, -0.03), sc = 1.00}, gend = {L = 4.87, zf = -1.54, zr = 1.41, r = 0.41, hw = 1.00, seat = Vector3(-0.36, 1.04, 0.02), sc = 1.00},
	vanhool = {L = 11.9, zf = -3.14, zr = 2.34, r = 0.47, hw = 1.27, seat = Vector3(-0.62, 1.47, -4.60), sc = 1.00}, toyota = {L = 7.0, zf = -2.29, zr = 1.61, r = 0.38, hw = 1.05, seat = Vector3(-0.55, 1.15, -2.25), sc = 1.00},
	pic = {L = 3.67, zf = -1.15, zr = 1.30, r = 0.29, hw = 0.81, seat = Vector3(-0.34, 0.57, 0.13), sc = 0.90},
	sport = {L = 4.66, zf = -1.39, zr = 1.37, r = 0.36, hw = 0.95, seat = Vector3(-0.36, 0.67, 0.00), sc = 0.98},
	rs5 = {L = 4.78, zf = -1.49, zr = 1.36, r = 0.34, hw = 0.94, seat = Vector3(-0.36, 0.51, -0.03), sc = 0.89},
	golf2 = {L = 3.985, zf = -1.19, zr = 1.28, r = 0.29, hw = 0.84, seat = Vector3(-0.34, 0.52, 0.02), sc = 0.90},
	golfr = {L = 4.29, zf = -1.26, zr = 1.37, r = 0.33, hw = 0.88, seat = Vector3(-0.36, 0.51, 0.12), sc = 0.94},
	jet84 = {L = 4.385, zf = -1.37, zr = 1.16, r = 0.28, hw = 0.85, seat = Vector3(-0.36, 0.55, -0.07), sc = 0.84},
	jetgli = {L = 4.74, zf = -1.45, zr = 1.22, r = 0.33, hw = 0.88, seat = Vector3(-0.36, 0.51, 0.02), sc = 0.93},
	passat = {L = 4.99, zf = -1.54, zr = 1.33, r = 0.36, hw = 0.92, seat = Vector3(-0.36, 0.55, -0.02), sc = 0.94},
	tig = {L = 4.54, zf = -1.35, zr = 1.36, r = 0.35, hw = 0.89, seat = Vector3(-0.36, 0.65, 0.02), sc = 0.92},
	may = {L = 5.47, zf = -1.87, zr = 1.54, r = 0.36, hw = 0.99, seat = Vector3(-0.36, 0.67, -0.22), sc = 0.84},
	expert = {L = 4.96, zf = -1.57, zr = 1.71, r = 0.34, hw = 0.94, seat = Vector3(-0.42, 0.82, -0.38), sc = 1.00},
	j5 = {L = 4.76, zf = -1.57, zr = 1.28, r = 0.32, hw = 0.98, seat = Vector3(-0.45, 1.02, -0.72), sc = 1.00},
	dyna = {L = 6.0, zf = -1.79, zr = 1.78, r = 0.37, hw = 1.03, seat = Vector3(-0.48, 1.17, -1.87), sc = 1.00},
	renc = {L = 9.5, zf = -3.35, zr = 1.66, r = 0.45, hw = 1.25, seat = Vector3(-0.62, 1.67, -3.62), sc = 1.00},
	pcv1 = {L = 5.97, zf = -2.08, zr = 2.00, r = 0.40, hw = 1.01, seat = Vector3(-0.36, 0.97, -0.06), sc = 1.00},
	pcv5 = {L = 4.87, zf = -1.52, zr = 1.39, r = 0.41, hw = 1.01, seat = Vector3(-0.36, 0.97, 0.05), sc = 1.00},
	tipo = {L = 4.53, zf = -1.38, zr = 1.25, r = 0.32, hw = 0.88, seat = Vector3(-0.36, 0.62, -0.07), sc = 0.87},
	p3008 = {L = 4.45, zf = -1.29, zr = 1.38, r = 0.37, hw = 0.92, seat = Vector3(-0.36, 0.73, 0.08), sc = 0.89},
	p106 = {L = 3.68, zf = -1.12, zr = 1.26, r = 0.27, hw = 0.81, seat = Vector3(-0.32, 0.49, 0.05), sc = 0.84},
	p208 = {L = 4.055, zf = -1.20, zr = 1.35, r = 0.31, hw = 0.86, seat = Vector3(-0.36, 0.59, 0.10), sc = 0.83},
	clio5 = {L = 4.05, zf = -1.20, zr = 1.37, r = 0.31, hw = 0.86, seat = Vector3(-0.36, 0.59, 0.08), sc = 0.82},
	superb = {L = 4.86, zf = -1.53, zr = 1.32, r = 0.33, hw = 0.92, seat = Vector3(-0.36, 0.65, -0.05), sc = 0.83},
	fabia = {L = 4.11, zf = -1.24, zr = 1.31, r = 0.31, hw = 0.87, seat = Vector3(-0.36, 0.57, 0.14), sc = 0.82},
	cliors = {L = 4.09, zf = -1.18, zr = 1.41, r = 0.32, hw = 0.86, seat = Vector3(-0.36, 0.61, 0.18), sc = 0.83},
	symb2 = {L = 4.17, zf = -1.34, zr = 1.11, r = 0.29, hw = 0.86, seat = Vector3(-0.36, 0.57, 0.00), sc = 0.84},
	m800 = {L = 3.335, zf = -1.10, zr = 1.07, r = 0.25, hw = 0.68, seat = Vector3(0.33, 0.60, 0.05), sc = 0.82},
	gclass = {L = 4.87, zf = -1.54, zr = 1.41, r = 0.41, hw = 1.00, seat = Vector3(-0.36, 1.04, 0.02), sc = 1.00},
	coaster = {L = 7.1, zf = -2.34, zr = 1.57, r = 0.38, hw = 1.12, seat = Vector3(-0.55, 1.17, -2.25), sc = 1.00},
	scania = {L = 13.7, zf = -4.23, zr = 3.60, r = 0.48, hw = 1.25, seat = Vector3(-0.62, 1.47, -5.50), sc = 1.00},
	tract = {L = 6.35, zf = -1.75, zr = 1.98, r = 0.46, hw = 1.25, seat = Vector3(-0.62, 1.74, -2.10), sc = 1.00},
	trailer = {L = 12.4, zf = -5.00, zr = 3.16, r = 0.53, hw = 1.28}}
## hauteur des phares et des feux arriere quand le modele sort de l'ordinaire
const LAMPE := {gend = Vector2(1.00, 0.80), gclass = Vector2(1.00, 0.80), pcv1 = Vector2(1.00, 0.90), pcv5 = Vector2(1.00, 0.80), scania = Vector2(0.78, 0.95), coaster = Vector2(0.86, 0.80), tract = Vector2(0.72, 0.70), trailer = Vector2(0.80, 0.92), m800 = Vector2(0.66, 0.80), symb2 = Vector2(0.64, 0.80), may = Vector2(0.66, 0.80)}
## attelage : recul du pivot derriere le centre du tracteur
const PIVOT := 1.35
## rugosite des textures secondaires (sans vernis)
const ROUGH := {jet84_t4 = 0.45, pic_t30 = 0.5, passat_t6 = 0.75, renc_t20 = 0.35, logan_t4 = 0.8, golf4_t0 = 0.5, golf4_t1 = 0.35, golf4_t2 = 0.15, golf4_t3 = 0.85, golf4_t5 = 0.5, golf4_t6 = 0.4, golf4_t8 = 0.7, police_t0 = 0.6, police_t4 = 0.8, police_t9 = 0.85, vanhool_t2 = 0.3, plate = 0.4,
	superb_t1 = 0.85, superb_t2 = 0.4, superb_t6 = 0.15, fabia_t111 = 0.3, cliors_t108 = 0.3, cliors_t115 = 0.3, cliors_t11 = 0.85, symb2_t0 = 0.5, m800_t22 = 0.2, m800_t24 = 0.5, coaster_t2 = 0.4, coaster_t3 = 0.3, coaster_t4 = 0.3, coaster_t5 = 0.4, coaster_t6 = 0.12, coaster_t7 = 0.2, scania_t12 = 0.15, scania_t17 = 0.35, scania_t38 = 0.35, scania_t9 = 0.8, trailer_t0 = 0.55, trailer_t1 = 0.35, trailer_t2 = 0.5, trailer_t3 = 0.35, tract_t20 = 0.35}
static var _m := {}
static func mat(nm: String, veh: String) -> Material:
	var k := nm if nm in ["op", "pt", "gl", "plate"] else veh + "_" + nm
	if _m.has(k): return _m[k]
	if not nm in ["op", "pt", "gl", "plate"] and FILE.has(veh) and not ResourceLoader.exists(DIR + "tex/%s.png" % k): _m[k] = mat(nm, FILE[veh]); return _m[k]
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/veh_%s.gdshader" % (nm if nm in ["op", "pt", "gl"] else "tx"))
	if not nm in ["op", "pt", "gl"]:
		m.set_shader_parameter("tex", load(DIR + "tex/%s.png" % k)); m.set_shader_parameter("rough", ROUGH.get(k, 0.26)); m.set_shader_parameter("gloss", 0.0 if ROUGH.has(k) else 1.0)
		if k == "logan_t0": m.set_shader_parameter("rmt", load(DIR + "tex/logan_t0_m.png")); m.set_shader_parameter("nrm", load(DIR + "tex/logan_t0_n.png")); m.set_shader_parameter("use_m", 1.0); m.set_shader_parameter("use_n", 1.0); m.set_shader_parameter("gloss", 0.0)
		if nm.length() > 3 and nm != "plate": m.set_shader_parameter("sigle", 1.0)      # sigles et ecritures decoupes par la transparence (t108, t111...)
		if k == "bri_t0": m.set_shader_parameter("cadre", Vector4(0.38073, 0.37037, 0.60521, 0.58796))
		if k == "vanhool_t2": m.set_shader_parameter("glow", 1.0)
	_m[k] = m; return m
## porte du conducteur des voitures de police : charniere, longueur, poignee (repere de la voiture), siege
const PORTE := {police = {ch = Vector3(-0.90, 0, -1.142), L = 1.03, poi = Vector3(-0.955, 1.03, -0.27), seat = Vector3(-0.36, 0.92, -0.33)}, patrol = {ch = Vector3(-0.93, 0, -0.928), L = 1.16, poi = Vector3(-0.985, 1.06, 0.08), seat = Vector3(-0.36, 0.85, -0.03)}, gclass = {ch = Vector3(-0.89, 0, -0.822), L = 1.0, poi = Vector3(-0.945, 1.08, 0.04), seat = Vector3(-0.36, 1.04, 0.02)}, bri = {ch = Vector3(-0.90, 0, -0.835), L = 0.99, poi = Vector3(-0.945, 1.0, 0.03), seat = Vector3(-0.36, 0.86, -0.05)}}
static func porte(veh: String) -> Dictionary: return PORTE.get(FILE.get(veh, veh), {})
## separe un modele en caisse et porte ; la porte est ramenee a sa charniere
static func deux(m: ArrayMesh, ch: Vector3) -> Array:
	var pt: PackedInt32Array = m.get_meta("porte", PackedInt32Array()); if pt.is_empty(): return []
	var o := [ArrayMesh.new(), ArrayMesh.new()]
	for i in m.get_surface_count():
		var k := 1 if pt.has(i) else 0; var a := m.surface_get_arrays(i)
		if k == 1:
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for j in v.size(): v[j] -= ch
			a[Mesh.ARRAY_VERTEX] = v
		(o[k] as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); (o[k] as ArrayMesh).surface_set_material(o[k].get_surface_count() - 1, m.surface_get_material(i))
	return o
static func mesh(veh: String, lod: int) -> ArrayMesh:
	var f := DIR + "%s_%d.glb" % [FILE.get(veh, veh), lod]; if lod == 0 and not ResourceLoader.exists(f): f = DIR + "%s_1.glb" % FILE.get(veh, veh)      # site : version moyenne
	if lod == 1 and not ResourceLoader.exists(f): f = DIR + "%s_2.glb" % FILE.get(veh, veh)      # site sur telephone : version legere seulement
	var sc: Node = (load(f) as PackedScene).instantiate(); var src: Mesh
	for n in [sc] + sc.find_children("*", "MeshInstance3D", true, false): if n is MeshInstance3D: src = n.mesh; break
	var o: ArrayMesh = src.duplicate()
	var pt := PackedInt32Array()      # surfaces de la porte du conducteur (tools/pc/portes.py)
	for i in o.get_surface_count():
		var nm: String = src.surface_get_material(i).resource_name; if nm.ends_with("@p"): pt.append(i); nm = nm.trim_suffix("@p")
		o.surface_set_material(i, mat(nm, veh))
	if not pt.is_empty(): o.set_meta("porte", pt)
	sc.free(); return o
