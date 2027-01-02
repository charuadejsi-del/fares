class_name Auto
extends RefCounted
## Voiture du joueur. Elle prend la place de la moto dans l'objet Bike : radars, police, pompe, atelier et carte la suivent sans changement.
## Physique : modele a deux essieux (derive des pneus, transfert de charge, cercle d'adherence), resolu quatre fois par image ; caisse sur ressorts ; chocs avec la vraie boite de la voiture.
## Rendu : le modele et le shader de la circulation (roues, braquage, roulis, tole froissee) avec une seule instance.

## av : part du poids sur l'avant ; tr : roues motrices ; mu : gomme ; sou : souplesse des ressorts ; esp : correction de lacet ; voix : sons moteur
const AUTOS := {
	golf2 = {nom = "VW GOLF 2", vmax = 48.6, m = 1000.0, h = 0.53, f = 4300.0, p = 68000.0, av = 0.61, tr = "av", mu = 0.96, sou = 1.20, esp = 2.1, voix = "a4", res = 55.0, conso = 8.4,
		paints = [Color(0.42, 0.012, 0.016), Color(0.012, 0.012, 0.014), Color(0.74, 0.74, 0.72), Color(0.015, 0.06, 0.26), Color(0.20, 0.21, 0.23)]},
	symbol = {nom = "RENAULT SYMBOL", vmax = 47.2, m = 1090.0, h = 0.55, f = 4200.0, p = 64000.0, av = 0.60, tr = "av", mu = 0.96, sou = 1.10, esp = 2.2, voix = "a4", res = 50.0, conso = 7.0,
		paints = [Color(0.74, 0.74, 0.72), Color(0.46, 0.47, 0.49), Color(0.10, 0.11, 0.12), Color(0.012, 0.012, 0.014), Color(0.26, 0.015, 0.02)]},
	clio5 = {nom = "RENAULT CLIO 5", vmax = 52.0, m = 1180.0, h = 0.54, f = 4900.0, p = 78000.0, av = 0.61, tr = "av", mu = 1.02, sou = 0.92, esp = 2.4, voix = "a3", turbo = 0.14, res = 42.0, conso = 6.2,
		paints = [Color(0.55, 0.20, 0.010), Color(0.30, 0.012, 0.010), Color(0.74, 0.74, 0.72), Color(0.012, 0.012, 0.014), Color(0.02, 0.10, 0.32)]},
	p208 = {nom = "PEUGEOT 208", vmax = 52.8, m = 1165.0, h = 0.54, f = 4900.0, p = 79000.0, av = 0.61, tr = "av", mu = 1.02, sou = 0.90, esp = 2.4, voix = "a3", turbo = 0.14, res = 44.0, conso = 6.0,
		paints = [Color(0.55, 0.33, 0.012), Color(0.012, 0.09, 0.34), Color(0.74, 0.74, 0.72), Color(0.012, 0.012, 0.014), Color(0.36, 0.012, 0.02)]},
	golfr = {nom = "VW GOLF R", vmax = 69.4, m = 1530.0, h = 0.52, f = 9800.0, p = 235000.0, av = 0.58, tr = "4x4", mu = 1.14, sou = 0.80, esp = 1.8, voix = "a4t", turbo = 0.20, res = 55.0, conso = 9.8,
		paints = [Color(0.012, 0.07, 0.42), Color(0.74, 0.74, 0.72), Color(0.012, 0.012, 0.014), Color(0.16, 0.17, 0.18)]},
	rs5 = {nom = "AUDI RS5", vmax = 69.4, m = 1790.0, h = 0.50, f = 12600.0, p = 331000.0, av = 0.56, tr = "4x4", mu = 1.20, sou = 0.74, esp = 1.5, voix = "v6", turbo = 0.16, res = 58.0, conso = 12.2,
		paints = [Color(0.36, 0.010, 0.014), Color(0.10, 0.11, 0.115), Color(0.012, 0.012, 0.014), Color(0.74, 0.74, 0.72), Color(0.012, 0.16, 0.10)]}}
const ORDRE := ["rs5", "golfr", "p208", "clio5", "symbol", "golf2"]
const COURT := {golf2 = "GOLF 2", symbol = "SYMBOL", clio5 = "CLIO 5", p208 = "208", golfr = "GOLF R", rs5 = "RS5"}
## pieces qui existent sur une voiture (degats.gd), et leurs noms
const PIECES := {opt_g = "الفار اليسار", opt_d = "الفار اليمين", nez = "الباركشوك والكابو", arriere = "الباركشوك اللوراني", coque_g = "البيبان اليسار", coque_d = "البيبان اليمين", feu = "الأضواء اللورانية", jante_av = "الجنط القدامي", jante_ar = "الجنط اللوراني", fourche = "التعليق والديريكسيون", moteur = "الموتور"}
## resistance d'une voiture, en m/s de choc : debut des degats, piece detruite. Le moteur, derriere la traverse et le radiateur, ne souffre que d'un choc frontal violent
const SEUIL := {opt_g = [5.5, 13.0], opt_d = [5.5, 13.0], nez = [3.5, 21.0], arriere = [3.5, 21.0], coque_g = [3.5, 20.0], coque_d = [3.5, 20.0], feu = [5.5, 13.0], jante_av = [9.0, 24.0], jante_ar = [9.0, 24.0], fourche = [9.5, 25.0], moteur = [11.0, 25.0]}
const LIEN := {jante_av = [["fourche", 0.80]], nez = [["moteur", 0.55], ["fourche", 0.35]], opt_g = [["fourche", 0.30]], opt_d = [["fourche", 0.30]]}
static func dispo(k: String) -> bool:      # PC : les six ; site et telephone : celles dont le modele moyen ou leger est dans le paquet
	return AUTOS.has(k) and (ResourceLoader.exists("res://models/%s_0.glb" % k) if Gfx.PC else not k in ["golfr", "rs5"] and (ResourceLoader.exists("res://models/%s_1.glb" % k) or ResourceLoader.exists("res://models/%s_2.glb" % k)))
static func premiere() -> String:
	for k in ORDRE: if dispo(k): return k
	return ""

var b: Bike; var k := ""; var D: Dictionary; var I: Dictionary; var hl := 2.1; var hw := 0.86; var voie := 0.74
var mm: MultiMesh; var halo: MultiMesh; var ms: MultiMesh; var mv: MultiMesh      # voiture, halos des feux, ombre, volant
var hd := {}; var roue_v: Node3D; var axe_v := Vector3.BACK; var cen_v := Vector3.ZERO
var rate := 0.0; var iz := 1500.0      # lacet (rad/s, positif a droite), inertie
var ar := false; var ar_t := 0.0; var hb := 0.0; var fy_ := 0.0; var fr_ := 0.0; var gl := 0.0      # marche arriere, frein a main, glisse de l'arriere (monte et retombe en douceur)
var dv := 0.0; var dive := 0.0; var rv := 0.0; var rl := 0.0; var hv := 0.0; var hz := 0.0      # caisse sur ses ressorts
var sol := PackedFloat32Array([0, 0, 0, 0]); var roul := 0.0; var braq := 0.0; var ang := 0.0; var dg := 0; var clig := 0
var souffle := 0.0; var passe := 0.0; var rap := 1      # coupure au passage de rapport
var volant := 0.0; var ray_v := 0.178; var regard := 0.0; var vers_d := 0.0
var dedans := false      # camera a la place du conducteur : sa tete n'est pas dessinee
var vitre := 0.0; var vitre_but := 0.0; var vitre_t := 0.0; var cote_v := -1.0      # vitre du conducteur : 0 fermee, 1 baissee

func _init(moto: Bike, nom: String) -> void:
	b = moto; k = nom; D = AUTOS[k]; I = Veh.INFO[k]; hl = I.L * 0.5; hw = I.hw; voie = hw - 0.13
	b.VMAX = D.vmax; b.M = D.m; b.H = D.h; b.EMP = I.zr - I.zf; b.FMAX = D.f; b.PMAX = D.p; b.FZ = I.zf; b.RZ = I.zr; b.FR = I.r; b.RR = I.r
	b.drag = (D.p / D.vmax - 0.012 * D.m * Bike.G) / (D.vmax * D.vmax); iz = D.m * (I.L * I.L + 4.0 * hw * hw) / 12.0 * 1.05

## --- modele haute definition (tools/pc/heros.py) : sigles, cadrans, disques, optiques et habitacle d'origine ---
static var _hd := {}; static var _mh := {}
static func fiche(veh: String) -> Dictionary:
	if _hd.is_empty(): var j = JSON.parse_string(FileAccess.get_file_as_string("res://carte/heros.json")); _hd = j if j is Dictionary else {vide = 1}
	return _hd.get(veh, {})
static func matiere(nm: String, veh: String) -> Material:
	if nm == "plate": return Veh.mat(nm, veh)
	if nm[0] == "i" and nm.substr(1).is_valid_int(): return _mat_cabine(nm, veh)
	var q := nm if nm in ["op", "pt", "gl"] else veh + nm; if _mh.has(q): return _mh[q]
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/auto_%s.gdshader" % (nm if nm in ["op", "pt", "gl"] else "tx"))
	if nm[0] == "h":
		var i := nm.substr(1); var F := fiche(veh); var g: String = F.tex.get(i, "std"); var p := "res://models/tex/h_pneu" if g == "gomme" else "res://models/tex/h_%s_%s" % [veh, i]; m.set_shader_parameter("tex", load(p + ".png")); m.set_shader_parameter("genre", ["std", "cut", "emi", "gomme", "feu", "pneu", "roue"].find(g))
		if F.nrm.has(float(i)): m.set_shader_parameter("nrm", load(p + "_n.png")); m.set_shader_parameter("use_n", 1.0)
	_mh[q] = m; return m
## habitacles greffes : matieres decrites dans carte/habitacles.json (tools/pc/greffe.py)
static var _hab = null
static func cabine(veh: String) -> Dictionary:
	if _hab == null: _hab = {}; var t := FileAccess.get_file_as_string("res://carte/habitacles.json"); if t != "": _hab = JSON.parse_string(t)
	return _hab.get(veh, {}) if NEUF and Gfx.PC else {}
static func _mat_cabine(nm: String, veh: String) -> Material:
	var q := "cab_" + veh + nm; if _mh.has(q): return _mh[q]
	var e: Dictionary = cabine(veh).get("mat", {}).get(nm, {}); var m := ShaderMaterial.new(); m.shader = load("res://shaders/habitacle.gdshader"); var c: Array = e.get("c", [0.1, 0.1, 0.1]); m.set_shader_parameter("c", Vector3(c[0], c[1], c[2]))
	for p in ["ro", "me", "cut", "lum", "grain", "rmin"]: if e.has(p): m.set_shader_parameter(p, float(e[p]))
	for p in ["tc", "tn", "tr", "tm"]: if e.has(p): m.set_shader_parameter(p, load("res://models/tex/%s.png" % e[p]))
	if e.has("tn"): m.set_shader_parameter("rel", float(e.get("rel", 1.0)))
	_mh[q] = m; return m
static func modele(f: String, veh: String) -> ArrayMesh:
	var sc: Node = (load(f) as PackedScene).instantiate(); var src: Mesh
	for n in [sc] + sc.find_children("*", "MeshInstance3D", true, false): if n is MeshInstance3D: src = n.mesh; break
	var o: ArrayMesh = src.duplicate(); for i in o.get_surface_count(): o.surface_set_material(i, matiere(src.surface_get_material(i).resource_name, veh))
	sc.free(); return o
static func instance(m: Mesh, parent: Node3D, ombre := true) -> MultiMesh:
	var q := MultiMesh.new(); q.transform_format = MultiMesh.TRANSFORM_3D; q.use_custom_data = true; q.mesh = m; q.instance_count = 1; q.set_instance_transform(0, Transform3D.IDENTITY)
	var mi := MultiMeshInstance3D.new(); mi.multimesh = q; mi.custom_aabb = AABB(Vector3(-4, -1, -14), Vector3(8, 5, 20)); mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if not ombre: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi); return q
func construit() -> void:
	var f := "res://models/h_%s.glb" % k; hd = {}; mv = null; ms = null
	if Gfx.PC and ResourceLoader.exists(f):
		hd = fiche(k); var cab := cabine(k); if cab.has("volant"): hd = hd.duplicate(); hd.volant = cab.volant; hd.axe = cab.axe
		mm = instance(modele(f, k), b.root, false); ms = instance(Veh.mesh(k, 1), b.root); (b.root.get_child(b.root.get_child_count() - 1) as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY      # l'ombre vient du modele moyen
		if ResourceLoader.exists("res://models/hv_%s.glb" % k) and hd.get("volant", []).size() == 3: roue_v = Node3D.new(); b.chassis.add_child(roue_v); mv = instance(modele("res://models/hv_%s.glb" % k, k), roue_v, false); axe_v = Vector3(hd.axe[0], hd.axe[1], hd.axe[2]).normalized(); cen_v = Vector3(hd.volant[0], hd.volant[1], hd.volant[2]); roue_v.position = cen_v; _propre(mv.mesh); ray_v = clampf(mv.mesh.get_aabb().size.x * 0.5 - 0.014, 0.15, 0.21)
		porte_n = null; mpo = null
		if hd.has("porte") and ResourceLoader.exists("res://models/hp_%s.glb" % k): porte_n = Node3D.new(); b.root.add_child(porte_n); mpo = instance(modele("res://models/hp_%s.glb" % k, k), porte_n, false)
	else: mm = instance(Veh.mesh(k, 0), b.root)
	mpl = null; if NEUF and not hd.is_empty(): _habitacle()
	mj = null; if not hd.is_empty(): prepare()
	b.glow_mat = StandardMaterial3D.new(); b.box_case = Node3D.new(); b.box_case.position = Vector3(0, 0.9, hl - 0.4); b.chassis.add_child(b.box_case); b.couv = Node3D.new(); b.box_case.add_child(b.couv); b.box_case.visible = false
	if not b.nu:
		var L := SpotLight3D.new(); L.position = Vector3(0, 0.70, -hl - 0.16); L.rotation.x = -0.075; L.spot_range = 78.0; L.spot_angle = 40.0; L.spot_attenuation = 0.9; L.light_energy = 0.0; L.light_color = Color(1, 0.95, 0.86); L.shadow_enabled = Gfx.PC; b.chassis.add_child(L); b.head_light = L
		if b.life != null: halo = instance(_halos(), b.root, false)
		b._rider(); (b.rider as Rider).helmet.visible = false; b.rider.scale = Vector3.ONE * float(I.sc)
		for n in b.rider.find_children("*", "GeometryInstance3D", true, false): n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tab = null
	if not b.nu and not hd.is_empty() and b.life != null: tab = Tableau.new(self); b.chassis.add_child(tab); for n in tab.find_children("*", "GeometryInstance3D", true, false): n.layers = Reflets.COUCHE
	if not b.nu and not hd.is_empty(): _pose_balais()
	if not hd.is_empty(): _bord_vitre()
	am = []; if Gfx.PC and not hd.is_empty(): _amortisseurs()
	mir = null; if not b.nu and hd.has("retro") and b.life != null and Gfx.PC and RenderingServer.get_current_rendering_method() == "forward_plus": mir = Miroirs.new(self); b.chassis.add_child(mir)
	crasse_v = -1.0
	gaz_.clear(); if not b.nu and not b.sans_fx and b.deg != null and b.life != null: _pots()
	code()
func _propre(m: Mesh) -> void:      # le volant a ses propres matieres : la poussiere du dehors ne s'y pose pas
	for i in m.get_surface_count(): var q := m.surface_get_material(i).duplicate() as ShaderMaterial; if q != null: q.set_shader_parameter("crasse", 0.0); (m as ArrayMesh).surface_set_material(i, q)
## preparation choisie au garage (perso.gd) : jantes et echappement dans un seul maillage, le reste par les matieres
var mj: MultiMesh = null; var bas := 0.0
func prepare() -> void:
	if mj != null:
		for n in b.root.get_children(): if n is MultiMeshInstance3D and n.multimesh == mj: n.queue_free()
	mj = null; var m := Perso.maillage(k); if m != null: mj = instance(m, b.root, false)
	var j: bool = Perso.lit(k, "j") > 0 and mj != null; var e: bool = Perso.lit(k, "p") > 0 and mj != null and Perso.SORTIES[k][2] > 0.5; var S: Array = Perso.SORTIES.get(k, [Vector3.ZERO, Vector3.ZERO, 0.0]); var F: Array = Perso.FINIS[clampi(Perso.lit(k, "f"), 0, Perso.FINIS.size() - 1)] if (Perso.C.get(k, {}) as Dictionary).has("f") else ["", 1.0, 0.0, 0.0]
	for q in _mh:
		if not (q in ["op", "pt", "gl"] or str(q).begins_with(k + "h")) or not _mh[q] is ShaderMaterial: continue
		var w: ShaderMaterial = _mh[q]; w.set_shader_parameter("sans_jante", 1.0 if j else 0.0)
		match str(q):
			"op": w.set_shader_parameter("pot_s", S[2] if e else 0.0); w.set_shader_parameter("pot_a", S[0]); w.set_shader_parameter("pot_b", S[1])
			"gl": w.set_shader_parameter("fume", Perso.VITRES[clampi(Perso.lit(k, "v"), 0, Perso.VITRES.size() - 1)][1])
			"pt": w.set_shader_parameter("flocon", F[1]); w.set_shader_parameter("mate", F[2]); w.set_shader_parameter("nacre", F[3])
	Perso.matiere(k); bas = Perso.HAUTEURS[clampi(Perso.lit(k, "h"), 0, Perso.HAUTEURS.size() - 1)][1]; code(); b.chassis.transform = Transform3D(Basis(Vector3.BACK, rl) * Basis(Vector3.RIGHT, dive), Vector3(0, hz - bas, 0))
## planche de bord, console et garniture de porte redessinees (tools/pc/planches.py) des voitures dont l'interieur d'origine etait nu
var mpl: MultiMesh = null
func _habitacle() -> void:
	if ResourceLoader.exists("res://models/hi_%s.glb" % k): var h := instance(modele("res://models/hi_%s.glb" % k, k), b.chassis, false); _propre(h.mesh); h.set_instance_custom_data(0, Color(0, Life.NEUTRE.x, Life.NEUTRE.y, 0))
	if porte_n != null and ResourceLoader.exists("res://models/hj_%s.glb" % k): mpl = instance(modele("res://models/hj_%s.glb" % k, k), porte_n, false); _propre(mpl.mesh)
## lunette arriere : bord noir et fils du degivrage (carte/vitres.bin), poses derriere le verre et solidaires de la caisse
static var _bv := {}
static func bord_vitre(veh: String) -> ArrayMesh:
	if _bv.is_empty():
		_bv.vide = null; var f := FileAccess.open("res://carte/vitres.bin", FileAccess.READ)
		if f != null and f.get_buffer(4).get_string_from_ascii() == "DZVT":
			for q in f.get_32():
				var _l := f.get_32(); var nom := f.get_buffer(8).get_string_from_ascii().strip_edges(); var nv := f.get_32(); var ni := f.get_32(); var V := f.get_buffer(nv * 12).to_vector3_array(); var N := f.get_buffer(nv * 12).to_vector3_array(); var W := f.get_buffer(nv * 12).to_float32_array(); var I := f.get_buffer(ni * 12).to_int32_array()
				var u := PackedVector2Array(); var u2 := PackedVector2Array(); for i in nv: u.append(Vector2(W[i * 3], W[i * 3 + 1])); u2.append(Vector2(W[i * 3 + 2], 0.0))
				var A := []; A.resize(Mesh.ARRAY_MAX); A[Mesh.ARRAY_VERTEX] = V; A[Mesh.ARRAY_NORMAL] = N; A[Mesh.ARRAY_TEX_UV] = u; A[Mesh.ARRAY_TEX_UV2] = u2; A[Mesh.ARRAY_INDEX] = I; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A)
				var s := ShaderMaterial.new(); s.shader = load("res://shaders/bord_vitre.gdshader"); m.surface_set_material(0, s); _bv[nom] = m
	return _bv.get(veh)
func _bord_vitre() -> void:
	var m := bord_vitre(k); if m == null: return
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.layers = Reflets.COUCHE; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; b.chassis.add_child(mi)
## ressort et amortisseur de chaque roue, derriere la jante : le bas suit la roue, le haut suit la caisse
var am: Array = []; var deb := PackedFloat32Array([0, 0, 0, 0]); var deb_v := Vector4.ZERO
static var _ressort := {}
static func _mesh_ressort(c: Color) -> ArrayMesh:
	if _ressort.has(c): return _ressort[c]
	var g := Geo.new(); var mt := StandardMaterial3D.new(); mt.vertex_color_use_as_albedo = true; mt.roughness = 0.35; var me := StandardMaterial3D.new(); me.albedo_color = Color(0.62, 0.63, 0.65); me.metallic = 0.95; me.roughness = 0.18
	g.tube(mt, Vector3(0, -0.06, 0), Vector3(0, 0.46, 0), 0.030, 0.030, 12, Color(0.02, 0.02, 0.022)); g.tube(me, Vector3(0, 0.44, 0), Vector3(0, 1.0, 0), 0.011, 0.011, 8, Color.WHITE); g.tube(mt, Vector3(0, 0.20, 0), Vector3(0, 0.225, 0), 0.066, 0.066, 14, Color(0.03, 0.03, 0.032)); g.tube(mt, Vector3(0, 0.965, 0), Vector3(0, 1.0, 0), 0.066, 0.066, 14, Color(0.03, 0.03, 0.032))
	var n := 72; var p0 := Vector3.ZERO
	for i in n + 1:
		var t := float(i) / n; var a := t * TAU * 6.0; var p := Vector3(cos(a) * 0.056, 0.23 + t * 0.73, sin(a) * 0.056); if i > 0: g.tube(mt, p0, p, 0.0075, 0.0075, 6, c, Vector2.ONE, false)
		p0 = p
	_ressort[c] = g.mesh(); return _ressort[c]
func _amortisseurs() -> void:
	var c: Color = {golfr = Color(0.02, 0.10, 0.55), rs5 = Color(0.55, 0.015, 0.015), p208 = Color(0.50, 0.30, 0.01), clio5 = Color(0.50, 0.30, 0.01)}.get(k, Color(0.035, 0.035, 0.038)); var bras := StandardMaterial3D.new(); bras.albedo_color = Color(0.030, 0.030, 0.032); bras.roughness = 0.55
	for z: float in [b.FZ, b.RZ]:
		for x: float in [-1.0, 1.0]:
			var r := MeshInstance3D.new(); r.mesh = _mesh_ressort(c); r.layers = Reflets.COUCHE; r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; b.root.add_child(r); var w := MeshInstance3D.new(); var q := CylinderMesh.new(); q.top_radius = 0.020; q.bottom_radius = 0.026; q.height = 1.0; q.radial_segments = 8; w.mesh = q; w.material_override = bras; w.layers = Reflets.COUCHE; w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; b.root.add_child(w); am.append([r, w, x, z])
func _pose_amort() -> void:      # apres visuel()
	for j in am.size():
		var q: Array = am[j]; var x: float = q[2]; var z: float = q[3]; var rr: float = I.r; var bas := Vector3(x * (voie - 0.175), rr + 0.02 + deb[j], z + (0.03 if z > 0.0 else 0.0)); var haut: Vector3 = b.chassis.transform * Vector3(x * (voie - 0.235), rr + 0.40, z + 0.02); var d := haut - bas; var L := d.length()
		var y := d / L; var xx := y.cross(Vector3.BACK).normalized(); q[0].transform = Transform3D(Basis(xx, d, xx.cross(y)), bas)
		var c0 := Vector3(x * (voie - 0.13), rr - 0.07 + deb[j], z); var c1: Vector3 = b.chassis.transform * Vector3(x * 0.30, rr - 0.04, z + (0.10 if z < 0.0 else -0.16)); var e := c1 - c0; var ly := e.length(); var ey := e / ly; var ex := ey.cross(Vector3.UP).normalized(); q[1].transform = Transform3D(Basis(ex, e, ex.cross(ey)), (c0 + c1) * 0.5)
	var v4 := Vector4(deb[0], deb[1], deb[2], deb[3]); if v4.distance_squared_to(deb_v) > 1e-7: deb_v = v4; for q in _mh: if _mh[q] is ShaderMaterial: _mh[q].set_shader_parameter("roues", v4)
## phares, feux et clignotants de la circulation, sans la nappe de lumiere au sol : le joueur a un vrai projecteur
func _halos() -> ArrayMesh:
	var m: ArrayMesh = b.life.glow_mesh(k, true); var o := ArrayMesh.new()
	for i in m.get_surface_count():
		if b.life.lights.size() > 3 and m.surface_get_material(i) == b.life.lights[3]: continue
		o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(i)); o.surface_set_material(o.get_surface_count() - 1, m.surface_get_material(i))
	return o
## porte du conducteur (tools/pc/porte.py), et son retroviseur ; a : angle d'ouverture
var porte_n: Node3D = null; var mpo: MultiMesh = null; var der := {}
func ouvre_porte(a: float) -> void:
	if porte_n == null: return
	var c: Array = hd.porte.ch; var C := Vector3(c[0], 0, c[2]); var B := Basis(Vector3.UP, -a); porte_n.transform = Transform3D(B, C - B * C)
func peinture() -> Color: var P := Perso.palette(D); return P[int(b.teintes.get(k, 0)) % P.size()]
## etat de la voiture dans la donnee d'instance (meme codage que life.gd, lu par veh.gdshaderinc)
func code() -> void:
	if dedans and plaf == null and not b.nu: plaf = OmniLight3D.new(); plaf.omni_range = 1.7; plaf.omni_attenuation = 0.8; plaf.light_cull_mask = Reflets.COUCHE; plaf.light_specular = 0.25; plaf.light_color = Color(0.94, 0.97, 1.0); plaf.position = oeil() + Vector3(-oeil().x * 0.8, 0.16, -0.05); b.chassis.add_child(plaf)
	if plaf != null: plaf.visible = dedans; _plafonnier()
	_teinte(mm)
	if ms != null: ms.set_instance_custom_data(0, mm.get_instance_custom_data(0))
	if mpo != null: mpo.set_instance_custom_data(0, mm.get_instance_custom_data(0))
	if mj != null: mj.set_instance_custom_data(0, mm.get_instance_custom_data(0))
	if mpl != null: mpl.set_instance_custom_data(0, mm.get_instance_custom_data(0))
	if mv != null: mv.set_instance_custom_data(0, Color(0, Life.NEUTRE.x, Life.NEUTRE.y, 0)); roue_v.basis = Basis(axe_v, -volant)
	var bl := clampf(Time.get_ticks_msec() * 0.00145, 0.0, 1e9); var cl := (0.0 if clig == 0 else -1.0 if clig == 1 else 1.0) if fposmod(bl, 1.0) < 0.55 else 0.0; var fe := 1.0 if b.brk > 0.05 and not ar else 0.0; var ph: float = 1.0 if b.nuit > 0.05 else 0.0
	if not hd.is_empty() and not b.nu and (fe != feu_v.x or ph != feu_v.y or cl != feu_v.z):
		feu_v = Vector3(fe, ph, cl); for q in _mh: if _mh[q] is ShaderMaterial: _mh[q].set_shader_parameter("frein", fe); _mh[q].set_shader_parameter("phare", ph * b.nuit); _mh[q].set_shader_parameter("clign", cl)
	if not hd.is_empty() and not b.nu and vitre != vitre_v: vitre_v = vitre; var gl_ := matiere("gl", k) as ShaderMaterial; gl_.set_shader_parameter("vitre", Vector4(cote_v, I.seat.z - 0.85, I.seat.z + 0.38, vitre))
	if dedans != ded_v and not hd.is_empty() and not b.nu: ded_v = dedans; (matiere("gl", k) as ShaderMaterial).set_shader_parameter("dedans", 1.0 if dedans else 0.0)
	if halo != null: halo.set_instance_custom_data(0, Color(dg, fe, clig if cl != 0.0 else 0, 0.0))
## le jour, la lumiere renvoyee par le toit et les vitres ; la nuit, la lueur du compteur sur les mains et le volant
func _plafonnier() -> void:
	var n := clampf(b.nuit, 0.0, 1.0); var q: Dictionary = Tableau.CPT.get(k, {}); plaf.light_energy = lerpf(1.05, 0.20, n); plaf.omni_range = lerpf(2.4, 1.7, n); plaf.light_color = Color(0.94, 0.97, 1.0).lerp((q.get("t", Color.WHITE) as Color).lerp(Color(0.85, 0.92, 1.0), 0.62), n)
	plaf.position = (oeil() + Vector3(-oeil().x * 0.8, 0.16, -0.05)).lerp(q.get("c", oeil()) + Vector3(0.0, 0.10, 0.26), n)
var ded_v := false; var tab: Tableau = null; var plaf: OmniLight3D = null; var feu_v := Vector3(-1, -1, -1); var vitre_v := -1.0
func _teinte(mm: MultiMesh) -> void:
	var c := peinture()
	if RenderingServer.get_current_rendering_method() == "gl_compatibility": mm.set_instance_custom_data(0, Color(ang, c.r, c.g, c.b)); return      # rendu leger : roues et peinture seulement
	mm.set_instance_custom_data(0, Color(ang + TAU * dg, minf(c.r, 0.998) + clampf(roundf(32.0 + braq / 0.62 * 32.0), 0.0, 63.0) + 64.0 * clampf(roundf(128.0 + dive / 0.10 * 127.0), 0.0, 255.0),
		minf(c.g, 0.998) + clampf(roundf(128.0 + rl / 0.12 * 127.0), 0.0, 255.0) + 256.0 * clampf(roundf(64.0 + (hz - bas) / 0.08 * 63.0), 0.0, 127.0), minf(c.b, 0.998) + clampf(roundf(hl * 10.0), 0.0, 63.0)))
func degats() -> void:      # etat des pieces -> zones froissees du shader (0 a 3)
	var d := b.deg; var z := [maxf(d.g("opt_g"), d.g("nez") * 0.62), maxf(d.g("opt_d"), d.g("nez") * 0.62), maxf(d.g("arriere"), d.g("feu") * 0.6), maxf(d.g("arriere"), d.g("feu") * 0.6), d.g("coque_g"), d.g("coque_d")]
	dg = 0; for i in 6: dg += clampi(ceili(float(z[i]) * 3.0 - 0.12), 0, 3) << (i * 2)
## silhouette : pour 32 directions et 4 hauteurs, la piece que touche un obstacle (format de degats.gd)
func silhouette() -> PackedFloat32Array:
	var o := PackedFloat32Array()
	for i in 32:
		var a := TAU * i / 32.0; var u := Vector2(sin(a), -cos(a)); var s := minf(hw / maxf(absf(u.x), 0.001), hl / maxf(absf(u.y), 0.001)); var p := u * s; var bout := absf(p.y) > hl - 0.05
		for y: float in [0.36, 0.55, 0.75, 0.95]:
			var L := []; var n := Vector3(0, 0, signf(p.y)) if bout else Vector3(signf(p.x), 0, 0)
			if p.y < -hl + 0.75: L = ["nez", "opt_g", "opt_d"] if i == 0 else ["nez", "opt_g" if p.x < 0.0 else "opt_d"] if absf(p.x) > hw * 0.35 else ["nez"]
			elif p.y > hl - 0.75: L = ["arriere", "feu"]
			else: L = ["coque_g" if p.x < 0.0 else "coque_d"]
			if not bout and y < 0.5 and absf(p.y - b.FZ) < 0.45: L.append("jante_av")
			if not bout and y < 0.5 and absf(p.y - b.RZ) < 0.45: L.append("jante_ar")
			for z in L: o.append_array(PackedFloat32Array([i, 0, Degats.P.find(z), p.x, y, p.y, n.x, n.y, n.z]))
	return o

# ---------------------------------------------------------------- conduite
func tick(dt: float) -> void:
	b.hit_force = 0.0; if dt <= 0.0: return
	var M: float = b.M + b.surcharge; var G := Bike.G; var L: float = b.EMP; var la: float = (1.0 - D.av) * L; var lb: float = D.av * L; var W := M * G * cos(atan(b.slope))
	var u := b.v * cos(b.slip); var w := -b.v * sin(b.slip); var sp := absf(u); var pv := u
	# --- pedales. Arret complet puis frein maintenu : marche arriere ; gaz en reculant : on freine d'abord ---
	if b.retenu: ar = false; ar_t = 0.0
	elif not ar: ar_t = ar_t + dt if b.in_brake > 0.3 and b.in_gas <= 0.0 and sp < 0.35 else 0.0; ar = ar_t > 0.18
	elif b.in_gas > 0.0 and u > -0.4 or b.in_brake <= 0.0 and b.in_gas <= 0.0 and sp < 0.25: ar = false; ar_t = 0.0
	var gaz := b.in_brake if ar else b.in_gas; var fre := b.in_gas if ar else b.in_brake
	b.thr = move_toward(b.thr, gaz, dt * (3.4 if gaz > b.thr else 9.0)); b.brk = move_toward(b.brk, fre, dt * (5.0 if fre > b.brk else 10.0)); hb = move_toward(hb, 1.0 if b.in_wheelie else 0.0, dt * 6.0); gl = move_toward(gl, 1.0 if b.in_wheelie and sp > 3.0 else 0.0, dt * (2.8 if b.in_wheelie else 1.5))
	# --- sol ---
	b.surf = move_toward(b.surf, 0.62 if b.life.chau.gravier(b.position.x, b.position.z) else lerpf(0.94, 0.80, b.wet) if b.curb > 0.05 else 1.0, dt * 8.0)
	var mu: float = D.mu * b.surf * (lerpf(1.06, 0.74, minf(b.wet, 1.0)) - 0.16 * smoothstep(0.55, 1.15, b.wet) * smoothstep(14.0, 27.0, sp)); b.mu_vu = mu      # l'eau epaisse fait flotter les pneus a grande vitesse
	# --- volant : moins de braquage quand la vitesse monte, retour plus vif ---
	var meme := signf(b.in_steer) == signf(b.steer) or b.steer == 0.0; b.steer = move_toward(b.steer, b.in_steer, dt * lerpf(5.6, 2.1, smoothstep(6.0, 32.0, sp)) * (1.0 if meme and b.in_steer != 0.0 else 1.8))
	var dm := minf(0.56, L * mu * G * 1.05 / maxf(sp * sp, 1.0) + lerpf(0.090, 0.062, smoothstep(14.0, 34.0, sp)) + 0.03 * gl); var beta := atan2(w, maxf(sp, 1.0)) * signf(u) if sp > 2.0 else 0.0
	var de := b.steer * dm + b.deg.tire * 0.45; if u > 4.0: de += clampf(beta, -0.5, 0.5) * 0.72 * smoothstep(0.07, 0.20, absf(beta)) * smoothstep(4.0, 9.0, u)      # contre-braquage : les roues suivent la trajectoire quand l'arriere part
	de = clampf(de, -0.62, 0.62)
	# --- moteur : coupure breve a chaque passage de rapport ---
	passe = maxf(0.0, passe - dt); var R := MoteurSon.RAPPORTS
	if not ar:
		if passe <= 0.0 and rap < 6 and sp > b.VMAX * R[rap - 1] * (0.56 + 0.38 * b.thr): rap += 1; passe = 0.20 if D.tr == "av" else 0.09
		elif rap > 1 and sp < b.VMAX * R[rap - 2] * (0.44 + 0.22 * b.thr): rap -= 1
	var tb: float = D.get("turbo", 0.0); souffle = move_toward(souffle, 1.0 if b.thr > 0.6 and sp > 1.5 else 0.0, dt * (2.6 if b.thr > 0.6 else 1.6)); var force := 0.0
	if b.thr > 0.0 and not b.deg.mort and not b.sec: force = minf(b.FMAX, b.PMAX / maxf(sp, 4.0)) * b.thr * b.deg.k_moteur * (1.0 - 0.18 * b.usure) * (0.25 if passe > 0.0 else 1.0) * (1.0 - 0.35 * hb) * (1.0 - tb * (1.0 - souffle))
	var aide: float = b._tour(dt) * (1.0 - gl) if not ar else 0.0; force *= 1.0 - 0.95 * aide
	if ar: force = -minf(force, 0.55 * b.FMAX) * (1.0 - smoothstep(7.0, 10.0, sp))
	var pa := 1.0 if D.tr == "av" else 0.42      # part du couple sur l'avant
	var N := 4; var h := dt / N; var ay := b.lat; var gf := 0.0; var gr := 0.0
	for i in N:
		var nf := clampf(D.av - b.acc / G * b.H / L, 0.25, 0.85) * W; var nr := W - nf; var cf: float = mu * nf * (1.0 - 0.10 * (nf / (D.av * W) - 1.0)); var cr: float = mu * nr * (1.0 - 0.10 * (nr / ((1.0 - D.av) * W) - 1.0));      # un pneu surcharge perd un peu d'adherence
		var su := clampf(u * 2.5, -1.0, 1.0)
		var frein: float = b.brk * M * G * 1.06 * b.deg.k_frein; var mot := force - (M * 0.5 * smoothstep(1.0, 8.0, sp) * su if b.thr < 0.05 else 0.0)
		var xf := mot * pa - frein * nf / W * su; var xr := mot * (1.0 - pa) - frein * nr / W * 0.94 * su; gf = maxf(0.0, absf(xf) / maxf(cf, 1.0) - 0.96); gr = maxf(0.0, absf(xr) / maxf(cr, 1.0) - 0.96)
		xf = clampf(xf, -cf * 0.97, cf * 0.97); xr = clampf(xr, -cr * 0.97, cr * 0.97); var kr := 1.0
		if hb > 0.0: xr = lerpf(xr, clampf(mot * (1.0 - pa) * 0.5 - (0.20 if b.thr > 0.2 else 0.46) * cr * su, -cr * 0.6, cr * 0.6), hb)      # le frein a main ralentit, sans bloquer d'un coup
		if gl > 0.0: kr = lerpf(1.0, 0.58, gl); gr = maxf(gr, 0.75 * gl * smoothstep(0.05, 0.16, absf(atan2(w, maxf(sp, 1.0)))) * smoothstep(3.0, 7.0, sp))
		# derive de chaque essieu, puis force laterale prise sur ce que le freinage laisse
		var uu := maxf(absf(u), 1.5); var af := atan2(w + rate * la, uu) - de * (1.0 if u >= 0.0 else -1.0); var arr := atan2(w - rate * lb, uu)
		var yf := -sqrt(maxf(cf * cf - xf * xf, cf * cf * 0.07)) * sin(1.45 * atan(13.5 * af)); var yr := -sqrt(maxf(cr * cr - xr * xr, cr * cr * 0.07)) * kr * sin(1.45 * atan(16.5 * arr))
		var rx := 1.0 - exp(-maxf(absf(u), 4.0) * h / 0.34); fy_ = lerpf(fy_, yf, rx); fr_ = lerpf(fr_, yr, rx); yf = fy_; yr = fr_      # la gomme se deforme avant de pousser : l'effort lateral arrive sur une trentaine de centimetres
		var tra := (0.012 * M * G + M * 4.8 * aide + b.drag * u * u + (900.0 if b.curb > 0.05 and sp > 9.0 else 0.0)) * su
		var ax := (xf * cos(de) - yf * sin(de) + xr - tra) / M - G * b.slope; var aw := (yf * cos(de) + xf * sin(de) + yr) / M
		var un := u + (ax + w * rate) * h; var wn := w + (aw - u * rate) * h; rate += (la * (yf * cos(de) + xf * sin(de)) - lb * yr) / iz * h
		if b.brk > 0.0 and u * un < 0.0 and b.thr <= 0.0: un = 0.0
		u = un; w = wn; sp = absf(u)
		if u > 3.0 and gl > 0.0:      # derive tenue : l'angle suit le volant et s'arrete a une limite, la voiture ne part jamais en toupie
			var be := atan2(w, u); var bt := -b.steer * lerpf(0.26, 0.24, smoothstep(8.0, 24.0, sp)) * smoothstep(0.0, 1.0, gl) * (1.0 if hb > 0.3 else 0.45)
			rate += (clampf(aw / u + (be - bt) * 2.4, -1.05, 1.05) - rate) * 7.0 * gl * h
		if u > 3.0 and gl < 1.0:      # correcteur de trajectoire : freine la roue qu'il faut
			var vise := clampf(u * tan(de) / (L * (1.0 + u * u / 620.0)), -0.93 * mu * G / u, 0.93 * mu * G / u); var bs := atan2(w, u)
			rate += ((vise - rate) * (float(D.esp) + 4.0 * smoothstep(12.0, 32.0, u)) + clampf(bs, -0.4, 0.4) * 16.0 * smoothstep(0.045, 0.12, absf(bs))) * (1.0 - gl) * h
		var kin := 1.0 - smoothstep(3.0 - 1.6 * gl, 6.5 - 2.8 * gl, sp)      # au pas, les roues roulent sans deriver
		if kin > 0.0: var rk := u * tan(de) / L; rate = lerpf(rate, rk, kin); w = lerpf(w, rk * lb, kin); var ck := 1.0 - 0.5 * kin; fy_ *= ck; fr_ *= ck
		rate = clampf(rate, -2.6 + 1.1 * gl, 2.6 - 1.1 * gl); ay = lerpf(ay, aw, 0.5)
		b.yaw -= rate * h; var f := b.fwd(); var s := Vector3(-f.z, 0, f.x); b.position += (f * u + s * w) * h
	if gaz <= 0.0 and fre <= 0.0 and absf(u) < 0.3 and absf(b.slope) < 0.25 or b.brk > 0.2 and absf(u) < 0.06: u = 0.0; w = 0.0; rate = 0.0
	b.acc = lerpf(b.acc, (u - pv) / maxf(dt, 0.0001) + G * b.slope, 1.0 - exp(-dt * 12.0)); b.lat = ay
	b.skid_f = lerpf(b.skid_f, clampf(gf * 3.0 + smoothstep(0.90, 1.0, b.brk) * smoothstep(8.0, 16.0, sp) * 0.55, 0.0, 1.0), 1.0 - exp(-dt * 12.0)); b.skid_r = lerpf(b.skid_r, clampf(gr * 3.0, 0.0, 1.0), 1.0 - exp(-dt * 12.0))
	var re := clampf(0.16 + 0.84 * sp / maxf(1.0, b.VMAX * R[rap - 1]), 0.14, 1.05); b.rpm = lerpf(b.rpm, re, 1.0 - exp(-dt * 8.0)); b.load_e = lerpf(b.load_e, b.thr if passe <= 0.0 else 0.1, 1.0 - exp(-dt * 12.0))
	_pose(u, w)
	if not b.libre: b._franchit(); _chocs(dt)
	_suspend(dt, ay); clig = 1 if b.steer < -0.5 and sp < 11.0 and sp > 0.5 else 2 if b.steer > 0.5 and sp < 11.0 and sp > 0.5 else 0
	braq = lerpf(braq, de, 1.0 - exp(-dt * 16.0)); visuel(dt)
## vitesse dans le repere de la voiture -> vitesse et angle de derive de l'objet moto
func _pose(u: float, w: float) -> void:
	var n := sqrt(u * u + w * w); if u >= 0.0: b.v = n; b.slip = -atan2(w, maxf(u, 0.0001)) if n > 0.3 else 0.0
	else: b.v = -n; b.slip = -atan2(-w, -u) if n > 0.3 else 0.0

## les quatre roues posent la voiture ; la caisse suit avec un temps de retard
var vsol := 0.0
## hauteur du sol sous un pneu : un cercle qui roule, large de vingt centimetres. Il monte sur l'arete de la bordure au lieu d'y entrer
func _sol_roue(p: Vector3, f: Vector3, s: Vector3) -> float:
	var h := func(q: Vector3) -> float: return b.city.ground_y(q + Vector3.UP * 0.35) + b.life.chau.releve(q.x, q.z)
	var y0: float = h.call(p); var rr: float = I.r; var plat := true
	for q: Vector3 in [f * rr * 0.9, -f * rr * 0.9, s * 0.11, -s * 0.11]: if absf(h.call(p + q) - y0) > 0.025: plat = false; break
	if plat: return y0
	var o := y0
	for a: float in [0.0, -0.9, -0.7, -0.5, -0.25, 0.25, 0.5, 0.7, 0.9]:
		var creux := rr * (1.0 - sqrt(1.0 - a * a))
		for l: float in [-0.10, 0.10]: var z: float = h.call(p + f * (a * rr) + s * l) - creux; if z > o and z - y0 < 0.30: o = z
	return o
func _suspend(dt: float, ay: float) -> void:
	var f := b.fwd(); var s := Vector3(-f.z, 0, f.x); var sp := absf(b.v); var c := b.position; var nv := PackedFloat32Array([0, 0, 0, 0]); var j := 0; var k1 := 1.0 - exp(-dt * 46.0)
	for z: float in [-b.FZ, -b.RZ]:
		for x: float in [-voie, voie]: var p := c + f * z + s * x; p.y = sol[j] if absf(sol[j] - c.y) < 2.0 else c.y; nv[j] = lerpf(p.y, _sol_roue(p, f, s), k1); j += 1
	var m0 := (sol[0] + sol[1] + sol[2] + sol[3]) * 0.25; var m1 := (nv[0] + nv[1] + nv[2] + nv[3]) * 0.25; var L: float = b.EMP
	var t0 := (sol[0] + sol[1] - sol[2] - sol[3]) * 0.5 / L; var t1 := (nv[0] + nv[1] - nv[2] - nv[3]) * 0.5 / L; var r0 := (sol[1] + sol[3] - sol[0] - sol[2]) * 0.5 / (2.0 * voie); var r1 := (nv[1] + nv[3] - nv[0] - nv[2]) * 0.5 / (2.0 * voie)
	sol = nv; b.slope = clampf(t1, -0.4, 0.4); roul = clampf(r1, -0.35, 0.35); b.position.y = m1
	var vs := (m1 - m0) / maxf(dt, 0.004); vsol = lerpf(vsol, vs, 1.0 - exp(-dt * 24.0))      # une cote reguliere souleve toute la voiture : seules les vraies bosses travaillent la suspension
	if absf(m1 - m0) < 0.4: hz -= (vs - vsol) * dt * 0.75; dive -= (t1 - t0) * 0.75; rl -= (r1 - r0) * 0.75      # la roue monte d'abord, la caisse ensuite
	var sec := absf(vs - vsol); if sec > 0.8 and sp > 7.0: b.secousse = maxf(b.secousse, clampf((sec - 0.5) * 0.6, 0.0, 1.0))
	b.secousse = maxf(0.0, b.secousse - dt * 1.8); var h := minf(dt, 0.034); var so: float = D.sou
	if sp > 5.0 and randf() < dt * 1.2: hv += randf_range(-0.10, 0.10) * minf(1.0, sp / 18.0); rv += randf_range(-0.05, 0.05)      # raccords et plaques
	dv += ((clampf(b.acc * 0.0050 * so, -0.058, 0.038) - dive) * 72.0 - dv * 5.6) * h; rv += ((clampf(ay * 0.0060 * so, -0.066, 0.066) - rl) * 70.0 - rv * 5.8) * h; hv += (-hz * 105.0 - hv * 7.0) * h
	dive = clampf(dive + dv * h, -0.085, 0.075); rl = clampf(rl + rv * h, -0.095, 0.095); hz = clampf(hz + hv * h, -0.07, 0.07)
	j = 0; var pire := 0.0      # ce que chaque roue fait de plus que le plan moyen, et la butee : la roue n'entre jamais dans l'aile
	for z: float in [-b.FZ, -b.RZ]:
		for x: float in [-voie, voie]: deb[j] = clampf(nv[j] - (m1 + t1 * z + r1 * x), -0.10, 0.10); pire = maxf(pire, deb[j] - (hz + z * dive + x * rl)); j += 1
	if pire > 0.095: hz += pire - 0.095; hv = maxf(hv, 0.0)
	b.zf = -hz; b.zr = -hz; b.curb = b.city.ground_y(b.position + Vector3.UP * 0.35) - b.city.base_y(b.position + Vector3.UP * 0.35)
func pose_sol() -> void:      # remise en place immediate
	vsol = 0.0; rate = 0.0; dv = 0.0; dive = 0.0; rv = 0.0; rl = 0.0; hv = 0.0; hz = 0.0; ar = false; ar_t = 0.0; hb = 0.0; fy_ = 0.0; fr_ = 0.0; gl = 0.0; rap = 1; passe = 0.0; braq = 0.0; b.steer = 0.0; var f := b.fwd(); var s := Vector3(-f.z, 0, f.x); var j := 0
	for z: float in [-b.FZ, -b.RZ]: for x: float in [-voie, voie]: sol[j] = b.city.ground_y(b.position + f * z + s * x + Vector3.UP * 0.35); j += 1
	_suspend(0.001, 0.0); visuel(0.0)
## oeil du conducteur, dans le repere de la caisse
func oeil() -> Vector3: var S: Vector3 = I.seat; return S + Vector3(0, 0.655 * float(I.sc), 0.0)
## poussiere : elle se depose en roulant, bien plus vite hors du bitume ; la pluie en emporte une partie, la station ou l'atelier la lave
static var SALE := {}; var crasse_v := -1.0; var mir: Miroirs = null
func sale() -> float: return float(SALE.get(k, 0.08))
func lave() -> void: SALE[k] = 0.0
func _salit(dt: float) -> void:
	if b.nu or b.life == null or hd.is_empty(): return
	var s := sale(); var km := absf(b.v) * dt / 1000.0; var gr: bool = b.life.chau != null and b.life.chau.gravier(b.position.x, b.position.z); var pl := clampf(float(b.life.pluie), 0.0, 1.0)
	s = minf(1.0, s + km * (0.45 if gr else 0.055) * (1.0 - s * 0.5)) if pl < 0.1 else move_toward(s, 0.22, dt * 0.006 * pl + km * 0.03)
	SALE[k] = s; if absf(s - crasse_v) < 0.004: return
	crasse_v = s; for q in _mh: if _mh[q] is ShaderMaterial: _mh[q].set_shader_parameter("crasse", smoothstep(0.03, 1.0, s))
func calme() -> void: vsol = 0.0; rate = 0.0; dive = 0.0; rl = 0.0; hz = 0.0; dv = 0.0; rv = 0.0; hv = 0.0; roul = 0.0; braq = 0.0; b.slope = 0.0; ar = false; hb = 0.0; fy_ = 0.0; fr_ = 0.0; gl = 0.0
func visuel(dt: float) -> void:
	vitre_t = maxf(0.0, vitre_t - dt); if vitre_t <= 0.0 and b.vers == Vector3.INF: vitre_but = 0.0
	vitre = move_toward(vitre, vitre_but, dt * 0.9); ang = fposmod(ang - b.v * cos(b.slip) * dt / float(I.r) * (1.0 - 0.9 * b.brk * b.skid_f), TAU); b.rotation = Vector3(atan(b.slope), b.yaw, atan(roul)); b.root.transform = Transform3D.IDENTITY; b.chassis.transform = Transform3D(Basis(Vector3.BACK, rl) * Basis(Vector3.RIGHT, dive), Vector3(0, hz - bas, 0)); pose(dt); code(); _tete(dt); if tab != null: tab.tick(dt, dedans)
	_pose_amort(); _essuie(dt); _echappe(); _salit(dt); if mir != null: mir.tick(dt, dedans)

## mains sur le volant : chacune tient la jante et part avec elle ; au bout de sa course elle lache, revient en face et reprend, l'autre tient pendant ce temps
const PRISE := [PI - 0.14, 0.14]      # a neuf heures et quart
var gj := [PI - 0.14, 0.14]; var rt := [1.0, 1.0]; var rf := [0.0, 0.0]; var rb := [0.0, 0.0]; var dvol := 0.0
func _jante(dt: float) -> Array:      # pour chaque main : angle sur le cadran, distance a la jante (0 tenue, 1 au plus loin)
	var o := []
	for i in 2:
		var w: float; var l := 0.0
		if rt[i] < 1.0:
			rt[i] = minf(1.0, rt[i] + dt / 0.22); w = lerpf(rf[i], rb[i], smoothstep(0.0, 1.0, rt[i])); l = sin(PI * rt[i]); gj[i] = w + volant
		else:
			w = gj[i] - volant; var e: float = w - PRISE[i]
			if absf(e) > 1.45: e = clampf(e, -1.45, 1.45); w = PRISE[i] + e; gj[i] = w + volant      # la jante glisse dans la paume
			var sg := -1.0 if i == 0 else 1.0; var haut := e * sg; var monte := dvol * sg < 0.0; var vif := absf(dvol) > 0.7      # une main pousse de neuf heures vers le haut, l'autre tire du haut vers le bas
			if rt[1 - i] >= 1.0 and (vif and (haut > 0.95 if monte else haut < -0.28) or not vif and absf(e) > 0.22 and absf(volant) < 0.9): rt[i] = 0.0; rf[i] = w; rb[i] = PRISE[i] + (sg * (-0.05 if monte else 0.80) if vif else 0.0)
		o.append([w, l])
	return o
## essuie-glaces : deux balais qui suivent le galbe de la vitre, et les gouttes disparaissent derriere eux
var bal: Array = []; var es_t := 0.0; var es_on := false
func _pose_balais() -> void:
	bal.clear(); es_t = 0.0; es_on = false; var E: Dictionary = hd.get("essuie", {}); if E.is_empty(): return
	var g := matiere("gl", k) as ShaderMaterial; g.set_shader_parameter("es_n", Vector3(E.n[0], E.n[1], E.n[2])); g.set_shader_parameter("es_l", Vector2(E.L[0], E.L[1])); g.set_shader_parameter("es_t", -1.0); var m := StandardMaterial3D.new(); m.albedo_color = Color(0.012, 0.012, 0.013); m.roughness = 0.55
	for i in 2:
		g.set_shader_parameter("es_p%d" % (i + 1), Vector3(E.p[i][0], E.p[i][1], E.p[i][2])); var n := Node3D.new(); b.chassis.add_child(n); var L: float = E.L[i]
		for q in [[Vector3(0.011, 0.014, L * 0.80), L * 0.61], [Vector3(0.017, 0.010, L * 0.56), L * 0.28]]: var mi := MeshInstance3D.new(); var bx := BoxMesh.new(); bx.size = q[0]; mi.mesh = bx; mi.material_override = m; mi.position = Vector3(0, 0.006 if q[1] > L * 0.5 else 0.022, -q[1]); mi.layers = Reflets.COUCHE; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(mi)
		n.visible = false; bal.append(n)
func _essuie(dt: float) -> void:
	if bal.is_empty(): return
	var pl: float = b.life.pluie if b.life != null else 0.0; var v := 1.0 / lerpf(2.4, 1.15, clampf(pl, 0.0, 1.0)); if pl > 0.04 and not b.sec: es_on = true
	if es_on: var t0 := es_t; es_t += dt * v; if pl <= 0.04 and floorf(es_t) > floorf(t0): es_on = false; es_t = 0.0      # il finit son aller-retour avant de se ranger
	var g := matiere("gl", k) as ShaderMaterial; g.set_shader_parameter("es_t", fposmod(es_t, 1.0) if es_on else -1.0); g.set_shader_parameter("es_d", 1.0 / v)
	var E: Dictionary = hd.essuie; var N := Vector3(E.n[0], E.n[1], E.n[2]); var U := Vector3.RIGHT.cross(N).normalized(); var a := 1.62 * 0.5 * (1.0 - cos(TAU * es_t)); var z := a / 1.62 * 9.0; var j := mini(int(z), 8); var fz := z - j
	for i in 2:
		var n: Node3D = bal[i]; n.visible = es_on; if not es_on: continue
		var L: float = E.L[i]; var h0 := lerpf(E.h[i][j][0], E.h[i][j + 1][0], fz); var h1 := lerpf(E.h[i][j][1], E.h[i][j + 1][1], fz); var o := Vector3(E.p[i][0], E.p[i][1], E.p[i][2]); var d := Vector3.RIGHT * cos(a) + U * sin(a); var A := o + d * L * 0.22 + N * (h0 + 0.004); var B := o + d * L + N * (h1 + 0.004); var f := (B - A).normalized(); n.transform = Transform3D(Basis.looking_at(f, N), A - f * L * 0.22)
## gaz d'echappement : une vapeur legere au ralenti, plus nette a l'acceleration et par temps humide
const ECH := {rs5 = [-0.56, 0.56], golfr = [-0.50, 0.50], p208 = [0.30], clio5 = [-0.58], symbol = [-0.45], golf2 = [-0.52]}
var gaz_: Array = []
func _pots() -> void:
	gaz_.clear()
	for x: float in ECH.get(k, []):
		var q: CPUParticles3D = b.deg._part(18, 0.9, Color(0.62, 0.63, 0.66, 0.10), 0.13, Vector3.ZERO); q.top_level = false; q.local_coords = false; q.position = Vector3(x, 0.28, hl + 0.02); q.direction = Vector3(0, 0.15, 1); q.spread = 14.0; q.gravity = Vector3(0, 0.45, 0); q.initial_velocity_min = 0.5; q.initial_velocity_max = 1.1; q.scale_amount_min = 0.5; q.scale_amount_max = 1.5; if q.get_parent() != null: q.get_parent().remove_child(q)
		b.chassis.add_child(q); gaz_.append(q)
func _echappe() -> void:
	if gaz_.is_empty(): return
	var w := clampf(0.35 + 0.65 * b.thr + 0.5 * clampf(b.wet, 0.0, 1.0), 0.0, 1.5); var on: bool = not b.sec and not b.deg.mort and not dedans and absf(b.v) < 22.0
	for q: CPUParticles3D in gaz_: q.emitting = on; q.color = Color(0.62, 0.63, 0.66, 0.085 * w); q.speed_scale = 0.8 + 0.9 * b.thr
## la tete du conducteur a son poids : elle part vers l'avant au freinage, vers l'exterieur en virage, et le cou amortit les bosses
var tete := Vector3.ZERO; var tincl := 0.0
func _tete(dt: float) -> void:
	var k1 := 1.0 - exp(-dt * 6.5); tete = tete.lerp(Vector3(clampf(-b.lat * 0.0052, -0.055, 0.055), clampf(-hz * 0.55, -0.03, 0.03), clampf(b.acc * 0.0042, -0.045, 0.030)), k1); tincl = lerpf(tincl, clampf(b.lat * 0.0042, -0.045, 0.045), k1)
func vue(orb: float, orp: float) -> Transform3D:      # regard du conducteur : dans le virage, et l'horizon tenu a moitie par le cou
	if hd.is_empty(): return Transform3D(Basis(Vector3.BACK, -rl * 0.5) * Basis(Vector3.UP, clampf(orb, -2.6, 2.6)) * Basis(Vector3.RIGHT, -0.05 - dive * 0.6 - clampf(orp, -0.7, 0.6)), Vector3(0, 1.22, -hl * 0.50))      # modele leger, sans habitacle : vue du capot
	var v := smoothstep(2.0, 9.0, absf(b.v)); return Transform3D(Basis(Vector3.BACK, -rl * 0.5 + tincl * 0.35) * Basis(Vector3.UP, clampf(orb - braq * 0.34 * v + b.slip * 0.45 * v, -2.6, 2.6)) * Basis(Vector3.RIGHT, -0.115 - dive * 0.6 - clampf(orp, -0.7, 0.6)), oeil() + tete + Vector3(0, 0, -0.06))
const PLANCHER := {golfr = 0.28, rs5 = 0.25, p208 = 0.40, clio5 = 0.29, symbol = 0.30, golf2 = 0.31}      # hauteur du plancher sous les pieds, mesuree sur chaque modele
## conducteur : assis, mains sur le volant qu'il tourne, pieds aux pedales
func pose(dt: float) -> void:
	if b.rider == null or b.rider.get_parent() != b.chassis or not b.rider.visible: return
	var q: float = 1.0 / float(I.sc); var S: Vector3 = I.seat; var vo := volant; volant = move_toward(volant, lerpf(volant, clampf(braq * 9.0, -7.0, 7.0), 1.0 - exp(-dt * 12.0)), dt * 11.0) if dt > 0.0 else 0.0; dvol = lerpf(dvol, (volant - vo) / dt, 1.0 - exp(-dt * 10.0)) if dt > 0.0 else 0.0; regard = lerpf(regard, clampf(-braq * 0.9, -0.6, 0.6) + (2.3 if ar and absf(b.v) > 0.4 else 0.0), 1.0 - exp(-dt * 5.0))
	var hip := S * q + Vector3(0, 0, 0.02); var cv := S * q + Vector3(0, 0.34, -0.44); var Y := Vector3(0, 0.90, -0.43); var ry := 0.185
	if mv != null: cv = cen_v * q; Y = axe_v.cross(Vector3.RIGHT).normalized(); ry = ray_v * q
	if Y.y < 0.0: Y = -Y
	if dt <= 0.0: gj = [PRISE[0], PRISE[1]]; rt = [1.0, 1.0]
	var jt := _jante(dt); var vc := axe_v.normalized() if mv != null else Vector3(0, 0.43, 0.90).normalized(); var mains := []; var ft := []
	for sg: float in [-1.0, 1.0]:
		var J: Array = jt[0 if sg < 0.0 else 1]; var ra := Vector3.RIGHT * cos(J[0]) + Y * sin(J[0]); mains.append([cv + ra * (ry + 0.012 * J[1]) + vc * 0.055 * J[1], (-vc + Y * 0.42 - Vector3.RIGHT * sg * 0.10).normalized(), -ra, 1.0 - 0.60 * J[1]])
		ft.append([Vector3(S.x * q + (0.13 if sg > 0.0 else -0.15), (float(PLANCHER.get(k, 0.29)) + 0.10) * q, S.z * q - 0.74 - (0.05 * b.thr if sg > 0.0 else 0.0)), 0.55])      # les talons sur le plancher, jamais au travers
	if b.main.get("w", 0.0) > 0.0:      # la main sort par la fenetre : papiers, billets
		var k_: int = b.main.k; var w := smoothstep(0.0, 1.0, float(b.main.w)); var h0: Array = mains[k_]; mains[k_] = [(h0[0] as Vector3).lerp((b.main.p as Vector3) * q, w), (h0[1] as Vector3).lerp(b.main.fx, w).normalized(), (h0[2] as Vector3).lerp(b.main.fy, w).normalized(), lerpf(1.0, b.main.serre, w)]
	if b.vers != Vector3.INF: var z := b.chassis.global_transform.affine_inverse() * b.vers; vers_d = lerp_angle(vers_d, clampf(atan2(-(z.x - S.x), -(z.z - S.z)), -1.45, 1.45), 1.0 - exp(-dt * 6.0))
	else: vers_d = lerpf(vers_d, 0.0, 1.0 - exp(-dt * 5.0))
	var R := b.rider as Rider; R.pole = Vector3(0.16, 0.95, 0.30); R.coude = Vector3(0.42, -1.0, -0.15); R.ecart = Vector2.ZERO
	der = {hip = hip, tilt = -0.28, h = mains, f = ft}
	R.pose(hip, -0.28 - clampf(b.acc, -8.0, 6.0) * 0.008, rl * 1.2 - b.lat * 0.006, mains, ft, Basis(Vector3.UP, regard + vers_d) * Basis(Vector3.RIGHT, -0.03))
	_mes_mains(jt, vc, Y, R)
	if dedans: R.sk.set_bone_pose_scale(R.bi("Head"), Vector3.ONE * 0.001)      # la tete seule : les deux bras sont accroches au cou dans ce squelette

## ses vraies mains, vues de sa place (carte/mains.bin) : la paume et les doigts serrent le boudin, la manche va du poignet au coude du conducteur
static var NEUF := true      # habitacles refaits, acceptes par le joueur le 2 janvier
static var _mn := {}
var mainz: Array = []
static func _mains_bin() -> void:
	_mn.vide = null; var f := FileAccess.open("res://carte/mains.bin", FileAccess.READ); if f == null or f.get_buffer(4).get_string_from_ascii() != "DZMN": return
	for q in f.get_32():
		var nom := f.get_buffer(8).get_string_from_ascii().strip_edges(); var nv := f.get_32(); var ni := f.get_32(); var A := []; A.resize(Mesh.ARRAY_MAX)
		A[Mesh.ARRAY_VERTEX] = f.get_buffer(nv * 12).to_vector3_array(); A[Mesh.ARRAY_NORMAL] = f.get_buffer(nv * 12).to_vector3_array(); A[Mesh.ARRAY_COLOR] = f.get_buffer(nv * 16).to_color_array(); A[Mesh.ARRAY_TEX_UV] = f.get_buffer(nv * 8).to_vector2_array(); A[Mesh.ARRAY_INDEX] = f.get_buffer(ni * 12).to_int32_array()
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A); var s := ShaderMaterial.new(); s.shader = load("res://shaders/main.gdshader"); s.set_shader_parameter("peau", nom != "manche"); m.surface_set_material(0, s); _mn[nom] = m
const POIGNET := Vector3(0.033, -0.024, 0.098)      # centre du poignet dans le repere de la main
func _mes_mains(jt: Array, vc: Vector3, Y: Vector3, R: Rider) -> void:
	var on: bool = NEUF and dedans and Gfx.PC and b.main.get("w", 0.0) <= 0.0 and mv != null
	if on and mainz.is_empty():
		if _mn.is_empty(): _mains_bin()
		if _mn.has("serre"):
			for q in 2:
				var L := []
				for nom: String in ["serre", "ouverte", "manche"]: var mi := MeshInstance3D.new(); mi.mesh = _mn[nom]; mi.layers = Reflets.COUCHE; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; b.chassis.add_child(mi); L.append(mi)
				mainz.append(L)
	if mainz.is_empty(): on = false
	for q in 2:
		R.sk.set_bone_pose_scale(R.bi(["L ", "R "][q] + "Forearm"), Vector3.ONE * (0.001 if on else 1.0))
		if mainz.is_empty(): continue
		for mi in mainz[q]: mi.visible = false
		if not on: continue
		var w: float = jt[q][0]; var l: float = jt[q][1]; var ra := Vector3.RIGHT * cos(w) + Y * sin(w); var tg := (Y * cos(w) - Vector3.RIGHT * sin(w)) * (1.0 if q == 1 else -1.0); var T := Transform3D(Basis(ra, tg, vc), cen_v + ra * (ray_v + 0.012 * l) + vc * 0.050 * l)
		var i_ := 1 if l > 0.30 else 0; mainz[q][i_].visible = true; mainz[q][i_].transform = T
		var W := T * POIGNET; var co: Vector3 = R.gp[R.bi(["L ", "R "][q] + "Forearm")].origin; var E: Vector3 = R.transform * Vector3(-co.x, co.y, -co.z); var D := E - W; var L_ := maxf(D.length(), 0.05); var x := D / L_; var y := Vector3.UP.cross(x).normalized()
		var S: MeshInstance3D = mainz[q][2]; S.visible = true; S.transform = Transform3D(Basis(x * maxf(1.0, L_ / 0.27), y, x.cross(y)), W + x * 0.006)
# ---------------------------------------------------------------- chocs : la voiture est une boite
## echange d'elan au point r (par rapport au centre) ; im : inverse de la masse de l'obstacle
func _choc(n: Vector2, pen: float, r: Vector2, cv: Vector2, im: float, h0: float, h1: float, dt: float, doux := 1.0) -> float:
	b.position.x += n.x * pen; b.position.z += n.y * pen
	var d := b.vel_dir(); var V := Vector2(d.x, d.z) * b.v; var Om := -rate; var vp := V + Vector2(r.y, -r.x) * Om - cv; var vn := -vp.dot(n); if vn <= 0.0: return 0.0
	var M: float = b.M; var kn := r.y * n.x - r.x * n.y; var j := (1.0 + 0.10 * smoothstep(1.0, 6.0, vn)) * vn / (1.0 / M + kn * kn / iz + im) * doux; V += n * j / M; Om += j * kn / iz
	var tt := Vector2(-n.y, n.x); var kt := r.y * tt.x - r.x * tt.y; var jt := clampf(-vp.dot(tt) / (1.0 / M + kt * kt / iz), -0.22 * j, 0.22 * j); V += tt * jt / M; Om += jt * kt / iz
	b.hit_force = maxf(b.hit_force, vn); b.deg.choc(n, vn, vp + n * vn, h0, h1, dt); hv += minf(vn * 0.03, 0.3); var f := b.fwd(); var f2 := Vector2(f.x, f.z); var s2 := Vector2(-f2.y, f2.x); dv += clampf(n.dot(f2) * vn * 0.05, -0.6, 0.6); rv += clampf(n.dot(s2) * vn * 0.05, -0.6, 0.6)
	rate = clampf(-Om, -2.6, 2.6); _pose(V.dot(f2), V.dot(s2)); return vn
## segment contre la boite, dans son repere (x a droite, y devant) : [normale, enfoncement, point] ou vide
func _segment(A: Vector2, B: Vector2, e: float) -> Array:
	var o := []; var x0 := minf(A.x, B.x) - e; var x1 := maxf(A.x, B.x) + e; var y0 := minf(A.y, B.y) - e; var y1 := maxf(A.y, B.y) + e
	if x0 >= hw or x1 <= -hw or y0 >= hl or y1 <= -hl: return o
	var t := B - A; var L := t.length(); var best := INF; var n := Vector2.ZERO; var axe := false
	if L > 0.02:
		t /= L; var nl := Vector2(-t.y, t.x); var sd := -A.dot(nl); if sd < 0.0: nl = -nl; sd = -sd
		best = hw * absf(nl.x) + hl * absf(nl.y) + e - sd; if best <= 0.0: return o
		n = nl; axe = true; best *= 0.96
	for q in [[hw - x0, Vector2(-1, 0)], [x1 + hw, Vector2(1, 0)], [hl - y0, Vector2(0, -1)], [y1 + hl, Vector2(0, 1)]]: if q[0] < best: best = q[0]; n = q[1]; axe = false
	var p := Vector2.ZERO
	if axe:      # coin le plus enfonce, ou milieu de la face si elle est a plat
		var md := -INF; var np := 0
		for c in [Vector2(-hw, -hl), Vector2(hw, -hl), Vector2(-hw, hl), Vector2(hw, hl)]:
			var de_: float = -(c - A).dot(n); if de_ > md + 0.05: md = de_; p = c; np = 1
			elif de_ > md - 0.05: p += c; np += 1
		p /= np; p = A + t * clampf((p - A).dot(t), 0.0, L)
	else: p = (A if A.dot(n) > B.dot(n) else B)
	return [n, best, p.clamp(Vector2(-hw, -hl), Vector2(hw, hl))]
func _chocs(dt: float) -> void:
	var p := Vector2(b.position.x, b.position.z); var f := b.fwd(); var F := Vector2(f.x, f.z); var S := Vector2(-F.y, F.x); var C := b.city.cell(p)
	for w in C[0]:
		var A: Vector2 = w[0] - p; var B: Vector2 = w[1] - p; var q := _segment(Vector2(A.dot(S), A.dot(F)), Vector2(B.dot(S), B.dot(F)), w[2] if w[3] == 5 else 0.0); if q.is_empty(): continue
		_choc(S * q[0].x + F * q[0].y, q[1], S * q[2].x + F * q[2].y, Vector2.ZERO, 0.0, 0.15 if w[3] == 5 else 0.0, 0.85 if w[3] in [3, 5] else 1.4, dt); p = Vector2(b.position.x, b.position.z)
	for c in C[1]:      # poteaux et troncs
		var d := Vector2(c.x, c.y) - p; var l := Vector2(d.dot(S), d.dot(F)); var z := l.clamp(Vector2(-hw, -hl), Vector2(hw, hl)); var e := l - z; var L := e.length(); var n := Vector2.ZERO; var pen: float = c.z - L
		if L < 0.001: if absf(l.x) >= hw or absf(l.y) >= hl: continue
		if L > 0.001: n = -e / L
		elif hw - absf(l.x) < hl - absf(l.y): n = Vector2(-signf(l.x), 0); pen = hw - absf(l.x) + c.z
		else: n = Vector2(0, -signf(l.y)); pen = hl - absf(l.y) + c.z
		if pen > 0.0: _choc(S * n.x + F * n.y, pen, S * z.x + F * z.y, Vector2.ZERO, 0.0, 0.0, 1.4, dt); p = Vector2(b.position.x, b.position.z)
	for z: float in [hl - 0.5, -hl + 0.5]:
		var r := F * z; var hp := b.city.hillroad.push(p + r); if not hp.is_empty(): _choc(hp[0], hp[1], r, Vector2.ZERO, 0.0, 0.0, 1.0, dt); p = Vector2(b.position.x, b.position.z)
		if b.city.K.tab.is_empty(): continue
		var td := b.city.K.tablier(p.x + r.x, b.position.y + 0.5, p.y + r.y); var mg := hw + 0.15
		if not td.is_empty() and absf(td[1]) > td[2] - mg and (td[4] > 16.0 or not b._sortie(p + r)): _choc(-td[3] * signf(td[1]), absf(td[1]) - (td[2] - mg), r, Vector2.ZERO, 0.0, 0.0, 1.05, dt); p = Vector2(b.position.x, b.position.z)
	var lim := Rect2(Carte.X0 + 14.0, Carte.Z0 + 60.0, Carte.X1 - Carte.X0 - 64.0, Carte.Z1 - Carte.Z0 - 150.0) if Carte.VILLE == 0 else Rect2(Carte.X0 + 50.0, Carte.Z0 + 20.0, Carte.X1 - Carte.X0 - 100.0, Carte.Z1 - Carte.Z0 - 40.0)
	if not lim.has_point(p): p = p.clamp(lim.position, lim.end); b.position.x = p.x; b.position.z = p.y; b.v *= 0.9; b.edge = 1.0
	for c in b.life.cars:
		var d0: Vector3 = c.pos - b.position; var po: float = hl + c.hl + 1.2; if absf(d0.x) > po or absf(d0.z) > po or absf(d0.y) > 2.6: continue
		_voiture(c, Vector2(d0.x, d0.z), F, S, dt)
## deux boites orientees : axe de moindre recouvrement, point moyen des coins enfonces
func _voiture(c, d: Vector2, F: Vector2, S: Vector2, dt: float) -> void:
	var cf := Vector2(c.dir.x, c.dir.z).normalized(); var cs := Vector2(-cf.y, cf.x); var best := INF; var n := Vector2.ZERO
	for a: Vector2 in [F, S, cf, cs]:
		var x := d.dot(a); var r: float = hl * absf(F.dot(a)) + hw * absf(S.dot(a)) + c.hl * absf(cf.dot(a)) + c.hw * absf(cs.dot(a)); var pen := r - absf(x); if pen <= 0.0: return
		if pen < best: best = pen; n = a * (-signf(x) if x != 0.0 else 1.0)
	var pt := Vector2.ZERO; var np := 0
	for sx: float in [-1.0, 1.0]: for sy: float in [-1.0, 1.0]:
		var a := F * hl * sy + S * hw * sx; var l := a - d; if absf(l.dot(cf)) < c.hl + 0.02 and absf(l.dot(cs)) < c.hw + 0.02: pt += a; np += 1
		var e: Vector2 = d + cf * c.hl * sy + cs * c.hw * sx; if absf(e.dot(F)) < hl + 0.02 and absf(e.dot(S)) < hw + 0.02: pt += e; np += 1
	pt = pt / np if np > 0 else d * 0.5
	var ms: float = float(c.masse) * (3.0 if c.fix else 1.0); var cv := cf * float(c.v) + Vector2(c.kv.x, c.kv.z); if c.chase: cv = cv.limit_length(maxf(0.6, absf(b.v)))      # une voiture de police ne l'enfonce jamais
	var vn := _choc(n, best, pt, cv, 1.0 / ms, 0.18, 0.95 if not c.big else 1.4, dt)
	if vn > 0.0:
		var n3 := Vector3(n.x, 0, n.y); var at := b.position + Vector3(pt.x, 0.5, pt.y)
		if vn >= 1.2: b.life.bump(c, n3, vn, at, b.M)
		elif not c.fix: c.kv -= n3 * vn * b.M / (b.M + ms)      # on la pousse doucement
	if (pt - d).dot(cf) > 0.0 and not c.fix: c.v = minf(c.v, 0.2); c.stun = maxf(c.stun, 0.4)
