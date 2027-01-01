class_name Renverse
extends RefCounted
## Un passant heurte par la moto : il quitte la foule, devient un corps physique, reste au sol un moment, se releve (capture de mouvement),
## dit ce qu'il pense, regagne le trottoir a pied et reprend son chemin. Meme personne, memes vetements.
## Poussee legere : il titube et se rattrape (Titube). Sert aussi aux habitants des missions (n) : leur propre squelette, puis ils reviennent a leur place.
var g: Node; var p: Dictionary; var a: Agent; var corps: Pantin; var et := "corps"; var te := 0.0; var clip := {}; var yw := 0.0; var pos := Vector3.ZERO; var fini := false; var dur := 1.5; var but := Vector3.ZERO; var bruit := 0.0; var grave := false
var n: Pnj = null; var lie := false; var tit: Titube = null; var doux := false; var n0 := Vector3.ZERO
func _init(jeu: Node, passant: Dictionary, v: Vector3, leger := false, habitant: Pnj = null) -> void:
	g = jeu; p = passant; p.et = 9; grave = v.length() > 9.0; doux = leger; Rider.clips_pilote()
	if habitant != null:
		n = habitant; lie = true; a = n.a; n0 = n.position; n.chute = self; pos = n.position; yw = n.rotation.y
		if n.colis != null: n.colis.visible = false
	else:
		a = Agent.new(); g.life.add_child(a); a.batir(p.k, p.vr); _habille(); pos = p.pos; yw = p.yaw; a.global_transform = _T(); a.ph = p.ph; a.pas_k = 1.0 if p.vit > 0.3 else 0.0; a.anime(0.016, p.vit)
	dur = randf_range(1.0, 1.8) + (1.6 if grave else 0.0)
	if doux: et = "titube"; a.geste = ""; a.regard = Vector3.INF; tit = Titube.new(a, g.city, pos, yw, v, float(p.sc)); return
	_tombe(v, true)
func _tombe(v: Vector3, choc_v: bool) -> void:
	var d := v.normalized(); var L := v.length(); var X := Pantin.points(a); var auto: bool = g.bike.auto != null and choc_v
	if choc_v:      # le vehicule le prend aux jambes : elles partent d'abord, le buste bascule vers lui ; une voiture le charge sur le capot
		corps = Pantin.new(g.city, g.life, X, d * minf(L * (0.46 if auto else 0.58), 9.5) + Vector3.UP * (0.35 + L * 0.045), Vector3.UP.cross(d) * -(0.7 + L * 0.13), minf(g.bike.wet, 1.0))
		for i in [Pantin.GG, Pantin.GD, Pantin.PG, Pantin.PD, Pantin.HG, Pantin.HD_]: corps.p[i] -= d * L * (0.42 if auto else 0.30) * Pantin.PAS
	else: corps = Pantin.new(g.city, g.life, X, v, Vector3.UP.cross(d) * 1.5, minf(g.bike.wet, 1.0))      # il n'a pas pu se rattraper : il bascule dans le sens de la poussee
	_va("corps")
func _T() -> Transform3D: return Transform3D(Basis(Vector3.UP, yw).scaled(Vector3.ONE * float(p.sc)), pos)
func _habille() -> void:
	var mi: MeshInstance3D = a.sk.get_node("Corps")
	for i in mi.mesh.get_surface_count():
		var o: StandardMaterial3D = mi.get_surface_override_material(i); var m := ShaderMaterial.new(); m.shader = load("res://shaders/habit.gdshader"); m.set_shader_parameter("tex", o.albedo_texture); m.set_shader_parameter("bmp", o.normal_texture); m.set_shader_parameter("zone", Vector4(o.uv1_offset.x, o.uv1_offset.y, o.uv1_scale.x, o.uv1_scale.y)); m.set_shader_parameter("vr", p.vr); m.set_shader_parameter("hair", mi.mesh.surface_get_material(i).resource_name.contains("opacity")); mi.set_surface_override_material(i, m)
func _va(e: String) -> void: et = e; te = 0.0
func tick(dt: float) -> void:
	if lie and not is_instance_valid(n): fini = true; return
	te += dt; bruit -= dt
	match et:
		"titube":
			if tit.tick(dt):
				pos = tit.pos; yw = tit.yaw
				if tit.tombe: _tombe(tit.vel, false)
				else: _va("debout"); a.pas_k = 0.0; a.allure = 0.0; a.fige(); a.fondu_k = 0.0; if pos.distance_to(g.bike.position) < 14.0: _dit(["بالعقل خويا!", "شوف قدامك!", "واش بيك؟ راك لاصق!", "يا ستّار! كدت نطيح"])
			else: pos = tit.pos
		"corps":
			var B: Bike = g.bike; var fw := B.fwd()
			if B.auto != null: corps.evite = null; corps.joueur = [B.position, fw, fw.cross(Vector3.UP), B.auto.hl, B.auto.hw, 1.45, B.vel_dir() * B.v * Pantin.PAS, false]
			else: corps.evite = [B.position + Vector3.UP * 0.5, fw, 0.8]
			corps.avance(dt); pos = Vector3(corps.x[0].x, corps.sol[0], corps.x[0].z); a.global_transform = _T(); corps.applique(a)
			if corps.choc > 2.2 and bruit <= 0.0 and not g.headless: bruit = 0.2; g.snd.choc.volume_db = -14.0; g.snd.choc.pitch_scale = randf_range(0.6, 0.75); g.snd.choc.play()
			if corps.fini(): _va("sol")
		"sol": if te > dur: _se_leve()
		"leve":
			a.fondu_k = minf(1.0, a.fondu_k + dt / 0.7); var f := minf(te * 1.15 * float(clip.fps), clip.n - 1.0); a.global_transform = _T(); a.joue(clip, f, Rider.bassin(clip, f))
			if f >= clip.n - 2.0:
				# le bassin du clip a avance : le noeud le rejoint avant la pose debout
				var h := Rider.bassin(clip, f); pos = a.global_transform * Vector3(-h.x, 0, -h.z); pos.y = g.city.ground_y(pos + Vector3.UP * 0.5); _va("debout"); a.pas_k = 0.0; a.allure = 0.0; a.fige(); a.fondu_k = 0.0
				if pos.distance_to(g.bike.position) < 14.0: _dit(["راك مريض؟ شوف قدامك!", "كسّرتلي ظهري يا خو!", "وين راك رايح بهذي السرعة؟"] if lie else ["راك مريض؟ شوف قدامك!", "كسّرتلي ظهري يا خو!", "وين راك رايح بهذي السرعة؟", "عيّطو للشرطة! شفتوه؟"])
		"debout":
			a.regard = g.bike.position + Vector3.UP * 1.4; var d: Vector3 = g.bike.position - pos; if d.length() < 25.0: yw += clampf(wrapf(atan2(-d.x, -d.z) - yw, -PI, PI), -dt * 2.6, dt * 2.6)
			a.geste = "parle" if te > 0.6 and te < 4.2 and d.length() < 18.0 else ""; a.global_transform = _T(); a.anime(dt, 0.0); if a.fondu_k < 1.0: a.fondu_k = minf(1.0, a.fondu_k + dt / 0.4); a._fondre()
			if te > (2.8 if doux else 4.6):
				a.regard = Vector3.INF; a.geste = ""; if lie: _fin(); return
				but = _trottoir(); _va("marche")
		"marche":
			var d := but - pos; d.y = 0.0; var L := d.length(); var v := minf(1.05, 0.2 + L * 1.5); yw += clampf(wrapf(atan2(-d.x, -d.z) - yw, -PI, PI), -dt * 3.0, dt * 3.0) if L > 0.2 else 0.0; pos += d.normalized() * minf(L, v * dt); pos.y = lerpf(pos.y, g.city.ground_y(pos + Vector3.UP * 0.5), 1.0 - exp(-dt * 12.0)); a.global_transform = _T(); a.anime(dt, v)
			if L < 0.25 or te > 14.0: _fin()
	if pos.distance_to(g.bike.position) > 150.0: _fin()
func _dit(L: Array) -> void: g.hud.dit(Pnj.nom(n.qui) if lie else "مواطن" if not str(p.k).begins_with("f") and p.k != "bf1" else "مواطنة", L[randi() % L.size()], 2.8)
func _se_leve() -> void:
	clip = Rider.CLR.ventre if corps.sur_le_ventre() else Rider.CLR.dos; a.fondu_k = 1.0; a.global_transform = Transform3D.IDENTITY; a.joue(clip, 0.0, Rider.bassin(clip, 0.0)); var q := Pantin.points(a); var dl := q[Pantin.CO] - q[Pantin.BA]; var dm := corps.cap_tete(); yw = atan2(-dm.x, -dm.z) - atan2(-dl.x, -dl.z)
	var h := Basis(Vector3.UP, yw) * q[Pantin.BA]; pos = Vector3(corps.x[0].x - h.x, 0, corps.x[0].z - h.z); pos.y = g.city.ground_y(Vector3(pos.x, corps.sol[0] + 0.5, pos.z)); a.global_transform = _T(); corps.applique(a); a.fige(); a.fondu_k = 0.0; _va("leve")
func _trottoir() -> Vector3:      # le point de son parcours le plus proche
	if p.lp.is_empty(): return pos
	var P: PackedVector2Array = p.lp[0]; var z := Vector2(pos.x, pos.z); var bd := 1e9; var b := z
	for i in P.size():
		var c := Geometry2D.get_closest_point_to_segment(z, P[i], P[(i + 1) % P.size()]); var d := c.distance_to(z); if d < bd: bd = d; p.i = i; p.s = p.lp[2][i] + P[i].distance_to(c); b = c
	p.s = fposmod(p.s, p.lp[3]); var q: Vector2 = g.life._sur_loop(p, p.s, p.off); return Vector3(q.x, pos.y, q.y)
func _fin() -> void:
	fini = true
	if lie:      # il retourne a sa place, avec ce qu'il portait
		if is_instance_valid(n) and n.a != null: n.chute = null; n.position = pos; n.rotation.y = yw; n.a.transform = Transform3D.IDENTITY; n.va(n0, 1.2); if n.colis != null: n.colis.visible = true
		return
	if is_instance_valid(a): a.queue_free()
	p.pos = pos; p.yaw = yw; p.esq = Vector2.ZERO; p.ec = 0.0; p.ecb = 0.0; p.vit = 0.0; p.ami = -1; p.x = {}; p.et = 0; p.tp = 30.0
	if p.lp.is_empty() or pos.distance_to(g.bike.position) > 120.0: p.pos = Vector3(0, -500, 0); p.lp = []
