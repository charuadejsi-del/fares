class_name EssaiCampagne
extends Node
## DZ_CAMP=1 : premieres missions jouees par le pilote automatique AVEC l'image : cherche les pannes que le mode sans ecran ne voit pas
var g: Node
func _ready() -> void:
	if OS.get_environment("DZ_CAMP") == "2": await _singe(); return
	if OS.get_environment("DZ_CAMP") == "3": await _reessaie(); return
	await get_tree().process_frame; g.set_process(false); var h = g.hawma; var R = h.recit; R.set_process(false); h.tel.set_process(false)
	if g.hangar and g.hangar.visible: g.hangar.quitte()
	g._on_button("neuve"); print("CAMPR depart mode=", g.hud.mode, " headless=", g.headless); g.campagne(true); var n := 0; var t := 0.0; var fini := 0; var pas0 := -9; var D := 1.0 / 30.0; var K := int(OS.get_environment("DZ_K")) if OS.get_environment("DZ_K") != "" else 12
	var but := int(OS.get_environment("DZ_N")) if OS.get_environment("DZ_N") != "" else 1
	while fini < but and t < 1500.0:
		for k in K:
			if R.choix.size() > 0 and R.ch_t > 0.6: R.repond(0)
			if R.parle(): R.t = maxf(R.t, R.dur - 0.8)
			g.auto = g.target != null
			if not g.auto: g.bike.in_gas = 0.0; g.bike.in_steer = 0.0; g.bike.in_brake = 1.0
			if h.M.has("id") and h.S[0] == "defi" and h.st.get("ph", "") == "pret" and h.st.t > 1.0: Defis._resultat(h, h.S[1].seuils[1])
			var av: bool = h.M.has("id"); g._process(D); R._process(D); h.tel._process(D); g.hud._process(D); t += D
			if av and not h.M.has("id"): fini += 1; print("CAMPR mission finie ", int(t))
			if h.i != pas0 and h.M.has("id"): pas0 = h.i; print("CAMPR ", int(t), " s etape ", h.M.id, " ", h.i, " ", h.S[0], " tex=", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576), " Mo video=", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576), " Mo noeuds=", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), " orphelins=", int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)))
		await get_tree().process_frame; n += 1
		if n % 40 == 0: print("CAMPR .. ", int(t), " s v=", int(g.bike.kmh() if g.bike.has_method("kmh") else g.bike.v * 3.6), " image ", n)
	print("CAMPR fin ", int(t)); get_tree().quit(0 if fini >= but else 1)

## DZ_CAMP=2 : joueur imprevisible (touches, souris, telephone, carte, pause, garage, conduite au hasard), avec la graine DZ_SEED pendant DZ_T secondes de jeu
var rng := RandomNumberGenerator.new(); var tenues := {}; var h
const T := [KEY_E, KEY_E, KEY_E, KEY_ENTER, KEY_B, KEY_I, KEY_TAB, KEY_TAB, KEY_M, KEY_R, KEY_C, KEY_V, KEY_G, KEY_T, KEY_L, KEY_H, KEY_F, KEY_P, KEY_ESCAPE, KEY_1, KEY_1, KEY_2, KEY_3, KEY_SPACE, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]
func touche(k: int, on: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = on; Input.parse_input_event(e); Input.flush_buffered_events()
func clic(p: Vector2) -> void:
	var m := InputEventMouseMotion.new(); m.position = p; m.global_position = p; m.relative = Vector2(rng.randf_range(-40, 40), rng.randf_range(-20, 20)); get_viewport().push_input(m, true)
	for on in [true, false]: var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT if rng.randf() < 0.85 else [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT][rng.randi() % 4]; e.position = p; e.global_position = p; e.pressed = on; get_viewport().push_input(e, true)
func _singe() -> void:
	await get_tree().process_frame
	var sd := int(OS.get_environment("DZ_SEED")) if OS.get_environment("DZ_SEED") != "" else 1; rng.seed = sd; seed(sd); g.set_process(false); h = g.hawma; h.recit.set_process(false); h.tel.set_process(false); g.hud.set_process(false)
	g._on_button("neuve"); if not h.actif: g.campagne(true)
	var img: bool = not g.headless; if img: RenderingServer.render_loop_enabled = false
	if g.hangar != null and g.hangar.visible: g.hangar.quitte()
	print("SINGE depart image=", img); var D := 1.0 / 30.0; var t := 0.0; var fin := float(OS.get_environment("DZ_T")) if OS.get_environment("DZ_T") != "" else 600.0; var n := 0; var modes := {}; var conduite := 0.0; var gz := false; var dr := 0; var W := get_viewport().get_visible_rect().size; var act := 0; var act0 := -1; var bav := OS.get_environment("DZ_V") != ""; var der := ""
	while t < fin:
		conduite -= D
		if conduite <= 0.0: conduite = rng.randf_range(0.4, 3.5); g.auto = rng.randf() < 0.55 and g.target != null; gz = rng.randf() < 0.8; dr = rng.randi_range(-1, 1)
		if rng.randf() < D * 1.1: var k: int = T[rng.randi() % T.size()]; der = "touche " + OS.get_keycode_string(k); act += 1; touche(k, true); touche(k, false)
		if rng.randf() < D * (0.35 if g.hud.mode == "play" else 2.5):
			var p := Vector2(rng.randf() * W.x, rng.randf() * W.y); var Z: Array = h.tel.zones if g.hud.mode == "tel" else []; act += 1
			if not Z.is_empty(): der = "tel " + str(Z[rng.randi() % Z.size()][1]); h.tel.fais(der.substr(4))
			elif not g.hud.btn.is_empty() and rng.randf() < 0.7:
				var kk: Array = g.hud.btn.keys(); var b: String = kk[rng.randi() % kk.size()]
				if b in ["quit", "ville", "sortie"]: b = "cam"
				der = "bouton " + b; g._on_button(b)
			else: der = "clic %d %d" % [p.x, p.y]; clic(p)
		if g.hud.mode == "play" and g.garde.chase.is_empty() and rng.randf() < D / 70.0: der = "poursuite"; act += 1; g.garde.motif = "essai"; g.garde.poursuite(1 + rng.randi() % 2, 400)
		if not g.garde.chase.is_empty() and rng.randf() < D / 9.0: g.auto = false; gz = false; dr = 0; conduite = 26.0
		if g.hud.mode != "play" and rng.randf() < D * 0.25:
			if g.hud.mode == "menu": der = "reprise"; g.campagne(rng.randf() < 0.3)
			elif g.hud.mode == "garage": g.atelier.sort()
			elif g.hud.mode == "tel": h.tel.ferme()
			else: g.hud.mode = "play"
		g.bike.in_gas = 1.0 if gz else 0.0; g.bike.in_steer = dr
		if bav and act != act0: act0 = act; print("SINGE . ", snappedf(t, 0.1), " ", der, " mode=", g.hud.mode, " M=", h.M.get("id", "-"), "/", h.i, " chasse=", g.garde.chase.size())
		if h.recit.parle(): h.recit.t += D
		g._process(D); h.recit._process(D); h.tel._process(D); g.hud._process(D); t += D; n += 1; modes[g.hud.mode] = int(modes.get(g.hud.mode, 0)) + 1
		if not g.auto and g.hud.mode == "play":
			for k in [[KEY_UP, gz], [KEY_LEFT, dr < 0], [KEY_RIGHT, dr > 0], [KEY_DOWN, not gz and rng.randf() < 0.3]]:
				if bool(tenues.get(k[0], false)) != k[1]: tenues[k[0]] = k[1]; var e := InputEventKey.new(); e.physical_keycode = k[0]; e.pressed = k[1]; Input.parse_input_event(e)
		if n % 60 == 0:
			g.hud.size = get_viewport().get_visible_rect().size; g.hud.layout(); if img and OS.get_environment("DZ_R") != "0": RenderingServer.render_loop_enabled = n % int(OS.get_environment("DZ_R") if OS.get_environment("DZ_R") != "" else "120") == 0
			await get_tree().process_frame
		if n % 900 == 0: print("MEM ", int(t), " s statique=", int(OS.get_static_memory_usage() / 1048576), " video=", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576), " tex=", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576), " noeuds=", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), " objets=", int(Performance.get_monitor(Performance.OBJECT_COUNT)), " res=", int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)), " orph=", int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)))
		if n % 3000 == 0: print("SINGE ", int(t), " s mission ", h.M.get("id", "-"), " etape ", h.i, " jour ", h.P.d.jour, " dernier : ", der)
	print("SINGE graine ", sd, " fin ", int(t), " s, actions ", act, ", modes ", modes, ", missions faites ", h.P.d.fait.keys()); get_tree().quit()

## DZ_CAMP=3 : a chaque point de reprise de chaque mission, l'etape est ratee puis recommencee (« نعاود من آخر نقطة »)
func _reessaie() -> void:
	await get_tree().process_frame; g.set_process(false); var H = g.hawma; H.recit.set_process(false); g._on_button("neuve"); g.campagne(true); var D := 1.0 / 30.0; H.P.gagne(900000, "essai", "essai"); H.evts.t = 1e9; var passes := 0; var n := 0; var bouge := 0
	for id in Contenu.liste("p") + Contenu.liste("s") + Contenu.liste("r") + Contenu.liste("d"):
		for q in Contenu.mission(id).E.size():
			H._nettoie(); H.M = {}; H.lance(id); if q >= H.M.E.size() or not H.M.E[q][0] in Hawma.REPRISE: continue
			H._pas(q); if H.M.is_empty(): continue
			var o = H.S[1] if H.S.size() > 1 else null; if o is Dictionary and o.has("moto") and Bike.dispo(o.moto): H.monte(o.moto)
			for essai in 3:
				var a = H.st.get("dep", null); if a is Vector2: g.place_bike(Vector3(a.x, g.K.height(a.x, a.y), a.y), 0.0)
				for z in 24: g._process(D); H.recit._process(D)
				if H.st.get("ph", "") == "pret": bouge += 1; g.bike.v = 3.0; for z in 24: g.bike.in_gas = 0.4; g._process(D)
				if H.M.is_empty(): break
				if not H.echec: H.rate("essai", "essai")
				H.recit.ch_t = 1.0; H.recit.repond(0); n += 1
			if H.M.is_empty() or id[0] == "d": continue
			if not H.echec: H.rate("essai", "essai")
			if H.recit.nb != 3: print("REPRISE SANS PASSAGE ", id, " ", q); continue
			var i0: int = H.i; H.recit.ch_t = 1.0; H.recit.repond(1); passes += 1; var tt := 0.0
			while not H.M.is_empty() and H.i == i0 and tt < 40.0:
				tt += D; if H.recit.parle(): H.recit.t += D
				if not H.recit.choix.is_empty(): H.recit.ch_t = 1.0; H.recit.repond(0)
				g._process(D); H.recit._process(D)
			if not H.M.is_empty() and H.i == i0: print("REPRISE BLOQUEE ", id, " ", q, " ", H.S[0], " d=", H.loin(H.game.target.pos) if H.game.target != null else -1.0)
		if n % 50 < 3: await get_tree().process_frame
	print("REPRISE fin : ", n, " reprises, ", bouge, " epreuves roulees, ", passes, " etapes passees"); get_tree().quit()
