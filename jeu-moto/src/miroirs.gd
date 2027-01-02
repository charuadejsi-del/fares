class_name Miroirs
extends Node3D
## Retroviseurs de la voiture, vus de la place du conducteur. Une seule camera regarde derriere la voiture, une image sur deux ;
## les trois glaces y cherchent chacune leur reflet (shaders/miroir.gdshader). Eteint hors de l'habitacle, et reglable dans la pause.
static var ACTIF := 1
const CHAMP := 100.0; const TAILLE := Vector2i(1152, 432)
const VISEE := {G = Vector3(-0.11, -0.04, 1.0), D = Vector3(0.14, -0.04, 1.0), C = Vector3(0.0, -0.02, 1.0)}      # ou le conducteur regle chaque glace
var a: Auto; var vp: SubViewport; var cam: Camera3D; var n := 0; var env_t := 0.0; var glaces: Array = []; var on := false; var mi_g: MeshInstance3D = null
func _init(auto: Auto) -> void:
	a = auto; vp = SubViewport.new(); vp.size = TAILLE; vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; vp.use_hdr_2d = true; vp.msaa_3d = Viewport.MSAA_DISABLED; vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA; vp.positional_shadow_atlas_size = 0; vp.mesh_lod_threshold = 5.0; vp.handle_input_locally = false; add_child(vp)
	cam = Camera3D.new(); cam.keep_aspect = Camera3D.KEEP_WIDTH; cam.fov = CHAMP; cam.near = 0.1; cam.far = 190.0; vp.add_child(cam)
	var R: Dictionary = a.hd.get("retro", {}); var th := tan(deg_to_rad(CHAMP * 0.5)); var oe := a.oeil()
	for z in R:
		var P: Array = R[z]; if P.size() < 9: continue
		var V := PackedVector3Array(); var lo := Vector3.INF; var hi := -Vector3.INF
		for i in range(0, P.size(), 3): var q := Vector3(P[i], P[i + 1], P[i + 2]); V.append(q); lo = lo.min(q); hi = hi.max(q)
		var c := (lo + hi) * 0.5; var d := (c - oe).normalized(); var ax := ((VISEE[z] as Vector3).normalized() - d).normalized(); for i in V.size(): V[i] += Vector3(0, 0, 0.007)
		var A := []; A.resize(Mesh.ARRAY_MAX); A[Mesh.ARRAY_VERTEX] = V; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A)
		var s := ShaderMaterial.new(); s.shader = load("res://shaders/miroir.gdshader"); s.set_shader_parameter("centre", c); s.set_shader_parameter("axe_m", ax); s.set_shader_parameter("courbe", 0.0 if z == "C" else 0.75); s.set_shader_parameter("champ", Vector2(th, th * TAILLE.y / float(TAILLE.x))); s.set_shader_parameter("teinte", 0.72 if z == "C" else 0.82)
		var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = s; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.layers = Reflets.COUCHE; mi.visible = false; glaces.append(mi)
		if z == "G" and a.porte_n != null: a.porte_n.add_child(mi); mi_g = mi      # il part avec la porte
		else: add_child(mi)
func _ready() -> void:
	for g in glaces: (g.material_override as ShaderMaterial).set_shader_parameter("vue", vp.get_texture())
func tick(dt: float, dedans: bool) -> void:
	var w := dedans and ACTIF > 0 and not glaces.is_empty() and is_inside_tree()
	if w != on:
		on = w; n = 0; env_t = 0.0; for g in glaces: g.visible = on
		if not on: vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if not on: return
	if mi_g != null: mi_g.transform = a.b.chassis.transform      # la porte est accrochee au vehicule, sa tole suit les ressorts dans le shader : la glace doit suivre aussi, sinon elle passe derriere son boitier
	env_t -= dt
	if env_t <= 0.0:      # meme ciel et meme lumiere que la rue, sans les effets couteux ; l'image reste lineaire, la camera principale fait le rendu final
		env_t = 1.5; var e0: Environment = get_world_3d().environment
		if e0 != null:
			var e: Environment = e0.duplicate(); e.ssao_enabled = false; e.ssil_enabled = false; e.ssr_enabled = false; e.sdfgi_enabled = false; e.glow_enabled = false; e.volumetric_fog_enabled = false; e.adjustment_enabled = false; e.tonemap_mode = Environment.TONE_MAPPER_LINEAR; e.tonemap_exposure = 1.0; e.tonemap_white = 1.0; cam.environment = e
	cam.global_transform = a.b.chassis.global_transform.orthonormalized() * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1.16, a.hl + 0.06))
	if n % 2 == 0: vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	n += 1
