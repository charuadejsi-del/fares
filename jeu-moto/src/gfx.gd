class_name Gfx
## Choix du rendu : PC = Forward+ (version Windows), sinon rendu compatible (site, telephone).
static var PC: bool = RenderingServer.get_current_rendering_method() == "forward_plus" or OS.get_environment("DZ_PC") != ""      # variable reservee aux tests sans affichage
## grand parc de vehicules, garage et effets : programme Windows et site ouvert sur un ordinateur (le paquet du telephone n'a pas ces modeles)
static var HQ: bool = PC or ResourceLoader.exists("res://models/expert_1.glb")
static var WEB: bool = OS.has_feature("web")
## descendre, marcher, parler face a face : partout ou les personnages et la marche sont dans le paquet
static var PIED: bool = PC or ResourceLoader.exists("res://models/agents/m20.scn") and FileAccess.file_exists("res://models/rider/marche.bin")
## mode leger demande par la page du site apres une panne de memoire graphique
static var LEGER: bool = "--leger" in OS.get_cmdline_user_args()
## textes geants : chaque taille de police occupe sa propre image en memoire graphique (2 Mo au-dela de 64). Hors PC, on ecrit en 60 et on agrandit.
const POLICE := 60
static func police(l: Label3D) -> void:
	if not PC and l.font_size > POLICE: l.pixel_size *= float(l.font_size) / POLICE; l.font_size = POLICE
## nombres dans une phrase arabe : isoles de gauche a droite, sinon « 12 500 » s'affiche « 500 12 »
static var _re: RegEx; static var _nb := {}
static func nombres(t: String) -> String:
	if _nb.has(t): return _nb[t]
	if _re == null: _re = RegEx.new(); _re.compile("[-+−]?\\d(?:[\\d  .,:/×-]*\\d)?%?")
	var ar := false; var chi := false
	for i in t.length(): var u := t.unicode_at(i); ar = ar or u >= 0x600 and u < 0x700; chi = chi or u >= 48 and u < 58
	var o := _re.sub(t, "\u2066$0\u2069", true) if ar and chi else t
	if _nb.size() > 900: _nb.clear()
	_nb[t] = o; return o
static func ecrit(c: CanvasItem, f: Font, o: Vector2, t: String, sz: int, col: Color) -> void:
	t = nombres(t)
	if PC or sz <= POLICE: c.draw_string(f, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col); return
	var b: Transform2D = c.get("B0") if "B0" in c else Transform2D.IDENTITY      # agrandissement general de l'interface
	c.draw_set_transform_matrix(b * Transform2D(0.0, Vector2.ONE * (float(sz) / POLICE), 0.0, o)); c.draw_string(f, Vector2.ZERO, t, HORIZONTAL_ALIGNMENT_LEFT, -1, POLICE, col); c.draw_set_transform_matrix(b)
## nombre d'exemplaires affiches. A zero, l'objet est masque : le rendu compatible (site, telephone) dessinait quand meme le modele une fois,
## soit une centaine de modeles inutiles et 290 000 triangles par image
static func compte(mm: MultiMesh, n: int) -> void:
	if mm.visible_instance_count == n: return
	mm.visible_instance_count = n; (mm.get_meta("mi") as Node3D).visible = n > 0
static func suit(mm: MultiMesh, mi: MultiMeshInstance3D) -> void: mm.visible_instance_count = 0; mm.set_meta("mi", mi); mi.visible = false
## chronometre du demarrage : site (console du navigateur) ou variable DZ_CHRONO
static var _t0 := 0
static func marque(n: String) -> void:
	if not OS.has_feature("web") and OS.get_environment("DZ_CHRONO") == "": return
	var t := Time.get_ticks_msec(); print("CHRONO %5d ms  %s" % [t - _t0, n]); _t0 = t
