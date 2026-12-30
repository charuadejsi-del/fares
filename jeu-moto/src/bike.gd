class_name Bike
extends Node3D
## Scooter : modele a deux roues (masse, moteur et variateur, transfert de charge, adherence par roue, suspensions, inclinaison) et pilote en cinematique inverse.
## Le joueur donne une intention (gaz, frein, inclinaison) ; les pneus decident de ce qui passe vraiment au sol.
signal crashed
const VMAX := 38.0            # vitesse de pointe atteinte sur le plat (m/s)
const M := 330.0             # scooter + pilote (kg)
const G := 9.81
const H := 0.60              # hauteur du centre de gravite
const EMP := 1.596           # empattement
const FMAX := 2350.0         # poussee maximale au demarrage (N)
const PMAX := 43000.0        # puissance a la roue (W)
const ROLL := 62.0           # resistance au roulement (N)
var drag: float = (PMAX / VMAX - ROLL) / (VMAX * VMAX)      # trainee : la vitesse de pointe est l'equilibre des forces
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
var zf := 0.0; var zfv := 0.0; var zr := 0.0; var zrv := 0.0      # enfoncement des suspensions avant et arriere (m)
var nf := 0.5; var nr := 0.5         # part du poids sur chaque roue
var skid_f := 0.0; var skid_r := 0.0  # 0 : la roue accroche, 1 : elle glisse
var rpm := 0.0; var load_e := 0.0; var over := 0.0; var way := 0.0; var dbg := ""; var libre := false      # libre : sans obstacles (mesures)
var head_light: SpotLight3D
var tail_mat: ShaderMaterial
var head_mat: ShaderMaterial
var glow_mat: StandardMaterial3D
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

const FZ := -0.811            # essieu avant ; l'arriere est a RZ
const RZ := 0.785
const FR := 0.272
const RR := 0.279
const TAILZ := 1.0
const HEADZ := -0.79
const RAKE := Vector3(0, 0.90334, 0.42894)      # axe de direction
const RA := Vector3(0, 0.268, -0.766)           # point de cet axe
const PAINTS := [Color(0.035, 0.13, 0.40), Color(0.45, 0.02, 0.025), Color(0.02, 0.021, 0.024), Color(0.72, 0.72, 0.70)]
var bars: Node3D
var scan_mat: ShaderMaterial
var hand_r := Vector3(0.335, 1.075, -0.185)      # milieu de la poignee droite, guidon droit

func _scan(parent: Node3D, n: String) -> MeshInstance3D:
	var sc: Node = (load("res://models/%s.glb" % n) as PackedScene).instantiate(); var mi := MeshInstance3D.new()
	for c in sc.find_children("*", "MeshInstance3D", true, false): mi.mesh = c.mesh
	if sc is MeshInstance3D: mi.mesh = sc.mesh
	sc.free(); mi.material_override = scan_mat; parent.add_child(mi); return mi

func build() -> void:
	root = Node3D.new(); add_child(root); chassis = Node3D.new(); root.add_child(chassis)
	scan_mat = ShaderMaterial.new(); scan_mat.shader = load("res://shaders/scoot.gdshader"); scan_mat.set_shader_parameter("tex", load("res://models/tex/scoot_t0.png")); scan_mat.set_shader_parameter("rmt", load("res://models/tex/scoot_t0_m.png")); scan_mat.set_shader_parameter("paint", PAINTS[0])
	_scan(chassis, "scoot")
	var blk := mat(Color(0.018, 0.018, 0.02), 0.5); var steel := mat(Color(0.6, 0.61, 0.63), 0.25, 0.9); var rub := mat(Color(0.012, 0.012, 0.012), 0.85); var mir := mat(Color(0.8, 0.84, 0.88), 0.02, 1.0); var alu := mat(Color(0.32, 0.33, 0.34), 0.35, 0.8)
	# --- guidon (tourne avec la roue avant) ---
	bars = Node3D.new(); chassis.add_child(bars); var g := Geo.new()
	for s in [-1.0, 1.0]:
		var r := func(x: float, y: float, z: float) -> Vector3: return Vector3(x * s, y, z)
		g.tube(blk, r.call(0.05, 1.035, -0.285), r.call(0.20, 1.066, -0.225), 0.022, 0.017, 12); g.tube(blk, r.call(0.19, 1.065, -0.228), r.call(0.27, 1.075, -0.203), 0.016, 0.016, 12)
		g.tube(blk, r.call(0.235, 1.071, -0.213), r.call(0.283, 1.076, -0.200), 0.029, 0.027, 16)      # commodo
		g.tube(rub, r.call(0.283, 1.076, -0.200), r.call(0.402, 1.076, -0.166), 0.0165, 0.0165, 14); g.tube(rub, r.call(0.402, 1.076, -0.166), r.call(0.406, 1.076, -0.165), 0.021, 0.021, 14); g.tube(steel, r.call(0.406, 1.076, -0.165), r.call(0.428, 1.076, -0.158), 0.014, 0.012, 12)
		g.tube(blk, r.call(0.225, 1.078, -0.262), r.call(0.262, 1.078, -0.250), 0.024, 0.021, 14)                          # maitre-cylindre
		g.tube(steel, r.call(0.262, 1.076, -0.254), r.call(0.33, 1.070, -0.246), 0.0062, 0.0062, 8); g.tube(steel, r.call(0.33, 1.070, -0.246), r.call(0.415, 1.064, -0.222), 0.0062, 0.0075, 8)      # levier
	var P := []      # capot du guidon
	for j in 9:
		var t := j / 8.0; var row := PackedVector3Array()
		for i in 17:
			var a := lerpf(-1.0, 1.0, i / 16.0); var w := lerpf(0.055, 0.15, smoothstep(0.0, 0.45, t)) * lerpf(1.0, 0.72, smoothstep(0.7, 1.0, t))
			row.append(Vector3(a * w, lerpf(1.035, 1.098, sin(t * PI * 0.62)) - a * a * 0.045, lerpf(-0.155, -0.355, t) + a * a * -0.03))
		P.append(row)
	g.grid(blk, P); g.node(bars)
	# --- colonne et cache sous le guidon ---
	g = Geo.new(); g.tube(blk, Vector3(0, 0.90, -0.43), Vector3(0, 1.05, -0.29), 0.075, 0.055, 18)
	for s in [-1.0, 1.0]:      # miroirs
		var m := Vector3(0.352 * s, 1.267, -0.497); var row := PackedVector3Array(); var bx := Vector3(0.96, 0.22 * s, 0.17 * s).normalized(); var by := Vector3(0, 1, 0.12).normalized()
		for k in 24: var a := TAU * k / 24.0; row.append(m + bx * cos(a) * 0.066 + by * sin(a) * 0.029 * (1.0 + 0.25 * cos(a) * s))
		for k in 22: g.tri(mir, row[0], row[k + 1], row[k + 2])
		var back := PackedVector3Array(); for q in row: back.append(m + (q - m) * 1.12 + Vector3(0, 0, -0.012))
		for k in 24: g.quad(blk, back[(k + 1) % 24], back[k], row[k], row[(k + 1) % 24]); g.tri(blk, m + Vector3(0, 0, -0.03), back[(k + 1) % 24], back[k])
	# plaque algerienne
	var pt := Transform3D(Basis(Vector3.RIGHT, -0.28), Vector3(0, 0.632, 1.078)); var ph := Node3D.new(); ph.transform = pt; chassis.add_child(ph)
	var pg := Geo.new(); pg.box(blk, Vector3(0, 0, -0.004), Vector3(0.196, 0.146, 0.008)); pg.box(mat(Color(1, 1, 1), 0.45), Vector3(0, 0, 0.003), Vector3(0.186, 0.136, 0.006), Color(0.72, 0.44, 0.015)); pg.box(blk, Vector3(0, 0.075, -0.045), Vector3(0.06, 0.05, 0.10)); pg.node(ph, false)
	for k in 2:
		var pl := Label3D.new(); pl.text = ["02947", "126 06"][k]; pl.font = load("res://assets/Tajawal-Bold.ttf"); pl.font_size = 96; pl.pixel_size = 0.00056; pl.modulate = Color(0.03, 0.03, 0.03); pl.outline_size = 0; pl.position = Vector3(0, 0.029 - k * 0.058, 0.0068); pl.shaded = true; pl.double_sided = false; ph.add_child(pl)
	# feux
	tail_mat = pbr(Color(0.55, 0.02, 0.02), 0.12); tail_mat.set_shader_parameter("glow", Color(1.0, 0.06, 0.04)); tail_mat.set_shader_parameter("glow_e", 1.0)
	head_mat = pbr(Color(0.8, 0.82, 0.85), 0.08, 0.2, 0.8); head_mat.set_shader_parameter("glow", Color(1.0, 0.96, 0.88)); head_mat.set_shader_parameter("glow_e", 0.5)
	# feu arriere : bandeau noir brillant, lignes de diodes en V, clignotants
	var tail := func(x: float, y: float, off := 0.0) -> Vector3: return Vector3(x, y, 0.992 - 2.4 * x * x - (y - 0.86) * 0.18 + off)
	var band := func(m, x0: float, x1: float, y0: float, y1: float, rise: float, off: float, n := 18):
		var Q := []
		for j in 4:
			var row := PackedVector3Array(); for i in n + 1: var x := lerpf(x0, x1, i / float(n)); row.append(tail.call(x, lerpf(y0, y1, j / 3.0) + rise * absf(x), off))
			Q.append(row)
		g.grid(m, Q)
	var pan := mat(Color(0.010, 0.010, 0.012), 0.12); pan.cull_mode = BaseMaterial3D.CULL_DISABLED; tail_mat.set_shader_parameter("rough", 0.10); band.call(pan, -0.136, 0.136, 0.838, 0.902, 0.16, 0.0)
	band.call(tail_mat, -0.128, 0.128, 0.884, 0.894, 0.16, 0.004); band.call(tail_mat, -0.112, -0.030, 0.848, 0.862, 0.20, 0.004, 8); band.call(tail_mat, 0.030, 0.112, 0.848, 0.862, 0.20, 0.004, 8); band.call(tail_mat, -0.022, 0.022, 0.848, 0.870, 0.0, 0.004, 4)
	g.node(chassis); _front()
	glow_mat = StandardMaterial3D.new(); glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; glow_mat.albedo_texture = City.tx("glow"); glow_mat.albedo_color = Color(1, 0.08, 0.04, 0.03)
	var gg := Geo.new(); gg.quad(glow_mat, Vector3(-0.30, 0.66, TAILZ + 0.03), Vector3(0.30, 0.66, TAILZ + 0.03), Vector3(0.30, 1.10, TAILZ + 0.03), Vector3(-0.30, 1.10, TAILZ + 0.03)); gg.node(chassis, false)
	head_light = SpotLight3D.new(); head_light.position = Vector3(0, 0.80, -1.05); head_light.rotation.x = -0.13; head_light.spot_range = 60.0; head_light.spot_angle = 34.0; head_light.light_energy = 0.0; head_light.light_color = Color(1, 0.95, 0.86); head_light.shadow_enabled = Gfx.PC; chassis.add_child(head_light)
	# --- fourche, disque, roues ---
	fork = Node3D.new(); root.add_child(fork)
	var fg := Geo.new(); _fender(fg); var fx := Vector3(0, FR, FZ)
	for s in [-1.0, 1.0]:
		var p0 := fx + Vector3(0.088 * s, -0.015, -0.012); var up := RAKE
		fg.tube(blk, p0, p0 + up * 0.24, 0.030, 0.027, 14); fg.tube(steel, p0 + up * 0.24, p0 + up * 0.50, 0.0195, 0.0195, 12); fg.tube(alu, p0 - up * 0.02, p0 + up * 0.04, 0.034, 0.034, 14)
	fg.box(alu, fx + Vector3(-0.084, 0.075, 0.105), Vector3(0.05, 0.11, 0.055)); fg.tube(steel, fx + Vector3(-0.105, 0, 0), fx + Vector3(0.105, 0, 0), 0.013, 0.013, 10); fg.node(fork)
	fwheel = Node3D.new(); fwheel.position = fx; fork.add_child(fwheel); rwheel = Node3D.new(); rwheel.position = Vector3(0, RR, RZ); root.add_child(rwheel)
	_wheel(fwheel, FR, 0.060, steel); _wheel(rwheel, RR, 0.079, steel)
	if not Gfx.PC:
		var sh := Geo.new(); sh.quad(Life.blob(), Vector3(-0.55, 0.025, 1.25), Vector3(0.55, 0.025, 1.25), Vector3(0.55, 0.025, -1.25), Vector3(-0.55, 0.025, -1.25)); sh.node(self, false)
	# --- caisse de livraison ---
	box_case = Node3D.new(); chassis.add_child(box_case); var cg := Geo.new(); var red := mat(Color(0.42, 0.025, 0.02), 0.42); var refl := mat(Color(0.85, 0.85, 0.82), 0.3)
	cg.box(red, Vector3(0, 1.17, 0.74), Vector3(0.42, 0.33, 0.40), Color.WHITE, 1.0, 0.0, true); cg.box(blk, Vector3(0, 1.345, 0.74), Vector3(0.44, 0.03, 0.42)); cg.box(refl, Vector3(0, 1.05, 0.74), Vector3(0.425, 0.025, 0.405)); cg.box(blk, Vector3(0, 0.985, 0.74), Vector3(0.34, 0.05, 0.34), Color.WHITE, 1.0, 0.0, true); cg.node(box_case)
	var l := Label3D.new(); l.text = "DZAIR"; l.font = load("res://assets/Tajawal-Bold.ttf"); l.font_size = 60; l.pixel_size = 0.0014; l.outline_size = 0; l.position = Vector3(0, 1.20, 0.944); l.shaded = true; box_case.add_child(l); box_case.visible = false
	_rider()

## face avant : masque, double optique, bulle fumee, tableau de bord
func _nose(x: float, y: float, off := 0.0) -> Vector3:
	var k := clampf((y - 0.66) / 0.36, 0.0, 1.0); var z := -0.862 - 0.052 * sin(k * PI * 0.62) + 0.200 * pow(k, 2.0); var u := absf(x) / 0.19
	return Vector3(x, y - off * 0.35, z + 0.082 * pow(u, 2.3) - off)
func _front() -> void:
	paint_mat = StandardMaterial3D.new(); paint_mat.albedo_color = PAINTS[0]; paint_mat.metallic = 0.3; paint_mat.roughness = 0.3; paint_mat.clearcoat_enabled = true; paint_mat.clearcoat = 1.0; paint_mat.clearcoat_roughness = 0.05; paint_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var gloss := mat(Color(0.010, 0.010, 0.012), 0.10); gloss.cull_mode = BaseMaterial3D.CULL_DISABLED; var plas := mat(Color(0.022, 0.022, 0.024), 0.55); plas.cull_mode = BaseMaterial3D.CULL_DISABLED; var chrome := mat(Color(0.55, 0.57, 0.60), 0.12, 0.95); chrome.cull_mode = BaseMaterial3D.CULL_DISABLED
	var g := Geo.new()
	var sheet := func(m: Material, a: Vector2, b: Vector2, wa: float, wb: float, off: float, nx := 20, ny := 12):      # bande du masque entre deux hauteurs, largeur variable
		var P := []
		for j in ny + 1:
			var t := j / float(ny); var row := PackedVector3Array(); var w := lerpf(wa, wb, t)
			for i in nx + 1: var u := lerpf(-1.0, 1.0, i / float(nx)); row.append(_nose(u * w, lerpf(a.x, a.y, t) + (b.x if t < 0.5 else b.y) * u * u * absf(t - 0.5) * 2.0, off))
			P.append(row)
		g.grid(m, P)
	sheet.call(gloss, Vector2(0.655, 1.02), Vector2(0.03, 0.0), 0.170, 0.216, 0.0, 28, 18)
	sheet.call(paint_mat, Vector2(0.888, 1.015), Vector2(0.045, 0.0), 0.150, 0.214, 0.006)      # bec peint
	for s in [-1.0, 1.0]:      # optiques inclinees
		var pt := func(a: float, b: float, off: float) -> Vector3: var x := lerpf(0.030, 0.168, a); return _nose(x * s, lerpf(0.752, 0.842, pow(a, 1.25)) + (b - 0.5) * lerpf(0.050, 0.060, sin(a * PI)) * (1.0 - 0.75 * pow(absf(a * 2.0 - 1.0), 5.0)), off)
		var lay := func(m: Material, a0: float, a1: float, b0: float, b1: float, off: float):
			var P := []
			for j in 4:
				var row := PackedVector3Array(); for i in 17: row.append(pt.call(lerpf(a0, a1, i / 16.0), lerpf(b0, b1, j / 3.0), off))
				P.append(row)
			g.grid(m, P)
		lay.call(chrome, 0.02, 0.98, 0.0, 1.0, 0.004); lay.call(head_mat, 0.0, 1.0, -0.16, 0.05, 0.0075)      # reflecteur, liseré de jour
		for q in [0.34, 0.66]:
			var c: Vector3 = pt.call(q, 0.56, 0.006); var nz := Vector3(0.30 * s, 0.12, -1.0).normalized(); g.tube(gloss, c + nz * -0.012, c + nz * 0.006, 0.0255, 0.0235, 20, Color.WHITE, Vector2.ONE, false); g.tube(head_mat, c + nz * 0.0, c + nz * 0.0045, 0.0195, 0.0165, 20)
	for y in [0.685, 0.705, 0.725]:      # prise d'air
		g.box(plas, _nose(0.0, y, 0.004), Vector3(0.15 - (0.725 - y) * 0.8, 0.006, 0.012))
	# habillage interieur et tableau de bord
	var P2 := []
	for j in 9:
		var t := j / 8.0; var row := PackedVector3Array(); var c := Vector3(0, lerpf(1.018, 0.985, t) + sin(t * PI) * 0.035, lerpf(-0.722, -0.405, t)); var w := lerpf(0.216, 0.250, smoothstep(0.0, 0.5, t))
		for i in 17: var u := lerpf(-1.0, 1.0, i / 16.0); row.append(c + Vector3(u * w, -u * u * lerpf(0.030, 0.060, t), (1.0 - t) * 0.082 * pow(absf(u), 2.3)))
		P2.append(row)
	g.grid(plas, P2)
	g.box(gloss, Vector3(0, 1.078, -0.505), Vector3(0.20, 0.012, 0.085)); g.box(plas, Vector3(0, 1.055, -0.515), Vector3(0.22, 0.045, 0.10), Color.WHITE, 1.0, 0.0, true)
	g.node(chassis)
	var bub := StandardMaterial3D.new(); bub.albedo_color = Color(0.03, 0.035, 0.04, 0.42); bub.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; bub.roughness = 0.04; bub.metallic_specular = 0.9; bub.cull_mode = BaseMaterial3D.CULL_DISABLED
	var bg := Geo.new(); P2 = []
	for j in 13:
		var t := j / 12.0; var row := PackedVector3Array(); var w := lerpf(0.186, 0.150, t) * (1.0 - 0.22 * pow(t, 6.0))
		for i in 21: var u := lerpf(-1.0, 1.0, i / 20.0); row.append(Vector3(u * w, lerpf(1.012, 1.330, t) - u * u * 0.035 * t, lerpf(-0.742, -0.545, pow(t, 0.92)) + 0.100 * u * u))
		P2.append(row)
	bg.grid(bub, P2); bg.node(chassis, false)
var paint_mat: StandardMaterial3D
## garde-boue avant : arc autour de la roue, releve en pointe
func _fender(g: Geo) -> void:
	for lay in [[0.0, 1.0], [0.006, 0.93]]:
		var P := []
		for j in 25:
			var t := j / 24.0; var a := deg_to_rad(lerpf(42.0, 168.0, t)); var w: float = 0.088 * lerpf(0.42, 1.0, smoothstep(0.0, 0.28, t)) * lerpf(1.0, 0.72, smoothstep(0.75, 1.0, t)) * lay[1]; var R: float = 0.352 + 0.018 * pow(1.0 - t, 2.0) - lay[0]; var row := PackedVector3Array()
			for i in 13:
				var u := lerpf(-1.0, 1.0, i / 12.0); var r := R - 0.055 * pow(absf(u), 2.6) - (0.012 * absf(u)); row.append(Vector3(u * w, FR + sin(a) * r, FZ - cos(a) * r))
			P.append(row)
		g.grid(paint_mat if lay[0] == 0.0 else rub_mat(), P)
	for s in [-1.0, 1.0]: g.box(rub_mat(), Vector3(0.080 * s, FR + 0.235, FZ + 0.085), Vector3(0.018, 0.13, 0.05))
func rub_mat() -> StandardMaterial3D: var m := mat(Color(0.014, 0.014, 0.015), 0.7); m.cull_mode = BaseMaterial3D.CULL_DISABLED; return m

## roue : pneu tourne (profil de section), jante a cinq branches doubles, disque
func _wheel(n: Node3D, r: float, w: float, steel) -> void:
	var g := Geo.new(); var N := 36
	var lathe := func(m, prof: Array, uv: Vector2):
		var P := []
		for i in N + 1:
			var a := TAU * i / N; var row := PackedVector3Array()
			for q in prof: row.append(Vector3(q[0], cos(a) * q[1], sin(a) * q[1]))
			P.append(row)
		g.grid(m, P, Color.WHITE, uv, false, 0.0, null, null, true)
	var tyre := pbr(Color(0.075, 0.074, 0.073), 0.88, 0.0, 0.3, 1.0, Vector2.ONE, "tyre_n"); var rim := pbr(Color(0.11, 0.11, 0.115), 0.32, 0.6)
	var ri := r - 0.098; var pr := []
	for k in 15:
		var a := lerpf(-1.0, 1.0, k / 14.0); var aa := absf(a)
		pr.append([a * w if aa < 0.72 else signf(a) * w * lerpf(0.72, 0.80, 1.0) * lerpf(1.0, 0.84, smoothstep(0.86, 1.0, aa)) / 0.80 * (0.94 if aa < 0.8 else 1.0), r - 0.030 * pow(minf(aa / 0.72, 1.0), 2.2) if aa <= 0.72 else lerpf(r - 0.030, ri, (aa - 0.72) / 0.28)])
	lathe.call(tyre, pr, Vector2(1, 9))
	lathe.call(rim, [[-w * 0.80, ri + 0.004], [-w * 0.74, ri - 0.012], [-w * 0.45, ri - 0.020], [w * 0.45, ri - 0.020], [w * 0.74, ri - 0.012], [w * 0.80, ri + 0.004]], Vector2(1, 1))
	lathe.call(rim, [[w * 0.80, ri + 0.004], [w * 0.70, ri - 0.030], [-w * 0.70, ri - 0.030], [-w * 0.80, ri + 0.004]], Vector2(1, 1))
	g.tube(rim, Vector3(-0.055, 0, 0), Vector3(0.055, 0, 0), 0.036, 0.036, 14); g.tube(rim, Vector3(0.055, 0, 0), Vector3(-0.055, 0, 0), 0.036, 0.036, 14)
	for k in 10:
		var a := TAU * (floorf(k / 2.0) / 5.0) + (0.16 if k % 2 else -0.16); var d := Vector3(0, cos(a), sin(a)); g.tube(rim, d * 0.03, d.rotated(Vector3.RIGHT, 0.10 if k % 2 else -0.10) * (ri - 0.022), 0.0135, 0.0105, 6, Color.WHITE, Vector2.ONE, false)
	var disc := func(x: float, s: float):      # disque perce
		for k in 24:
			var a0 := TAU * k / 24.0; var a1 := TAU * (k + 1) / 24.0; var o := Vector3(x, 0, 0); var c0 := Vector3(0, cos(a0), sin(a0)); var c1 := Vector3(0, cos(a1), sin(a1))
			if s > 0.0: g.quad(steel, o + c0 * 0.075, o + c1 * 0.075, o + c1 * 0.122, o + c0 * 0.122, Rect2(0, 0, 1, 1), Color.WHITE)
			else: g.quad(steel, o + c1 * 0.075, o + c0 * 0.075, o + c0 * 0.122, o + c1 * 0.122, Rect2(0, 0, 1, 1), Color.WHITE)
	disc.call(-0.062, 1.0); disc.call(-0.060, -1.0)
	g.node(n)

func _rider() -> void:
	rider = Rider.new(); chassis.add_child(rider)
	var helm := pbr(Color(0.020, 0.021, 0.024), 0.16, 0.0, 0.5); var visor := pbr(Color(0.02, 0.022, 0.026), 0.04, 0.3, 0.9)
	rider.build(helm, visor, null); pose_rider(0.0)

func pose_rider(_dt: float) -> void:
	var f := clampf(absf(v) / 25.0, 0.0, 1.0); var hip := Vector3(lean * 0.07, 0.925 - clampf(bump, -0.03, 0.03) * 0.5, 0.27 + clampf(acc, -9.0, 6.0) * 0.004)
	var tilt := 0.10 + 0.20 * f - wheelie * 0.25 - pitch * 0.5 - clampf(acc, -9.0, 6.0) * 0.012 + 0.010 * sin(Time.get_ticks_msec() * 0.0021)
	var hands := []; var ft := []; var down := 1.0 - smoothstep(0.4, 2.0, absf(v))
	for sg in [-1.0, 1.0]:      # gauche puis droite
		var c := Vector3(0.340 * sg, 1.076, -0.184); var ax := Vector3(0.119, 0.0, 0.034 * sg) if sg > 0.0 else Vector3(0.119, 0.0, -0.034)
		hands.append([steer_x * c, steer_x.basis * ax])
		var an := Vector3(0.215 * sg, 0.475, -0.30); var fa := 0.10
		if sg < 0.0: an = an.lerp(Vector3(-0.36, 0.11, 0.02), down); fa = lerpf(fa, 0.0, down)
		ft.append([an, fa])
	var look := Basis(Vector3.UP, clampf(-steer * 0.45, -0.5, 0.5)) * Basis(Vector3.BACK, lean * 0.55) * Basis(Vector3.RIGHT, -0.05)
	(rider as Rider).pose(hip, tilt, -lean * 0.35, hands, ft, look)

func reset_to(p: Vector3, y: float) -> void:
	position = p; yaw = y; v = 0.0; shown = 0.0; slip = 0.0; lean = 0.0; wheelie = 0.0; pitch = 0.0; slope = 0.0; fall = 0.0; bump = 0.0; bump_v = 0.0; thr = 0.0; brk = 0.0; lean_v = 0.0; wheel_v = 0.0; acc = 0.0; lat = 0.0; zf = 0.0; zfv = 0.0; zr = 0.0; zrv = 0.0; skid_f = 0.0; skid_r = 0.0; over = 0.0; gy = city.ground_y(p); curb = gy - city.base_y(p); position.y = gy; rotation = Vector3(0, yaw, 0)
	root.transform = Transform3D.IDENTITY; chassis.transform = Transform3D.IDENTITY; if rider.get_parent() != chassis: rider.reparent(chassis, false)
	rider.transform = Transform3D.IDENTITY; pose_rider(0.0)

var curb := 0.0; var edge := 0.0
func fwd() -> Vector3: return Vector3(-sin(yaw), 0, -cos(yaw))
func vel_dir() -> Vector3: return Vector3(-sin(yaw + slip), 0, -cos(yaw + slip))

func tick(dt: float) -> void:
	var p0 := position; _tick(dt)
	shown = lerpf(shown, position.distance_to(p0) / maxf(dt, 0.0001), 1.0 - exp(-dt * 9.0))
	if fall <= 0.0 and absf(v) > shown + 6.0 and hit_force > 0.0: v = move_toward(v, shown * signf(v), dt * 30.0)      # bloque : la vitesse interne suit le reel

func _tick(dt: float) -> void:
	hit_force = 0.0
	if fall > 0.0: _tick_fall(dt); return
	var sp := absf(v)
	# --- commandes : la main n'est pas un interrupteur ---
	thr = move_toward(thr, in_gas, dt * (5.0 if in_gas > thr else 9.0)); brk = move_toward(brk, in_brake, dt * (5.5 if in_brake > brk else 10.0))
	# --- charge sur chaque roue : le freinage charge l'avant, l'acceleration charge l'arriere ---
	var tr := clampf(-acc / G * H / EMP, -0.42, 0.42); nf = lerpf(nf, 0.49 + tr, 1.0 - exp(-dt * 12.0)); nr = 1.0 - nf
	var mu := lerpf(1.30, 0.90, wet) * (0.86 if curb > 0.05 else 1.0); var W := M * G * cos(atan(slope))
	# --- effort lateral demande par l'inclinaison ---
	var low := steer * 1.15 * v / 1.55 * lerpf(0.62, 0.1, smoothstep(1.0, 12.0, sp))
	var high := G * tan(lean) / maxf(sp, 5.0) * 1.12 * signf(v)
	var rate := lerpf(low, high, smoothstep(3.0, 8.0, sp)) * (1.0 - minf(wheelie * 1.2, 0.85))
	var fy := absf(rate) * sp * M; var cap_f := mu * nf * W; var cap_r := mu * nr * W
	# --- efforts en long : chaque pneu partage son adherence entre virage et freinage ---
	var rest_f := sqrt(maxf(0.04, 1.0 - pow(minf(fy * nf / maxf(cap_f, 1.0), 0.98), 2.0))) * cap_f; var rest_r := sqrt(maxf(0.04, 1.0 - pow(minf(fy * nr / maxf(cap_r, 1.0), 0.98), 2.0))) * cap_r
	var drive := 0.0; var fb := 0.0; var rb := 0.0
	if thr > 0.0 and brk < 0.5: drive = minf(FMAX, PMAX / maxf(sp, 3.0)) * thr
	if v > 0.15:
		fb = brk * 0.86 * M * G * 0.72; rb = brk * 0.86 * M * G * 0.40      # freins couples : 72 % / 40 % du poids a fond, l'arriere peut se bloquer
	elif in_brake > 0.0: drive = -520.0 * in_brake if v > -2.4 else 0.0      # marche arriere, au pas
	var lk_f := clampf((fb - rest_f) / maxf(rest_f, 60.0), 0.0, 1.0); var lk_r := clampf(rb / maxf(rest_r, 60.0) - 1.0, 0.0, 1.0) + clampf(absf(drive) / maxf(rest_r, 60.0) - 1.0, 0.0, 1.0) * lerpf(0.04, 0.30, wet)      # antipatinage : la roue ne patine un peu que sous la pluie
	skid_f = lerpf(skid_f, lk_f, 1.0 - exp(-dt * 14.0)); skid_r = lerpf(skid_r, lk_r, 1.0 - exp(-dt * 10.0))
	fb = minf(fb, rest_f * 0.97); rb = minf(rb, rest_r * lerpf(1.0, 0.82, skid_r)); drive = clampf(drive, -rest_r, rest_r * lerpf(1.0, 0.85, skid_r))
	var F := drive - fb - rb
	if sp > 0.05: F -= signf(v) * (ROLL + drag * v * v + (260.0 * smoothstep(1.0, 7.0, sp) if thr < 0.05 else 0.0) + (700.0 if curb > 0.05 and sp > 9.0 else 0.0))      # frein moteur gaz coupes
	F -= M * G * slope
	var pv := v; v += F / M * dt
	if in_brake > 0.0 and pv > 0.0 and v < 0.0: v = 0.0
	if in_gas <= 0.0 and in_brake <= 0.0 and absf(v) < 0.3 and absf(slope) < 0.25: v = 0.0
	acc = lerpf(acc, (v - pv) / maxf(dt, 0.0001) + G * slope, 1.0 - exp(-dt * 16.0))
	# --- inclinaison : le scooter a une inertie, il bascule d'autant moins vite qu'il roule vite ---
	steer = move_toward(steer, in_steer, dt * (4.6 if signf(in_steer) == signf(steer) or in_steer == 0.0 else 7.0))
	var maxl := deg_to_rad(lerpf(13.0, 43.0, smoothstep(2.0, 14.0, sp))) * lerpf(1.0, 0.80, wet) * lerpf(1.0, 0.86, brk)
	var kl := lerpf(105.0, 58.0, smoothstep(6.0, 34.0, sp)); lean_v += ((steer * maxl - lean) * kl - lean_v * 2.0 * sqrt(kl) * 0.86) * dt; lean = clampf(lean + lean_v * dt, -0.95, 0.95)
	# --- glisse : la trajectoire suit le cap tant que les pneus fournissent l'effort lateral ---
	yaw -= rate * dt
	if sp > 2.5 and v > 0.0:
		var amax := mu * G * lerpf(1.0, 0.66, maxf(skid_f * 0.7, skid_r * 0.8)); var kc := lerpf(16.0, 8.5, smoothstep(4.0, 16.0, sp)); var ay := clampf(sp * slip * kc, -amax, amax); lat = ay
		slip += (rate - ay / sp) * dt; var kick := slip * skid_r * lerpf(2.6, 0.6, smoothstep(0.12, 0.45, absf(slip))); slip += kick * dt; yaw -= kick * dt * 0.6      # roue arriere bloquee : l'arriere chasse
		over = maxf(0.0, over + ((absf(slip) - 0.42) * 3.0 if absf(slip) > 0.42 else -2.0) * dt)
		if absf(slip) > 0.12: v -= amax * absf(sin(slip)) * 0.8 * dt
		slip = clampf(slip, -0.75, 0.75)
		if over > 0.55 and sp > 9.0: over = 0.0; fall_dir = 1.0 if lean >= 0.0 else -1.0; hit_force = 6.0; crash(Vector2(vel_dir().x, vel_dir().z) * 0.4); return      # perte d'adherence prolongee : chute par glissade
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
	if not libre: _collide()
	if fall > 0.0: return
	var ng := city.base_y(position); var nc := city.ground_y(position) - ng; var f := fwd()      # le relief porte la moto, les bordures la secouent
	var s0 := slope; slope = lerpf(slope, clampf((city.base_y(position + f) - city.base_y(position - f)) * 0.5, -0.4, 0.4), 1.0 - exp(-dt * 10.0))
	if absf(nc - curb) > 0.01: var hit := (nc - curb) * 8.0 * clampf(sp / 6.0, 0.3, 1.8); zfv += hit; zrv += hit * 0.7
	curb = lerpf(curb, nc, 1.0 - exp(-dt * 26.0)); gy = ng + curb
	position.y = gy
	# --- suspensions : ressort et amortisseur sur chaque roue ; la route n'est jamais parfaitement lisse ---
	way += sp * dt; var ru := (sin(way * 1.9) + 0.7 * sin(way * 4.3 + 1.0) + 0.5 * sin(way * 9.7)) * 0.0020 * minf(1.0, sp / 9.0); var ru2 := (sin((way - EMP) * 1.9) + 0.7 * sin((way - EMP) * 4.3 + 1.0) + 0.5 * sin((way - EMP) * 9.7)) * 0.0020 * minf(1.0, sp / 9.0)
	if sp > 5.0 and randf() < dt * 0.9: var h0 := randf_range(0.10, 0.42) * minf(1.0, sp / 18.0); zfv += h0; zrv += h0 * 0.8      # plaques, raccords, nids-de-poule
	var cmp := (slope - s0) / maxf(dt, 0.001) * sp * 0.0035 + (1.0 / maxf(cos(lean), 0.6) - 1.0) * 0.07      # compression en bas de cote et en virage
	var tf := clampf(-acc / G * 0.085, -0.045, 0.092) + cmp + ru - wheelie * 0.10; var tr2 := clampf(acc / G * 0.070, -0.055, 0.05) + cmp + ru2 + wheelie * 0.05
	zfv += ((tf - zf) * 235.0 - zfv * 15.0) * dt; zrv += ((tr2 - zr) * 265.0 - zrv * 16.0) * dt; zf = clampf(zf + zfv * dt, -0.055, 0.10); zr = clampf(zr + zrv * dt, -0.055, 0.075)
	pitch = (zf - zr) / EMP; bump = (zf + zr) * 0.5
	_visual(dt)

func _visual(dt: float) -> void:
	rotation = Vector3(atan(slope), yaw, 0)
	root.transform = Transform3D(Basis(Vector3.BACK, -lean), Vector3.ZERO)
	var piv := Vector3(0, 0.0, RZ); var B := Basis(Vector3.RIGHT, wheelie)
	root.transform = root.transform * Transform3D(B, piv - B * piv)
	chassis.transform = Transform3D(Basis(Vector3.RIGHT, -pitch), Vector3(0, -zr - RZ * pitch, 0))      # la caisse repose sur ses deux suspensions
	spin_f = fposmod(spin_f - v * dt / FR * (1.0 - skid_f), TAU); spin = fposmod(spin - v * dt / RR * (1.0 - skid_r * 0.95 * signf(brk)) - (skid_r * thr * 22.0 * dt), TAU); fwheel.rotation.x = spin_f; rwheel.rotation.x = spin
	sa_v = lerpf(sa_v, -steer * lerpf(0.42, 0.035, smoothstep(1.0, 11.0, absf(v))) + clampf(lean_v * 0.035, -0.09, 0.09) * smoothstep(5.0, 12.0, absf(v)) + slip * 0.8 * smoothstep(0.08, 0.3, absf(slip)), 1.0 - exp(-dt * 14.0)); var sa := sa_v      # contre-braquage var SB := Basis(RAKE, sa); steer_x = Transform3D(SB, RA - SB * RA); fork.transform = steer_x; bars.transform = steer_x
	pose_rider(dt)

## contact : cv = vitesse de l'obstacle, mr = part de l'echange de quantite de mouvement (1 : obstacle fixe)
func _push(n: Vector2, pen: float, soft := false, cv := Vector2.ZERO, mr := 1.0) -> float:
	position.x += n.x * pen; position.z += n.y * pen
	var d := vel_dir(); var V := Vector2(d.x, d.z) * v; var vn := -(V - cv).dot(n)
	if vn <= 0.0: return 0.0
	hit_force = maxf(hit_force, vn)
	var f3 := fwd(); var f2 := Vector2(f3.x, f3.z); var side := n.dot(Vector2(-f2.y, f2.x))
	if vn > 9.5 and not soft: crash(n); return vn
	V += n * vn * 1.12 * mr      # la vitesse normale est rendue a l'obstacle, le reste glisse le long
	V *= 0.985 if vn < 3.0 else 0.94
	lean_v += clampf(side * vn * 0.55, -3.0, 3.0); zfv += minf(vn * 0.06, 0.5) * absf(n.dot(f2))
	var sg := signf(v) if absf(v) > 0.1 else 1.0; var nv := V.length()
	if V.dot(f2) * sg < -0.2: v = V.dot(f2); slip = 0.0; return vn      # rebond en arriere
	if nv > 0.8:
		var ty := atan2(-V.x * sg, -V.y * sg); yaw = lerp_angle(yaw, ty, 0.30 if mr > 0.95 else 0.12); slip = clampf(wrapf(ty - yaw, -PI, PI), -0.35, 0.35) * 0.6
	v = nv * sg if nv > 0.15 else 0.0
	return vn

func _collide() -> void:
	var p := Vector2(position.x, position.z); var R := 0.55
	var C := city.cell(p)
	for w in C[0]:
		var A: Vector2 = w[0]; var B: Vector2 = w[1]; var q := Geometry2D.get_closest_point_to_segment(p, A, B); var d := p - q; var L := d.length()
		var R2: float = R + (w[2] if w[3] == 5 else 0.0); if L > R2: continue
		if L < 0.0001: var t := (B - A).normalized(); d = Vector2(-t.y, t.x); L = 1.0; q = p; _push(d, R2)
		else: _push(d / L, R2 - L, w[3] == 3 and absf(v) < 14.0)
		if fall > 0.0: return
		p = Vector2(position.x, position.z)
	for c in C[1]:
		var d := p - Vector2(c.x, c.y); var L := d.length(); var rr: float = c.z + 0.4
		if L < rr and L > 0.001: _push(d / L, rr - L); if fall > 0.0: return
	var hp := city.hillroad.push(p)
	if not hp.is_empty():
		_push(hp[0], hp[1])
		if fall > 0.0: return
	var lim := Rect2(Carte.X0 + 14.0, Carte.Z0 + 60.0, Carte.X1 - Carte.X0 - 64.0, Carte.Z1 - Carte.Z0 - 150.0)      # bord de la carte
	if not lim.has_point(p): var q := p.clamp(lim.position, lim.end); position.x = q.x; position.z = q.y; v *= 0.9; edge = 1.0
	for c in life.cars:
		var d: Vector3 = position - c.pos
		if absf(d.x) > c.hl + 2.0 or absf(d.z) > c.hl + 2.0 or c.gho > 0.0: continue
		var f: float = d.dot(c.dir); var rt: Vector3 = c.dir.cross(Vector3.UP); var s := d.dot(rt); var hx: float = c.hw + 0.42; var hz: float = c.hl + 0.5
		if absf(f) < hz and absf(s) < hx:
			var n: Vector3 = rt * signf(s) if hx - absf(s) < hz - absf(f) else c.dir * signf(f); var pen := minf(hx - absf(s), hz - absf(f)); var cd: Vector3 = c.dir * c.v; var vn := _push(Vector2(n.x, n.z), pen, false, Vector2(cd.x, cd.z), 0.80 if not c.big else 0.95); if vn > 0.0: life.bump(c, n, vn)
			if f > 0.0 and not c.fix: c.v = minf(c.v, 0.2); c.stun = maxf(c.stun, 0.4)      # au contact, la voiture s'arrete au lieu de pousser
			if fall > 0.0: return

func crash(n: Vector2) -> void:
	dbg = " v=%.1f slip=%.2f lean=%.2f steer=%.1f brk=%.1f choc=%.1f gliss=%s" % [v, slip, lean, in_steer, brk, hit_force, hit_force == 6.0]
	fall = 0.0001; fall_dir = 1.0 if lean >= 0.0 else -1.0; thr = 0.0; brk = 0.0
	var d := vel_dir() * v; fly = Vector3(d.x * 0.45 + n.x * 2.0, 2.6 + absf(v) * 0.09, d.z * 0.45 + n.y * 2.0); v *= -0.22; wheelie = 0.0
	rider.reparent(self, true); crashed.emit()

func _tick_fall(dt: float) -> void:
	fall += dt; v = move_toward(v, 0.0, dt * 7.0); position += fwd() * v * dt; yaw += v * 0.12 * dt; rotation.y = yaw; gy = city.ground_y(position); position.y = gy
	_wall_only()
	var k := 1.0 - exp(-fall * 6.0); root.transform = Transform3D(Basis(Vector3.BACK, -fall_dir * k * 1.33), Vector3(0, 0.12 * k, 0)); spin -= dt * 14.0 * maxf(0.0, 1.0 - fall * 0.5); rwheel.rotation.x = spin
	# pilote : vol plane puis glissade, il se releve ensuite avec la moto
	fly.y -= 9.8 * dt; var g := rider.global_position + fly * dt; var floor_y := gy + 0.22
	var pos2 := Vector2(g.x, g.z)
	if city.blocked(Vector2(rider.global_position.x, rider.global_position.z), pos2): g.x = rider.global_position.x; g.z = rider.global_position.z; fly.x *= -0.2; fly.z *= -0.2
	var lying := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -1.45)
	if g.y < floor_y - 0.2: g.y = floor_y - 0.2; fly.y = absf(fly.y) * 0.18; fly.x *= exp(-dt * 5.0); fly.z *= exp(-dt * 5.0)
	rider.global_transform = Transform3D(rider.global_transform.basis.orthonormalized().slerp(lying, 1.0 - exp(-dt * 5.0)), g)

func _wall_only() -> void:
	var p := Vector2(position.x, position.z); var hp := city.hillroad.push(p)
	if not hp.is_empty(): position.x += hp[0].x * hp[1]; position.z += hp[0].y * hp[1]
	for w in city.cell(p)[0]:
		var q := Geometry2D.get_closest_point_to_segment(p, w[0], w[1]); var d := p - q; var L := d.length()
		if L > 0.001 and L < 0.5: position.x += d.x / L * (0.5 - L); position.z += d.y / L * (0.5 - L)

func set_light(n: float) -> void:
	head_light.light_energy = 20.0 * n; head_light.visible = n > 0.05; head_mat.set_shader_parameter("glow_e", 0.4 + 3.0 * n)
func update_tail(night: float) -> void:
	var b := in_brake > 0.0; tail_mat.set_shader_parameter("glow_e", 5.0 if b else 0.7 + night); glow_mat.albedo_color.a = (0.30 if b else 0.02) + 0.10 * night
