class_name Prechauffe
extends RefCounted
## Telephone et site : le rendu leger compile un programme par matiere, par facon de dessiner et par lumiere presente, au moment ou l'objet
## apparait ; en route, l'image se fige le temps de la compilation. Ici chaque matiere du jeu est dessinee une fois, en tout petit, derriere
## l'ecran de chargement. La version PC (Forward+) n'en a pas besoin.
const PAR := 5      # matieres preparees par image : la barre avance sans se figer
static var _cles := {}
## deux matieres aux memes reglages partagent le meme programme
static func cle(m: Material) -> String:
	if m == null: return "-"
	if _cles.has(m): return _cles[m]
	var c := ""
	if m is ShaderMaterial: c = "s%d" % (m.shader.get_rid().get_id() if m.shader != null else 0)
	else:
		for p in m.get_property_list():
			if not (p.usage & PROPERTY_USAGE_STORAGE) or p.name in ["resource_name", "render_priority", "resource_path"]: continue
			if p.type == TYPE_BOOL or p.type == TYPE_INT: c += "%d," % int(m.get(p.name))
			elif p.type == TYPE_OBJECT and p.name != "next_pass" and p.name != "script": c += "t" if m.get(p.name) != null else "_"
	if m.next_pass != null: c += "+" + cle(m.next_pass)
	_cles[m] = c; return c
## tout ce que le jeu peut dessiner, cache ou non : une entree par programme
static func inventaire(racine: Node, sauf: Node) -> Array:
	var vu := {}; var L := []; var P: Array = [racine]
	while not P.is_empty():
		var n: Node = P.pop_back()
		if n == sauf: continue
		P.append_array(n.get_children())
		if not n is GeometryInstance3D: continue
		var g: GeometryInstance3D = n
		if g is Label3D or g is SpriteBase3D:
			var c := "l"
			for k in ["shaded", "double_sided", "no_depth_test", "fixed_size", "alpha_cut", "billboard", "texture_filter"]: c += str(int(g.get(k)))
			if not vu.has(c): vu[c] = true; L.append({n = g})
			continue
		if g is GPUParticles3D:
			var c := "p" + cle(g.process_material) + cle(g.draw_pass_1.surface_get_material(0) if g.draw_pass_1 != null else null)
			if not vu.has(c): vu[c] = true; L.append({p = g})
			continue
		var lot := g is MultiMeshInstance3D or g is CPUParticles3D; var me: Mesh = (g.multimesh.mesh if g.multimesh != null else null) if g is MultiMeshInstance3D else g.mesh if g is MeshInstance3D or g is CPUParticles3D else null
		if me == null: continue
		var M := [g.material_overlay]
		for i in me.get_surface_count():
			var m: Material = g.material_override
			if m == null and g is MeshInstance3D and i < g.get_surface_override_material_count(): m = g.get_surface_override_material(i)
			M.append(m if m != null else me.surface_get_material(i))
		for m in M:
			if m == null: continue
			var c := ("m" if lot else "i") + cle(m)
			if not vu.has(c): vu[c] = {m = m, lot = lot, ombre = false}; L.append(vu[c])
			if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: vu[c].ombre = true
	return L
## jeu : main.gd ; avance(k) : part deja faite ; loin : deuxieme exemplaire hors du faisceau du phare, pour la nuit
static func lance(jeu: Node, avance: Callable, loin := false) -> int:
	var L := inventaire(jeu, jeu.hangar)
	var et := Degats.mat_part(); et.blend_mode = BaseMaterial3D.BLEND_MODE_ADD      # ce qui n'existe pas encore : trajet au sol, etincelles, fumee
	for q in [[jeu.route_mat, false], [et, true], [Degats.mat_part(), true]]: L.append({m = q[0], lot = q[1], ombre = false})
	var s := Node3D.new(); jeu.add_child(s); var tr: SceneTree = jeu.get_tree(); var t: Transform3D = jeu.cam.global_transform
	var bo := BoxMesh.new(); bo.size = Vector3.ONE * 0.10; var i := 0
	for q in L:
		for k in (2 if loin else 1):
			var v: GeometryInstance3D
			if q.has("n"):
				v = q.n.duplicate(0)
				if v is Label3D: v.text = "م"
			elif q.has("p"):
				v = q.p.duplicate(0); v.amount = 4; v.one_shot = false; v.emitting = true
			elif q.lot:
				var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = bo; mm.instance_count = 1; mm.set_instance_transform(0, Transform3D.IDENTITY)
				v = MultiMeshInstance3D.new(); v.multimesh = mm
			else:
				v = MeshInstance3D.new(); v.mesh = bo
			if q.has("m"): v.material_override = q.m; v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if q.ombre else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			v.visible = true; v.visibility_range_end = 0.0; v.visibility_range_begin = 0.0; s.add_child(v)
			v.global_transform = Transform3D(Basis.IDENTITY, t * Vector3((i % 9 - 4) * (0.5 if k == 0 else 7.0), (i / 9 % 5 - 2) * (0.3 if k == 0 else 3.0), -9.0 if k == 0 else -110.0))
		i += 1
		if i % PAR == 0: avance.call(float(i) / L.size()); await tr.process_frame
	for k in 2: await tr.process_frame
	s.queue_free(); return L.size()
