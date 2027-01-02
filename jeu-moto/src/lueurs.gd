class_name Lueurs
extends Node
## Nuit, version PC : tous les lampadaires a 250 m a la ronde eclairent la rue, les trottoirs et le bas des facades.
## Une petite carte vue de dessus additionne leur lumiere (une image de temps en temps) ; les shaders de la ville la lisent. Aucune lampe 3D de plus.
const T := 512.0; const PX := 512; const R := 27.0; const MAX := 1400; const MATS := ["imm", "sol", "pelouse", "trot_b", "trot_d", "marque"]
var city: City; var vp: SubViewport; var mm: MultiMesh; var cen := Vector2(INF, INF); var n := -1; var o := Vector2.ZERO
func setup(c: City) -> void:
	city = c; vp = SubViewport.new(); vp.size = Vector2i(PX, PX); vp.disable_3d = true; vp.transparent_bg = true; vp.use_hdr_2d = true; vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS; vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(vp)
	var q := QuadMesh.new(); q.size = Vector2(2, 2) * R * PX / T; mm = MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_2D; mm.use_custom_data = true; mm.mesh = q; mm.instance_count = MAX; mm.visible_instance_count = 0
	var i := MultiMeshInstance2D.new(); i.multimesh = mm; var m := ShaderMaterial.new(); m.shader = load("res://shaders/lueur_carte.gdshader"); m.set_shader_parameter("ech", T / PX); i.material = m; vp.add_child(i)
	for k in MATS: if city.M.has(k): city.M[k].set_shader_parameter("lueurs", vp.get_texture())
func force(f: float) -> void:
	for k in MATS: if city.M.has(k): city.M[k].set_shader_parameter("lueur_o", Vector4(o.x, o.y, T, f))
## appele quelques fois par seconde la nuit : la carte n'est refaite que si le joueur a avance ou si de nouvelles rues sont apparues
func tick(p: Vector3, nuit: float) -> void:
	if nuit <= 0.02: return
	var c := Vector2(snappedf(p.x, 48.0), snappedf(p.z, 48.0)); var k := 0; for t in city.tiles.values(): if t.stage == 2: k += t.lamps.size()
	if c != cen or k != n:
		cen = c; n = k; o = c - Vector2(T, T) * 0.5; var j := 0; var s := PX / T; var h := T * 0.5 + R
		for t in city.tiles.values():
			if t.stage != 2: continue
			for q in t.lamps: if j < MAX and absf(q.x - c.x) < h and absf(q.z - c.y) < h: mm.set_instance_transform_2d(j, Transform2D(0.0, (Vector2(q.x, q.z) - o) * s)); mm.set_instance_custom_data(j, Color(1, 0, 0, 0)); j += 1
		for q in city.lamp_pts: if j < MAX and absf(q.x - c.x) < h and absf(q.z - c.y) < h: mm.set_instance_transform_2d(j, Transform2D(0.0, (Vector2(q.x, q.z) - o) * s)); mm.set_instance_custom_data(j, Color(1, 0, 0, 0)); j += 1
		mm.visible_instance_count = j; vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	force(1.25 * nuit)
