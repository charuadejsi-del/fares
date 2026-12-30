class_name Gfx
## Choix du rendu : PC = Forward+ (version Windows), sinon rendu compatible (site, telephone).
static var PC: bool = RenderingServer.get_current_rendering_method() == "forward_plus" or OS.get_environment("DZ_PC") != ""      # variable reservee aux tests sans affichage
## modeles complets presents : programme Windows et site ouvert sur un ordinateur
static var HQ: bool = PC or ResourceLoader.exists("res://models/symbol_0.glb")
