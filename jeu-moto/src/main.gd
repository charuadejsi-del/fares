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
var coins_node: Node3D; var coins: MultiMesh; var coin_pos: Array = []; var coin_on: Array = []
var auto := false; var stuck := 0.0; var headless := DisplayServer.get_name() == "headless"
const SAVE := "user://dzair.cfg"

func _ready() -> void:
	randomize()
	city = City.new(); add_child(city); city.build()
	life = Life.new(); add_child(life); life.setup(city)
	bike = Bike.new(); bike.city = city; bike.life = life; add_child(bike); bike.build(); bike.crashed.connect(_on_crash)
	cam = Camera3D.new(); cam.near = 0.12; cam.far = 7000.0 if Gfx.PC else 1700.0; cam.fov = 62.0; add_child(cam); cam.current = true
	env = Environment.new(); var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	env.background_mode = Environment.BG_SKY; env.sky = Sky.new(); env.sky.sky_material = PanoramaSkyMaterial.new(); env.sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_white = 6.0; env.tonemap_exposure = 1.0
	env.fog_enabled = true; env.fog_sky_affect = 0.0; env.glow_enabled = false
	sun = DirectionalLight3D.new(); sun.shadow_enabled = true; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; sun.directional_shadow_max_distance = 75.0; sun.directional_shadow_split_1 = 0.2; sun.shadow_bias = 0.04; sun.shadow_normal_bias = 1.2; sun.directional_shadow_fade_start = 0.85; add_child(sun)
	if Gfx.PC: _env_pc()
	_rain(); _coins(); _markers(); _sounds()
	var cl := CanvasLayer.new(); add_child(cl); hud = Hud.new(); hud.game = self; cl.add_child(hud); hud.pressed.connect(_on_button)
	var cf := ConfigFile.new(); if cf.load(SAVE) == OK: best = cf.get_value("s", "best", 0)
	bike.reset_to(Vector3(2.7, 0, 150), 0.0); cam_yaw = bike.yaw; apply_time()
	quality = clampi(int(cf.get_value("s", "quality", 2)), 0, 3); show_fps = cf.get_value("s", "fps", OS.has_feature("web")); apply_quality(true)
	print("Dzair Moto pret en ", Time.get_ticks_msec(), " ms")
	if OS.get_environment("DZ_AUDIT") != "":
		var acc := {}; _audit(self, acc); var ks := acc.keys(); ks.sort_custom(func(a, b): return acc[a].x > acc[b].x)
		for k in ks.slice(0, 22): print("AUDIT ", acc[k], " ", k)
		get_tree().quit(); return
	if OS.has_feature("web"): web_q = str(JavaScriptBridge.eval("location.search"))
	if OS.get_environment("DZ_SMOKE") != "": _smoke()
	elif OS.get_environment("DZ_SHOT") != "": quality = int(OS.get_environment("DZ_Q")) if OS.get_environment("DZ_Q") != "" else 2; apply_quality(true); _shots()

var web_q := ""
## place la moto dans le virage de reference (route de la colline, descente vers la ville)
func to_bend() -> void:
	var A := city.hillroad.at(106.0); var f: Vector3 = -A[2]; bike.reset_to(A[0] + f.cross(Vector3.UP) * 1.6, atan2(-f.x, -f.z)); cam_yaw = bike.yaw; cam_pos = Vector3.ZERO
	if target: _reroute()

## rendu PC : eclairage global, reflets, occlusion, lumiere volumetrique
func _env_pc() -> void:
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true; env.ssao_radius = 1.4; env.ssao_intensity = 2.0; env.ssao_power = 1.4; env.ssao_detail = 0.6; env.ssao_light_affect = 0.12
	env.ssil_radius = 5.0; env.ssil_intensity = 0.9
	env.ssr_max_steps = 72; env.ssr_fade_in = 0.12; env.ssr_fade_out = 2.0; env.ssr_depth_tolerance = 0.35
	env.sdfgi_cascades = 5; env.sdfgi_min_cell_size = 0.25; env.sdfgi_use_occlusion = true; env.sdfgi_bounce_feedback = 0.45; env.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT; env.sdfgi_read_sky_light = true; env.sdfgi_energy = 1.0; env.sdfgi_normal_bias = 1.3; env.sdfgi_probe_bias = 1.2
	env.volumetric_fog_density = 0.0016; env.volumetric_fog_anisotropy = 0.62; env.volumetric_fog_length = 130.0; env.volumetric_fog_detail_spread = 2.0; env.volumetric_fog_ambient_inject = 0.05; env.volumetric_fog_sky_affect = 0.15; env.volumetric_fog_gi_inject = 0.1
	env.glow_enabled = true; env.glow_intensity = 0.55; env.glow_strength = 0.95; env.glow_bloom = 0.02; env.glow_hdr_threshold = 1.15; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.adjustment_enabled = true; env.adjustment_contrast = 1.10; env.adjustment_saturation = 1.12
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS; sun.directional_shadow_split_1 = 0.055; sun.directional_shadow_split_2 = 0.16; sun.directional_shadow_split_3 = 0.42; sun.directional_shadow_blend_splits = true; sun.shadow_bias = 0.05; sun.shadow_normal_bias = 1.4; sun.light_volumetric_fog_energy = 1.4
	cam.far = 2600.0

func time_name() -> String: return ["نهار", "غروب", "ليل"][time_i]

func apply_time() -> void:
	var T = [
		{sky = "sky_day", d = Vector3(-0.72, -0.62, 0), c = Color(1.0, 0.92, 0.78), e = 1.6, a = 0.98, fog = Color(0.74, 0.80, 0.86), fd = 0.0005, n = 0.0},
		{sky = "sky_sunset", d = Vector3(-0.44, -0.42, 0), c = Color(1.0, 0.85, 0.68), e = 1.65, a = 1.0, fog = Color(0.86, 0.74, 0.70), fd = 0.0006, n = 0.0},
		{sky = "sky_night", d = Vector3(-0.8, -0.6, 0), c = Color(0.55, 0.66, 1.0), e = 0.3, a = 0.62, fog = Color(0.07, 0.09, 0.15), fd = 0.0022, n = 1.0}][time_i]
	night = T.n; var sky: String = T.sky; var e: float = T.e; var fog: Color = T.fog; var fd: float = T.fd; var am: float = T.a
	if rain and time_i < 2: sky = "sky_rain"; e *= 0.22; fog = Color(0.60, 0.63, 0.66) if time_i == 0 else Color(0.52, 0.47, 0.47); fd = 0.0042; am = 0.8 if time_i == 0 else 0.6; night = maxf(night, 0.3)
	elif rain: fd = 0.0045
	var sk := Sky.new(); var pm := PanoramaSkyMaterial.new(); pm.panorama = City.tx(sky); sk.sky_material = pm; sk.radiance_size = Sky.RADIANCE_SIZE_128; env.sky = sk
	env.sky_rotation = Vector3(0, [0.0, -0.42, 0.0][time_i], 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if time_i == 2 else Environment.AMBIENT_SOURCE_SKY; env.ambient_light_color = Color(0.30, 0.38, 0.62) if time_i == 2 else Color(0.74, 0.74, 0.75); env.ambient_light_sky_contribution = [0.55, 0.85, 0.0][time_i]; env.tonemap_exposure = [0.92, 1.05, 1.25][time_i]
	env.ambient_light_energy = am; env.background_energy_multiplier = 1.0; env.fog_light_color = fog; env.fog_density = fd
	sun.rotation = T.d; sun.light_color = T.c; sun.light_energy = e; sun.shadow_opacity = 0.96
	if Gfx.PC: _time_pc()
	RenderingServer.global_shader_parameter_set("sun_dir", sun.global_transform.basis.z if sun.is_inside_tree() else sun.transform.basis.z)
	city.set_time(night, 1.0 if rain else 0.0); life.set_night(night); bike.set_light(night); bike.wet = 1.0 if rain else 0.0
	rain_mesh.visible = rain; route_mat.albedo_color = Color(1.0, 0.72, 0.2, 0.5)

func _time_pc() -> void:
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/sky_pc.gdshader"); sm.set_shader_parameter("pano", (env.sky.sky_material as PanoramaSkyMaterial).panorama)
	sm.set_shader_parameter("amb_sat", [0.32, 0.45, 0.55][time_i]); sm.set_shader_parameter("amb_gain", [1.25, 1.2, 0.42][time_i]); sm.set_shader_parameter("amb_tint", [Color(1.0, 0.985, 0.96), Color(1.0, 0.97, 0.95), Color(1, 1, 1)][time_i]); sm.set_shader_parameter("disc", 0.0 if rain or time_i == 2 else 1.0)
	var sk := Sky.new(); sk.sky_material = sm; sk.process_mode = Sky.PROCESS_MODE_QUALITY; env.sky = sk
	env.sky.radiance_size = Sky.RADIANCE_SIZE_256; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = [1.0, 1.0, 1.0][time_i]; sun.light_energy = ([2.5, 2.7, 0.10][time_i]) * (0.16 if rain and time_i < 2 else 1.0)
	sun.light_color = [Color(1.0, 0.945, 0.86), Color(1.0, 0.80, 0.58), Color(0.55, 0.66, 1.0)][time_i]; env.tonemap_exposure = [1.22, 1.28, 1.5][time_i]; env.sdfgi_energy = [1.35, 1.35, 1.0][time_i]
	env.background_energy_multiplier = [1.15, 1.15, 0.8][time_i]; env.volumetric_fog_albedo = [Color(0.86, 0.90, 0.95), Color(0.98, 0.86, 0.74), Color(0.6, 0.7, 0.9)][time_i]; env.volumetric_fog_density = 0.0035 if rain else [0.00025, 0.0010, 0.0016][time_i]
	sun.shadow_enabled = time_i != 2; env.fog_density *= 0.55; sun.light_angular_distance = 0.5 if quality >= 3 else 0.0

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
	var mi := MultiMeshInstance3D.new(); coins_node = mi; mi.multimesh = coins; mi.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 20, 800)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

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
		"start":
			start_game()
			if web_q.contains("virage"): to_bend()
		"time": time_i = (time_i + 1) % 3; apply_time()
		"rain": rain = not rain; apply_time()
		"pause": hud.mode = "pause"
		"resume": hud.mode = "play"
		"qual": quality = (quality + 1) % QUAL.size(); soft = 0; apply_quality(true); _save()
		"fps": show_fps = not show_fps; _save()
		"menu": _save(); hud.mode = "menu"; warm = 0; target = null; beacon.visible = false; route = PackedVector3Array(); route_node.mesh = null; bike.reset_to(Vector3(2.7, 0, 150), 0.0)
		"cam": cam_mode = (cam_mode + 1) % 3
		"horn": snd.horn.play()
		"cred": hud.cred = not hud.cred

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
		from_i = i; set_target(i); time_tot = maxf(26.0, (path_len() - hill_len) / maxf(8.5, 7.4 + done * 0.35) + hill_len / 6.2 + 10.0); time_left = time_tot; hud.say("انطلق! الزبون ينتظر", Hud.GOLD)
	else:
		snd.win.play(); done += 1; var tip := int(time_left * 6.0); var pay := 250 + int(path_len_from * 0.5) + tip; money += pay; hud.say("تم التوصيل  +%d دج" % pay, Hud.GOLD, 3.5); _save(); new_pickup()
var path_len_from := 0.0

func path_len() -> float:
	var L := 0.0; hill_len = 0.0
	for i in route.size() - 1:
		var d := route[i].distance_to(route[i + 1]); L += d
		if route[i].x < Hill.X0: hill_len += d
	path_len_from = L; return L
var hill_len := 0.0

func _save() -> void:
	best = maxi(best, money); var cf := ConfigFile.new(); cf.set_value("s", "best", best); cf.set_value("s", "quality", quality); cf.set_value("s", "fps", show_fps); cf.save(SAVE)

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

func _grid_route(from: Vector3, to: Vector3, heading: bool) -> PackedVector3Array:
	var A := _near_edges(from); var B := _near_edges(to); var pts := PackedVector3Array()
	if A[1] == B[1] and A[2] == B[2]: return PackedVector3Array([A[0], B[0]])
	var dist := {}; var prev := {}; var open := []
	for n in [A[1], A[2]]: dist[n] = life.npos(n).distance_to(A[0]) + (6.0 if heading and (life.npos(n) - A[0]).dot(bike.fwd()) < -2.0 else 0.0); open.append(n)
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
	pts.append(B[0]); return pts

func _hill_span(ia: int, ta: float, ib: int, tb: float) -> PackedVector3Array:
	# points de l'axe de la route de la colline entre deux projections
	var h = city.hillroad; var o := PackedVector3Array(); o.append(h.pts[ia].lerp(h.pts[ia + 1], ta))
	if ia < ib: for i in range(ia + 1, ib + 1): o.append(h.pts[i])
	elif ia > ib: for i in range(ia, ib, -1): o.append(h.pts[i])
	o.append(h.pts[ib].lerp(h.pts[ib + 1], tb)); return o

func _reroute() -> void:
	if target == null: return
	var h = city.hillroad; var from := bike.position; var to: Vector3 = target.pos; var raw := PackedVector3Array()
	var fh := from.x < Hill.X0; var th := to.x < Hill.X0; var node := Vector3(City.XS[3], 0, 42.0)
	var ec := Vector2(Hill.EC.x, Hill.EC.y); var top: Vector3 = h.pts[h.pts.size() - 1]
	var fe := fh and Vector2(from.x, from.z).distance_to(ec) < Hill.ER + 5.0; var te := th and Vector2(to.x, to.z).distance_to(ec) < Hill.ER + 5.0
	var qa = h.proj(Vector2(from.x, from.z), false) if fh else [0, 0.0]; var qb = h.proj(Vector2(to.x, to.z), false) if th else [0, 0.0]
	if fe: raw.append(from); qa = [h.exit_i, 0.0]
	if te: qb = [h.exit_i, 0.0]
	if fe and te: pass
	elif not fh and not th: raw = _grid_route(from, to, true)
	elif not fh:
		raw = _grid_route(from, node, true); raw.append_array(_hill_span(0, 0.0, qb[0], qb[1]))
	elif not th:
		raw.append_array(_hill_span(qa[0], qa[1], 0, 0.0)); raw.append_array(_grid_route(node, to, false))
	else: raw.append_array(_hill_span(qa[0], qa[1], qb[0], qb[1]))
	raw.append(to)
	var pts := PackedVector3Array()
	for p in raw: if pts.is_empty() or pts[-1].distance_to(p) > 0.05: pts.append(p)
	route = pts
	var im := ImmediateMesh.new(); im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, route_mat); var L := 0.0
	for i in pts.size() - 1:
		var a := pts[i]; var d := pts[i + 1] - a; var ln := d.length(); if ln < 0.1: continue
		d /= ln; var r := Vector3(d.x, 0, d.z).normalized().cross(Vector3.UP); var s := fposmod(-L, 4.0)
		while s < ln - (1.4 if ln > 6.0 else 0.0) and L + s < 170.0:
			var p := a + d * s + Vector3.UP * 0.06
			for q in [[p - r * 0.55, p + d * 0.7, p + d * 1.35], [p - r * 0.55, p + d * 1.35, p - r * 0.55 + d * 0.65], [p + r * 0.55, p + d * 1.35, p + d * 0.7], [p + r * 0.55, p + r * 0.55 + d * 0.65, p + d * 1.35]]:
				for v in q: im.surface_add_vertex(v)
			s += 4.0
		L += ln
	im.surface_add_vertex(Vector3.ZERO); im.surface_add_vertex(Vector3.ZERO); im.surface_add_vertex(Vector3.ZERO); im.surface_end(); route_node.mesh = im

## --- qualite graphique ---
## Regle de surete : jamais de MSAA en meme temps qu'un tampon 3D intermediaire (resolution reduite, halo, reglages d'image).
## Sur Android, Godot perd alors de la memoire graphique a chaque image (godotengine/godot, tickets 124258 et 126228).
const QUAL := [
	{name = "منخفضة", scale = 0.60, msaa = 0, sh = 26.0, split = false, atlas = 1024, lod = 4.0, far = 0.60},
	{name = "متوسطة", scale = 0.78, msaa = 0, sh = 42.0, split = false, atlas = 2048, lod = 2.0, far = 0.80},
	{name = "عالية", scale = 1.0, msaa = 1, sh = 70.0, split = true, atlas = 2048, lod = 1.0, far = 1.0},
	{name = "قصوى", scale = 1.0, msaa = 1, sh = 110.0, split = true, atlas = 4096, lod = 0.7, far = 1.45}]
const QUAL_PC := [
	{name = "منخفضة", scale = 0.85, msaa = 1, sh = 90.0, atlas = 2048, lod = 2.0, far = 1.0, gi = false, ssr = false, vol = false, ssil = false, soft = 1},
	{name = "متوسطة", scale = 1.0, msaa = 1, sh = 140.0, atlas = 4096, lod = 1.0, far = 1.3, gi = false, ssr = true, vol = true, ssil = false, soft = 2},
	{name = "عالية", scale = 1.0, msaa = 2, sh = 160.0, atlas = 4096, lod = 1.0, far = 1.7, gi = true, ssr = true, vol = true, ssil = false, soft = 3},
	{name = "قصوى", scale = 1.0, msaa = 2, sh = 230.0, atlas = 8192, lod = 0.5, far = 2.4, gi = true, ssr = true, vol = true, ssil = true, soft = 4}]
var quality := 2; var soft := 0; var show_fps := false; var base_scale := 1.0
var q_t := 0.0; var q_n := 0; var fps_now := 0.0; var fps_low := 0.0; var worst := 0.0
func quality_name() -> String: return QUAL[quality].name
func _quality_pc(buffers: bool) -> void:
	var Q: Dictionary = QUAL_PC[quality]; var S: Dictionary = QUAL_PC[maxi(0, quality - soft)]; var vp := get_viewport()
	if buffers: vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][Q.msaa]; vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA; RenderingServer.directional_shadow_atlas_set_size(Q.atlas, false)
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if S.scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR; vp.scaling_3d_scale = S.scale; vp.use_debanding = true
	env.sdfgi_enabled = S.gi; env.ssr_enabled = S.ssr; env.volumetric_fog_enabled = S.vol; env.ssil_enabled = S.ssil; env.ssao_enabled = true
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][S.soft])
	sun.directional_shadow_max_distance = S.sh; sun.light_angular_distance = 0.5 if S.soft >= 4 else 0.0; vp.mesh_lod_threshold = S.lod; _ranges(S.far)
func _ranges(far: float) -> void:
	for n in city.find_children("*", "GeometryInstance3D", true, false):      # distances d'affichage
		if not n.has_meta("r0"):
			if n.visibility_range_end <= 0.0: continue
			n.set_meta("r0", Vector2(n.visibility_range_begin, n.visibility_range_end))
		var r0: Vector2 = n.get_meta("r0"); n.visibility_range_begin = r0.x * far; n.visibility_range_end = r0.y * far
func apply_quality(buffers: bool) -> void:
	if Gfx.PC: _quality_pc(buffers); return
	var Q: Dictionary = QUAL[quality]; var S: Dictionary = QUAL[maxi(0, quality - soft)]; var vp := get_viewport()
	if buffers:      # change la taille des tampons : seulement au lancement, dans le menu ou en pause
		var w := DisplayServer.window_get_size(); base_scale = clampf(1080.0 / float(maxi(1, mini(w.x, w.y))), 0.5, 1.0) * float(Q.scale)
		if base_scale > 0.97: base_scale = 1.0
		vp.scaling_3d_scale = base_scale; vp.msaa_3d = Viewport.MSAA_2X if Q.msaa > 0 and base_scale == 1.0 else Viewport.MSAA_DISABLED
		RenderingServer.directional_shadow_atlas_set_size(Q.atlas, true)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if S.split else DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = S.sh; vp.mesh_lod_threshold = S.lod
	for n in city.find_children("*", "GeometryInstance3D", true, false):      # distances d'affichage
		if not n.has_meta("r0"):
			if n.visibility_range_end <= 0.0: continue
			n.set_meta("r0", Vector2(n.visibility_range_begin, n.visibility_range_end))
		var r0: Vector2 = n.get_meta("r0"); n.visibility_range_begin = r0.x * S.far; n.visibility_range_end = r0.y * S.far
func _quality(dt: float) -> void:
	q_t += dt; q_n += 1; worst = maxf(worst, dt)
	if q_t < 1.0: return
	fps_now = q_n / q_t; fps_low = 1.0 / maxf(worst, 0.001); q_t = 0.0; q_n = 0; worst = 0.0
	if hud.mode != "play" or t < 8.0 or auto: slow = 0; return
	slow = slow + 1 if fps_now < (44.0 if Gfx.PC else 32.0) else maxi(0, slow - 1)
	if slow >= 5 and soft < quality: slow = 0; soft += 1; apply_quality(false)      # allege sans toucher aux tampons
var slow := 0

var warm := 0
func _show_world(on: bool) -> void:
	for n in [city, life, bike]: if n.visible != on: n.visible = on
	coins_node.visible = on

func _process(dt: float) -> void:
	_quality(dt)
	dt = minf(dt, 0.05)
	if hud.mode == "menu":      # le menu couvre tout l'ecran : la ville est calculee une fois (chargement des shaders) puis masquee
		warm += 1; if warm == 24: _show_world(false)
	elif not city.visible: _show_world(true)
	if hud.mode == "pause": return
	t += dt; city.update_signals(t)
	if hud.mode == "play": _controls()
	else: bike.in_gas = 0.0; bike.in_brake = 0.0; bike.in_steer = 0.0
	if auto: _autopilot(dt)
	var n := ceili(dt / 0.0167)
	for i in n: bike.tick(dt / n)
	if bike.hit_force > 1.5 and bike.fall <= 0.0: shake = maxf(shake, bike.hit_force * 0.05)
	bike.update_tail(night)
	if Gfx.PC and night > 0.05 and Engine.get_process_frames() % 8 == 0: city.tick_lamps(cam.position, -cam.global_transform.basis.z, night)
	if bike.fall > 2.6: _respawn()
	life.view = -cam.global_transform.basis.z if cam.is_inside_tree() else Vector3.ZERO; life.tick(dt, t, bike.position, absf(bike.v))
	if hud.mode == "play": _mission(dt); _coin(dt); _bonus(dt)
	_camera(dt)
	if not headless: _audio(dt)      # sans sortie son, les reglages de volume s'accumulent et bloquent le test

func _respawn() -> void:
	if bike.position.x < Hill.X0:
		var h = city.hillroad; var q = h.proj(Vector2(bike.position.x, bike.position.z), false); var i: int = q[0]; var t3: Vector3 = h.tan[i]
		var dn := t3 if t3.dot(bike.fwd()) >= 0.0 else -t3; var c: Vector3 = h.pts[i].lerp(h.pts[i + 1], q[1])
		bike.reset_to(c + dn.cross(Vector3.UP) * 1.4, atan2(-dn.x, -dn.z)); cam_pos = Vector3.ZERO; cam_yaw = bike.yaw; return
	var A := _near_edges(bike.position); var p: Vector3 = A[0]; var f := bike.fwd(); var along_x: bool = absf(life.npos(A[1]).x - life.npos(A[2]).x) > 1.0
	var d := Vector3(signf(f.x) if absf(f.x) > 0.01 else 1.0, 0, 0) if along_x else Vector3(0, 0, signf(f.z) if absf(f.z) > 0.01 else 1.0)
	var r := d.cross(Vector3.UP); bike.reset_to(p + r * 1.4, atan2(-d.x, -d.z)); cam_pos = Vector3.ZERO; cam_yaw = bike.yaw

## clavier : raccourcis hors conduite
func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo: return
	match (e as InputEventKey).physical_keycode:
		KEY_ESCAPE, KEY_P:
			if hud.mode == "play": hud.mode = "pause"
			elif hud.mode == "pause": hud.mode = "play"
		KEY_C: if hud.mode == "play": _on_button("cam")
		KEY_H: if hud.mode == "play": _on_button("horn")
		KEY_F: _on_button("fps")
		KEY_ENTER, KEY_KP_ENTER:
			if hud.mode == "menu": _on_button("start")
			elif hud.mode == "pause": hud.mode = "play"
		KEY_F11: if not OS.has_feature("web"): DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
func _axis(a: int, dead := 0.18) -> float:
	if headless or Input.get_connected_joypads().is_empty(): return 0.0
	var v := Input.get_joy_axis(Input.get_connected_joypads()[0], a); return 0.0 if absf(v) < dead else (v - signf(v) * dead) / (1.0 - dead)
func _pad(b: int) -> bool: return not headless and not Input.get_connected_joypads().is_empty() and Input.is_joy_button_pressed(Input.get_connected_joypads()[0], b)

func _controls() -> void:
	var k := func(a, b): return Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b)
	bike.in_gas = 1.0 if hud.held("gas") or hud.held("wheelie") or k.call(KEY_UP, KEY_W) else 0.0
	bike.in_brake = 1.0 if hud.held("brake") or k.call(KEY_DOWN, KEY_S) else 0.0
	bike.in_steer = (1.0 if hud.held("right") or k.call(KEY_RIGHT, KEY_D) else 0.0) - (1.0 if hud.held("left") or k.call(KEY_LEFT, KEY_A) else 0.0)
	bike.in_wheelie = hud.held("wheelie") or Input.is_physical_key_pressed(KEY_SPACE) or _pad(JOY_BUTTON_A)
	# manette : gachettes et stick
	bike.in_gas = maxf(bike.in_gas, _axis(JOY_AXIS_TRIGGER_RIGHT, 0.05)); bike.in_brake = maxf(bike.in_brake, _axis(JOY_AXIS_TRIGGER_LEFT, 0.05)); bike.in_steer = clampf(bike.in_steer + _axis(JOY_AXIS_LEFT_X), -1.0, 1.0)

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

var wheelie_m := 0.0
func _bonus(dt: float) -> void:
	# roue arriere tenue et depassements serres
	if bike.fall > 0.0: wheelie_m = 0.0; return
	var sp := absf(bike.v)
	if bike.wheelie > 0.4 and sp > 4.0:
		wheelie_m += sp * dt
		if wheelie_m > 15.0: wheelie_m -= 15.0; money += 10; hud.pop("ويلي  +10")
	else: wheelie_m = 0.0
	var f := bike.fwd()
	for c in life.cars:
		c.nm = maxf(0.0, c.nm - dt)
		var d: Vector3 = c.pos - bike.position
		if absf(d.x) > 6.0 or absf(d.z) > 6.0: c.side = 0.0; continue
		var along := d.dot(f)
		if sp > 11.0 and absf(d.cross(f).y) < 2.5 and c.side > 0.0 and along <= 0.0 and c.nm <= 0.0 and bike.hit_force <= 0.0: c.nm = 4.0; money += 20; hud.pop("مرور قريب  +20"); snd.coin.play()
		c.side = 1.0 if along > 0.0 else -1.0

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
		var dist: float = [lerpf(3.15, 3.9, sp), lerpf(5.4, 6.6, sp)][mini(cam_mode, 1)]; var hh: float = [1.62, 2.5][mini(cam_mode, 1)]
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
	if pos.x < Hill.X0: tv = minf(tv, 9.5)
	for c in life.cars:
		var d: Vector3 = c.pos - pos; var f := d.dot(bike.fwd()); if f > 0 and f < 14 and absf(d.cross(bike.fwd()).y) < 1.7: tv = minf(tv, maxf(0.0, (f - 5.0) * 0.8))
	stuck = stuck + dt if absf(bike.v) < 0.4 else 0.0
	if stuck > 5.0: tv = 5.0; if stuck > 9.0: _respawn(); stuck = 0.0
	bike.in_gas = 1.0 if bike.v < tv - 0.3 else 0.0; bike.in_brake = 1.0 if bike.v > tv + 1.2 else 0.0

func _smoke() -> void:
	await get_tree().process_frame
	var h = city.hillroad
	print("SMOKE scene ok, magasins=", city.shop_spots.size(), " murs=", city.rects.size(), " voitures=", life.cars.size(), " garees=", city.parked.size(), " lieux=", city.places.size(), " route colline=", int(h.total), "m pente=", snappedf(Hill.EH / (h.total - 76.0) * 100.0, 0.1), "%")
	# l'ecran doit suivre le jeu : un appui sur « انطلق » lance la partie et l'affichage se redessine
	for i in 3: await get_tree().process_frame
	var dr0: int = hud.draws; var tp: Vector2 = hud.btn.start[0]
	for dn in [true, false]:
		var te = InputEventScreenTouch.new(); te.index = 0; te.position = tp; te.pressed = dn; get_viewport().push_input(te, true)
		for i in 3: await get_tree().process_frame
	var ecran: bool = hud.mode == "play" and hud.draws >= dr0 + 4
	print("SMOKE ecran=", ecran, " mode=", hud.mode, " dessins=", hud.draws - dr0)
	if not ecran: print("SMOKE ECHEC : ecran fige ou bouton sans effet"); get_tree().quit(1); return
	seed(7); start_game(); auto = true
	var steps := 0; var picks := 0; var ls := 0; var cr := [0]; bike.crashed.connect(func(): cr[0] += 1; print("SMOKE   chute a ", bike.position.snapped(Vector3.ONE), " vitesse=", snappedf(bike.v, 0.1)))
	var moved := 0.0; var lp := bike.position; var dt := 1.0 / 30.0
	set_process(false)
	while steps < 30 * 900 and done < 3:
		_process(dt); steps += 1; moved += bike.position.distance_to(lp); lp = bike.position
		if stage == 1 and ls == 0: picks += 1
		ls = stage
		if is_nan(bike.position.x) or bike.position.x > 17.5 or absf(bike.position.z) > 312.0: print("SMOKE hors carte ", bike.position); get_tree().quit(1); return
	print("SMOKE livraisons=", done, " ramassages=", picks, " temps=", steps / 30, "s distance=", int(moved), "m chutes=", cr[0], " argent=", money)
	# montee au Maqam Echahid puis retour en ville
	var res := []
	bike.reset_to(Vector3(-86.2, 0, 60), 0.0); from_i = -1      # depart en ville : la montee est toujours faite en entier
	for nm in ["مقام الشهيد", "مقهى الميناء"]:
		var k := 0
		for i in city.places.size(): if city.places[i].name == nm: k = i
		stage = 1; from_i = k; set_target(k); time_left = 9999.0; var d0 := done; steps = 0; var top := 0.0; var c0: int = cr[0]
		while steps < 30 * 420 and done == d0:
			_process(dt); steps += 1; top = maxf(top, bike.position.y); time_left = 9999.0
			if is_nan(bike.position.x) or bike.position.y < -1.0: print("SMOKE hors route ", bike.position); get_tree().quit(1); return
		res.append(done > d0); print("SMOKE ", "montee" if res.size() == 1 else "retour", "=", done > d0, " temps=", steps / 30, "s altitude max=", snappedf(top, 0.1), " chutes=", cr[0] - c0)
	# chute volontaire contre un mur
	# le compteur doit suivre le deplacement reel, meme quand la moto est bloquee contre un mur
	auto = false; var bad := 0.0; var wall_v := 0.0
	for tst in 2:
		bike.reset_to(Vector3(2.7, 0, 100) if tst == 0 else Vector3(-26.0, 0, 34.0), 0.0); var acc := 0.0; var real := 0.0; var p2 := bike.position
		for k in 240:
			bike.in_gas = 1.0; bike.in_brake = 0.0; bike.in_steer = 0.0; bike.in_wheelie = false; bike.tick(dt * 0.5)
			if k >= 120: real += bike.position.distance_to(p2); acc += bike.shown * dt * 0.5
			p2 = bike.position
		bad = maxf(bad, absf(acc - real)); if tst == 1: wall_v = bike.shown
	print("SMOKE compteur=", bad < 2.0, " ecart=", snappedf(bad, 0.01), "m sur 2 essais, contre un mur=", snappedf(wall_v * 3.6, 0.1), "km/h")
	if bad >= 2.0: print("SMOKE ECHEC : compteur faux"); get_tree().quit(1); return
	auto = false; bike.reset_to(Vector3(-40, 0, 42), 0.0); bike.v = 25.0; var c1: int = cr[0]
	for i in 200: bike.tick(1.0 / 60.0)
	print("SMOKE chute=", cr[0] > c1)
	for m in 3: time_i = m; rain = m == 1; apply_time(); await get_tree().process_frame
	var ok: bool = done >= 3 and picks >= 3 and cr[0] > c1 and res[0] and res[1]
	print("SMOKE all ok" if ok else "SMOKE ECHEC"); get_tree().quit(0 if ok else 1)

func _shots() -> void:
	show_fps = false; RenderingServer.environment_set_sdfgi_frames_to_converge(RenderingServer.ENV_SDFGI_CONVERGE_IN_5_FRAMES)
	var dir := OS.get_environment("DZ_SHOT"); var only := OS.get_environment("DZ_ONLY"); set_process(false)
	var want := func(k: String) -> bool: return only == "" or only.contains(k)
	var shot := func(n: String):
		_coin(0.0); hud._process(0.0); life._place_parks(cam.position)
		if Gfx.PC: city.tick_lamps(cam.position, -cam.global_transform.basis.z, night)
		for i in (13 if Gfx.PC else 4): await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(dir + "/" + n + ".jpg", 0.9)
		print("SHOT ", n, " appels=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " vram=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576, " textures=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576, " Mo ombres=", get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME), "/", get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME), " vues=", get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME), "/", get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
	var run := func(n: int): for i in n: _process(1.0 / 60.0)
	var ride := func(p: Vector3, yaw: float, sp: float):
		bike.reset_to(p, yaw); cam_yaw = yaw; cam_pos = Vector3.ZERO; bike.v = sp
		for i in 30: bike.in_gas = 1.0; bike.in_steer = 0.0; bike.tick(0.016); bike.update_tail(night); _camera(0.016)
		life.tick(0.0, t, cam.position, 0.0)
	var on_hill := func(fr: float, sp: float):
		var h = city.hillroad; var k := 0
		while h.arc[k] < h.total * fr: k += 1
		var t3: Vector3 = h.tan[k]; ride.call(h.pts[k] + t3.cross(Vector3.UP) * 1.6, atan2(-t3.x, -t3.z), sp)
	start_game(); auto = true; var t0 := Time.get_ticks_usec(); for i in 600: _process(1.0 / 60.0)
	print("SHOT logique par image = %.2f ms" % ((Time.get_ticks_usec() - t0) / 600000.0)); _on_button("menu"); auto = false
	run.call(2); if want.call("menu"): await shot.call("01_menu")
	start_game(); auto = true; time_i = 0; apply_time(); run.call(230); if want.call("day"): await shot.call("02_jour")
	run.call(500); if want.call("day"): await shot.call("03_ville")
	auto = false
	if want.call("cars"):
		ride.call(Vector3(-82.0, 0, 30), 0.0, 6.0); cam.position = bike.position + Vector3(-1.2, 1.25, 4.6); cam.look_at(bike.position + Vector3(2.5, 0.7, -9)); cam.fov = 55; await shot.call("04_voitures")
		var c0 = life.cars[0]; cam.position = Vector3(c0.pos) + Vector3(c0.dir).rotated(Vector3.UP, 0.55) * 6.5 + Vector3.UP * 1.5; cam.look_at(Vector3(c0.pos) + Vector3.UP * 0.7); cam.fov = 42; life._place_all(cam.position); await shot.call("04b_voiture")
	if want.call("sun"): time_i = 1; apply_time(); ride.call(Vector3(3, 0, -60), 0.0, 22.0); await shot.call("05_coucher")
	if want.call("night"): time_i = 2; apply_time(); ride.call(Vector3(-86.2, 0, -30), PI, 15.0); await shot.call("06_nuit")
	if want.call("rain"): time_i = 0; rain = true; apply_time(); ride.call(Vector3(-126, 0, -40), PI / 2, 15.0); await shot.call("07_pluie")
	rain = false; time_i = 0; apply_time()
	if want.call("hill"):
		ride.call(Vector3(-200, 0, 44), PI / 2, 14.0); await shot.call("08_vers_la_colline")
		on_hill.call(0.2, 12.0); await shot.call("09_montee")
		on_hill.call(0.33, 9.0); await shot.call("10_lacet")
		on_hill.call(0.62, 12.0); await shot.call("11_corniche")
		on_hill.call(0.9, 12.0); await shot.call("12_arrivee")
	if want.call("virage"):
		# le virage de la video du 29/12 : descente vers la ville, mur a gauche, moto penchee a droite
		var tms: Array = [1] if OS.get_environment("DZ_ALLT") == "" else [1, 0, 2]
		for tm in tms:
			time_i = tm; apply_time(); var h2 = city.hillroad; var k2 := 0
			while h2.arc[k2] < 78.0: k2 += 1
			var t4: Vector3 = -h2.tan[k2]; var r4 := t4.cross(Vector3.UP); hud.visible = true; stage = 0; money = 1257; bike.box_case.visible = false; hud.msg_t = 0.0
			ride.call(h2.pts[k2] - r4 * (h2.width(k2) - 1.55), atan2(-t4.x, -t4.z) - 0.10, 13.4)
			for i in 26: bike.in_gas = 1.0; bike.in_steer = 0.55; bike.tick(0.016); bike.update_tail(night); _camera(0.016)
			life.tick(0.0, t, cam.position, 0.0); print("SHOT virage pos=", bike.position.snapped(Vector3.ONE * 0.1), " fov=", cam.fov); await shot.call("30_virage_%d" % tm)
	if want.call("moto"):
		time_i = 1; apply_time(); hud.visible = false; stage = 0; ride.call(Vector3(-86.2, 0, 60), 0.0, 12.0); if bike.box_case: bike.box_case.visible = false
		var bp := bike.position; var bi := 0
		for v3 in [Vector3(0.5, 1.15, 2.7), Vector3(-2.3, 0.95, 1.5), Vector3(2.4, 1.0, -0.2), Vector3(-1.7, 1.1, -2.1)]:
			cam.position = bp + v3; cam.look_at(bp + Vector3(0, 0.82, 0)); cam.fov = 46; await shot.call("40_moto_%d" % bi); bi += 1
	if want.call("ciel"):
		time_i = 1; apply_time(); hud.visible = false; ride.call(Vector3(2.7, 0, 150), 0.0, 8.0); var kk := 0
		for yv in [0.0, PI / 2, PI, -PI / 2]: cam.position = Vector3(2.7, 2.0, 150); cam.rotation = Vector3(0.18, yv, 0); cam.fov = 75; await shot.call("50_ciel_%d" % kk); kk += 1
	if want.call("maqam"):
		var c := Vector3(Hill.EC.x, Hill.EH, Hill.EC.y)
		ride.call(c + Vector3(34, 0, 6), PI / 2, 4.0); cam.position = c + Vector3(39, 2.2, 9); cam.look_at(c + Vector3(0, 30, 0)); cam.fov = 78; await shot.call("13_maqam")
		ride.call(c + Vector3(37, 0, -8), -PI / 2, 0.0); hud.visible = false; cam.position = c + Vector3(33, 2.4, -14); cam.look_at(Vector3(-120, 0, 20)); cam.fov = 66; await shot.call("14_vue_baie")
		time_i = 1; apply_time(); cam.position = c + Vector3(55, 30, 70); cam.look_at(c + Vector3(0, 28, 0)); cam.fov = 60; await shot.call("15_maqam_coucher")
		time_i = 2; apply_time(); ride.call(c + Vector3(34, 0, 6), PI / 2, 4.0); hud.visible = true; await shot.call("16_maqam_nuit")
	if want.call("aer"):
		time_i = 0; apply_time(); hud.visible = false; cam.position = Vector3(60, 60, 260); cam.look_at(Vector3(-300, 20, 60)); cam.fov = 60; await shot.call("17_vue")
		cam.position = Vector3(-330, 130, 330); cam.look_at(Vector3(-440, 30, 80)); await shot.call("18_lacets_haut")
	if want.call("station"):
		time_i = 0; apply_time(); hud.visible = false; ride.call(Vector3(-169.6, 0, 100), 0.0, 8.0); cam.position = Vector3(-163, 2.6, 70); cam.look_at(Vector3(-196, 2.6, 88)); cam.fov = 66; life.view = Vector3.ZERO; life.tick(0.0, t, cam.position, 0.0); life._place_parks(cam.position); await shot.call("22_station")
		time_i = 2; apply_time(); await shot.call("23_station_nuit")
	if want.call("shop"):
		time_i = 0; apply_time(); hud.visible = false
		for k in [3, 40]:
			var sp: Array = city.shop_spots[k]; var c: Vector3 = sp[0]; var n: Vector3 = sp[1]; var r := Vector3(n.z, 0, -n.x)
			cam.position = c + n * 7.5 + r * 4.0 + Vector3.UP * 1.7; cam.look_at(c + Vector3.UP * 2.3 - r * 1.0); cam.fov = 62; life.tick(0.0, t, cam.position, 0.0); await shot.call("20_magasins_%d" % k)
		time_i = 2; apply_time(); await shot.call("21_magasins_nuit")
	if want.call("ped"):
		time_i = 0; apply_time(); hud.visible = false
		var b0 := Vector3(-9.6, City.CURB, 60.0); var nk := {}; var kk := 0      # un groupe de passants de types differents, devant les magasins
		for p in life.peds:
			if nk.has(p.k) or kk >= 9: continue
			nk[p.k] = 1; var tp: Vector3 = b0 + Vector3([0.3, -0.9, 0.7, -1.5, 0.0, -0.8, 0.6, -1.4, 0.2][kk], 0, -kk * 1.5); p.b = -9; p.pos = tp; p.yaw = 0.15 * sin(kk * 2.0) + (PI if kk % 3 != 2 else 0.0); p.idle = kk % 4 == 3; kk += 1
		life._pn.clear(); life.view = Vector3.ZERO
		for p in life.peds: if p.b == -9: life._put_ped(p, 0.0, 5.0, b0)
		for k in life.mm_ped: life.mm_ped[k].visible_instance_count = life._pn.get(k, 0)
		cam.position = b0 + Vector3(0.6, 1.5, 4.2); cam.look_at(b0 + Vector3(-0.5, 1.05, -4.0)); cam.fov = 50; await shot.call("19_passants")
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
