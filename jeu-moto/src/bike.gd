class_name Bike
extends Node3D
## Scooter : modele a deux roues (masse, moteur et variateur, transfert de charge, adherence par roue, suspensions, inclinaison) et pilote en cinematique inverse.
## Le joueur donne une intention (gaz, frein, inclinaison) ; les pneus decident de ce qui passe vraiment au sol.
signal crashed
var VMAX := 38.0            # vitesse de pointe atteinte sur le plat (m/s)
var M := 330.0             # scooter + pilote (kg)
const G := 9.81
var H := 0.60              # hauteur du centre de gravite
var EMP := 1.596           # empattement
var FMAX := 2350.0         # poussee maximale au demarrage (N)
var PMAX := 43000.0        # puissance a la roue (W)
const ROLL := 62.0           # resistance au roulement (N)
var drag: float = (PMAX / VMAX - ROLL) / (VMAX * VMAX)      # trainee : la vitesse de pointe est l'equilibre des forces
var FZ := -0.788; var RZ := 0.788; var FR := 0.275; var RR := 0.286      # essieux et rayons
var RAKE := Vector3.UP; var RA := Vector3.ZERO      # axe de direction
var city: City
var life: Life
var v := 0.0
var yaw := 0.0
var slip := 0.0              # angle entre le cap et la trajectoire
var lean := 0.0
var steer := 0.0
var wheelie := 0.0
var pitch := 0.0
var bump := 0.0
var bump_v := 0.0
var gy := 0.0
var fall := 0.0              # > 0 : chute en cours
var fall_dir := 1.0
var rel: Releve = null      # le pilote se releve et redresse la moto
var fly := Vector3.ZERO
var wet := 0.0
var in_gas := 0.0
var in_brake := 0.0
var in_steer := 0.0
var in_wheelie := false
var hit_force := 0.0
var slope := 0.0
var shown := 0.0             # vitesse affichee : deplacement reel mesure (m/s)
var root: Node3D             # tangage + inclinaison
var chassis: Node3D
var fwheel: Node3D
var rwheel: Node3D
var fork: Node3D
var rider: Node3D
var parts := {}
# etat physique
var thr := 0.0; var brk := 0.0      # poignee et leviers : ils ont leur propre inertie
var lean_v := 0.0; var wheel_v := 0.0; var acc := 0.0; var lat := 0.0      # vitesses d'inclinaison et de cabrage, accelerations ressenties
var mu_vu := 1.3      # adherence du moment (panneau de mise au point)
func adherence() -> float: return mu_vu
var sec := false; var usure := 0.0; var surcharge := 0.0      # reservoir vide, usure de la moto (0 a 1), passager ou chargement (kg)
var zf := 0.0; var zfv := 0.0; var zr := 0.0; var zrv := 0.0      # enfoncement des suspensions avant et arriere (m)
var nf := 0.5; var nr := 0.5         # part du poids sur chaque roue
var leve := 0.0; var lev_v := 0.0      # roue arriere (> 0) ou avant (< 0) qui decolle sous l'effort
var skid_f := 0.0; var skid_r := 0.0  # 0 : la roue accroche, 1 : elle glisse
var rpm := 0.0; var load_e := 0.0; var over := 0.0; var way := 0.0; var dbg := ""; var libre := false      # libre : sans obstacles (mesures)
var head_light: SpotLight3D
var glow_mat: StandardMaterial3D
var bas := 0.0      # regard baisse vers le telephone
var couv: Node3D      # couvercle, charniere cote pilote
func couvercle(k: float) -> void: if auto == null: couv.rotation.x = -1.25 * smoothstep(0.0, 1.0, k)
var box_case: Node3D
var spin := 0.0
var steer_x := Transform3D.IDENTITY
var spin_f := 0.0; var sa_v := 0.0

func mat(c: Color, rough := 0.5, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough; m.metallic = metal; m.vertex_color_use_as_albedo = true; return m

## matiere PBR avec occlusion par sommet (shaders/body.gdshader)
func pbr(c: Color, rough: float, metal := 0.0, spec := 0.5, nd := 0.0, ns := Vector2.ONE, n := "cloth_n") -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/body.gdshader")
	m.set_shader_parameter("albedo", c); m.set_shader_parameter("rough", rough); m.set_shader_parameter("metal", metal); m.set_shader_parameter("spec", spec)
	m.set_shader_parameter("nrm", City.tx(n)); m.set_shader_parameter("nrm_depth", nd); m.set_shader_parameter("nrm_scale", ns); return m

func _obj(parent: Node3D, n: String, m: Material, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = load("res://assets/" + n + ".obj"); mi.material_override = m; parent.add_child(mi)
	if not shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

var bars: Node3D
## motos au choix : geometrie relevee sur les modeles (tools/pc/moto.py), reperes du pilote et caracteristiques
const MOTOS := {
	tmax = {nom = "TMAX 560", vmax = 45.0, m = 300.0, h = 0.60, emp = 1.576, f = 2450.0, p = 43000.0, inc = 43.0, fz = -0.788, rz = 0.788, fr = 0.275, rr = 0.286, rake = Vector3(0, 0.8988, 0.4384), ra = Vector3(0, 0.0, -0.886),
		grip = Vector3(0.322, 1.030, -0.325), gax = Vector3(0.119, 0.0, 0.012), hip = Vector3(0, 0.880, 0.31), tilt = 0.10, tiltv = 0.20, foot = Vector3(0.235, 0.492, -0.085), fa = 0.10, sol = Vector3(-0.36, 0.11, 0.02), pole = Vector3(0.42, 0.75, 0.55), light = Vector3(0, 0.82, -1.00), tail = Vector3(0, 0.86, 1.10), box = Vector3(0, 1.165, 0.76), plate = [Vector3(0, 0.632, 1.108), -0.10],
		paints = [Color(0.055, 0.072, 0.10), Color(0.42, 0.012, 0.016), Color(0.62, 0.63, 0.64), Color(0.012, 0.012, 0.014)]},
	s1000 = {nom = "BMW S1000RR", vmax = 64.0, m = 285.0, h = 0.60, emp = 1.434, f = 3150.0, p = 104000.0, inc = 51.0, fz = -0.734, rz = 0.700, fr = 0.296, rr = 0.317, rake = Vector3(0, 0.9135, 0.4067), ra = Vector3(0, 0.0, -0.880),
		grip = Vector3(0.262, 0.872, -0.398), gax = Vector3(0.095, -0.050, 0.055), hip = Vector3(0, 0.955, 0.31), tilt = 0.56, tiltv = 0.18, foot = Vector3(0.272, 0.482, 0.345), fa = 0.42, sol = Vector3(-0.33, 0.11, 0.12), pole = Vector3(0.223, 0.087, 0.971), light = Vector3(0, 0.82, -0.90), tail = Vector3(0, 0.90, 0.93), box = Vector3(0, 1.235, 0.74), plate = [Vector3(0, 0.727, 0.993), -0.49],
		paints = [Color(1, 1, 1)]},
	r15 = {nom = "YAMAHA R15", vmax = 37.8, m = 220.0, h = 0.60, emp = 1.295, f = 1250.0, p = 11800.0, inc = 51.0, fz = -0.707, rz = 0.588, fr = 0.288, rr = 0.306, rake = Vector3(0, 0.9026, 0.4305), ra = Vector3(0, 0.0, -0.844),
		grip = Vector3(0.295, 0.848, -0.372), gax = Vector3(0.100, -0.045, 0.062), hip = Vector3(0, 0.905, 0.30), tilt = 0.50, tiltv = 0.18, foot = Vector3(0.250, 0.430, 0.270), fa = 0.40, sol = Vector3(-0.33, 0.11, 0.12), pole = Vector3(0.221, 0.206, 0.953), light = Vector3(0, 0.76, -0.86), tail = Vector3(0, 0.90, 0.90), box = Vector3(0, 1.150, 0.70), plate = [Vector3(0, 0.632, 0.972), -0.46], son = 1.12,
		paints = [Color(0.80, 0.10, 0.09), Color(0.02, 0.16, 0.62), Color(0.05, 0.05, 0.055), Color(0.86, 0.86, 0.85)]},
	r3 = {nom = "YAMAHA R3", vmax = 50.0, m = 247.0, h = 0.60, emp = 1.380, f = 1900.0, p = 27000.0, inc = 50.0, fz = -0.751, rz = 0.629, fr = 0.295, rr = 0.313, rake = Vector3(0, 0.9063, 0.4226), ra = Vector3(0, 0.0, -0.888),
		grip = Vector3(0.280, 0.940, -0.360), gax = Vector3(0.110, -0.026, 0.055), hip = Vector3(0, 0.870, 0.31), tilt = 0.40, tiltv = 0.20, foot = Vector3(0.255, 0.440, 0.230), fa = 0.36, sol = Vector3(-0.33, 0.11, 0.12), pole = Vector3(0.238, 0.336, 0.911), light = Vector3(0, 0.80, -0.92), tail = Vector3(0, 0.90, 0.96), box = Vector3(0, 1.180, 0.72), plate = [Vector3(0, 0.600, 1.028), -0.38], son = 1.04,
		paints = [Color(0.02, 0.20, 0.78), Color(0.74, 0.05, 0.05), Color(0.05, 0.05, 0.055), Color(0.86, 0.86, 0.85)]},
	vmax = {nom = "YAMAHA VMAX 1700", vmax = 61.0, m = 388.0, h = 0.58, emp = 1.700, f = 3700.0, p = 122000.0, inc = 40.0, fz = -0.850, rz = 0.850, fr = 0.300, rr = 0.336, rake = Vector3(0, 0.9365, 0.3508), ra = Vector3(0, 0.0, -0.962),
		grip = Vector3(0.324, 1.010, -0.434), gax = Vector3(0.119, 0.0, 0.013), hip = Vector3(0, 0.872, 0.27), tilt = 0.26, tiltv = 0.18, foot = Vector3(0.285, 0.410, 0.215), fa = 0.16, sol = Vector3(-0.38, 0.11, 0.06), pole = Vector3(0.427, 0.345, 0.836), light = Vector3(0, 0.84, -0.76), tail = Vector3(0, 0.74, 1.08), box = Vector3(0, 1.110, 0.78), plate = [Vector3(0, 0.580, 1.140), -0.06], son = 0.72,
		paints = [Color(0.62, 0.03, 0.08), Color(0.05, 0.05, 0.055), Color(0.30, 0.31, 0.33), Color(0.03, 0.10, 0.34)]},
	cuxi = {nom = "YAMAHA CUXi 100", vmax = 27.0, m = 165.0, h = 0.55, emp = 1.190, f = 820.0, p = 6500.0, inc = 38.0, fz = -0.595, rz = 0.595, fr = 0.210, rr = 0.210, rake = Vector3(0, 0.9709, 0.2393), ra = Vector3(0, 0.0, -0.647),
		grip = Vector3(0.253, 0.977, -0.346), gax = Vector3(0.119, 0.0, 0.013), hip = Vector3(0, 0.885, 0.27), tilt = 0.06, tiltv = 0.14, foot = Vector3(0.130, 0.380, -0.110), fa = 0.0, sol = Vector3(-0.32, 0.11, 0.00), pole = Vector3(0.40, 0.75, 0.55), light = Vector3(0, 0.62, -0.72), tail = Vector3(0, 0.585, 0.88), box = Vector3(0, 1.010, 0.66), plate = [Vector3(0, 0.372, 0.910), -0.06], son = 1.30,
		paints = [Color(1.0, 0.93, 0.80), Color(0.62, 0.05, 0.06), Color(0.42, 0.66, 0.66), Color(0.10, 0.10, 0.11)]}}
const ORDRE := ["tmax", "s1000", "vmax", "r3", "r15", "cuxi"]
static func dispo(k: String) -> bool: return Auto.dispo(k) if Auto.AUTOS.has(k) else MOTOS.has(k) and (ResourceLoader.exists("res://models/m_%s_1.glb" % k) or ResourceLoader.exists("res://models/m_%s_0.glb" % k))
var modele := "tmax"; var D: Dictionary = MOTOS.tmax
var auto: Auto = null; var retenu := false      # voiture a la place de la moto (auto.gd) ; retenu : le jeu tient les freins, le joueur ne conduit pas
## livree : rugosite, metal, vernis, options (n : relief, f : feux, c : percee)
const TEXS := {livree = [0.30, 0.0, 1.0, ""], mech = [0.42, 0.75, 0.0, "n"], mech2 = [0.35, 0.8, 0.0, ""], feux = [0.10, 0.2, 0.6, "f"], chaine = [0.40, 0.8, 0.0, ""], cadran = [0.25, 0.0, 0.5, ""], poste = [0.52, 0.25, 0.0, ""], jante = [0.34, 0.5, 0.3, ""], pot = [0.26, 0.9, 0.0, ""], miroir = [0.02, 1.0, 0.0, ""], collect = [0.28, 0.85, 0.0, ""], disque = [0.30, 0.9, 0.0, "c"], pneu = [0.86, 0.0, 0.0, "n"], pneu2 = [0.86, 0.0, 0.0, "n"]}
var feux: Array = []      # matieres des feux
var noeuds := {}      # piece -> maillages
var mats_n := {}      # piece -> matieres (chaque piece a les siennes : une marque ne deborde jamais sur la voisine)
var deg: Degats; var sans_fx := false; var nu := false      # nu : moto exposee, sans pilote ni eclairage
func _mat(n: String) -> Material:
	if n == "gl":
		var g := ShaderMaterial.new(); g.shader = load("res://shaders/verre.gdshader"); g.set_shader_parameter("teinte", Color(0.05, 0.058, 0.07, {tmax = 0.50, r3 = 0.42, r15 = 0.38}.get(modele, 0.30))); return g
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/moto.gdshader")
	if n.begins_with("t_"):
		var k := n.substr(2); var q: Array = TEXS[k]; var p := "res://models/tex/%s_%s" % [modele, k]; m.set_shader_parameter("tex", load(p + ".png")); m.set_shader_parameter("use_tex", 1.0); m.set_shader_parameter("rough", q[0]); m.set_shader_parameter("metal", q[1]); m.set_shader_parameter("coat", q[2])
		if "n" in q[3]: m.set_shader_parameter("nrm", load(p + "_n.png")); m.set_shader_parameter("use_n", 1.0)
		if "c" in q[3]: m.set_shader_parameter("cut", 1.0)
		if "f" in q[3]: m.set_shader_parameter("lamp", 1.0); feux.append(m)
		return m
	match n:
		"pt": m.set_shader_parameter("use_paint", 1.0); var P := Perso.palette(D); m.set_shader_parameter("paint", P[int(teintes.get(modele, 0)) % P.size()]); m.set_meta("peint", true); m.set_shader_parameter("coat", 1.0)
		"led", "rub": m.set_shader_parameter("lamp", 1.0); feux.append(m)
		"ecran": m.set_shader_parameter("coat", 1.0)
	return m
var teintes := {}      # couleur choisie pour chaque modele
func repeindre(i: int) -> void:
	var P := Perso.palette(D); teintes[modele] = i % P.size()
	if auto != null: auto.code(); return
	for n in mats_n: for m in mats_n[n]: if m.get_meta("peint", false): m.set_shader_parameter("paint", P[teintes[modele]])
func _piece(sc: Node, n: String, parent: Node3D, mats: Dictionary) -> void:
	for c in sc.find_children("*", "MeshInstance3D", true, false):
		if c.name != n: continue
		var mi := MeshInstance3D.new(); mi.mesh = c.mesh; parent.add_child(mi); if not noeuds.has(n): noeuds[n] = []
		noeuds[n].append(mi)
		for i in c.mesh.get_surface_count(): var k: String = c.mesh.surface_get_material(i).resource_name; _pose_mat(mi, i, k, n, mats)
func _pose_mat(mi: MeshInstance3D, i: int, k: String, n: String, mats: Dictionary) -> void:
	var q := k + "/" + n
	if not mats.has(q):
		mats[q] = _mat(k); mats[q].set_meta("piece", n); mats[q].set_meta("nom", k); if not mats_n.has(n): mats_n[n] = []
		mats_n[n].append(mats[q]); if n.begins_with("roue") and mats[q] is ShaderMaterial: mats[q].set_shader_parameter("y0", FR if n == "roue_av" else RR)
	mi.set_surface_override_material(i, mats[q])

func build(k := "tmax") -> void:
	if not dispo(k): k = "tmax"      # modele absent de cette version : la moto de base plutot qu'une panne
	var box_on: bool = box_case != null and box_case.visible
	for c in get_children(): if c != deg: remove_child(c); c.queue_free()
	noeuds.clear(); mats_n.clear()
	auto = null; modele = k; if Auto.AUTOS.has(k): _build_auto(k, box_on); return
	D = MOTOS[k]; VMAX = D.vmax; M = D.m; H = D.h; EMP = D.emp; FMAX = D.f; PMAX = D.p; FZ = D.fz; RZ = D.rz; FR = D.fr; RR = D.rr; RAKE = D.rake; RA = D.ra; drag = (PMAX / VMAX - ROLL) / (VMAX * VMAX); feux.clear(); steer_x = Transform3D.IDENTITY
	root = Node3D.new(); add_child(root); chassis = Node3D.new(); root.add_child(chassis); bars = Node3D.new(); chassis.add_child(bars); fork = Node3D.new(); root.add_child(fork)
	fwheel = Node3D.new(); fwheel.position = Vector3(0, FR, FZ); fork.add_child(fwheel); rwheel = Node3D.new(); rwheel.position = Vector3(0, RR, RZ); root.add_child(rwheel)
	var f := "res://models/m_%s_0.glb" % k; if not Gfx.PC or not ResourceLoader.exists(f): f = "res://models/m_%s_1.glb" % k
	var sc: Node = (load(f) as PackedScene).instantiate(); var mats := {}; var av: Node3D = bars if k in ["cuxi", "vmax"] else chassis; var ph: Node3D = bars if k == "vmax" else chassis      # retroviseurs et phare fixes au guidon
	for q in [["corps", chassis], ["fourche", fork], ["guidon", bars], ["roue_av", fwheel], ["roue_ar", rwheel], ["retro_g", av], ["retro_d", av], ["bulle", chassis], ["opt_g", ph], ["opt_d", ph], ["gb", fork], ["clig_g", ph], ["clig_d", ph], ["clig_ag", chassis], ["clig_ad", chassis]]: _piece(sc, q[0], q[1], mats)
	sc.free(); Perso.moto(self); var blk := mat(Color(0.018, 0.018, 0.02), 0.5)
	# plaque algerienne, sur le support d'origine
	_plaque(D.plate[0], D.plate[1], blk)
	glow_mat = StandardMaterial3D.new(); glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; glow_mat.albedo_texture = City.tx("glow"); glow_mat.albedo_color = Color(1, 0.08, 0.04, 0.03)
	var t: Vector3 = D.tail; var gg := Geo.new(); gg.quad(glow_mat, t + Vector3(-0.30, -0.22, 0.05), t + Vector3(0.30, -0.22, 0.05), t + Vector3(0.30, 0.22, 0.05), t + Vector3(-0.30, 0.22, 0.05)); gg.node(chassis, false)
	if nu: _couche(); return
	head_light = SpotLight3D.new(); head_light.position = D.light + Vector3(0, 0, -0.10); head_light.rotation.x = -0.13; head_light.spot_range = 85.0; head_light.spot_angle = 38.0; head_light.light_energy = 0.0; head_light.light_color = Color(1, 0.95, 0.86); head_light.shadow_enabled = Gfx.PC; chassis.add_child(head_light)
	if not Gfx.PC: var sh := Geo.new(); sh.quad(Life.blob(), Vector3(-0.55, 0.025, 1.25), Vector3(0.55, 0.025, 1.25), Vector3(0.55, 0.025, -1.25), Vector3(-0.55, 0.025, -1.25)); sh.node(self, false)
	# --- caisse de livraison ---
	box_case = Node3D.new(); box_case.position = D.box; chassis.add_child(box_case); var cg := Geo.new(); var red := mat(Color(0.42, 0.025, 0.02), 0.42); var refl := mat(Color(0.85, 0.85, 0.82), 0.3)
	cg.box(red, Vector3.ZERO, Vector3(0.42, 0.33, 0.40), Color.WHITE, 1.0, 0.0, true); cg.box(blk, Vector3(0, 0.155, 0), Vector3(0.40, 0.01, 0.38)); cg.box(refl, Vector3(0, -0.12, 0), Vector3(0.425, 0.025, 0.405)); cg.box(blk, Vector3(0, -0.185, 0), Vector3(0.34, 0.05, 0.34), Color.WHITE, 1.0, 0.0, true); cg.node(box_case)
	var l := Label3D.new(); l.text = "DZAIR"; l.font = load("res://assets/Tajawal-Bold.ttf"); l.font_size = 60; l.pixel_size = 0.0014; l.outline_size = 0; l.position = Vector3(0, 0.03, 0.204); l.shaded = true; box_case.add_child(l); couv = Node3D.new(); couv.position = Vector3(0, 0.162, -0.205); box_case.add_child(couv); var cv := Geo.new(); cv.box(blk, Vector3(0, 0.013, 0.205), Vector3(0.44, 0.03, 0.42)); cv.node(couv); box_case.visible = box_on
	_rider()
	if deg == null: deg = Degats.new(); deg.bike = self; add_child(deg)
	deg.charge(); deg.applique(); _couche()
## voiture : memes noeuds que la moto, le modele et la conduite viennent d'auto.gd
func _build_auto(k: String, box_on: bool) -> void:
	D = Auto.AUTOS[k].duplicate(); D.hip = Veh.INFO[k].seat; D.tilt = -0.12; D.tiltv = 0.0; D.inc = 43.0; D.box = Vector3(0, 0.9, Veh.INFO[k].L * 0.5 - 0.4); RAKE = Vector3.UP; RA = Vector3.ZERO; feux.clear(); steer_x = Transform3D.IDENTITY; lean = 0.0; wheelie = 0.0; leve = 0.0; pitch = 0.0; head_light = null
	root = Node3D.new(); add_child(root); chassis = Node3D.new(); root.add_child(chassis); bars = Node3D.new(); chassis.add_child(bars); fork = Node3D.new(); root.add_child(fork); fwheel = Node3D.new(); fork.add_child(fwheel); rwheel = Node3D.new(); root.add_child(rwheel)
	auto = Auto.new(self, k); auto.construit(); box_case.visible = box_on
	if nu: _couche(); return
	if deg == null: deg = Degats.new(); deg.bike = self; add_child(deg)
	deg.charge(); deg.applique(); _couche(); if city != null: auto.pose_sol()
## les vehicules ont leur propre couche : ils recoivent les reflets de la rue sans y figurer
func _couche() -> void:
	for n in find_children("*", "GeometryInstance3D", true, false): n.layers = Reflets.COUCHE
var nuit := 0.0
func _plaque(at: Vector3, tilt: float, blk: Material) -> void:
	var ph := Node3D.new(); ph.transform = Transform3D(Basis(Vector3.RIGHT, tilt), at); chassis.add_child(ph)
	var pg := Geo.new(); pg.box(blk, Vector3(0, 0, -0.004), Vector3(0.196, 0.146, 0.008)); pg.box(mat(Color(1, 1, 1), 0.45), Vector3(0, 0, 0.003), Vector3(0.186, 0.136, 0.006), Color(0.72, 0.44, 0.015))
	pg.node(ph, false)
	for k in 2: var pl := Label3D.new(); pl.text = ["02947", "126 06"][k]; pl.font = load("res://assets/Tajawal-Bold.ttf"); pl.font_size = 96; pl.pixel_size = 0.00056; Gfx.police(pl); pl.modulate = Color(0.03, 0.03, 0.03); pl.outline_size = 0; pl.position = Vector3(0, 0.029 - k * 0.058, 0.0068); pl.shaded = true; pl.double_sided = false; ph.add_child(pl)

func _rider() -> void:
	rider = Rider.new(); chassis.add_child(rider)
	var helm := pbr(Color(0.020, 0.021, 0.024), 0.16, 0.0, 0.5); var visor := pbr(Color(0.02, 0.022, 0.026), 0.04, 0.3, 0.9)
	rider.build(helm, visor, null, chaussure); pose_rider(0.0)
var chaussure := "tn"

var main := {}; var vers := Vector3.INF; var vers_k := 0.0; var vers_d := 0.0      # main libre {k, p, fx, fy, serre, w} et regard impose (controle de police)
func pose_rider(_dt: float) -> void:
	if auto != null: auto.pose(_dt); return
	if rider.get_parent() != chassis: return      # il est a pied
	var f := clampf(absf(v) / 25.0, 0.0, 1.0); _corps(_dt); var sport: float = clampf((D.inc - 43.0) / 8.0, 0.0, 1.0)
	var hip: Vector3 = D.hip + Vector3(lean * lerpf(0.07, 0.13, sport) + co_l * 0.5, -clampf(bump, -0.03, 0.03) * 0.5 + co_h, clampf(acc, -9.0, 6.0) * 0.004)
	var tilt: float = D.tilt + D.tiltv * f - wheelie * 0.25 - pitch * 0.5 + co_t + 0.010 * sin(Time.get_ticks_msec() * 0.0021)
	var hands := []; var ft := []; var down := 1.0 - smoothstep(0.4, 2.0, absf(v))
	for sg in [-1.0, 1.0]:      # gauche puis droite
		var c := Vector3(D.grip.x * sg, D.grip.y, D.grip.z); var ax := Vector3(D.gax.x, D.gax.y * sg, D.gax.z * sg)
		hands.append([steer_x * c, steer_x.basis * ax])
		var an := Vector3(D.foot.x * sg, D.foot.y, D.foot.z); var fa: float = D.fa
		if sg < 0.0: an = an.lerp(D.sol, down); fa = lerpf(fa, 0.0, down)
		ft.append([an, fa])
	if main.get("w", 0.0) > 0.0:
		var k: int = main.k; var P0 := Rider.prise(hands[k][1], k); var w := smoothstep(0.0, 1.0, main.w); var q0 := _repere(P0[0], P0[1]).get_rotation_quaternion(); var q1 := _repere(main.fx, main.fy).get_rotation_quaternion(); var B := Basis(q0.slerp(q1, w)); hands[k] = [(hands[k][0] as Vector3).lerp(main.p, w), B.x, B.y, lerpf(1.0, main.serre, w)]
	vers_k = move_toward(vers_k, 1.0 if vers != Vector3.INF else 0.0, _dt * 2.4); if vers != Vector3.INF: var z := chassis.global_transform.affine_inverse() * vers; vers_d = lerp_angle(vers_d, clampf(atan2(-z.x, -(z.z - D.hip.z)), -1.25, 1.25), 1.0 - exp(-_dt * 7.0))
	var look := Basis(Vector3.UP, vers_d * smoothstep(0.0, 1.0, vers_k)) * Basis(Vector3.UP, clampf(-steer * 0.30 - lean * 0.42, -0.62, 0.62) + tete) * Basis(Vector3.BACK, lean * 0.62 - co_l * 1.2) * Basis(Vector3.RIGHT, -0.05 - co_t * 0.55 - 0.46 * smoothstep(0.0, 1.0, bas))
	(rider as Rider).pole = D.pole; (rider as Rider).ecart = Vector2(maxf(-lean, 0.0), maxf(lean, 0.0)) * sport * 0.9; (rider as Rider).pose(hip, tilt, -lean * 0.35 + co_l * 1.6, hands, ft, look)

## le corps a son propre poids : il plonge au freinage, recule a la reprise, part vers l'exterieur a l'entree d'un virage, rebondit sur les bosses, puis revient sur ses appuis
var co_t := 0.0; var co_tv := 0.0; var co_l := 0.0; var co_lv := 0.0; var co_h := 0.0; var co_hv := 0.0; var tete := 0.0; var tete_b := 0.0; var tete_t := 4.0
func _corps(dt: float) -> void:
	var h := minf(dt, 0.034); if h <= 0.0: return
	co_tv += ((-clampf(acc, -9.5, 7.0) * 0.0165 - co_t) * 62.0 - co_tv * 10.0) * h; co_t = clampf(co_t + co_tv * h, -0.16, 0.22)
	co_lv += ((clampf(-lean_v * 0.030, -0.06, 0.06) - co_l) * 70.0 - co_lv * 11.0) * h; co_l = clampf(co_l + co_lv * h, -0.06, 0.06)
	co_hv += ((-clampf((zfv + zrv) * 0.5, -1.2, 1.2) * 0.020 - co_h) * 120.0 - co_hv * 13.0) * h; co_h = clampf(co_h + co_hv * h, -0.035, 0.035)
	# la tete : a l'arret il regarde autour de lui, en ligne droite un coup d'oeil au retroviseur de temps en temps
	tete_t -= dt; var sp := absf(v)
	if tete_t <= 0.0:
		if sp < 0.8: tete_b = 0.0 if absf(tete_b) > 0.1 and randf() < 0.5 else randf_range(0.35, 0.95) * (1.0 if randf() < 0.5 else -1.0); tete_t = randf_range(1.3, 4.2)
		elif tete_b != 0.0: tete_b = 0.0; tete_t = randf_range(7.0, 16.0)
		elif sp > 6.0 and absf(lean) < 0.10: tete_b = randf_range(0.34, 0.50) * (1.0 if randf() < 0.65 else -1.0); tete_t = randf_range(0.45, 0.75)
		else: tete_t = 2.0
	elif sp > 1.5 and absf(tete_b) > 0.55: tete_b = 0.0
	tete = lerpf(tete, tete_b, 1.0 - exp(-dt * (5.5 if sp > 1.0 else 3.0)))
static func _repere(x: Vector3, y: Vector3) -> Basis: var a := x.normalized(); var b := (y - a * y.dot(a)).normalized(); return Basis(a, b, a.cross(b))
func reset_to(p: Vector3, y: float) -> void:
	position = p; yaw = y; v = 0.0; shown = 0.0; slip = 0.0; lean = 0.0; wheelie = 0.0; leve = 0.0; lev_v = 0.0; pitch = 0.0; slope = 0.0; fall = 0.0; bump = 0.0; bump_v = 0.0; thr = 0.0; brk = 0.0; rel = null; lean_v = 0.0; wheel_v = 0.0; acc = 0.0; lat = 0.0; zf = 0.0; zfv = 0.0; zr = 0.0; zrv = 0.0; skid_f = 0.0; skid_r = 0.0; over = 0.0; gy = city.ground_y(p); curb = gy - city.base_y(p); position.y = gy; rotation = Vector3(0, yaw, 0)
	root.transform = Transform3D.IDENTITY; chassis.transform = Transform3D.IDENTITY; if rider.get_parent() != chassis: rider.reparent(chassis, false)
	if auto != null: auto.pose_sol(); return
	rider.transform = Transform3D.IDENTITY; rider.fondu_k = 1.0; pose_rider(0.0)      # remis en selle avant la fin du relevage : il ne garde rien de sa pose au sol

var curb := 0.0; var edge := 0.0
func fwd() -> Vector3: return Vector3(-sin(yaw), 0, -cos(yaw))
func vel_dir() -> Vector3: return Vector3(-sin(yaw + slip), 0, -cos(yaw + slip))

func tick(dt: float) -> void:
	var p0 := position; p_av = p0; pas = dt; _tick(dt); deg.tick(dt)
	shown = lerpf(shown, position.distance_to(p0) / maxf(dt, 0.0001), 1.0 - exp(-dt * 9.0))
	if fall <= 0.0 and absf(v) > shown + 6.0 and hit_force > 0.0: v = move_toward(v, shown * signf(v), dt * 30.0)      # bloque : la vitesse interne suit le reel

## aide en virage : guidon ou volant tenu a fond, l'allure descend d'elle-meme vers celle qui permet de tourner court ; rien sur une grande voie rapide, ni pour changer de file
var tour := 0.0
func _tour(dt: float) -> float:      # 0 : rien, 1 : il faut ralentir
	var sp := absf(v); var tenu := smoothstep(0.55, 0.95, absf(in_steer)) if v > 2.0 and not in_wheelie else 0.0
	tour = move_toward(tour, tenu, dt * (4.0 if tenu > tour else 7.0)); var vs := 7.6 if auto != null else 8.6
	return tour * smoothstep(vs, vs + 2.6, sp) * (1.0 - smoothstep(21.0, 27.0, sp)) * clampf(1.15 - wet * 0.3, 0.6, 1.0)
func _tick(dt: float) -> void:
	hit_force = 0.0
	if auto != null: auto.tick(dt); return
	if fall > 0.0: _tick_fall(dt); return
	var sp := absf(v); var M: float = self.M + surcharge      # le passager compte dans les reprises et le freinage
	# --- commandes : la main n'est pas un interrupteur ---
	thr = move_toward(thr, in_gas, dt * (5.0 if in_gas > thr else 9.0)); brk = move_toward(brk, in_brake, dt * (5.5 if in_brake > brk else 10.0))
	# --- charge sur chaque roue : le freinage charge l'avant, l'acceleration charge l'arriere ---
	var tr := clampf(-acc / G * H / EMP, -0.42, 0.42); nf = lerpf(nf, 0.49 + tr, 1.0 - exp(-dt * 12.0)); nr = 1.0 - nf
	surf = move_toward(surf, 0.62 if life.chau.gravier(position.x, position.z) else lerpf(0.94, 0.80, wet) if curb > 0.05 else 1.0, dt * 8.0)      # gravier, carrelage du trottoir, enrobe
	mu_vu = surf * (lerpf(1.30, 0.86, minf(wet, 1.0)) - 0.24 * smoothstep(0.55, 1.15, wet) * smoothstep(4.0, 16.0, sp)); var mu := mu_vu; var W := M * G * cos(atan(slope))
	# --- effort lateral demande par l'inclinaison ---
	var low := steer * 1.15 * v / 1.55 * lerpf(0.95, 0.28, smoothstep(1.0, 12.0, sp))
	var high := G * tan(lean) / maxf(sp, 5.0) * lerpf(1.85, 1.28, smoothstep(9.0, 24.0, sp)) * signf(v)      # guidage vif en ville, plus pose sur la rocade
	var rate := lerpf(low, high, smoothstep(3.0, 8.0, sp)) * (1.0 - minf(wheelie * 1.2, 0.85)); var rmax := 0.90 * mu * G / maxf(sp, 2.0); rate = clampf(rate, -rmax, rmax)      # le guidon seul ne fait jamais decrocher les pneus
	var fy := absf(rate) * sp * M; var cap_f := mu * nf * W; var cap_r := mu * nr * W
	# --- efforts en long : chaque pneu partage son adherence entre virage et freinage ---
	var rest_f := sqrt(maxf(0.04, 1.0 - pow(minf(fy * nf / maxf(cap_f, 1.0), 0.98), 2.0))) * cap_f; var rest_r := sqrt(maxf(0.04, 1.0 - pow(minf(fy * nr / maxf(cap_r, 1.0), 0.98), 2.0))) * cap_r
	var drive := 0.0; var fb := 0.0; var rb := 0.0
	if thr > 0.0 and brk < 0.5 and not deg.mort and not sec: drive = minf(FMAX, PMAX / maxf(sp, 3.0)) * thr * deg.k_moteur * (1.0 - 0.18 * usure)
	if v > 0.15:
		fb = brk * 0.96 * M * G * 0.82 * deg.k_frein; rb = brk * 0.96 * M * G * 0.36      # freins couples : 82 % / 36 % du poids a fond ; l'antiblocage retient l'arriere
	elif in_brake > 0.0: drive = -520.0 * in_brake if v > -2.4 else 0.0      # marche arriere, au pas
	var lk_f := clampf((fb - rest_f) / maxf(rest_f, 60.0), 0.0, 1.0); var lk_r := clampf(rb / maxf(rest_r, 60.0) - 1.0, 0.0, 1.0) * lerpf(0.10, 0.45, minf(wet, 1.0)) + clampf(absf(drive) / maxf(rest_r, 60.0) - 1.0, 0.0, 1.0) * lerpf(0.04, 0.30, wet)      # antipatinage : la roue ne patine un peu que sous la pluie
	skid_f = lerpf(skid_f, lk_f, 1.0 - exp(-dt * 14.0)); skid_r = lerpf(skid_r, lk_r, 1.0 - exp(-dt * 10.0))
	fb = minf(fb, rest_f * 0.97); rb = minf(rb, rest_r * lerpf(1.0, 0.82, skid_r)); drive = clampf(drive, -rest_r, rest_r * lerpf(1.0, 0.85, skid_r))
	var aide := _tour(dt); drive *= 1.0 - 0.95 * aide if drive > 0.0 else 1.0
	var F := drive - fb - rb - M * 4.6 * aide * (1.0 if v > 0.0 else 0.0)
	if sp > 0.05: F -= signf(v) * (ROLL + drag * v * v + (260.0 * smoothstep(1.0, 7.0, sp) if thr < 0.05 else 0.0) + (700.0 if curb > 0.05 and sp > 9.0 else 0.0))      # frein moteur gaz coupes
	F -= M * G * slope
	var pv := v; v += F / M * dt
	if in_brake > 0.0 and pv > 0.0 and v < 0.0: v = 0.0
	if in_gas <= 0.0 and in_brake <= 0.0 and absf(v) < 0.3 and absf(slope) < 0.25: v = 0.0
	acc = lerpf(acc, (v - pv) / maxf(dt, 0.0001) + G * slope, 1.0 - exp(-dt * 16.0))
	# --- inclinaison : le scooter a une inertie, il bascule d'autant moins vite qu'il roule vite ---
	steer = move_toward(steer, in_steer * (0.72 + 0.28 * absf(in_steer)), dt * lerpf(2.3, 1.35, smoothstep(10.0, 24.0, sp)) * (4.6 if signf(in_steer) == signf(steer) or in_steer == 0.0 else 7.0))
	var maxl := deg_to_rad(lerpf(18.0, D.inc, smoothstep(1.5, 9.0, sp))) * lerpf(1.0, 0.80, wet) * lerpf(1.0, 0.86, brk)
	var kl := lerpf(230.0, 105.0, smoothstep(6.0, 30.0, sp)); lean_v += ((steer * maxl + deg.tire * smoothstep(3.0, 12.0, sp) - lean) * kl - lean_v * 2.0 * sqrt(kl) * 0.86) * dt; lean = clampf(lean + lean_v * dt, -0.95, 0.95)
	# --- glisse : la trajectoire suit le cap tant que les pneus fournissent l'effort lateral ---
	yaw -= rate * dt
	if sp > 2.5 and v > 0.0:
		var amax := mu * G * lerpf(1.0, 0.66, maxf(skid_f * 0.7, skid_r * 0.8)); var kc := lerpf(16.0, 8.5, smoothstep(4.0, 16.0, sp)); var ay := clampf(sp * slip * kc, -amax, amax); lat = ay
		slip += (rate - ay / sp) * dt; var kick := slip * skid_r * lerpf(2.6, 0.6, smoothstep(0.12, 0.45, absf(slip))); slip += kick * dt; yaw -= kick * dt * 0.6      # roue arriere bloquee : l'arriere chasse
		over = maxf(0.0, over + ((absf(slip) - 0.42) * 3.0 if absf(slip) > 0.42 else -2.0) * dt)
		if absf(slip) > 0.12: v -= amax * absf(sin(slip)) * 0.8 * dt
		slip = clampf(slip, -0.75, 0.75)
		if over > 0.55 and sp > seuil(): over = 0.0; fall_dir = 1.0 if lean >= 0.0 else -1.0; hit_force = 6.0; crash(Vector2(vel_dir().x, vel_dir().z) * 0.4, true); return      # perte d'adherence prolongee : chute par glissade
	else: slip = lerpf(slip, 0.0, 1.0 - exp(-dt * 9.0)); lat = rate * sp; over = 0.0
	# --- roue arriere : un vrai balancier, il faut garder du gaz ---
	var tw := in_wheelie and v > 3.5 and in_gas > 0.0 and in_brake <= 0.0; var up := (0.62 + 0.05 * sin(Time.get_ticks_msec() * 0.006)) if tw else 0.0
	wheel_v += ((up - wheelie) * (22.0 if tw else 34.0) - wheel_v * (7.5 if tw else 3.4)) * dt; wheelie += wheel_v * dt
	if wheelie < 0.0: zfv += clampf(-wheel_v * 0.75, 0.0, 1.1); wheelie = 0.0; wheel_v = 0.0      # la roue avant retombe : la fourche encaisse
	# --- moteur : variateur, le regime monte d'abord puis reste au couple ---
	var want := 0.16 + (0.62 * thr * smoothstep(-0.5, 5.0, sp + thr * 3.0) if thr > 0.0 else 0.0); want = maxf(want, 0.16 + 0.84 * maxf(0.0, sp - 15.0) / (VMAX - 15.0) * lerpf(0.72, 1.0, thr)); want += skid_r * 0.2 * thr
	rpm = lerpf(rpm, clampf(want, 0.14, 1.08), 1.0 - exp(-dt * (5.0 if want > rpm else 2.6))); load_e = lerpf(load_e, thr, 1.0 - exp(-dt * 9.0))
	# --- deplacement et collisions ---
	position += vel_dir() * v * dt; sp = absf(v)
	if not libre: _franchit(); _collide()
	if fall > 0.0: return
	var ng := city.base_y(position); var nc := city.ground_y(position) - ng; var f := fwd()      # le relief porte la moto, les bordures la secouent
	var s0 := slope; slope = lerpf(slope, clampf((city.base_y(position + f) - city.base_y(position - f)) * 0.5, -0.4, 0.4), 1.0 - exp(-dt * 10.0))
	if deg.voile_av > 0.0 and sp > 1.0: zfv += sin(spin_f) * deg.voile_av * 0.05 * minf(1.0, sp / 12.0)      # jante voilee : la direction bat
	if absf(nc - curb) > 0.01: var hit := (nc - curb) * 8.0 * clampf(sp / 6.0, 0.3, 1.8); zfv += hit; zrv += hit * 0.7
	curb = lerpf(curb, nc, 1.0 - exp(-dt * 26.0)); gy = ng + curb
	# --- relief de la chaussee : chaque roue passe a son tour sur le dos d'ane ou dans le trou
	var ha: float = life.chau.releve(position.x + f.x * 0.66, position.z + f.z * 0.66); var hb: float = life.chau.releve(position.x - f.x * 0.66, position.z - f.z * 0.66); var kh := clampf(sp / 7.0, 0.35, 2.4)
	if ha != rel_a: zfv += clampf(ha - rel_a, -0.05, 0.05) * 11.0 * kh; if ha < -0.02 and rel_a >= -0.02 and sp > 9.0: lean_v += randf_range(-0.12, 0.12) * minf(1.0, sp / 22.0); secousse = maxf(secousse, minf(1.0, sp / 20.0))
	if hb != rel_b: zrv += clampf(hb - rel_b, -0.05, 0.05) * 10.0 * kh
	if ha > 0.03 and sp > 9.0: secousse = maxf(secousse, minf(1.0, (sp - 6.0) / 14.0)); v -= signf(v) * minf(absf(v), (sp - 9.0) * 0.45 * dt * 4.0)      # un dos d'ane pris vite casse l'elan
	rel_a = ha; rel_b = hb; rel_m = lerpf(rel_m, (ha + hb) * 0.5, 1.0 - exp(-dt * 30.0)); secousse = maxf(0.0, secousse - dt * 1.8)
	position.y = gy + rel_m
	# --- suspensions : ressort et amortisseur sur chaque roue ; la route n'est jamais parfaitement lisse ---
	way += sp * dt; var ru := (sin(way * 1.9) + 0.7 * sin(way * 4.3 + 1.0) + 0.5 * sin(way * 9.7)) * 0.0020 * minf(1.0, sp / 9.0); var ru2 := (sin((way - EMP) * 1.9) + 0.7 * sin((way - EMP) * 4.3 + 1.0) + 0.5 * sin((way - EMP) * 9.7)) * 0.0020 * minf(1.0, sp / 9.0)
	if sp > 5.0 and randf() < dt * 0.9: var h0 := randf_range(0.10, 0.42) * minf(1.0, sp / 18.0); zfv += h0; zrv += h0 * 0.8      # plaques, raccords, nids-de-poule
	var cmp := (slope - s0) / maxf(dt, 0.001) * sp * 0.0035 + (1.0 / maxf(cos(lean), 0.6) - 1.0) * 0.07      # compression en bas de cote et en virage
	var tf := clampf(-acc / G * 0.085, -0.045, 0.092) + cmp + ru - wheelie * 0.10; var tr2 := clampf(acc / G * 0.070, -0.055, 0.05) + cmp + ru2 + wheelie * 0.05
	zfv += ((tf - zf) * 235.0 - zfv * 15.0) * dt; zrv += ((tr2 - zr) * 265.0 - zrv * 16.0) * dt; zf = clampf(zf + zfv * dt, -0.055, 0.10); zr = clampf(zr + zrv * dt, -0.055, 0.075)
	pitch = (zf - zr) / EMP; bump = (zf + zr) * 0.5
	if Gfx.PC:      # freinage a fond sur le sec : l'arriere se deleste et decolle un peu ; pleine reprise d'une grosse moto : l'avant s'allege
		var g1 := -acc / G; var w1 := smoothstep(0.84, 1.06, g1) * (0.15 if D.inc > 48.0 else 0.07) * smoothstep(5.0, 11.0, sp) * (1.0 - minf(wet * 1.6, 1.0)) * (1.0 - smoothstep(0.08, 0.35, absf(lean))); var w2 := smoothstep(0.62, 0.98, -g1) * 0.13 * (1.0 - smoothstep(20.0, 34.0, sp)) if wheelie < 0.02 and v > 1.0 else 0.0
		lev_v += ((w1 - w2 - leve) * (60.0 if w1 - w2 != 0.0 else 150.0) - lev_v * (11.0 if w1 - w2 != 0.0 else 13.0)) * dt; var l0 := leve; leve = clampf(leve + lev_v * dt, -0.17, 0.19)
		if absf(l0) > 0.02 and l0 * leve <= 0.0: lev_v *= 0.15; if l0 > 0.0: zrv += minf(absf(l0) * 5.0, 0.7)
		if l0 < -0.02 and leve >= -0.005: zfv += 0.5
	_visual(dt)

func _visual(dt: float) -> void:
	if auto != null: auto.visuel(dt); return
	rotation = Vector3(atan(slope), yaw, 0)
	root.transform = Transform3D(Basis(Vector3.BACK, -lean), Vector3.ZERO)
	var piv := Vector3(0, 0.0, RZ); var B := Basis(Vector3.RIGHT, wheelie)
	root.transform = root.transform * Transform3D(B, piv - B * piv)
	if leve != 0.0: var p2 := Vector3(0, 0, FZ if leve > 0.0 else RZ); var B2 := Basis(Vector3.RIGHT, -leve); root.transform = root.transform * Transform3D(B2, p2 - B2 * p2)
	chassis.transform = Transform3D(Basis(Vector3.RIGHT, -pitch), Vector3(0, -zr - RZ * pitch, 0))      # la caisse repose sur ses deux suspensions
	spin_f = fposmod(spin_f - v * dt / FR * (1.0 - skid_f), TAU); spin = fposmod(spin - v * dt / RR * (1.0 - skid_r * 0.95 * signf(brk)) - (skid_r * thr * 22.0 * dt), TAU); fwheel.basis = Basis(Vector3.BACK, 0.035 * deg.voile_av) * Basis(Vector3.RIGHT, spin_f) * Basis(Vector3.BACK, 0.03 * deg.voile_av); rwheel.basis = Basis(Vector3.RIGHT, spin) * Basis(Vector3.BACK, 0.03 * deg.voile_ar)
	sa_v = lerpf(sa_v, -steer * lerpf(0.42, 0.035, smoothstep(1.0, 11.0, absf(v))) + clampf(lean_v * 0.035, -0.09, 0.09) * smoothstep(5.0, 12.0, absf(v)) + slip * 0.8 * smoothstep(0.08, 0.3, absf(slip)), 1.0 - exp(-dt * 14.0)); var sa := sa_v - deg.tire * 0.9      # contre-braquage
	var SB := Basis(RAKE, sa); steer_x = Transform3D(SB, RA - SB * RA); fork.transform = steer_x; bars.transform = steer_x
	pose_rider(dt)

## contact : cv = vitesse de l'obstacle, mr = part de l'echange de quantite de mouvement (1 : obstacle fixe)
## au bout d'un pont, une rue part de cote : le garde-corps s'ouvre sur sa chaussee
func _sortie(p: Vector2) -> bool:
	var q := city.K.nearest(p, [], position.y); return not q.is_empty() and q[4] < city.K.half(q[0]) + 0.6
var pas := 0.016
var surf := 1.0; var rel_a := 0.0; var rel_b := 0.0; var rel_m := 0.0; var secousse := 0.0      # adherence du sol, relief sous chaque roue, secousse ressentie
func _push(n: Vector2, pen: float, soft := false, cv := Vector2.ZERO, mr := 1.0, h0 := 0.0, h1 := 1.4) -> float:
	position.x += n.x * pen; position.z += n.y * pen
	var d := vel_dir(); var V := Vector2(d.x, d.z) * v; var vn := -(V - cv).dot(n)
	if vn <= 0.0: return 0.0
	hit_force = maxf(hit_force, vn); var Vr := V - cv; deg.choc(n, vn, Vr + n * vn, h0, h1, pas)
	var f3 := fwd(); var f2 := Vector2(f3.x, f3.z); var side := n.dot(Vector2(-f2.y, f2.x))
	if vn > (9.5 if modele != "cuxi" else 8.0) and not soft and absf(v) > seuil(): crash(n); return vn      # chute seulement au-dessus de 100 km/h, 80 en CUXi
	V += n * vn * 1.12 * mr      # la vitesse normale est rendue a l'obstacle, le reste glisse le long
	V *= 0.985 if vn < 3.0 else 0.94 if vn < 7.0 else 0.72      # gros choc sans chute : la moto perd beaucoup de vitesse
	lean_v += clampf(side * vn * 0.55, -3.0, 3.0); zfv += minf(vn * 0.06, 0.5) * absf(n.dot(f2))
	var sg := signf(v) if absf(v) > 0.1 else 1.0; var nv := V.length()
	if V.dot(f2) * sg < -0.2: v = V.dot(f2); slip = 0.0; return vn      # rebond en arriere
	if nv > 0.8 or nv > 0.004 and absf(v) < 1.5:      # a l'arret contre un mur, une voiture ou une barriere : il se degage le long au lieu de rester colle
		var ty := atan2(-V.x * sg, -V.y * sg); yaw = lerp_angle(yaw, ty, 0.30 if mr > 0.95 else 0.12); slip = clampf(wrapf(ty - yaw, -PI, PI), -0.35, 0.35) * 0.6
	v = nv * sg if nv > (0.15 if thr < 0.05 and in_brake <= 0.0 else 0.004) else 0.0
	return vn

## a grande vitesse, ou quand l'image ralentit, un pas de calcul peut depasser l'epaisseur d'un mur : il s'arrete devant, jamais de l'autre cote
var p_av := Vector3.ZERO
func _franchit() -> void:
	var a := Vector2(p_av.x, p_av.z); var b_ := Vector2(position.x, position.z); var L := a.distance_to(b_); if L < 0.45 or L > 8.0: return
	var k := city.degage(a, b_); if k < 1.0: var q := a.lerp(b_, maxf(0.0, k - 0.06 / L)); position.x = q.x; position.z = q.y
func _collide() -> void:
	var p := Vector2(position.x, position.z); var R := 0.55
	var C := city.cell(p)
	for w in C[0]:
		var A: Vector2 = w[0]; var B: Vector2 = w[1]; var q := Geometry2D.get_closest_point_to_segment(p, A, B); var d := p - q; var L := d.length()
		var R2: float = R + (w[2] if w[3] == 5 else 0.0); if L > R2: continue
		if L < 0.0001: var t := (B - A).normalized(); d = Vector2(-t.y, t.x); L = 1.0; q = p; _push(d, R2)
		else: _push(d / L, R2 - L, w[3] == 3 and absf(v) < 14.0, Vector2.ZERO, 1.0, 0.15 if w[3] == 5 else 0.0, 0.85 if w[3] in [3, 5] else 1.4)
		if fall > 0.0: return
		p = Vector2(position.x, position.z)
	for c in C[1]:
		var d := p - Vector2(c.x, c.y); var L := d.length(); var rr: float = c.z + 0.4
		if L < rr and L > 0.001: _push(d / L, rr - L); if fall > 0.0: return
	var hp := city.hillroad.push(p)
	if not hp.is_empty():
		_push(hp[0], hp[1])
		if fall > 0.0: return
	if not city.K.tab.is_empty():      # sur un pont : on reste entre les garde-corps
		var td := city.K.tablier(position.x, position.y + 0.5, position.z)
		if not td.is_empty() and absf(td[1]) > td[2] - 0.75 and (td[4] > 16.0 or not _sortie(p)): _push(-td[3] * signf(td[1]), absf(td[1]) - (td[2] - 0.75), false, Vector2.ZERO, 1.0, 0.0, 1.05); if fall > 0.0: return
	var lim := Rect2(Carte.X0 + 14.0, Carte.Z0 + 60.0, Carte.X1 - Carte.X0 - 64.0, Carte.Z1 - Carte.Z0 - 150.0) if Carte.VILLE == 0 else Rect2(Carte.X0 + 50.0, Carte.Z0 + 20.0, Carte.X1 - Carte.X0 - 100.0, Carte.Z1 - Carte.Z0 - 40.0)      # bord de la carte
	if not lim.has_point(p): var q := p.clamp(lim.position, lim.end); position.x = q.x; position.z = q.y; v *= 0.9; edge = 1.0
	var bf := fwd()
	for c in life.cars:
		var d0: Vector3 = position - c.pos
		if absf(d0.x) > c.hl + 3.2 or absf(d0.z) > c.hl + 3.2 or absf(d0.y) > 4.0: continue
		var rt: Vector3 = c.dir.cross(Vector3.UP); var hx: float = c.hw + 0.40; var hz: float = c.hl + 0.34
		for o: float in [0.82, -0.82, 0.0]:      # roue avant, roue arriere, milieu : la moto a sa vraie longueur
			var d: Vector3 = position + bf * o - c.pos; var f: float = d.dot(c.dir); var s := d.dot(rt)
			if absf(f) < hz and absf(s) < hx:
				var n: Vector3 = rt * signf(s) if hx - absf(s) < hz - absf(f) else c.dir * signf(f); var pen := minf(hx - absf(s), hz - absf(f)); var cd: Vector3 = c.dir * (minf(c.v, maxf(0.6, absf(v))) if c.chase else c.v); var vn := _push(Vector2(n.x, n.z), pen, false, Vector2(cd.x, cd.z), 0.80 if not c.big else 0.95, 0.18, 0.95 if not c.big else 1.4); if vn > 0.0: life.bump(c, n, vn, position + bf * o)
				if f > 0.0 and not c.fix: c.v = minf(c.v, 0.2); c.stun = maxf(c.stun, 0.4)      # au contact, la voiture s'arrete au lieu de pousser
				break
		if fall > 0.0: return

## vitesse a partir de laquelle un choc fait tomber : 100 km/h, 80 km/h pour la CUXi, plus legere
func seuil() -> float: return 27.8 if modele != "cuxi" else 22.2
func crash(n: Vector2, glisse := false) -> void:
	if auto != null: return      # une voiture ne tombe pas
	var v0 := absf(v)
	dbg = " v=%.1f slip=%.2f lean=%.2f steer=%.1f brk=%.1f choc=%.1f gliss=%s" % [v, slip, lean, in_steer, brk, hit_force, hit_force == 6.0]
	fall = 0.0001; fall_dir = 1.0 if lean >= 0.0 else -1.0; thr = 0.0; brk = 0.0
	var d := vel_dir() * v; fly = Vector3(d.x * 0.45 + n.x * 2.0, 2.6 + absf(v) * 0.09, d.z * 0.45 + n.y * 2.0); v *= 0.94 if glisse else -0.22; wheelie = 0.0
	if glisse: fly = Vector3(d.x * 0.90, 0.6, d.z * 0.90)      # il a perdu l'adherence : moto et pilote filent ensemble sur l'enrobe
	if Gfx.PC:      # corps physique : il part avec une part de l'elan, bas, sans etre lance au loin
		var f := d.normalized() if d.length() > 0.5 else fwd(); var h := minf(v0 * 0.34, 9.5) if not glisse else minf(v0 * 0.80, 21.0)
		fly = f * h + Vector3(n.x, 0, n.y) * (0.8 if not glisse else 0.0) + Vector3.UP * (1.15 + v0 * 0.016 if not glisse else 0.25)
		rider.reparent(self, true); rel = Releve.new(self, fly); rel.physique(d, n, v0, glisse)
	else: rider.reparent(self, true); rel = Releve.new(self, fly)
	deg.chute(fall_dir, absf(d.length())); crashed.emit()

func _tick_fall(dt: float) -> void:
	var m := 2.4 if not rel.et in ["glisse", "pantin"] and in_gas > 0.0 else 1.0; dt *= m; fall += dt; rel.tick(dt)      # gaz : on accelere la remise en selle
	if rel.fini: reset_to(position, yaw)
	elif rel.et in ["glisse", "pantin"] and fall > 14.0: rel.echec = true

func _wall_only() -> void:
	var p := Vector2(position.x, position.z); var hp := city.hillroad.push(p)
	if not hp.is_empty(): position.x += hp[0].x * hp[1]; position.z += hp[0].y * hp[1]
	for w in city.cell(p)[0]:
		var q := Geometry2D.get_closest_point_to_segment(p, w[0], w[1]); var d := p - q; var L := d.length()
		if L > 0.001 and L < 0.5: position.x += d.x / L * (0.5 - L); position.z += d.y / L * (0.5 - L)

func set_light(n: float) -> void:
	nuit = n; if head_light == null: return
	var ph := deg.phares() if deg != null else 1.0; head_light.light_energy = 30.0 * n * ph; head_light.visible = n > (0.05 if Gfx.PC else 0.5) and ph > 0.01; head_light.rotation.y = 0.0 if deg == null else 0.10 * (deg.phare("opt_g") - deg.phare("opt_d")) + deg.tire * 1.2      # une optique cassee deporte le faisceau
	for m in feux: var pc: String = m.get_meta("piece", ""); m.set_shader_parameter("head_e", (1.6 + 4.0 * n) * (deg.phare(pc) if deg != null and pc in ["opt_g", "opt_d"] else 1.0))
func update_tail(night: float) -> void:
	var b := in_brake > 0.0; glow_mat.albedo_color.a = (0.30 if b else 0.02) + 0.10 * night
	var fa := 1.0 if deg == null else 1.0 - 0.8 * smoothstep(0.3, 1.0, deg.g("feu"))
	for m in feux: m.set_shader_parameter("tail_e", (4.5 if b else 0.35 + night) * fa)
