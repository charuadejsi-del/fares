class_name Hud
extends Control
## Affichage et commandes tactiles (dessines en vectoriel, nets sur tous les ecrans).
signal pressed(id: String)
var font: Font = load("res://assets/Tajawal-Bold.ttf")
var cover: Texture2D = load("res://assets/cover.jpg")
var plan: Texture2D = load(Carte.DIR + "plan.png")
var game: Node
var mode := "menu"
var touches := {}            # index -> id
var keys := {}
var msg := ""; var msg_t := 0.0; var msg_c := Color.WHITE
var pops: Array = []        # [texte, age]
var draws := 0              # nombre de dessins, verifie par le test automatique
var btn := {}
## ordinateur (programme Windows ou navigateur de bureau) : pas de boutons tactiles a l'ecran
var desk: bool = Gfx.PC or OS.has_feature("windows") or (OS.has_feature("web") and str(JavaScriptBridge.eval("window.dzDoigt || matchMedia('(pointer: coarse)').matches ? 'doigt' : 'souris'")) != "doigt")
var hint := 14.0
const KEYS := "الأسهم: القيادة    الفأرة: الكاميرا    العجلة: تقريب    V: عرض الدراجة    R: إعادة للطريق    T: القاطرة    C: زاوية    مسافة: ويلي    M: الخريطة    H: المنبه    Esc: استراحة"
const KEYS_H := "الأسهم: القيادة    J: خدمة توصيل    N: مهمة    E: اهدر    B: خدمة    I: إشارة    Tab: التيليفون    M: الخريطة    R: للطريق    T: القاطرة    C: الكاميرا    مسافة: ويلي    Esc: استراحة"
var fond: Texture2D = null      # image figee derriere la pause
const CREDITS := ["المصادر", "TMAX وBMW والسيارات الجديدة والأحذية: ملفات قدمها صاحب اللعبة", "Golf IV: Fratzica (CC BY 4.0)   —   حافلة تويوتا: Belmihoub (Sketchfab)", "BRI وسيارات الشرطة والدرك: ملفات قدمها صاحب اللعبة، المؤلف للتأكيد", "208, Clio, R15: Nieve5677 — Superb, 800: BHP3D — G, Coaster: Belmihoub — R3: e-restrepo1114 (CC BY)", "Fabia, Clio RS: Ddiaz Design (CC BY-NC-SA) — Scania: geyges — حركة السقوط: mocap.cs.cmu.edu", "الشخصيات: Microsoft Rocketbox (MIT)   —   الأشجار: ez-tree, Daniel Greenheck (MIT)", "الخريطة: © المساهمون في OpenStreetMap (ODbL)   —   خريطة Alger Libre   —   Real-ESRGAN", "المحرك: Godot Engine (MIT)   —   القائمة الكاملة في ملف CREDITS.txt"]
var cred := false; var sur_t := 0.0
var flash := 0.0            # eclair du radar
const GOLD := Color(1.0, 0.74, 0.26)
const INK := Color(0.035, 0.045, 0.07)

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE

func layout() -> void:
	var s := size; btn = {}
	ech = clampf(minf(s.x / 950.0, s.y / 530.0), 0.8, 1.34) if mode == "menu" and not desk and game != null and game.hangar != null else 1.0; B0 = Transform2D(0.0, Vector2.ONE * ech, 0.0, Vector2.ZERO)      # garage au doigt : boutons et textes plus grands
	if mode == "menu" and game != null and game.hangar != null: _hg_layout()
	elif mode == "menu":
		var y := s.y * 0.525
		btn.start = [Vector2(s.x - 250, y), Vector2(360, 82)]
		btn.moto = [Vector2(s.x - 312, y + 94), Vector2(236, 62)]; btn.shoe = [Vector2(s.x - 126, y + 94), Vector2(112, 62)]
		btn.time = [Vector2(s.x - 345, y + 168), Vector2(170, 62)]
		btn.rain = [Vector2(s.x - 155, y + 168), Vector2(170, 62)]
		btn.qual = [Vector2(s.x - 345, y + 242), Vector2(170, 62)]; btn.cap = [Vector2(s.x - 190, y + 242), Vector2(124, 62)]; btn.fps = [Vector2(s.x - 97, y + 242), Vector2(50, 62)]; btn.cred = [Vector2(92, s.y - 94), Vector2(132, 48)]
	elif mode == "garage":
		var w := 470.0; var x := s.x - 24 - w / 2; var y := 118.0; var D: Degats = game.bike.deg; var L := D.liste()
		for i in mini(7, L.size() - game.atelier.page * 7): btn["rep_%d" % i] = [Vector2(x, y + 22 + i * 50), Vector2(w - 28, 44)]
		if L.size() > 7: btn.suite = [Vector2(x, y + 370), Vector2(w - 28, 34)]
		y = maxf(s.y - 172, y + 400); btn.tout = [Vector2(x, y), Vector2(w - 28, 54)]; btn.peindre = [Vector2(x - 150, y + 58), Vector2(142, 46)]; btn.polir = [Vector2(x, y + 58), Vector2(142, 46)]; btn.secours = [Vector2(x + 150, y + 58), Vector2(142, 46)]; btn.sortir = [Vector2(x, y + 112), Vector2(w - 28, 46)]
	elif mode == "tel": return
	elif mode == "pause":
		btn.resume = [s / 2 + Vector2(0, -70), Vector2(340, 78)]; btn.time = [s / 2 + Vector2(-88, 22), Vector2(164, 66)]; btn.rain = [s / 2 + Vector2(88, 22), Vector2(164, 66)]; btn.qual = [s / 2 + Vector2(-88, 98), Vector2(164, 66)]; btn.cap = [s / 2 + Vector2(62, 98), Vector2(124, 66)]; btn.fps = [s / 2 + Vector2(150, 98), Vector2(44, 66)]; btn.tow = [s / 2 + Vector2(0, 170), Vector2(340, 58)]; btn.menu = [s / 2 + Vector2(0, 238), Vector2(340, 58)]; btn.vis = [s / 2 + Vector2(0, 298), Vector2(340, 42)]
		if game.hawma.actif or Gfx.PC:      # PC : l'horloge et le ciel avancent seuls ; campagne : l'heure et la meteo suivent la partie ; on peut abandonner la mission en cours
			btn.erase("time"); btn.erase("rain")
			if game.hawma.actif and not game.hawma.M.is_empty(): btn.abandon = [s / 2 + Vector2(0, 22), Vector2(340, 58)]
	else:
		if mode == "map": var xm := s.x - 54 - bords.z; btn.map = [Vector2(xm, 54 + bords.y), 32.0]; btn.zcp = [Vector2(xm, s.y * 0.5 - 38), 28.0]; btn.zcm = [Vector2(xm, s.y * 0.5 + 38), 28.0]; return
		btn.map = [Vector2(112, 112), 88.0]; if game != null and game.atelier != null and game.atelier.ici >= 0: btn.garage = [Vector2(s.x / 2, s.y * 0.62), Vector2(360, 62)]
		if desk: btn.cam = [Vector2(s.x - 132, 54), 32.0]; btn.pause = [Vector2(s.x - 54, 54), 32.0]; return
		btn.left = [Vector2(118, s.y - 128), 78.0]; btn.right = [Vector2(296, s.y - 128), 78.0]
		btn.gas = [Vector2(s.x - 122, s.y - 150), 92.0]; btn.brake = [Vector2(s.x - 318, s.y - 108), 68.0]
		btn.wheelie = [Vector2(s.x - 300, s.y - 258), 46.0]; btn.horn = [Vector2(s.x - 92, s.y - 318), 40.0]
		btn.cam = [Vector2(s.x - 132, 54), 32.0]; btn.pause = [Vector2(s.x - 54, 54), 32.0]

var ech := 1.0; var B0 := Transform2D.IDENTITY
## bords de l'ecran a eviter (encoche, coins arrondis, barre du bas) : gauche, haut, droite, bas ; tout l'affichage se range a l'interieur
var bords := Vector4.ZERO; var bords_t := 0.0; var ecran := Vector2(1280, 720)
func _bords(e: Vector2) -> Vector4:
	var q := Vector4.ZERO
	if Gfx.WEB:
		var L := str(JavaScriptBridge.eval("window.dzMarges ? dzMarges() : '0,0,0,0'")).split_floats(",")
		if L.size() == 4: q = Vector4(L[0], L[1], L[2], L[3])
	elif OS.has_feature("mobile"):
		var w := Vector2(DisplayServer.window_get_size()); var z := Rect2(DisplayServer.get_display_safe_area())
		if w.x > 0.0 and z.size.x > 0.0: q = Vector4(z.position.x / w.x, z.position.y / w.y, (w.x - z.end.x) / w.x, (w.y - z.end.y) / w.y)
	return q.clamp(Vector4.ZERO, Vector4.ONE * 0.12) * Vector4(e.x, e.y, e.x, e.y)
func plein() -> Rect2: return Rect2(-position, ecran)      # tout l'ecran, bords compris
func _place(dt: float) -> void:
	var e := get_viewport_rect().size; bords_t -= dt
	if not Gfx.PC and (bords_t <= 0.0 or e != ecran): bords = _bords(e); bords_t = 1.0
	ecran = e; var b := Vector4.ZERO if mode == "map" else bords; position = Vector2(b.x, b.y); size = e - Vector2(b.x + b.z, b.y + b.w)
func _hit(p: Vector2) -> String:
	p = (p - position) / ech
	for k in btn:
		var b = btn[k]
		if b[1] is Vector2: if Rect2(b[0] - b[1] / 2, b[1]).grow(8).has_point(p): return k
		if b[1] is float: if p.distance_to(b[0]) < b[1] * 1.18: return k
	return ""

func _input(e: InputEvent) -> void:
	if (e is InputEventScreenTouch or e is InputEventScreenDrag) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: return
	if e is InputEventScreenTouch:
		if desk and e.device != InputEvent.DEVICE_ID_EMULATION and not Gfx.PC: desk = false      # vrai doigt sur l'ecran
		var p: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * e.position
		if e.pressed:
			var id := _hit(p); touches[e.index] = id
			if mode == "map" and id == "": glisse = 0.0      # on ne choisit qu'au relachement : tirer deplace la carte
			if id == "neuve" and sur_t <= 0.0: sur_t = 3.5; return      # une nouvelle partie efface la campagne : deux appuis
			if id != "" and not (id in ["left", "right", "gas", "brake", "wheelie"]): pressed.emit(id); if desk: game.take_mouse()
		else:
			if mode == "map" and touches.get(e.index, "-") == "" and glisse >= 0.0 and glisse < 9.0: _tap_map(p)
			glisse = -1.0; touches.erase(e.index)
	elif e is InputEventMouseButton and mode == "map" and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: zoom_carte(1.22 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.22, get_local_mouse_position()); get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag:
		if mode == "map":
			if glisse >= 0.0 and touches.size() == 1: glisse += e.relative.length(); pan_carte(e.relative)
			return
		var id := _hit(e.position)
		if touches.get(e.index, "") in ["left", "right", ""] and id in ["left", "right"]: touches[e.index] = id
		elif not desk and mode == "play" and touches.get(e.index, "-") == "": game.orbit(e.relative, 1.5)

## essais : place de chaque bouton, en parts de l'ecran
func rapport() -> String:
	var t := mode
	for k in btn: var b = btn[k]; var d: Vector2 = b[1] if b[1] is Vector2 else Vector2.ONE * b[1] * 2.0; var r := Rect2((b[0] - d / 2) * ech + position, d * ech); t += "|%s,%.4f,%.4f,%.4f,%.4f" % [k, r.position.x / ecran.x, r.position.y / ecran.y, r.end.x / ecran.x, r.end.y / ecran.y]
	return t
func held(id: String) -> bool:
	return touches.values().has(id)

var qui := ""; var rep := ""; var rep_t := 0.0      # replique sous-titree
const FRP := {"السلام عليكم، نعمّرلك كامل؟": "Bonjour, je vous fais le plein ?", "مرحبا بيك خويا، نعمّرو؟": "Bienvenue, on fait le plein ?", "أهلا، حبّس المحرك ونعمّرلك": "Bonjour, coupez le moteur, je vous sers", "صحّيت خويا، طريق السلامة": "Merci mon frère, bonne route", "يعطيك الصحة، بالسلامة": "Merci, au revoir", "بارك الله فيك، رد بالك على روحك": "Merci, prenez soin de vous", "خليها عليا هذي المرة": "C’est pour moi cette fois", "السلام عليكم، مراقبة عادية": "Bonjour, contrôle de routine", "ورّيني أوراق الموتو من فضلك": "Montrez-moi les papiers de la moto, s’il vous plaît", "صحّيت، تقدر تروح. ربي يحفظك": "Merci, vous pouvez y aller. Que Dieu vous garde", "السلام عليكم، حبّس على اليمين من فضلك": "Bonjour, rangez-vous à droite s’il vous plaît", "السلام عليكم، شرطة المرور": "Bonjour, police de la circulation", "السلام عليكم، الدرك الوطني": "Bonjour, Gendarmerie nationale"}
func dit(q: String, t: String, d: float) -> void:
	if game != null and game.hawma != null and game.hawma.actif:
		if t != "": game.hawma.recit.dit(q, t, FRP.get(t, "Vous êtes en infraction, voici le procès-verbal" if t.contains("مخالفة") else "Vous pouvez y aller. Que Dieu vous garde" if t.contains("تروح") else ""), false, d)
	else: qui = q; rep = t; rep_t = d
func say(t: String, c := Color.WHITE, d := 3.0) -> void: msg = t; msg_c = c; msg_t = d
func pop(t: String) -> void:
	pops.append([t, 0.0])
	if pops.size() > 3: pops.pop_front()

func _process(dt: float) -> void:
	flash = maxf(0.0, flash - dt * 4.5); if mode == "play": blanc = maxf(0.0, blanc - dt * 1.1)
	msg_t -= dt; rep_t -= dt; sur_t -= dt; _place(dt); layout()
	if Gfx.WEB and game.web_q.contains("mesure"): JavaScriptBridge.eval("window.dzMenu='%s';window.dzMoto='%s'" % [rapport(), game.bike.modele])
	if mode == "play": hint = maxf(0.0, hint - dt)
	for q in pops: q[1] += dt
	while not pops.is_empty() and pops[0][1] > 1.6: pops.pop_front()
	queue_redraw()        # a chaque image : sans cela l'ecran reste fige sur le menu

func text(p: Vector2, t: String, sz: int, c: Color, al := 1, shadow := true) -> void:
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var o := p - Vector2(w * [0.0, 0.5, 1.0][al], -sz * 0.34)
	if shadow: Gfx.ecrit(self, font, o + Vector2(0, 2), t, sz, Color(0, 0, 0, 0.55 * c.a))
	Gfx.ecrit(self, font, o, t, sz, c)

func panel(r: Rect2, c: Color, rad := 14) -> void:
	var sb := StyleBoxFlat.new(); sb.bg_color = c; sb.set_corner_radius_all(rad); sb.anti_aliasing = true; draw_style_box(sb, r)

func _button(id: String, label: String, main := false) -> void:
	var b = btn[id]; var r := Rect2(b[0] - b[1] / 2, b[1]); var dn := held(id)
	panel(r, (GOLD if main else Color(INK, 0.82)).darkened(0.15 if dn else 0.0), 16); text(b[0], label, 36 if main else 26, INK if main else Color.WHITE, 1, not main)

var bande := 0.0      # bandes noires de l'accident filme
func _replique() -> void:
	if rep_t > 0.0 and rep != "":
		var rw := font.get_string_size(rep, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 56.0; var ra := clampf(rep_t * 3.0, 0.0, 1.0); var rr := Rect2(size.x / 2 - rw / 2, size.y * 0.76, rw, 74); panel(rr, Color(INK, 0.80 * ra)); text(Vector2(size.x / 2, rr.position.y + 18), qui, 18, Color(0.55, 0.78, 1.0, ra), 1, false); text(Vector2(size.x / 2, rr.position.y + 48), rep, 30, Color(1, 1, 1, ra), 1, false)
func _accident() -> bool:
	var r: Releve = game.bike.rel; var pied: bool = Gfx.PC and mode == "play" and game.vis != null and not game.hawma.actif; var on: bool = Gfx.PC and mode == "play" and r != null and r.film or pied; bande = move_toward(bande, 1.0 if on else 0.0, 0.07); if bande <= 0.0: return false
	var h := size.y * 0.11 * smoothstep(0.0, 1.0, bande); draw_rect(Rect2(0, 0, size.x, h), Color.BLACK); draw_rect(Rect2(0, size.y - h, size.x, h), Color.BLACK)
	if pied: _replique(); return true
	if on: text(Vector2(size.x / 2, size.y - h * 0.5), ("حادث" if r.frontal else "زلقت") + "  ·  %d كم/س" % roundi(r.v_choc * 3.6), 26, Color(1, 1, 1, bande), 1, false)
	return on
func _draw() -> void:
	draws += 1
	if game == null or btn.is_empty() and (mode != "menu" or game.hangar == null): return
	if game.prep >= 0.0:      # la nuit se prepare
		draw_rect(plein(), Color(0.012, 0.014, 0.018)); text(size / 2 - Vector2(0, 20), "الليل راه طايح على العاصمة", 40, Color.WHITE); panel(Rect2(size.x / 2 - 130, size.y / 2 + 34, 260, 5), Color(1, 1, 1, 0.14), 2); panel(Rect2(size.x / 2 - 130, size.y / 2 + 34, maxf(5.0, 260 * game.prep), 5), LIME, 2); return
	match mode:
		"menu":
			if game.hangar != null: draw_set_transform_matrix(B0); _hg(); draw_set_transform_matrix(Transform2D.IDENTITY)
			else: _menu()
		"pause":
			if fond != null: draw_texture_rect(fond, plein(), false)
			draw_rect(plein(), Color(0.02, 0.03, 0.05, 0.66)); text(Vector2(size.x / 2, size.y / 2 - 180), "استراحة", 60, Color.WHITE)
			_button("resume", "تابع", true); _qual()
			if btn.has("time") and btn.has("rain"): _button("time", game.time_name()); _button("rain", "مطر: " + game.meteo.nom())
			if btn.has("abandon"): _button("abandon", "حبّس المهمة: " + game.hawma.M.t)
			_button("tow", "القاطرة إلى الورشة (%d دج)" % mini(game.money, Atelier.REMORQUE)); _button("menu", "القائمة الرئيسية"); _button("vis", "قطرات الخوذة: " + ["كاملة", "خفيفة", "بدون"][game.meteo.visiere])
		"map": _map()
		"garage": _garage()
		_: if not _accident(): _play()

func _qual() -> void:
	_button("qual", "جودة: " + game.quality_name()); _button("cap", game.cap_name()); _button("fps", ""); var b = btn.fps
	for i in 3: draw_rect(Rect2(b[0] + Vector2(-13 + i * 10, 11 - i * 8), Vector2(7, 6 + i * 8)), GOLD if game.show_fps else Color(1, 1, 1, 0.55))      # affichage du compteur

## ------------------------------------------------ garage 03
const LIME := Color(0.863, 1.0, 0.439); const NUIT := Color(0.063, 0.102, 0.149)
const COURT := {tmax = "TMAX", s1000 = "S1000RR", vmax = "VMAX", r3 = "R3", r15 = "R15", cuxi = "CUXi"}
var blanc := 0.0
func _lg(t: String, sz: int) -> float: return font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
func _hg_layout() -> void:
	var H: Hangar = game.hangar; var s := size / ech
	if not H.visible and game.warm < 24 or H.visible and H.etat != "choix" and H.ui < 0.5: return      # garage pas encore affiche : les boutons sont la quand meme
	var x := s.x - 34.0; var L: Array = Bike.ORDRE.filter(func(q): return Bike.dispo(q)); L.reverse()
	for k in L: var w := _lg(COURT[k], 19) + 34.0; btn["m_" + k] = [Vector2(x - w / 2, 48), Vector2(w, 42)]; x -= w + 3.0
	for i in game.bike.D.paints.size(): btn["c_%d" % i] = [Vector2(62 + i * 48, s.y - 54 if desk else 264.0), 17.0]
	btn.histoire = [Vector2(s.x / 2, s.y - 62), Vector2(330, 74)]; btn.start = [Vector2(s.x / 2 - 262, s.y - 62), Vector2(170, 52)]
	if Partie.existe(): btn.neuve = [Vector2(s.x / 2 + 262, s.y - 62), Vector2(170, 52)]
	x = s.x - 34.0
	for q in ([["rc", 44.0], ["zp", 44.0], ["zm", 44.0], ["rot", 92.0]] if desk else []): btn[q[0]] = [Vector2(x - q[1] / 2, s.y - 54), Vector2(q[1], 42)]; x -= q[1] + 3.0
	var y := 122.0
	for k in (["shoe", "qual", "cap", "cred"] if Gfx.PC else ["shoe", "time", "rain", "qual", "cap", "cred"]): btn[k] = [Vector2(s.x - 118, y), Vector2(168, 40)]; y += 48.0
	btn.fps = [Vector2(s.x - 226, btn.cap[0].y), Vector2(40, 40)]
func _pil(id: String, t: String, a: float, on := false, sz := 19) -> void:
	if not btn.has(id): return
	var b = btn[id]; var r := Rect2(b[0] - b[1] / 2, b[1]); var ho := r.has_point(get_local_mouse_position() / ech); var c := LIME if on else Color(1, 1, 1, 0.16 if ho else 0.0)
	if c.a > 0.0: panel(r, Color(c, c.a * a), int(r.size.y / 2))
	text(b[0], t, sz, Color(NUIT if on else Color.WHITE, a), 1, false)
func _barre(p: Vector2, n: String, v: float, a: float) -> void:
	text(p, n, 17, Color(1, 1, 1, 0.72 * a), 0, true); var r := Rect2(p + Vector2(92, -4), Vector2(190, 6)); panel(r, Color(1, 1, 1, 0.16 * a), 3); panel(Rect2(r.position, Vector2(maxf(6.0, r.size.x * clampf(v, 0.0, 1.0)), 6)), Color(LIME, a), 3)
func _hg() -> void:
	var H: Hangar = game.hangar; var s := size / ech; var F := Rect2(-position / ech, ecran / ech)
	if not H.visible: draw_rect(F, Color(0.012, 0.014, 0.018))
	if not H.visible and game.warm < 24:      # la ville se prepare
		text(s / 2 - Vector2(0, 26), "DZAIR MOTO", 54, Color.WHITE); var k := clampf(game.warm / 24.0, 0.05, 1.0); panel(Rect2(s.x / 2 - 130, s.y / 2 + 34, 260, 5), Color(1, 1, 1, 0.14), 2); panel(Rect2(s.x / 2 - 130, s.y / 2 + 34, 260 * k, 5), LIME, 2); return
	if H.voile > 0.0: draw_rect(F, Color(0.012, 0.014, 0.018, H.voile))
	if H.etat == "intro" and H.t < Hangar.ENTREE - 1.2: text(Vector2(s.x / 2, s.y - 34), "اضغط لتخطي المشهد", 18, Color(1, 1, 1, 0.55 * smoothstep(1.2, 2.0, H.t)))
	var a: float = H.ui if H.visible else 1.0
	if a > 0.01:
		var B: Bike = game.bike; var D: Dictionary = B.D
		var g := PackedVector2Array([F.position, Vector2(F.end.x, F.position.y), Vector2(F.end.x, 150), Vector2(F.position.x, 150)]); draw_polygon(g, PackedColorArray([Color(INK, 0.62 * a), Color(INK, 0.62 * a), Color(INK, 0), Color(INK, 0)]))
		g = PackedVector2Array([Vector2(F.position.x, s.y - 170), Vector2(F.end.x, s.y - 170), F.end, Vector2(F.position.x, F.end.y)]); draw_polygon(g, PackedColorArray([Color(INK, 0), Color(INK, 0), Color(INK, 0.66 * a), Color(INK, 0.66 * a)]))
		var nx := s.x; for k in btn: if k.begins_with("m_"): nx = minf(nx, btn[k][0].x - btn[k][1].x / 2)
		var nz := int(minf(50.0, 50.0 * (nx - 66.0) / maxf(_lg(D.nom, 50), 1.0)))      # le nom ne touche jamais le choix des motos
		text(Vector2(36, 36), "ALGER   /   GARAGE 03", 15, Color(LIME, a), 0, true)
		draw_set_transform_matrix(B0 * Transform2D(Vector2(1, 0), Vector2(-0.18, 1), Vector2(38, 78))); text(Vector2.ZERO, D.nom, nz, Color(1, 1, 1, a), 0, true); draw_set_transform_matrix(B0)
		_barre(Vector2(38, 132), "السرعة", D.vmax / 64.0, a); _barre(Vector2(38, 160), "التسارع", D.f / D.m / 11.1, a); _barre(Vector2(38, 188), "الرشاقة", (D.inc - 30.0) / 21.0 * lerpf(1.0, 0.75, (D.m - 165.0) / 223.0), a)
		text(Vector2(38, 218), "السرعة القصوى في اللعبة: %d كم/س" % roundi(D.vmax * 3.6), 17, Color(1, 1, 1, 0.72 * a), 0, true)
		if not btn.has("start"): return
		# choix de la moto
		var x0 := s.x; for k in btn: if k.begins_with("m_"): x0 = minf(x0, btn[k][0].x - btn[k][1].x / 2)
		panel(Rect2(x0 - 5, 22, s.x - 29 - x0 + 5, 52), Color(NUIT, 0.87 * a), 26); for k in btn: if k.begins_with("m_"): _pil(k, COURT[k.substr(2)], a, k.substr(2) == B.modele)
		# couleur
		var P: Array = D.paints; var ci := int(B.teintes.get(B.modele, 0)) % P.size(); panel(Rect2(34, s.y - 80 if desk else 238.0, P.size() * 48 + 8, 52), Color(NUIT, 0.87 * a), 26)
		for i in P.size():
			var b = btn["c_%d" % i]; if i == ci: draw_circle(b[0], 20.0, Color(LIME, a)); draw_circle(b[0], 17.0, Color(NUIT, a))
			draw_circle(b[0], 14.0, Color(P[i], a) if P.size() > 1 else Color(0.55, 0.57, 0.62, a)); draw_arc(b[0], 14.0, 0, TAU, 40, Color(1, 1, 1, 0.28 * a), 1.2, true)
		# outils de vue
		if desk: var w: float = s.x - 34.0 - (btn.rot[0].x - btn.rot[1].x / 2); panel(Rect2(s.x - 34 - w - 5, s.y - 80, w + 10, 52), Color(NUIT, 0.87 * a), 26); _pil("rot", "دوران", a, H.auto); _pil("zm", "−", a, false, 26); _pil("zp", "+", a, false, 26); _pil("rc", "", a); draw_arc(btn.rc[0], 7.0, 0, TAU, 28, Color(1, 1, 1, a), 2.0, true)
		# reglages
		for k in ["shoe", "time", "rain", "qual", "cap", "cred", "fps"]: if btn.has(k): var b = btn[k]; panel(Rect2(b[0] - b[1] / 2, b[1]), Color(NUIT, 0.72 * a), 20)
		_pil("shoe", "الحذاء: " + {tn = "TN", nike = "Blazer"}[B.chaussure], a, false, 17); _pil("time", game.time_name(), a, false, 17); _pil("rain", "مطر: " + game.meteo.nom(), a, false, 17); _pil("qual", "جودة: " + game.quality_name(), a, false, 17); _pil("cap", game.cap_name(), a, false, 17); _pil("cred", "المصادر", a, cred, 17); _pil("fps", "", a)
		var f = btn.fps; for i in 3: draw_rect(Rect2(f[0] + Vector2(-11 + i * 8, 8 - i * 6), Vector2(5, 5 + i * 6)), Color(LIME if game.show_fps else Color(1, 1, 1, 0.55), a))
		# depart
		var st = btn.histoire; var r := Rect2(st[0] - st[1] / 2, st[1]); var ho := r.has_point(get_local_mouse_position() / ech); panel(r.grow(2.0 if ho else 0.0), Color(LIME.lightened(0.25) if ho else LIME, a), 38); text(st[0] - Vector2(0, 9), "ولد الحومة", 32, Color(NUIT, a), 1, false); text(st[0] + Vector2(0, 21), "كمّل القصة" if btn.has("neuve") else "ابدا القصة", 16, Color(NUIT, 0.8 * a), 1, false)
		for k in ["start", "neuve"]: if btn.has(k): var q = btn[k]; panel(Rect2(q[0] - q[1] / 2, q[1]), Color(NUIT, 0.87 * a), 26); _pil(k, "تجوال حر" if k == "start" else ("متأكد؟ اضغط ثاني" if sur_t > 0.0 else "لعبة جديدة"), a, k == "neuve" and sur_t > 0.0, 18)
		if game.best > 0: text(Vector2(s.x / 2, s.y - 118), "أفضل رصيد: %d دج" % game.best, 18, Color(1, 1, 1, 0.8 * a))
		text(Vector2(s.x / 2, s.y - 14), "اسحب للتدوير   العجلة: تقريب   الأسهم: تغيير الدراجة" if desk else "اسحب بصبعك باش تدور الموتو", 14, Color(1, 1, 1, 0.6 * a))
		if cred:
			var c := Rect2(34, maxf(8.0, s.y - 546), minf(840.0, s.x - 68), 442); panel(c, Color(INK, 0.94), 22)
			for i in CREDITS.size(): text(Vector2(c.end.x - 26, c.position.y + 36 + i * 38), CREDITS[i], 26 if i == 0 else 18, LIME if i == 0 else Color.WHITE, 2, false)
	if blanc > 0.0: draw_rect(F, Color(1, 1, 1, blanc))
func _menu() -> void:
	var k := maxf(size.x / 1280.0, size.y / 853.0); var d := Vector2(1280, 853) * k
	draw_texture_rect(cover, Rect2((size - d) * Vector2(0.5, 0.55), d), false)
	var g := PackedVector2Array([Vector2(size.x * 0.45, 0), Vector2(size.x, 0), size, Vector2(size.x * 0.45, size.y)]); draw_polygon(g, PackedColorArray([Color(INK, 0), Color(INK, 0.78), Color(INK, 0.88), Color(INK, 0)]))
	var x := size.x - 70
	text(Vector2(x, size.y * 0.17), "DZAIR", 118, Color.WHITE, 2); text(Vector2(x, size.y * 0.17 + 100), "MOTO", 118, GOLD, 2)
	text(Vector2(x, size.y * 0.17 + 178), "وصّل الطلبيات في شوارع البهجة قبل نفاد الوقت", 25, Color(1, 1, 1, 0.92), 2)
	btn.histoire = [btn.start[0], Vector2(236, 82)]; btn.histoire[0] = btn.start[0] + Vector2(-62, 0); btn.start = [btn.start[0] + Vector2(122, 0), Vector2(116, 82)]; _button("histoire", "ولد الحومة", true); _button("start", "حر"); _button("moto", game.bike.D.nom); _button("shoe", {tn = "TN", nike = "Blazer"}[game.bike.chaussure]); if Carte.dispo(1): btn.ville = [Vector2(170, size.y - 166), Vector2(280, 58)]; _button("ville", "المدينة: " + ["الجزائر", "قسنطينة"][Carte.VILLE]); _button("time", game.time_name()); _button("rain", "مطر: " + game.meteo.nom())
	_qual(); _button("cred", "المصادر")
	if cred:
		var r := Rect2(24, size.y - 442, 820, 316); panel(r, Color(INK, 0.92))
		for i in CREDITS.size(): text(Vector2(r.end.x - 26, r.position.y + 40 + i * 44), CREDITS[i], 30 if i == 0 else 21, GOLD if i == 0 else Color.WHITE, 2, false)
	if desk: text(Vector2(x, size.y - 34), KEYS, 18, Color(1, 1, 1, 0.75), 2)
	if game.best > 0: text(Vector2(x - 370, size.y * 0.525), "أفضل رصيد: %d دج" % game.best, 24, GOLD, 2)

func _ring(p: Vector2, r: float, dn: bool, c := Color.WHITE) -> void:
	draw_circle(p, r, Color(INK, 0.62 if dn else 0.36)); draw_arc(p, r, 0, TAU, 48, Color(c, 0.95 if dn else 0.55), 3.0, true)

func _play() -> void:
	if blanc > 0.0: draw_rect(plein(), Color(1, 1, 1, blanc * blanc))      # sortie du garage : l'oeil s'habitue au jour
	var b: Bike = game.bike
	if game.show_fps: text(Vector2(size.x - 344, 98), "%d FPS   min %d   %d%%" % [roundi(game.fps_now), roundi(game.fps_low), roundi(game.base_scale * 100)], 19, Color(1, 1, 1, 0.85), 0)
	_banner()
	var G: Garde = game.garde      # poursuite : pourquoi, et quoi faire
	if G != null and G.pap != null and mode == "play" and not G.pap.retenus().is_empty() and not G.pap.actif(): var tt := "الأوراق عند الشرطة  %d دج" % G.pap.du_total(); text(Vector2(size.x - 24, size.y * 0.30), tt, 17, Color(1.0, 0.62, 0.40), 2, false)
	if G != null and not G.chase.is_empty() and G.motif != "" and G.arret <= 0.0 and G.ctl.is_empty():
		var r := Rect2(size.x / 2 - 215, 18, 430, 62); panel(r, Color(INK, 0.80), 14); var cl := fposmod(Time.get_ticks_msec() * 0.003, 1.0) < 0.5; draw_circle(Vector2(r.position.x + 24, 49), 8.0, Color(0.95, 0.16, 0.12) if cl else Color(0.35, 0.05, 0.05)); draw_circle(Vector2(r.end.x - 24, 49), 8.0, Color(0.10, 0.10, 0.35) if cl else Color(0.20, 0.45, 1.0))
		text(Vector2(size.x / 2, 38), G.motif, 20, Color.WHITE, 1, false); text(Vector2(size.x / 2, 62), "توقف على اليمين" if G.near_ < 60.0 else "الشرطة تبحث عنك", 17, GOLD, 1, false)
		if G.colle > 0.5: draw_rect(Rect2(r.position.x + 14, r.end.y - 5, (r.size.x - 28) * clampf(G.colle / Garde.COLLE, 0.0, 1.0), 3), Color(1.0, 0.35, 0.25))
	# mini-carte
	var mc := Vector2(112, 112); var mr := 88.0; draw_circle(mc, mr + 4, Color(INK, 0.85)); var sc := lerpf(0.44, 0.27, clampf(absf(b.v) / 24.0, 0.0, 1.0)); zm = lerpf(zm, sc, 0.04); sc = zm
	var R := Transform2D(b.yaw, Vector2.ZERO); var o := Vector2(b.position.x, b.position.z); var P := PackedVector2Array(); var V := PackedVector2Array(); var Ri := R.affine_inverse()
	for i in 40: var a := TAU * i / 40.0; var d := Vector2(cos(a), sin(a)) * mr; P.append(mc + d); V.append(_uvp(o + Ri * d / sc))
	draw_polygon(P, PackedColorArray([Color.WHITE]), V, plan)
	var seg := func(a: Vector2, c: Vector2, w: float, col: Color):
		var p: Vector2 = R * ((a - o) * sc); var q: Vector2 = R * ((c - o) * sc); var u = _clip(p, q, mr - 3)
		if u: draw_line(mc + u[0], mc + u[1], col, w, true)
	var rt: PackedVector3Array = game.route
	for i in range(game.r_i, mini(rt.size() - 1, game.r_i + 90)): seg.call(Vector2(rt[i].x, rt[i].z), Vector2(rt[i + 1].x, rt[i + 1].z), 5.0, GOLD)
	if game.target and game.target.get("vague", false): var g: Vector3 = game.dest(); var t: Vector2 = (R * ((Vector2(g.x, g.z) - o) * sc)).limit_length(mr - 8); draw_circle(mc + t, minf(95.0 * sc, mr - t.length()), Color(GOLD, 0.30)); draw_arc(mc + t, minf(95.0 * sc, mr - t.length()), 0, TAU, 40, GOLD, 2.0, true)
	elif game.target:
		var g: Vector3 = game.dest(); var t: Vector2 = R * ((Vector2(g.x, g.z) - o) * sc); t = t.limit_length(mr - 8); draw_circle(mc + t, 8, INK); draw_circle(mc + t, 6, GOLD)
	for c in game.life.cars:
		if not (c.sir or c.fix) or c.tire != null or (c.pos - b.position).length() > 330.0: continue
		var q: Vector2 = R * ((Vector2(c.pos.x, c.pos.z) - o) * sc); if q.length() < mr - 6: draw_circle(mc + q, 5.0, INK); draw_circle(mc + q, 3.8, Color(0.25, 0.5, 1.0) if fposmod(Time.get_ticks_msec() * 0.004, 1.0) < 0.5 or c.fix else Color(1.0, 0.25, 0.2))
	draw_arc(mc, mr + 2, 0, TAU, 60, Color(INK, 0.9), 5.0, true); draw_colored_polygon(PackedVector2Array([mc + Vector2(0, -11), mc + Vector2(8, 9), mc + Vector2(0, 4), mc + Vector2(-8, 9)]), INK); draw_colored_polygon(PackedVector2Array([mc + Vector2(0, -8), mc + Vector2(5.5, 6.5), mc + Vector2(0, 3), mc + Vector2(-5.5, 6.5)]), Color.WHITE)
	if game.zone != null: var zw := font.get_string_size(game.zone.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 28.0; panel(Rect2(112 - zw / 2, 210, zw, 30), Color(INK, 0.72), 15); text(Vector2(112, 225), game.zone.name, 20, Color.WHITE, 1, false)
	# mission
	if game.target and not game.hawma.actif:
		var w := 470.0; var r := Rect2(size.x / 2 - w / 2, 18, w, 74); panel(r, Color(INK, 0.72))
		text(Vector2(r.end.x - 20, 42), ("خذ الطلبية من: " if game.stage == 0 else "وصّلها إلى: ") + game.target.name, 25, Color.WHITE, 2, false)
		var dist: float = maxf(game.route_left, Vector2(b.position.x - game.target.pos.x, b.position.z - game.target.pos.z).length()) if game.gps == null else game.route_left
		text(Vector2(r.end.x - 20, 73), (("%.1f كم" % (dist / 1000.0)) if dist > 950.0 else ("%d م" % int(dist))) + ("" if game.gps == null else "   ←   " + game.gps.name) + ("   ·   " + game.target.quarter if game.gps == null and not game.target.main else ""), 21, GOLD, 2, false)
		if game.stage == 1:
			var tl: float = game.time_left; text(Vector2(r.position.x + 20, 57), "%d:%02d" % [int(tl) / 60, int(tl) % 60], 40, Color(1, 0.3, 0.22) if tl < 10 else Color.WHITE, 0, false)
	panel(Rect2(size.x - 344, 30, 166, 48), Color(INK, 0.72)); text(Vector2(size.x - 196, 54), "%d دج" % game.money, 30, GOLD, 2, false)
	if game.temps != null: _horloge()
	if game.hawma.actif: _vie()
	for i in pops.size():
		var q = pops[i]; text(Vector2(size.x / 2, size.y - 190 - i * 36 - q[1] * 22.0), q[0], 30, Color(GOLD, clampf(1.7 - q[1], 0.0, 1.0)))
	_garde(mc, mr, sc, R, o)
	# compteur
	var over: bool = b.shown * 3.6 > game.garde.lim_now + 4.0; var sp := b.shown * 3.6; var c := Vector2(size.x - 128.0, size.y - 104.0) if desk else Vector2(size.x * 0.5 - 168.0, size.y - 64); text(c + Vector2(0, -18), str(int(sp)), 66, Color(1, 0.42, 0.30) if over else Color.WHITE); text(c + Vector2(0, 28), "كم/س", 20, Color(1, 1, 1, 0.75))
	draw_arc(c + Vector2(0, -8), 74, PI * 0.8, PI * 2.2, 40, Color(INK, 0.55), 9, true); draw_arc(c + Vector2(0, -8), 74, PI * 0.8, PI * 0.8 + PI * 1.4 * clampf(sp / 140.0, 0, 1), 40, Color(1, 0.35, 0.2) if over else GOLD, 9, true)
	var lc := c + Vector2(-104, 30); draw_circle(lc, 27, Color(0.80, 0.03, 0.03)); draw_circle(lc, 20.5, Color(0.95, 0.95, 0.93)); text(lc + Vector2(0, 1), str(game.garde.lim_now), 24, Color(0.03, 0.03, 0.03), 1, false)
	# commandes
	for id in ([] if desk else ["left", "right"]):
		var q = btn[id]; _ring(q[0], q[1], held(id)); var s := -1.0 if id == "left" else 1.0
		draw_polyline(PackedVector2Array([q[0] + Vector2(-12 * s, -28), q[0] + Vector2(16 * s, 0), q[0] + Vector2(-12 * s, 28)]), Color.WHITE, 9, true)
	if not desk: _touch_buttons()
	elif hint > 0.0: var ha := clampf(hint, 0.0, 1.0); var kk: String = KEYS_H if game.hawma.actif else KEYS; var kw := font.get_string_size(kk, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 44.0; panel(Rect2(size.x / 2 - kw / 2, size.y - 50, kw, 34), Color(INK, 0.62 * ha)); text(Vector2(size.x / 2, size.y - 33), kk, 16, Color(1, 1, 1, 0.92 * ha), 1, false)
	var cm = btn.cam; _ring(cm[0], cm[1], held("cam")); draw_rect(Rect2(cm[0] - Vector2(14, 9), Vector2(28, 19)), Color.WHITE, false, 3); draw_circle(cm[0], 5, Color.WHITE)
	var ps = btn.pause; _ring(ps[0], ps[1], held("pause")); draw_rect(Rect2(ps[0] + Vector2(-10, -11), Vector2(6, 22)), Color.WHITE); draw_rect(Rect2(ps[0] + Vector2(4, -11), Vector2(6, 22)), Color.WHITE)
	_replique()
	if btn.has("garage"): _button("garage", "ادخل الورشة" + ("   (G)" if desk else ""), true)
	_etat()
	if flash > 0.0: draw_rect(plein(), Color(1, 1, 1, flash * flash * 0.30))
	if msg_t > 0.0:
		var al := clampf(msg_t * 2.0, 0, 1); var fs := int(42.0 * minf(1.0, (size.x - 80.0) / maxf(1.0, font.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 42).x))); text(Vector2(size.x / 2, size.y * 0.26), msg, fs, Color(msg_c, al))      # une phrase longue reste entiere a l'ecran

## atelier : diagnostic, prix, reparation piece par piece
func _garage() -> void:
	var D: Degats = game.bike.deg; var L := D.liste(); var w := 470.0; var r := Rect2(size.x - 24 - w, 20, w, size.y - 40); panel(r, Color(INK, 0.88)); var pg: int = game.atelier.page
	text(Vector2(r.end.x - 20, 50), "الورشة", 38, GOLD, 2, false); text(Vector2(r.position.x + 20, 50), "%d دج" % game.money, 30, Color.WHITE, 0, false); text(Vector2(r.end.x - 20, 88), game.bike.D.nom + ("   سليمة" if L.is_empty() and not D.usee() else "   خدوش فقط" if L.is_empty() else ""), 22, Color(1, 1, 1, 0.8), 2, false)
	for i in mini(7, L.size() - pg * 7):
		var z: String = L[pg * 7 + i]; var b = btn["rep_%d" % i]; var q := Rect2(b[0] - b[1] / 2, b[1]); var a := D.g(z); var c := Color(1, 0.36, 0.26) if a >= 0.9 else Color(1, 0.66, 0.25) if a >= 0.4 else Color(0.95, 0.88, 0.45); panel(q, Color(1, 1, 1, 0.07), 10)
		text(Vector2(q.end.x - 14, q.position.y + 22), Degats.C[z][3], 23, Color.WHITE, 2, false); text(Vector2(q.get_center().x - 12, q.position.y + 22), "مكسور" if a >= 1.0 else "ضرر %d%%" % roundi(a * 100.0), 19, c, 1, false); text(Vector2(q.position.x + 14, q.position.y + 22), "%d دج" % D.prix(z), 22, GOLD if game.money >= D.prix(z) else Color(1, 1, 1, 0.35), 0, false)
	if btn.has("suite"): _button("suite", "بقية القطع")
	_button("tout", "إصلاح الكل   %d دج" % (D.total() + (60 if L.is_empty() and D.usee() else 0)), true); _button("polir", "تلميع %d" % (Atelier.PEINTURE / 2)); _button("peindre", "طلاء %d" % Atelier.PEINTURE); _button("secours", "للسير مجانا"); _button("sortir", "خروج")
	if msg_t > 0.0: text(Vector2(size.x * 0.32, size.y * 0.22), msg, 34, msg_c)
## etat de la moto pendant la conduite : seulement les pannes qui comptent
func _etat() -> void:
	var D: Degats = game.bike.deg; var L := []
	for z in ["moteur", "fourche", "jante_av", "jante_ar", "guidon", "opt_g", "opt_d"]: if D.g(z) >= 0.5: L.append(z)
	for i in L.size(): var a := D.g(L[i]); var p := Vector2(24, 268 + i * 30); draw_circle(p, 6, Color(1, 0.32, 0.22) if a >= 0.9 else Color(1, 0.68, 0.25)); text(p + Vector2(16, 0), Degats.C[L[i]][3], 18, Color(1, 1, 1, 0.9), 0)

## radars et barrages sur la mini-carte, bandeau de poursuite
func _garde(mc: Vector2, mr: float, sc: float, R: Transform2D, o: Vector2) -> void:
	var G: Garde = game.garde
	for l in game.atelier.lieux:      # ateliers : pastille bleue
		var q: Vector2 = R * ((Vector2(l.pos.x, l.pos.z) - o) * sc); if q.length() < mr - 8: draw_circle(mc + q, 8.0, INK); draw_circle(mc + q, 6.5, Color(0.10, 0.42, 0.95)); draw_rect(Rect2(mc + q - Vector2(1.4, 4.2), Vector2(2.8, 8.4)), Color.WHITE); draw_rect(Rect2(mc + q - Vector2(3.4, 4.2), Vector2(6.8, 2.6)), Color.WHITE)
	if game.hawma.marques.libre():      # missions proposees : la suite de l'histoire reste visible au bord, les autres seulement de pres
		for z in game.hawma.marques.L:
			var q: Vector2 = R * ((Vector2(z.l.pos.x, z.l.pos.z) - o) * sc); if z.g != "p" and q.length() > mr - 9: continue
			_pastille(mc + q.limit_length(mr - 9), Marques.COUL[z.g], 7.0, "!")
	for z in game.atelier.pompes: var q: Vector2 = R * ((Vector2(z.x, z.z) - o) * sc); if q.length() < mr - 8: _pastille(mc + q, Color(1.0, 0.80, 0.05), 4.5)
	for r in G.radars:
		var q: Vector2 = R * ((Vector2(r.pos.x, r.pos.z) - o) * sc); if q.length() < mr - 8: draw_circle(mc + q, 7.5, INK); draw_circle(mc + q, 6.0, Color(0.95, 0.95, 0.93)); draw_arc(mc + q, 5.2, 0, TAU, 18, Color(0.85, 0.05, 0.05), 2.4, true)
	if G.chase.is_empty(): return
	var a := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012); var L := Color(0.10, 0.25, 1.0, 0.42 * a); var D := Color(1.0, 0.08, 0.06, 0.42 * (1.0 - a)); var z := Color(0, 0, 0, 0); var w := 110.0
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, size.y), Vector2(0, size.y)]), PackedColorArray([L, z, z, L])); draw_polygon(PackedVector2Array([Vector2(size.x, 0), Vector2(size.x - w, 0), Vector2(size.x - w, size.y), size]), PackedColorArray([D, z, z, D]))
	if G.arret <= 0.0:
		var tx := "الشرطة تطاردك: توقف على اليمين"; if G.stop_ok: tx = "مراقبة: ابق في مكانك"
		elif G.cause != "": tx = "إشارة حمراء" if G.cause == "feu" else "طابور سيارات"
		panel(Rect2(size.x / 2 - 190, 100, 380, 40), Color(0.10, 0.16, 0.45, 0.85) if a > 0.5 and not G.stop_ok else Color(0.10, 0.30, 0.20, 0.88) if G.stop_ok else Color(0.45, 0.06, 0.06, 0.85)); text(Vector2(size.x / 2, 120), tx, 22, Color.WHITE, 1, false)
		if not G.stop_ok and G.stop_t > 0.1: draw_rect(Rect2(size.x / 2 - 180, 134, 360 * clampf(G.stop_t / 2.0, 0.0, 1.0), 4), GOLD)
## ---- grande carte : le plan complet, un appui sur un quartier y conduit
var zm := 0.4
func _uvp(w: Vector2) -> Vector2: return Vector2((w.x - Carte.X0) / (Carte.X1 - Carte.X0), (w.y - Carte.Z0) / (Carte.Z1 - Carte.Z0))
## vue : toute la ville au zoom 1, une rue lisible au zoom 9 ; la molette, les fleches ou deux doigts la deplacent
var mz := 3.0; var mc_ := Vector2.ZERO; var glisse := -1.0
func ouvre_carte() -> void: mz = 3.2; mc_ = Vector2(game.bike.position.x, game.bike.position.z)
func _km() -> float: return minf(size.x / (Carte.X1 - Carte.X0), size.y / (Carte.Z1 - Carte.Z0)) * mz
func _vue() -> Rect2:
	var e := size / maxf(_km(), 0.0001); var a := Vector2(Carte.X0, Carte.Z0); var b := Vector2(Carte.X1, Carte.Z1); var c := mc_
	for i in 2: c[i] = (a[i] + b[i]) * 0.5 if e[i] >= b[i] - a[i] else clampf(c[i], a[i] + e[i] * 0.5, b[i] - e[i] * 0.5)
	mc_ = c; return Rect2(c - e * 0.5, e)
func _map_rect() -> Rect2: return Rect2(Vector2.ZERO, size)
func _on_map(p: Vector3) -> Vector2: return (Vector2(p.x, p.z) - _vue().position) * _km()
func zoom_carte(f: float, p: Vector2) -> void:
	var w := _vue().position + p / _km(); mz = clampf(mz * f, 1.0, 11.0); mc_ = w - (p - size * 0.5) / _km(); _vue()
func pan_carte(d: Vector2) -> void: mc_ -= d / _km(); _vue()
func _tap_map(p: Vector2) -> void:
	var b = null; var bd := 26.0
	if game.hawma.marques.libre(): for q in game.hawma.marques.L: var d := _on_map(q.l.pos).distance_to(p); if d < bd: bd = d; b = q.l
	if b == null:
		bd = 30.0
		for q in game.city.places: var d := _on_map(q.pos).distance_to(p) * (0.7 if q.main else 1.0); if d < bd and (q.main or _km() > 0.26): bd = d; b = q
		for z in game.atelier.pompes: var d := _on_map(z).distance_to(p); if d < bd: bd = d; b = {name = "محطة البنزين", pos = z, quarter = ""}
		for l in game.atelier.lieux: var d := _on_map(l.pos).distance_to(p); if d < bd: bd = d; b = {name = "ورشة الدراجات", pos = l.pos, quarter = ""}
	if b != null: game.gps = b; game._reroute(); mode = "play"; game.take_mouse(); say("الطريق إلى: " + b.name, GOLD)
func _fond(v: Rect2) -> void:
	var c := Rect2(Carte.X0, Carte.Z0, Carte.X1 - Carte.X0, Carte.Z1 - Carte.Z0); var i := v.intersection(c); var u := plan.get_size() / c.size
	draw_texture_rect_region(plan, Rect2((i.position - v.position) * _km(), i.size * _km()), Rect2((i.position - c.position) * u, i.size * u), Color(0.62, 0.64, 0.68))      # assombri : les noms et les reperes ressortent
func _noms_rues(v: Rect2) -> void:
	for q in Centre.RUES:
		var m: int = q.p.size() / 2; var a: Vector2 = q.p[m - 1]; var b: Vector2 = q.p[m]; var c := ((a + b) * 0.5 - v.position) * _km(); var an := (b - a).angle()
		if absf(an) > PI / 2.0: an -= PI * signf(an)
		draw_set_transform(c, an); text(Vector2(0, -9), q.n, 13, Color(1, 1, 1, 0.92)); draw_set_transform(Vector2.ZERO, 0.0)
func _adresses(v: Rect2) -> void:
	var su = null; var sd := 16.0; var ms := get_local_mouse_position(); var g := v.grow(20.0)
	for q in game.city.places:
		if q.main or not g.has_point(Vector2(q.pos.x, q.pos.z)): continue
		var p := _on_map(q.pos); draw_circle(p, 4.0, INK); draw_circle(p, 2.8, Color(0.55, 0.80, 1.0)); var d := p.distance_to(ms); if d < sd: sd = d; su = q
		if _km() > 0.95: text(p + Vector2(0, -12), q.name, 13, Color(0.80, 0.91, 1.0), 1)
	if su != null and _km() <= 0.95: var w := font.get_string_size(su.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 22.0; var p := _on_map(su.pos); panel(Rect2(p.x - w / 2, p.y - 36, w, 28), Color(INK, 0.94), 8); text(Vector2(p.x, p.y - 22), su.name, 18, Color.WHITE)
func _pastille(p: Vector2, c: Color, r: float, t := "") -> void: draw_circle(p, r + 2.0, INK); draw_circle(p, r, c); if t != "": text(p + Vector2(0, 1), t, int(r * 1.9), INK, 1, false)
## campagne : niveau, titre, jauge de carburant, raccourcis
func _horloge() -> void:      # l'heure du jeu, avec le soleil ou la lune
	var T: Temps = game.temps; var s := T.texte(); var r := Rect2(212, 30, 112, 40); panel(r, Color(INK, 0.72), 12); var c := r.position + Vector2(22, 20)
	if T.el > -4.0:
		var k := Color(1.0, 0.82, 0.36).lerp(Color(1.0, 0.50, 0.24), smoothstep(14.0, 0.0, T.el)); draw_circle(c, 6.5, k); for i in 8: var a := i * PI / 4; draw_line(c + Vector2(cos(a), sin(a)) * 9.0, c + Vector2(cos(a), sin(a)) * 12.0, k, 2.0, true)
	else: draw_circle(c, 9.0, Color(0.86, 0.90, 1.0)); draw_circle(c + Vector2(4.5, -3.0), 8.0, INK)
	text(Vector2(r.end.x - 12, 50), s, 25, GOLD if T.vers >= 0.0 else Color.WHITE, 2, false)
func _vie() -> void:
	var W: Hawma = game.hawma; var Q: Partie = W.P; var n := Q.niveau(); var x := size.x - 344.0; panel(Rect2(x, 84, 166, 34), Color(INK, 0.66), 10); text(Vector2(x + 156, 97), Q.titre(n)[1], 15, Color.WHITE, 2, false); text(Vector2(x + 10, 97), "م%d" % n, 15, GOLD, 0, false)
	var a := Partie.palier(n); var b := Partie.palier(n + 1); panel(Rect2(x + 10, 109, 146, 4), Color(1, 1, 1, 0.18), 2); panel(Rect2(x + 10, 109, maxf(4.0, 146.0 * clampf((int(Q.d.xp) - a) / float(maxi(1, b - a)), 0.0, 1.0)), 4), GOLD, 2)
	var f: float = float(Q.d.essence.get(game.bike.modele, 0.0)) / Partie.RESERVOIR[game.bike.modele]; var c := Vector2(size.x - 128.0, size.y - 22.0) if desk else Vector2(size.x * 0.5 - 168.0, size.y - 14); panel(Rect2(c.x - 60, c.y - 5, 120, 9), Color(INK, 0.7), 4); panel(Rect2(c.x - 58, c.y - 3, maxf(5.0, 116.0 * f), 5), Color(1, 0.35, 0.25) if f < 0.15 else Color(0.55, 0.85, 1.0), 2); text(c + Vector2(-78, 0), "⛽" if false else "F", 14, Color(1, 1, 1, 0.8))
	if W.tel != null and int(W.tel.neufs) > 0: var p := Vector2(x - 26, 54); draw_circle(p, 17.0, Color(INK, 0.8)); draw_rect(Rect2(p - Vector2(6, 10), Vector2(12, 20)), Color.WHITE, false, 2.0); draw_circle(p + Vector2(10, -10), 8.0, Color(0.92, 0.18, 0.14)); text(p + Vector2(10, -10), str(W.tel.neufs), 12, Color.WHITE, 1, false)
	if desk and hint <= 0.0 and W.tel != null: text(Vector2(size.x - 24, 136), ("J: حبّس الخدمة" if W.service else "J: خدمة توصيل") + "    M: الخريطة    Tab: التيليفون", 14, Color(GOLD, 0.85) if W.service else Color(1, 1, 1, 0.62), 2)
func _map() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.05, 0.08, 1.0)); var v := _vue(); var km := _km(); _fond(v); var W: Hawma = game.hawma
	if Centre.en_cours() and km > 0.42: _noms_rues(v)
	if km > 0.26: _adresses(v)
	var rt: PackedVector3Array = game.route; var L := PackedVector2Array()
	for i in range(game.r_i, rt.size()): L.append(_on_map(rt[i]))
	if L.size() > 1: draw_polyline(L, INK, 8, true); draw_polyline(L, GOLD, 5, true)
	var used: Array = []; var M := []
	for q in game.city.places: if q.main and v.grow(30.0).has_point(Vector2(q.pos.x, q.pos.z)): M.append(q); used.append(Rect2(_on_map(q.pos) - Vector2(5, 5), Vector2(10, 10)))
	for q in M:      # nom place la ou il ne recouvre rien
		var p := _on_map(q.pos); draw_circle(p, 5, INK); draw_circle(p, 3.4, Color.WHITE); var w := font.get_string_size(q.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		for o in [Vector2(-w - 9, -9), Vector2(9, -9), Vector2(-w / 2, -26), Vector2(-w / 2, 8), Vector2(-w - 9, -20), Vector2(9, -20), Vector2(-w - 9, 3), Vector2(9, 3)]:
			var box := Rect2(p + o, Vector2(w, 17)); if used.any(func(u): return u.intersects(box)): continue
			used.append(box); panel(box.grow_individual(5, 1, 5, 2), Color(INK, 0.78), 6); text(box.position + Vector2(w / 2, 9), q.name, 16, Color.WHITE); break
	for z in game.atelier.pompes: _pastille(_on_map(z) + (Vector2(13, 9) if km < 0.9 and not z.is_equal_approx(Centre.POMPE) else Vector2.ZERO), Color(1.0, 0.80, 0.05), 6.5)      # de loin, la pompe se dessine a cote de son atelier
	for l in game.atelier.lieux: var g := _on_map(l.pos); draw_circle(g, 9, INK); draw_circle(g, 7, Color(0.10, 0.42, 0.95)); draw_rect(Rect2(g - Vector2(1.4, 4.2), Vector2(2.8, 8.4)), Color.WHITE); draw_rect(Rect2(g - Vector2(3.4, 4.2), Vector2(6.8, 2.6)), Color.WHITE)
	var ms := get_local_mouse_position(); var su = null
	if W.marques.libre():
		for g in ["d", "r", "s", "p"]: for q in W.marques.L: if q.g == g: var p := _on_map(q.l.pos); _pastille(p, Marques.COUL[g], 11.0 if g == "p" else 8.5, "!"); if p.distance_to(ms) < 14.0: su = q
	if game.target: var g := _on_map(game.dest()); draw_circle(g, 10, INK); draw_circle(g, 7, GOLD)
	var b: Bike = game.bike; var m := _on_map(b.position); var T2 := Transform2D(-b.yaw, m); draw_colored_polygon(T2 * PackedVector2Array([Vector2(0, -17), Vector2(12, 13), Vector2(0, 6), Vector2(-12, 13)]), INK); draw_colored_polygon(T2 * PackedVector2Array([Vector2(0, -13), Vector2(9, 10), Vector2(0, 4), Vector2(-9, 10)]), Color(1, 0.3, 0.22))
	if su != null: var tx: String = "تحديات الساحة" if su.g == "d" else Contenu.mission(su.ids[0]).t; var w := font.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 26.0; var p := _on_map(su.l.pos); panel(Rect2(p.x - w / 2, p.y - 50, w, 32), Color(INK, 0.95), 8); text(Vector2(p.x, p.y - 34), tx, 20, Marques.COUL[su.g])
	panel(Rect2(size.x / 2 - 330, 14, 660, 44), Color(INK, 0.86)); text(Vector2(size.x / 2, 36), "العجلة: تقريب    اسحب: تحريك    اضغط على بلاصة: الطريق ليها", 20, Color.WHITE, 1, false); text(Vector2(size.x - 14, size.y - 16), "© OpenStreetMap", 15, Color(1, 1, 1, 0.8), 2)
	var N := [["ورشة", Color(0.10, 0.42, 0.95)], ["بنزين", Color(1.0, 0.80, 0.05)]]; if W.actif: for g in ["d", "r", "s", "p"]: N.push_front(["مهمة: " + Marques.NOM[g], Marques.COUL[g]])
	var y0 := size.y - 20.0 - N.size() * 26.0; panel(Rect2(14, y0 - 8, 168, N.size() * 26.0 + 14.0), Color(INK, 0.84), 12)
	for i in N.size(): draw_circle(Vector2(162, y0 + 13 + i * 26), 6.5, N[i][1]); text(Vector2(146, y0 + 14 + i * 26), N[i][0], 16, Color.WHITE, 2, false)
	var ps = btn.get("map", [Vector2(size.x - 54, 54), 32.0]); _ring(ps[0], 32.0, held("map")); for s in [-1.0, 1.0]: draw_line(ps[0] + Vector2(-10 * s, -10), ps[0] + Vector2(10 * s, 10), Color.WHITE, 5, true)
	for k in ["zcp", "zcm"]: if btn.has(k): var q = btn[k]; _ring(q[0], q[1], held(k)); draw_line(q[0] - Vector2(11, 0), q[0] + Vector2(11, 0), Color.WHITE, 5, true); if k == "zcp": draw_line(q[0] - Vector2(0, 11), q[0] + Vector2(0, 11), Color.WHITE, 5, true)

## bandeau d'entree dans un quartier
var ban = null; var ban_t := 0.0
func enter(q: Dictionary) -> void: ban = q; ban_t = 4.2
func _banner() -> void:
	if ban == null or ban_t <= 0.0: return
	ban_t -= get_process_delta_time(); var a := clampf(minf(ban_t, 4.2 - ban_t) * 2.2, 0.0, 1.0); var p := Vector2(size.x - 40.0, size.y * 0.30)
	text(p, ban.name, 54, Color(1, 1, 1, a), 2); text(p + Vector2(0, 46), ban.fr, 24, Color(GOLD, a), 2); draw_line(p + Vector2(0, 68), p + Vector2(-190 * a, 68), Color(GOLD, a), 3.0)

func _touch_buttons() -> void:
	var gz = btn.gas; _ring(gz[0], gz[1], held("gas"), GOLD); text(gz[0], "غاز", 38, GOLD if held("gas") else Color.WHITE)
	var br = btn.brake; _ring(br[0], br[1], held("brake"), Color(1, 0.35, 0.28)); text(br[0], "فرامل", 26, Color.WHITE)
	var wh = btn.wheelie; _ring(wh[0], wh[1], held("wheelie")); text(wh[0], "ويلي", 24, Color.WHITE)
	var hn = btn.horn; _ring(hn[0], hn[1], held("horn")); draw_colored_polygon(PackedVector2Array([hn[0] + Vector2(-14, -5), hn[0] + Vector2(-4, -5), hn[0] + Vector2(8, -14), hn[0] + Vector2(8, 14), hn[0] + Vector2(-4, 5), hn[0] + Vector2(-14, 5)]), Color.WHITE); draw_arc(hn[0] + Vector2(8, 0), 10, -0.9, 0.9, 12, Color.WHITE, 3, true)

func _clip(a: Vector2, b: Vector2, r: float):
	var d := b - a; var A := d.dot(d); var B := 2 * a.dot(d); var C := a.dot(a) - r * r; var D := B * B - 4 * A * C
	if A < 0.0001 or D < 0: return null
	var q := sqrt(D); var t0 := maxf(0.0, (-B - q) / (2 * A)); var t1 := minf(1.0, (-B + q) / (2 * A))
	return null if t0 >= t1 else [a + d * t0, a + d * t1]
