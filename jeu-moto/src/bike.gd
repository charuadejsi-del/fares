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
var root: Node3D             # tangage + inclinaison
var chassis: Node3D
var fwheel: Node3D
var rwheel: Node3D
var fork: Node3D
var rider: Node3D
var parts := {}
var head_light: SpotLight3D
var tail_mat: StandardMaterial3D
var glow_mat: StandardMaterial3D
var box_case: Node3D
var spin := 0.0

func mat(c: Color, rough := 0.5, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough; m.metallic = metal; m.vertex_color_use_as_albedo = true; return m

func build() -> void:
	root = Node3D.new(); add_child(root); chassis = Node3D.new(); root.add_child(chassis)
	var bm := StandardMaterial3D.new(); bm.albedo_texture = City.tx("bike"); bm.albedo_color = Color(1.0, 1.0, 1.02); bm.roughness = 0.42; bm.metallic_specular = 0.42
	bm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var b := MeshInstance3D.new(); b.mesh = load("res://assets/bike_body.obj"); b.material_override = bm; chassis.add_child(b)
	var blk := mat(Color(0.045, 0.045, 0.05), 0.6); var steel := mat(Color(0.6, 0.61, 0.63), 0.3, 0.8); var rub := mat(Color(1, 1, 1), 0.92); var rim := mat(Color(0.5, 0.5, 0.52), 0.35, 0.5)
	# guidon, retroviseurs, pare-brise, plaque, echappement
	var g := Geo.new()
	for s in [-1.0, 1.0]:
		g.tube(blk, Vector3(0.06 * s, 1.02, -0.27), Vector3(0.2 * s, 1.05, -0.21), 0.03, 0.022, 8); g.tube(blk, Vector3(0.2 * s, 1.05, -0.21), Vector3(0.345 * s, 1.03, -0.13), 0.021, 0.021, 8); g.tube(steel, Vector3(0.345 * s, 1.03, -0.13), Vector3(0.365 * s, 1.027, -0.12), 0.022, 0.02, 8)
		g.tube(steel, Vector3(0.19 * s, 1.05, -0.255), Vector3(0.33 * s, 1.02, -0.20), 0.009, 0.006, 5)
		g.tube(blk, Vector3(0.2 * s, 1.05, -0.24), Vector3(0.24 * s, 1.17, -0.27), 0.01, 0.01, 6); g.tube(blk, Vector3(0.24 * s, 1.17, -0.27), Vector3(0.30 * s, 1.205, -0.27), 0.01, 0.01, 6)
		var c := Vector3(0.33 * s, 1.225, -0.265); g.box(blk, c, Vector3(0.155, 0.09, 0.035), Color.WHITE, 1.0, -0.18 * s, true)
	var mir := mat(Color(0.75, 0.82, 0.9), 0.04, 1.0)
	for s in [-1.0, 1.0]: g.box(mir, Vector3(0.33 * s, 1.225, -0.246), Vector3(0.135, 0.072, 0.004), Color.WHITE, 1.0, -0.18 * s)
	var plate := mat(Color(1, 1, 1), 0.6)
	g.box(blk, Vector3(0, 0.60, 1.045), Vector3(0.19, 0.14, 0.012)); g.box(plate, Vector3(0, 0.60, 1.054), Vector3(0.175, 0.125, 0.008), Color(0.78, 0.62, 0.1))
	g.tube(mat(Color(0.09, 0.09, 0.1), 0.45, 0.3), Vector3(0.235, 0.33, 0.42), Vector3(0.265, 0.47, 0.98), 0.055, 0.085, 12); g.tube(steel, Vector3(0.265, 0.47, 0.98), Vector3(0.267, 0.48, 1.01), 0.08, 0.055, 12); g.tube(blk, Vector3(0.267, 0.48, 1.0), Vector3(0.267, 0.481, 1.016), 0.035, 0.035, 10)
	for s in [-1.0, 1.0]: g.tube(steel, Vector3(0.12 * s, 0.33, 0.80), Vector3(0.11 * s, 0.66, 0.74), 0.026, 0.026, 8)
	g.node(chassis)
	var pl := Label3D.new(); pl.text = "02947 126 06"; pl.font = load("res://assets/Tajawal-Bold.ttf"); pl.font_size = 40; pl.pixel_size = 0.00062; pl.modulate = Color(0.02, 0.02, 0.02); pl.outline_size = 0; pl.position = Vector3(0, 0.6, 1.06); chassis.add_child(pl)
	# pare-brise courbe
	var ws := StandardMaterial3D.new(); ws.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; ws.albedo_color = Color(0.16, 0.18, 0.2, 0.42); ws.roughness = 0.05; ws.metallic_specular = 0.9; ws.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wg := Geo.new(); var N := 10; var Mh := 5
	var wp := func(i: int, j: int) -> Vector3:
		var t := j / float(Mh); var a := lerpf(-1.0, 1.0, i / float(N)); var w := lerpf(0.21, 0.145, t * t)
		return Vector3(a * w, lerpf(0.98, 1.285, t), lerpf(-0.71, -0.485, t) + a * a * lerpf(0.13, 0.07, t))
	for i in N:
		for j in Mh: wg.quad(ws, wp.call(i, j), wp.call(i + 1, j), wp.call(i + 1, j + 1), wp.call(i, j + 1))
	wg.node(chassis, false)
	# feux
	tail_mat = StandardMaterial3D.new(); tail_mat.albedo_color = Color(0.5, 0.01, 0.01); tail_mat.emission_enabled = true; tail_mat.emission = Color(1, 0.04, 0.03); tail_mat.emission_energy_multiplier = 1.0
	var tg := Geo.new()
	for s in [-1.0, 1.0]: tg.box(tail_mat, Vector3(0.075 * s, 0.752, 1.02), Vector3(0.12, 0.022, 0.03), Color.WHITE, 1.0, 0.25 * s)
	tg.box(tail_mat, Vector3(0, 0.745, 1.038), Vector3(0.05, 0.02, 0.02))
	tg.node(chassis, false)
	glow_mat = StandardMaterial3D.new(); glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; glow_mat.albedo_texture = City.tx("glow"); glow_mat.albedo_color = Color(1, 0.08, 0.04, 0.3)
	var gg := Geo.new(); gg.quad(glow_mat, Vector3(-0.36, 0.5, 1.08), Vector3(0.36, 0.5, 1.08), Vector3(0.36, 1.0, 1.08), Vector3(-0.36, 1.0, 1.08)); gg.node(chassis, false)
	head_light = SpotLight3D.new(); head_light.position = Vector3(0, 0.85, -0.95); head_light.rotation.x = -0.13; head_light.spot_range = 45.0; head_light.spot_angle = 34.0; head_light.light_energy = 0.0; head_light.light_color = Color(1, 0.95, 0.86); chassis.add_child(head_light)
	# roues et fourche
	fork = Node3D.new(); fork.position = Vector3(0, 0.279, -0.774); root.add_child(fork)
	var fg := Geo.new()
	for s in [-1.0, 1.0]:
		fg.tube(blk, Vector3(0.095 * s, -0.02, 0), Vector3(0.09 * s, 0.26, 0.10), 0.03, 0.03, 8); fg.tube(steel, Vector3(0.09 * s, 0.26, 0.10), Vector3(0.085 * s, 0.5, 0.185), 0.02, 0.02, 8)
	fg.node(fork)
	fwheel = Node3D.new(); fork.add_child(fwheel); rwheel = Node3D.new(); rwheel.position = Vector3(0, 0.279, 0.777); root.add_child(rwheel)
	_wheel(fwheel, 0.279, 0.058, rub, rim, steel); _wheel(rwheel, 0.279, 0.07, rub, rim, steel)
	var sh := Geo.new(); sh.quad(Life.blob(), Vector3(-0.55, 0.025, 1.25), Vector3(0.55, 0.025, 1.25), Vector3(0.55, 0.025, -1.25), Vector3(-0.55, 0.025, -1.25)); sh.node(self, false)
	# caisse de livraison
	box_case = Node3D.new(); chassis.add_child(box_case); var cg := Geo.new(); var red := mat(Color(0.62, 0.06, 0.04), 0.55); var refl := mat(Color(0.85, 0.85, 0.82), 0.3)
	cg.box(red, Vector3(0, 0.99, 0.84), Vector3(0.40, 0.33, 0.38), Color.WHITE, 1.0, 0.0, true); cg.box(blk, Vector3(0, 1.165, 0.84), Vector3(0.42, 0.03, 0.40)); cg.box(refl, Vector3(0, 0.87, 0.84), Vector3(0.405, 0.025, 0.385)); cg.node(box_case)
	var l := Label3D.new(); l.text = "DZAIR"; l.font = pl.font; l.font_size = 60; l.pixel_size = 0.0014; l.outline_size = 0; l.position = Vector3(0, 1.02, 1.034); l.shaded = true; box_case.add_child(l); box_case.visible = false
	_rider()

func _wheel(n: Node3D, r: float, w: float, rub, rim, steel) -> void:
	var tm := TorusMesh.new(); tm.inner_radius = r - w * 1.75; tm.outer_radius = r; tm.rings = 28; tm.ring_segments = 10
	var g := Geo.new(); var B := Basis(Vector3.BACK, PI / 2)
	g.add_mesh(rub, tm, Transform3D(B * Basis.IDENTITY.scaled(Vector3(1, w * 2.0 / (w * 1.75), 1)), Vector3.ZERO), Color(0.035, 0.035, 0.038))
	var rm := TorusMesh.new(); rm.inner_radius = r - w * 2.1; rm.outer_radius = r - w * 1.45; rm.rings = 28; rm.ring_segments = 6
	g.add_mesh(rim, rm, Transform3D(B * Basis.IDENTITY.scaled(Vector3(1, 2.4, 1)), Vector3.ZERO), Color(0.12, 0.12, 0.13))
	g.tube(rim, Vector3(-0.05, 0, 0), Vector3(0.05, 0, 0), 0.04, 0.04, 10, Color(0.2, 0.2, 0.21))
	for k in 10:
		var a := TAU * (floorf(k / 2.0) / 5.0) + (0.17 if k % 2 else -0.17); var d := Vector3(0, cos(a), sin(a))
		g.tube(rim, d * 0.03, d * (r - w * 1.7), 0.013, 0.009, 5, Color(0.12, 0.12, 0.13), Vector2.ONE, false)
	for s in [-1.0, 1.0]: g.tube(steel, Vector3(0.047 * s, 0, 0), Vector3(0.052 * s, 0, 0), 0.125, 0.125, 20, Color(0.8, 0.8, 0.82))
	g.node(n)

func _rider() -> void:
	rider = Node3D.new(); chassis.add_child(rider)
	var m := StandardMaterial3D.new(); m.albedo_texture = City.tx("rider"); m.albedo_color = Color(1.15, 1.15, 1.2); m.roughness = 0.82; m.metallic_specular = 0.2; m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var hm := m.duplicate(); hm.roughness = 0.28; hm.metallic_specular = 0.4
	for n in ["torso", "neck", "helmet", "uparm", "forearm", "hand", "thigh", "shin"]:
		for s in ([0] if n in ["torso", "neck", "helmet"] else [-1, 1]):
			var mi := MeshInstance3D.new(); mi.mesh = load("res://assets/r_" + n + ".obj"); mi.material_override = hm if n == "helmet" else m; rider.add_child(mi); parts[n + str(s)] = mi
	var boot := mat(Color(0.05, 0.05, 0.055), 0.7)
	for s in [-1, 1]:
		var g := Geo.new(); g.tube(boot, Vector3(0, -0.045, 0.09), Vector3(0, -0.055, -0.13), 0.055, 0.05, 10); g.tube(boot, Vector3(0, -0.055, -0.13), Vector3(0, -0.062, -0.2), 0.05, 0.028, 10); g.tube(boot, Vector3(0, -0.045, 0.09), Vector3(0, -0.045, 0.11), 0.055, 0.03, 10); g.tube(boot, Vector3(0, -0.05, 0.02), Vector3(0, 0.1, 0.03), 0.06, 0.055, 10); parts["boot" + str(s)] = g.node(rider)
	var vis := StandardMaterial3D.new(); vis.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; vis.albedo_color = Color(0.1, 0.11, 0.13, 0.7); vis.roughness = 0.05; vis.metallic_specular = 0.9
	pose_rider(0.0)

func _aim(mi: Node3D, a: Vector3, b: Vector3, hint: Vector3) -> void:
	var y := (a - b).normalized(); var x := y.cross(hint).normalized() if absf(y.dot(hint)) < 0.99 else Vector3.RIGHT
	mi.transform = Transform3D(Basis(x, y, x.cross(y)), a)
func _ik(n0: String, n1: String, a: Vector3, t: Vector3, l0: float, l1: float, pole: Vector3) -> Vector3:
	var d := t - a; var L := clampf(d.length(), 0.05, l0 + l1 - 0.002); d = d.normalized(); var e := a + d * L
	var c := (l0 * l0 + L * L - l1 * l1) / (2.0 * L); var h := sqrt(maxf(0.0, l0 * l0 - c * c)); var p := (pole - d * pole.dot(d)).normalized(); var k := a + d * c + p * h
	_aim(parts[n0], a, k, Vector3.BACK if n0.begins_with("uparm") else Vector3.DOWN); _aim(parts[n1], k, e, Vector3.BACK if n0.begins_with("uparm") else Vector3.BACK); return e

func pose_rider(_dt: float) -> void:
	var f := clampf(absf(v) / 25.0, 0.0, 1.0); var hip := Vector3(lean * 0.05, 0.79, 0.20)
	var tilt := 0.16 + 0.16 * f - wheelie * 0.25 - pitch * 0.4 + 0.012 * sin(Time.get_ticks_msec() * 0.0021)
	var up := Vector3(lean * -0.10, cos(tilt), -sin(tilt)).normalized(); var sho := hip + up * 0.50
	_aim(parts.torso0, sho + up * 0.02, hip, Vector3.BACK)
	var x := up.cross(Vector3.BACK).normalized()
	var nk := sho + up * 0.10; parts.neck0.transform = Transform3D(Basis(x, up, x.cross(up)), nk + Vector3(0, 0.02, -0.01))
	var look := Basis(Vector3.UP, clampf(-steer * 0.45, -0.5, 0.5)) * Basis(Vector3.BACK, lean * -0.55); parts.helmet0.transform = Transform3D(look * Basis(Vector3.RIGHT, 0.06), nk + Vector3(0, 0.235, -0.03))
	for s in [-1, 1]:
		var sh = sho + x * 0.185 * s - up * 0.035; var ha := Vector3(0.29 * s, 1.065, -0.135) + Vector3(0, 0, steer * 0.03 * s)
		var w := _ik("uparm" + str(s), "forearm" + str(s), sh, ha, 0.29, 0.26, Vector3(0.75 * s, -0.55, 0.25))
		_aim(parts["hand" + str(s)], w, w + Vector3(-0.01 * s, -0.045, -0.10), Vector3.UP)
		var hp := hip + Vector3(0.095 * s, 0.0, -0.02)
		var an := Vector3(0.215 * s, 0.44, -0.25)
		var down := 1.0 - smoothstep(0.4, 2.0, absf(v))
		if s == 1: an = an.lerp(Vector3(0.40, 0.09, -0.06), down)
		var e := _ik("thigh" + str(s), "shin" + str(s), hp, an, 0.44, 0.43, Vector3(0.35 * s, 0.55, -0.8)); parts["boot" + str(s)].transform = Transform3D(Basis(Vector3.UP, -0.15 * s), e)

func reset_to(p: Vector3, y: float) -> void:
	position = p; yaw = y; v = 0.0; slip = 0.0; lean = 0.0; wheelie = 0.0; pitch = 0.0; slope = 0.0; fall = 0.0; bump = 0.0; bump_v = 0.0; gy = city.ground_y(p); position.y = gy; rotation = Vector3(0, yaw, 0)
	root.transform = Transform3D.IDENTITY; chassis.transform = Transform3D.IDENTITY; if rider.get_parent() != chassis: rider.reparent(chassis, false)
	rider.transform = Transform3D.IDENTITY; pose_rider(0.0)

func fwd() -> Vector3: return Vector3(-sin(yaw), 0, -cos(yaw))
func vel_dir() -> Vector3: return Vector3(-sin(yaw + slip), 0, -cos(yaw + slip))

func tick(dt: float) -> void:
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
	if gy > 0.05 and v > 9.0 and position.x > Hill.X0: a -= 3.0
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
	var ng := city.ground_y(position)
	if position.x < Hill.X0:      # colline : la route est lisse, on suit la pente
		gy = ng; var f := fwd(); slope = lerpf(slope, (city.ground_y(position + f) - city.ground_y(position - f)) * 0.5, 1.0 - exp(-dt * 10.0))
	else:
		slope = lerpf(slope, 0.0, 1.0 - exp(-dt * 10.0))
		if absf(ng - gy) > 0.01: bump_v += (ng - gy) * 9.0 * clampf(sp / 6.0, 0.3, 1.6)
		gy = lerpf(gy, ng, 1.0 - exp(-dt * 26.0))
	position.y = gy
	if sp > 4.0 and randf() < dt * 7.0: bump_v += randf_range(-0.12, 0.12) * minf(1.0, sp / 15.0)
	bump_v += (-bump * 260.0 - bump_v * 15.0) * dt; bump = clampf(bump + bump_v * dt, -0.05, 0.07)
	_visual(dt)

func _visual(dt: float) -> void:
	rotation = Vector3(atan(slope), yaw, 0)
	root.transform = Transform3D(Basis(Vector3.BACK, -lean), Vector3.ZERO)
	var piv := Vector3(0, 0.0, 0.777); var B := Basis(Vector3.RIGHT, wheelie)
	root.transform = root.transform * Transform3D(B, piv - B * piv)
	chassis.transform = Transform3D(Basis(Vector3.RIGHT, pitch * -1.0), Vector3(0, -bump * 0.8, 0))
	spin -= v * dt / 0.279; fwheel.rotation.x = spin; rwheel.rotation.x = spin
	fork.rotation.y = -steer * lerpf(0.42, 0.05, smoothstep(1.0, 12.0, absf(v)))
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
	for r in city.near(p, 0):
		if not r.grow(R).has_point(p): continue
		var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y)); var d := p - q; var L := d.length()
		if L > 0.0001:
			if L < R: _push(d / L, R - L)
		else:
			var ds := [p.x - r.position.x, r.end.x - p.x, p.y - r.position.y, r.end.y - p.y]; var k := ds.find(ds.min()); _push([Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)][k], ds[k] + R)
		if fall > 0.0: return
		p = Vector2(position.x, position.z)
	for c in city.near(p, 1):
		var d := p - Vector2(c.x, c.y)
		if absf(d.x) > c.z + 5.0 or absf(d.y) > c.z + 5.0: continue
		var L := d.length(); var rr: float = c.z + 0.4
		if L < rr and L > 0.001: _push(d / L, rr - L); if fall > 0.0: return
	if position.x < Hill.X0:
		var hp := city.hillroad.push(p)
		if not hp.is_empty():
			_push(hp[0], hp[1])
			if fall > 0.0: return
	for c in life.cars:
		var d: Vector3 = position - c.pos
		if absf(d.x) > 4.0 or absf(d.z) > 4.0: continue
		var f: float = d.dot(c.dir); var rt: Vector3 = c.dir.cross(Vector3.UP); var s := d.dot(rt); var hx := 0.88 + 0.45; var hz: float = c.hl + 0.5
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
	for r in city.near(pos2, 0): if r.grow(0.3).has_point(pos2): g.x = rider.global_position.x; g.z = rider.global_position.z; fly.x *= -0.2; fly.z *= -0.2; break
	var lying := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -1.45)
	if g.y < floor_y - 0.2: g.y = floor_y - 0.2; fly.y = absf(fly.y) * 0.18; fly.x *= exp(-dt * 5.0); fly.z *= exp(-dt * 5.0)
	rider.global_transform = Transform3D(rider.global_transform.basis.orthonormalized().slerp(lying, 1.0 - exp(-dt * 5.0)), g)

func _wall_only() -> void:
	var p := Vector2(position.x, position.z)
	if position.x < Hill.X0:
		var hp := city.hillroad.push(p)
		if not hp.is_empty(): position.x += hp[0].x * hp[1]; position.z += hp[0].y * hp[1]
	for r in city.near(p, 0):
		if r.grow(0.5).has_point(p):
			var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y)); var d := p - q; var L := d.length()
			if L > 0.001 and L < 0.5: position.x += d.x / L * (0.5 - L); position.z += d.y / L * (0.5 - L)

func set_light(n: float) -> void:
	head_light.light_energy = 11.0 * n; head_light.visible = n > 0.05
func update_tail(night: float) -> void:
	var b := in_brake > 0.0; tail_mat.emission_energy_multiplier = 3.5 if b else 1.0 + night; glow_mat.albedo_color.a = (0.75 if b else 0.12) + 0.25 * night
