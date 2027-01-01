extends CanvasLayer
## Ecran de chargement : visible des la premiere image. Il lit les modeles et les textures sur plusieurs taches, laisse le jeu se construire
## etape par etape, prepare les effets de la carte graphique derriere le voile, puis s'efface quand les images s'enchainent bien.
var k := 0.0; var vu := 0.0; var txt := ""; var tps := 0.0; var fin := -1.0; var image: Texture2D; var toile: Control; var f1: Font; var garde_: Array = []; var jeu: Node; var fige_n := 0; var fige_t := 0.0
const ASTUCES_TEL := ["خفف السرعة قبل الرادار: المسموح به ظاهر بجانب العداد", "الأرض زلقة تحت المطر، ابعد على البرك", "عند الحاجز خفف، وحبس إذا طلب منك الدركي", "لمس الشاشة وحرك صبعك باش تدور الكاميرا", "كي تطيح، السائق ينوض وحدو ويرجع للموتو"]
const ASTUCES := ["R : ترجع الدراجة إلى الطريق إذا علقت", "V : عرض الدراجة من كل الزوايا", "خفف السرعة قبل الرادار، المسموح به ظاهر بجانب العداد", "عند الحاجز: خفف وتوقف إذا طلب منك الدركي", "الفأرة تدير الكاميرا حول الدراجة", "تحت المطر: الأرض زلقة، ابتعد عن البرك"]
func _ready() -> void:
	var libre := DisplayServer.get_name() != "headless"; for v in ["DZ_STAT", "DZ_CAMP", "DZ_SMOKE", "DZ_SHOT", "DZ_AUDIT"]: libre = libre and OS.get_environment(v) == ""
	if not libre: get_tree().change_scene_to_file.call_deferred("res://main.tscn"); return
	layer = 120; image = load("res://assets/cover.jpg"); f1 = load("res://assets/Tajawal-Bold.ttf"); toile = Control.new(); toile.set_anchors_preset(Control.PRESET_FULL_RECT); toile.mouse_filter = Control.MOUSE_FILTER_STOP; add_child(toile); toile.draw.connect(_dessine); toile.visible = not Gfx.WEB      # sur le site, la page dessine la barre : elle bouge meme quand le jeu calcule
	Engine.max_fps = 60; avance(0.02, "تحضير اللعبة"); await _images(3)
	# 1. fichiers : lus en parallele, la barre avance vraiment
	var L: Array = []; var f := FileAccess.open("res://carte/charge.txt", FileAccess.READ)
	if f != null: while not f.eof_reached(): var p := f.get_line().strip_edges(); if p != "" and ResourceLoader.exists(p): L.append(p)
	var i := 0; var att: Array = []; var ok := 0
	if not Gfx.PC: L.clear()      # telephone et site : les modeles se chargent pendant la construction
	while ok < L.size():
		while i < L.size() and att.size() < 12:
			if ResourceLoader.load_threaded_request(L[i], "", true) == OK: att.append(L[i])
			else: ok += 1
			i += 1
		for p in att.duplicate():
			var s := ResourceLoader.load_threaded_get_status(p)
			if s == ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
			att.erase(p); ok += 1; if s == ResourceLoader.THREAD_LOAD_LOADED: garde_.append(ResourceLoader.load_threaded_get(p))
		avance(0.02 + 0.50 * ok / maxf(L.size(), 1.0), "السيارات والدراجات والمباني"); await _images(1)
	# 2. la ville se construit, main.gd rend la main entre les etapes
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate(); m.boot = self; jeu = m; get_tree().root.add_child(m); get_tree().current_scene = m
func avance(q: float, t := "") -> void:
	fige_n = 0; fige_t = 0.0
	k = maxf(k, q); if t != "": txt = t
	if Gfx.WEB: JavaScriptBridge.eval("window.dzProgres && dzProgres(%.3f, '%s')" % [k, txt])
func _images(n: int) -> void: for i in n: await get_tree().process_frame
## tout est pret : le voile s'efface
func termine() -> void:
	k = 1.0; fin = 0.0; garde_.clear(); toile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if Gfx.WEB: JavaScriptBridge.eval("window.dzFini && dzFini()"); queue_free()
func _process(dt: float) -> void:
	if toile == null: return
	if k >= 0.80 and fin < 0.0 and is_instance_valid(jeu):      # securite : une preparation qui n'avance plus ne bloque jamais l'entree du garage
		fige_n += 1; fige_t += minf(dt, 0.5); if fige_n > 300 and fige_t > 15.0: fige_n = -100000; push_warning("preparation interrompue"); jeu.affiche()
	dt = minf(dt, 0.05 if Gfx.PC else 0.16); tps += dt; vu = lerpf(vu, k, 1.0 - exp(-dt * 6.0)); if fin >= 0.0: fin += dt * 1.6
	if fin >= 1.0: queue_free(); return
	toile.modulate.a = 1.0 - smoothstep(0.0, 1.0, maxf(fin, 0.0)); toile.queue_redraw()
func _dessine() -> void:
	var s := toile.size; toile.draw_rect(Rect2(Vector2.ZERO, s), Color(0.03, 0.035, 0.045)); var q := image.get_size(); var z := maxf(s.x / q.x, s.y / q.y) * (1.02 + 0.012 * sin(tps * 0.25)); var r := q * z
	toile.draw_texture_rect(image, Rect2((s - r) * 0.5, r), false, Color(0.62, 0.62, 0.66)); var h := s.y * 0.42
	toile.draw_polygon(PackedVector2Array([Vector2(0, s.y - h), Vector2(s.x, s.y - h), s, Vector2(0, s.y)]), PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.92), Color(0, 0, 0, 0.92)]))
	var u := s.y / 720.0; var g := 1.0 if Gfx.PC else 1.4; var x := 60.0 * u; var y := s.y - 96.0 * u * (1.0 if Gfx.PC else 1.12); var A: Array = ASTUCES if Gfx.PC else ASTUCES_TEL; var w := s.x - 2.0 * x; var li := Color("dcff70")
	toile.draw_string(f1, Vector2(x, y - 44.0 * u), "DZAIR MOTO", HORIZONTAL_ALIGNMENT_LEFT, -1, int(58 * u), Color.WHITE)
	toile.draw_string(f1, Vector2(x, y - 26.0 * u), txt, HORIZONTAL_ALIGNMENT_RIGHT, w, int(20 * g * u), Color(1, 1, 1, 0.92)); toile.draw_string(f1, Vector2(x, y - 52.0 * u * (1.0 if Gfx.PC else 1.28)), "%d%%" % int(vu * 100.0), HORIZONTAL_ALIGNMENT_RIGHT, w, int((26 if Gfx.PC else 50) * u), li)
	toile.draw_rect(Rect2(x, y, w, 7.0 * g * u), Color(1, 1, 1, 0.16)); toile.draw_rect(Rect2(x, y, w * clampf(vu, 0.0, 1.0), 7.0 * g * u), li); var ec := fposmod(tps * 0.6, 1.0); toile.draw_rect(Rect2(x + w * vu * ec, y, minf(40.0 * u, w * vu * (1.0 - ec)), 7.0 * g * u), Color(1, 1, 1, 0.35))
	toile.draw_string(f1, Vector2(x, y + 40.0 * u), A[int(tps / (5.0 if Gfx.PC else 3.0)) % A.size()], HORIZONTAL_ALIGNMENT_RIGHT, w, int(18 * g * u), Color(1, 1, 1, 0.7)); if tps > 25.0 and Gfx.PC: toile.draw_string(f1, Vector2(x, y + 40.0 * u), "أول تشغيل أطول قليلا: البطاقة تحضر الرسوم مرة واحدة", HORIZONTAL_ALIGNMENT_LEFT, w, int(16 * u), Color(1, 1, 1, 0.55))
