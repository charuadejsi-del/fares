class_name Hangar
extends Node3D
## Garage 03 : entree dans le jeu, choix de la moto et de sa couleur, puis depart vers la ville.
## D'apres la page « Garage » fournie par le proprietaire du jeu : meme disposition, memes teintes, dans un vrai local en 3D.
const ACCENT := Color(0.863, 1.0, 0.439)      # #dcff70
const ICI := Vector3(0, -600, 0)
const X := 9.0; const Z := 7.5; const HT := 4.7      # demi-largeur, demi-profondeur, hauteur
const ENTREE := 8.6; const DEPART := 3.1
var jeu: Node; var env := Environment.new(); var etat := ""      # intro, choix, sortie
var t := 0.0; var yaw := 0.55; var pit := 0.13; var dist := 4.3; var yv := 0.55; var pv := 0.13; var dv := 4.3; var auto := true; var libre := 9.0
var tubes: Array = []; var lampes: Array = []; var neon: StandardMaterial3D; var led: StandardMaterial3D; var anneau: StandardMaterial3D; var spots: Array = []; var plateau: Node3D
var volet: Node3D; var dehors: StandardMaterial3D; var jour: SpotLight3D; var voile := 1.0; var ui := 0.0; var expo := {}; var sonde: ReflectionProbe
var bague: Node3D; var avant := 0.0      # avant : longueur de capot devant une moto (voiture)
var st: Studio = null; var haut := 0.112      # PC : nouvelle salle ; le vehicule y est pose a meme le sol
var foc := Vector3(0, 0.62, 0); var fv := Vector3(0, 0.62, 0); var pont: Bike = null; var ombres := {}
var bip := {}; var moto_v := 0.0; var moto_x := 0.0
func setup(g: Node) -> void:
	jeu = g; position = ICI; _env()
	if Gfx.PC: haut = 0.0; st = Studio.new(); add_child(st); st.setup(g); _porte(); _sonde()
	else: _local(); _lumieres(); _neon()
	_exposition(); visible = false
func _env() -> void:
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.012, 0.014, 0.018); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.62, 0.70, 0.82); env.ambient_light_energy = 0.0; env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_AGX if Gfx.PC else Environment.TONE_MAPPER_ACES; env.tonemap_exposure = 1.15; env.tonemap_white = 6.0
	if Gfx.PC:
		env.ssao_enabled = true; env.ssao_radius = 0.5; env.ssao_intensity = 1.4; env.ssr_enabled = true; env.ssr_max_steps = 72; env.ssr_fade_in = 0.1; env.ssr_fade_out = 2.5; env.ssr_depth_tolerance = 0.25; env.ambient_light_color = Color(0.72, 0.76, 0.84)
		env.glow_enabled = true; env.glow_intensity = 0.55; env.glow_strength = 0.95; env.glow_bloom = 0.0; env.glow_hdr_threshold = 1.6; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN; env.adjustment_enabled = true; env.adjustment_contrast = 1.06; env.adjustment_saturation = 1.10; env.tonemap_exposure = 0.72
func _m(c: Color, r: float, me := 0.0, tex := "", sc := 1.0, nrm := "") -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = r; m.metallic = me; m.vertex_color_use_as_albedo = true
	if tex != "": m.albedo_texture = City.tx(tex); m.uv1_scale = Vector3.ONE * sc
	if nrm != "" and Gfx.HQ: m.normal_enabled = true; m.normal_texture = City.tx(nrm); m.normal_scale = 0.35
	return m
func _lum(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = Color.BLACK; m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = e; m.set_meta("e", e); return m
func _local() -> void:
	var g := Geo.new(); var sol := _m(Color(0.16, 0.165, 0.175), 0.17, 0.0, "", 1.0, "asphalt_n"); sol.normal_scale = 0.05; sol.uv1_scale = Vector3(5, 5, 5); sol.clearcoat_enabled = false
	var mur := _m(Color(0.52, 0.53, 0.55), 0.86, 0.0, "plaster", 1.0, "plaster_n"); var bas := _m(Color(0.055, 0.062, 0.075), 0.35); var pla := _m(Color(0.075, 0.08, 0.09), 0.8); var ac := _m(ACCENT * Color(0.75, 0.75, 0.75), 0.4); var noir := _m(Color(0.02, 0.021, 0.024), 0.4); var alu := _m(Color(0.55, 0.57, 0.60), 0.28, 0.9); var rouge := _m(Color(0.42, 0.018, 0.016), 0.26)
	g.top(sol, -X, -Z, X, Z, 0.0)
	# murs : enduit clair, soubassement laque et filet de couleur
	for q in [[Vector3(-X, 0, -Z), Vector3(-X, 0, Z)], [Vector3(X, 0, Z), Vector3(X, 0, -Z)], [Vector3(-X, 0, Z), Vector3(X, 0, Z)]]:
		var a: Vector3 = q[0]; var b: Vector3 = q[1]; var L := a.distance_to(b); var u := Vector3.UP
		g.quad(bas, b, a, a + u * 1.15, b + u * 1.15); g.quad(ac, b + u * 1.15, a + u * 1.15, a + u * 1.21, b + u * 1.21); g.quad(mur, b + u * 1.21, a + u * 1.21, a + u * HT, b + u * HT, Rect2(0, 0, L / 2.6, (HT - 1.21) / 2.6))
	# facade du volet : ouverture de 4,6 m
	for s in [-1.0, 1.0]:
		var a := Vector3(2.3 * s, 0, -Z); var b := Vector3(X * s, 0, -Z); if s < 0.0: var c := a; a = b; b = c
		g.quad(bas, a, b, b + Vector3.UP * 1.15, a + Vector3.UP * 1.15); g.quad(ac, a + Vector3.UP * 1.15, b + Vector3.UP * 1.15, b + Vector3.UP * 1.21, a + Vector3.UP * 1.21); g.quad(mur, a + Vector3.UP * 1.21, b + Vector3.UP * 1.21, b + Vector3.UP * HT, a + Vector3.UP * HT, Rect2(0, 0, 2.6, 1.35))
		g.box(alu, Vector3(2.36 * s, 1.7, -Z + 0.06), Vector3(0.14, 3.4, 0.16))
	g.quad(mur, Vector3(-2.3, 3.4, -Z), Vector3(2.3, 3.4, -Z), Vector3(2.3, HT, -Z), Vector3(-2.3, HT, -Z), Rect2(0, 0, 1.8, 0.5)); g.box(noir, Vector3(0, 3.62, -Z + 0.22), Vector3(4.9, 0.46, 0.46), Color.WHITE, 1.0, 0.0, true)
	g.quad(pla, Vector3(-X, HT, -Z), Vector3(X, HT, -Z), Vector3(X, HT, Z), Vector3(-X, HT, Z))
	for i in 5: g.box(noir, Vector3(0, HT - 0.14, -6.0 + i * 3.0), Vector3(X * 2.0, 0.28, 0.16), Color.WHITE, 1.0, 0.0, true)
	# marquage au sol : zone du plateau, allee de sortie
	for s in [-1.0, 1.0]: g.box(ac, Vector3(2.1 * s, 0.001, -4.9), Vector3(0.07, 0.004, 5.0))
	for i in 9: g.box(ac if i % 2 == 0 else noir, Vector3(-1.98 + i * 0.495, 0.001, -7.25), Vector3(0.495, 0.005, 0.22))
	# mur du fond : servantes rouges, etabli, etageres, pneus
	for i in 3:
		var x := -7.6 + i * 1.06; g.box(rouge, Vector3(x, 0.62, Z - 0.36), Vector3(1.0, 1.02, 0.56), Color.WHITE, 1.0, 0.0, true); g.box(noir, Vector3(x, 1.15, Z - 0.36), Vector3(1.04, 0.05, 0.60))
		for k in 5: g.box(alu, Vector3(x, 0.24 + k * 0.19, Z - 0.655), Vector3(0.78, 0.022, 0.03))
	g.box(noir, Vector3(6.3, 0.86, Z - 0.42), Vector3(4.4, 0.07, 0.74), Color.WHITE, 1.0, 0.0, true)
	for x in [4.3, 6.3, 8.3]: for z in [Z - 0.12, Z - 0.72]: g.box(alu, Vector3(x, 0.42, z), Vector3(0.06, 0.84, 0.06))
	for k in 2: g.box(noir, Vector3(6.3, 1.72 + k * 0.62, Z - 0.20), Vector3(4.4, 0.04, 0.36), Color.WHITE, 1.0, 0.0, true)
	var casque: Mesh = load("res://assets/pi_helmet.obj"); var vis: Mesh = load("res://assets/pi_visor.obj"); var vm := _m(Color(0.02, 0.022, 0.026), 0.05, 0.4); var i_ := 0
	for c in [Color(0.55, 0.02, 0.02), Color(0.72, 0.73, 0.75), Color(0.02, 0.06, 0.32), Color(0.50, 0.60, 0.10), Color(0.02, 0.02, 0.022)]:
		var x := Transform3D(Basis(Vector3.UP, PI + 0.25 * sin(i_ * 2.1)), Vector3(4.6 + i_ * 0.86, 1.90, Z - 0.22)); g.add_mesh(_m(c, 0.10), casque, x); g.add_mesh(vm, vis, x); i_ += 1
	var gom := _m(Color(0.018, 0.018, 0.020), 0.86)
	for k in 6: var T := TorusMesh.new(); T.inner_radius = 0.17; T.outer_radius = 0.31; T.rings = 40; T.ring_segments = 14; g.add_mesh(gom, T, Transform3D(Basis.IDENTITY, Vector3(-4.0 + 0.72 * (k / 3), 0.07 + (k % 3) * 0.135, Z - 0.42)))
	var bid := _m(Color(0.02, 0.09, 0.26), 0.35, 0.3)
	for x in [2.6, 3.25]: g.tube(bid, Vector3(x, 0, Z - 0.42), Vector3(x, 0.88, Z - 0.42), 0.29, 0.29, 28); g.tube(alu, Vector3(x, 0.58, Z - 0.42), Vector3(x, 0.60, Z - 0.42), 0.297, 0.297, 28)
	# panneau d'outils
	g.box(_m(Color(0.09, 0.10, 0.115), 0.6), Vector3(-6.5, 2.35, Z - 0.03), Vector3(3.5, 1.5, 0.04), Color.WHITE, 1.0, 0.0, true)
	for k in 13: var h := 0.24 + 0.05 * float((k * 7) % 5); g.box(alu if k % 3 else rouge, Vector3(-8.0 + k * 0.25, 2.78 - h * 0.5, Z - 0.065), Vector3(0.032, h, 0.018)); g.box(alu, Vector3(-8.0 + k * 0.25, 2.80, Z - 0.065), Vector3(0.075, 0.075, 0.022))
	for k in 9: g.box(alu, Vector3(-7.95 + k * 0.35, 1.98, Z - 0.065), Vector3(0.05, 0.16 + 0.02 * (k % 4), 0.02), Color.WHITE, 1.0, 0.0)
	var n := g.node(self); n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	# plateau tournant
	plateau = Node3D.new(); add_child(plateau); var pg := Geo.new(); pg.tube(_m(Color(0.035, 0.037, 0.042), 0.22, 0.4), Vector3.ZERO, Vector3(0, 0.10, 0), 1.62, 1.58, 72); pg.tube(alu, Vector3(0, 0.10, 0), Vector3(0, 0.108, 0), 1.58, 1.58, 72); pg.tube(_m(Color(0.055, 0.058, 0.064), 0.55), Vector3(0, 0.108, 0), Vector3(0, 0.112, 0), 1.52, 1.52, 72); pg.node(plateau)
	anneau = _lum(ACCENT, 2.6); var ag := Geo.new(); var pr := []
	for r in [[1.70, 0.004], [1.75, 0.004]]:
		var L := PackedVector3Array(); for i in 73: var a := TAU * i / 72.0; L.append(Vector3(cos(a) * r[0], r[1], sin(a) * r[0]))
		pr.append(L)
	for i in 72: ag.quad(anneau, pr[0][i], pr[0][i + 1], pr[1][i + 1], pr[1][i])
	anneau.cull_mode = BaseMaterial3D.CULL_DISABLED; bague = ag.node(self, false)
	# volet a lames et lumiere du dehors
	dehors = _lum(Color(0.92, 0.96, 1.0), 0.0); var dg := Geo.new(); dg.quad(dehors, Vector3(-3.4, -0.5, -Z - 1.6), Vector3(3.4, -0.5, -Z - 1.6), Vector3(3.4, 4.2, -Z - 1.6), Vector3(-3.4, 4.2, -Z - 1.6)); dg.top(_m(Color(0.32, 0.33, 0.34), 0.9), -3.4, -Z - 1.6, 3.4, -Z, -0.002); dg.node(self, false)
	volet = Node3D.new(); add_child(volet); volet.position = Vector3(0, 0, -Z + 0.05); var vg := Geo.new(); var la := _m(Color(0.30, 0.31, 0.33), 0.42, 0.55)
	for i in 28: vg.box(la, Vector3(0, 0.06 + i * 0.12, 0), Vector3(4.58, 0.104, 0.05), Color.WHITE, 1.0, 0.0, true); vg.box(noir, Vector3(0, 0.117 + i * 0.12, 0), Vector3(4.58, 0.016, 0.03))
	vg.box(ac, Vector3(0, 0.03, 0.01), Vector3(4.58, 0.06, 0.07)); vg.node(volet)
## PC : volet a lames, lumiere du dehors, rampe d'entree
func _porte() -> void:
	dehors = _lum(Color(0.92, 0.96, 1.0), 0.0); var dg := Geo.new(); dg.quad(dehors, Vector3(-3.4, -0.5, -Z - 1.6), Vector3(3.4, -0.5, -Z - 1.6), Vector3(3.4, 4.2, -Z - 1.6), Vector3(-3.4, 4.2, -Z - 1.6)); dg.top(_m(Color(0.32, 0.33, 0.34), 0.9), -3.4, -Z - 1.6, 3.4, -Z, -0.002); dg.node(self, false)
	volet = Node3D.new(); add_child(volet); volet.position = Vector3(0, 0, -Z + 0.05); var vg := Geo.new(); var la := st._mat(3, [Vector3(0.34, 0.35, 0.37), 0.34, 0.6, 6]); var no := st._mat(3, [Vector3(0.02, 0.021, 0.024), 0.5, 0.0, 0]); var ac := st._mat(3, [Vector3(0.62, 0.78, 0.16), 0.45, 0.0, 0])
	for i in 28: vg.box(la, Vector3(0, 0.06 + i * 0.12, 0), Vector3(4.58, 0.104, 0.05), Color.WHITE, 1.0, 0.0, true); vg.box(no, Vector3(0, 0.117 + i * 0.12, 0), Vector3(4.58, 0.016, 0.03))
	vg.box(ac, Vector3(0, 0.03, 0.01), Vector3(4.58, 0.06, 0.07)); var n := vg.node(volet); n.layers = Studio.COUCHE; st.dose(0.0, 0.0); st.dose(1.0, 1.0)
	jour = SpotLight3D.new(); add_child(jour); jour.look_at_from_position(ICI + Vector3(0, 3.2, -Z - 1.4), ICI + Vector3(0, 0.0, 1.5)); jour.spot_range = 17.0; jour.spot_angle = 42.0; jour.light_color = Color(1.0, 0.96, 0.88); jour.light_energy = 0.0; jour.shadow_enabled = true
func _sonde() -> void:
	sonde = ReflectionProbe.new(); sonde.size = Vector3(X * 2.0 + 0.3, HT + 0.3, Z * 2.0 + 0.3); sonde.blend_distance = 0.0; sonde.position = Vector3(0, HT * 0.5, 0); sonde.origin_offset = Vector3(0, -1.15, 0);      # au-dela des murs et du sol, sinon ils ne la recoivent pas
	sonde.box_projection = true; sonde.interior = true; sonde.ambient_mode = ReflectionProbe.AMBIENT_DISABLED; sonde.cull_mask = Studio.COUCHE; sonde.max_distance = 40.0; sonde.update_mode = ReflectionProbe.UPDATE_ONCE; add_child(sonde)
func _lumieres() -> void:
	# quatre rampes de tubes : elles se dessinent dans la peinture des motos
	for i in 4:
		var x: float = [-3.1, -1.05, 1.05, 3.1][i]; var m := _lum(Color(0.93, 0.97, 1.0), 7.5); tubes.append(m); var g := Geo.new()
		for z in [-2.6, 0.2, 3.0]: g.box(m, Vector3(x, HT - 0.42, z), Vector3(0.10, 0.05, 2.3), Color.WHITE, 1.0, 0.0, true); g.box(_m(Color(0.04, 0.042, 0.048), 0.5), Vector3(x, HT - 0.37, z), Vector3(0.20, 0.07, 2.4), Color.WHITE, 1.0, 0.0, true)
		g.node(self, false)
	for q in [[Vector3(-2.7, 4.0, -2.4), 7.0], [Vector3(2.9, 4.0, -1.4), 6.0], [Vector3(0.6, 4.1, 3.4), 7.5]]:
		var s := SpotLight3D.new(); s.position = q[0]; add_child(s); s.look_at_from_position(ICI + q[0], ICI + Vector3(0, 0.4, 0)); s.spot_range = 11.0 if Gfx.HQ else 26.0; s.spot_angle = 46.0; s.spot_attenuation = 0.7; s.light_energy = q[1]; s.light_size = 0.35 if Gfx.PC else 0.0; s.light_color = Color(0.94, 0.97, 1.0); s.shadow_enabled = Gfx.HQ; s.shadow_blur = 1.6; s.set_meta("e", q[1]); spots.append(s)
	for q in [[Vector3(-6.0, 3.6, 4.2), 2.2, Color(0.88, 0.94, 1.0)], [Vector3(6.0, 3.6, 4.2), 2.2, Color(0.88, 0.94, 1.0)], [Vector3(-6.0, 3.4, -3.6), 1.5, Color(0.88, 0.94, 1.0)], [Vector3(6.0, 3.4, -3.6), 1.5, Color(0.88, 0.94, 1.0)], [Vector3(0, 3.0, Z - 0.9), 1.6, Color(1.0, 0.62, 0.22)]]:
		var o := OmniLight3D.new(); o.position = q[0]; o.omni_range = 8.0 if Gfx.HQ else 26.0; o.omni_attenuation = 1.1; o.light_energy = q[1]; o.light_color = q[2]; o.light_specular = 0.2; o.shadow_enabled = false; o.set_meta("e", q[1]); add_child(o); lampes.append(o)
	jour = SpotLight3D.new(); add_child(jour); jour.look_at_from_position(ICI + Vector3(0, 3.2, -Z - 1.4), ICI + Vector3(0, 0.0, 1.5)); jour.spot_range = 17.0; jour.spot_angle = 42.0; jour.light_color = Color(1.0, 0.96, 0.88); jour.light_energy = 0.0; jour.shadow_enabled = Gfx.HQ
	if Gfx.PC: sonde = ReflectionProbe.new(); sonde.size = Vector3(X * 2.0, HT, Z * 2.0); sonde.position = Vector3(0, HT * 0.5, 0); sonde.origin_offset = Vector3(0, -0.9, 0); sonde.box_projection = true; sonde.interior = true; sonde.ambient_mode = ReflectionProbe.AMBIENT_DISABLED; sonde.cull_mask = 1; sonde.max_distance = 40.0; sonde.update_mode = ReflectionProbe.UPDATE_ONCE; add_child(sonde)
func _neon() -> void:
	neon = _lum(Color(1.0, 0.56, 0.14), 4.2)
	for q in [["DZAIR", -1.55, Color(1.0, 0.93, 0.85), 3.4], ["MOTO", 1.62, Color(1.0, 0.50, 0.10), 4.4]]:
		var tm := TextMesh.new(); tm.text = q[0]; tm.font = load("res://assets/Tajawal-Bold.ttf"); tm.font_size = 96; tm.pixel_size = 0.0088; tm.depth = 0.05; tm.curve_step = 1.5; var m := _lum(q[2], q[3]); tubes.append(m); var mi := MeshInstance3D.new(); mi.mesh = tm; mi.material_override = m; mi.position = Vector3(-q[1], 3.12, Z - 0.09); mi.rotation.y = PI; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi); mi.set_meta("neon", true)
	var l := Label3D.new(); l.text = "GARAGE 03   /   ALGER"; l.font = load("res://assets/Tajawal-Bold.ttf"); l.font_size = 64; l.pixel_size = 0.0034; l.modulate = Color(ACCENT, 0.9); l.outline_size = 0; l.position = Vector3(0, 2.52, Z - 0.05); l.rotation.y = PI; l.shaded = false; add_child(l); led = null; bip.lab = l
## les autres motos attendent le long des murs
const PLACES := [Vector3(-6.6, 0, 3.3), Vector3(-6.7, 0, 0.4), Vector3(-6.6, 0, -2.6), Vector3(6.6, 0, 3.3), Vector3(6.7, 0, 0.4), Vector3(6.6, 0, -2.6)]
func _exposition() -> void:
	var i := 0; if Gfx.PC: _expo_pc(); return
	for k in Bike.ORDRE:
		if not Bike.dispo(k): continue
		if not Gfx.HQ and i >= (0 if Gfx.LEGER else 3): break      # telephone : trois motos au mur au plus
		var b := Bike.new(); b.nu = true; b.sans_fx = true; b.teintes = jeu.bike.teintes.duplicate(); b.build(k); add_child(b); b.root.rotation.z = 0.09; b.position = PLACES[i]; b.rotation.y = (-PI * 0.62 if PLACES[i].x < 0.0 else PI * 0.62); expo[k] = b; i += 1
## PC : les six motos sur leur estrade, une voiture sur le pont
func _expo_pc() -> void:
	var i := 0
	for k in Bike.ORDRE:
		if not Bike.dispo(k): continue
		var b := Bike.new(); b.nu = true; b.sans_fx = true; b.teintes = jeu.bike.teintes.duplicate(); b.build(k); add_child(b); b.root.rotation.z = 0.09; b.position = Vector3(-7.15, 0.09, -3.75 + 1.65 * i); b.rotation.y = -PI * 0.62; expo[k] = b; i += 1
func _pont() -> void:
	var k := "golf2" if jeu.bike.modele != "golf2" else "clio5"; if not Bike.dispo(k) or pont != null and pont.modele == k: return
	if pont == null: pont = Bike.new(); pont.nu = true; pont.sans_fx = true; add_child(pont); pont.position = Vector3(7.0, 1.03, 0.4); pont.rotation.y = PI
	pont.teintes = jeu.bike.teintes.duplicate(); pont.build(k)
	for n in pont.find_children("*", "MultiMeshInstance3D", true, false):      # ses propres matieres : sans cela, ses jantes et ses vitres d'origine s'imposeraient a la voiture choisie
		var me: Mesh = n.multimesh.mesh; if not me is ArrayMesh: continue
		me = me.duplicate(); for i in me.get_surface_count(): var m: Material = me.surface_get_material(i); if m is ShaderMaterial: me.surface_set_material(i, m.duplicate())
		n.multimesh.mesh = me
	if jeu.bike.auto != null: jeu.bike.auto.prepare()
func montre() -> void:      # la moto choisie quitte sa place ; le plateau s'elargit pour une voiture
	var A: Auto = jeu.bike.auto; var gr := 1.0 if A == null else (A.hl + 0.25) / 1.62; if st == null: plateau.scale = Vector3(gr, 1.0, gr); bague.scale = plateau.scale
	else: st.bague.scale = Vector3(gr, 1.0, gr); st.sous(jeu.bike, st.ombre); _pont()
	var av := 0.0 if A == null else A.hl - 1.05
	if (av > 0.0) != (avant > 0.0): dist = 4.3 if A == null else 5.7
	avant = av
	for k in expo: expo[k].visible = k != jeu.bike.modele; if expo[k].visible: expo[k].teintes = jeu.bike.teintes.duplicate(); expo[k].repeindre(int(expo[k].teintes.get(k, 0))); Perso.moto(expo[k])
	_pose_moto(0.0)
func _pose_moto(z: float) -> void:
	var b: Bike = jeu.bike; b.rotation = Vector3(0, 0 if z != 0.0 else yaw_p, 0); b.position = ICI + Vector3(0, haut if z == 0.0 else lerpf(haut, 0.0, clampf(-z - 1.0, 0.0, 0.4) / 0.4), z); b.root.transform = Transform3D.IDENTITY; b.chassis.transform = Transform3D.IDENTITY; b.root.rotation.z = 0.0
var yaw_p := 0.0; var menu_k := 0.0
func entre(intro: bool) -> void:
	visible = true; jeu.sun.visible = false; jeu.cam.environment = env; jeu.bike.visible = true; jeu.bike.v = 0.0; jeu.bike.steer = 0.0; jeu.bike.lean = 0.0; jeu.bike.pitch = 0.0; jeu.bike.wheelie = 0.0; jeu.bike.box_case.visible = false; yaw_p = 0.0; if jeu.bike.auto != null: jeu.bike.auto.calme()
	jeu.bike._visual(0.0); jeu.bike.rider.visible = false; volet.position.y = 0.0; dehors.emission_energy_multiplier = 0.0; jour.light_energy = 0.0; montre()
	etat = "intro" if intro else "choix"; t = 0.0; ui = 0.0; voile = 1.0; jeu.hud.blanc = 0.0; auto = true; _eclaire(0.0 if intro else 1.0); jeu.bike.set_light(0.0 if intro else 0.35)
	if sonde != null: sonde.visible = false; sonde.visible = true
	if intro: jeu.snd.neon.play()
func quitte() -> void:
	for n in ["porte", "neon", "demarre"]: jeu.snd[n].stop()
	jeu.bike.acc = 0.0; jeu.bike.zr = 0.0; jeu.bike.v = 0.0
	visible = false; etat = ""; voile = 0.0; jeu.sun.visible = true; jeu.cam.environment = null; jeu.bike.rider.visible = true; jeu.bike.set_light(jeu.night)
## k : 0 noir, 1 tout allume ; chaque rampe s'allume a son tour en clignotant
func _eclaire(k: float) -> void:
	if st != null:      # PC : les diodes s'allument d'un coup, avec deux ou trois hoquets
		var f := clampf(k * 1.5, 0.0, 1.0); if f > 0.02 and f < 0.72: f *= 0.15 + 0.85 * float(int(f * 19.0) % 3 == 1)
		st.dose(f, st.kc if k < 1.0 and etat == "intro" else 1.0); env.ambient_light_energy = 0.03 + AMB * f; return
	for i in tubes.size():
		var a := clampf(k * 5.0 - i * 0.75, 0.0, 1.0) if i < 4 else 1.0; if a > 0.0 and a < 0.8: a *= 0.25 + 0.75 * float(int(a * 23.0) % 2)
		tubes[i].emission_energy_multiplier = tubes[i].get_meta("e") * a
	var m := smoothstep(0.1, 0.95, k)
	for s in spots + lampes: s.light_energy = s.get_meta("e") * m
	lampes[4].light_energy = lampes[4].get_meta("e") * 1.0; env.ambient_light_energy = 0.20 + 0.30 * m; anneau.emission_energy_multiplier = 2.6 * smoothstep(0.7, 1.0, k)
const AMB := 0.30
## derriere l'ecran de chargement : une image du garage, lumieres a k
func pose(k: float) -> void: voile = 0.0; _eclaire(k); var O := _orb(); _cam(O[0], O[1], 42.0)
func saute() -> void:
	if etat == "intro" and t < ENTREE - 0.4: t = ENTREE - 0.4; jeu.snd.neon.stop()
	elif etat == "sortie" and t > 0.3: t = DEPART
var ville := false      # entre depuis la rue : la partie attend dehors
var suite := "start"      # ce que lance la sortie du garage : balade libre, campagne reprise ou nouvelle partie
func part() -> void:
	if etat != "choix": return
	etat = "sortie"; t = 0.0; moto_x = 0.0; moto_v = 0.0; jeu.snd.porte.play(); jeu.bike.rider.visible = true; jeu.bike.set_light(1.0); jeu.bike.steer = 0.0; jeu.bike.lean = 0.0; yaw_p = 0.0
func orbite(r: Vector2) -> void: yaw -= r.x * 0.0075; pit = clampf(pit + r.y * 0.005, -0.06, 0.95); libre = 0.0
func zoome(s: float) -> void: dist = clampf(dist * (0.9 if s > 0.0 else 1.11), 2.3 if avant == 0.0 else 3.6, 6.2); libre = 0.0
## preparation : la camera se place devant la piece ; cale() repose le vehicule apres un changement de hauteur ou de roues
func vise(q: String) -> void:
	var b: Bike = jeu.bike; var A: Auto = b.auto; auto = false; libre = 0.0; yaw = wrapf(yaw, -PI, PI); yv = wrapf(yv, -PI, PI)
	if A != null:
		match q:
			"j", "jc", "e": foc = Vector3(A.hw * 0.55, 0.42, b.FZ + 0.30); yaw = 1.16; pit = 0.10; dist = 2.9
			"h": foc = Vector3(0, 0.52, 0); yaw = 1.38; pit = 0.03; dist = 4.9
			"v": foc = Vector3(0, 0.92, 0.15); yaw = 1.02; pit = 0.14; dist = 4.3
			"p": foc = Vector3(0, 0.45, b.RZ + 0.55); yaw = PI - 0.46; pit = 0.08; dist = 2.9
			_: foc = Vector3(0, 0.60, 0); yaw = 0.62; pit = 0.15; dist = 5.4
	else:
		match q:
			"jc": foc = Vector3(0, 0.42, -0.25); yaw = 1.22; pit = 0.07; dist = 2.7
			"v": foc = Vector3(0, 0.95, -0.35); yaw = 0.62; pit = 0.12; dist = 2.3
			"p": foc = Vector3(0.10, 0.45, 0.45); yaw = 2.15; pit = 0.10; dist = 2.2
			_: foc = Vector3(0, 0.62, 0); yaw = 0.78; pit = 0.12; dist = 3.6
func cale() -> void: _pose_moto(0.0)
func recentre() -> void: foc = Vector3(0, 0.62, 0); yaw = 0.55; pit = 0.13; dist = 4.3 if avant == 0.0 else 5.7; auto = true; libre = 9.0
func _cam(p: Vector3, l: Vector3, f: float) -> void:
	if st != null: p = Vector3(clampf(p.x, -5.3, 5.6), clampf(p.y, 0.16, 3.9), clampf(p.z, -7.0, 6.3))
	jeu.cam.look_at_from_position(ICI + p, ICI + l, Vector3.UP); jeu.cam.fov = f; jeu.cam.h_offset = 0.0; jeu.cam.v_offset = 0.0
func _orb() -> Array: return [Vector3(sin(yv) * cos(pv), sin(pv), -cos(yv) * cos(pv)) * dv + fv, fv]
func tick(dt: float) -> void:
	dt = minf(dt, 0.034); t += dt; libre += dt; var f := 42.0
	if auto and libre > 2.5 and etat == "choix": yaw += dt * 0.16
	yv = lerpf(yv, yaw, 1.0 - exp(-dt * 7.0)); pv = lerpf(pv, pit, 1.0 - exp(-dt * 7.0)); dv = lerpf(dv, dist, 1.0 - exp(-dt * 7.0)); fv = fv.lerp(foc, 1.0 - exp(-dt * 6.0))
	match etat:
		"intro":
			voile = 1.0 - smoothstep(0.0, 0.55, t); _eclaire(smoothstep(0.9, 2.6, t)); var e := smoothstep(5.6, 6.2, t); jeu.bike.set_light(e)
			if st != null: st.dose(st.kf, 1.0 if t > 1.1 else float(int(t * 17.0) % 3 != 0) * smoothstep(0.1, 0.5, t))
			for i in range(4, tubes.size()): tubes[i].emission_energy_multiplier = tubes[i].get_meta("e") * (1.0 if t > 1.1 else float(int(t * 17.0) % 3 != 0) * smoothstep(0.1, 0.5, t))
			if t > 5.55 and not bip.has("dem"): bip.dem = true; jeu.snd.demarre.play()
			if t < 2.4: var u := smoothstep(0.0, 2.4, t); _cam(Vector3(lerpf(2.4, 1.2, u), lerpf(2.7, 2.4, u), lerpf(1.9, 0.9, u)), Vector3(0, lerpf(3.0, 2.8, u), Z), lerpf(44.0, 50.0, u))      # l'enseigne s'allume
			elif t < 5.2: var u := smoothstep(2.4, 5.2, t); _cam(Vector3(lerpf(-3.6, -4.3, u), 0.75 + 0.35 * u, lerpf(5.4, -4.6, u)), Vector3(lerpf(-7.2, -0.6, u * u), 0.55, lerpf(2.6, 0.0, u)), 48.0)      # le long des motos garees
			elif t < 7.0: var u := smoothstep(5.2, 7.0, t); _cam(Vector3(lerpf(-0.55, 0.75, u), lerpf(0.55, 0.85, u), lerpf(-2.6, -2.9, u) - avant * 1.15), Vector3(0, 0.72, -0.4 - avant), 36.0)      # face au phare, le moteur demarre
			else:
				var u := smoothstep(7.0, ENTREE, t); var O := _orb(); var a := Vector3(0.75, 0.85, -2.9 - avant * 1.15); var b: Vector3 = O[0]; _cam(a.lerp(b, u), Vector3(0, 0.72, -0.4 - avant).lerp(O[1], u), lerpf(36.0, f, u)); ui = smoothstep(7.6, ENTREE, t)
				if sonde != null and not bip.has("so"): bip.so = true; sonde.visible = false; sonde.visible = true
			if t >= ENTREE: etat = "choix"; jeu.bike.set_light(0.35); bip.erase("dem")
		"choix":
			var dr := minf(jeu.get_process_delta_time(), 0.25); voile = maxf(0.0, voile - dr * 2.5); ui = minf(1.0, ui + dr * 3.0); var O := _orb(); _cam(O[0], O[1], f); menu_k = move_toward(menu_k, 1.0 if jeu.hud.atl != "" else 0.0, dr * 3.0); jeu.cam.v_offset = -0.105 * dv * smoothstep(0.0, 1.0, menu_k)      # le panneau du bas ne cache pas le vehicule
		"sortie":
			ui = maxf(0.0, ui - dt * 5.0); var o := smoothstep(0.0, 1.35, t); volet.position.y = 3.36 * o; dehors.emission_energy_multiplier = 5.5 * o; jour.light_energy = 14.0 * o
			if t > 1.15: moto_v += 6.5 * dt; moto_x += moto_v * dt; jeu.bike.v = moto_v
			jeu.bike.yaw = 0.0; jeu.bike.slope = 0.0; jeu.bike.acc = 5.0 if t > 1.15 else 0.0; jeu.bike.zr = move_toward(jeu.bike.zr, 0.03 if t > 1.15 else 0.0, dt * 0.2); jeu.bike._visual(dt); jeu.bike.position = ICI + Vector3(0, lerpf(haut, 0.0, smoothstep(0.9, 1.7, moto_x)), -moto_x)
			var u := smoothstep(0.0, 1.3, t); var O := _orb(); _cam((O[0] as Vector3).lerp(Vector3(0.9, 1.55 + avant * 0.15, 3.7 + avant), u), (O[1] as Vector3).lerp(Vector3(0, 0.95, -moto_x - 0.6), u), lerpf(f, 58.0, u)); voile = 0.0; bip.blanc = smoothstep(2.35, DEPART, t)
			jeu.hud.blanc = bip.blanc
			if t >= DEPART:
				quitte(); jeu.hud.blanc = 1.0
				if suite == "ville": jeu.sort_repaire()
				elif suite == "start": jeu.start_game()
				else: jeu.campagne(suite == "neuve")
				suite = "start"
