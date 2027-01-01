class_name Pluie
extends Node3D
## La pluie que l'on voit : gouttes qui tombent autour de la camera, impacts sur la chaussee, embruns des roues, gerbes dans les flaques, orage.
## Les quantites (intensite, film d'eau, flaques, abri) viennent de Meteo.
var game: Node; var me: Meteo; var couches: Array = []; var sol_m: ShaderMaterial; var g_sol: MultiMeshInstance3D; var plan := Vector3.ZERO; var cam0 := Vector3.INF; var vc := Vector3.ZERO; var vent := Vector3(1.1, 0, 0.6); var tv := 0.0
var av: GPUParticles3D; var ar: GPUParticles3D; var brume: GPUParticles3D; var autos: Array = []; var eclats: Array = []; var ecl_t := 0.0; var fl0 := 0.0
var eclair_l: DirectionalLight3D; var or_t := 60.0; var ec_t := 9.0; var ton_t := -1.0; var ton_v := 0.0
func setup(m: Meteo) -> void:
	me = m; game = m.game; var n1 := 9500 if Gfx.PC else 2600; var n2 := 9000 if Gfx.PC else 2200
	# de pres : traits fins et nets ; plus loin : traits plus longs qui donnent l'epaisseur de l'averse
	couches = [_mm(n1, "goutte", {boite = Vector3(13, 9, 13), large = 0.0034, expo = 0.022, force = 0.60}), _mm(n2, "goutte", {boite = Vector3(44, 20, 44), large = 0.0058, expo = 0.040, force = 0.40})]
	var s := _mm(3600 if Gfx.PC else 900, "impact", {zone = 22.0}); g_sol = s; sol_m = s.multimesh.mesh.surface_get_material(0)
	for q in couches + [g_sol]: var t: ShaderMaterial = q.multimesh.mesh.surface_get_material(0); me.mats.append(t); t.set_shader_parameter("couv", me.couv); if me.img_c != null: t.set_shader_parameter("couvert", load(Carte.DIR + "couvert.png"))
	ar = _jet(170, 0.050, 0.55, Vector3(0.05, 0.03, 0.08), 15.0, 0.62, true); av = _jet(90, 0.042, 0.42, Vector3(0.05, 0.02, 0.06), 26.0, 0.55, true); brume = _jet(60, 0.42, 0.95, Vector3(0.10, 0.04, 0.10), 16.0, 0.16, false)
	for i in (6 if Gfx.PC else 3): autos.append([_jet(110, 0.075, 0.60, Vector3(0.85, 0.05, 0.12), 20.0, 0.50, true), _jet(46, 0.85, 1.15, Vector3(0.85, 0.08, 0.15), 14.0, 0.17, false)])
	for i in 2: var e := _jet(190, 0.075, 0.75, Vector3(0.10, 0.03, 0.55), 17.0, 0.80, true); e.one_shot = true; e.explosiveness = 0.86; e.emitting = false; var pm: ParticleProcessMaterial = e.process_material; pm.initial_velocity_min = 1.6; pm.initial_velocity_max = 5.4; pm.direction = Vector3(-1.0 if i == 0 else 1.0, 0.95, 0.12); eclats.append(e)
	eclair_l = DirectionalLight3D.new(); eclair_l.light_color = Color(0.78, 0.86, 1.0); eclair_l.rotation = Vector3(-0.9, 1.9, 0); eclair_l.shadow_enabled = false; eclair_l.visible = false; add_child(eclair_l)
func _mm(n: int, sh: String, p: Dictionary) -> MultiMeshInstance3D:
	var q := QuadMesh.new(); q.size = Vector2.ONE; var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % sh); for k in p: m.set_shader_parameter(k, p[k])
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q.get_mesh_arrays()); am.surface_set_material(0, m); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = am; mm.instance_count = n
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.custom_aabb = AABB(Vector3(-9000, -900, -9000), Vector3(18000, 1800, 18000)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; mi.layers = Reflets.COUCHE; mi.visible = false; add_child(mi); return mi
## jet de gouttelettes (traits orientes par leur vitesse) ou nuage de brume
func _jet(n: int, taille: float, vie: float, boite: Vector3, ouv: float, op: float, trait_: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new(); p.amount = n if Gfx.PC else n / 2; p.lifetime = vie; p.local_coords = false; p.emitting = false; p.fixed_fps = 0; p.visibility_aabb = AABB(Vector3(-10, -2, -10), Vector3(20, 7, 20)); p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.layers = Reflets.COUCHE
	if trait_: p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	var m := ParticleProcessMaterial.new(); m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; m.emission_box_extents = boite; m.direction = Vector3(0, 0.75, 1.0); m.spread = ouv; m.gravity = Vector3(0, -9.8 if trait_ else -1.2, 0); m.scale_min = 0.45; m.scale_max = 1.5; m.damping_min = 0.0 if trait_ else 1.5; m.damping_max = 0.6 if trait_ else 3.0
	var cu := CurveTexture.new(); var c := Curve.new(); c.max_value = 2.0; c.add_point(Vector2(0, 0.7 if trait_ else 0.35)); c.add_point(Vector2(1, 1.0 if trait_ else 1.8)); cu.curve = c; m.scale_curve = cu
	var g := GradientTexture1D.new(); var gr := Gradient.new(); gr.set_color(0, Color(1, 1, 1, 0.0 if not trait_ else 1.0)); gr.add_point(0.18, Color(1, 1, 1, 1.0)); gr.set_color(gr.get_point_count() - 1, Color(1, 1, 1, 0.0)); g.gradient = gr; m.color_ramp = g; p.process_material = m
	var q := QuadMesh.new(); q.size = Vector2(taille, taille * (3.4 if trait_ else 1.0)); var s := StandardMaterial3D.new(); s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.albedo_texture = City.tx("embrun" if trait_ else "glow"); s.albedo_color = Color(0.80, 0.85, 0.90, op); s.vertex_color_use_as_albedo = true; s.roughness = 0.35 if trait_ else 1.0; s.metallic_specular = 0.6 if trait_ else 0.0; s.cull_mode = BaseMaterial3D.CULL_DISABLED
	if not trait_: s.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; s.billboard_keep_scale = true; s.proximity_fade_enabled = Gfx.PC; s.proximity_fade_distance = 0.4
	s.backlight_enabled = true; s.backlight = Color(0.5, 0.53, 0.56); q.material = s; p.draw_pass_1 = q; add_child(p); return p
func _regle(g: GPUParticles3D, p: Vector3, f: Vector3, k: float, vmin: float, vmax: float) -> void:
	g.emitting = k > 0.04; if not g.emitting: return
	g.global_transform = Transform3D(Basis.looking_at(f, Vector3.UP), p); g.amount_ratio = clampf(k, 0.05, 1.0); var m: ParticleProcessMaterial = g.process_material; m.initial_velocity_min = vmin; m.initial_velocity_max = vmax
func arrete() -> void:
	for q in couches + [g_sol]: q.visible = false
	for g in [av, ar, brume] + autos.reduce(func(a, b): return a + b, []): g.emitting = false
	eclair_l.visible = false
func tick(dt: float) -> void:
	var cam: Camera3D = game.cam; var o := cam.global_position; if cam0 == Vector3.INF or cam0.distance_to(o) > 12.0: cam0 = o
	if dt > 0.0: vc = vc.lerp((o - cam0) / dt, 1.0 - exp(-dt * 10.0)); cam0 = o
	var I := me.I; var on := I > 0.01; tv += dt; vent = Vector3(1.1 + 0.9 * sin(tv * 0.23), 0, 0.6 + 0.7 * sin(tv * 0.17 + 1.3)) * lerpf(0.5, 1.5, I)
	var nu: float = game.night; var lum := Vector3(0.62, 0.67, 0.74) * lerpf(1.0, 0.10, clampf(nu, 0.0, 1.0)) * (1.0 + 0.5 * ec_f)
	for q in couches:
		q.visible = on; if not on: continue
		var m: ShaderMaterial = q.multimesh.mesh.surface_get_material(0); m.set_shader_parameter("oeil", o); m.set_shader_parameter("vcam", vc.limit_length(40.0)); m.set_shader_parameter("vent", vent); m.set_shader_parameter("lum", lum)
		var hl: SpotLight3D = game.bike.head_light; if hl != null and hl.is_inside_tree(): var d := -hl.global_transform.basis.z; m.set_shader_parameter("phare", Vector4(d.x, d.y, d.z, nu if hl.visible else 0.0)); m.set_shader_parameter("phare_p", hl.global_position)
	g_sol.visible = on
	if on:
		var c: City = game.city; var b0 := Vector3(o.x, game.bike.position.y, o.z); var y := c.ground_y(b0); var e := 4.0; var px := (c.base_y(b0 + Vector3(e, 0, 0)) - c.base_y(b0 - Vector3(e, 0, 0))) / (2.0 * e); var pz := (c.base_y(b0 + Vector3(0, 0, e)) - c.base_y(b0 - Vector3(0, 0, e))) / (2.0 * e); plan = plan.lerp(Vector3(y, px, pz), 0.5) if absf(plan.x - y) < 2.0 else Vector3(y, px, pz)
		sol_m.set_shader_parameter("oeil", o); sol_m.set_shader_parameter("sol", plan); sol_m.set_shader_parameter("lum", lum * 1.05)
	_roues(dt); _orage(dt)
func _roues(dt: float) -> void:
	var b: Bike = game.bike; var f := b.fwd(); var sp := absf(b.v); var w: float = clampf(me.local.x * 1.15, 0.0, 1.0) if b.fall <= 0.0 else 0.0; var fl: float = me.local.y; var k := w * clampf((sp - 2.5) / 15.0, 0.0, 1.0); var sol_ := b.position
	_regle(ar, sol_ + f * -(b.RZ + 0.10) + Vector3(0, 0.09, 0), f, k * (1.0 + 0.6 * fl), 0.8 + sp * 0.12, 1.6 + sp * 0.32); _regle(av, sol_ + f * -(b.FZ + 0.16) + Vector3(0, 0.07, 0), f, k * 0.9, 0.5 + sp * 0.08, 1.0 + sp * 0.20); _regle(brume, sol_ + f * -(b.RZ + 0.25) + Vector3(0, 0.16, 0), f, k * smoothstep(7.0, 20.0, sp), sp * 0.10, 0.5 + sp * 0.22)
	# passage dans une flaque : une gerbe de chaque cote
	ecl_t -= dt
	if fl > 0.40 and fl0 <= 0.40 and sp > 3.5 and ecl_t <= 0.0 and b.fall <= 0.0:
		ecl_t = 0.45; var q := clampf(sp / 18.0, 0.25, 1.0)
		for i in 2: var e: GPUParticles3D = eclats[i]; e.global_transform = Transform3D(Basis.looking_at(f, Vector3.UP), sol_ + f * 0.35 + Vector3(0, 0.05, 0)); e.amount_ratio = q; var m: ParticleProcessMaterial = e.process_material; m.initial_velocity_min = 1.0 + 2.0 * q; m.initial_velocity_max = 2.4 + 4.6 * q; e.restart(); e.emitting = true
		var s: AudioStreamPlayer = game.snd.eclab; s.volume_db = lerpf(-15.0, -4.0, q); s.pitch_scale = randf_range(0.85, 1.2); s.play()
	fl0 = fl
	var L := []
	if me.H > 0.05: for c in game.life.cars: if (c.e >= 0 or c.chase) and c.v > 3.0: var d: float = c.pos.distance_squared_to(game.cam.position); if d < 4200.0: L.append([d, c])
	L.sort_custom(func(a, z): return a[0] < z[0])
	for i in autos.size():
		if i >= L.size(): autos[i][0].emitting = false; autos[i][1].emitting = false; continue
		var c = L[i][1]; var kk: float = clampf(me.H * 1.3 - 0.2, 0.0, 1.0) * me.ciel(c.pos) * clampf((c.v - 3.0) / 12.0, 0.0, 1.0); var p: Vector3 = c.pos - c.dir * (c.za + 0.25) + Vector3(0, 0.14, 0)
		_regle(autos[i][0], p, c.dir, kk, 0.6 + c.v * 0.08, 1.3 + c.v * 0.24); _regle(autos[i][1], p + Vector3(0, 0.15, 0), c.dir, kk * smoothstep(5.0, 14.0, c.v), c.v * 0.10, 0.6 + c.v * 0.20)
## orage : eclairs brefs, puis le tonnerre selon la distance
var ec_f := 0.0
func _orage(dt: float) -> void:
	if me.I > 0.72: or_t -= dt
	if or_t <= 0.0: or_t = randf_range(70.0, 160.0); ec_t = 0.0; ton_v = randf(); ton_t = lerpf(0.5, 3.4, ton_v); eclair_l.rotation = Vector3(-randf_range(0.5, 1.2), randf() * TAU, 0)
	ec_t += dt; ec_f = 0.0
	if ec_t < 0.7: for q in [[0.10, 0.12, 0.6], [0.34, 0.26, 1.0]]: ec_f = maxf(ec_f, q[2] * clampf(1.0 - absf(ec_t - q[0] - q[1] * 0.35) / q[1], 0.0, 1.0))
	ec_f *= lerpf(1.0, 0.45, ton_v); eclair_l.visible = ec_f > 0.01 and Gfx.PC; if not Gfx.PC and ec_f > 0.01: game.hud.flash = maxf(game.hud.flash, ec_f * 0.9)      # telephone : une lumiere de plus ferait recompiler toute la rue
	eclair_l.light_energy = ec_f * lerpf(0.35, 0.22, game.night)
	if ton_t > 0.0: ton_t -= dt; if ton_t <= 0.0: var s: AudioStreamPlayer = game.snd.tonnerre; s.volume_db = lerpf(-2.0, -13.0, ton_v); s.pitch_scale = lerpf(1.05, 0.75, ton_v); s.play()
