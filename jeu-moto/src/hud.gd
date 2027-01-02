class_name Hud
extends Control
## Affichage et commandes tactiles (dessines en vectoriel, nets sur tous les ecrans).
signal pressed(id: String)
var font: Font = load("res://assets/Tajawal-Bold.ttf")
var cover: Texture2D = load("res://assets/cover.jpg")
var plan: Texture2D = load(Carte.DIR + ("plan_nuit.png" if ResourceLoader.exists(Carte.DIR + "plan_nuit.png") else "plan.png"))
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
	mouse_filter = MOUSE_FILTER_IGNORE; cv = self; sous = Control.new(); sous.show_behind_parent = true; sous.mouse_filter = MOUSE_FILTER_IGNORE; add_child(sous); sous.draw.connect(_dessous); vr = Verre.pour(self)
## sous le verre : image figee de la pause, plan de la ville, degrades du garage
func _dessous() -> void:
	if game == null or game.prep >= 0.0 or not mode in ["pause", "map", "menu"]: return
	cv = sous
	if mode == "pause":
		if fond != null: sous.draw_texture_rect(fond, plein(), false)
		else: sous.draw_rect(plein(), Color(0.02, 0.03, 0.05, 0.6))
		var F := plein(); var q := Color(0.027, 0.043, 0.067, 0.50); var z := Color(0.027, 0.043, 0.067, 0.06); var x := [F.position.x, lerpf(F.position.x, F.end.x, 0.4), lerpf(F.position.x, F.end.x, 0.6), F.end.x]; for i in 3: var a: Color = [q, z, z][i]; var b: Color = [z, z, q][i]; sous.draw_polygon(PackedVector2Array([Vector2(x[i], F.position.y), Vector2(x[i + 1], F.position.y), Vector2(x[i + 1], F.end.y), Vector2(x[i], F.end.y)]), PackedColorArray([a, b, b, a]))
	elif mode == "map": _carte_fond()
	elif game.hangar != null and game.hangar.visible and game.hangar.ui > 0.01:
		var a: float = game.hangar.ui; var F := plein(); var h := 150.0 * ech; var g := 170.0 * ech; var n := Color(INK, 0); sous.draw_polygon(PackedVector2Array([F.position, Vector2(F.end.x, F.position.y), Vector2(F.end.x, h), Vector2(F.position.x, h)]), PackedColorArray([Color(INK, 0.62 * a), Color(INK, 0.62 * a), n, n]))
		if Gfx.PC: sous.draw_polygon(PackedVector2Array([F.position, Vector2(F.position.x + 470.0, F.position.y), Vector2(F.position.x + 330.0, 330.0), Vector2(F.position.x, 380.0)]), PackedColorArray([Color(INK, 0.72 * a), n, n, n]))      # le nom reste lisible devant l'enseigne
		sous.draw_polygon(PackedVector2Array([Vector2(F.position.x, size.y - g), Vector2(F.end.x, size.y - g), F.end, Vector2(F.position.x, F.end.y)]), PackedColorArray([n, n, Color(INK, 0.66 * a), Color(INK, 0.66 * a)]))
	cv = self

func layout() -> void:
	var s := size; btn = {}; m_la = mode
	ech = clampf(minf(s.x / 950.0, s.y / 530.0), 0.8, 1.34) if mode == "menu" and not desk and game != null and game.hangar != null else 1.0; B0 = Transform2D(0.0, Vector2.ONE * ech, 0.0, Vector2.ZERO)      # garage au doigt : boutons et textes plus grands
	u = minf(s.x / 1170.0, s.y / 540.0) if mode in ["pause", "map"] or cmd or not desk else 1.0      # unite des maquettes
	if cmd: _cmd_layout()
	elif mode == "menu" and game != null and game.hangar != null: _hg_layout()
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
	elif mode == "pause": _pause_layout()
	elif mode == "map": _carte_layout()
	else: _jeu_layout()
func _bu(id: String, r: Rect2) -> void: btn[id] = [r.get_center() * u, r.size * u]
func _ro(id: String, c: Vector2, r: float) -> void: btn[id] = [c * u, r * u]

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
	for g in [0.0, 1.0]:      # d'abord au pixel pres, puis avec la marge du doigt
		for k in btn:
			var b = btn[k]
			if b[1] is Vector2: if Rect2(b[0] - b[1] / 2, b[1]).grow(8.0 * g).has_point(p): return k
			if b[1] is float: if p.distance_to(b[0]) < b[1] * (1.0 + 0.18 * g): return k
	return ""

func _input(e: InputEvent) -> void:
	if (e is InputEventScreenTouch or e is InputEventScreenDrag) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: return
	if e is InputEventScreenTouch:
		if desk and e.device != InputEvent.DEVICE_ID_EMULATION and not Gfx.PC: desk = false      # vrai doigt sur l'ecran
		var p: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * e.position
		if e.pressed:
			var id := _hit(p); touches[e.index] = id
			if mode == "map" and id == "": glisse = 0.0      # on ne choisit qu'au relachement : tirer deplace la carte
			if id == "fiche": fv = 1.0
			if id == "neuve" and sur_t <= 0.0: sur_t = 3.5; return      # une nouvelle partie efface la campagne : deux appuis
			if mode == "play" and _marche_() and (id == "stick" or id == "" and p.x < size.x * 0.42 and p.y > size.y * 0.34): touches[e.index] = "stick"; stick_c = p if p.distance_to(btn.stick[0]) > btn.stick[1] * 0.9 else btn.stick[0]; _manche(p); return      # le manche se pose sous le pouce
			if id != "" and not (id in ["left", "right", "gas", "brake", "wheelie", "court", "stick"]): pressed.emit(id); if desk: game.take_mouse()
		else:
			if mode == "map" and touches.get(e.index, "-") == "" and glisse >= 0.0 and glisse < 9.0: _tap_map(p)
			glisse = -1.0; if touches.get(e.index, "") == "stick": stick = Vector2.ZERO
			touches.erase(e.index)
	elif e is InputEventMouseMotion and mode == "map" and pv != null and e.button_mask & MOUSE_BUTTON_MASK_RIGHT: pv.tourne(e.relative); get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and mode == "map" and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: zoom_carte(1.22 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.22, get_local_mouse_position()); get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag:
		if mode == "map":
			if glisse >= 0.0 and touches.size() == 1: glisse += e.relative.length(); pan_carte(e.relative, e.position - position)
			return
		if touches.get(e.index, "") == "stick": _manche(get_viewport().get_canvas_transform().affine_inverse() * e.position); return
		var id := _hit(e.position)
		if touches.get(e.index, "") in ["left", "right", ""] and id in ["left", "right"]: touches[e.index] = id
		elif not desk and mode == "play" and touches.get(e.index, "-") == "": game.orbit(e.relative, 1.5)

## essais : place de chaque bouton, en parts de l'ecran
func rapport() -> String:
	var t := mode
	for k in btn: var b = btn[k]; var d: Vector2 = b[1] if b[1] is Vector2 else Vector2.ONE * b[1] * 2.0; var r := Rect2((b[0] - d / 2) * ech + position, d * ech); t += "|%s,%.4f,%.4f,%.4f,%.4f" % [k, r.position.x / ecran.x, r.position.y / ecran.y, r.end.x / ecran.x, r.end.y / ecran.y]
	return t
## a pied, au doigt : un manche, courir, et les actions du moment
var stick := Vector2.ZERO; var stick_c := Vector2.ZERO
func _marche_() -> bool: return not desk and game != null and game.vis is Balade and game.vis.et == "libre"
func _manche(p: Vector2) -> void: stick = ((p - stick_c) / maxf(1.0, btn.stick[1] * 0.80)).limit_length(1.0); if stick.length() < 0.14: stick = Vector2.ZERO
## ce qu'on peut faire ici et maintenant : [touche du clavier, libelle]
func actions() -> Array:
	var L := []; if desk or mode != "play" or game.bike.fall > 0.0: return L
	var W: Hawma = game.hawma; var c: bool = W.actif
	if c and (W.recit.parle() or not W.recit.choix.is_empty()): return L      # on touche la replique pour passer
	if c and W.photo: return [["ENTER", "صوّر"]] + ([["ESC", "خروج"]] if W.M.is_empty() else [])
	if game.invite_on(): return [["F", "اهبط وروح لـ " + Pnj.nom(game.inv.n.qui)], ["E", "ابقى راكب"]]
	var pied: bool = game.vis is Balade
	if game.vis != null and not pied or pied and game.vis.et != "libre": return L
	if pied and game.vis._pres() and not game.vis.doit: L.append(["F", "اركب"])
	if absf(game.bike.v) < 1.2 and game.garde.chase.is_empty() and not game.garde.en_controle():
		if c and not W.fige:
			if not W.marques.ici.is_empty(): L.append(["N", "ابدا المهمة"])
			if not pied and W.a_la_pompe() and not W.plein and Partie.RESERVOIR[game.bike.modele] - float(W.P.d.essence[game.bike.modele]) > 0.15: L.append(["E", "عمّر ليسانس"])
			elif W.M.is_empty() and W.d_voisin() < 9.0: L.append(["E", "اهدر مع " + Pnj.nom(W.voisin)])
			if W.srv != "" and not btn.has("garage"): L.append(["B", str(W.SERVICES[W.srv][0]) if W.SERVICES.has(W.srv) else "الخدمة"])
		if not pied and not (c and W.fige) and game.joueur_a_pied(): L.append(["F", "اهبط"])
	if c and not W.M.is_empty() and W.S[0] == "cherche" and not pied: L.append(["I", "وين راه؟"])
	return L.slice(0, 3)
var _act := []
func held(id: String) -> bool:
	return touches.values().has(id)

var qui := ""; var rep := ""; var rep_t := 0.0      # replique sous-titree
const FRP := {"السلام عليكم، نعمّرلك كامل؟": "Bonjour, je vous fais le plein ?", "مرحبا بيك خويا، نعمّرو؟": "Bienvenue, on fait le plein ?", "أهلا، حبّس المحرك ونعمّرلك": "Bonjour, coupez le moteur, je vous sers", "صحّيت خويا، طريق السلامة": "Merci mon frère, bonne route", "يعطيك الصحة، بالسلامة": "Merci, au revoir", "بارك الله فيك، رد بالك على روحك": "Merci, prenez soin de vous", "خليها عليا هذي المرة": "C’est pour moi cette fois", "السلام عليكم، مراقبة عادية": "Bonjour, contrôle de routine", "ورّيني أوراق الموتو من فضلك": "Montrez-moi les papiers de la moto, s’il vous plaît", "صحّيت، تقدر تروح. ربي يحفظك": "Merci, vous pouvez y aller. Que Dieu vous garde", "السلام عليكم، حبّس على اليمين من فضلك": "Bonjour, rangez-vous à droite s’il vous plaît", "السلام عليكم، شرطة المرور": "Bonjour, police de la circulation", "السلام عليكم، الدرك الوطني": "Bonjour, Gendarmerie nationale"}
func dit(q: String, t: String, d: float) -> void:
	if game != null and game.hawma != null and game.hawma.actif:
		if t != "": game.hawma.recit.dit(q, t, FRP.get(t, "Vous êtes en infraction, voici le procès-verbal" if t.contains("مخالفة") else "Vous pouvez y aller. Que Dieu vous garde" if t.contains("تروح") else ""), false, d)
	else: qui = q; rep = t; rep_t = d
func say(t: String, c := Color.WHITE, d := 3.0) -> void:
	if not desk and t.length() > 3 and t[1] == ":" and t[0] in "ENBI": return      # au doigt, c'est un bouton
	msg = Commandes.phrase(t); msg_c = c; msg_t = d
func pop(t: String) -> void:
	pops.append([t, 0.0])
	if pops.size() > 3: pops.pop_front()

func _process(dt: float) -> void:
	flash = maxf(0.0, flash - dt * 4.5); if mode == "play": blanc = maxf(0.0, blanc - dt * 1.1)
	msg_t -= dt; rep_t -= dt; sur_t -= dt; _place(dt)
	if mode == "map": if touches.is_empty() and btn.has("fiche") and _sur("fiche"): fv = 1.0
	if mode == "map": fk = move_toward(fk, fv, dt * 5.0)
	if pv != null and mode == "map": pv.tick(minf(dt, 0.05))
	elif pv != null and pv.p.vp.render_target_update_mode == SubViewport.UPDATE_ALWAYS: pv.ferme()
	layout()
	if Gfx.WEB and game.web_q.contains("mesure"): JavaScriptBridge.eval("window.dzMenu='%s';window.dzMoto='%s'" % [rapport(), game.bike.modele])
	if mode == "play": hint = maxf(0.0, hint - dt)
	for q in pops: q[1] += dt
	mt += dt; if mode != m_av: m_av = mode; mt = 0.0; pouce.clear()
	while not pops.is_empty() and pops[0][1] > 1.6: pops.pop_front()
	queue_redraw(); sous.queue_redraw()        # a chaque image : sans cela l'ecran reste fige sur le menu

func text(p: Vector2, t: String, sz: int, c: Color, al := 1, shadow := true) -> void:
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var o := p - Vector2(w * [0.0, 0.5, 1.0][al], -sz * 0.34)
	if shadow: Gfx.ecrit(cv, font, o + Vector2(0, 2), t, sz, Color(0, 0, 0, 0.55 * c.a))
	Gfx.ecrit(cv, font, o, t, sz, c)

func panel(r: Rect2, c: Color, rad := 14) -> void:
	var sb := StyleBoxFlat.new(); sb.bg_color = c; sb.set_corner_radius_all(rad); sb.anti_aliasing = true; cv.draw_style_box(sb, r)

func _button(id: String, label: String, main := false) -> void:
	var r := _bt(id, minf(btn[id][1].y * 0.5, 30.0), Verre.CITRON if main else Verre.TUILE if mode == "garage" else Verre.VERRE); var sz := 30 if main else 22; while sz > 13 and _lg(label, sz) > r.size.x - 20.0: sz -= 1
	text(r.get_center(), label, sz, NUIT if main else Color.WHITE, 1, false)

var bande := 0.0      # bandes noires de l'accident filme
func _replique() -> void:
	if rep_t <= 0.0 or rep == "": return
	var ra := clampf(rep_t * 3.0, 0.0, 1.0); var s1 := roundi(24 * u); var s2 := roundi(16 * u); var w := maxf(_lg(rep, s1), _lg(qui, s2)) + 58.0 * u; var h := 74.0 * u; var y := size.y - 30.0 * u - h if desk else bas_h + 10.0 * u; if bande > 0.0: y = size.y * 0.89 - h - 14.0
	gl(Rect2(size.x * 0.5 - w * 0.5, y, w, h), 30.0 * u, 0, ra); text(Vector2(size.x * 0.5, y + 22.0 * u), qui, s2, Color(CIEL, ra), 1, false); text(Vector2(size.x * 0.5, y + 48.0 * u), rep, s1, Color(1, 1, 1, ra), 1, false)
func _accident() -> bool:
	var r: Releve = game.bike.rel; var pied: bool = Gfx.PC and mode == "play" and game.vis != null and not (game.vis is Balade and game.vis.et != "face") and not game.hawma.actif; var on: bool = Gfx.PC and mode == "play" and r != null and r.film or pied; bande = move_toward(bande, 1.0 if on else 0.0, 0.07); if bande <= 0.0: return false
	var h := size.y * 0.11 * smoothstep(0.0, 1.0, bande); draw_rect(Rect2(0, 0, size.x, h), Color.BLACK); draw_rect(Rect2(0, size.y - h, size.x, h), Color.BLACK)
	if pied: _replique(); return true
	if on: text(Vector2(size.x / 2, size.y - h * 0.5), ("حادث" if r.frontal else "زلقت") + "  ·  %d كم/س" % roundi(r.v_choc * 3.6), 26, Color(1, 1, 1, bande), 1, false)
	return on
func _draw() -> void:
	draws += 1; vr.flou = Gfx.PC or mode in ["pause", "map"]; vr.debut()
	if game != null and m_la != mode: layout()      # l'ecran vient de changer, entre le calcul et le dessin
	if game == null or btn.is_empty() and (mode != "menu" or game.hangar == null): return
	if game.prep >= 0.0:      # la nuit se prepare
		draw_rect(plein(), Color(0.012, 0.014, 0.018)); text(size / 2 - Vector2(0, 20), "الليل راه طايح على العاصمة", 40, Color.WHITE); panel(Rect2(size.x / 2 - 130, size.y / 2 + 34, 260, 5), Color(1, 1, 1, 0.14), 2); panel(Rect2(size.x / 2 - 130, size.y / 2 + 34, maxf(5.0, 260 * game.prep), 5), LIME, 2); return
	if cmd: _cmd(); return
	match mode:
		"menu":
			if game.hangar != null: draw_set_transform_matrix(B0); _hg(); draw_set_transform_matrix(Transform2D.IDENTITY)
			else: _menu()
		"pause": _pause()
		"map": _map()
		"garage": _garage()
		_: if not _accident(): _jeu()

func _qual() -> void:
	_button("qual", "جودة: " + game.quality_name()); _button("cap", game.cap_name()); _button("fps", ""); var b = btn.fps
	for i in 3: draw_rect(Rect2(b[0] + Vector2(-13 + i * 10, 11 - i * 8), Vector2(7, 6 + i * 8)), GOLD if game.show_fps else Color(1, 1, 1, 0.55))      # affichage du compteur

## ------------------------------------------------ garage 03
const LIME := Color(0.863, 1.0, 0.439); const NUIT := Color(0.063, 0.102, 0.149)
const COURT := {tmax = "TMAX", s1000 = "S1000RR", vmax = "VMAX", r3 = "R3", r15 = "R15", cuxi = "CUXi"}
var blanc := 0.0
static func court(k: String) -> String: return Auto.COURT.get(k, COURT.get(k, k))
func _lg(t: String, sz: int) -> float: return font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
func _hg_layout() -> void:
	var H: Hangar = game.hangar; var s := size / ech
	if not H.visible and game.warm < 24 or H.visible and H.etat != "choix" and H.ui < 0.5: return      # garage pas encore affiche : les boutons sont la quand meme
	if atl != "": _atl_layout(s); return
	var x := s.x - 34.0; var L: Array = game.gamme(); L.reverse()
	if Auto.premiere() != "" and not (H.ville and game.hawma.actif): btn.cat_moto = [Vector2(s.x / 2 + 62, 112), Vector2(120, 42)]; btn.cat_auto = [Vector2(s.x / 2 - 62, 112), Vector2(120, 42)]
	for k in L: var w := _lg(court(k), 19) + 34.0; btn["m_" + k] = [Vector2(x - w / 2, 48), Vector2(w, 42)]; x -= w + 3.0
	if Gfx.PC: btn.perso = [Vector2(137, s.y - 62), Vector2(206, 60)]
	for i in (0 if Gfx.PC else game.bike.D.paints.size()): btn["c_%d" % i] = [Vector2(62 + i * 48, s.y - 54 if desk else 264.0), 17.0]
	if H.ville: btn.ressort = [Vector2(s.x / 2, s.y - 62), Vector2(330, 74)]
	else: btn.histoire = [Vector2(s.x / 2, s.y - 62), Vector2(330, 74)]; btn.start = [Vector2(s.x / 2 - 262, s.y - 62), Vector2(170, 52)]
	if Partie.existe() and not H.ville: btn.neuve = [Vector2(s.x / 2 + 262, s.y - 62), Vector2(170, 52)]
	x = s.x - 34.0
	for q in ([["rc", 44.0], ["zp", 44.0], ["zm", 44.0], ["rot", 92.0]] if desk else []): btn[q[0]] = [Vector2(x - q[1] / 2, s.y - 54), Vector2(q[1], 42)]; x -= q[1] + 3.0
	var y := 122.0
	for k in (["shoe", "qual", "cap", "cmd", "cred"] if Gfx.PC else ["shoe", "qual", "cap", "cred"]): btn[k] = [Vector2(s.x - 118, y), Vector2(168, 40)]; y += 48.0
	btn.fps = [Vector2(s.x - 226, btn.cap[0].y), Vector2(40, 40)]
func _pil(id: String, t: String, a: float, on := false, sz := 19) -> void:
	if not btn.has(id): return
	var b = btn[id]; var r := Rect2(b[0] - b[1] / 2, b[1]); var ho := r.has_point(get_local_mouse_position() / ech)
	if on: gl(r, r.size.y * 0.5, Verre.CITRON, a)
	elif ho: gl(r, r.size.y * 0.5, Verre.TUILE, a)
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
		var nx := s.x; for k in btn: if k.begins_with("m_"): nx = minf(nx, btn[k][0].x - btn[k][1].x / 2)
		var nz := int(minf(50.0, 50.0 * (nx - 66.0) / maxf(_lg(D.nom, 50), 1.0)))      # le nom ne touche jamais le choix des motos
		text(Vector2(36, 36), "ALGER   /   GARAGE 03", 15, Color(LIME, a), 0, true)
		draw_set_transform_matrix(B0 * Transform2D(Vector2(1, 0), Vector2(-0.18, 1), Vector2(38, 78))); text(Vector2.ZERO, D.nom, nz, Color(1, 1, 1, a), 0, true); draw_set_transform_matrix(B0)
		if atl != "": _atl(a); return
		if B.auto != null: _barre(Vector2(38, 132), "السرعة", D.vmax / 70.0, a); _barre(Vector2(38, 160), "التسارع", D.p / D.m / 190.0, a); _barre(Vector2(38, 188), "الثبات", (D.mu - 0.66) / 0.56, a)
		else: _barre(Vector2(38, 132), "السرعة", D.vmax / 64.0, a); _barre(Vector2(38, 160), "التسارع", D.f / D.m / 11.1, a); _barre(Vector2(38, 188), "الرشاقة", (D.inc - 30.0) / 21.0 * lerpf(1.0, 0.75, (D.m - 165.0) / 223.0), a)
		text(Vector2(38, 218), "السرعة القصوى في اللعبة: %d كم/س" % roundi(D.vmax * 3.6), 17, Color(1, 1, 1, 0.72 * a), 0, true)
		if not btn.has("start") and not btn.has("ressort"): return
		# choix de la moto
		var x0 := s.x; for k in btn: if k.begins_with("m_"): x0 = minf(x0, btn[k][0].x - btn[k][1].x / 2)
		gl(Rect2(x0 - 5, 22, s.x - 29 - x0 + 5, 52), 26, 0, a); for k in btn: if k.begins_with("m_"): _pil(k, court(k.substr(2)), a, k.substr(2) == B.modele)
		if btn.has("cat_moto"): gl(Rect2(s.x / 2 - 127, 86, 254, 52), 26, 0, a); _pil("cat_moto", "موتوات", a, B.auto == null); _pil("cat_auto", "سيارات", a, B.auto != null)
		# couleur
		var P: Array = D.paints; var ci := int(B.teintes.get(B.modele, 0)) % P.size(); if not Gfx.PC: gl(Rect2(34, s.y - 80 if desk else 238.0, P.size() * 48 + 8, 52), 26, 0, a)
		if btn.has("perso"): var z = btn.perso; gl(Rect2(z[0] - z[1] / 2, z[1]), 30, 0, a); _pil("perso", "عدّل %s" % ("السيارة" if B.auto != null else "الموتو"), a, false, 22)
		for i in P.size():
			if not btn.has("c_%d" % i): continue      # la voiture vient de changer, les boutons suivent a l'image d'apres
			var b = btn["c_%d" % i]; if i == ci: draw_circle(b[0], 20.0, Color(LIME, a)); draw_circle(b[0], 17.0, Color(NUIT, a))
			draw_circle(b[0], 14.0, Color(P[i], a) if P.size() > 1 else Color(0.55, 0.57, 0.62, a)); draw_arc(b[0], 14.0, 0, TAU, 40, Color(1, 1, 1, 0.28 * a), 1.2, true)
		# outils de vue
		if desk: var w: float = s.x - 34.0 - (btn.rot[0].x - btn.rot[1].x / 2); gl(Rect2(s.x - 34 - w - 5, s.y - 80, w + 10, 52), 26, 0, a); _pil("rot", "دوران", a, H.auto); _pil("zm", "−", a, false, 26); _pil("zp", "+", a, false, 26); _pil("rc", "", a); draw_arc(btn.rc[0], 7.0, 0, TAU, 28, Color(1, 1, 1, a), 2.0, true)
		# reglages
		for k in ["shoe", "time", "rain", "qual", "cap", "cmd", "cred", "fps"]: if btn.has(k): var b = btn[k]; gl(Rect2(b[0] - b[1] / 2, b[1]), 20, 0, a)
		_pil("shoe", "الحذاء: " + {tn = "TN", nike = "Blazer"}[B.chaussure], a, false, 17); _pil("time", game.time_name(), a, false, 17); _pil("rain", "مطر: " + game.meteo.nom(), a, false, 17); _pil("qual", "جودة: " + game.quality_name(), a, false, 17); _pil("cap", game.cap_name(), a, false, 17); _pil("cmd", "المانيطة", a, false, 17); _pil("cred", "المصادر", a, cred, 17); _pil("fps", "", a)
		var f = btn.fps; for i in 3: draw_rect(Rect2(f[0] + Vector2(-11 + i * 8, 8 - i * 6), Vector2(5, 5 + i * 6)), Color(LIME if game.show_fps else Color(1, 1, 1, 0.55), a))
		# depart
		if btn.has("ressort"):
			var z = btn.ressort; gl(Rect2(z[0] - z[1] / 2, z[1]), 37, Verre.CITRON, a); text(z[0], "اخرج للمدينة", 30, Color(NUIT, a), 1, false); text(Vector2(s.x / 2, s.y - 14), "اسحب للتدوير   العجلة: تقريب   الأسهم: تغيير المركبة", 14, Color(1, 1, 1, 0.6 * a)); if cred: cred = false
			return
		var st = btn.histoire; var r := Rect2(st[0] - st[1] / 2, st[1]); var ho := r.has_point(get_local_mouse_position() / ech); gl(r.grow(2.0 if ho else 0.0), 38, Verre.CITRON, a); text(st[0] - Vector2(0, 9), "ولد الحومة", 32, Color(NUIT, a), 1, false); text(st[0] + Vector2(0, 21), "كمّل القصة" if btn.has("neuve") else "ابدا القصة", 16, Color(NUIT, 0.8 * a), 1, false)
		for k in ["start", "neuve"]: if btn.has(k): var q = btn[k]; gl(Rect2(q[0] - q[1] / 2, q[1]), 26, 0, a); _pil(k, "تجوال حر" if k == "start" else ("متأكد؟ اضغط ثاني" if sur_t > 0.0 else "لعبة جديدة"), a, k == "neuve" and sur_t > 0.0, 18)
		if game.best > 0: text(Vector2(s.x / 2, s.y - 118), "أفضل رصيد: %d دج" % game.best, 18, Color(1, 1, 1, 0.8 * a))
		text(Vector2(s.x / 2, s.y - 14), "اسحب للتدوير   العجلة: تقريب   الأسهم: تغيير المركبة" if desk else "اسحب بصبعك باش تدور الطوموبيل" if game.bike.auto != null else "اسحب بصبعك باش تدور الموتو", 14, Color(1, 1, 1, 0.6 * a))
		if cred:
			var c := Rect2(34, maxf(8.0, s.y - 546), minf(840.0, s.x - 68), 442); panel(c, Color(INK, 0.94), 30)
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

## (l'affichage en conduite est plus bas : _jeu)

## atelier : diagnostic, prix, reparation piece par piece
func _garage() -> void:
	var D: Degats = game.bike.deg; var L := D.liste(); var w := 470.0; var r := Rect2(size.x - 24 - w, 20, w, size.y - 40); gl(r, 36.0); var pg: int = game.atelier.page
	text(Vector2(r.end.x - 20, 50), "الورشة", 34, Color.WHITE, 2, false); text(Vector2(r.position.x + 20, 50), "%d دج" % game.money, 27, ARGENT, 0, false); text(Vector2(r.end.x - 20, 88), game.bike.D.nom + ("   سليمة" if L.is_empty() and not D.usee() else "   خدوش فقط" if L.is_empty() else ""), 22, Color(1, 1, 1, 0.8), 2, false)
	for i in mini(7, L.size() - pg * 7):
		var z: String = L[pg * 7 + i]; var b = btn["rep_%d" % i]; var q := Rect2(b[0] - b[1] / 2, b[1]); var a := D.g(z); var c := Color(1, 0.36, 0.26) if a >= 0.9 else Color(1, 0.66, 0.25) if a >= 0.4 else Color(0.95, 0.88, 0.45); gl(q, 22.0, Verre.TUILE)
		text(Vector2(q.end.x - 14, q.position.y + 22), D.nom(z), 23, Color.WHITE, 2, false); text(Vector2(q.get_center().x - 12, q.position.y + 22), "مكسور" if a >= 1.0 else "ضرر %d%%" % roundi(a * 100.0), 19, c, 1, false); text(Vector2(q.position.x + 14, q.position.y + 22), "%d دج" % D.prix(z), 22, ARGENT if game.money >= D.prix(z) else Color(1, 1, 1, 0.35), 0, false)
	if btn.has("suite"): _button("suite", "بقية القطع")
	_button("tout", "غسيل السيارة   60 دج" if L.is_empty() and not D.usee() and game.bike.auto != null and game.bike.auto.sale() > 0.2 else "إصلاح الكل   %d دج" % (D.total() + (60 if L.is_empty() and D.usee() else 0)), true); _button("polir", "تلميع %d" % (Atelier.PEINTURE / 2)); _button("peindre", "طلاء %d" % Atelier.PEINTURE); _button("secours", "للسير مجانا"); _button("sortir", "خروج")
	if msg_t > 0.0: var w2 := _lg(msg, 24) + 48.0; gl(Rect2((size.x - 494.0) * 0.5 - w2 * 0.5, 30, w2, 50), 25.0); text(Vector2((size.x - 494.0) * 0.5, 55), msg, 24, msg_c.lerp(Color.WHITE, 0.25), 1, false)
## etat de la moto pendant la conduite : seulement les pannes qui comptent

## radars et barrages sur la mini-carte, bandeau de poursuite
func _garde(mc: Vector2, mr: float, sc: float, R: Transform2D, o: Vector2) -> void:
	var G: Garde = game.garde
	for l in game.atelier.lieux:      # ateliers : pastille bleue
		var q: Vector2 = R * ((Vector2(l.pos.x, l.pos.z) - o) * sc); if q.length() < mr - 8: _pastille(mc + q, C_ATE, 5.0 * u)
	if game.hawma.marques.libre():      # missions proposees : la suite de l'histoire reste visible au bord, les autres seulement de pres
		for z in game.hawma.marques.L:
			var q: Vector2 = R * ((Vector2(z.l.pos.x, z.l.pos.z) - o) * sc); if z.g != "p" and q.length() > mr - 9: continue
			_carre(mc + q.limit_length(mr - 9), LIME if z.g == "p" else C_MIS, 7.0 * u)
	for z in game.hawma.act.pts: if not z.fait: var q: Vector2 = R * ((Vector2(z.l.pos.x, z.l.pos.z) - o) * sc); _carre(mc + q.limit_length(mr - 9), LIME, 7.0 * u)      # tournee : toutes les adresses qui restent
	for z in game.hawma.act.ms: var q: Vector2 = R * ((Vector2(z.b.position.x, z.b.position.z) - o) * sc); _pastille(mc + q.limit_length(mr - 9), LIME if game.hawma.act.S.size() > 0 and game.hawma.act.S[0] == "roule" else ALERTE, 5.5 * u)
	for z in game.atelier.pompes: var q: Vector2 = R * ((Vector2(z.x, z.z) - o) * sc); if q.length() < mr - 8: _pastille(mc + q, CARB, 4.5 * u)
	if game.repaire != null: var q: Vector2 = R * ((Vector2(game.repaire.devant.x, game.repaire.devant.z) - o) * sc); if q.length() < mr - 10: _garage_i(mc + q, 7.5 * u)
	for r in G.radars:
		var q: Vector2 = R * ((Vector2(r.pos.x, r.pos.z) - o) * sc); if q.length() < mr - 8: draw_circle(mc + q, 7.5, INK); draw_circle(mc + q, 6.0, Color(0.95, 0.95, 0.93)); draw_arc(mc + q, 5.2, 0, TAU, 18, Color(0.85, 0.05, 0.05), 2.4, true)
## ---- grande carte : le plan complet, un appui sur un quartier y conduit
var zm := 0.4
func _uvp(w: Vector2) -> Vector2: return Vector2((w.x - Carte.X0) / (Carte.X1 - Carte.X0), (w.y - Carte.Z0) / (Carte.Z1 - Carte.Z0))
## vue : toute la ville au zoom 1, une rue lisible au zoom 9 ; la molette, les fleches ou deux doigts la deplacent
var mz := 3.0; var mc_ := Vector2.ZERO; var glisse := -1.0
var pv: PlanVue      # PC : carte en relief
var fk := 1.0; var fv := 1.0      # fiche du lieu : 1 entiere, 0 reduite a une ligne pendant qu'on deplace la carte
func ouvre_carte() -> void:
	fv = 1.0; fk = 1.0; mz = 3.2; mc_ = Vector2(game.bike.position.x, game.bike.position.z); filtre = "t"; choisi = {}; if pv != null: pv.ouvre()
	if game.gps != null: choisi = {d = game.gps, genre = "الطريق اللي راك فيها", m = _longueur(game.gps.pos)}
	elif game.target != null: choisi = {d = {name = game.target.name, pos = game.target.pos, quarter = ""}, genre = "المهمة" if game.hawma.actif else "التوصيلة", m = _longueur(game.target.pos)}
func _km() -> float: return minf(size.x / (Carte.X1 - Carte.X0), size.y / (Carte.Z1 - Carte.Z0)) * mz
const MARGE := [60.0, 110.0, 130.0, 210.0]      # gauche, haut, droite, bas
func _vue() -> Rect2:
	var e := size / maxf(_km(), 0.0001); var a := Vector2(Carte.X0, Carte.Z0); var b := Vector2(Carte.X1, Carte.Z1); var c := mc_
	for i in 2: c[i] = (a[i] + b[i]) * 0.5 if e[i] >= b[i] - a[i] else clampf(c[i], a[i] + e[i] * 0.5 - MARGE[i] * u / _km(), b[i] - e[i] * 0.5 + MARGE[i + 2] * u / _km())      # le bord de la ville sort de sous les boutons et la fiche
	mc_ = c; return Rect2(c - e * 0.5, e)
func _map_rect() -> Rect2: return Rect2(Vector2.ZERO, size)
func _on_map(p: Vector3) -> Vector2: return pv.ecran(p) if pv != null else (Vector2(p.x, p.z) - _vue().position) * _km()
func zoom_carte(f: float, p: Vector2) -> void:
	if pv != null: pv.zoom(f, p); return
	fv = 0.0; var w := _vue().position + p / _km(); mz = clampf(mz * f, 1.0, 11.0); mc_ = w - (p - size * 0.5) / _km(); _vue()
func pan_carte(d: Vector2, p := Vector2.INF) -> void:
	if pv != null and p == Vector2.INF: pv.pousse(d); return
	if pv != null: pv.glisse(d, p); return
	fv = 0.0; mc_ -= d / _km(); _vue()
## repere du garage : carre citron et porte a lames
func _garage_i(p: Vector2, r: float) -> void:
	var q := Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0); panel(q.grow(2.0), NUIT, int(r * 0.55)); panel(q, LIME, int(r * 0.45)); var k := r * 0.60
	cv.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -k * 1.25), p + Vector2(k * 1.25, -k * 0.35), p + Vector2(k * 1.25, k * 1.05), p + Vector2(-k * 1.25, k * 1.05), p + Vector2(-k * 1.25, -k * 0.35)]), NUIT); for i in 3: cv.draw_rect(Rect2(p + Vector2(-k * 0.75, -k * 0.10 + i * k * 0.36), Vector2(k * 1.5, k * 0.20)), LIME)
func _tap_map(p: Vector2) -> void:
	if pv != null:
		var t := pv.touche(p - position); if not t.is_empty(): choisit(t.d, t.ge)
		return
	p -= position; var b = null; var bd := 28.0 * u; var ge := ""
	if game.hawma.marques.libre() and filtre in ["t", "m"]: for q in game.hawma.marques.L: var d := _on_map(q.l.pos).distance_to(p); if d < bd: bd = d; b = {name = "تحديات الساحة" if q.g == "d" else Contenu.mission(q.ids[0]).t, pos = q.l.pos, quarter = ""}; ge = "مهمة   ·   " + Marques.NOM[q.g]
	if b == null:
		bd = 30.0 * u
		if filtre == "t": for q in game.city.places: var d := _on_map(q.pos).distance_to(p) * (0.7 if q.main else 1.0); if d < bd and (q.main or _km() > 0.26): bd = d; b = q; ge = str(q.get("quarter", "")) if not q.main else str(q.get("fr", "حي")); if ge == "": ge = "عنوان"
		if filtre in ["t", "e"]: for z in game.atelier.pompes: var d := _on_map(z).distance_to(p); if d < bd: bd = d; b = {name = "محطة البنزين", pos = z, quarter = ""}; ge = "بنزين"
		if filtre in ["t", "w"]: for l in game.atelier.lieux: var d := _on_map(l.pos).distance_to(p); if d < bd: bd = d; b = {name = "ورشة الدراجات", pos = l.pos, quarter = ""}; ge = "ورشة"
		if game.repaire != null and filtre in ["t", "w"] and _on_map(game.repaire.devant).distance_to(p) < 34.0 * u: b = game.repaire.lieu(); ge = "القراج: بدّل وعدّل"
	if b != null: choisit(b, ge)
func _fond(v: Rect2) -> void:
	var c := Rect2(Carte.X0, Carte.Z0, Carte.X1 - Carte.X0, Carte.Z1 - Carte.Z0); var i := v.intersection(c); var e := plan.get_size() / c.size
	cv.draw_texture_rect_region(plan, Rect2((i.position - v.position) * _km(), i.size * _km()), Rect2((i.position - c.position) * e, i.size * e), Color(1.12, 1.12, 1.12))
func _noms_rues(v: Rect2) -> void:
	for q in Centre.RUES:
		var m: int = q.p.size() / 2; var a: Vector2 = q.p[m - 1]; var b: Vector2 = q.p[m]; var c := ((a + b) * 0.5 - v.position) * _km(); var an := (b - a).angle()
		if absf(an) > PI / 2.0: an -= PI * signf(an)
		cv.draw_set_transform(c, an); _nom(Vector2(0, -9 * u), q.n, roundi(13 * u), Color(1, 1, 1, 0.92)); cv.draw_set_transform(Vector2.ZERO, 0.0)
func _adresses(v: Rect2) -> void:
	var su = null; var sd := 16.0; var ms := get_local_mouse_position(); var g := v.grow(20.0)
	for q in game.city.places:
		if q.main or not g.has_point(Vector2(q.pos.x, q.pos.z)): continue
		var p := _on_map(q.pos); cv.draw_circle(p, 4.2 * u, Color(0.035, 0.094, 0.149, 0.9)); cv.draw_circle(p, 2.8 * u, Color(0.55, 0.80, 1.0)); var d := p.distance_to(ms); if d < sd: sd = d; su = q
		if _km() > 0.95: _nom(p + Vector2(0, -12 * u), q.name, roundi(13 * u), Color(0.80, 0.91, 1.0))
	if su != null and _km() <= 0.95: _nom(_on_map(su.pos) + Vector2(0, -16 * u), su.name, roundi(17 * u), Color.WHITE)
func _pastille(p: Vector2, c: Color, r: float) -> void: cv.draw_circle(p, r + 2.0, NUIT, true, -1.0, true); cv.draw_circle(p, r, c, true, -1.0, true)
## campagne : niveau, titre, jauge de carburant, raccourcis

## ------------------------------------------------ verre : pause, carte, conduite
const TITRE := Color(1.0, 0.878, 0.639); const ARGENT := Color(1.0, 0.812, 0.478); const CIEL := Color(0.561, 0.776, 1.0); const ALERTE := Color(1.0, 0.62, 0.53); const CARB := Color(1.0, 0.741, 0.259)
var u := 1.0; var vr: Verre; var sous: Control; var cv: CanvasItem = self; var dec := Vector2.ZERO
var mt := 0.0; var m_av := ""; var m_la := ""; var pouce := {}
func gl(r: Rect2, ray: float, st := Verre.VERRE, a := 1.0) -> void: vr.pose(Rect2(r.position * ech, r.size * ech), ray * ech, st, a)
func _re(id: String) -> Rect2: var b = btn[id]; var z: Vector2 = b[1] if b[1] is Vector2 else Vector2.ONE * b[1] * 2.0; var r := Rect2(b[0] - z * 0.5 + dec, z); return r.grow(-minf(z.y * 0.04, 4.0)) if held(id) else r
func _sur(id: String) -> bool: return desk and mode != "play" and _re(id).has_point(get_local_mouse_position() / ech)
func ic(n: String, p: Vector2, t: float, c := Color.WHITE) -> void: Verre.icone(cv, n, p, t, c)
## bouton entier : surface, puis un voile clair sous la souris ou le doigt
func _bt(id: String, ray: float, st := Verre.TUILE, a := 1.0) -> Rect2:
	var r := _re(id); gl(r, ray, st, a); if (held(id) or _sur(id)) and st != Verre.CITRON and st != Verre.BLANC: gl(r, ray, Verre.TUILE, a)
	return r
func _barre_v(r: Rect2, v: float, c: Color, a := 1.0) -> void:
	var k := int(ceilf(r.size.y * 0.5)); panel(r, Color(1, 1, 1, 0.23 * a), k); if v > 0.01: panel(Rect2(r.position, Vector2(maxf(r.size.y, r.size.x * clampf(v, 0.0, 1.0)), r.size.y)), Color(c, a), k)
func _trait(x: float, y: float, h: float, a := 1.0) -> void: cv.draw_rect(Rect2(x - 0.5, y - h * 0.5, 1.0, h), Color(1, 1, 1, 0.26 * a))
func _plein_k() -> float: return clampf(game.hawma.P.d.essence.get(game.bike.modele, 0.0) / Partie.RESERVOIR[game.bike.modele], 0.0, 1.0) if game.hawma.actif else clampf(game.atelier.niveau(), 0.0, 1.0) if Gfx.PC else -1.0
func _heure_i(p: Vector2, t: float) -> void:
	var T: Temps = game.temps; var el := T.el; ic("lune" if el < -4.0 else "soleil" if el > 12.0 else "couchant", p, t, Color(0.80, 0.87, 1.0) if el < -4.0 else CARB)
## le segment choisi glisse jusqu'a sa place, avec un leger depassement
func _glisse_vers(k: String, v: float) -> float:
	if not pouce.has(k): pouce[k] = [v, 0.0]
	var q: Array = pouce[k]; var dt := minf(get_process_delta_time(), 0.033); q[1] += ((v - q[0]) * 420.0 - q[1] * 30.0) * dt; q[0] += q[1] * dt; return q[0]
func _segments(k: String, L: Array, i: int, t: Rect2, a: float) -> void:
	gl(t, t.size.y * 0.5, Verre.TUILE, a); var n := L.size(); var w := (t.size.x - 6.0 * u) / n; var z := _glisse_vers(k, float(i)); gl(Rect2(t.position.x + 3.0 * u + (n - 1 - z) * w, t.position.y + 3.0 * u, w, t.size.y - 6.0 * u), t.size.y * 0.5 - 3.0 * u, Verre.BLANC, a)
	for j in n: text(Vector2(t.position.x + 3.0 * u + (n - 0.5 - j) * w, t.get_center().y), L[j], roundi(16 * u), Color(NUIT if absf(z - j) < 0.5 else Color.WHITE, a), 1, false)

func _pause_h() -> Array:      # ligne en plus : abandon de la mission (campagne)
	if game.hawma.actif: return [] if game.hawma.M.is_empty() else ["abandon"]
	return []
func _groupes() -> Array: return [["q", "الجودة", ["خفيفة", "متوسطة", "عالية", "قصوى"], game.quality], ["f", "الصور في الثانية", ["60", "90", "120", "بلا حد"], game.cap_i], ["v", "قطرات الماء على الكاسك", ["كاملة", "خفيفة", "بدون"], game.meteo.visiere]] + ([["r", "مرايات السيارة", ["مطفية", "مشعولة"], Miroirs.ACTIF]] if Gfx.PC else [])
func _ht() -> float: return 368.0 + 90.0 * (_groupes().size() - 3)
func _pause_n() -> int: return (1 if not _pause_h().is_empty() else 0) + (1 if Gfx.PC else 0)      # lignes ajoutees au panneau de droite
func _pause_layout() -> void:
	var W := size.x / u; var H := size.y / u; var S := _pause_h(); var x := W - 350.0; var h := 370.0 + 68.0 * _pause_n(); var y := (H - h) * 0.5 + 102.0
	_bu("resume", Rect2(x, y, 302, 68)); y += 82.0; _bu("map", Rect2(x + 157, y, 145, 96)); _bu("tow", Rect2(x, y, 145, 96)); y += 110.0
	if S.size() == 1: _bu(S[0], Rect2(x, y, 302, 54)); y += 68.0
	elif S.size() == 2: _bu(S[0], Rect2(x + 157, y, 145, 54)); _bu(S[1], Rect2(x, y, 145, 54)); y += 68.0
	if Gfx.PC: _bu("cmd", Rect2(x, y, 302, 54)); y += 68.0
	_bu("menu", Rect2(x, y, 302, 54)); x = 48.0; y = (H - _ht()) * 0.5 + 22.0
	for g in _groupes():
		y += 27.0; var n: int = g[2].size(); var w := 296.0 / n
		for j in n: _bu(g[0] + str(j), Rect2(x + 3.0 + (n - 1 - j) * w, y, w, 48))
		y += 63.0
	_bu("fps", Rect2(x, y, 302, 54))
func _pause() -> void:
	var a := smoothstep(0.0, 0.24, mt); var g := (1.0 - a) * (1.0 - a) * 46.0 * u; var S := _pause_h()
	# pilule du haut : heure, argent, essence
	var E := []; if game.temps != null: E.append(["h", game.temps.texte()])
	E.append(["d", "%d دج" % game.money]); var ke := _plein_k(); if ke >= 0.0: E.append(["e", ""])
	var w := 40.0 * u; for q in E: w += (_lg(q[1], roundi(17 * u)) + (28.0 * u if q[0] == "h" else 0.0)) if q[0] != "e" else 99.0 * u
	w += 33.0 * u * (E.size() - 1); var x := size.x * 0.5 + w * 0.5 - 20.0 * u; var y := 44.0 * u - g * 0.6; gl(Rect2(size.x * 0.5 - w * 0.5, y - 24.0 * u, w, 48.0 * u), 24.0 * u, 0, a)
	for i in E.size():
		var q: Array = E[i]
		if q[0] == "h": _heure_i(Vector2(x - 10.0 * u, y), 20.0 * u); x -= 28.0 * u
		if q[0] == "e": ic("essence", Vector2(x - 9.0 * u, y), 18.0 * u); _barre_v(Rect2(x - 99.0 * u, y - 4.0 * u, 72.0 * u, 8.0 * u), ke, CARB if ke > 0.15 else ALERTE, a)
		else: text(Vector2(x, y), q[1], roundi(17 * u), Color(1, 1, 1, a), 2, false); x -= _lg(q[1], roundi(17 * u))
		if i < E.size() - 1: _trait(x - 16.5 * u, y, 20.0 * u, a); x -= 33.0 * u
	# panneau de droite
	dec = Vector2(g, 0); var R := _re("resume"); var hp := (370.0 + 68.0 * _pause_n()) * u; var P := Rect2(R.position.x - 22.0 * u, size.y * 0.5 - hp * 0.5, 346.0 * u, hp); gl(P, 38.0 * u, 0, a)
	text(Vector2(P.end.x - 30.0 * u, P.position.y + 43.0 * u), "استراحة", roundi(36 * u), Color(1, 1, 1, a), 2, false); if game.zone != null: text(Vector2(P.end.x - 30.0 * u, P.position.y + 75.0 * u), game.zone.name, roundi(16 * u), Color(1, 1, 1, 0.82 * a), 2, false)
	R = _bt("resume", 34.0 * u, Verre.CITRON, a); var lt := _lg("تابع", roundi(25 * u)); text(R.get_center() + Vector2(-17.0 * u, 0), "تابع", roundi(25 * u), Color(NUIT, a), 1, false); ic("joue", R.get_center() + Vector2(lt * 0.5 + 6.0 * u, 0), 22.0 * u, Color(NUIT, a))
	for q in [["map", "carte", "الخريطة", Color(0.863, 1.0, 0.439)], ["tow", "depanne", "القاطرة", Color(0.424, 0.706, 1.0)]]:
		R = _bt(q[0], 26.0 * u, Verre.TUILE, a); ic(q[1], Vector2(R.end.x - 29.0 * u, R.position.y + 27.0 * u), 27.0 * u, Color(q[3], a)); text(Vector2(R.end.x - 16.0 * u, R.end.y - 25.0 * u), q[2], roundi(18 * u), Color(1, 1, 1, a), 2, false)
		if q[0] == "tow": text(Vector2(R.position.x + 16.0 * u, R.position.y + 27.0 * u), "%d دج" % mini(game.money, Atelier.REMORQUE), roundi(15 * u), Color(ARGENT, a), 0, false)
	if btn.has("abandon"): R = _bt("abandon", 27.0 * u, Verre.TUILE, a); ic("stop", Vector2(R.end.x - 30.0 * u, R.get_center().y), 20.0 * u, Color(ALERTE, a)); text(Vector2(R.end.x - 50.0 * u, R.get_center().y), _coupe("حبّس المهمة: " + game.hawma.M.t, roundi(17 * u), 234.0 * u), roundi(17 * u), Color(ALERTE, a), 2, false)
	if btn.has("time"): R = _bt("time", 27.0 * u, Verre.TUILE, a); text(R.get_center(), game.time_name(), roundi(17 * u), Color(1, 1, 1, a), 1, false); R = _bt("rain", 27.0 * u, Verre.TUILE, a); text(R.get_center(), "مطر: " + game.meteo.nom(), roundi(17 * u), Color(1, 1, 1, a), 1, false)
	if btn.has("cmd"): R = _bt("cmd", 27.0 * u, Verre.TUILE, a); text(R.get_center(), "إعدادات المانيطة", roundi(18 * u), Color(1, 1, 1, a), 1, false)
	R = _bt("menu", 27.0 * u, Verre.TUILE, a); lt = _lg("القائمة الرئيسية", roundi(18 * u)); text(R.get_center() + Vector2(-15.0 * u, 0), "القائمة الرئيسية", roundi(18 * u), Color(1, 1, 1, a), 1, false); ic("maison", R.get_center() + Vector2(lt * 0.5 + 7.0 * u, 0), 20.0 * u, Color(1, 1, 1, a))
	# panneau de gauche : reglages
	dec = Vector2(-g, 0); var x0 := 48.0 * u - g; P = Rect2(x0 - 22.0 * u, size.y * 0.5 - _ht() * 0.5 * u, 346.0 * u, _ht() * u); gl(P, 38.0 * u, 0, a)
	for q in _groupes():
		var b = btn[q[0] + "0"]; var t := Rect2(x0, b[0].y - 24.0 * u, 302.0 * u, 48.0 * u); text(Vector2(t.end.x - 8.0 * u, t.position.y - 16.0 * u), q[1], roundi(16 * u), Color(1, 1, 1, 0.88 * a), 2, false); _segments(q[0], q[2], q[3], t, a)
	R = _bt("fps", 27.0 * u, Verre.TUILE, a); text(Vector2(R.end.x - 20.0 * u, R.get_center().y), "عدّاد الصور في الثانية", roundi(17 * u), Color(1, 1, 1, a), 2, false)
	var z := _glisse_vers("fps", 0.0 if game.show_fps else 1.0); var rl := Rect2(R.position.x + 8.0 * u, R.get_center().y - 19.0 * u, 62.0 * u, 38.0 * u); panel(rl, Color(Color(1, 1, 1, 0.22).lerp(LIME, clampf(1.0 - z, 0.0, 1.0)), (0.22 + 0.78 * clampf(1.0 - z, 0.0, 1.0)) * a), int(19 * u)); cv.draw_circle(Vector2(rl.position.x + (19.0 + 24.0 * z) * u, rl.get_center().y), 16.0 * u, Color(1, 1, 1, a), true, -1.0, true); dec = Vector2.ZERO
func _coupe(t: String, sz: int, w: float) -> String:
	if _lg(t, sz) <= w: return t
	while t.length() > 2 and _lg(t + "…", sz) > w: t = t.left(t.length() - 1)
	return t + "…"

## ---- preparation au garage : familles de pieces, puis les choix en vignettes
var atl := ""; var atl_t := 0.0; var _vj := {}
func _cats() -> Array: return Perso.categories(game.bike)
func _atl_n() -> int:
	for q in _cats(): if q[0] == atl: return q[2]
	return 0
func _rond_() -> bool: return atl in ["c", "jc", "e"]
func _atl_layout(s: Vector2) -> void:
	var C := _cats(); if C.filter(func(q): return q[0] == atl).is_empty(): atl = C[0][0]
	var w := 5.0 * (C.size() - 1); for q in C: w += _lg(q[1], 19) + 34.0
	var x := s.x * 0.5 + w * 0.5; for q in C: var l := _lg(q[1], 19) + 34.0; btn["pk:" + str(q[0])] = [Vector2(x - l * 0.5, s.y - 168), Vector2(l, 42)]; x -= l + 5.0
	var n := _atl_n(); var pas := minf(54.0 if _rond_() else 146.0, (s.x - 120.0) / maxi(n, 1)); x = s.x * 0.5 + pas * (n - 1) * 0.5
	for i in n: btn["pv:%d" % i] = [Vector2(x - i * pas, s.y - 84), Vector2(pas - 6.0, 52.0) if _rond_() else Vector2(pas - 10.0, 98.0)]
	btn.pfin = [Vector2(s.x - 124, 52), Vector2(180, 52)]
func _atl(a: float) -> void:
	var s := size / ech; var B: Bike = game.bike; var n := _atl_n(); var v := Perso.valeur(B, atl); atl_t += minf(get_process_delta_time(), 0.05); if not btn.has("pfin") or not btn.has("pv:%d" % (n - 1)): return
	gl(Rect2(34, s.y - 200, s.x - 68, 182), 34, 0, a); for q in _cats(): _pil("pk:" + str(q[0]), q[1], a, q[0] == atl)
	var nm := ""; for q in _cats(): if q[0] == atl: nm = q[1]
	text(Vector2(38, 132), nm, 20, Color(1, 1, 1, 0.75 * a), 0, true); if Perso.nom_de(B, atl, v) != "": text(Vector2(38, 164), Perso.nom_de(B, atl, v), 30, Color(LIME, a), 0, true)
	var P := Perso.palette(B.D); var so := get_local_mouse_position() / ech
	for i in n:
		var b = btn["pv:%d" % i]; var c: Vector2 = b[0]; var r := Rect2(c - b[1] * 0.5, b[1]); var on := i == v; var ho := r.has_point(so)
		if _rond_():
			var k: Color = P[i] if atl == "c" else Perso.ETRIERS[i][1] if atl == "e" else (Color(0.55, 0.57, 0.62) if B.auto == null and i == 0 else Perso.COUL_J[i if B.auto != null else i - 1][1]); var R := minf(19.0, b[1].x * 0.42)
			if on: draw_circle(c, R + 6.0, Color(LIME, a), true, -1.0, true); draw_circle(c, R + 3.0, Color(NUIT, a), true, -1.0, true)
			elif ho: draw_circle(c, R + 4.0, Color(1, 1, 1, 0.25 * a), true, -1.0, true)
			draw_circle(c, R, Color(k, a), true, -1.0, true); draw_circle(c + Vector2(-R * 0.30, -R * 0.38), R * 0.30, Color(1, 1, 1, 0.22 * a), true, -1.0, true); draw_arc(c, R, 0, TAU, 44, Color(1, 1, 1, 0.30 * a), 1.2, true); continue
		gl(r, 22, Verre.CITRON if on else Verre.TUILE, a); if ho and not on: gl(r, 22, Verre.TUILE, a)
		var nc := Color(NUIT if on else Color.WHITE, a); var nt := Perso.nom_de(B, atl, i); var sz := 17; while sz > 12 and _lg(nt, sz) > b[1].x - 14.0: sz -= 1
		text(Vector2(c.x, r.end.y - 17.0), nt, sz, nc, 1, false); _vignette(atl, i, Vector2(c.x, r.position.y + 38.0), 29.0, nc, B, P)
	var f = btn.pfin; gl(Rect2(f[0] - f[1] * 0.5, f[1]), 26, Verre.CITRON, a); text(f[0], "خلاص", 23, Color(NUIT, a), 1, false)
func _vignette(q: String, i: int, c: Vector2, r: float, k: Color, B: Bike, P: Array) -> void:
	match q:
		"j":
			if i == 0: draw_arc(c, r * 0.86, 0, TAU, 44, k, 2.4, true); draw_arc(c, r * 0.24, 0, TAU, 24, k, 2.4, true); return
			var n: String = Perso.JANTES[i][0]; if not _vj.has(n): _vj[n] = load("res://assets/jante_%s.png" % n) if ResourceLoader.exists("res://assets/jante_%s.png" % n) else null
			if _vj[n] != null: cv.draw_texture_rect(_vj[n], Rect2(c - Vector2(r, r) * 1.08, Vector2(r, r) * 2.16), false, Color(1, 1, 1, k.a))
		"f":
			var b: Color = P[int(B.teintes.get(B.modele, 0)) % P.size()]; draw_circle(c, r * 0.86, Color(b, k.a), true, -1.0, true); var z: int = i if B.auto != null else [0, 2][i]
			if z == 1: for j in 26: var an := j * 2.4; var d := r * 0.80 * sqrt((j + 0.5) / 26.0); draw_circle(c + Vector2(cos(an), sin(an)) * d, 1.1, Color(1, 1, 1, 0.65 * k.a))
			if z == 3: draw_arc(c, r * 0.66, -2.6, -0.5, 24, Color(0.75, 0.55, 1.0, 0.75 * k.a), 5.0, true); draw_arc(c, r * 0.44, 0.4, 2.2, 20, Color(0.45, 0.95, 0.85, 0.55 * k.a), 4.0, true)
			if z == 2: draw_circle(c + Vector2(-r * 0.2, -r * 0.26), r * 0.46, Color(1, 1, 1, 0.10 * k.a), true, -1.0, true)
			else: draw_circle(c + Vector2(-r * 0.28, -r * 0.34), r * 0.20, Color(1, 1, 1, 0.85 * k.a), true, -1.0, true)
			draw_arc(c, r * 0.86, 0, TAU, 44, Color(k, 0.45 * k.a), 1.3, true)
		"v":
			var t: float = Perso.VITRES[i][1]; var q_ := PackedVector2Array([c + Vector2(-r * 1.25, r * 0.55), c + Vector2(-r * 0.70, -r * 0.55), c + Vector2(r * 0.75, -r * 0.55), c + Vector2(r * 1.25, r * 0.55)]); draw_colored_polygon(q_, Color(Color(0.62, 0.78, 0.90).lerp(Color(0.02, 0.022, 0.026), pow(t, 0.7)), k.a)); q_.append(q_[0]); draw_polyline(q_, k, 2.0, true); draw_line(c + Vector2(-r * 0.55, r * 0.25), c + Vector2(-r * 0.10, -r * 0.35), Color(1, 1, 1, 0.35 * k.a), 3.0, true)
		"p":
			var L: Array = [[[0.0, 0.50, Color(0.62, 0.63, 0.65)]], [[-0.52, 0.46, Color(0.93, 0.94, 0.96)], [0.52, 0.46, Color(0.93, 0.94, 0.96)]], [[0.0, 0.66, Color(0.42, 0.45, 0.92)]], [[0.0, 0.66, Color(0.16, 0.165, 0.18)]], [[0.0, 0.84, Color(0.06, 0.06, 0.065)]]][i]
			for z in L: var o := c + Vector2(z[0] * r, 0); draw_circle(o, r * float(z[1]), Color(z[2], k.a), true, -1.0, true); draw_circle(o, r * float(z[1]) * 0.78, Color(0.012, 0.013, 0.016, k.a), true, -1.0, true); draw_arc(o, r * float(z[1]), 0, TAU, 40, Color(1, 1, 1, 0.45 * k.a), 1.4, true); if i == 2: draw_arc(o, r * 0.60, -2.4, -0.4, 20, Color(0.85, 0.50, 0.85, k.a), 4.0, true); draw_arc(o, r * 0.60, 0.5, 2.3, 20, Color(0.95, 0.72, 0.35, k.a), 4.0, true)
		"h":
			var d: float = [-7.0, -1.0, 4.0][i]; for x in [-0.95, 0.95]: draw_arc(c + Vector2(x * r, r * 0.42), r * 0.36, 0, TAU, 30, k, 3.0, true)
			var y := c.y + d; draw_polyline(PackedVector2Array([Vector2(c.x - r * 1.75, y + 6), Vector2(c.x - r * 1.60, y - 4), Vector2(c.x - r * 0.85, y - 7), Vector2(c.x - r * 0.35, y - 20), Vector2(c.x + r * 0.75, y - 20), Vector2(c.x + r * 1.35, y - 6), Vector2(c.x + r * 1.72, y - 3), Vector2(c.x + r * 1.75, y + 6)]), k, 2.4, true); draw_line(c + Vector2(-r * 1.8, r * 0.82), c + Vector2(r * 1.8, r * 0.82), Color(k, 0.45 * k.a), 1.6, true)

## ---- boutons de la manette : une ligne par action, un appui puis le nouveau bouton
var cmd := false; var attente := ""; var attente_t := 0.0; var cmd_t := 0.0
func ouvre_cmd() -> void: cmd = true; attente = ""; cmd_t = 0.0; layout()
func prend_bouton(c: int) -> void: Commandes.met(attente, c); attente = ""; game._save()
func action_cmd(id: String) -> void:
	if id == "k_fin": cmd = false; attente = ""; layout()
	elif id == "k_stop": attente = ""
	elif id == "k_orig": Commandes.C = {}; attente = ""; game._save()
	elif id == "k_fil": game.fil = not game.fil; game._draw_route(); game._save()
	elif id.begins_with("k:"): var z := id.substr(2); attente = "" if attente == z else z; attente_t = 0.0
func _cmd_layout() -> void:
	var W := size.x / u; var H := size.y / u; var x := (W - 1060.0) * 0.5; var y := (H - 512.0) * 0.5 + 76.0
	for i in Commandes.LISTE.size(): var c := i / 9; _bu("k:" + str(Commandes.LISTE[i][0]), Rect2(x + 540.0 - 530.0 * c, y + (i % 9) * 41.0, 510, 37))
	_bu("k_fil", Rect2(x + 10.0, y + 8 * 41.0, 510, 37)); y += 9 * 41.0 + 12.0
	_bu("k_fin", Rect2(x + 740.0, y, 310, 46)); _bu("k_orig", Rect2(x + 10.0, y, 240, 46))
func _cmd() -> void:
	var dt := minf(get_process_delta_time(), 0.05); cmd_t += dt; attente_t += dt; var a := smoothstep(0.0, 0.18, cmd_t); dec = Vector2.ZERO; draw_rect(plein(), Color(INK, 0.55 * a))
	var W := size.x / u; var H := size.y / u; var P := Rect2(Vector2((W - 1092.0) * 0.5, (H - 526.0) * 0.5) * u, Vector2(1092, 526) * u); gl(P, 38.0 * u, 0, a); var la := Manette.la() >= 0
	text(Vector2(P.end.x - 32.0 * u, P.position.y + 40.0 * u), "إعدادات المانيطة", roundi(32 * u), Color(1, 1, 1, a), 2, false)
	var tx := "اضغط الزر الجديد:  %s     (Esc بلا تبديل)" % _nom_cmd(attente) if attente != "" else "اختار الحركة، ومن بعد اضغط الزر اللي تحب" if la else "وصّل المانيطة بالـ USB ولا البلوتوث"; text(Vector2(P.position.x + 32.0 * u, P.position.y + 41.0 * u), tx, roundi(18 * u), Color(LIME if attente != "" else Color(1, 1, 1, 0.8) if la else CARB, a), 0, false)
	for q in Commandes.LISTE:
		var R := _bt("k:" + str(q[0]), 18.0 * u, Verre.TUILE, a); var on: bool = attente == q[0]; var cy := R.get_center().y; var v := 0.55 + 0.45 * sin(attente_t * 7.0) if on else 1.0
		text(Vector2(R.end.x - 18.0 * u, cy), q[1], roundi(18 * u), Color(LIME if on else Color.WHITE, a), 2, false)
		if q[2] != "": text(Vector2(R.position.x + 205.0 * u, cy), "كلافيي: " + str(q[2]), roundi(14 * u), Color(1, 1, 1, 0.58 * a), 0, false)
		if on: text(Vector2(R.position.x + 92.0 * u, cy), "اضغط زر...", roundi(17 * u), Color(LIME, a * v), 1, false)
		else: _glyphe(Vector2(R.position.x + 92.0 * u, cy), 13.5 * u, Commandes.code(q[0]), Color(1, 1, 1, a * v))
	var F := _bt("k_fil", 18.0 * u, Verre.TUILE, a); text(Vector2(F.end.x - 18.0 * u, F.get_center().y), "الخيط الأخضر في الطريق", roundi(18 * u), Color(1, 1, 1, a), 2, false); _levier(Vector2(F.position.x + 92.0 * u, F.get_center().y), "fil", game.fil, a)
	var b := _bt("k_fin", 23.0 * u, Verre.CITRON, a); text(b.get_center(), "خلاص", roundi(21 * u), Color(NUIT, a), 1, false); b = _bt("k_orig", 23.0 * u, Verre.TUILE, a); text(b.get_center(), "رجّع الأصلي", roundi(18 * u), Color(1, 1, 1, a), 1, false)
	if not Commandes.actif: text(Vector2(size.x * 0.5 - 60.0 * u, b.get_center().y), "الدوران: الستيك اليسار     الكاميرا: الستيك اليمين", roundi(15 * u), Color(1, 1, 1, 0.65 * a), 1, false)
func _nom_cmd(id: String) -> String:
	for q in Commandes.LISTE: if q[0] == id: return q[1]
	return ""
func _levier(c: Vector2, id: String, on: bool, a: float) -> void:
	var z := clampf(_glisse_vers(id, 1.0 if on else 0.0), 0.0, 1.0); var r := Rect2(c - Vector2(26, 15) * u, Vector2(52, 30) * u); panel(r, Color(Color.WHITE.lerp(LIME, z), lerpf(0.24, 1.0, z) * a), roundi(15 * u)); cv.draw_circle(Vector2(r.position.x + (15.0 + 22.0 * z) * u, c.y), 12.0 * u, Color(Color.WHITE.lerp(NUIT, z), a), true, -1.0, true)
## dessin d'un bouton : la forme que le joueur a sous le pouce
func _glyphe(c: Vector2, r: float, k: int, col: Color) -> void:
	var t := Commandes.nom(k)
	if k in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y]:
		cv.draw_circle(c, r, Color(0.05, 0.07, 0.10, 0.85 * col.a), true, -1.0, true); cv.draw_arc(c, r, 0, TAU, 36, Color(col, 0.45 * col.a), 1.2 * u, true); var e := 1.9 * u; var d := r * 0.46
		if Commandes._xbox(): text(c, t, roundi(r * 1.25), col, 1, false); return
		match k:
			JOY_BUTTON_A: for s_ in [-1.0, 1.0]: cv.draw_line(c + Vector2(-d, -d * s_), c + Vector2(d, d * s_), Color(0.55, 0.72, 1.0, col.a), e, true)
			JOY_BUTTON_B: cv.draw_arc(c, d * 1.15, 0, TAU, 30, Color(1.0, 0.45, 0.45, col.a), e, true)
			JOY_BUTTON_X: cv.draw_polyline(PackedVector2Array([c + Vector2(-d, -d), c + Vector2(d, -d), c + Vector2(d, d), c + Vector2(-d, d), c + Vector2(-d, -d * 1.1)]), Color(1.0, 0.62, 0.88, col.a), e, true)
			JOY_BUTTON_Y: cv.draw_polyline(PackedVector2Array([c + Vector2(0, -d * 1.2), c + Vector2(d * 1.15, d * 0.8), c + Vector2(-d * 1.15, d * 0.8), c + Vector2(0, -d * 1.2)]), Color(0.45, 0.95, 0.78, col.a), e, true)
		return
	if k in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		panel(Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), Color(0.05, 0.07, 0.10, 0.85 * col.a), roundi(6 * u)); var an: float = {JOY_BUTTON_DPAD_UP: 0.0, JOY_BUTTON_DPAD_RIGHT: PI / 2, JOY_BUTTON_DPAD_DOWN: PI, JOY_BUTTON_DPAD_LEFT: -PI / 2}[k]; var T := PackedVector2Array()
		for q in [Vector2(0, -0.58), Vector2(0.52, 0.42), Vector2(-0.52, 0.42)]: T.append(c + (q as Vector2).rotated(an) * r)
		cv.draw_colored_polygon(T, col); return
	var w := maxf(r * 2.4, _lg(t, roundi(16 * u)) + 20.0 * u); panel(Rect2(c - Vector2(w * 0.5, r), Vector2(w, r * 2.0)), Color(0.05, 0.07, 0.10, 0.85 * col.a), roundi(8 * u)); text(c, t, roundi(16 * u), col, 1, false)

## ---- carte
var filtre := "t"; var choisi := {}
const FILTRES := [["t", "الكل"], ["m", "المهمات"], ["w", "ورشات"], ["e", "بنزين"]]; const C_MIS := Color(1.0, 0.42, 0.506); const C_ATE := Color(0.184, 0.545, 1.0)
func _filtres() -> Array: return (FILTRES if pv == null else FILTRES + [["f", "ماكلة"], ["c", "حوانت"]]).filter(func(q): return q[0] != "m" or game.hawma.actif)
func _couleur(k: String) -> Color: return C_MIS if k == "m" else C_ATE if k == "w" else Reperes.M if k == "f" else Reperes.V if k == "c" else CARB
func _carte_layout() -> void:
	var W := size.x / u - bords.z / u; var H := size.y / u; var L := _filtres(); var w := 8.0 + 3.0 * (L.size() - 1); var lw := []
	for q in L: lw.append(_lg(q[1], 17) + 36.0 + (0.0 if q[0] == "t" else 19.0)); w += lw[-1]
	var x := size.x / u * 0.5 + w * 0.5 - 4.0
	for i in L.size(): _bu("g_" + L[i][0], Rect2(x - lw[i], 24, lw[i], 44)); x -= lw[i] + 3.0
	_bu("map", Rect2(W - 80.0, 20, 54, 54)); _bu("zcp", Rect2(W - 80.0, 94, 54, 50)); _bu("zcm", Rect2(W - 80.0, 145, 54, 50)); _bu("zmoi", Rect2(W - 80.0, 196, 54, 50)); if pv != null: _bu("nord", Rect2(W - 80.0, 247, 54, 50))
	var k := smoothstep(0.0, 1.0, fk); var hf := lerpf(46.0, 95.0 if choisi.is_empty() else 169.0, k); var wf := lerpf(300.0, 356.0, k)
	if not choisi.is_empty() and fk > 0.9: _bu("va", Rect2(W - 362.0, H - 104.0, 316, 60))
	_bu("fiche", Rect2(W - 26.0 - wf, H - 24.0 - hf, wf, hf))
func _longueur(p: Vector3) -> float:
	var f: Vector3 = game.bike.fwd(); var b: Vector3 = game.bike.position; var r: PackedVector2Array = game.K.route(Vector2(b.x, b.z), Vector2(p.x, p.z), Vector2(f.x, f.z), b.y); var l := 0.0; for i in range(1, r.size()): l += r[i].distance_to(r[i - 1])
	return l if r.size() > 1 else Vector2(b.x - p.x, b.z - p.z).length()
func choisit(d: Dictionary, genre: String) -> void: fv = 1.0; choisi = {d = d, genre = genre, m = _longueur(d.pos)}
func _en_route() -> bool: return not choisi.is_empty() and (game.gps != null and game.gps.pos == choisi.d.pos or game.gps == null and game.target != null and game.target.pos == choisi.d.pos)
func bascule_route() -> void:
	if choisi.is_empty(): return
	if _en_route():
		if game.gps == null: mode = "play"; game.take_mouse(); return      # route de la mission : on reprend la conduite
		game.gps = null; if game.target != null: game._reroute()
		else: game.route = PackedVector3Array(); game.r_i = 0; game.route_node.mesh = null
		return
	game.gps = choisi.d if game.target == null or game.target.pos != choisi.d.pos else null; game._reroute()
func _carte_fond() -> void:      # sous le verre : plan, rues, reperes, itineraire
	if pv != null: pv.dessine(); return
	cv.draw_rect(plein(), Color(0.035, 0.094, 0.149)); var v := _vue(); var km := _km(); _fond(v); var W: Hawma = game.hawma
	if Centre.en_cours() and km > 0.42: _noms_rues(v)
	if km > 0.26 and filtre == "t": _adresses(v)
	var rt: PackedVector3Array = game.route; var L := PackedVector2Array()
	for i in range(game.r_i, rt.size()): var q := _on_map(rt[i]); if L.is_empty() or L[-1].distance_to(q) > 7.0 * u or i == rt.size() - 1: L.append(q)
	if L.size() > 1: cv.draw_polyline(L, Color(LIME, 0.22), 13.0 * u, true); cv.draw_polyline(L, NUIT, 7.0 * u, true); cv.draw_polyline(L, LIME, 4.0 * u, true)
	# ateliers, pompes, missions
	if filtre in ["t", "e"]: for z in game.atelier.pompes: _pastille(_on_map(z) + (Vector2(13, 9) * u if km < 0.9 and not z.is_equal_approx(Centre.POMPE) else Vector2.ZERO), CARB, 6.5 * u)
	if filtre in ["t", "w"]: for l in game.atelier.lieux: _pastille(_on_map(l.pos), C_ATE, 6.5 * u)
	if game.repaire != null and filtre in ["t", "w"]: _garage_i(_on_map(game.repaire.devant), 13.0 * u)
	if W.marques.libre() and filtre in ["t", "m"]: for g in ["r", "s", "p"]: for q in W.marques.L: if q.g == g: _carre(_on_map(q.l.pos), C_MIS if g != "p" else LIME, (8.5 if g != "p" else 10.5) * u)
	# lieux connus : nom la ou il ne recouvre rien
	var used: Array = []; var M := []; var z0 := roundi(15 * u); var ch := _on_map(choisi.d.pos) if not choisi.is_empty() else Vector2(-999, -999)
	if not choisi.is_empty(): used.append(Rect2(ch - Vector2(16, 16) * u, Vector2(32, 32) * u))
	if filtre == "t": for q in game.city.places: if q.main and v.grow(30.0).has_point(Vector2(q.pos.x, q.pos.z)): M.append(q); used.append(Rect2(_on_map(q.pos) - Vector2(5, 5), Vector2(10, 10)))
	for q in M:
		var p := _on_map(q.pos); if p.distance_to(ch) < 3.0: continue
		cv.draw_circle(p, 6.5 * u, Color(0.035, 0.094, 0.149, 0.85), true, -1.0, true); cv.draw_circle(p, 4.5 * u, Color.WHITE, true, -1.0, true); var w := _lg(q.name, z0)
		for o in [Vector2(11 * u, -9 * u), Vector2(-w - 11 * u, -9 * u), Vector2(-w / 2, -28 * u), Vector2(-w / 2, 9 * u), Vector2(11 * u, -22 * u), Vector2(-w - 11 * u, -22 * u), Vector2(11 * u, 4 * u), Vector2(-w - 11 * u, 4 * u)]:
			var box := Rect2(p + o, Vector2(w, 18 * u)); if used.any(func(e): return e.intersects(box)): continue
			used.append(box); _nom(box.get_center(), q.name, z0, Color.WHITE); break
	if not choisi.is_empty(): cv.draw_circle(ch, 14.0 * u, Color(LIME, 0.25), true, -1.0, true); cv.draw_circle(ch, 9.0 * u, LIME, true, -1.0, true); cv.draw_circle(ch, 4.5 * u, NUIT, true, -1.0, true); var wn := _lg(choisi.d.name, roundi(19 * u)); _nom(ch + Vector2((19.0 * u + wn * 0.5) * (1.0 if ch.x + wn + 30.0 * u < size.x - 90.0 * u else -1.0), 0), choisi.d.name, roundi(19 * u), LIME)
	elif game.target: var g := _on_map(game.dest()); cv.draw_circle(g, 9.0 * u, LIME, true, -1.0, true); cv.draw_circle(g, 4.5 * u, NUIT, true, -1.0, true)
	var b: Bike = game.bike; var m := _on_map(b.position); cv.draw_circle(m, (21.0 + 3.0 * sin(Time.get_ticks_msec() * 0.003)) * u, Color(0.29, 0.64, 1.0, 0.20), true, -1.0, true); cv.draw_circle(m, 11.5 * u, Color.WHITE, true, -1.0, true); cv.draw_colored_polygon(Transform2D(-b.yaw, Vector2(u, u), 0.0, m) * PackedVector2Array([Vector2(0, -8.5), Vector2(5.6, 5.5), Vector2(0, 2.3), Vector2(-5.6, 5.5)]), Color(0.114, 0.494, 0.949))
	text(Vector2(20 * u, size.y - 18 * u), "© OpenStreetMap", roundi(13 * u), Color(1, 1, 1, 0.8), 0)
func _nom(p: Vector2, t: String, sz: int, c: Color) -> void:
	var o := p - Vector2(_lg(t, sz) * 0.5, -sz * 0.34); cv.draw_string_outline(font, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, int(5 * u), Color(0.043, 0.075, 0.11, 0.9 * c.a)); cv.draw_string(font, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)
func _carre(p: Vector2, c: Color, r: float) -> void:
	var sb := StyleBoxFlat.new(); sb.bg_color = c; sb.set_corner_radius_all(int(r * 0.62)); sb.border_color = NUIT; sb.set_border_width_all(maxi(1, int(2 * u))); sb.anti_aliasing = true; cv.draw_style_box(sb, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0)); text(p, "!", int(r * 1.5), NUIT, 1, false)
func _map() -> void:      # dessus : filtres, zoom, fiche du lieu
	var a := smoothstep(0.0, 0.2, mt); var g0 := (1.0 - a) * 26.0 * u; var L := _filtres(); var f0: Rect2 = _re("g_" + L[0][0]); var f1: Rect2 = _re("g_" + L[-1][0]); dec = Vector2(0, -g0)
	gl(Rect2(f1.position.x - 4.0 * u, 20.0 * u - g0, f0.end.x - f1.position.x + 8.0 * u, 54.0 * u), 27.0 * u, 0, a)
	for q in L:
		var r := _re("g_" + q[0]); var on: bool = filtre == q[0]; if on: gl(r, 22.0 * u, Verre.BLANC, a)
		elif _sur("g_" + q[0]): gl(r, 22.0 * u, Verre.TUILE, a)
		text(Vector2(r.end.x - 18.0 * u - (0.0 if q[0] == "t" else 19.0 * u), r.get_center().y), q[1], roundi(17 * u), Color(NUIT if on else Color.WHITE, a), 2, false)
		if q[0] != "t": var c := Vector2(r.end.x - 23.5 * u, r.get_center().y); if on: cv.draw_circle(c, 7.0 * u, Color(NUIT, a), true, -1.0, true)
		if q[0] != "t": cv.draw_circle(Vector2(r.end.x - 23.5 * u, r.get_center().y), 5.5 * u, Color(_couleur(q[0]), a), true, -1.0, true)
	dec = Vector2(g0, 0); var R := _bt("map", 27.0 * u, Verre.VERRE, a); ic("croix", R.get_center(), 22.0 * u, Color(1, 1, 1, a)); var z := _re("zcp"); gl(Rect2(z.position.x, 92.0 * u, z.size.x, (156.0 if pv == null else 207.0) * u), 27.0 * u, 0, a)
	for q in [["zcp", "plus"], ["zcm", "moins"], ["zmoi", "ici"]]:
		R = _re(q[0]); if held(q[0]) or _sur(q[0]): gl(R.grow(-3.0 * u), 22.0 * u, Verre.TUILE, a)
		ic(q[1], R.get_center(), 22.0 * u, Color(1, 1, 1, a) if q[0] != "zmoi" else Color(0.424, 0.706, 1.0, a)); if q[0] != "zmoi": cv.draw_rect(Rect2(R.position.x + 12.0 * u, R.end.y, R.size.x - 24.0 * u, 1.0), Color(1, 1, 1, 0.22 * a))
	if pv != null: R = _re("nord"); if held("nord") or _sur("nord"): gl(R.grow(-3.0 * u), 22.0 * u, Verre.TUILE, a)
	if pv != null: cv.draw_rect(Rect2(R.position.x + 12.0 * u, R.position.y, R.size.x - 24.0 * u, 1.0), Color(1, 1, 1, 0.22 * a)); pv.boussole(R.get_center(), 13.0 * u, a)
	dec = Vector2(0, g0); R = _re("fiche"); gl(R, lerpf(23.0, 36.0, fk) * u, 0, a); var xd := R.end.x - 26.0 * u; var a0 := a; a *= smoothstep(0.55, 1.0, fk)
	if fk < 0.5:      # une seule ligne : le nom, puis la distance
		var am := a0 * (1.0 - smoothstep(0.1, 0.5, fk)); var ym := R.get_center().y; var s_ := roundi(17 * u); var dl := ""
		if not choisi.is_empty(): dl = ("%.1f كم" % (float(choisi.m) / 1000.0)) if choisi.m >= 950.0 else "%d متر" % (int(choisi.m / 10.0) * 10); text(Vector2(R.position.x + 20.0 * u, ym), dl, s_, Color(LIME, am), 0, false)
		text(Vector2(R.end.x - 20.0 * u, ym), _coupe("وين حاب تروح؟" if choisi.is_empty() else str(choisi.d.name), s_, R.size.x - 54.0 * u - _lg(dl, s_)), s_, Color(1, 1, 1, am), 2, false)
	if choisi.is_empty(): text(Vector2(xd, R.position.y + 36.0 * u), "وين حاب تروح؟", roundi(25 * u), Color(1, 1, 1, a), 2, false); text(Vector2(xd, R.position.y + 66.0 * u), ("اضغط على بلاصة   ·   " + ("العجلة: تقريب" if desk else "اسحب: تحريك")) if pv == null else "العجلة: تقريب   ·   الزر اليمين: دوران", roundi(15 * u), Color(1, 1, 1, 0.8 * a), 2, false)
	else:
		var d: float = choisi.m; var km := "%.1f" % (d / 1000.0) if d >= 950.0 else str(int(d / 10.0) * 10); var mn := str(maxi(1, ceili(d / 633.0))); var x := R.position.x + 26.0 * u
		for q in [[mn, "دقيقة" if mn == "1" else "دقايق"], [km, "كم" if d >= 950.0 else "متر"]]: var w := maxf(_lg(q[0], roundi(25 * u)), _lg(q[1], roundi(15 * u))); text(Vector2(x + w * 0.5, R.position.y + 36.0 * u), q[0], roundi(25 * u), Color(1, 1, 1, a), 1, false); text(Vector2(x + w * 0.5, R.position.y + 62.0 * u), q[1], roundi(15 * u), Color(1, 1, 1, 0.8 * a), 1, false); x += w + 18.0 * u
		var nz := roundi(27 * u); while nz > roundi(17 * u) and _lg(choisi.d.name, nz) > xd - x: nz -= 1
		text(Vector2(xd, R.position.y + 37.0 * u), _coupe(choisi.d.name, nz, xd - x), nz, Color(1, 1, 1, a), 2, false); text(Vector2(xd, R.position.y + 64.0 * u), choisi.genre, roundi(16 * u), Color(1, 1, 1, 0.8 * a), 2, false)
		var on := _en_route(); var tv: String = "دير الطريق" if not on else "كمّل السياقة" if game.gps == null else "حبّس الطريق"; if not btn.has("va"): dec = Vector2.ZERO; return
		R = _bt("va", 30.0 * u, Verre.TUILE if on else Verre.CITRON, a); var cl := Color(Color.WHITE if on else NUIT, a); var lt := _lg(tv, roundi(21 * u)); text(R.get_center() + Vector2(-16.0 * u, 0), tv, roundi(21 * u), cl, 1, false); ic("chemin", R.get_center() + Vector2(lt * 0.5 + 6.0 * u, 0), 22.0 * u, cl)
	dec = Vector2.ZERO

## ---- conduite
var bas_h := 0.0      # bas de ce qui est affiche en haut au milieu
func _marge() -> float: return 26.0 if desk else 18.0
func _jeu_layout() -> void:
	var W := size.x / u; var H := size.y / u; var m := _marge(); var rm := 97.0 if desk else 69.0; var rb := 28.0 if desk else 27.0; var pas := 2.0 * rb + (10.0 if desk else 9.0)
	_ro("pause", Vector2(W - m - rb, m + rb), rb); _ro("cam", Vector2(W - m - rb - pas, m + rb), rb); if game != null and game.hawma.actif and game.hawma.tel != null: _ro("tel", Vector2(W - m - rb - pas * 2.0, m + rb), rb)
	_ro("map", Vector2(m + rm, m + rm), rm)
	if game != null and game.atelier != null and game.atelier.ici >= 0: _bu("garage", Rect2(W * 0.5 - 160.0, H * 0.60, 320, 62))
	if desk: return
	_act = actions()
	for i in _act.size():
		var w := clampf(_lg(_act[i][1], roundi(21 * u)) / u + 46.0, 120.0, 330.0); _bu("a:" + str(_act[i][0]), Rect2(W * 0.5 + 46.0 - w * 0.5, H - 76.0 - i * 64.0, w, 54.0))
	if game != null and game.vis != null:
		if _marche_(): _ro("stick", Vector2(m + 112.0, H - 122.0), 92.0); _ro("court", Vector2(W - m - 78.0, H - 96.0), 62.0)
		else: stick = Vector2.ZERO
		return
	stick = Vector2.ZERO; _ro("left", Vector2(m + 56.0, H - 80.0), 56.0); _ro("right", Vector2(m + 188.0, H - 80.0), 56.0); _ro("gas", Vector2(W - m - 68.0, H - 92.0), 68.0); _ro("brake", Vector2(W - m - 208.0, H - 76.0), 52.0); _ro("wheelie", Vector2(W - m - 171.0, H - 181.0), 37.0); _ro("horn", Vector2(W - m - 65.0, H - 217.0), 37.0)
func _jeu() -> void:
	if blanc > 0.0: draw_rect(plein(), Color(1, 1, 1, blanc * blanc))      # sortie du garage : l'oeil s'habitue au jour
	_gyro(); _mini(); _coin(); _carte_haut(); _poursuite(); _banner()
	if game.vis is Balade: _guide(game.vis.guide())
	else: _compteur()      # a pied, pas de compteur
	if desk and game.invite_on(): _invitation()
	if desk: _touches_clavier()
	else: _touch_buttons()
	for i in pops.size():
		var q = pops[i]; text(Vector2(size.x / 2, size.y - 190 * u - i * 36 * u - q[1] * 22.0), q[0], roundi(28 * u), Color(ARGENT, clampf(1.7 - q[1], 0.0, 1.0)))
	_replique()
	if btn.has("garage"): _button("garage", "ادخل الورشة" + ("   (G)" if desk else ""), true)
	if flash > 0.0: draw_rect(plein(), Color(1, 1, 1, flash * flash * 0.30))
	if msg_t > 0.0:      # une phrase longue reste entiere a l'ecran
		var al := clampf(msg_t * 3.0, 0.0, 1.0); var fs := roundi(24.0 * u * minf(1.0, (size.x - 120.0) / maxf(1.0, _lg(msg, roundi(24 * u))))); var w := _lg(msg, fs) + 48.0 * u; var y := maxf(size.y * 0.27, bas_h + 40.0 * u); gl(Rect2(size.x * 0.5 - w * 0.5, y - 25.0 * u, w, 50.0 * u), 25.0 * u, 0, al); text(Vector2(size.x * 0.5, y), msg, fs, Color(msg_c.lerp(Color.WHITE, 0.25), al), 1, false)
func _gyro() -> void:      # poursuite : lueur rouge et bleue sur les bords
	if game.garde == null or game.garde.chase.is_empty(): return
	var a := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012); var L := Color(0.10, 0.25, 1.0, 0.40 * a); var D := Color(1.0, 0.08, 0.06, 0.40 * (1.0 - a)); var z := Color(0, 0, 0, 0); var w := 110.0 * u; var F := plein()
	draw_polygon(PackedVector2Array([F.position, F.position + Vector2(w, 0), Vector2(F.position.x + w, F.end.y), Vector2(F.position.x, F.end.y)]), PackedColorArray([L, z, z, L])); draw_polygon(PackedVector2Array([Vector2(F.end.x, F.position.y), Vector2(F.end.x - w, F.position.y), Vector2(F.end.x - w, F.end.y), F.end]), PackedColorArray([D, z, z, D]))
func _mini() -> void:
	var b: Bike = game.bike; var mc: Vector2 = btn.map[0]; var mr: float = (88.0 if desk else 62.0) * u; vr.rond(mc, btn.map[1]); var sc := lerpf(0.44, 0.27, clampf(absf(b.v) / 24.0, 0.0, 1.0)) * mr / 88.0; zm = lerpf(zm, sc, 0.04); sc = zm
	var R := Transform2D(b.yaw, Vector2.ZERO); var o := Vector2(b.position.x, b.position.z); var P := PackedVector2Array(); var V := PackedVector2Array(); var Ri := R.affine_inverse()
	for i in 56: var a := TAU * i / 56.0; var d := Vector2(cos(a), sin(a)) * mr; P.append(mc + d); V.append(_uvp(o + Ri * d / sc))
	draw_polygon(P, PackedColorArray([Color(1.25, 1.25, 1.25)]), V, plan)
	var rt: PackedVector3Array = game.route; var k := mr / 88.0
	for z in [[12.0 * k, Color(LIME, 0.25)], [5.0 * k, LIME]]:
		for i in range(game.r_i, mini(rt.size() - 1, game.r_i + 90)):
			var q = _clip(R * ((Vector2(rt[i].x, rt[i].z) - o) * sc), R * ((Vector2(rt[i + 1].x, rt[i + 1].z) - o) * sc), mr - z[0] * 0.5)
			if q: draw_line(mc + q[0], mc + q[1], z[1], z[0], true); if z[0] < 9.0: draw_circle(mc + q[1], z[0] * 0.5, z[1])
	_garde(mc, mr, sc, R, o)
	if game.target and game.target.get("vague", false): var g: Vector3 = game.dest(); var t: Vector2 = (R * ((Vector2(g.x, g.z) - o) * sc)).limit_length(mr - 8); draw_circle(mc + t, minf(95.0 * sc, mr - t.length()), Color(LIME, 0.25)); draw_arc(mc + t, minf(95.0 * sc, mr - t.length()), 0, TAU, 40, LIME, 2.0, true)
	elif game.target or game.gps != null:
		var g: Vector3 = game.dest(); var t: Vector2 = R * ((Vector2(g.x, g.z) - o) * sc); var loin := t.length() > mr - 4.0 * k; if loin: t = t.normalized() * (mr + 1.0)
		draw_circle(mc + t, (10.0 if loin else 8.0) * u, NUIT, true, -1.0, true); draw_circle(mc + t, (6.0 if loin else 5.0) * u, LIME, true, -1.0, true)
	for c in game.life.cars:
		if not (c.sir or c.fix) or c.tire != null or (c.pos - b.position).length() > 330.0: continue
		var q: Vector2 = R * ((Vector2(c.pos.x, c.pos.z) - o) * sc); if q.length() < mr - 6: draw_circle(mc + q, 5.0 * u, NUIT); draw_circle(mc + q, 3.8 * u, Color(0.25, 0.5, 1.0) if fposmod(Time.get_ticks_msec() * 0.004, 1.0) < 0.5 or c.fix else Color(1.0, 0.25, 0.2))
	draw_circle(mc, 15.0 * k, Color(0.29, 0.64, 1.0, 0.28), true, -1.0, true); draw_colored_polygon(Transform2D(0.0, Vector2(k, k), 0.0, mc) * PackedVector2Array([Vector2(0, -13), Vector2(9, 10), Vector2(0, 4.5), Vector2(-9, 10)]), Color.WHITE)
	# quartier et heure
	var y := mc.y + float(btn.map[1]) + 11.0 * u; var sz := roundi((17.0 if desk else 16.0) * u); var h := (40.0 if desk else 36.0) * u; var n: String = game.zone.name if game.zone != null else ""; var T: Temps = game.temps; var w := 32.0 * u + _lg(n, sz) + ((_lg(T.texte(), sz) + 23.0 * u) if T != null else 0.0) + (25.0 * u if n != "" and T != null else 0.0)
	if n != "" or T != null:
		var r := Rect2(maxf(mc.x - w * 0.5, 0.0), y, w, h); gl(r, h * 0.5); var x := r.end.x - 16.0 * u; var cy := r.get_center().y
		if n != "": text(Vector2(x, cy), n, sz, Color.WHITE, 2, false); x -= _lg(n, sz) + 12.5 * u
		if T != null:
			if n != "": _trait(x, cy, 16.0 * u); x -= 12.5 * u
			_heure_i(Vector2(x - 8.5 * u, cy), 17.0 * u); text(Vector2(x - 23.0 * u, cy), T.texte(), sz, Color.WHITE, 2, false)
		y += h + 11.0 * u
	# pannes : seulement celles qui comptent
	var D: Degats = game.bike.deg; var L := []; for z in ["moteur", "fourche", "jante_av", "jante_ar", "guidon", "opt_g", "opt_d"]: if D.g(z) >= 0.5: L.append(D.nom(z))
	if L.is_empty(): return
	var w2 := 194.0 * u; var s2 := roundi(15 * u); var li := [""]
	for t in L:
		if li[-1] == "": li[-1] = t
		elif _lg(li[-1] + "، " + t, s2) < w2 - 32.0 * u: li[-1] += "، " + t
		else: li.append(t)
	if not desk: li = []
	var r2 := Rect2(mc.x - 97.0 * u if desk else 0.0, y, w2, (48.0 + li.size() * 21.0 + (5.0 if desk else -8.0)) * u); if not desk: r2.size.x = 150.0 * u; r2.position.x = maxf(mc.x - 75.0 * u, 0.0)
	gl(r2, 22.0 * u); var tt: String = "قطعة مكسورة" if L.size() == 1 else "قطعتين مكسورين" if L.size() == 2 else "%d قطع مكسورة" % L.size(); ic("cle", Vector2(r2.end.x - 24.0 * u, r2.position.y + 22.0 * u), 19.0 * u, ALERTE); text(Vector2(r2.end.x - 42.0 * u, r2.position.y + 22.0 * u), tt, roundi((17.0 if desk else 14.0) * u), ALERTE, 2, false)
	for i in li.size(): text(Vector2(r2.end.x - 16.0 * u, r2.position.y + (48.0 + i * 21.0) * u), li[i], s2, Color(1, 1, 1, 0.92), 2, false)
func _coin() -> void:      # pause, camera, telephone, argent, niveau
	for q in [["pause", "pause", 22.0], ["cam", "camera", 25.0], ["tel", "tel", 24.0]]:
		if not btn.has(q[0]): continue
		var r := _bt(q[0], btn[q[0]][1], Verre.VERRE); ic(q[1], r.get_center(), q[2] * u)
	var W: Hawma = game.hawma; if btn.has("tel") and int(W.tel.neufs) > 0: var p: Vector2 = btn.tel[0] + Vector2(-19, -19) * u; draw_circle(p, 12.0 * u, Color(0.898, 0.22, 0.231), true, -1.0, true); text(p, str(mini(W.tel.neufs, 99)), roundi(15 * u), Color.WHITE, 1, false)
	var m := _marge() * u; var x1 := size.x - m; var y: float = btn.pause[0].y + float(btn.pause[1]) + 12.0 * u; var camp: bool = W.actif; var w := (188.0 if desk else 180.0) * u; var h := (104.0 if camp and desk else 78.0 if camp else 48.0) * u; var r := Rect2(x1 - w, y, w, h); gl(r, minf(28.0 * u, h * 0.5))
	var sz := roundi((31.0 if desk else 27.0) * u); var t := str(game.money); var tw := _lg(t, sz) + 7.0 * u + _lg("دج", roundi(17 * u)); var cx := r.get_center().x; var y1 := y + (30.0 if camp and desk else 25.0) * u; text(Vector2(cx + tw * 0.5, y1), t, sz, ARGENT, 2, false); text(Vector2(cx - tw * 0.5, y1 + 3.0 * u), "دج", roundi(17 * u), Color.WHITE, 0, false)
	if camp:
		var Q: Partie = W.P; var n := Q.niveau(); var a := Partie.palier(n); var b := Partie.palier(n + 1); var y2 := y + (64.0 if desk else 50.0) * u; var s3 := roundi((15.0 if desk else 14.0) * u); text(Vector2(r.end.x - 18.0 * u, y2), _coupe(Q.titre(n)[1], s3, w - 72.0 * u), s3, Color.WHITE, 2, false); text(Vector2(r.position.x + 18.0 * u, y2), "م%d" % n, s3, Color.WHITE, 0, false)
		_barre_v(Rect2(r.position.x + 18.0 * u, r.end.y - 20.0 * u if desk else r.end.y - 17.0 * u, w - 36.0 * u, 7.0 * u if desk else 6.0 * u), clampf((int(Q.d.xp) - a) / float(maxi(1, b - a)), 0.0, 1.0), LIME)
	y += h + 10.0 * u; var G: Garde = game.garde
	if G != null and G.pap != null and not G.pap.retenus().is_empty() and not G.pap.actif(): var tp := "الأوراق عند الشرطة   %d دج" % G.pap.du_total(); var s4 := roundi(14 * u); var wp := _lg(tp, s4) + 28.0 * u; gl(Rect2(x1 - wp, y, wp, 32.0 * u), 16.0 * u); text(Vector2(x1 - 14.0 * u, y + 16.0 * u), tp, s4, ALERTE, 2, false); y += 40.0 * u
	if game.show_fps: var tf := "%d FPS   min %d   %d%%" % [roundi(game.fps_now), roundi(game.fps_low), roundi(game.base_scale * 100)]; var s5 := roundi(14 * u); var wf := _lg(tf, s5) + 26.0 * u; gl(Rect2(x1 - wf, y, wf, 30.0 * u), 15.0 * u); text(Vector2(x1 - 13.0 * u, y + 15.0 * u), tf, s5, Color(1, 1, 1, 0.95), 2, false)
## prochain virage sur l'itineraire
func _sens() -> String:
	var rt: PackedVector3Array = game.route; var i0: int = game.r_i; if rt.size() - i0 < 2: return "droit"
	if game.route_left < 45.0: return "arrivee"
	var p := Vector2(game.bike.position.x, game.bike.position.z); var acc := 0.0; var d0 := Vector2(rt[i0 + 1].x - rt[i0].x, rt[i0 + 1].z - rt[i0].z).normalized(); var f: Vector3 = game.bike.fwd(); if Vector2(f.x, f.z).dot(d0) < -0.55: return "demi"
	for i in range(i0 + 1, rt.size() - 1):
		var a := Vector2(rt[i].x, rt[i].z); acc += p.distance_to(a); p = a; if acc > 260.0: break
		var k := i + 1; var l := 0.0; while k < rt.size() - 1 and l < 16.0: l += rt[k].distance_to(rt[k - 1]); k += 1
		var q := Vector2(rt[k].x, rt[k].z) - a; if q.length() < 2.0: continue
		var an := d0.angle_to(q.normalized()); if absf(an) > 2.5: return "demi"
		if absf(an) > 0.55: return "droite" if an > 0.0 else "gauche"
		d0 = Vector2(rt[i + 1].x - rt[i].x, rt[i + 1].z - rt[i].z).normalized() if rt[i + 1].distance_to(rt[i]) > 1.0 else d0
	return "droit"
## mission, livraison ou route choisie : une seule forme de carte
func _carte_haut() -> void:
	bas_h = _marge() * u; var O := {}; var W: Hawma = game.hawma; var b: Bike = game.bike; var d := -1.0
	if W.actif:
		if W.cine != null and W.cine.k > 0.4: return
		O = W.objectif(); if O.has("dist"): d = float(str(O.dist).to_int())
	elif game.target:
		O = {titre = "توصيل   ·   " + str(game.target.quarter), ar = ("خذ الطلبية من: " if game.stage == 0 else "وصّلها لـ: ") + game.target.name, fr = ""}; d = maxf(game.route_left, Vector2(b.position.x - game.target.pos.x, b.position.z - game.target.pos.z).length()); if game.stage == 1: O.chrono = game.time_left
	if game.gps != null:
		if O.is_empty(): O = {titre = "الطريق", ar = game.gps.name, fr = ""}
		else: O.titre = str(O.titre) + "   ·   " + game.gps.name
		d = game.route_left
	if O.is_empty(): return
	var fr: String = O.get("fr", "") if desk and W.recit != null and W.recit.fr_on else ""; var B: Array = O.get("barres", []); var k := 1.0 if desk else 76.0 / 92.0; var s1 := roundi((16.0 if desk else 15.0) * u); var s2 := roundi((25.0 if desk else 23.0) * u); var s3 := roundi(15 * u); var ca := 70.0 * u if desk else 58.0 * u; var h := 92.0 * k * u
	var g0: float = btn.map[0].x + float(btn.map[1]) + 18.0 * u; var g1 := size.x - (_marge() + (188.0 if desk else 192.0) + 18.0) * u; var wm := minf(size.x * 0.5 - g0, g1 - size.x * 0.5) * 2.0
	var fl: bool = d >= 0.0 and (game.target != null or game.gps != null); var kx := 0.0; var chrono: bool = O.has("chrono"); var tc := ""; var s6 := roundi((29.0 if desk else 25.0) * u)
	if chrono: var c := int(maxf(0.0, O.chrono)); tc = "%d:%02d" % [c / 60, c % 60]; kx += maxf(_lg("0:00", s6), _lg(tc, s6)) + 22.0 * u
	var td := ""; var un := "كم"; if d >= 0.0: td = "%.1f" % (d / 1000.0) if d >= 950.0 else str(int(d) if d < 100.0 else int(d / 10.0) * 10); un = "كم" if d >= 950.0 else "متر"; kx += maxf(_lg(td, s2), _lg(un, s3)) + 20.0 * u
	kx += (ca + 11.0 * u) if fl else 26.0 * u; var pr := 30.0 * k * u; var wt := clampf(maxf(maxf(_lg(O.ar, s2), _lg(O.titre, s1)), _lg(fr, s3)), 120.0 * u, maxf(wm - pr - kx - 12.0 * u, 120.0 * u)); if not B.is_empty(): wt = maxf(wt, minf(150.0 * u * B.size(), wm - pr - kx - 12.0 * u))
	var w := pr + wt + kx + 12.0 * u; var hh := h + (20.0 * u if not B.is_empty() else 0.0); var x := clampf(size.x * 0.5 - w * 0.5, g0, maxf(g0, g1 - w)); var r := Rect2(x, bas_h, w, hh); gl(r, minf(46.0 * k * u, hh * 0.5)); var xr := r.end.x - pr; var y := r.position.y; bas_h = r.end.y
	if fr != "": text(Vector2(xr, y + 21.0 * u), _coupe(O.titre, s1, wt), s1, TITRE, 2, false); text(Vector2(xr, y + 45.0 * u), _coupe(O.ar, s2, wt), s2, Color.WHITE, 2, false); text(Vector2(xr, y + 70.0 * u), _coupe(fr, s3, wt), s3, Color(1, 1, 1, 0.84), 2, false)
	else: text(Vector2(xr, y + h * 0.31), _coupe(O.titre, s1, wt), s1, TITRE, 2, false); text(Vector2(xr, y + h * 0.64), _coupe(O.ar, s2, wt), s2, Color.WHITE, 2, false)
	var xl := r.position.x + (11.0 * u if fl else 26.0 * u); var cy := y + h * 0.5
	if fl: var c := Vector2(xl + ca * 0.5, cy); vr.rond(c, ca * 0.5, Verre.CITRON); ic(_sens(), c, ca * 0.52, NUIT); xl += ca + 12.0 * u
	if d >= 0.0: var wd := maxf(_lg(td, s2), _lg(un, s3)); text(Vector2(xl + wd * 0.5, cy - 9.0 * u), td, s2, Color.WHITE, 1, false); text(Vector2(xl + wd * 0.5, cy + 15.0 * u), un, s3, Color(1, 1, 1, 0.84), 1, false); xl += wd + 20.0 * u
	if chrono: _trait(xl - 9.0 * u, cy, 36.0 * u); text(Vector2(xl, cy), tc, s6, ALERTE if float(O.chrono) < 12.0 else Color.WHITE, 0, false)
	if not B.is_empty():
		var xb := xr; var bw := (w - pr - 30.0 * u - 16.0 * u * (B.size() - 1)) / B.size(); var yb := r.end.y - 16.0 * u
		for q in B: var s7 := roundi(14 * u); text(Vector2(xb, yb), q[0], s7, Color(1, 1, 1, 0.9), 2, false); var lt := _lg(q[0], s7) + 9.0 * u; _barre_v(Rect2(xb - bw, yb - 3.5 * u, maxf(10.0, bw - lt), 7.0 * u), q[1], q[2]); xb -= bw + 16.0 * u
## la police : le motif, puis ce qu'elle attend du joueur
func _poursuite() -> void:
	var G: Garde = game.garde; if G == null or G.chase.is_empty() or G.arret > 0.0 or not G.ctl.is_empty() or G.acquitte: return
	var tx := "الشرطة تحوّس عليك"; if G.near_ < 60.0: tx = "احبس على اليمين"
	if G.stop_ok: tx = "مراقبة: ابق في مكانك"
	elif G.cause != "": tx = "إشارة حمراء" if G.cause == "feu" else "طابور سيارات"
	var s1 := roundi(20 * u); var s2 := roundi(16 * u); var mo: String = G.motif if G.motif != "" else "الشرطة وراك"; var w := maxf(_lg(mo, s1), _lg(tx, s2)) + 104.0 * u; var av := clampf(G.colle / Garde.COLLE, 0.0, 1.0) if G.colle > 0.5 else 0.0; if not G.stop_ok and G.stop_t > 0.1: av = clampf(G.stop_t / 2.0, 0.0, 1.0)
	var r := Rect2(size.x * 0.5 - w * 0.5, bas_h + 10.0 * u, w, (70.0 if av > 0.0 else 62.0) * u); gl(r, 31.0 * u); bas_h = r.end.y; var cl := fposmod(Time.get_ticks_msec() * 0.003, 1.0) < 0.5; var y := r.position.y + 31.0 * u
	for z in [[r.end.x - 26.0 * u, Color(1.0, 0.25, 0.2), cl], [r.position.x + 26.0 * u, Color(0.25, 0.52, 1.0), not cl]]: if z[2]: draw_circle(Vector2(z[0], y), 15.0 * u, Color(z[1], 0.30), true, -1.0, true)
	draw_circle(Vector2(r.end.x - 26.0 * u, y), 9.0 * u, Color(1.0, 0.25, 0.2) if cl else Color(0.42, 0.13, 0.12), true, -1.0, true); draw_circle(Vector2(r.position.x + 26.0 * u, y), 9.0 * u, Color(0.25, 0.52, 1.0) if not cl else Color(0.12, 0.20, 0.42), true, -1.0, true)
	text(Vector2(size.x * 0.5, y - 10.0 * u), mo, s1, Color.WHITE, 1, false); text(Vector2(size.x * 0.5, y + 13.0 * u), tx, s2, TITRE if not G.stop_ok else LIME, 1, false)
	if av > 0.0: _barre_v(Rect2(r.position.x + 30.0 * u, r.end.y - 11.0 * u, w - 60.0 * u, 5.0 * u), av, LIME if G.stop_ok or G.stop_t > 0.1 else ALERTE)
func _arc(c: Vector2, r: float, v: float, col: Color, e: float) -> void:
	var a0 := PI * 0.75; var a1 := a0 + PI * 1.5 * v; draw_arc(c, r, a0, a1, maxi(4, int(64 * v)), col, e, true); if col.a > 0.9: for a in [a0, a1]: draw_circle(c + Vector2(cos(a), sin(a)) * r, e * 0.5, col, true, -1.0, true)
func _compteur() -> void:
	var b: Bike = game.bike; var sp := b.shown * 3.6; var lim: float = game.garde.lim_now; var trop := sp > lim + 4.0; var k := 1.0 if desk else 138.0 / 214.0; var m := _marge(); var R := 107.0 * k * u; var c := Vector2(size.x - m * u - R, size.y - m * u - R) if desk else Vector2((m + 280.0) * u + R, size.y - 20.0 * u - R); var q := k * u
	vr.rond(c, R); var C: Color = Color(1.0, 0.416, 0.302) if trop else LIME; _arc(c, 88.0 * q, 1.0, Color(1, 1, 1, 0.20), 11.0 * q); var v := clampf(sp / maxf(120.0, b.D.vmax * 3.6), 0.0, 1.0); if v > 0.004: _arc(c, 88.0 * q, v, C, 11.0 * q)
	text(c + Vector2(0, -12.0 * q), str(int(sp)), roundi(76 * q), Color(1.0, 0.72, 0.65) if trop else Color.WHITE, 1, false); text(c + Vector2(0, 38.0 * q), "كم/س", roundi(maxf(18.0 * q, 13.0 * u)), Color.WHITE, 1, false)
	var ke := _plein_k()
	if ke >= 0.0:
		var y := c.y + 74.0 * q; if desk: ic("essence", Vector2(c.x + 30.0 * q, y), 18.0 * q)
		var r := Rect2(c.x - (48.0 if desk else 34.0) * q, y - 4.0 * u, 62.0 * q if desk else 68.0 * q, 8.0 * u if desk else 7.0 * u); _barre_v(r, ke, CARB if ke > 0.15 else Color(1.0, 0.36, 0.28))
	var p := c + Vector2(-90.0, -70.0) * q; var rl := 31.0 * q * (1.0 if desk else 1.15); if trop: draw_circle(p, rl + 7.0 * q, Color(1.0, 0.416, 0.302, 0.40), true, -1.0, true)
	draw_circle(p + Vector2(0, 3.0 * q), rl + 1.5 * q, Color(0, 0, 0, 0.28), true, -1.0, true); draw_circle(p, rl, Color(0.851, 0.149, 0.169), true, -1.0, true); draw_circle(p, rl * 0.742, Color.WHITE, true, -1.0, true); text(p + Vector2(0, 1.0 * q), str(int(lim)), roundi(rl * 0.82), Color(0.08, 0.09, 0.114), 1, false)
func _touches_clavier() -> void:
	var camp: bool = game.hawma.actif; var L := [["M", "الخريطة"], ["Tab", "التيليفون"], ["J", "حبّس الخدمة" if game.hawma.service else "خدمة توصيل"]] if camp else [["M", "الخريطة"], ["C", "الكاميرا"], ["R", "ارجع للطريق"]]; var n := L.size(); var a2 := clampf(hint, 0.0, 1.0)
	if a2 > 0.0: L = ([["E", "اهدر، بنزين"], ["Space", "فران باليد" if game.bike.auto != null else "ويلي"], ["H", "كلاكسون"], ["F", "اهبط وامشي"]] if camp else [["F", "اهبط وامشي"], ["E", "بنزين"], ["Space", "فران باليد" if game.bike.auto != null else "ويلي"], ["H", "كلاكسون"]]) + L
	if game.vis is Balade: L = [["M", "الخريطة"], ["Shift", "اجري"], ["Space", "انقز"], ["F", "اركب"]]; n = 4
	if Commandes.actif: for q in L: q[0] = Commandes.t(q[0], q[1] == "بنزين")
	var wx := 0.0; for q in L: wx = maxf(wx, _lg(q[1], 16) + maxf(36.0, _lg(q[0], 15) + 20.0) + 10.0)
	for i in L.size():
		var q: Array = L[L.size() - 1 - i]; var y := size.y - 47.0 - i * 43.0; var a := 1.0 if i < n else a2; var kw := maxf(36.0, _lg(q[0], 15) + 20.0); gl(Rect2(26.0 + wx - kw, y - 17.0, kw, 34.0), 12.0, 0, a); text(Vector2(26.0 + wx - kw * 0.5, y), q[0], 15, Color(1, 1, 1, a), 1, false); text(Vector2(26.0 + wx - kw - 10.0, y), q[1], 16, Color(1, 1, 1, a), 2)
## a l'arret pres de quelqu'un : deux touches ; a pied : ou aller
func _puce(y: float, L: Array) -> void:      # L : [touche, phrase]
	var w := 0.0; for q in L: w += _lg(q[1], roundi(20 * u)) + 62.0 * u + (maxf(0.0, _lg(q[0], roundi(17 * u)) - 16.0 * u) if q[0] != "" else -38.0 * u)
	w += 26.0 * u * (L.size() - 1) + 26.0 * u; gl(Rect2(size.x * 0.5 - w * 0.5, y, w, 50.0 * u), 25.0 * u); var x := size.x * 0.5 + w * 0.5 - 20.0 * u
	for q in L:
		if q[0] != "": var kw := maxf(34.0 * u, _lg(q[0], roundi(17 * u)) + 18.0 * u); draw_style_box(_boite_touche(), Rect2(x - kw, y + 9.0 * u, kw, 32.0 * u)); text(Vector2(x - kw * 0.5, y + 25.0 * u), q[0], roundi(17 * u), NUIT, 1, false); x -= kw + 10.0 * u
		text(Vector2(x, y + 25.0 * u), q[1], roundi(20 * u), Color.WHITE, 2, false); x -= _lg(q[1], roundi(20 * u)) + 26.0 * u
var _bt_s: StyleBoxFlat = null
func _boite_touche() -> StyleBoxFlat:
	if _bt_s == null: _bt_s = StyleBoxFlat.new(); _bt_s.bg_color = LIME
	_bt_s.set_corner_radius_all(roundi(9 * u)); return _bt_s
func _man() -> bool: return Gfx.PC and not Input.get_connected_joypads().is_empty()
func _invitation() -> void: _puce(size.y * 0.70, [[Commandes.t("F"), "اهبط وروح لـ " + Pnj.nom(game.inv.n.qui)], [Commandes.t("E"), "ابقى راكب"]])
func _guide(G: Array) -> void:
	if G.is_empty() or not desk and G[0] != "": return      # au doigt, le bouton le dit deja
	_puce(size.y * (0.80 if desk else 0.86 if _act.is_empty() else 0.70), [[Commandes.t("F") if G[0] == "F" else "", str(G[1]) + ("   %d م" % roundi(G[2]) if G[2] > 2.5 else "")]])
func _touch_buttons() -> void:
	for i in _act.size():
		var k: String = "a:" + str(_act[i][0]); if not btn.has(k): continue
		var q := _bt(k, btn[k][1].y * 0.5, Verre.CITRON if i == 0 else Verre.VERRE, 0.95); text(q.get_center(), _act[i][1], roundi(21 * u), NUIT if i == 0 else Color.WHITE, 1, false)
	if game.vis != null:
		if btn.has("stick"):
			var R: float = btn.stick[1]; var c0: Vector2 = stick_c if stick != Vector2.ZERO else btn.stick[0]; vr.rond(c0, R); draw_circle(c0 + stick * R * 0.62, R * 0.40, Color(1, 1, 1, 0.82), true, -1.0, true)
			var q := _bt("court", btn.court[1], Verre.CITRON if held("court") else Verre.VERRE); text(q.get_center(), "اجري", roundi(24 * u), NUIT if held("court") else Color.WHITE, 1, false)
		return
	for q in [["left", "v_gauche"], ["right", "v_droite"]]: var r := _bt(q[0], btn[q[0]][1], Verre.VERRE); ic(q[1], r.get_center(), 46.0 * u)
	var g := _bt("gas", btn.gas[1], Verre.CITRON, 0.94); text(g.get_center(), "غاز", roundi(31 * u), NUIT, 1, false); g = _bt("brake", btn.brake[1], Verre.ROUGE); text(g.get_center(), "فرامل", roundi(22 * u), Color.WHITE, 1, false); g = _bt("wheelie", btn.wheelie[1], Verre.VERRE); text(g.get_center(), "فران" if game.bike.auto != null else "ويلي", roundi(19 * u), Color.WHITE, 1, false); g = _bt("horn", btn.horn[1], Verre.VERRE); ic("klaxon", g.get_center(), 31.0 * u)

## bandeau d'entree dans un quartier
var ban = null; var ban_t := 0.0
func enter(q: Dictionary) -> void: ban = q; ban_t = 4.2
func _banner() -> void:
	if ban == null or ban_t <= 0.0: return
	ban_t -= get_process_delta_time(); var a := clampf(minf(ban_t, 4.2 - ban_t) * 2.2, 0.0, 1.0); var p := Vector2(size.x - _marge() * u - 4.0, size.y * 0.42)
	text(p, ban.name, roundi(44 * u), Color(1, 1, 1, a), 2); text(p + Vector2(0, 38 * u), ban.fr, roundi(20 * u), Color(LIME, a), 2); panel(Rect2(p.x - 150.0 * u * a, p.y + 58.0 * u, 150.0 * u * a, 4.0 * u), Color(LIME, a), 2)

func _clip(a: Vector2, b: Vector2, r: float):
	var d := b - a; var A := d.dot(d); var B := 2 * a.dot(d); var C := a.dot(a) - r * r; var D := B * B - 4 * A * C
	if A < 0.0001 or D < 0: return null
	var q := sqrt(D); var t0 := maxf(0.0, (-B - q) / (2 * A)); var t1 := minf(1.0, (-B + q) / (2 * A))
	return null if t0 >= t1 else [a + d * t0, a + d * t1]
