class_name Bike
extends Node3D
## Scooter : physique d'arcade (inclinaison, adherence, suspension, roue arriere, chute) et pilote en cinematique inverse.
signal crashed
const VMAX := 34.0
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
var head_light: SpotLight3D
var tail_mat: ShaderMaterial
var head_mat: ShaderMaterial
var glow_mat: StandardMaterial3D
var box_case: Node3D
var spin := 0.0
var steer_x := Transform3D.IDENTITY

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
const TAILZ := 0.974
const HEADZ := -0.79
const RAKE := Vector3(0, 0.90334, 0.42894)      # axe de direction
const RA := Vector3(0, 0.268, -0.766)           # point de cet axe
const PAINTS := [Color(0.035, 0.13, 0.40), Color(0.45, 0.02, 0.025), Color(0.02, 0.021, 0.024), Color(0.72, 0.72, 0.70)]
var bars: Node3D
var scan_mat: ShaderMaterial
var hand_r := Vector3(0.335, 1.075, -0.185)      # milieu de la poignee droite, guidon droit

func _scan(parent: Node3D, n: String) -> MeshInstance3D:
	var sc: Node = (load("res://models/%s_0.glb" % n) as PackedScene).instantiate(); var mi := MeshInstance3D.new()
	for c in sc.find_children("*", "MeshInstance3D", true, false): mi.mesh = c.mesh
	if sc is MeshInstance3D: mi.mesh = sc.mesh
	sc.free(); mi.material_override = scan_mat; parent.add_child(mi); return mi

func build() -> void:
	root = Node3D.new(); add_child(root); chassis = Node3D.new(); root.add_child(chassis)
	scan_mat = ShaderMaterial.new(); scan_mat.shader = load("res://shaders/scoot.gdshader"); scan_mat.set_shader_parameter("tex", load("res://models/tex/scoot_t0%s.png" % ("" if Gfx.PC else "_s"))); scan_mat.set_shader_parameter("rmt", load("res://models/tex/scoot_t0_m.png")); scan_mat.set_shader_parameter("paint", PAINTS[0])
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
	var pt := Transform3D(Basis(Vector3.RIGHT, -0.28), Vector3(0, 0.625, 0.965)); var ph := Node3D.new(); ph.transform = pt; chassis.add_child(ph)
	var pg := Geo.new(); pg.box(blk, Vector3(0, 0, -0.004), Vector3(0.196, 0.146, 0.008)); pg.box(mat(Color(1, 1, 1), 0.45), Vector3(0, 0, 0.003), Vector3(0.186, 0.136, 0.006), Color(0.72, 0.44, 0.015)); pg.box(blk, Vector3(0, 0.03, -0.06), Vector3(0.05, 0.08, 0.12)); pg.node(ph, false)
	for k in 2:
		var pl := Label3D.new(); pl.text = ["02947", "126 06"][k]; pl.font = load("res://assets/Tajawal-Bold.ttf"); pl.font_size = 96; pl.pixel_size = 0.00056; pl.modulate = Color(0.03, 0.03, 0.03); pl.outline_size = 0; pl.position = Vector3(0, 0.029 - k * 0.058, 0.0068); pl.shaded = true; pl.double_sided = false; ph.add_child(pl)
	# feux
	tail_mat = pbr(Color(0.55, 0.02, 0.02), 0.12); tail_mat.set_shader_parameter("glow", Color(1.0, 0.06, 0.04)); tail_mat.set_shader_parameter("glow_e", 1.0)
	head_mat = pbr(Color(0.8, 0.82, 0.85), 0.08, 0.2, 0.8); head_mat.set_shader_parameter("glow", Color(1.0, 0.96, 0.88)); head_mat.set_shader_parameter("glow_e", 0.5)
	P = []
	for j in 5:
		var row := PackedVector3Array(); var y := lerpf(0.862, 0.902, j / 4.0)
		for i in 13: var a := lerpf(-1.0, 1.0, i / 12.0); row.append(Vector3(a * 0.082, y + a * a * 0.012, TAILZ - a * a * 0.030 - (y - 0.862) * 0.25))
		P.append(row)
	g.grid(tail_mat, P)
	for s in [-1.0, 1.0]: g.box(head_mat, Vector3(0.105 * s, 0.795, HEADZ), Vector3(0.06, 0.018, 0.012))
	g.node(chassis)
	glow_mat = StandardMaterial3D.new(); glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; glow_mat.albedo_texture = City.tx("glow"); glow_mat.albedo_color = Color(1, 0.08, 0.04, 0.03)
	var gg := Geo.new(); gg.quad(glow_mat, Vector3(-0.30, 0.66, TAILZ + 0.03), Vector3(0.30, 0.66, TAILZ + 0.03), Vector3(0.30, 1.10, TAILZ + 0.03), Vector3(-0.30, 1.10, TAILZ + 0.03)); gg.node(chassis, false)
	head_light = SpotLight3D.new(); head_light.position = Vector3(0, 0.80, -1.05); head_light.rotation.x = -0.13; head_light.spot_range = 60.0; head_light.spot_angle = 34.0; head_light.light_energy = 0.0; head_light.light_color = Color(1, 0.95, 0.86); head_light.shadow_enabled = Gfx.PC; chassis.add_child(head_light)
	# --- fourche, disque, roues ---
	fork = Node3D.new(); root.add_child(fork); _scan(fork, "scootf")
	var fg := Geo.new(); var fx := Vector3(0, FR, FZ)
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
	var f := clampf(absf(v) / 25.0, 0.0, 1.0); var hip := Vector3(lean * 0.05, 0.925, 0.27)
	var tilt := 0.10 + 0.20 * f - wheelie * 0.25 - pitch * 0.4 + 0.010 * sin(Time.get_ticks_msec() * 0.0021)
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
	position = p; yaw = y; v = 0.0; shown = 0.0; slip = 0.0; lean = 0.0; wheelie = 0.0; pitch = 0.0; slope = 0.0; fall = 0.0; bump = 0.0; bump_v = 0.0; gy = city.ground_y(p); curb = gy - city.base_y(p); position.y = gy; rotation = Vector3(0, yaw, 0)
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
	# --- longitudinal ---
	var grip := 1.0 - 0.32 * wet
	var a := 0.0
	if in_gas > 0.0: a += 7.6 * in_gas * (1.0 - pow(clampf(v / VMAX, 0.0, 1.0), 1.6))
	if in_brake > 0.0:
		if v > 0.2: a -= 11.5 * grip * in_brake
		else: a -= 2.2 if v > -2.6 else 0.0
	a -= 0.35 * signf(v) + v * 0.03 if absf(v) > 0.05 else 0.0
	if curb > 0.05 and v > 9.0: a -= 3.0
	a -= 9.0 * slope
	var pv := v; v += a * dt
	if in_brake > 0.0 and pv > 0.0 and v < 0.0: v = 0.0
	if in_gas <= 0.0 and in_brake <= 0.0 and absf(v) < 0.25: v = 0.0
	# --- direction : l'inclinaison commande le virage ---
	steer = move_toward(steer, in_steer, dt * (4.2 if signf(in_steer) == signf(steer) or in_steer == 0.0 else 6.5))
	var sp := absf(v); var maxl := deg_to_rad(lerpf(14.0, 43.0, smoothstep(2.0, 15.0, sp))) * lerpf(1.0, 0.8, wet)
	lean = lerpf(lean, steer * maxl, 1.0 - exp(-dt * 6.0))
	var low := steer * 1.15 * v / 1.55 * lerpf(0.62, 0.1, smoothstep(1.0, 12.0, sp))
	var high := 9.8 * tan(lean) / maxf(sp, 5.0) * 1.35 * signf(v)
	var rate := lerpf(low, high, smoothstep(3.0, 8.0, sp)) * (1.0 - wheelie * 0.75)
	yaw -= rate * dt
	# glisse : freinage fort en virage
	var push := rate * sp * 0.012 * (1.0 + 2.6 * in_brake + 1.2 * wet)
	slip = lerpf(slip, clampf(push, -0.55, 0.55), 1.0 - exp(-dt * 5.0))
	# --- roue arriere ---
	var tw := 0.62 if in_wheelie and v > 3.5 and in_gas > 0.0 and in_brake <= 0.0 else 0.0
	wheelie = lerpf(wheelie, tw + (0.05 * sin(Time.get_ticks_msec() * 0.006) if tw > 0.0 else 0.0), 1.0 - exp(-dt * (3.4 if tw > 0.0 else 5.0)))
	pitch = lerpf(pitch, clampf(-a * 0.0075, -0.05, 0.085), 1.0 - exp(-dt * 7.0))
	# --- deplacement et collisions ---
	position += vel_dir() * v * dt
	_collide()
	var ng := city.base_y(position); var nc := city.ground_y(position) - ng; var f := fwd()      # le relief porte la moto, les bordures la secouent
	slope = lerpf(slope, clampf((city.base_y(position + f) - city.base_y(position - f)) * 0.5, -0.4, 0.4), 1.0 - exp(-dt * 10.0))
	if absf(nc - curb) > 0.01: bump_v += (nc - curb) * 9.0 * clampf(sp / 6.0, 0.3, 1.6)
	curb = lerpf(curb, nc, 1.0 - exp(-dt * 26.0)); gy = ng + curb
	position.y = gy
	if sp > 4.0 and randf() < dt * 7.0: bump_v += randf_range(-0.12, 0.12) * minf(1.0, sp / 15.0)
	bump_v += (-bump * 260.0 - bump_v * 15.0) * dt; bump = clampf(bump + bump_v * dt, -0.05, 0.07)
	_visual(dt)

func _visual(dt: float) -> void:
	rotation = Vector3(atan(slope), yaw, 0)
	root.transform = Transform3D(Basis(Vector3.BACK, -lean), Vector3.ZERO)
	var piv := Vector3(0, 0.0, RZ); var B := Basis(Vector3.RIGHT, wheelie)
	root.transform = root.transform * Transform3D(B, piv - B * piv)
	chassis.transform = Transform3D(Basis(Vector3.RIGHT, pitch * -1.0), Vector3(0, -bump * 0.8, 0))
	spin -= v * dt / 0.279; fwheel.rotation.x = spin; rwheel.rotation.x = spin
	var sa := -steer * lerpf(0.42, 0.05, smoothstep(1.0, 12.0, absf(v))); var SB := Basis(RAKE, sa); steer_x = Transform3D(SB, RA - SB * RA); fork.transform = steer_x; bars.transform = steer_x
	pose_rider(dt)

func _push(n: Vector2, pen: float, soft := false) -> void:
	position.x += n.x * pen; position.z += n.y * pen
	var d := vel_dir() * signf(v); var vn := -(d.x * n.x + d.z * n.y) * absf(v)
	if vn > 0.0:
		hit_force = maxf(hit_force, vn)
		if vn > 9.5 and not soft: crash(n); return
		# on glisse le long de l'obstacle
		var t := Vector2(-n.y, n.x); var along := d.x * t.x + d.z * t.y
		var ty := atan2(-t.x * signf(along), -t.y * signf(along)) + (PI if v < 0.0 else 0.0)
		if absf(along) > 0.25: yaw = lerp_angle(yaw, ty, 0.35)
		v *= clampf(absf(along) * 1.02, 0.25, 0.985); slip *= 0.5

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
		if absf(d.x) > c.hl + 2.0 or absf(d.z) > c.hl + 2.0: continue
		var f: float = d.dot(c.dir); var rt: Vector3 = c.dir.cross(Vector3.UP); var s := d.dot(rt); var hx: float = c.hw + 0.42; var hz: float = c.hl + 0.5
		if absf(f) < hz and absf(s) < hx:
			var n: Vector3 = rt * signf(s) if hx - absf(s) < hz - absf(f) else c.dir * signf(f); var pen := minf(hx - absf(s), hz - absf(f)); _push(Vector2(n.x, n.z), pen)
			c.v = minf(c.v, 1.0)
			if fall > 0.0: return

func crash(n: Vector2) -> void:
	fall = 0.0001; fall_dir = 1.0 if lean >= 0.0 else -1.0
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
