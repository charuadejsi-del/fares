class_name Marques
extends Node3D
## Missions proposees dans la ville : un repere par lieu de depart. Rien ne s'impose, le joueur s'arrete devant et choisit.
const COUL := {p = Color(1.0, 0.74, 0.12), s = Color(0.25, 0.62, 1.0), r = Color(1.0, 0.45, 0.72), d = Color(0.35, 0.85, 0.45)}
const NOM := {p = "القصة", s = "ثانوية", r = "ضحك", d = "تحديات"}
var h: Node; var L: Array = []; var ici := {}; var t := 0.0; var a := 0.0; var cle := ""; var _m := {}
func setup(H: Node) -> void: h = H
## endroit ou commence une mission : le premier lieu de ses etapes
func depart(id: String) -> Dictionary:
	for s in Hawma._aplatit(Contenu.mission(id).E):
		match s[0]:
			"va", "photo", "travaux": return h.lieu(s[1])
			"cherche": return h.lieu(s[1].l[0])
			"sonnerie": return h.lieu(s[1].zone)
			"atelier": return h.lieu("atelier")
			"defi", "course": return h.lieu("cour")
	return h.lieu("maison")
func refait() -> void:      # la liste ne change que quand la partie avance
	var P: Partie = h.P; var ids := []; var p := Contenu.suivante(P); if p != "": ids.append(p)
	var n := 0      # dans la rue : la suite de l'histoire et deux histoires du quartier au plus ; toutes les autres attendent dans le telephone
	for g in ["s", "r"]: for id in Contenu.liste(g): if n < 2 and not P.d.fait.has(id) and Contenu.ouverte(P, id): ids.append(id); n += 1
	for id in Contenu.liste("d"): if Contenu.ouverte(P, id) and int(P.d.defis.get(id, {}).get("m", 0)) < 3: ids.append(id)
	var c := ",".join(ids) + str(P.d.local); if c == cle: return
	cle = c; ici = {}; for q in L: q.n.queue_free()
	L.clear(); var o := {}
	for id in ids:
		var g := Contenu.genre(id); var l: Dictionary = h.lieu("cour") if g == "d" else depart(id); var k := Vector2i(int(l.pos.x), int(l.pos.z))
		if o.has(k): o[k].ids.append(id); continue
		o[k] = {g = g, ids = [id], l = l, n = _repere(l.pos, COUL[g])}; L.append(o[k])
func _repere(p: Vector3, c: Color) -> Node3D:
	var n := Node3D.new(); add_child(n); n.position = h.trottoir(p)[0]; n.position.y = h.city.ground_y(n.position + Vector3.UP * 0.5) + 2.75
	if not _m.has(c): var x := StandardMaterial3D.new(); x.albedo_color = c; x.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _m[c] = x
	var d := MeshInstance3D.new(); var m := CylinderMesh.new(); m.top_radius = 0.36; m.bottom_radius = 0.36; m.height = 0.09; m.radial_segments = 28; m.rings = 0; d.mesh = m; d.material_override = _m[c]; d.rotation.x = PI / 2.0; d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; d.visibility_range_end = 190.0; n.add_child(d)
	for f in 2: var t2 := Label3D.new(); t2.text = "!"; t2.font = load("res://assets/Tajawal-Bold.ttf"); t2.font_size = 150; t2.pixel_size = 0.0036; Gfx.police(t2); t2.outline_size = 0; t2.modulate = Color(0.05, 0.05, 0.07); t2.position.z = 0.052 if f == 0 else -0.052; t2.rotation.y = 0.0 if f == 0 else PI; t2.double_sided = false; t2.visibility_range_end = 110.0; n.add_child(t2)
	return n
func libre() -> bool: return h.actif and h.M.is_empty() and h.libre.is_empty()
func tick(dt: float) -> void:
	visible = libre(); a += dt; if not visible: ici = {}; return
	for q in L: q.n.rotation.y = a * 1.3
	t -= dt; if t > 0.0: return
	t = 0.3; refait(); ici = {}; if not h.arrete() or h.offre != "" or h.recit.parle() or not h.recit.choix.is_empty() or not h.game.garde.chase.is_empty(): return
	var bd := 1e9
	for q in L: var d: float = h.loin(q.l.pos); if d < h.rayon(q.l.pos) + 3.0 and d < bd: bd = d; ici = q
	if not ici.is_empty() and h.game.hud.msg_t <= 0.35: h.game.hud.say("N: " + ("تحديات الساحة" if ici.g == "d" else "مهمة «%s»" % Contenu.mission(ici.ids[0]).t) + "   (كي تحب)", COUL[ici.g], 0.7)
func prend() -> bool:
	if ici.is_empty(): return false
	if ici.g == "d": h.tel.ouvre_sur("missions"); h.tel.onglet = "d"; return true
	var id: String = ici.ids[0]; for q in ici.ids: if int(h.P.d.refus.get(q, 0)) < int(h.P.d.refus.get(id, 0)): id = q
	h.propose(id); return true
