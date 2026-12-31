class_name Dev
extends CanvasLayer
## Panneau de mise au point : F3 change de page, F4 et F5 lancent ou rejouent une scene, F6 change la pluie, F7 revient a la partie.
## N'existe que dans les versions « test » (config/version) ou avec l'argument --dev. Pendant une scene, la sauvegarde est suspendue.

const PAGES := ["", "route et trafic", "moto et chocs", "meteo", "police", "performance"]
const SCENES := ["voitures au carrefour", "pont ou rocade", "pluie : sec, mouille, sec", "controle de police", "barrage", "choc contre un mur"]
var game; var page := 0; var lab: RichTextLabel; var fond: ColorRect; var cad := 0.0; var scene := -1; var essai := false; var garde_m := {}

static func permis() -> bool:
	return str(ProjectSettings.get_setting("application/config/version", "")).contains("test") or OS.get_cmdline_user_args().has("--dev") or OS.get_environment("DZ_DEV") == "1"
func init(g) -> void:
	game = g; layer = 60; fond = ColorRect.new(); fond.color = Color(0.02, 0.03, 0.05, 0.78); fond.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(fond)
	lab = RichTextLabel.new(); lab.bbcode_enabled = true; lab.fit_content = true; lab.autowrap_mode = TextServer.AUTOWRAP_OFF; lab.scroll_active = false; lab.mouse_filter = Control.MOUSE_FILTER_IGNORE; lab.position = Vector2(16, 210); add_child(lab)
	var f := SystemFont.new(); f.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "monospace"]); lab.add_theme_font_override("normal_font", f); lab.add_theme_font_size_override("normal_font_size", 14); _voir()
func _voir() -> void: visible = page > 0; RenderingServer.viewport_set_measure_render_time(game.get_viewport().get_viewport_rid(), page == 5)
func touche(k: int) -> bool:
	match k:
		KEY_F3: page = (page + 1) % PAGES.size(); _voir()
		KEY_F4: joue((scene + 1) % SCENES.size())
		KEY_F5: joue(maxi(scene, 0))
		KEY_F6: game.meteo.choisit((game.meteo.niveau + 1) % 4, false); game.apply_time()
		KEY_F7: sort()
		_: return false
	return true

func _process(dt: float) -> void:
	if page == 0: return
	cad -= dt; if cad > 0.0: return
	cad = 0.2; lab.text = "[color=#ffd257]F3 %s[/color]%s\n%s" % [PAGES[page], "   scene : " + SCENES[scene] + " (sauvegarde suspendue, F5 rejouer, F7 sortir)" if essai else "   F4 scene   F6 pluie", texte()]
	fond.position = lab.position - Vector2(10, 8); fond.size = Vector2(lab.get_content_width() + 20, lab.get_content_height() + 16)
func l(n: String, v) -> String: return "%-24s %s\n" % [n, v]
func texte() -> String:
	var b = game.bike; var K = game.K; var li = game.life; var o := ""
	match page:
		1:
			var A: Array = K.nearest(Vector2(b.position.x, b.position.z), [], b.position.y)
			if not A.is_empty():
				var e: int = A[0]; var y: float = K.prof(e, 0.0) if K.ys.is_empty() else b.position.y
				o += l("rue", "%d  type %d  %d voie(s)  largeur %.1f m" % [e, K.etype(e), K.nlanes(e), K.half(e) * 2.0]) + l("noeuds", "%d -> %d" % [K.en[e * 2], K.en[e * 2 + 1]]) + l("altitude moto / route", "%.2f / %.2f m" % [b.position.y, y]) + l("ecart a l'axe", "%.2f m" % A[4])
			var c = _vise()
			if c == null: o += l("vehicule", "aucun devant a moins de 45 m")
			else:
				o += l("vehicule vise", "#%d %s  rue %d%s voie %d" % [c.id, c.kind, c.e, " (sens inverse)" if c.rev else "", c.ln]) + l("vitesse / cible", "%.1f / %.1f km/h" % [c.v * 3.6, c.tv * 3.6]) + l("distance devant", "%.1f m" % c.gap) + l("motif", li.GENRE.get(c.mot, "?")) + l("cede a", "#%d %s" % [c.why.id, c.why.kind] if c.why != null else "-") + l("sans avancer", "%.1f s" % c.arr) + l("suite", "noeud %d, rue %d voie %d" % [c.node, c.ne, c.nl])
			var ar := 0; var n := 0
			for q in li.cars: if q.e >= 0: n += 1; ar += int(q.arr > 25.0)
			o += l("vehicules actifs", n) + l("arretes plus de 25 s", ar)
		2:
			var D = b.deg; o += l("moto", b.modele) + l("vitesse / inclinaison", "%.1f km/h / %.1f deg" % [b.v * 3.6, rad_to_deg(b.lean)]) + l("suspensions av / ar", "%.1f / %.1f cm" % [b.zf * 100.0, b.zr * 100.0]) + l("dernier contact", "normale %.2f %.2f   approche %.1f m/s   choc no %d" % [D.ev.n.x, D.ev.n.y, D.ev.v, D.ev.id])
			o += l("frein / moteur", "%.2f / %.2f%s" % [D.k_frein, D.k_moteur, "   moteur mort" if D.mort else ""]) + l("direction / voile", "%.3f / %.2f %.2f" % [D.tire, D.voile_av, D.voile_ar]) + l("marques", D.etat().m.size())
			for z in D.etat().g: if D.etat().g[z] > 0.01: o += l("  " + z, "%d %%%s" % [roundi(D.etat().g[z] * 100.0), "  (piece absente)" if D.absent(z) else ""])
			for h in D.hist.slice(-5): o += l("choc no %d" % h.id, "%s  %.1f m/s  glisse %.1f" % [h.piece, h.choc, h.glisse])
		3:
			var m = game.meteo; o += l("pluie choisie", ["aucune", "legere", "forte", "changeante"][m.niveau]) + l("intensite / nuages", "%.2f / %.2f" % [m.I, m.C]) + l("humidite / flaques", "%.2f / %.2f" % [m.H, m.F]) + l("sous la moto", "film %.2f   flaque %.2f   ciel %.2f" % [m.local.x, m.local.y, m.local.z]) + l("adherence", "%.2f" % b.adherence()) + l("sources refletees", m.n_src) + l("methode", "sources analytiques" + (" + reflets d'ecran" if game.env.ssr_enabled else ""))
		4:
			var G = game.garde; o += l("arret reconnu", "%s   %.1f s%s" % ["oui" if G.stop_ok else "non", G.stop_t, "   motif : " + G.cause if G.cause != "" else ""]) + l("faute / amendes / fuites", "%d dj / %d / %d" % [G.faute, G.amendes, G.evades])
			for q in G.chase + G.libres.map(func(p): return {p = p, c = p.c}) + G.equipe.map(func(p): return {p = p, c = p.c}):
				var p = q.p; var c = q.c; o += l("voiture #%d %s" % [c.id, c.kind], "a %.0f m   %.0f km/h" % [c.pos.distance_to(b.position), c.v * 3.6])
				if p != null: o += l("  agent %d" % (p.ag.get_instance_id() % 10000), "%s depuis %.1f s   place %s   porte %d deg" % [p.et, p.te, "assis" if p.ag.u == 0.0 else "sort" if p.ag.u > 0.0 else "a pied", roundi(rad_to_deg(p.porte))]) + l("  suite", str(p.suite) + "   " + " > ".join(PackedStringArray(p.journal.slice(-5))))
			for x in G.posts: if x.pos.distance_to(b.position) < 160.0: o += l("barrage %d %s" % [x.id, x.kind], "%s   a %.0f m   geste %s" % ["ARRET" if x.signe == "stop" else "passe", x.pos.distance_to(b.position), x.ag[0].n.geste if x.ag[0].n != null else "-"])
		5:
			var vp := get_viewport().get_viewport_rid(); var RS := RenderingServer; o += l("images par seconde", "%d   (mini %d)" % [roundi(game.fps_now), roundi(game.fps_low)]) + l("calcul du jeu (CPU)", "%.1f ms" % (Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)) + l("rendu CPU / GPU", "%.1f / %.1f ms" % [RS.viewport_get_measured_render_time_cpu(vp) + RS.get_frame_setup_time_cpu(), RS.viewport_get_measured_render_time_gpu(vp)])
			o += l("memoire video", "%d Mo" % (RS.get_rendering_info(RS.RENDERING_INFO_VIDEO_MEM_USED) / 1048576)) + l("memoire du jeu", "%d Mo" % (OS.get_static_memory_usage() / 1048576)) + l("appels / triangles", "%d / %d k" % [RS.get_rendering_info(RS.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RS.get_rendering_info(RS.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000]) + l("noeuds", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))) + l("profil / resolution", "%s / %d %%" % [["Economique", "Equilibre", "Eleve", "Ultra"][game.quality], roundi(game.base_scale * 100)]) + l("carte graphique", RS.get_video_adapter_name())
	return o
func _vise():
	var b = game.bike; var f: Vector3 = b.fwd(); var best = null; var bd := 45.0
	for c in game.life._near(b.position):
		if c.e < 0: continue
		var d: Vector3 = c.pos - b.position; var x := d.dot(f); if x > -4.0 and x < bd and absf(d.cross(f).y) < 9.0: bd = x; best = c
	return best

## scene reproductible : meme graine, meme heure, meme meteo, memes vehicules, memes positions. La partie en cours est mise de cote.
func joue(k: int) -> void:
	if not essai: garde_m = {pos = game.bike.position, yaw = game.bike.yaw, argent = game.money, deg = game.bike.deg.pack(), temps = game.time_i, pluie = game.meteo.niveau, t = game.t}
	if game.hud.mode == "menu": game.start_game()
	essai = true; scene = k; game.hud.mode = "play"; seed(4207); game.t = 100.0; game.garde.vide(); game.life.graine(4207); game.garde.neuf(4207); game.bike.deg.repare_tout(); game.bike.deg.vide(); game.bike.deg.ev = {t = -9.0, n = Vector2.ZERO, v = 0.0, id = 0}; game.life.hor = 0.0; game.time_i = 0; game.meteo.choisit(0, true); game.apply_time()
	var P := Vector3.ZERO; var Y := 0.0; var G = game.garde; var K = game.K
	match k:
		0: var q := _croisement(); P = q[0]; Y = q[1]
		1: var q := _pont(); P = q[0]; Y = q[1]
		2: P = game.dep; Y = game.dep_yaw; game.meteo.choisit(2, false); game.apply_time()
		3, 5:
			var r: Dictionary = G.radars[0]; for q in G.radars: if q.lim <= 60 and G.posts.all(func(b): return b.pos.distance_to(q.pos) > 260.0): r = q; break
			var A: Array = K.nearest(Vector2(r.pos.x, r.pos.z), [], r.pos.y); var rr: Vector3 = r.dir.cross(Vector3.UP); P = Vector3(A[3].x, 0, A[3].y) + rr * maxf(0.8, K.half(A[0]) - 1.6) - r.dir * 60.0; P.y = r.pos.y; Y = atan2(-r.dir.x, -r.dir.z)
		4: var b: Dictionary = G.posts[0]; P = b.pos - b.dir * 90.0; Y = atan2(-b.dir.x, -b.dir.z)
	game.place_bike(P, Y); game.life.populate(game.bike.position); G._limite()
	if k == 3: G.poursuite(1, 400)
	if k == 5: game.bike.deg.choc(Vector2(cos(Y), -sin(Y)), 6.5, Vector2(-sin(Y), -cos(Y)) * 5.0, 0.0, 1.3, 0.016); game.bike.deg.applique()
func sort() -> void:
	if not essai: return
	essai = false; game.garde.vide(); game.bike.deg.unpack(garde_m.deg); game.bike.deg.applique(); game.money = garde_m.argent; game.time_i = garde_m.temps; game.meteo.choisit(garde_m.pluie, true); game.apply_time(); game.t = garde_m.t; game.place_bike(garde_m.pos, garde_m.yaw); game.life.populate(game.bike.position); scene = -1
func _croisement() -> Array:      # carrefour a feux le plus proche du depart
	var K = game.K; var best := []; var bd := 1e9
	for k in game.city.sig_arm:
		var e: int = k / 2; var rv: bool = k % 2 == 0; if not K.feux.has(K.en[k]) or K.elen[e] < 60.0 or not K.permis(e, rv): continue
		var P: PackedVector2Array = K.edge_pts(e, rv); var z: Vector2 = P[-1]; var d := z.distance_to(Vector2(game.dep.x, game.dep.z)); if d >= bd: continue
		bd = d; var u := (P[-1] - P[-2]).normalized(); var p: Vector2 = z - u * 34.0 + Vector2(-u.y, u.x) * K.lane(e, rv, 0); best = [Vector3(p.x, game.dep.y if K.ys.is_empty() else K.prof(e, 30.0 if rv else K.elen[e] - 30.0), p.y), atan2(-u.x, -u.y)]
	return best if not best.is_empty() else [game.dep, game.dep_yaw]
func _pont() -> Array:
	var K = game.K; var best := [game.dep, game.dep_yaw]; var bd := 1e9
	if K.tab.is_empty(): var r: Array = K.rocade(1500.0, 7.7); return [Vector3(r[0].x, 0, r[0].y), atan2(-r[1].x, -r[1].y)]
	for tb in K.tab:
		if tb[4]: continue
		var Q: PackedVector3Array = tb[1]; if Q.size() < 6: continue
		var m := Q[1]; var d := m.distance_to(game.dep); if d < bd: bd = d; var u := (Q[2] - Q[1]).normalized(); best = [m + u.cross(Vector3.UP) * 1.5, atan2(-u.x, -u.z)]
	return best
