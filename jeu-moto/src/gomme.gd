class_name Gomme
extends Node3D
## PC : ce que laissent les pneus. Un freinage appuye ou une glissade marque l'enrobe, fume et crisse, pour la moto comme pour les voitures.
## Rien sous la pluie : l'eau porte le pneu, il ne laisse pas de gomme.
const N := 900; const PAS := 0.34; const DUREE := 75.0
var g: Node; var mm: MultiMesh; var i := 0; var nb := 0; var der := {}; var fu: Array = []; var fi := 0; var cris: Array = []; var t := 0.0; var ng := 0
func setup(jeu: Node) -> void:
	g = jeu; mm = MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; var q := PlaneMesh.new(); q.size = Vector2(1, 1); mm.mesh = q; mm.instance_count = N
	var s := ShaderMaterial.new(); s.shader = load("res://shaders/gomme.gdshader"); q.material = s; for k in N: mm.set_instance_transform(k, Transform3D(Basis.IDENTITY, Vector3(0, -500, 0))); mm.set_instance_custom_data(k, Color(-999, 0, 0, 0))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.custom_aabb = AABB(Vector3(-6000, -300, -4000), Vector3(12500, 700, 8000)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; add_child(mi)
	if g.headless: return
	for k in 7:
		var p := GPUParticles3D.new(); p.amount = 34; p.lifetime = 1.15; p.local_coords = false; p.emitting = false; p.visibility_aabb = AABB(Vector3(-10, -2, -10), Vector3(20, 8, 20)); p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ParticleProcessMaterial.new(); m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; m.emission_sphere_radius = 0.10; m.direction = Vector3(0, 1, 0); m.spread = 55.0; m.initial_velocity_min = 0.25; m.initial_velocity_max = 0.9; m.gravity = Vector3(0, 0.45, 0); m.damping_min = 0.4; m.damping_max = 0.9; m.scale_min = 0.5; m.scale_max = 1.2; m.angle_min = 0.0; m.angle_max = 360.0
		var cu := CurveTexture.new(); var c := Curve.new(); c.add_point(Vector2(0, 0.25)); c.add_point(Vector2(1, 1.0)); cu.curve = c; m.scale_curve = cu; var gt := GradientTexture1D.new(); var gr := Gradient.new(); gr.set_color(0, Color(1, 1, 1, 0.34)); gr.set_color(1, Color(1, 1, 1, 0.0)); gt.gradient = gr; m.color_ramp = gt; p.process_material = m
		var qm := QuadMesh.new(); qm.size = Vector2(1.15, 1.15); var sm := StandardMaterial3D.new(); sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; sm.albedo_texture = City.tx("glow"); sm.albedo_color = Color(0.60, 0.60, 0.61, 0.55); sm.vertex_color_use_as_albedo = true; sm.roughness = 1.0; sm.metallic_specular = 0.0; sm.proximity_fade_enabled = true; sm.proximity_fade_distance = 0.5; qm.material = sm; p.draw_pass_1 = qm; add_child(p); fu.append({p = p, t = 0.0, id = ""})
	for k in 3: var a := AudioStreamPlayer3D.new(); a.stream = g.snd.skid.stream; a.unit_size = 7.0; a.max_distance = 110.0; a.volume_db = -60.0; add_child(a); cris.append({a = a, t = 0.0, id = ""})
## un pneu qui glisse : id unique de la roue, point de contact, largeur, force de 0 a 1
func pneu(id: String, p: Vector3, larg: float, k: float) -> void:
	if k <= 0.04 or g.meteo.H > 0.35: der.erase(id); return
	var d = der.get(id)
	if d == null or t - float(d[1]) > 0.25 or (d[0] as Vector3).distance_to(p) > 3.0: der[id] = [p, t]; return
	d[1] = t; var v: Vector3 = p - d[0]; var L := v.length(); if L < PAS: return
	d[0] = p; var z := v / L; var x := Vector3.UP.cross(z).normalized(); mm.set_instance_transform(i, Transform3D(Basis(x * larg, Vector3.UP, z * (L + 0.05)), p - v * 0.5 + Vector3.UP * 0.018)); mm.set_instance_custom_data(i, Color(g.meteo.hor, clampf(k, 0.0, 1.0), fposmod(i * 0.377, 1.0), 0)); i = (i + 1) % N; nb += 1
func fume(id: String, p: Vector3, k: float) -> void:
	if g.headless or k < 0.25 or g.meteo.H > 0.35: return
	var z = null
	for q in fu: if q.id == id and q.t > 0.0: z = q
	if z == null:
		for q in fu: if q.t <= 0.0: z = q; break
	if z == null: return
	z.id = id; z.t = 0.16; z.p.global_position = p + Vector3.UP * 0.08; z.p.amount_ratio = clampf(k, 0.3, 1.0); z.p.emitting = true
func crisse(id: String, p: Vector3, k: float) -> void:
	if g.headless or k < 0.15: return
	var z = null
	for q in cris: if q.id == id and q.t > 0.0: z = q
	if z == null:
		for q in cris: if q.t <= 0.0: z = q; z.a.pitch_scale = randf_range(0.86, 1.12); z.a.play(randf() * 0.4); break
	if z == null: return
	z.id = id; z.t = 0.14; z.a.global_position = p; z.k = k
func tick(dt: float) -> void:
	t += dt
	for q in fu: q.t -= dt; if q.t <= 0.0 and q.p.emitting: q.p.emitting = false
	for q in cris:
		q.t -= dt; var v: float = -4.0 + linear_to_db(clampf(float(q.get("k", 0.0)), 0.05, 1.0)) if q.t > 0.0 else -60.0; q.a.volume_db = lerpf(q.a.volume_db, v, 1.0 - exp(-dt * (14.0 if q.t > 0.0 else 7.0))); if q.t <= 0.0 and q.a.playing and q.a.volume_db < -50.0: q.a.stop()
	# la moto du joueur
	var b: Bike = g.bike; var sp := absf(b.v)
	if b.fall > 0.0 or sp < 2.0: return
	var f := b.fwd(); var y: float = b.position.y; var kf := b.skid_f * smoothstep(2.0, 6.0, sp); var kr := maxf(b.skid_r, smoothstep(0.10, 0.30, absf(b.slip))) * smoothstep(2.0, 6.0, sp)
	if b.auto != null:      # quatre pneus, chacun sa trace
		var s := Vector3(-f.z, 0, f.x); var kl := smoothstep(0.55, 0.95, absf(b.lat) / maxf(1.0, b.mu_vu * 9.81)) * 0.35
		for x: float in [-1.0, 1.0]: var n := "g" if x < 0.0 else "d"; var c := Vector3(b.position.x, y, b.position.z) + s * b.auto.voie * x; pneu("af" + n, c - f * b.FZ, 0.17, maxf(kf, kl)); pneu("ar" + n, c - f * b.RZ, 0.17, kr); fume("a" + n, c - f * b.RZ, kr)
		return
	if b.wheelie < 0.03: pneu("mf", Vector3(b.position.x, y, b.position.z) + f * 0.70, 0.10, kf)
	pneu("mr", Vector3(b.position.x, y, b.position.z) - f * 0.70, 0.13, kr); fume("m", b.position - f * 0.75, kr)
## les voitures : freinage d'urgence, derive d'une patrouille lancee, choc
func voiture(c: Dictionary, a: float) -> void:
	var v := absf(c.v); if v < 3.0: return
	var k := maxf(smoothstep(-6.0, -9.0, a), smoothstep(0.05, 0.15, absf(c.dr)) * smoothstep(6.0, 13.0, v)); if k < 0.05: return
	var D: float = c.pos.distance_squared_to(g.bike.position); if D > 14400.0: return
	var ang: float = atan2(-c.dir.x, -c.dir.z) + c.dr; var B := Basis(Vector3.UP, ang); if not c.has("gid"): ng += 1; c.gid = "a%d" % ng
	var id: String = c.gid; var y: float = c.pos.y
	for s: float in [-1.0, 1.0]:
		var p: Vector3 = c.pos + B * Vector3((c.hw - 0.16) * s, 0, c.hl * 0.62); p.y = y; pneu(id + ("g" if s < 0.0 else "d"), p, 0.17, k)
		if s > 0.0: fume(id, c.pos + B * Vector3(0, 0, c.hl * 0.7), k)
	crisse(id, c.pos, k)
