class_name Repaire
extends Node3D
## PC : le garage dans la ville. Un batiment au bord de la rue, pres du depart ; la porte s'ouvre quand le joueur arrive, il entre avec son vehicule,
## en change ou le prepare (hangar.gd), puis ressort par la meme porte sans que la partie s'arrete.
const LIEU := Vector2(-2836, -2108); const L := 13.0; const P := 9.6; const H := 5.5      # largeur, profondeur, hauteur
const PORTE := 2.35; const HP := 3.45      # demi-largeur et hauteur de la porte
var g: Node; var volet: Node3D; var o := 0.0; var clos: Array = []; var avis := 0.0; var lampes: Array = []; var lum: Array = []; var seuil := 0.0; var devant := Vector3.ZERO; var cap := 0.0; var jour_k := -1.0; var dit := false
const PRET := true
static var _em: Array = []      # emprise : centre et cap, connus avant que le batiment soit construit
static func cap_de(K: Carte) -> float: var A: Array = K.nearest(LIEU, [0, 1, 2, 4, 6, 7]); var v: Vector2 = ((A[3] as Vector2) - LIEU).normalized(); return atan2(-v.x, -v.y)
static func occupe(K: Carte, p: Vector2) -> bool:      # arbre, banc ou buisson a l'endroit du garage ou devant sa porte
	if p.distance_squared_to(LIEU) > 400.0: return false
	if _em.is_empty(): _em = [cap_de(K)]
	var d := p - LIEU; var c: float = _em[0]; var x := d.x * cos(c) - d.y * sin(c); var z := d.x * sin(c) + d.y * cos(c)
	return absf(x) < L * 0.5 + 1.4 and absf(z) < P * 0.5 + 1.4 or absf(x) < 4.4 and z < 0.0 and z > -P * 0.5 - 11.0
static func possible() -> bool: return PRET and Gfx.PC and Centre.en_cours()
func lieu() -> Dictionary: return {name = "القراج تاعي", fr = "Mon garage", pos = devant, quarter = "واجهة البحر"}
func setup(jeu: Node) -> void:
	g = jeu; var K: Carte = g.K; var A: Array = K.nearest(LIEU, [0, 1, 2, 4, 6, 7]); var v: Vector2 = ((A[3] as Vector2) - LIEU).normalized(); cap = atan2(-v.x, -v.y); rotation.y = cap
	position = Vector3(LIEU.x, K.height(LIEU.x, LIEU.y) + City.CURB - 0.01, LIEU.y); var d := LIEU + v * (P * 0.5 + 4.2); devant = Vector3(d.x, K.height(d.x, d.y), d.y); _murs(); _batiment()
func _m2(x: float, z: float) -> Vector2: var q := global_transform * Vector3(x, 0, z) if is_inside_tree() else transform * Vector3(x, 0, z); return Vector2(q.x, q.z)
func _murs() -> void:
	var x := L * 0.5; var z := P * 0.5
	for q in [[-x, -z, -x, z], [-x, z, x, z], [x, z, x, -z], [-x, -z, -PORTE, -z], [PORTE, -z, x, -z]]: g.city.walls.append([_m2(q[0], q[1]), _m2(q[2], q[3])])
func _mat(c: Color, r: float, me := 0.0) -> StandardMaterial3D: var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = r; m.metallic = me; m.vertex_color_use_as_albedo = true; return m
func _lum(c: Color, e: float, tj := false) -> StandardMaterial3D: var m := StandardMaterial3D.new(); m.albedo_color = Color.BLACK; m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = e; lum.append([m, e, tj]); return m
func _batiment() -> void:
	var q := Geo.new(); var x := L * 0.5; var z := P * 0.5; var beton := _mat(Color(0.50, 0.50, 0.49), 0.85); beton.albedo_texture = City.tx("plaster"); beton.uv1_triplanar = true; beton.uv1_scale = Vector3.ONE * 0.35; var noir := _mat(Color(0.030, 0.032, 0.037), 0.45, 0.3); var tole := _mat(Color(0.060, 0.064, 0.072), 0.50, 0.55); var bois := _mat(Color(0.36, 0.19, 0.09), 0.55); var alu := _mat(Color(0.55, 0.56, 0.58), 0.35, 0.9); var dalle := _mat(Color(0.20, 0.205, 0.21), 0.55)
	# dalle et rampe
	q.box(dalle, Vector3(0, 0.02, 0), Vector3(L + 0.5, 0.05, P + 0.3)); q.box(dalle, Vector3(0, 0.005, -z - 1.75), Vector3(6.4, 0.03, 3.4))
	for i in 7: q.box(_mat(Color(0.62, 0.78, 0.16), 0.5), Vector3(-2.7 + i * 0.9, 0.024, -z - 2.2), Vector3(0.42, 0.006, 0.22), Color.WHITE, 1.0, 0.5)
	# murs : beton sur les cotes et derriere, acrotere noir, toit
	for s in [-1.0, 1.0]: q.box(beton, Vector3(s * (x - 0.12), H * 0.5, 0), Vector3(0.24, H, P), Color.WHITE, 1.0, 0.0, true); q.box(noir, Vector3(s * (x - 0.10), H + 0.12, 0), Vector3(0.34, 0.26, P + 0.1), Color.WHITE, 1.0, 0.0, true)
	q.box(beton, Vector3(0, H * 0.5, z - 0.12), Vector3(L, H, 0.24)); q.box(noir, Vector3(0, H + 0.12, z - 0.10), Vector3(L + 0.1, 0.26, 0.34), Color.WHITE, 1.0, 0.0, true); q.box(tole, Vector3(0, H - 0.06, 0), Vector3(L - 0.2, 0.12, P - 0.2), Color.WHITE, 1.0, 0.0, true)
	for s in [-1.0, 1.0]: q.box(alu, Vector3(s * 3.6, H + 0.55, 1.2), Vector3(1.5, 0.8, 1.1)); q.box(noir, Vector3(s * 3.6, H + 0.55, 0.63), Vector3(1.2, 0.55, 0.04))      # climatiseurs
	# facade : portique noir autour de la porte, bardage vertical, lames de bois a droite
	for s in [-1.0, 1.0]: q.box(noir, Vector3(s * (PORTE + 0.16), HP * 0.5 + 0.05, -z - 0.06), Vector3(0.32, HP + 0.1, 0.44), Color.WHITE, 1.0, 0.0, true)
	q.box(noir, Vector3(0, HP + 0.22, -z - 0.06), Vector3(PORTE * 2 + 0.64, 0.40, 0.44), Color.WHITE, 1.0, 0.0, true); q.box(noir, Vector3(0, H + 0.02, -z - 0.03), Vector3(L + 0.1, 0.46, 0.40), Color.WHITE, 1.0, 0.0, true)
	var x0 := PORTE + 0.32
	q.box(noir, Vector3(0, (HP + H) * 0.5 + 0.1, -z + 0.16), Vector3(L - 0.1, H - HP, 0.12), Color.WHITE, 1.0, 0.0, true); for s in [-1.0, 1.0]: q.box(noir, Vector3(s * (x0 + x) * 0.5, H * 0.5, -z + 0.16), Vector3(x - x0, H, 0.12), Color.WHITE, 1.0, 0.0, true)
	var n := int(L / 0.16); for i in n:
		var xi := -x + 0.10 + i * 0.16; var haut := absf(xi) < x0; var y0 := HP + 0.42 if haut else 0.06
		var bo := xi < -x0 - 0.05 and xi > -x + 0.25; q.box(bois if bo else tole, Vector3(xi, (y0 + H - 0.2) * 0.5, -z + 0.06), Vector3(0.095 if bo else 0.11, H - 0.2 - y0, 0.09 if bo else 0.05))
	# lumieres de facade
	var cit := _lum(Color(0.76, 1.0, 0.20), 2.6); var bl := _lum(Color(0.93, 0.97, 1.0), 3.0)
	for s in [-1.0, 1.0]: q.box(cit, Vector3(s * (PORTE + 0.335), HP * 0.5 + 0.1, -z - 0.20), Vector3(0.035, HP + 0.15, 0.05))
	q.box(cit, Vector3(0, HP + 0.44, -z - 0.20), Vector3(PORTE * 2 + 0.70, 0.035, 0.05)); q.box(bl, Vector3(0, H - 0.26, -z - 0.16), Vector3(L - 0.6, 0.03, 0.05), Color.WHITE, 1.0, 0.0, true)
	var no := q.node(self); no.visibility_range_end = 420.0
	# interieur vu par la porte : sol, joues et image du garage
	var d := Geo.new(); var im := StandardMaterial3D.new(); im.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; im.albedo_texture = load("res://assets/garage_porte.jpg"); im.albedo_color = Color(1.25, 1.25, 1.25); var D := 4.3; var hy := 0.6009 * D; var hx := 1.373 * D; var yc := 1.75 + 0.014 * D
	d.quad(im, Vector3(hx, yc - hy, -z + 0.5 + D), Vector3(-hx, yc - hy, -z + 0.5 + D), Vector3(-hx, yc + hy, -z + 0.5 + D), Vector3(hx, yc + hy, -z + 0.5 + D)); var so := _mat(Color(0.05, 0.052, 0.057), 0.12); d.box(so, Vector3(0, 0.046, -z + 0.5 + D * 0.5), Vector3(L - 0.6, 0.004, D)); var di := d.node(self, false); di.visibility_range_end = 120.0
	# porte a lames
	volet = Node3D.new(); add_child(volet); volet.position = Vector3(0, HP + 0.04, -z + 0.02); var w := Geo.new(); var la := _mat(Color(0.33, 0.34, 0.36), 0.40, 0.6)
	for i in 28: w.box(la, Vector3(0, -HP + 0.06 + i * 0.1235, 0), Vector3(PORTE * 2, 0.106, 0.05), Color.WHITE, 1.0, 0.0, true); w.box(noir, Vector3(0, -HP + 0.119 + i * 0.1235, 0), Vector3(PORTE * 2, 0.018, 0.03))
	w.node(volet)
	# enseigne
	for e in [["DZAIR", 1.05, Color(1.0, 0.93, 0.85), 3.0], ["MOTO", -1.22, Color(1.0, 0.45, 0.08), 3.6]]:
		var tm := TextMesh.new(); tm.text = e[0]; tm.font = load("res://assets/Tajawal-Bold.ttf"); tm.font_size = 96; tm.pixel_size = 0.0062; tm.depth = 0.07; tm.curve_step = 1.5; var mi := MeshInstance3D.new(); mi.mesh = tm; mi.material_override = _lum(e[2], e[3], true); mi.position = Vector3(e[1], HP + 1.12, -z - 0.08); mi.rotation.y = PI; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 260.0; add_child(mi)
	for e in [["GARAGE 03", 4.7, 2.9, 96], ["تعديل   ·   سيارات وموتوات", 4.7, 2.35, 50]]:
		var t := Label3D.new(); t.text = e[0]; t.font = load("res://assets/Tajawal-Bold.ttf"); t.font_size = e[3]; t.pixel_size = 0.0052; t.outline_size = 0; t.position = Vector3(e[1], e[2], -z - 0.01); t.rotation.y = PI; t.double_sided = false; t.shaded = false; t.modulate = Color(0.95, 0.95, 0.93); t.visibility_range_end = 90.0; add_child(t)
	for s in [-1.0, 1.0]: var l := SpotLight3D.new(); l.position = Vector3(s * 3.4, H - 0.3, -z - 0.9); l.rotation = Vector3(-PI * 0.5 + 0.18, 0, 0); l.spot_range = 8.0; l.spot_angle = 48.0; l.light_color = Color(1.0, 0.93, 0.82); l.light_energy = 0.0; l.shadow_enabled = false; l.distance_fade_enabled = true; l.distance_fade_begin = 70.0; l.distance_fade_length = 25.0; add_child(l); lampes.append(l)
## la porte suit le joueur ; entree quand le vehicule passe le seuil
func accueille() -> bool: return g.garde.chase.is_empty() and not g.garde.en_controle() and g.vis == null and not (g.hawma.actif and not g.hawma.M.is_empty()) and g.bike.fall <= 0.0
func _ferme(on: bool) -> void:
	if on and clos.is_empty(): clos = g.city.mur_ajoute(_m2(-PORTE, -P * 0.5), _m2(PORTE, -P * 0.5))
	elif not on and not clos.is_empty(): g.city.mur_retire(clos); clos = []
func tick(dt: float) -> void:
	if not is_equal_approx(g.night, jour_k): jour_k = g.night; for q in lum: q[0].emission_energy_multiplier = q[1] * lerpf(0.75 if q[2] else 0.45, 1.0, jour_k)
	for l in lampes: l.light_energy = 5.0 * jour_k
	var b: Bike = g.bike; var d := b.position.distance_to(devant); if d > 130.0 and o <= 0.0: if clos.is_empty(): _ferme(true)
	if d > 130.0 and o <= 0.0: return
	avis -= dt; seuil -= dt; var q := global_transform.affine_inverse() * b.position; var pres: bool = absf(q.x) < 9.0 and q.z > -P * 0.5 - 15.0 and q.z < P * 0.5; var ouvre := pres and accueille() and absf(b.v) < 16.0
	if pres and not ouvre and avis <= 0.0 and d < 12.0 and absf(b.v) < 3.0: avis = 5.0; g.hud.say("كمّل المهمة أولا، ومن بعد ادخل للقراج" if g.hawma.actif and not g.hawma.M.is_empty() else "ما تقدرش تدخل دروك", Color(1, 0.6, 0.4), 2.5)
	var o0 := o; o = move_toward(o, 1.0 if ouvre else 0.0, dt / 1.5); var e := smoothstep(0.0, 1.0, o); volet.scale.y = lerpf(1.0, 0.045, e); _ferme(o < 0.55)
	if o0 <= 0.0 and o > 0.0 and not g.headless: g.snd.porte.play()
	if ouvre and o > 0.6 and seuil <= 0.0 and absf(q.x) < PORTE and q.z > -P * 0.5 + (0.9 if b.auto == null else 0.2) and q.z < P * 0.5: seuil = 2.0; g.entre_repaire()
