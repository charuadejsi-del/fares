class_name Gfx
## Choix du rendu : PC = Forward+ (version Windows), sinon rendu compatible (site, telephone).
static var PC: bool = RenderingServer.get_current_rendering_method() == "forward_plus"
