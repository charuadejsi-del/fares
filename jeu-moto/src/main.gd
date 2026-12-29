extends Node3D
## Dzair Moto - boucle de jeu, livraisons, camera, lumiere, sons.
var city: City; var life: Life; var bike: Bike; var hud: Hud
var cam: Camera3D; var sun: DirectionalLight3D; var env: Environment; var rain_mesh: MeshInstance3D
var time_i := 1; var rain := false; var night := 0.0
var t := 0.0
var money := 0; var best := 0; var done := 0
var stage := 0; var target = null; var from_i := -1; var time_left := 0.0; var time_tot := 0.0
var route := PackedVector3Array(); var route_t := 0.0; var route_node: MeshInstance3D; var route_mat: StandardMaterial3D; var beacon: Node3D
var cam_mode := 0; var cam_yaw := 0.0; var cam_pos := Vector3.ZERO; var shake := 0.0
var snd := {}
var coins: MultiMesh; var coin_pos: Array = []; var coin_on: Array = []
var auto := false; var stuck := 0.0
const SAVE := "user://dzair.cfg"

func _ready() -> void:
	randomize()
	city = City.new(); add_child(city); city.build()
	life = Life.new(); add_child(life); life.setup(city)
	bike = Bike.new(); bike.city = city; bike.life = life; add_child(bike); bike.build(); bike.crashed.connect(_on_crash)
	cam = Camera3D.new(); cam.near = 0.12; cam.far = 1700.0; cam.fov = 62.0; add_child(cam); cam.current = true
	env = Environment.new(); var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	env.background_mode = Environment.BG_SKY; env.sky = Sky.new(); env.sky.sky_material = PanoramaSkyMaterial.new(); env.sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_white = 6.0; env.tonemap_exposure = 1.0
	env.fog_enabled = true; env.fog_sky_affect = 0.0; env.glow_enabled = true; env.glow_intensity = 0.55; env.glow_bloom = 0.02; env.glow_hdr_threshold = 1.0
	sun = DirectionalLight3D.new(); sun.shadow_enabled = true; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; sun.directional_shadow_max_distance = 75.0; sun.directional_shadow_split_1 = 0.2; sun.shadow_bias = 0.04; sun.shadow_normal_bias = 1.2; sun.directional_shadow_fade_start = 0.85; add_child(sun)
	_rain(); _coins(); _markers(); _sounds()
	var cl := CanvasLayer.new(); add_child(cl); hud = Hud.new(); hud.game = self; cl.add_child(hud); hud.pressed.connect(_on_button)
	var cf := ConfigFile.new(); if cf.load(SAVE) == OK: best = cf.get_value("s", "best", 0)
	bike.reset_to(Vector3(2.7, 0, 150), 0.0); cam_yaw = bike.yaw; apply_time()
	if OS.get_environment("DZ_AUDIT") != "":
		var acc := {}; _audit(self, acc); var ks := acc.keys(); ks.sort_custom(func(a, b): return acc[a].x > acc[b].x)
		for k in ks.slice(0, 22): print("AUDIT ", acc[k], " ", k)
		get_tree().quit(); return
	if OS.get_environment("DZ_SMOKE") != "": _smoke()
	elif OS.get_environment("DZ_SHOT") != "": _shots()

func time_name() -> String: return ["نهار", "غروب", "ليل"][time_i]

func apply_time() -> void:
	var T = [
		{sky = "sky_day", d = Vector3(-0.66, 0.85, 0), c = Color(1.0, 0.89, 0.72), e = 1.7, a = 0.8, fog = Color(0.70, 0.80, 0.90), fd = 0.0006, n = 0.0},
		{sky = "sky_sunset", d = Vector3(-0.30, 1.02, 0), c = Color(1.0, 0.76, 0.54), e = 1.5, a = 0.75, fog = Color(0.80, 0.60, 0.52), fd = 0.0009, n = 0.35},
		{sky = "sky_night", d = Vector3(-0.8, -0.6, 0), c = Color(0.55, 0.66, 1.0), e = 0.3, a = 0.62, fog = Color(0.07, 0.09, 0.15), fd = 0.0022, n = 1.0}][time_i]
	night = T.n; var sky: String = T.sky; var e: float = T.e; var fog: Color = T.fog; var fd: float = T.fd; var am: float = T.a
	if rain and time_i < 2: sky = "sky_rain"; e *= 0.22; fog = Color(0.60, 0.63, 0.66) if time_i == 0 else Color(0.52, 0.47, 0.47); fd = 0.0042; am = 0.8 if time_i == 0 else 0.6; night = maxf(night, 0.3)
	elif rain: fd = 0.0045
	var sk := Sky.new(); var pm := PanoramaSkyMaterial.new(); pm.panorama = City.tx(sky); sk.sky_material = pm; sk.radiance_size = Sky.RADIANCE_SIZE_128; env.sky = sk
	env.sky_rotation = Vector3(0, [0.0, 2.6, 0.0][time_i], 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if time_i == 2 else Environment.AMBIENT_SOURCE_SKY; env.ambient_light_color = Color(0.30, 0.38, 0.62) if time_i == 2 else Color(0.62, 0.66, 0.74); env.ambient_light_sky_contribution = [1.0, 0.45, 0.0][time_i]; env.tonemap_exposure = [1.0, 0.95, 1.25][time_i]
	env.ambient_light_energy = am; env.background_energy_multiplier = 1.0; env.fog_light_color = fog; env.fog_density = fd
	sun.rotation = T.d; sun.light_color = T.c; sun.light_energy = e; sun.shadow_opacity = 0.96
	city.set_time(night, 1.0 if rain else 0.0); life.set_night(night); bike.set_light(night); bike.wet = 1.0 if rain else 0.0
	rain_mesh.visible = rain; route_mat.albedo_color = Color(1.0, 0.72, 0.2, 0.5)

func _rain() -> void:
	rain_mesh = MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 4.5; c.bottom_radius = 4.5; c.height = 11.0; c.cap_top = false; c.cap_bottom = false; rain_mesh.mesh = c
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/rain.gdshader"); m.set_shader_parameter("amount", 1.0); rain_mesh.material_override = m; rain_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(rain_mesh)
	var r2 := rain_mesh.duplicate(); r2.scale = Vector3(2.2, 1.3, 2.2); rain_mesh.add_child(r2)

func _coins() -> void:
	var g := Geo.new(); var m := StandardMaterial3D.new(); m.albedo_color = Color(1.0, 0.72, 0.2); m.metallic = 0.7; m.roughness = 0.25; m.emission_enabled = true; m.emission = Color(1, 0.6, 0.1); m.emission_energy_multiplier = 0.35
	g.tube(m, Vector3(0, 0, -0.03), Vector3(0, 0, 0.03), 0.3, 0.3, 20); g.tube(m, Vector3(0, 0, 0.03), Vector3(0, 0, -0.03), 0.3, 0.3, 20)
	for ix in City.XS.size():
		for iz in City.ZS.size() - 1:
			if (ix * 3 + iz) % 2 == 0: for k in 5: coin_pos.append(Vector3(City.XS[ix] + (2.4 if iz % 2 else -2.4), 0.8, City.ZS[iz] + 30 + k * 6))
	for iz in City.ZS.size():
		for ix in City.XS.size() - 1:
			if (ix + iz) % 3 == 0: for k in 4: coin_pos.append(Vector3(City.XS[ix + 1] + 30 + k * 6, 0.8, City.ZS[iz] + 2.2))
	coins = MultiMesh.new(); coins.transform_format = MultiMesh.TRANSFORM_3D; coins.mesh = g.mesh(); coins.instance_count = coin_pos.size(); coin_on.resize(coin_pos.size()); coin_on.fill(0.0)
	var mi := MultiMeshInstance3D.new(); mi.multimesh = coins; mi.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 20, 800)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

func _markers() -> void:
	route_mat = StandardMaterial3D.new(); route_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; route_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; route_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	route_node = MeshInstance3D.new(); route_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(route_node)
	beacon = Node3D.new(); add_child(beacon); var g := Geo.new()
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.vertex_color_use_as_albedo = true
	for i in 28:
		var a := TAU * i / 28.0; var b := TAU * (i + 1) / 28.0; var p := Vector3(cos(a), 0, sin(a)) * 2.4; var q := Vector3(cos(b), 0, sin(b)) * 2.4
		g.quad(m, p, q, q + Vector3.UP * 2.2, p + Vector3.UP * 2.2, Rect2(0, 0, 1, 1), Color(1, 0.7, 0.2, 0.75), Color(1, 0.7, 0.2, 0.0)); g.quad(m, p * 0.12, q * 0.12, q * 0.12 + Vector3.UP * 45, p * 0.12 + Vector3.UP * 45, Rect2(0, 0, 1, 1), Color(1, 0.7, 0.2, 0.4), Color(1, 0.7, 0.2, 0.0))
	g.node(beacon, false); beacon.visible = false

func _sounds() -> void:
	for n in ["engine", "wind", "sea", "rain", "city", "skid", "horn", "coin", "crash", "win", "fail", "pick"]:
		var p := AudioStreamPlayer.new(); var s: AudioStreamWAV = load("res://sounds/" + n + ".wav").duplicate()
		if n in ["engine", "wind", "sea", "rain", "city", "skid"]: s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_begin = 0; s.loop_end = int(s.get_length() * s.mix_rate) - 1
		p.stream = s; add_child(p); snd[n] = p
		if s.loop_mode != AudioStreamWAV.LOOP_DISABLED: p.volume_db = -80; p.play()
	snd.coin.volume_db = -8; snd.horn.volume_db = -5; snd.win.volume_db = -5; snd.pick.volume_db = -6; snd.fail.volume_db = -5

func _on_button(id: String) -> void:
	match id:
		"start": start_game()
		"time": time_i = (time_i + 1) % 3; apply_time()
		"rain": rain = not rain; apply_time()
		"pause": hud.mode = "pause"
		"resume": hud.mode = "play"
		"menu": _save(); hud.mode = "menu"; target = null; beacon.visible = false; route = PackedVector3Array(); route_node.mesh = null; bike.reset_to(Vector3(2.7, 0, 150), 0.0)
		"cam": cam_mode = (cam_mode + 1) % 3
		"horn": snd.horn.play()

func start_game() -> void:
	money = 0; done = 0; from_i = -1; coin_on.fill(0.0); hud.mode = "play"; bike.reset_to(Vector3(2.7, 0, 150), 0.0); cam_yaw = bike.yaw; cam_pos = Vector3.ZERO; new_pickup(true)

func new_pickup(first := false) -> void:
	stage = 0; bike.box_case.visible = false; var i := 0 if first else from_i
	while i == from_i: i = randi() % city.places.size()
	from_i = i; set_target(i); hud.say("اتبع الخط الأصفر لأخذ الطلبية" if first else "طلبية جديدة", Color.WHITE, 4.0)

func set_target(i: int) -> void:
	target = city.places[i]; beacon.position = target.pos; beacon.visible = true; _reroute()

func _reach() -> void:
	if stage == 0:
		snd.pick.play(); stage = 1; bike.box_case.visible = true; var i := from_i; var d := 0.0
		for k in 30:
			i = randi() % city.places.size(); d = city.places[i].pos.distance_to(target.pos)
			if i != from_i and d > 120.0: break
		from_i = i; set_target(i); time_tot = maxf(26.0, path_len() / maxf(8.5, 7.4 + done * 0.35) + 10.0); time_left = time_tot; hud.say("انطلق! الزبون ينتظر", Hud.GOLD)
	else:
		snd.win.play(); done += 1; var tip := int(time_left * 6.0); var pay := 250 + int(path_len_from * 0.5) + tip; money += pay; hud.say("تم التوصيل  +%d دج" % pay, Hud.GOLD, 3.5); _save(); new_pickup()
var path_len_from := 0.0

func path_len() -> float:
	var L := 0.0; for i in route.size() - 1: L += route[i].distance_to(route[i + 1])
	path_len_from = L; return L

func _save() -> void:
	if money > best: best = money; var cf := ConfigFile.new(); cf.set_value("s", "best", best); cf.save(SAVE)

func _on_crash() -> void:
	snd.crash.play(); shake = 1.0; hud.say("آي! انتبه للطريق", Color(1, 0.5, 0.4), 2.2); if stage == 1: time_left -= 3.0

## --- itineraire (Dijkstra sur la grille) ---
func _near_edges(p: Vector3) -> Array:
	# renvoie les noeuds accessibles depuis p et la projection sur la rue
	var bx := 0; var bz := 0
	for i in City.XS.size(): if absf(City.XS[i] - p.x) < absf(City.XS[bx] - p.x): bx = i
	for i in City.ZS.size(): if absf(City.ZS[i] - p.z) < absf(City.ZS[bz] - p.z): bz = i
	if absf(City.XS[bx] - p.x) <= absf(City.ZS[bz] - p.z):
		var pr := Vector3(City.XS[bx], 0, clampf(p.z, City.ZS[0], City.ZS[-1])); var o := 0
		while o < City.ZS.size() - 2 and City.ZS[o + 1] < pr.z: o += 1
		return [pr, Vector2i(bx, o), Vector2i(bx, o + 1)]
	var pr2 := Vector3(clampf(p.x, City.XS[-1], 0), 0, City.ZS[bz]); var k := 0
	while k < City.XS.size() - 2 and City.XS[k + 1] > pr2.x: k += 1
	return [pr2, Vector2i(k, bz), Vector2i(k + 1, bz)]

func _reroute() -> void:
	if target == null: return
	var A := _near_edges(bike.position); var B := _near_edges(target.pos); var pts := PackedVector3Array()
	var same: bool = (A[1] == B[1] and A[2] == B[2])
	if same: pts = PackedVector3Array([A[0], B[0], target.pos])
	else:
		var dist := {}; var prev := {}; var open := []
		for n in [A[1], A[2]]: dist[n] = life.npos(n).distance_to(A[0]) + (6.0 if (life.npos(n) - A[0]).dot(bike.fwd()) < -2.0 else 0.0); open.append(n)
		while open.size() > 0:
			var bi := 0
			for i in open.size(): if dist[open[i]] < dist[open[bi]]: bi = i
			var n: Vector2i = open.pop_at(bi)
			for q in life.neigh(n):
				var d: float = dist[n] + life.npos(n).distance_to(life.npos(q))
				if not dist.has(q) or d < dist[q] - 0.01: dist[q] = d; prev[q] = n; if not open.has(q): open.append(q)
		var e: Vector2i = B[1] if dist[B[1]] + life.npos(B[1]).distance_to(B[0]) < dist[B[2]] + life.npos(B[2]).distance_to(B[0]) else B[2]
		var rev := [e]; while prev.has(rev[-1]): rev.append(prev[rev[-1]])
		rev.reverse(); pts.append(A[0]); for n in rev: pts.append(life.npos(n))
		pts.append(B[0]); pts.append(target.pos)
	route = pts
	var im := ImmediateMesh.new(); im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, route_mat); var L := 0.0
	for i in pts.size() - 1:
		var a := pts[i]; var d := pts[i + 1] - a; var ln := d.length(); if ln < 0.1: continue
		d /= ln; var r := d.cross(Vector3.UP); var s := fposmod(-L, 4.0)
		while s < ln - 1.4 and L + s < 170.0:
			var p := a + d * s + Vector3.UP * 0.05
			for q in [[p - r * 0.55, p + d * 0.7, p + d * 1.35], [p - r * 0.55, p + d * 1.35, p - r * 0.55 + d * 0.65], [p + r * 0.55, p + d * 1.35, p + d * 0.7], [p + r * 0.55, p + r * 0.55 + d * 0.65, p + d * 1.35]]:
				for v in q: im.surface_add_vertex(v)
			s += 4.0
		L += ln
	im.surface_add_vertex(Vector3.ZERO); im.surface_add_vertex(Vector3.ZERO); im.surface_add_vertex(Vector3.ZERO); im.surface_end(); route_node.mesh = im

var q_t := 0.0; var q_n := 0; var q_lvl := 0
func _quality(dt: float) -> void:
	# baisse progressivement le rendu si le telephone ne suit pas
	q_t += dt; q_n += 1
	if q_t < 3.0: return
	var fps := q_n / q_t; q_t = 0.0; q_n = 0
	if t < 6.0 or q_lvl >= 4 or fps > (40.0 if q_lvl < 2 else 27.0): return
	q_lvl += 1; var vp := get_viewport()
	match q_lvl:
		1: vp.scaling_3d_scale = 0.85; sun.directional_shadow_max_distance = 60.0
		2: vp.scaling_3d_scale = 0.72; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; sun.directional_shadow_max_distance = 42.0; cam.far = 1100.0
		3: vp.scaling_3d_scale = 0.62; vp.msaa_3d = Viewport.MSAA_DISABLED; env.glow_enabled = false; vp.mesh_lod_threshold = 4.0
		4: vp.scaling_3d_scale = 0.52; sun.directional_shadow_max_distance = 26.0; get_tree().root.get_viewport().positional_shadow_atlas_size = 0

func _process(dt: float) -> void:
	_quality(dt)
	dt = minf(dt, 0.05)
	if hud.mode == "pause": return
	t += dt; city.update_signals(t)
	if hud.mode == "play": _controls()
	else: bike.in_gas = 0.0; bike.in_brake = 0.0; bike.in_steer = 0.0
	if auto: _autopilot(dt)
	var n := ceili(dt / 0.0167)
	for i in n: bike.tick(dt / n)
	if bike.hit_force > 1.5 and bike.fall <= 0.0: shake = maxf(shake, bike.hit_force * 0.05)
	bike.update_tail(night)
	if bike.fall > 2.6: _respawn()
	life.tick(dt, t, bike.position, absf(bike.v))
	if hud.mode == "play": _mission(dt); _coin(dt)
	_camera(dt); _audio(dt)

func _respawn() -> void:
	var A := _near_edges(bike.position); var p: Vector3 = A[0]; var f := bike.fwd(); var along_x: bool = absf(life.npos(A[1]).x - life.npos(A[2]).x) > 1.0
	var d := Vector3(signf(f.x) if absf(f.x) > 0.01 else 1.0, 0, 0) if along_x else Vector3(0, 0, signf(f.z) if absf(f.z) > 0.01 else 1.0)
	var r := d.cross(Vector3.UP); bike.reset_to(p + r * 1.4, atan2(-d.x, -d.z)); cam_pos = Vector3.ZERO; cam_yaw = bike.yaw

func _controls() -> void:
	var k := func(a, b): return Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b)
	bike.in_gas = 1.0 if hud.held("gas") or hud.held("wheelie") or k.call(KEY_UP, KEY_W) else 0.0
	bike.in_brake = 1.0 if hud.held("brake") or k.call(KEY_DOWN, KEY_S) else 0.0
	bike.in_steer = (1.0 if hud.held("right") or k.call(KEY_RIGHT, KEY_D) else 0.0) - (1.0 if hud.held("left") or k.call(KEY_LEFT, KEY_A) else 0.0)
	bike.in_wheelie = hud.held("wheelie") or Input.is_physical_key_pressed(KEY_SPACE)

func _mission(dt: float) -> void:
	if target == null: return
	beacon.rotation.y += dt; route_t += dt
	if route_t > 0.4: route_t = 0.0; _reroute()
	var d := Vector2(bike.position.x - target.pos.x, bike.position.z - target.pos.z).length()
	if d < 4.2 and bike.fall <= 0.0:
		if absf(bike.v) < 5.0: _reach()
		elif hud.msg_t <= 0.0: hud.say("توقف هنا", Color.WHITE, 0.6)
	if stage == 1:
		time_left -= dt
		if time_left <= 0.0: snd.fail.play(); hud.say("فات الوقت، ضاعت الطلبية", Color(1, 0.45, 0.35), 3.5); new_pickup()

func _coin(dt: float) -> void:
	var by := Basis(Vector3.UP, t * 2.6)
	for i in coin_pos.size():
		if coin_on[i] > 0.0: coin_on[i] -= dt
		var p: Vector3 = coin_pos[i]; var on: bool = coin_on[i] <= 0.0
		if on and absf(p.x - bike.position.x) < 1.1 and absf(p.z - bike.position.z) < 1.3 and bike.fall <= 0.0: coin_on[i] = 60.0; on = false; money += 10; snd.coin.play()
		if on and absf(p.x - bike.position.x) + absf(p.z - bike.position.z) > 130.0 and t > 1.0: continue
		coins.set_instance_transform(i, Transform3D(by if on else Basis.IDENTITY.scaled(Vector3.ZERO), p))

func _camera(dt: float) -> void:
	rain_mesh.position = cam.position
	if hud.mode == "menu":
		var a := t * 0.12 + 0.6; cam.position = bike.position + Vector3(sin(a) * 4.2, 1.5, cos(a) * 4.2); cam.look_at(bike.position + Vector3.UP * 0.8); cam.fov = 50; return
	shake = maxf(0.0, shake - dt * 2.4); var sp := clampf(absf(bike.v) / 34.0, 0, 1)
	cam_yaw = lerp_angle(cam_yaw, bike.yaw + bike.slip * 0.35, 1.0 - exp(-dt * lerpf(5.0, 7.0, sp)))
	var B := Basis(Vector3.UP, cam_yaw); var foc := bike.position
	if cam_mode == 2 and bike.fall <= 0.0:
		var hb := Basis(Vector3.UP, bike.yaw); cam.transform = Transform3D(hb * Basis(Vector3.BACK, -bike.lean * 0.55) * Basis(Vector3.RIGHT, -0.10 + bike.wheelie * 0.7), bike.position + hb * Vector3(bike.lean * 0.55, 1.52 + bike.wheelie * 0.4, -0.12)); cam.fov = lerpf(70, 88, sp)
	else:
		var dist: float = [lerpf(3.5, 4.3, sp), lerpf(5.6, 6.8, sp)][mini(cam_mode, 1)]; var hh: float = [1.72, 2.6][mini(cam_mode, 1)]
		var want := foc + B * Vector3(0, hh, dist)
		var k := 1.0
		for i in 7:      # evite de traverser les murs
			var q := foc.lerp(want, 0.3 + 0.7 * i / 6.0); var hit := false
			for r in city.near(Vector2(q.x, q.z), 0): if r.size.y > 6.0 and r.size.x > 6.0 and r.grow(0.25).has_point(Vector2(q.x, q.z)): hit = true; break
			if hit: k = maxf(0.25, 0.3 + 0.7 * (i - 1) / 6.0); break
		var p := foc.lerp(want, k); p.y = foc.y + hh
		cam_pos = p if cam_pos == Vector3.ZERO else Vector3(p.x, lerpf(cam_pos.y, p.y, 1.0 - exp(-dt * 8.0)), p.z); cam.position = cam_pos
		cam.look_at(foc + B * Vector3(0, 1.12, -1.6)); cam.rotate_object_local(Vector3.BACK, -bike.lean * 0.16); cam.fov = lerpf(58, 76, sp)
	if shake > 0.0: cam.h_offset = randf_range(-0.05, 0.05) * shake; cam.v_offset = randf_range(-0.05, 0.05) * shake
	else: cam.h_offset = 0; cam.v_offset = 0

func _vol(n: String, x: float, dt: float) -> void:
	var p: AudioStreamPlayer = snd[n]; p.volume_db = linear_to_db(maxf(0.0001, lerpf(db_to_linear(p.volume_db), x, 1.0 - exp(-dt * 8.0))))
func _audio(dt: float) -> void:
	var sp := absf(bike.v); var play := hud.mode == "play"
	var gear := fmod(sp, 9.5) / 9.5 if sp < 28.5 else 0.7 + (sp - 28.5) * 0.05
	var rpm := 0.62 + clampf(sp / 9.0, 0, 1) * 0.42 + gear * 0.5 + bike.in_gas * 0.18
	snd.engine.pitch_scale = lerpf(snd.engine.pitch_scale, rpm, 1.0 - exp(-dt * 7.0)); _vol("engine", (0.26 + 0.24 * bike.in_gas) if play and bike.fall <= 0.0 else 0.0, dt)
	_vol("wind", pow(clampf(sp / 34.0, 0, 1), 2.0) * 0.4, dt); _vol("sea", 0.22 * clampf(1.0 + bike.position.x / 90.0, 0.03, 1.0), dt); _vol("city", 0.14, dt); _vol("rain", 0.3 if rain else 0.0, dt)
	_vol("skid", 0.26 if play and bike.fall <= 0.0 and (absf(bike.slip) > 0.16 or (bike.in_brake > 0.0 and bike.v > 13.0)) else 0.0, dt)

func _notification(w: int) -> void:
	if w == NOTIFICATION_WM_GO_BACK_REQUEST and hud:
		if hud.mode == "play": hud.mode = "pause"
		elif hud.mode == "pause": hud.mode = "play"
		else: get_tree().quit()
	elif w == NOTIFICATION_APPLICATION_PAUSED and hud and hud.mode == "play": hud.mode = "pause"

## --- pilote automatique : sert aux tests ---
func _autopilot(dt: float) -> void:
	if target == null or route.size() < 2 or bike.fall > 0.0: return
	var pos := bike.position; var look := 7.0 + absf(bike.v) * 0.55; var acc := 0.0; var aim := target.pos as Vector3; var turn := 99.0
	for i in route.size() - 1:
		var a := route[i]; var b := route[i + 1]; var ln := a.distance_to(b); if ln < 0.1: continue
		var d := (b - a) / ln
		if acc + ln > look:
			aim = a + d * (look - acc) + d.cross(Vector3.UP) * (1.3 if i < route.size() - 2 else 0.0); break
		acc += ln
	acc = 0.0
	for i in route.size() - 2:
		acc += route[i].distance_to(route[i + 1]); var d0 := (route[i + 1] - route[i]).normalized(); var d1 := (route[i + 2] - route[i + 1]).normalized()
		if d0.dot(d1) < 0.7 and route[i].distance_to(route[i + 1]) > 0.5: turn = acc; break
	var to := aim - pos; var ang := wrapf(atan2(-to.x, -to.z) - bike.yaw, -PI, PI); bike.in_steer = clampf(-ang * 2.6, -1, 1)
	var dt_t := Vector2(target.pos.x - pos.x, target.pos.z - pos.z).length(); var tv := minf(14.0, 5.5 + maxf(0.0, turn - 9.0) * 0.4); tv = minf(tv, 2.5 + dt_t * 0.35); if absf(ang) > 0.8: tv = minf(tv, 4.0)
	for c in life.cars:
		var d: Vector3 = c.pos - pos; var f := d.dot(bike.fwd()); if f > 0 and f < 14 and absf(d.cross(bike.fwd()).y) < 1.7: tv = minf(tv, maxf(0.0, (f - 5.0) * 0.8))
	stuck = stuck + dt if absf(bike.v) < 0.4 else 0.0
	if stuck > 5.0: tv = 5.0; if stuck > 9.0: _respawn(); stuck = 0.0
	bike.in_gas = 1.0 if bike.v < tv - 0.3 else 0.0; bike.in_brake = 1.0 if bike.v > tv + 1.2 else 0.0

func _smoke() -> void:
	await get_tree().process_frame
	print("SMOKE scene ok, murs=", city.rects.size(), " voitures=", life.cars.size(), " garees=", city.parked.size())
	seed(7); start_game(); auto = true
	var steps := 0; var picks := 0; var ls := 0; var cr := [0]; bike.crashed.connect(func(): cr[0] += 1)
	var moved := 0.0; var lp := bike.position
	set_process(false)
	while steps < 60 * 420 and done < 3:
		_process(1.0 / 60.0); steps += 1; moved += bike.position.distance_to(lp); lp = bike.position
		if stage == 1 and ls == 0: picks += 1
		ls = stage
		if is_nan(bike.position.x) or bike.position.x > 17.5 or absf(bike.position.z) > 312.0: print("SMOKE hors carte ", bike.position); get_tree().quit(1); return
	print("SMOKE livraisons=", done, " ramassages=", picks, " temps=", steps / 60, "s distance=", int(moved), "m chutes=", cr[0], " argent=", money)
	# chute volontaire contre un mur
	auto = false; bike.reset_to(Vector3(-40, 0, 42), 0.0); bike.v = 25.0; var c0: int = cr[0]
	for i in 200: bike.tick(1.0 / 60.0)
	print("SMOKE chute=", cr[0] > c0)
	for m in 3: time_i = m; rain = m == 1; apply_time(); await get_tree().process_frame
	var ok: bool = done >= 2 and picks >= 2 and cr[0] > c0
	print("SMOKE all ok" if ok else "SMOKE ECHEC"); get_tree().quit(0 if ok else 1)

func _shots() -> void:
	var dir := OS.get_environment("DZ_SHOT"); var only := OS.get_environment("DZ_ONLY"); set_process(false)
	var shot := func(n: String):
		_coin(0.0); hud._process(0.0)
		for i in 4: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(dir + "/" + n + ".jpg", 0.9)
		print("SHOT ", n, " appels=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	var run := func(n: int): for i in n: _process(1.0 / 60.0)
	start_game(); auto = true; var t0 := Time.get_ticks_usec(); for i in 600: _process(1.0 / 60.0)
	print("SHOT logique par image = %.2f ms" % ((Time.get_ticks_usec() - t0) / 600000.0)); _on_button("menu"); auto = false
	run.call(2); if only == "" or only.contains("menu"): await shot.call("01_menu")
	start_game(); auto = true; time_i = 0; apply_time(); run.call(230); if only == "" or only.contains("day"): await shot.call("02_jour")
	run.call(500); if only == "" or only.contains("day"): await shot.call("03_ville")
	auto = false; time_i = 1; apply_time(); bike.reset_to(Vector3(3, 0, -60), 0.0); cam_yaw = 0; bike.v = 24; bike.in_steer = 1.0; run.call(0); bike.steer = 0.9; bike.lean = 0.55
	for i in 6: bike.in_gas = 1; bike.in_steer = 0.8; bike.tick(0.016)
	cam_pos = Vector3.ZERO; _camera(0.1); if only == "" or only.contains("sun"): await shot.call("04_coucher")
	bike.reset_to(Vector3(-1.6, 0, 60), 0.0); cam.position = bike.position + Vector3(-3.0, 1.1, -3.1); cam.look_at(bike.position + Vector3.UP * 0.75); cam.fov = 42
	if only == "" or only.contains("bike"): await shot.call("05_moto")
	time_i = 2; apply_time(); bike.reset_to(Vector3(-86.2, 0, -30), PI); cam_yaw = PI; bike.v = 15; cam_pos = Vector3.ZERO
	for i in 30: bike.in_steer = 0; bike.in_gas = 1; bike.tick(0.016); bike.update_tail(1.0); _camera(0.016)
	if only == "" or only.contains("night"): await shot.call("06_nuit")
	if only.contains("night"): cam.position = bike.position + Vector3(4, 9, -14); cam.look_at(bike.position + Vector3(0, 0, 14)); await shot.call("06b_nuit_haut")
	rain = true; apply_time(); bike.reset_to(Vector3(-126, 0, -40), PI / 2); cam_yaw = PI / 2; bike.v = 15; cam_pos = Vector3.ZERO
	for i in 30: bike.tick(0.016); _camera(0.016)
	if only == "" or only.contains("rain"): await shot.call("07_pluie_nuit")
	time_i = 0; apply_time(); if only == "" or only.contains("rain"): await shot.call("08_pluie_jour")
	rain = false; time_i = 1; apply_time(); hud.visible = false; cam.position = Vector3(60, 34, 190); cam.look_at(Vector3(-120, 12, -60)); cam.fov = 60; if only == "" or only.contains("aer"): await shot.call("09_vue")
	time_i = 0; apply_time(); if only == "" or only.contains("aer"): await shot.call("10_vue_jour")
	get_tree().quit()

func _audit(n: Node, acc: Dictionary, path := "") -> void:
	var cnt := 0; var inst := 1; var m: Mesh = null
	if n is MultiMeshInstance3D: m = n.multimesh.mesh; inst = n.multimesh.instance_count
	elif n is MeshInstance3D: m = n.mesh
	if m:
		for i in m.get_surface_count():
			var a := m.surface_get_arrays(i); cnt += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] != null and a[Mesh.ARRAY_INDEX].size() > 0 else a[Mesh.ARRAY_VERTEX].size()) / 3
		var k := "%s|%s|far=%d" % [path.get_slice("/", 1) + "/" + path.get_slice("/", 2), str(m.get_surface_count()), int(n.visibility_range_end)]
		acc[k] = acc.get(k, Vector3i.ZERO) + Vector3i(cnt * inst, 1, inst)
	for c in n.get_children(): _audit(c, acc, path + "/" + c.name)
