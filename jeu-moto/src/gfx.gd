class_name Gfx
## Choix du rendu : PC = Forward+ (version Windows), sinon rendu compatible (site, telephone).
static var PC: bool = RenderingServer.get_current_rendering_method() == "forward_plus" or OS.get_environment("DZ_PC") != ""      # variable reservee aux tests sans affichage
## grand parc de vehicules, garage et effets : programme Windows et site ouvert sur un ordinateur (le paquet du telephone n'a pas ces modeles)
static var HQ: bool = PC or ResourceLoader.exists("res://models/expert_1.glb")
static var WEB: bool = OS.has_feature("web")
## mode leger demande par la page du site apres une panne de memoire graphique
static var LEGER: bool = "--leger" in OS.get_cmdline_user_args()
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
