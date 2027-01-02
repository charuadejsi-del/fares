class_name Generique
extends CanvasLayer
## PC : film d'entree, joue par le jeu lui-meme (vraie ville, vrais vehicules) avant le garage. 32 secondes ; une touche, un clic ou un bouton de manette suffit pour passer.
## 0,5 la Grande Poste au couchant ; 4,7 la moto sur le front de mer ; 7,6 au ras de la rue ; 10,4 le message ; 18,4 la voiture, de nuit ; 21,2 au volant ; 23,4 elle s'eloigne ; 25,6 DZTICIEN
const LIGNES := ["لعبة مطوّرة بأيادي جزائرية", "كل اللعبة مستوحاة من حياة شاب جزائري", "ولا أنصح بالسرعة في الطرقات"]
const COUPES := [0.5, 4.7, 7.6, 10.4, 18.4, 21.2, 23.4, 25.6]; const FIN := 32.2; const POSTE := Vector3(-2868, 0, -2117)
var g: Node; var t := 0.0; var k := -1; var fini := false; var toile: Control; var titre: TextureRect; var mt: ShaderMaterial; var fa: Font; var fl: Font; var son: AudioStreamPlayer; var garde := {}; var sortie := -1.0
var P := PackedVector3Array(); var s0 := 0.0; var s := 0.0; var V := 0.0; var long := 0.0; var fixe := Vector3.ZERO; var fx := PackedVector3Array(); var flou: CameraAttributesPractical = null; var saut_ok := false
func lance(jeu: Node) -> void:
	g = jeu; layer = 110; var b: Bike = g.bike; garde = {m = b.modele, h = g.temps.h, marche = g.temps.marche, cam = g.cam_mode, hud = g.hud.visible, att = g.cam.attributes}
	g.hangar.quitte(); g._show_world(true); g.hud.visible = false; g.temps.marche = false; g._rest(false); b.rider.visible = true; b.box_case.visible = false; g.meteo.choisit(0, true)
	fa = load("res://assets/ArefRuqaa-Bold.ttf"); fl = load("res://assets/Tajawal-Bold.ttf"); titre = TextureRect.new(); titre.set_anchors_preset(Control.PRESET_FULL_RECT); titre.texture = load("res://assets/titre/p0.jpg"); titre.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; titre.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	mt = ShaderMaterial.new(); mt.shader = load("res://shaders/titre_or.gdshader"); for i in 6: mt.set_shader_parameter("p%d" % i, load("res://assets/titre/p%d.jpg" % i))
	titre.material = mt; titre.visible = false; titre.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(titre); toile = Control.new(); toile.set_anchors_preset(Control.PRESET_FULL_RECT); toile.mouse_filter = Control.MOUSE_FILTER_STOP; add_child(toile); toile.draw.connect(_dessine)
	flou = CameraAttributesPractical.new(); flou.dof_blur_far_enabled = true; flou.dof_blur_far_distance = 16.0; flou.dof_blur_far_transition = 30.0; flou.dof_blur_amount = 0.05
	son = AudioStreamPlayer.new(); son.stream = load("res://assets/film_entree.ogg"); son.volume_db = -5.0; add_child(son)
## passer le film
func _input(e: InputEvent) -> void:
	if fini or g == null: return
	var ap: bool = e is InputEventKey and e.pressed and not e.echo or e is InputEventMouseButton and e.pressed or e is InputEventJoypadButton and e.pressed or e is InputEventScreenTouch and e.pressed
	if ap and e is InputEventKey and (e as InputEventKey).physical_keycode == KEY_F11: return
	if ap and t > 0.8 and sortie < 0.0: sortie = 0.0
	if not e is InputEventMouseMotion: get_viewport().set_input_as_handled()
## ---- trajets ----
func _trajet(a: Vector2, z: Vector2, cote: float) -> void:      # ligne lissee le long des rues, decalee sur la bonne voie
	var R: PackedVector2Array = g.K.route(a, z); var Q := PackedVector2Array(); P = PackedVector3Array()
	for i in R.size():
		if Q.is_empty() or Q[-1].distance_to(R[i]) > 0.5: Q.append(R[i])
	if Q.size() < 2: Q = PackedVector2Array([a, z])
	var F := PackedVector2Array(); var r := 0.0      # un point tous les deux metres
	for i in Q.size() - 1:
		var L := Q[i].distance_to(Q[i + 1])
		while r < L: F.append(Q[i].lerp(Q[i + 1], r / L)); r += 2.0
		r -= L
	for n in 6:
		var G := F.duplicate()
		for i in range(1, F.size() - 1): G[i] = (F[i - 1] + F[i] * 2.0 + F[i + 1]) * 0.25
		F = G
	for i in F.size():
		var d := (F[mini(i + 1, F.size() - 1)] - F[maxi(i - 1, 0)]).normalized(); var q := F[i] + Vector2(-d.y, d.x) * cote; P.append(Vector3(q.x, 0, q.y))
	long = (P.size() - 1) * 2.0
func _pt(x: float) -> Vector3:
	var f := clampf(x / 2.0, 0.0, P.size() - 1.001); var i := int(f); var p := P[i].lerp(P[i + 1], f - i); p.y = g.city.base_y(Vector3(p.x, 200.0, p.z)); return p
func _dir(x: float) -> Vector3: var d := _pt(x + 2.5) - _pt(x - 2.5); d.y = 0.0; return d.normalized()
func _pose(m: String, h: float, v: float, x: float) -> void:
	var b: Bike = g.bike; if b.modele != m: b.build(m); b.rider.visible = true
	b.box_case.visible = false; g.temps.regle(h); g.temps.applique(false); V = v; s = x; var d := _dir(s); g.place_bike(_pt(s), atan2(-d.x, -d.z)); g.garde.visible = true
	for i in range(-4, 24): g.life.clear_near(_pt(s + i * 6.0), 4.6)
	b.v = v
func _prepare(i: int) -> void:
	g.cam_mode = 0; g.cam.attributes = null; g.cam.h_offset = 0.0; g.cam.v_offset = 0.0; if g.bike.auto != null: g.bike.auto.dedans = false
	match i:
		0: _trajet(Vector2(-2800, -2465), Vector2(-2971, -1639), 3.65); _pose("tmax", 18.15, 18.0, 60.0)
		1: _pose("tmax", 18.15, 21.0, 150.0); g.cam.attributes = flou
		2: _pose("tmax", 18.15, 17.0, 300.0); var q := _pt(330.0); var d := _dir(330.0); fixe = q + d.cross(Vector3.UP) * 2.1 + Vector3.UP * 0.32; g.cam.attributes = flou
		3: _pose("tmax", 19.35, 15.0, 90.0)
		4: _pose("golfr", 21.5, 20.0, 110.0); g.cam.attributes = flou
		5: _pose("golfr", 21.5, 19.0, 190.0); g.cam_mode = 1; g.orb = 0.0; g.orp = 0.0; g.zoom = 1.0
		6: _pose("golfr", 21.5, 16.0, 320.0)
		7: titre.visible = true
func _vise(p: Vector3, l: Vector3, f: float) -> void:
	p.y = maxf(p.y, g.city.base_y(p + Vector3.UP * 3.0) + 0.16); var n := Vector3(sin(t * 1.9) + 0.5 * sin(t * 4.3 + 1.0), sin(t * 2.3 + 2.0) + 0.4 * sin(t * 5.1), 0) * 0.006; g.cam.look_at_from_position(p + n, l + n * 2.0, Vector3.UP); g.cam.fov = f
func _filme(u: float) -> void:      # u : secondes depuis le debut du plan
	var b: Bike = g.bike; var p := b.position; var f: Vector3 = b.fwd(); var r := f.cross(Vector3.UP); var y := Vector3.UP
	match k:
		0: var e := smoothstep(0.0, 1.0, u / 4.6); _vise(Vector3(-2672, lerpf(66.0, 30.0, e), -2262).lerp(Vector3(-2742, 24.0, -2196), e), POSTE + y * lerpf(22.0, 15.0, e), lerpf(52.0, 44.0, e))
		1: _vise(p + f * lerpf(5.2, 3.3, u / 2.9) + r * lerpf(1.9, 1.15, u / 2.9) + y * lerpf(0.42, 0.62, u / 2.9), p + y * 0.95 + f * 0.25, 46.0)
		2: _vise(fixe, p + y * 0.78 + f * 0.2, lerpf(38.0, 30.0, clampf(1.0 - absf(u - 1.5) / 1.5, 0.0, 1.0)))
		3: var a := 2.45 + u * 0.060; _vise(POSTE + Vector3(sin(a) * 118.0, 46.0 - u * 1.2, cos(a) * 118.0), POSTE + y * 20.0, 42.0)
		4: _vise(p + f * lerpf(7.6, 4.7, u / 2.8) - r * lerpf(2.6, 1.7, u / 2.8) + y * lerpf(0.34, 0.55, u / 2.8), p + y * 0.62 + f * 0.6, 42.0)
		6: var w := smoothstep(0.0, 1.0, u / 2.2); _vise(p - f * lerpf(4.8, 9.5, w) + r * lerpf(1.6, 0.3, w) + y * lerpf(0.75, 3.1, w), p + y * 0.8 + f * 4.0, lerpf(50.0, 56.0, w))
func tick(dt: float) -> bool:
	if fini: return true
	dt = minf(dt, 0.04); t += dt; if sortie >= 0.0: sortie += dt; son.volume_db = -5.0 - sortie * 60.0
	if t >= 0.05 and not son.playing and t < 1.0: son.play(t)
	if not saut_ok and k >= 0: saut_ok = true
	var n := -1; for i in COUPES.size(): if t >= COUPES[i] - 0.10: n = i
	n = maxi(n, 0); if n != k: k = n; _prepare(k)
	elif son.playing and absf(son.get_playback_position() - t) > 0.12: son.seek(t)      # un chargement a ralenti l'image : le son l'attend
	if k < 7:
		var b: Bike = g.bike; g.t += dt; s += V * dt; var d := _dir(s); var q := _pt(s); var d2 := _dir(s + 6.0); var co := wrapf(atan2(-d2.x, -d2.z) - atan2(-d.x, -d.z), -PI, PI)
		b.retenu = false; b.in_gas = 0.35; b.in_brake = 0.0; b.in_steer = clampf(-co * 1.5, -0.4, 0.4); b.v = V; var m := ceili(dt / 0.0167); for i in m: b.tick(dt / m)
		b.position = Vector3(q.x, b.position.y if absf(b.position.y - q.y) < 0.5 else q.y, q.z); b.yaw = atan2(-d.x, -d.z); b.v = V; b.update_tail(g.night)
		g.city.update_signals(g.t); g.city.stream(b.position); g.city.tick_trees(g.cam.position); g.temps.tick(dt); g.life.pfw = f_(b)
		if k == 5: g.hud.mode = "play"; g.orb_t = 0.0; g._camera(dt); g.hud.mode = "film"
		else: _filme(maxf(0.0, t - COUPES[k]))
		if g.night > 0.05 and Engine.get_process_frames() % 6 == 0: g.city.tick_lamps(g.cam.position, -g.cam.global_transform.basis.z, g.night * g.city.courant)
		g.life.view = -g.cam.global_transform.basis.z; g.life.tick(dt, g.t, g.cam.position if k in [0, 3] else b.position, V); g.meteo.tick(dt)
		if g.reflets != null: g.reflets.mouille = false; g.reflets.tick(b.position, d * V, dt)
		if not g.headless: g.hud.mode = "play" if k in [1, 2, 4, 5, 6] else "film"; g._audio(dt); g.hud.mode = "film"
	else: mt.set_shader_parameter("t", t - COUPES[7])
	toile.queue_redraw()
	if t > FIN or sortie > 0.40: _fin()
	return fini
func f_(b: Bike) -> Vector3: return b.fwd()
func _fin() -> void:
	fini = true; son.stop(); g.cam.attributes = garde.att; g.cam_mode = garde.cam; if g.bike.auto != null: g.bike.auto.dedans = false
	if g.bike.modele != garde.m: g.bike.build(garde.m)
	g.temps.marche = garde.marche; g.temps.regle(garde.h); g.temps.applique(false); g.place_bike(g.dep, g.dep_yaw); g.hud.visible = true; g.hud.mode = "menu"; g.cam_pos = Vector3.ZERO
## ---- image : bandes de cinema, noirs entre les plans, message, invitation a passer ----
func _noir() -> float:
	var a := 1.0 - smoothstep(0.35, 1.5, t); for c in COUPES.slice(1): a = maxf(a, 1.0 - smoothstep(0.0, 0.16 if c != 10.4 and c != 25.6 else 0.5, absf(t - c)) if t >= c else smoothstep(c - 0.16, c - 0.02, t))
	a = maxf(a, smoothstep(FIN - 0.9, FIN - 0.1, t)); return maxf(a, smoothstep(0.0, 0.32, sortie))
func _dessine() -> void:
	var z := toile.size; var u := z.y / 1080.0; var n := _noir(); var bande := maxf(0.0, (z.y - z.x / 2.35) * 0.5) * (1.0 - smoothstep(25.4, 25.7, t)); if titre.visible: titre.modulate.a = 1.0
	if t > 10.3 and t < 18.5: toile.draw_rect(Rect2(Vector2.ZERO, z), Color(0.01, 0.012, 0.016, 0.58 * smoothstep(10.4, 11.0, t)))
	if bande > 0.0: toile.draw_rect(Rect2(0, 0, z.x, bande), Color.BLACK); toile.draw_rect(Rect2(0, z.y - bande, z.x, bande + 1.0), Color.BLACK)
	for i in 3:
		var a := 10.75 + 2.6 * i; var q := t - a; if q < 0.0 or q > 2.55: continue
		var al := smoothstep(0.0, 0.45, q) * (1.0 - smoothstep(2.15, 2.5, q)); var T := int((92.0 + 5.0 * q) * u); var w := fa.get_string_size(LIGNES[i], HORIZONTAL_ALIGNMENT_LEFT, -1, T, TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_RTL).x; var p := Vector2((z.x - w) * 0.5, z.y * 0.5 + T * 0.16)
		if i == 2: _panneau(Vector2(z.x * 0.5, z.y * 0.5 - 150.0 * u), 62.0 * u, al); p.y += 52.0 * u
		for o: Array in [[Vector2(0, 5) * u, Color(0, 0, 0, 0.55 * al)], [Vector2.ZERO, Color(1.0, 0.83, 0.47, al)]]: toile.draw_string(fa, p + o[0], LIGNES[i], HORIZONTAL_ALIGNMENT_LEFT, -1, T, o[1], TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_RTL)
		var l := 330.0 * u * smoothstep(0.1, 1.1, q); var yl := p.y + T * 0.62; var or_ := Color(1.0, 0.80, 0.42, 0.9 * al); var vi := Color(1.0, 0.80, 0.42, 0.0)
		if l > 30.0 * u: for sg: float in [-1.0, 1.0]: toile.draw_polygon(PackedVector2Array([Vector2(z.x * 0.5 + sg * 22.0 * u, yl - 1.4 * u), Vector2(z.x * 0.5 + sg * l, yl), Vector2(z.x * 0.5 + sg * 22.0 * u, yl + 1.4 * u)]), PackedColorArray([or_, vi, or_]))
		var E := PackedVector2Array(); for j in 16: E.append(Vector2(z.x * 0.5, yl) + Vector2.from_angle(j * PI / 8.0) * (9.0 if j % 2 == 0 else 6.9) * u)
		toile.draw_colored_polygon(E, or_)
	if t > 26.2:      # poussiere d'or
		for j in 46:
			var a := fposmod(sin(j * 91.7) * 437.5, 1.0); var c := fposmod(sin(j * 47.3) * 913.1, 1.0); var q := fposmod(t * (0.035 + 0.05 * a) + c, 1.0); toile.draw_circle(Vector2(fposmod(a + 0.03 * sin(t * 0.5 + j), 1.0) * z.x, (1.0 - q) * z.y), (1.0 + 2.0 * c) * u, Color(1.0, 0.82, 0.45, 0.55 * sin(q * PI) * smoothstep(26.2, 27.5, t)))
	if n > 0.0: toile.draw_rect(Rect2(Vector2.ZERO, z), Color(0, 0, 0, n))
	if t > 1.6 and t < 24.0: toile.draw_string(fl, Vector2(46.0 * u, z.y - 34.0 * u), "اضغط أي زر باش تفوّت", HORIZONTAL_ALIGNMENT_LEFT, -1, int(21.0 * u), Color(1, 1, 1, 0.42 * smoothstep(1.6, 2.4, t) * (1.0 - smoothstep(23.0, 24.0, t))))
func _panneau(c: Vector2, r: float, a: float) -> void:      # limitation a 50
	toile.draw_circle(c, r, Color(0.95, 0.95, 0.95, a), true, -1.0, true); toile.draw_arc(c, r * 0.86, 0.0, TAU, 72, Color(0.80, 0.05, 0.05, a), r * 0.24, true); var T := int(r * 0.92); var w := fl.get_string_size("50", HORIZONTAL_ALIGNMENT_LEFT, -1, T).x; toile.draw_string(fl, c + Vector2(-w * 0.5, T * 0.33), "50", HORIZONTAL_ALIGNMENT_LEFT, -1, T, Color(0.05, 0.05, 0.06, a))
