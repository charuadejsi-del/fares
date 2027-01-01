class_name Manette
extends Node
## Manette (DualShock 4, DualSense, Xbox) : conduite progressive, tous les menus au curseur ou a la croix, vibrations.
## Conduite : R2 gaz, L2 frein, stick gauche guidon, stick droit camera, R1 roue arriere, L1 klaxon,
## croix parler / valider, rond service, carre camera, triangle telephone, haut indication, gauche service de livraison, Share carte, Options pause, R3 camera derriere, L3 retour sur la route.
var g: Node; var cur := Vector2.INF; var vib := 0.0; var utilisee := false; var montre := false; var axe := {}; var _h0 := 0.0
func setup(m: Node) -> void: g = m; Input.joy_connection_changed.connect(func(_i, on): montre = false; if not on: utilisee = false)
static func la() -> int: var L := Input.get_connected_joypads(); return L[0] if not L.is_empty() else -1
func _choix() -> bool: return g.hawma.actif and not g.hawma.recit.choix.is_empty() and g.hud.mode == "play"
func _menu() -> bool: return not g.hud.mode in ["play"]
func _touche(k: int) -> void:      # la manette parle le meme langage que le clavier
	for on in [true, false]: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = on; Input.parse_input_event(e)
func _clic(on: bool) -> void:
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = on; e.position = cur; e.global_position = cur; Input.parse_input_event(e)
func _input(e: InputEvent) -> void:
	if g == null or g.hud == null or g.boot != null: return
	if e is InputEventJoypadMotion and absf(e.axis_value) > 0.3: _active()
	if not e is InputEventJoypadButton: return
	_active(); var b: int = e.button_index; var on: bool = e.pressed; var mode: String = g.hud.mode
	if b == JOY_BUTTON_LEFT_SHOULDER: g.klaxonne(on and mode == "play"); return
	if mode == "menu" and g.hangar != null and g.hangar.visible and g.hangar.etat != "choix": return      # la manette passe la presentation (main.gd)
	if _menu() and b == JOY_BUTTON_A and (mode != "tel" or g.hawma.tel.sel < 0):
		if cur == Vector2.INF: cur = Vector2(DisplayServer.window_get_size()) * 0.5
		_clic(on); get_viewport().set_input_as_handled(); return
	if not on: return
	match b:
		JOY_BUTTON_START: _touche(KEY_ESCAPE)
		JOY_BUTTON_BACK, JOY_BUTTON_TOUCHPAD: _touche(KEY_M)
		JOY_BUTTON_A:
			if _choix(): g.hawma.recit.repond(maxi(0, g.hawma.recit.sel))
			elif mode == "tel": _touche(KEY_ENTER)
			elif mode == "play": _touche(KEY_E)
		JOY_BUTTON_B: _touche((KEY_N if not g.hawma.marques.ici.is_empty() else KEY_B) if mode == "play" else KEY_ESCAPE)
		JOY_BUTTON_X: if mode == "play": _touche(KEY_C)
		JOY_BUTTON_Y: if mode in ["play", "tel"]: _touche(KEY_F if mode == "play" and (g.invite_on() or g.vis is Balade) else KEY_TAB if mode == "tel" or g.hawma.actif else KEY_F)
		JOY_BUTTON_LEFT_STICK: if mode == "play": _touche(KEY_R)
		JOY_BUTTON_RIGHT_STICK:
			if g.hawma.actif and mode == "play": _touche(KEY_F)      # en campagne, Triangle ouvre le telephone
			else: g.orb = 0.0; g.orp = 0.0; g.zoom = 1.0
		JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
			if _choix():
				var R: Recit = g.hawma.recit; if b in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]: R.sel = posmod(maxi(R.sel, 0) + (1 if b == JOY_BUTTON_DPAD_DOWN else -1) if R.sel >= 0 else 0, R.choix.size())
			elif _menu(): _touche({JOY_BUTTON_DPAD_UP: KEY_UP, JOY_BUTTON_DPAD_DOWN: KEY_DOWN, JOY_BUTTON_DPAD_LEFT: KEY_LEFT, JOY_BUTTON_DPAD_RIGHT: KEY_RIGHT}[b])
			elif b == JOY_BUTTON_DPAD_UP: _touche(KEY_I)
			elif b == JOY_BUTTON_DPAD_DOWN: _touche(KEY_T)
			elif b == JOY_BUTTON_DPAD_RIGHT: _touche(KEY_G)
			elif b == JOY_BUTTON_DPAD_LEFT: _touche(KEY_J)
	get_viewport().set_input_as_handled()
func _active() -> void:
	utilisee = true
	if not montre and g.hud.mode == "play": montre = true; g.hud.say("R2 سرّع   L2 فراني   X اهدر   O خدمة   △ التيليفون   □ الكاميرا   L1 كلاكسون   R1 ويلي", Color.WHITE, 7.0)
func _process(dt: float) -> void:
	if g == null or g.hud == null or g.boot != null or g.headless: return
	var j := la(); if j < 0: return
	if _menu():      # curseur au stick gauche
		var v := Vector2(g._axis(JOY_AXIS_LEFT_X), g._axis(JOY_AXIS_LEFT_Y)); var W := Vector2(DisplayServer.window_get_size())
		if v != Vector2.ZERO: if cur == Vector2.INF: cur = W * 0.5
		if v != Vector2.ZERO: cur = (cur + v * v.length() * W.y * 1.15 * dt).clamp(Vector2.ZERO, W - Vector2.ONE); Input.warp_mouse(cur); if g.hud.mode == "tel": g.hawma.tel.sel = -1
		var z: float = g._axis(JOY_AXIS_RIGHT_Y); if z != 0.0: _h0 += dt; if z != 0.0 and _h0 > 0.09: _h0 = 0.0; var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_WHEEL_DOWN if z > 0.0 else MOUSE_BUTTON_WHEEL_UP; e.pressed = true; e.position = cur if cur != Vector2.INF else W * 0.5; Input.parse_input_event(e)
		return
	cur = Vector2.INF
	# vibrations : chocs, chute, bordures, roue qui glisse
	vib = maxf(0.0, vib - dt); var B: Bike = g.bike; if not utilisee: return
	if B.hit_force > 1.2 and vib <= 0.0: vib = 0.18; Input.start_joy_vibration(j, 0.3, clampf(B.hit_force / 8.0, 0.25, 1.0), 0.22)
	elif B.fall > 0.0 and B.fall < 0.4 and vib <= 0.0: vib = 0.5; Input.start_joy_vibration(j, 0.8, 1.0, 0.6)
	elif absf(B.zfv) > 0.9 and absf(B.v) > 3.0 and vib <= 0.0: vib = 0.14; Input.start_joy_vibration(j, 0.25, 0.35, 0.12)
	elif maxf(B.skid_f, B.skid_r) > 0.3 and absf(B.v) > 3.0 and vib <= 0.0: vib = 0.12; Input.start_joy_vibration(j, 0.45, 0.15, 0.14)
