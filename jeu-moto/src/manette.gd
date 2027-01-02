class_name Manette
extends Node
## Manette (DualShock 4, DualSense, Xbox) : conduite progressive, tous les menus au curseur ou a la croix, vibrations.
## Conduite : sticks fixes (guidon, camera), tous les boutons au choix du joueur (commandes.gd).
var g: Node; var cur := Vector2.INF; var vib := 0.0; var utilisee := false; var montre := false; var axe := {}; var _h0 := 0.0
func setup(m: Node) -> void: g = m; Input.joy_connection_changed.connect(func(_i, on): montre = false; axe = {}; if not on: utilisee = false; Commandes.actif = false)
static func la() -> int: var L := Input.get_connected_joypads(); return L[0] if not L.is_empty() else -1
func _choix() -> bool: return g.hawma.actif and not g.hawma.recit.choix.is_empty() and g.hud.mode == "play"
func _menu() -> bool: return not g.hud.mode in ["play"]
func _touche(k: int) -> void:      # la manette parle le meme langage que le clavier
	for on in [true, false]: var e := InputEventKey.new(); e.device = MOI; e.physical_keycode = k; e.keycode = k; e.pressed = on; Input.parse_input_event(e)
func _clic(on: bool) -> void:
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = on; e.position = cur; e.global_position = cur; Input.parse_input_event(e)
const MOI := 77      # touches envoyees par la manette : elles ne rendent pas la main au clavier
func _input(e: InputEvent) -> void:
	if g == null or g.hud == null or g.boot != null: return
	if e is InputEventKey and e.pressed and e.device != MOI: utilisee = false; Commandes.actif = false
	if e is InputEventJoypadMotion:
		if absf(e.axis_value) > 0.3: _active()
		if e.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:      # une gachette sert aussi de bouton
			var av: bool = axe.get(e.axis, false); var on: bool = e.axis_value > (0.35 if av else 0.55); if on != av: axe[e.axis] = on; _code(100 + e.axis, on)
		return
	if not e is InputEventJoypadButton: return
	_active(); _code(e.button_index, e.pressed)
func _code(b: int, on: bool) -> void:
	var mode: String = g.hud.mode; var H: Hud = g.hud
	if H.attente != "":      # page « المانيطة » : le prochain bouton est pour cette action
		if on and H.attente_t > 0.22: H.prend_bouton(b); get_viewport().set_input_as_handled()
		elif not on and b == JOY_BUTTON_A and cur != Vector2.INF: _clic(false)
		return
	var Q := Commandes.qui(b); if "klaxon" in Q: g.klaxonne(on and mode == "play"); if mode == "play": return
	if mode == "menu" and g.hangar != null and g.hangar.visible and g.hangar.etat != "choix": return      # la manette passe la presentation (main.gd)
	if (_menu() or H.cmd) and b == JOY_BUTTON_A and (mode != "tel" or g.hawma.tel.sel < 0):
		if cur == Vector2.INF: cur = Vector2(DisplayServer.window_get_size()) * 0.5
		_clic(on); get_viewport().set_input_as_handled(); return
	if not on: return
	if _choix() and b in [JOY_BUTTON_A, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
		var R: Recit = g.hawma.recit
		if b == JOY_BUTTON_A: R.repond(maxi(0, R.sel))
		else: R.sel = posmod(R.sel + (1 if b == JOY_BUTTON_DPAD_DOWN else -1), R.choix.size()) if R.sel >= 0 else 0
	elif _menu() or H.cmd:      # dans les menus, les boutons sont toujours les memes
		match b:
			JOY_BUTTON_START, JOY_BUTTON_B: _touche(KEY_ESCAPE)
			JOY_BUTTON_A: _touche(KEY_ENTER)
			JOY_BUTTON_Y: if mode == "tel": _touche(KEY_TAB)
			JOY_BUTTON_BACK, JOY_BUTTON_TOUCHPAD: if mode == "map": _touche(KEY_M)
			JOY_BUTTON_DPAD_UP: _touche(KEY_UP)
			JOY_BUTTON_DPAD_DOWN: _touche(KEY_DOWN)
			JOY_BUTTON_DPAD_LEFT: _touche(KEY_LEFT)
			JOY_BUTTON_DPAD_RIGHT: _touche(KEY_RIGHT)
			_: if mode == "tel" and "tel" in Q: _touche(KEY_TAB)
	else:
		if b == JOY_BUTTON_TOUCHPAD and Q.is_empty(): Q = ["carte"]
		var faits := []
		for z: String in Q:
			var k: int = {pause = KEY_ESCAPE, carte = KEY_M, parle = KEY_E, essence = KEY_E, service = KEY_N if not g.hawma.marques.ici.is_empty() else KEY_B, cam = KEY_C, pied = KEY_F, tel = KEY_TAB, route = KEY_R, aide = KEY_I, remorque = KEY_T, livr = KEY_J}.get(z, 0)
			if z == "derriere": g.orb = 0.0; g.orp = 0.0; g.zoom = 1.0
			if z == "essence" and not "parle" in Q and not g.atelier.a_portee(): g.hud.say("قرّب للمحطة باش تعمّر", Color.WHITE, 1.6); continue
			if k != 0 and not k in faits: faits.append(k); _touche(k)
	get_viewport().set_input_as_handled()
func _active() -> void:
	utilisee = true; Commandes.actif = true
	if montre or g.hud.mode != "play": return
	var N := func(z: String) -> String: return Commandes.nom(Commandes.code(z))
	montre = true; g.hud.say("%s سرّع    %s فراني    %s اهبط    %s ليسانس واهدر    %s التيليفون" % [N.call("gaz"), N.call("frein"), N.call("pied"), N.call("essence"), N.call("tel")], Color.WHITE, 7.0)
func _process(dt: float) -> void:
	if g == null or g.hud == null or g.boot != null or g.headless: return
	var j := la(); if j < 0: return
	if _menu() or g.hud.cmd:      # curseur au stick gauche
		var v := Vector2(g._axis(JOY_AXIS_LEFT_X), g._axis(JOY_AXIS_LEFT_Y)); var W := Vector2(DisplayServer.window_get_size())
		if v != Vector2.ZERO: if cur == Vector2.INF: cur = W * 0.5
		if v != Vector2.ZERO: cur = (cur + v * v.length() * W.y * 1.15 * dt).clamp(Vector2.ZERO, W - Vector2.ONE); Input.warp_mouse(cur); if g.hud.mode == "tel": g.hawma.tel.sel = -1
		if g.hud.mode == "map" and g.hud.pv != null and g._axis(JOY_AXIS_RIGHT_X) != 0.0: g.hud.pv.tourne(Vector2(-g._axis(JOY_AXIS_RIGHT_X) * 330.0 * dt, 0))
		var z: float = g._axis(JOY_AXIS_RIGHT_Y); if z != 0.0: _h0 += dt; if z != 0.0 and _h0 > 0.09: _h0 = 0.0; var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_WHEEL_DOWN if z > 0.0 else MOUSE_BUTTON_WHEEL_UP; e.pressed = true; e.position = cur if cur != Vector2.INF else W * 0.5; Input.parse_input_event(e)
		return
	cur = Vector2.INF
	# vibrations : chocs, chute, bordures, roue qui glisse
	vib = maxf(0.0, vib - dt); var B: Bike = g.bike; if not utilisee: return
	if B.hit_force > 1.2 and vib <= 0.0: vib = 0.18; Input.start_joy_vibration(j, 0.3, clampf(B.hit_force / 8.0, 0.25, 1.0), 0.22)
	elif B.fall > 0.0 and B.fall < 0.4 and vib <= 0.0: vib = 0.5; Input.start_joy_vibration(j, 0.8, 1.0, 0.6)
	elif absf(B.zfv) > 0.9 and absf(B.v) > 3.0 and vib <= 0.0: vib = 0.14; Input.start_joy_vibration(j, 0.25, 0.35, 0.12)
	elif maxf(B.skid_f, B.skid_r) > 0.3 and absf(B.v) > 3.0 and vib <= 0.0: vib = 0.12; Input.start_joy_vibration(j, 0.45, 0.15, 0.14)
