class_name Meteo
extends Node3D
## Pluie et chaussee : intensite, humidite accumulee, flaques, sechage, abri, projections, traces et sources des reflets.
## Tout avance par pas fixes de 0,1 s de simulation : le nombre d'images par seconde ne change rien au sechage.
const NIV := [0.0, 0.35, 1.0]; const PAS := 0.1
var game: Node
var niveau := 0                # 0 sec, 1 faible, 2 forte, 3 changeante
var cible := 0.0; var I := 0.0; var H := 0.0; var F := 0.0; var C := 0.0      # intensite, humidite, flaques, nuages
var reste := 0.0; var hor := 0.0; var duree := 60.0; var rng := RandomNumberGenerator.new()
var c_mis := -1.0              # couverture nuageuse deja envoyee au ciel
var img_c: Image; var img_n: Image; var couv := Vector4.ZERO; var mats: Array = []
var sources: Array = []; var n_src := 0; var visiere := 0; var vis_q := 0.0; var vis_t := 0.0
var gerbes: Array = []; var tr_mm: MultiMesh; var tr_i := 0; var tr_p := [Vector3.INF, Vector3.INF]; var porte := [0.0, 0.0]
var voile: ColorRect; var pl: Pluie = null      # pl : la pluie visible, sur ordinateur
var local := Vector3(0, 0, 1)      # sous la moto : film d'eau, flaque, ciel libre

func setup(g: Node) -> void:
	game = g; var im: Image = City.tx("noise").get_image(); img_n = im.duplicate(); if img_n.is_compressed(): img_n.decompress()
	if ResourceLoader.exists(Carte.DIR + "couvert.png"):
		var t: Texture2D = load(Carte.DIR + "couvert.png"); img_c = t.get_image(); if img_c.is_compressed(): img_c.decompress()
		couv = Vector4(Carte.X0, Carte.Z0, Carte.X1 - Carte.X0, Carte.Z1 - Carte.Z0)
	for k in ["sol", "asph", "pave", "pelouse", "trot_d", "trot_b", "marque"]: if g.city.M.has(k): mats.append(g.city.M[k])
	for m in mats + [g.rain_mesh.material_override]:
		m.set_shader_parameter("couv", couv); if img_c != null: m.set_shader_parameter("couvert", load(Carte.DIR + "couvert.png"))
	if g.headless and OS.get_environment("DZ_STAT") != "7": return
	tr_mm = MultiMesh.new(); tr_mm.transform_format = MultiMesh.TRANSFORM_3D; tr_mm.use_custom_data = true; var q := PlaneMesh.new(); q.size = Vector2(1, 1); tr_mm.mesh = q; tr_mm.instance_count = 200; var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/sillage.gdshader"); q.material = sm
	for i in 200: tr_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, -500, 0))); tr_mm.set_instance_custom_data(i, Color(-99, 0, 0, 0))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = tr_mm; mi.custom_aabb = AABB(Vector3(-6000, -300, -4000), Vector3(12500, 700, 8000)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
	if Gfx.HQ and not g.headless: pl = Pluie.new(); add_child(pl); pl.setup(self)
	else: for i in (1 if not Gfx.HQ else 4): gerbes.append(_gerbe(1.0 if i == 0 else 1.7))
	var cl := CanvasLayer.new(); cl.layer = 0; add_child(cl); voile = ColorRect.new(); voile.set_anchors_preset(Control.PRESET_FULL_RECT); voile.mouse_filter = Control.MOUSE_FILTER_IGNORE; var vm := ShaderMaterial.new(); vm.shader = load("res://shaders/visiere.gdshader"); voile.material = vm; voile.visible = false; cl.add_child(voile)
func _gerbe(k: float) -> GPUParticles3D:
	var p := GPUParticles3D.new(); p.amount = 60 if Gfx.PC else 26; p.lifetime = 0.55; p.local_coords = false; p.emitting = false; p.fixed_fps = 0; p.visibility_aabb = AABB(Vector3(-9, -2, -9), Vector3(18, 6, 18)); p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new(); m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; m.emission_box_extents = Vector3(0.05 if k < 1.5 else 0.8, 0.02, 0.12); m.direction = Vector3(0, 0.55, 1.0); m.spread = 14.0 * k; m.initial_velocity_min = 1.0; m.initial_velocity_max = 3.0; m.gravity = Vector3(0, -5.0, 0); m.scale_min = 0.5; m.scale_max = 1.3
	var cu := CurveTexture.new(); var c := Curve.new(); c.add_point(Vector2(0, 0.35)); c.add_point(Vector2(1, 1.0)); cu.curve = c; m.scale_curve = cu; var g := GradientTexture1D.new(); var gr := Gradient.new(); gr.set_color(0, Color(1, 1, 1, 0.55)); gr.set_color(1, Color(1, 1, 1, 0.0)); g.gradient = gr; m.color_ramp = g; p.process_material = m
	var q := QuadMesh.new(); q.size = Vector2(0.24, 0.24) * k; var s := StandardMaterial3D.new(); s.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.albedo_texture = City.tx("glow"); s.albedo_color = Color(0.62, 0.66, 0.70, 0.30); s.vertex_color_use_as_albedo = true; s.roughness = 1.0; s.metallic_specular = 0.0; q.material = s; p.draw_pass_1 = q; add_child(p); return p

## --- simulation ---
func choisit(n: int, tout_de_suite := false) -> void:
	niveau = posmod(n, 4); cible = NIV[niveau] if niveau < 3 else NIV[rng.randi_range(1, 2)]; duree = rng.randf_range(60.0, 130.0); game.rain = cible > 0.0
	if tout_de_suite: I = cible; C = 1.0 if cible > 0.0 else 0.0; H = minf(1.0, smoothstep(0.0, 0.45, cible)); F = 0.85 * smoothstep(0.1, 1.0, cible); reste = 0.0
	_envoie()
func nom() -> String: return ["لا", "خفيف", "قوي", "متقلب"][niveau]
func avance(dt: float) -> void:
	hor += dt; reste += dt
	while reste >= PAS - 0.00001: reste -= PAS; _pas(PAS)
## PC : le temps qu'il fait change tout seul. Les nuages montent en une minute, l'averse forcit, faiblit et s'arrete ; la chaussee seche ensuite.
var auto := false; var front := 330.0; var onde := 1.0; var onde_b := 1.0; var onde_t := 0.0; var voile_b := 0.0; var voile_t := 0.0
func _front(d: float) -> void:
	if not (game.hawma != null and game.hawma.actif):      # campagne : les previsions du telephone decident (vie.gd) ; mode libre : au hasard
		front -= d
		if front <= 0.0: var n := (2 if rng.randf() < 0.42 else 1) if niveau == 0 else (0 if rng.randf() < 0.78 else 3 - niveau); choisit(clampi(n, 0, 2)); front = rng.randf_range(420.0, 900.0) if niveau == 0 else rng.randf_range(170.0, 380.0)
	onde_t -= d; if onde_t <= 0.0: onde_t = rng.randf_range(30.0, 85.0); onde_b = rng.randf_range(0.5, 1.0) if rng.randf() > 0.20 else 0.14
	voile_t -= d; if voile_t <= 0.0: voile_t = rng.randf_range(60.0, 160.0); voile_b = rng.randf_range(0.0, 0.30) if rng.randf() > 0.35 else 0.0      # quelques nuages par beau temps
	onde = move_toward(onde, onde_b, d * 0.022); cible = NIV[mini(niveau, 2)] * onde
func _pas(d: float) -> void:
	if auto: _front(d)
	elif niveau == 3: duree -= d; if duree <= 0.0: duree = rng.randf_range(60.0, 150.0); cible = NIV[(NIV.find(cible) + rng.randi_range(1, 2)) % 3]; game.rain = cible > 0.0
	var vn := 1.0 if not auto else 0.30 if not (game.hawma != null and game.hawma.actif and not game.hawma.M.is_empty()) else 0.7; C = move_toward(C, 1.0 if cible > 0.0 else voile_b if auto else 0.0, d * 0.055 * vn); I = move_toward(I, cible if C > 0.45 else 0.0, d * 0.07 * vn)      # les nuages d'abord, la pluie ensuite
	var hm := smoothstep(0.0, 0.45, I); var sec := (0.0085 if game.time_i < 2 else 0.0055) * (1.0 - 0.6 * C)
	if hm > H: H = minf(hm, H + d * (0.012 + 0.075 * I))
	else: H = maxf(hm, H - d * sec * (0.35 if F > 0.25 else 1.0))      # tant qu'il reste des flaques, la chaussee seche lentement
	var fm := smoothstep(0.12, 1.0, I)
	if fm > F and H > 0.7: F = minf(fm, F + d * 0.024 * I)
	else: F = maxf(fm if H > 0.7 else 0.0, F - d * (0.0065 if I < 0.05 else 0.003))
func _envoie() -> void:
	RenderingServer.global_shader_parameter_set("wet", H); RenderingServer.global_shader_parameter_set("pluie", I); RenderingServer.global_shader_parameter_set("flaque", F); RenderingServer.global_shader_parameter_set("horloge", fmod(hor, 3600.0))

## --- etat local, meme calcul que le materiau ---
func _couvre(ix: int, iz: int, y: float) -> float:
	var h := roundf(img_c.get_pixel(clampi(ix, 0, img_c.get_width() - 1), clampi(iz, 0, img_c.get_height() - 1)).r * 255.0); return 1.0 if h > 0.5 and y + 1.8 < (h - 1.0) * 1.35 else 0.0
func ciel(p: Vector3, pas := 1) -> float:      # 1 : ciel libre, 0 : abri
	if img_c == null: return 1.0
	var u := Vector2((p.x - couv.x) / couv.z * img_c.get_width(), (p.z - couv.y) / couv.w * img_c.get_height()) / pas - Vector2(0.5, 0.5); var i := Vector2i(floori(u.x), floori(u.y)); var f := u - Vector2(i); i = i * pas + Vector2i(pas / 2, pas / 2)
	return 1.0 - lerpf(lerpf(_couvre(i.x, i.y, p.y), _couvre(i.x + pas, i.y, p.y), f.x), lerpf(_couvre(i.x, i.y + pas, p.y), _couvre(i.x + pas, i.y + pas, p.y), f.x), f.y)
func _bruit(u: Vector2) -> float:
	var w := img_n.get_width(); var h := img_n.get_height(); var q := Vector2(fposmod(u.x, 1.0) * w, fposmod(u.y, 1.0) * h) - Vector2(0.5, 0.5); var i := Vector2i(floori(q.x), floori(q.y)); var f := q - Vector2(i)
	var a := func(x: int, y: int) -> float: return img_n.get_pixel(posmod(x, w), posmod(y, h)).r
	return lerpf(lerpf(a.call(i.x, i.y), a.call(i.x + 1, i.y), f.x), lerpf(a.call(i.x, i.y + 1), a.call(i.x + 1, i.y + 1), f.x), f.y)
## film d'eau, flaque, ciel libre a cet endroit
func eau(p: Vector3, pente := 0.0) -> Vector3:
	if H + F < 0.004: return Vector3(0, 0, 1)
	var n := _bruit(Vector2(p.x, p.z) * 0.021); var n2 := _bruit(Vector2(p.z, p.x) * 0.11 + Vector2(0.3, 0.3)); var c := ciel(p); var l := lerpf(ciel(p, 3), c, 0.35)
	var w := smoothstep(0.0, 1.0, H * 1.55 - 0.30 * (1.0 - n2) - 0.25 * (1.0 - n)) * l; var s := lerpf(0.86, 0.455, F); var pl := smoothstep(0.975, 0.997, 1.0 / sqrt(1.0 + pente * pente))
	var q := smoothstep(s, s + lerpf(0.05, 0.14, F), n * 0.75 + n2 * 0.25) * pl * smoothstep(0.25, 0.8, l) if F > 0.02 else 0.0
	return Vector3(maxf(w, q), q, c)

## --- chaque image ---
func tick(dt: float) -> void:
	avance(dt); _envoie(); var b: Bike = game.bike; local = eau(b.position, b.slope); b.wet = minf(1.25, local.x * 0.85 + local.y * 0.40); game.life.humide = H; game.life.pluie = I * ciel(b.position)
	game.rain_mesh.visible = I > 0.01
	if absf(C - c_mis) > 0.08 or (C != c_mis and (C == 0.0 or C == 1.0)): c_mis = C; game.ciel_maj()
	if game.headless: return
	_visiere(dt); _reflets(); if pl != null: pl.tick(dt)
	_projections(dt)
func _visiere(dt: float) -> void:
	var dehors_: bool = game.cam_mode != 2; var on: bool = (not dehors_ or Gfx.HQ) and game.hud.mode == "play" and visiere < 2 and (dehors_ or game.bike.auto == null);      # au volant, la pluie est sur le pare-brise, pas sur une visiere
	var ex := ciel(game.cam.position) * I; vis_q = move_toward(vis_q, ex if ex > 0.02 else 0.0, dt * (0.12 if ex > vis_q else 0.05 + 0.012 * absf(game.bike.v))); vis_t += dt * (0.05 + absf(game.bike.v) * 0.05)
	voile.visible = on and vis_q > 0.02; if dehors_: vis_q = minf(vis_q, 0.42 * I + 0.02)      # quelques gouttes sur l'objectif en vue exterieure
	if voile.visible: var m: ShaderMaterial = voile.material; m.set_shader_parameter("q", vis_q); m.set_shader_parameter("t", vis_t); m.set_shader_parameter("forte", [1.0, 0.45, 0.0][visiere] * (0.55 if dehors_ else 1.0)); m.set_shader_parameter("asp", voile.size.aspect())

## sources lumineuses qui se refletent : meme horloge et memes conditions que les feux eux-memes
func _reflets() -> void:
	var N: int = [6, 10, 14, 16][game.quality] if Gfx.PC else [0, 4, 6, 8][game.quality] if Gfx.HQ else [0, 0, 3, 4][game.quality]; var on := H > 0.03 and N > 0
	for l in game.life.omni: l.light_specular = 0.0 if on else 0.5      # pas de double image avec la lampe reelle
	if not on:
		if n_src > 0: n_src = 0; for m in mats: m.set_shader_parameter("src_n", 0)
		return
	var cam: Vector3 = game.cam.position; var c0: Vector3 = cam - game.cam.global_transform.basis.z * 11.0; var S := []; var nu: float = game.night
	var add := func(p: Vector3, f: float, c: Color, r: float): if f > 0.02: var d2 := p.distance_squared_to(c0); if d2 < 8000.0: S.append([f / (d2 + 60.0), p, f, c, r])
	for c in game.life.cars:
		if c.e == -1 or c.pos.distance_squared_to(cam) > 7500.0: continue
		var B: Basis = c.tilt; var L: float = c.hl; var w: float = c.hw - 0.22; var dv: Vector3 = cam - c.pos; var ar := smoothstep(-0.35, 0.35, -dv.normalized().dot(c.dir)); var yt := 0.95 if c.big else 0.85
		if (c.sir or c.fix) and Veh.BEACON.has(c.kind):
			var Q: Vector3 = Veh.BEACON[c.kind]
			for sd in 2: if Life.flash(game.life.hor, c.fr, sd): add.call(c.pos + B * Vector3(Q.x * (1.0 if sd else -1.0), Q.y, Q.z), 30.0, Color(0.05, 0.22, 1.0) if c.kind != "ambu" or sd else Color(1.0, 0.06, 0.03), 0.12)
		var fr: float = 7.0 if c.fre > 0.0 else 1.5 * nu
		if fr * ar > 0.05: for s in [-1.0, 1.0]: if (c.dg >> (4 if s < 0.0 else 6)) & 3 < 2: add.call(c.pos + B * Vector3(w * s, yt, L), fr * ar, Color(1.0, 0.035, 0.02), 0.10)
		if nu > 0.1 and ar < 0.98: for s in [-1.0, 1.0]: if (c.dg >> (0 if s < 0.0 else 2)) & 3 < 2: add.call(c.pos + B * Vector3(w * s, 0.68, -L), 13.0 * nu * (1.0 - ar), Color(1.0, 0.92, 0.78), 0.10)
		if c.cl > 0 and fposmod(game.life.hor * 1.45 + c.fr, 1.0) < 0.55: for s in [-1.0, 1.0]: if c.cl & (1 if s < 0.0 else 2): add.call(c.pos + B * Vector3((c.hw - 0.1) * s, 0.75, L if ar > 0.5 else -L), 3.0, Color(1.0, 0.36, 0.03), 0.08)
	var b: Bike = game.bike; add.call(b.position + b.fwd() * -1.1 + Vector3(0, 0.85, 0), (4.5 if b.in_brake > 0.0 else 1.2 * nu) * (1.0 - 0.8 * b.deg.g("feu")), Color(1.0, 0.03, 0.02), 0.08)
	if nu > 0.1:
		for q in game.city.lampes: add.call(q, 40.0 * nu, Color(1.0, 0.66, 0.34), 0.20)
	for i in game.city.sig.size():      # feux tricolores allumes
		var s: Array = game.city.sig[i]; if s.size() < 4 or game.city._sigp.get(i, -1) != s[2]: continue
		if s[3].distance_squared_to(c0) < 3600.0: add.call(s[3] + Vector3.UP * (3.05 + 0.3 * s[2]), 7.0, [Color(0.05, 1.0, 0.30), Color(1.0, 0.55, 0.03), Color(1.0, 0.05, 0.03)][s[2]], 0.12)
	S.sort_custom(func(a, z): return a[0] > z[0]); var cut: float = S[N][0] if S.size() > N else 0.0; n_src = mini(N, S.size()); var P := PackedVector4Array(); var K := PackedVector4Array(); P.resize(16); K.resize(16); sources = S.slice(0, n_src)
	for i in n_src: var s: Array = S[i]; var k := clampf((s[0] - cut) / (cut * 0.6 + 0.000001), 0.0, 1.0) if cut > 0.0 else 1.0; P[i] = Vector4(s[1].x, s[1].y, s[1].z, s[2] * k); K[i] = Vector4(s[3].r, s[3].g, s[3].b, s[4])      # une source qui sort de la liste s'eteint en douceur
	for m in mats: m.set_shader_parameter("src_n", n_src); m.set_shader_parameter("src_p", P); m.set_shader_parameter("src_c", K)

## projections des roues et traces mouillees sur le sec
func _projections(dt: float) -> void:
	var b: Bike = game.bike; var f := b.fwd(); var sp := absf(b.v)
	if not gerbes.is_empty(): _pose_gerbe(gerbes[0], b.position - f * (-b.RZ) * -1.0 + Vector3(0, 0.10, 0), f, sp, local.x if b.fall <= 0.0 else 0.0)
	if gerbes.size() > 1:
		var L := []
		if H > 0.05: for c in game.life.cars: if c.e >= 0 and c.v > 3.0: var d: float = c.pos.distance_squared_to(game.cam.position); if d < 3600.0: L.append([d, c])
		L.sort_custom(func(a, z): return a[0] < z[0])
		for i in range(1, gerbes.size()):
			if i > L.size(): gerbes[i].emitting = false; continue
			var c = L[i - 1][1]; _pose_gerbe(gerbes[i], c.pos - c.dir * c.za + Vector3(0, 0.12, 0), c.dir, c.v, clampf(H * 1.3 - 0.2, 0.0, 1.0) * ciel(c.pos))
	for k in 2:
		var p := b.position + f * (-b.FZ if k == 0 else -b.RZ); var w := local.x; porte[k] = maxf(porte[k], smoothstep(0.35, 0.8, w)); if tr_p[k] == Vector3.INF or tr_p[k].distance_to(p) > 4.0: tr_p[k] = p; continue
		var d: float = tr_p[k].distance_to(p); if d < 0.5: continue
		if w < 0.35 and porte[k] > 0.05 and b.fall <= 0.0 and b.wheelie < 0.1:
			var m: Vector3 = (p + tr_p[k]) * 0.5 + Vector3(0, 0.012, 0); var z: Vector3 = (p - tr_p[k]).normalized(); var x := Vector3.UP.cross(z).normalized(); tr_mm.set_instance_transform(tr_i, Transform3D(Basis(x * 0.13, Vector3.UP, z * d * 1.04), m)); tr_mm.set_instance_custom_data(tr_i, Color(fmod(hor, 3600.0), porte[k], 0, 0)); tr_i = (tr_i + 1) % 200
			porte[k] *= exp(-d / 8.0)
		tr_p[k] = p
func _pose_gerbe(g: GPUParticles3D, p: Vector3, f: Vector3, v: float, w: float) -> void:
	var a := clampf(w * (v - 3.0) / 16.0, 0.0, 1.0); g.emitting = a > 0.03 and visible; if not g.emitting: return
	g.global_transform = Transform3D(Basis.looking_at(f, Vector3.UP), p); g.amount_ratio = a; var m: ParticleProcessMaterial = g.process_material; m.initial_velocity_min = 0.6 + v * 0.10; m.initial_velocity_max = 1.4 + v * 0.26
