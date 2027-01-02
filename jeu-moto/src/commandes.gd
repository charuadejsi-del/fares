class_name Commandes
extends RefCounted
## Boutons de la manette : chaque action a le sien, choisi par le joueur (pause ou garage, « المانيطة ») et garde d'une partie a l'autre.
## Un code sous 100 est un bouton ; 100 et plus est une gachette (100 + axe).
const L2 := 100 + JOY_AXIS_TRIGGER_LEFT
const R2 := 100 + JOY_AXIS_TRIGGER_RIGHT
## action, nom, touche du clavier, bouton d'origine
const LISTE := [
	["gaz", "القاز / اجري", "↑", R2],
	["frein", "الفران / اللور", "↓", L2],
	["main", "فران اليد / ويلي / انقز", "Space", JOY_BUTTON_RIGHT_SHOULDER],
	["klaxon", "الكلاكسون", "H", JOY_BUTTON_LEFT_SHOULDER],
	["pied", "اهبط / اركب", "F", JOY_BUTTON_Y],
	["essence", "عمّر ليسانس", "E", JOY_BUTTON_A],
	["parle", "اهدر / أكّد", "E", JOY_BUTTON_A],
	["service", "ابدا مهمة / خدمة", "N / B", JOY_BUTTON_B],
	["cam", "بدّل الكاميرا", "C", JOY_BUTTON_X],
	["derriere", "رجّع الكاميرا للور", "", JOY_BUTTON_RIGHT_STICK],
	["tel", "التيليفون", "Tab", JOY_BUTTON_DPAD_UP],
	["livr", "خدمة توصيل", "J", JOY_BUTTON_DPAD_LEFT],
	["aide", "وين نروح؟", "I", JOY_BUTTON_DPAD_RIGHT],
	["remorque", "القاطرة", "T", JOY_BUTTON_DPAD_DOWN],
	["route", "ارجع للطريق", "R", JOY_BUTTON_LEFT_STICK],
	["carte", "الخريطة", "M", JOY_BUTTON_BACK],
	["pause", "استراحة", "Esc", JOY_BUTTON_START]]
## touche du clavier citee dans une phrase -> action
const TOUCHE := {E = "parle", ENTER = "parle", G = "parle", F = "pied", N = "service", B = "service", I = "aide", J = "livr", T = "remorque", TAB = "tel", M = "carte", C = "cam", R = "route", SPACE = "main", H = "klaxon", SHIFT = "gaz", ESC = "pause"}
static var C := {}      # action -> code choisi
static var actif := false      # la manette est l'outil du moment : l'ecran cite ses boutons
static func origine(id: String) -> int:
	for q in LISTE: if q[0] == id: return q[3]
	return -1
static func code(id: String) -> int: return int(C.get(id, origine(id)))
static func lit(d) -> void:
	C = {}
	if d is Dictionary:
		for k in d: if origine(str(k)) >= 0: C[str(k)] = int(d[k])
## le bouton change de main : l'action qui l'avait prend l'ancien (le plein et la parole peuvent partager le leur)
static func met(id: String, c: int) -> void:
	var av := code(id)
	for q in LISTE:
		var z: String = q[0]; if z == id or code(z) != c or [z, id] in [["parle", "essence"], ["essence", "parle"]]: continue
		C[z] = av
	C[id] = c
static func qui(c: int) -> Array:
	var L := []; for q in LISTE: if code(q[0]) == c: L.append(q[0])
	return L
## --- noms ---
static func _xbox() -> bool: var L := Input.get_connected_joypads(); var n := Input.get_joy_name(L[0]).to_lower() if not L.is_empty() else ""; return n.contains("xbox") or n.contains("xinput")
static func nom(c: int) -> String:
	var x := _xbox()
	match c:
		R2: return "RT" if x else "R2"
		L2: return "LT" if x else "L2"
		JOY_BUTTON_A: return "A" if x else "X"
		JOY_BUTTON_B: return "B" if x else "دائرة"
		JOY_BUTTON_X: return "X" if x else "مربع"
		JOY_BUTTON_Y: return "Y" if x else "مثلث"
		JOY_BUTTON_LEFT_SHOULDER: return "LB" if x else "L1"
		JOY_BUTTON_RIGHT_SHOULDER: return "RB" if x else "R1"
		JOY_BUTTON_LEFT_STICK: return "L3"
		JOY_BUTTON_RIGHT_STICK: return "R3"
		JOY_BUTTON_BACK: return "View" if x else "Share"
		JOY_BUTTON_START: return "Menu" if x else "Options"
		JOY_BUTTON_TOUCHPAD: return "Touchpad"
		JOY_BUTTON_GUIDE: return "PS" if not x else "Xbox"
		JOY_BUTTON_DPAD_UP: return "سهم فوق"
		JOY_BUTTON_DPAD_DOWN: return "سهم تحت"
		JOY_BUTTON_DPAD_LEFT: return "سهم يسار"
		JOY_BUTTON_DPAD_RIGHT: return "سهم يمين"
	return "زر %d" % c
## nom a afficher pour une touche du clavier : elle-meme, ou le bouton de la manette
static func t(k: String, essence := false) -> String:
	if not actif: return k
	var a: String = "essence" if essence else TOUCHE.get(k.to_upper(), ""); return nom(code(a)) if a != "" else k
static var _re: RegEx = null
static func phrase(s: String) -> String:
	if not actif or s.length() < 4: return s
	if _re == null: _re = RegEx.new(); _re.compile("(?<=اضغط )(Space|Tab|TAB|Shift|ENTER|Esc|ESC|[A-Z])(?![A-Za-z0-9])|(?<![A-Za-z0-9])[EFNBIJTGMCRH](?=:)")
	var o := ""; var i := 0
	for m in _re.search_all(s): o += s.substr(i, m.get_start() - i) + t(m.get_string(), s.contains("تعمّر")); i = m.get_end()
	return o + s.substr(i)
