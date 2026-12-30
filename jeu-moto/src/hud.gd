class_name Hud
extends Control
## Affichage et commandes tactiles (dessines en vectoriel, nets sur tous les ecrans).
signal pressed(id: String)
var font: Font = load("res://assets/Tajawal-Bold.ttf")
var cover: Texture2D = load("res://assets/cover.jpg")
var game: Node
var mode := "menu"
var touches := {}            # index -> id
var keys := {}
var msg := ""; var msg_t := 0.0; var msg_c := Color.WHITE
var pops: Array = []        # [texte, age]
var draws := 0              # nombre de dessins, verifie par le test automatique
var btn := {}
## ordinateur (programme Windows ou navigateur de bureau) : pas de boutons tactiles a l'ecran
var desk: bool = Gfx.PC or OS.has_feature("windows") or (OS.has_feature("web") and str(JavaScriptBridge.eval("matchMedia('(pointer: coarse)').matches ? 'doigt' : 'souris'")) != "doigt")
var hint := 14.0
const KEYS := "الأسهم: القيادة    مسافة: ويلي    C: الكاميرا    H: المنبه    Esc: استراحة    F11: ملء الشاشة"
const CREDITS := ["المصادر", "سكوتر BMW C 600: AXL Visual & Design (CC BY 4.0)", "Golf IV: Fratzica (CC BY 4.0)   —   حافلة تويوتا: Belmihoub (Sketchfab)", "الشخصيات: Microsoft Rocketbox (MIT)   —   الأشجار: ez-tree, Daniel Greenheck (MIT)", "المحرك: Godot Engine (MIT)   —   القائمة الكاملة في ملف CREDITS.txt"]
var cred := false
const GOLD := Color(1.0, 0.74, 0.26)
const INK := Color(0.035, 0.045, 0.07)

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE

func layout() -> void:
	var s := size; btn = {}
	if mode == "menu":
		btn.start = [Vector2(s.x - 250, s.y * 0.56), Vector2(360, 86)]
		btn.time = [Vector2(s.x - 345, s.y * 0.56 + 104), Vector2(170, 64)]
		btn.rain = [Vector2(s.x - 155, s.y * 0.56 + 104), Vector2(170, 64)]
		btn.qual = [Vector2(s.x - 303, s.y * 0.56 + 182), Vector2(254, 64)]; btn.fps = [Vector2(s.x - 113, s.y * 0.56 + 182), Vector2(86, 64)]; btn.cred = [Vector2(92, s.y - 44), Vector2(132, 48)]
	elif mode == "pause":
		btn.resume = [s / 2 + Vector2(0, -70), Vector2(340, 78)]; btn.time = [s / 2 + Vector2(-88, 22), Vector2(164, 66)]; btn.rain = [s / 2 + Vector2(88, 22), Vector2(164, 66)]; btn.qual = [s / 2 + Vector2(-46, 98), Vector2(248, 66)]; btn.fps = [s / 2 + Vector2(128, 98), Vector2(84, 66)]; btn.menu = [s / 2 + Vector2(0, 174), Vector2(340, 66)]
	else:
		if desk: btn.cam = [Vector2(s.x - 132, 54), 32.0]; btn.pause = [Vector2(s.x - 54, 54), 32.0]; return
		btn.left = [Vector2(118, s.y - 128), 78.0]; btn.right = [Vector2(296, s.y - 128), 78.0]
		btn.gas = [Vector2(s.x - 122, s.y - 150), 92.0]; btn.brake = [Vector2(s.x - 318, s.y - 108), 68.0]
		btn.wheelie = [Vector2(s.x - 300, s.y - 258), 46.0]; btn.horn = [Vector2(s.x - 92, s.y - 318), 40.0]
		btn.cam = [Vector2(s.x - 132, 54), 32.0]; btn.pause = [Vector2(s.x - 54, 54), 32.0]

func _hit(p: Vector2) -> String:
	for k in btn:
		var b = btn[k]
		if b[1] is Vector2: if Rect2(b[0] - b[1] / 2, b[1]).grow(8).has_point(p): return k
		if b[1] is float: if p.distance_to(b[0]) < b[1] * 1.18: return k
	return ""

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if desk and e.device != InputEvent.DEVICE_ID_EMULATION and not Gfx.PC: desk = false      # vrai doigt sur l'ecran
		var p: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * e.position
		if e.pressed:
			var id := _hit(p); touches[e.index] = id
			if id != "" and not (id in ["left", "right", "gas", "brake", "wheelie"]): pressed.emit(id)
		else: touches.erase(e.index)
	elif e is InputEventScreenDrag:
		var id := _hit(e.position)
		if touches.get(e.index, "") in ["left", "right", ""] and id in ["left", "right"]: touches[e.index] = id

func held(id: String) -> bool:
	return touches.values().has(id)

func say(t: String, c := Color.WHITE, d := 3.0) -> void: msg = t; msg_c = c; msg_t = d
func pop(t: String) -> void:
	pops.append([t, 0.0])
	if pops.size() > 3: pops.pop_front()

func _process(dt: float) -> void:
	msg_t -= dt; size = get_viewport_rect().size; layout()
	if mode == "play": hint = maxf(0.0, hint - dt)
	for q in pops: q[1] += dt
	while not pops.is_empty() and pops[0][1] > 1.6: pops.pop_front()
	queue_redraw()        # a chaque image : sans cela l'ecran reste fige sur le menu

func text(p: Vector2, t: String, sz: int, c: Color, al := 1, shadow := true) -> void:
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var o := p - Vector2(w * [0.0, 0.5, 1.0][al], -sz * 0.34)
	if shadow: draw_string(font, o + Vector2(0, 2), t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(0, 0, 0, 0.55 * c.a))
	draw_string(font, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)

func panel(r: Rect2, c: Color, rad := 14) -> void:
	var sb := StyleBoxFlat.new(); sb.bg_color = c; sb.set_corner_radius_all(rad); sb.anti_aliasing = true; draw_style_box(sb, r)

func _button(id: String, label: String, main := false) -> void:
	var b = btn[id]; var r := Rect2(b[0] - b[1] / 2, b[1]); var dn := held(id)
	panel(r, (GOLD if main else Color(INK, 0.82)).darkened(0.15 if dn else 0.0), 16); text(b[0], label, 36 if main else 26, INK if main else Color.WHITE, 1, not main)

func _draw() -> void:
	draws += 1
	if btn.is_empty() or game == null: return
	match mode:
		"menu": _menu()
		"pause":
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.05, 0.66)); text(Vector2(size.x / 2, size.y / 2 - 180), "استراحة", 60, Color.WHITE)
			_button("resume", "تابع", true); _button("time", game.time_name()); _button("rain", "مطر: " + ("نعم" if game.rain else "لا")); _qual(); _button("menu", "القائمة الرئيسية")
		_: _play()

func _qual() -> void:
	_button("qual", "الجودة: " + game.quality_name()); _button("fps", "FPS")
	if game.show_fps: var b = btn.fps; draw_arc(b[0] + Vector2(b[1].x / 2 - 12, -b[1].y / 2 + 12), 5, 0, TAU, 14, GOLD, 5, true)

func _menu() -> void:
	var k := maxf(size.x / 1280.0, size.y / 853.0); var d := Vector2(1280, 853) * k
	draw_texture_rect(cover, Rect2((size - d) * Vector2(0.5, 0.55), d), false)
	var g := PackedVector2Array([Vector2(size.x * 0.45, 0), Vector2(size.x, 0), size, Vector2(size.x * 0.45, size.y)]); draw_polygon(g, PackedColorArray([Color(INK, 0), Color(INK, 0.78), Color(INK, 0.88), Color(INK, 0)]))
	var x := size.x - 70
	text(Vector2(x, size.y * 0.17), "DZAIR", 118, Color.WHITE, 2); text(Vector2(x, size.y * 0.17 + 100), "MOTO", 118, GOLD, 2)
	text(Vector2(x, size.y * 0.17 + 178), "وصّل الطلبيات في شوارع البهجة قبل نفاد الوقت", 25, Color(1, 1, 1, 0.92), 2)
	_button("start", "انطلق", true); _button("time", game.time_name()); _button("rain", "مطر: " + ("نعم" if game.rain else "لا"))
	_qual(); _button("cred", "المصادر")
	if cred:
		var r := Rect2(24, size.y - 330, 820, 246); panel(r, Color(INK, 0.92))
		for i in CREDITS.size(): text(Vector2(r.end.x - 26, r.position.y + 40 + i * 44), CREDITS[i], 30 if i == 0 else 21, GOLD if i == 0 else Color.WHITE, 2, false)
	if desk: text(Vector2(x, size.y - 34), KEYS, 18, Color(1, 1, 1, 0.75), 2)
	if game.best > 0: text(Vector2(x, size.y * 0.56 + 238), "أفضل رصيد: %d دج" % game.best, 24, GOLD, 2)

func _ring(p: Vector2, r: float, dn: bool, c := Color.WHITE) -> void:
	draw_circle(p, r, Color(INK, 0.62 if dn else 0.36)); draw_arc(p, r, 0, TAU, 48, Color(c, 0.95 if dn else 0.55), 3.0, true)

func _play() -> void:
	var b: Bike = game.bike
	if game.show_fps: text(Vector2(size.x - 344, 98), "%d FPS   min %d   %d%%" % [roundi(game.fps_now), roundi(game.fps_low), roundi(game.base_scale * 100)], 19, Color(1, 1, 1, 0.85), 0)
	# mini-carte
	var mc := Vector2(112, 112); var mr := 88.0; draw_circle(mc, mr + 4, Color(INK, 0.85)); draw_circle(mc, mr, Color(0.10, 0.13, 0.17, 0.95))
	var sc := 0.62; var R := Transform2D(b.yaw, Vector2.ZERO); var o := Vector2(b.position.x, b.position.z)
	var seg := func(a: Vector2, c: Vector2, w: float, col: Color):
		var p: Vector2 = R * ((a - o) * sc); var q: Vector2 = R * ((c - o) * sc); var u = _clip(p, q, mr - 3)
		if u: draw_line(mc + u[0], mc + u[1], col, w, true)
	seg.call(Vector2(20, -330), Vector2(20, 330), 6.0, Color(0.1, 0.35, 0.5))
	for x in City.XS: seg.call(Vector2(x, City.ZS[0]), Vector2(x, City.ZS[-1]), 8.0, Color(0.42, 0.45, 0.5))
	for z in City.ZS: seg.call(Vector2(City.XS[-1], z), Vector2(0, z), 8.0, Color(0.42, 0.45, 0.5))
	var hp: PackedVector3Array = game.city.hillroad.pts
	for i in range(0, hp.size() - 3, 3): seg.call(Vector2(hp[i].x, hp[i].z), Vector2(hp[i + 3].x, hp[i + 3].z), 7.0, Color(0.42, 0.45, 0.5))
	seg.call(Vector2(hp[-4].x, hp[-4].z), Vector2(Hill.EC.x, Hill.EC.y), 7.0, Color(0.42, 0.45, 0.5))
	var rt: PackedVector3Array = game.route
	for i in rt.size() - 1: seg.call(Vector2(rt[i].x, rt[i].z), Vector2(rt[i + 1].x, rt[i + 1].z), 5.0, GOLD)
	if game.target:
		var t: Vector2 = R * ((Vector2(game.target.pos.x, game.target.pos.z) - o) * sc); t = t.limit_length(mr - 8); draw_circle(mc + t, 8, INK); draw_circle(mc + t, 6, GOLD)
	draw_colored_polygon(PackedVector2Array([mc + Vector2(0, -10), mc + Vector2(7, 8), mc + Vector2(0, 4), mc + Vector2(-7, 8)]), Color.WHITE)
	# mission
	if game.target:
		var w := 470.0; var r := Rect2(size.x / 2 - w / 2, 18, w, 74); panel(r, Color(INK, 0.72))
		text(Vector2(r.end.x - 20, 42), ("خذ الطلبية من: " if game.stage == 0 else "وصّلها إلى: ") + game.target.name, 25, Color.WHITE, 2, false)
		var dist := Vector2(b.position.x - game.target.pos.x, b.position.z - game.target.pos.z).length()
		text(Vector2(r.end.x - 20, 73), "%d م" % int(dist), 21, GOLD, 2, false)
		if game.stage == 1:
			var tl: float = game.time_left; text(Vector2(r.position.x + 20, 57), "%d:%02d" % [int(tl) / 60, int(tl) % 60], 40, Color(1, 0.3, 0.22) if tl < 10 else Color.WHITE, 0, false)
	panel(Rect2(size.x - 344, 30, 166, 48), Color(INK, 0.72)); text(Vector2(size.x - 196, 54), "%d دج" % game.money, 30, GOLD, 2, false)
	for i in pops.size():
		var q = pops[i]; text(Vector2(size.x / 2, size.y - 190 - i * 36 - q[1] * 22.0), q[0], 30, Color(GOLD, clampf(1.7 - q[1], 0.0, 1.0)))
	# compteur
	var sp := b.shown * 3.6; var c := Vector2(size.x - 128.0, size.y - 104.0) if desk else Vector2(size.x * 0.5 - 168.0, size.y - 64); text(c + Vector2(0, -18), str(int(sp)), 66, Color.WHITE); text(c + Vector2(0, 28), "كم/س", 20, Color(1, 1, 1, 0.75))
	draw_arc(c + Vector2(0, -8), 74, PI * 0.8, PI * 2.2, 40, Color(INK, 0.55), 9, true); draw_arc(c + Vector2(0, -8), 74, PI * 0.8, PI * 0.8 + PI * 1.4 * clampf(sp / 125.0, 0, 1), 40, GOLD if sp < 100 else Color(1, 0.35, 0.2), 9, true)
	# commandes
	for id in ([] if desk else ["left", "right"]):
		var q = btn[id]; _ring(q[0], q[1], held(id)); var s := -1.0 if id == "left" else 1.0
		draw_polyline(PackedVector2Array([q[0] + Vector2(-12 * s, -28), q[0] + Vector2(16 * s, 0), q[0] + Vector2(-12 * s, 28)]), Color.WHITE, 9, true)
	if not desk: _touch_buttons()
	elif hint > 0.0: var ha := clampf(hint, 0.0, 1.0); panel(Rect2(size.x / 2 - 430, size.y - 64, 860, 42), Color(INK, 0.62 * ha)); text(Vector2(size.x / 2, size.y - 43), KEYS, 20, Color(1, 1, 1, 0.92 * ha), 1, false)
	var cm = btn.cam; _ring(cm[0], cm[1], held("cam")); draw_rect(Rect2(cm[0] - Vector2(14, 9), Vector2(28, 19)), Color.WHITE, false, 3); draw_circle(cm[0], 5, Color.WHITE)
	var ps = btn.pause; _ring(ps[0], ps[1], held("pause")); draw_rect(Rect2(ps[0] + Vector2(-10, -11), Vector2(6, 22)), Color.WHITE); draw_rect(Rect2(ps[0] + Vector2(4, -11), Vector2(6, 22)), Color.WHITE)
	if msg_t > 0.0:
		var al := clampf(msg_t * 2.0, 0, 1); text(Vector2(size.x / 2, size.y * 0.26), msg, 42, Color(msg_c, al))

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
