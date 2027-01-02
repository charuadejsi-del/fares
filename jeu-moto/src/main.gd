extends Node3D
## Dzair Moto - boucle de jeu, livraisons, camera, lumiere, sons.
var city: City; var life: Life; var bike: Bike; var hud: Hud; var garde: Garde
var cam: Camera3D; var sun: DirectionalLight3D; var env: Environment; var rain_mesh: MeshInstance3D
var temps: Temps = null      # PC : horloge continue
var time_i := 1:
	set(v):
		time_i = v; if temps != null and Temps.ecrit: temps.regle(Temps.REP[v])
var rain := false; var night := 0.0
var t := 0.0
const PRES := 0.12      # plan de coupe de la camera
const BOURSE := 100000      # argent de depart en balade libre : essence, atelier, peinture, depannage, amendes
var money := 0; var best := 0; var done := 0
var stage := 0; var target = null; var from_i := -1; var time_left := 0.0; var time_tot := 0.0
var gomme: Gomme = null; var route := PackedVector3Array(); var route_t := 0.0; var route_node: MeshInstance3D; var route_mat: ShaderMaterial; var beacon: Node3D
var cam_mode := 0; var cam_yaw := 0.0; var cam_pos := Vector3.ZERO; var cam_rel := Vector3.INF      # apres une chute, la camera quitte le pilote en douceur
var shake := 0.0
var snd := {}
var K: Carte; var coins_node: Node3D; var coins: MultiMesh; var coin_pos: Array = []; var coin_id := PackedInt64Array(); var coin_off := {}; var coin_at := Vector3.INF
var gps = null; var zone = null; var zone_t := 0.0; var dep := Vector3.ZERO; var dep_yaw := 0.0
var auto := false; var stuck := 0.0; var headless := DisplayServer.get_name() == "headless"
var atelier: Atelier; var meteo: Meteo; var hawma: Hawma = null      # campagne « ولد الحومة »
const SAVE := "user://dzair.cfg"

var boot: Node = null      # ecran de chargement : la construction lui rend la main entre les etapes
func _etape(k: float, t: String) -> void:
	if boot == null: return
	boot.avance(k, t); await get_tree().process_frame; if Gfx.PC: await get_tree().process_frame
## part de la barre confiee a la ville ou a la circulation
func _part(a: float, b: float) -> Callable:
	if boot == null: return Callable()
	return func(f: float, t: String) -> void: boot.avance(lerpf(a, b, f), t); await get_tree().process_frame
func _ready() -> void:
	if OS.get_environment("DZ_R") == "0": RenderingServer.render_loop_enabled = false      # essai sans dessin
	randomize(); if boot != null: set_process(false); set_process_input(false); set_process_unhandled_input(false)
	if boot != null and not Gfx.PC: get_viewport().disable_3d = true      # rien de la ville ne se montre avant qu'elle soit prete
	var cv := ConfigFile.new(); cv.load(SAVE); var vq := OS.get_environment("DZ_VILLE"); Carte.choisir(int(vq) if vq != "" else int(cv.get_value("s", "ville", 0)))
	var z := [0.52, 0.62, 0.70, 0.74, 0.80] if Gfx.PC else [0.03, 0.50, 0.66, 0.70, 0.78]      # fin de : fichiers, ville, circulation, moto, interface
	city = City.new(); add_child(city); city.pas = _part(z[0], z[1]); await city.build(); K = city.K; Gfx.marque("centre"); await _etape(z[1], "حركة المرور والمارة")
	life = Life.new(); add_child(life); life.pas = _part(z[1], z[2]); await life.setup(city); await _etape(z[2], "الدراجة والسائق")
	if Carte.VILLE == 1: var dq: Array = K.J.depart; dep = Vector3(dq[0], K.height(dq[0], dq[1]), dq[1]); dep_yaw = dq[2]
	else: var a0 := K.rocade(-46.0, 1.2); dep = Vector3(a0[0].x, K.height(a0[0].x, a0[0].y), a0[0].y); dep_yaw = atan2(-a0[1].x, -a0[1].y)      # depart : rocade, devant la Grande Poste
	bike = Bike.new(); bike.city = city; bike.life = life; add_child(bike); bike.build(); bike.crashed.connect(_on_crash); Gfx.marque("moto"); await _etape(z[3], "الضوء والصوت")
	cam = Camera3D.new(); cam.near = PRES; cam.far = 9000.0 if Gfx.PC else 3600.0; cam.fov = 62.0; add_child(cam); cam.current = true
	env = Environment.new(); var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	env.background_mode = Environment.BG_SKY; env.sky = Sky.new(); env.sky.sky_material = PanoramaSkyMaterial.new(); env.sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_white = 6.0; env.tonemap_exposure = 1.0
	env.fog_enabled = true; env.fog_sky_affect = 0.0; env.glow_enabled = false
	sun = DirectionalLight3D.new(); sun.shadow_enabled = true; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; sun.directional_shadow_max_distance = 75.0; sun.directional_shadow_split_1 = 0.2; sun.shadow_bias = 0.04; sun.shadow_normal_bias = 1.2; sun.directional_shadow_fade_start = 0.85; add_child(sun)
	if Gfx.PC: _env_pc()
	_rain(); _coins(); _markers(); _sounds(); if Gfx.PC: gomme = Gomme.new(); add_child(gomme); gomme.setup(self); life.gomme = gomme
	var cl := CanvasLayer.new(); add_child(cl); hud = Hud.new(); hud.game = self; cl.add_child(hud); hud.pressed.connect(_on_button)
	garde = Garde.new(); add_child(garde); garde.setup(self); places = Places.new(); add_child(places); places.setup(self); atelier = Atelier.new(); add_child(atelier); atelier.setup(self); if Repaire.possible(): repaire = Repaire.new(); add_child(repaire); repaire.setup(self)
	hud.pv = PlanVue.pour(hud)
	if Gfx.PC: motos = Motos.new(); add_child(motos); motos.setup(self)
	meteo = Meteo.new(); add_child(meteo); meteo.setup(self)
	var cf := ConfigFile.new(); if cf.load(SAVE) == OK: best = cf.get_value("s", "best", 0)
	var pz = cf.get_value("s", "perso", {}); if pz is Dictionary: Perso.C = pz
	Commandes.lit(cf.get_value("s", "manette", {})); fil = bool(cf.get_value("s", "fil", not Gfx.PC))
	Miroirs.ACTIF = clampi(int(cf.get_value("s", "mir", 1)), 0, 1); var cra = cf.get_value("s", "crasse", {}); if cra is Dictionary: Auto.SALE = cra
	bike.deg.unpack(cf.get_value("s", "deg", {})); meteo.visiere = clampi(int(cf.get_value("s", "vis", 0)), 0, 2); var tz = cf.get_value("s", "teinte", {}); if tz is Dictionary: bike.teintes = tz
	bike.repeindre(int(bike.teintes.get(bike.modele, 0))); var mo := str(cf.get_value("s", "moto", "tmax")); bike.chaussure = str(cf.get_value("s", "shoe", "tn")); if Bike.dispo(mo) and Rider.SHOES.has(bike.chaussure) and (mo != "tmax" or bike.chaussure != "tn"): bike.build(mo)
	hawma = Hawma.new(); add_child(hawma); hawma.setup(self); var anc := Partie.migre(cf)      # ancienne partie : copie gardee, moto, degats et teintes repris par le mode libre
	if not anc.is_empty(): _save()
	for l in find_children("*", "Label3D", true, false): Gfx.police(l)
	Gfx.marque("interface"); await _etape(z[4], "الحومة تاعك")
	var rt = cf.get_value("s", "papiers", {}); if rt is Dictionary and not rt.is_empty(): garde.pap.retenus_ = rt; garde.pap.ou = "garde"
	city.index_extra(); quality = clampi(int(cf.get_value("s", "quality" if Gfx.PC else "qualite2", 0 if Gfx.LEGER else 1 if Gfx.WEB and not Gfx.HQ else 2)), 0, 3); soft = clampi(int(cf.get_value("s", "soft", 0)), 0, quality) if Gfx.PC else 0; show_fps = cf.get_value("s", "fps", OS.has_feature("web")); cap_i = clampi(int(cf.get_value("s", "cap2", 1 if Gfx.PC else 0)), 0, CAPS.size() - 1); apply_quality(true); place_bike(dep, dep_yaw)
	temps = Temps.new(self) if Gfx.PC else TempsLeger.new(self); temps.regle(float(cf.get_value("s", "h24", 9.0))); temps.tick(0.0)
	apply_time(); Gfx.marque("quartier")
	print("Dzair Moto pret en ", Time.get_ticks_msec(), " ms")
	if OS.get_environment("DZ_AUDIT") != "":
		var acc := {}; _audit(self, acc); var ks := acc.keys(); ks.sort_custom(func(a, b): return acc[a].x > acc[b].x)
		for k in ks.slice(0, 45): print("AUDIT ", acc[k], " ", k)
		get_tree().quit(); return
	var cas := false; for v in ["DZ_STAT", "DZ_SMOKE", "DZ_SHOT", "DZ_AUDIT"]: cas = cas or OS.get_environment(v) != ""
	if Gfx.PC and not headless: reflets = Reflets.new(); add_child(reflets); reflets.regle(QUAL_PC[quality].refl)
	if not headless and not cas: hangar = Hangar.new(); add_child(hangar); hangar.setup(self); hud.cover = null; Gfx.marque("garage")
	if boot != null: await _chauffe()
	if Gfx.PC and (not headless or OS.get_environment("DZ_PAD") != ""): manette = Manette.new(); add_child(manette); manette.setup(self)      # tous les boutons ; gachettes et sticks sont lus dans _controls
	if Dev.permis() and (not headless or OS.get_environment("DZ_STAT") == "8"): dev = Dev.new(); add_child(dev); dev.init(self)
	if OS.get_environment("DZ_CAMP") != "": var es := EssaiCampagne.new(); es.g = self; add_child(es); return
	if OS.get_environment("DZ_STAT") == "8": set_process(false); _dev_ok(); get_tree().quit(); return
	if OS.has_feature("web"): web_q = str(JavaScriptBridge.eval("location.search"))
	if web_q.contains("jouer"): await get_tree().create_timer(3.0).timeout; _on_button("start"); auto = web_q.contains("seul")      # essais
	if OS.get_environment("DZ_STAT") == "2": _tours(); return
	if OS.get_environment("DZ_STAT") == "3": _trafic(); return
	if OS.get_environment("DZ_STAT") == "4": set_process(false); hud.mode = "play"; _garde_ok(); get_tree().quit(); return
	if OS.get_environment("DZ_STAT") == "10": set_process(false); hud.mode = "play"; _integre_ok(); get_tree().quit(); return
	if OS.get_environment("DZ_STAT") == "9": set_process(false); hud.mode = "play"; _chute_ok(); get_tree().quit(); return
	if OS.get_environment("DZ_STAT") == "7": set_process(false); hud.mode = "play"; _pluie_ok(); get_tree().quit(); return
	if OS.get_environment("DZ_STAT") == "6": set_process(false); hud.mode = "play"; _police_ok(); get_tree().quit(); return
	if OS.get_environment("DZ_STAT") == "5": set_process(false); hud.mode = "play"; _degats_ok(); get_tree().quit(); return
	if OS.get_environment("DZ_STAT") != "": _stat(); return
	if OS.get_environment("DZ_SMOKE") != "": _smoke()
	elif OS.get_environment("DZ_SHOT") != "": quality = int(OS.get_environment("DZ_Q")) if OS.get_environment("DZ_Q") != "" else 2; apply_quality(true); _shots()

var hangar: Hangar = null; var reflets: Reflets = null; var film := not OS.has_feature("web")
var web_q := ""
## pose la moto quelque part et charge tout de suite la ville autour
func place_bike(p: Vector3, yaw: float) -> void:
	coupe_visite()
	city.stream(p, true); p.y = city.base_y(p); bike.reset_to(p, yaw); cam_yaw = yaw; cam_pos = Vector3.ZERO; city.tick_trees(p, true); if garde: garde.remise()
	life.view = bike.fwd(); life.pfw = bike.fwd(); life.populate(p); coin_at = Vector3.INF; route = PackedVector3Array(); zone = null
	if target or gps: _reroute()
## place la moto dans le virage de reference (route de la colline, descente vers la ville)
func to_bend() -> void:
	var A := city.hillroad.at(106.0); var f: Vector3 = -A[2]; place_bike(A[0] + f.cross(Vector3.UP) * 1.6, atan2(-f.x, -f.z))

## rendu PC : reflets, occlusion, lumiere indirecte a l'ecran, lumiere volumetrique
func _env_pc() -> void:
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true; env.ssao_radius = 1.5; env.ssao_intensity = 2.7; env.ssao_power = 1.5; env.ssao_detail = 0.6; env.ssao_light_affect = 0.12
	env.ssil_radius = 5.0; env.ssil_intensity = 0.9
	env.ssr_max_steps = 44; env.ssr_fade_in = 0.12; env.ssr_fade_out = 2.0; env.ssr_depth_tolerance = 0.35
	env.volumetric_fog_density = 0.0016; env.volumetric_fog_anisotropy = 0.62; env.volumetric_fog_length = 130.0; env.volumetric_fog_detail_spread = 2.0; env.volumetric_fog_ambient_inject = 0.05; env.volumetric_fog_sky_affect = 0.15; env.volumetric_fog_gi_inject = 0.0
	env.glow_enabled = true; env.glow_intensity = 0.65; env.glow_strength = 0.95; env.glow_bloom = 0.02; env.glow_hdr_threshold = 1.15; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.adjustment_enabled = true; env.adjustment_contrast = 1.15; env.adjustment_saturation = 1.20
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS; sun.directional_shadow_split_1 = 0.055; sun.directional_shadow_split_2 = 0.16; sun.directional_shadow_split_3 = 0.42; sun.directional_shadow_blend_splits = true; sun.shadow_bias = 0.05; sun.shadow_normal_bias = 1.4; sun.light_volumetric_fog_energy = 1.4

## la camera ne doit pas entrer dans un vehicule
func _in_car(q: Vector3) -> bool:
	for c in life.cars:
		var d: Vector3 = q - c.pos
		if absf(d.x) > c.hl + 3.0 or absf(d.z) > c.hl + 3.0 or d.y > (4.3 if c.big or c.tire != null else 1.9) or d.y < -1.0: continue
		if absf(d.dot(c.dir)) < c.hl + 0.45 and absf(d.dot(c.dir.cross(Vector3.UP))) < c.hw + 0.45: return true
	return false

func time_name() -> String: return temps.texte() + "  " + temps.moment() if temps != null else ["نهار", "غروب", "ليل"][time_i]

## heure et ciel. La couverture nuageuse (meteo.C) melange les deux ciels sans coupure
func apply_time() -> void:
	_ciel(true); if reflets != null: reflets.refais()
func ciel_maj() -> void: _ciel(false)
func _ciel(neuf: bool) -> void:
	if temps != null: temps.applique(neuf); return
	var nu: float = meteo.C
	var T = [
		{sky = "sky_day", d = Vector3(-0.72, -0.62, 0), c = Color(1.0, 0.92, 0.78), e = 1.6, a = 1.18, fog = Color(0.74, 0.80, 0.86), fd = 0.0005, n = 0.0},
		{sky = "sky_sunset", d = Vector3(-0.44, -0.42, 0), c = Color(1.0, 0.85, 0.68), e = 1.65, a = 1.0, fog = Color(0.86, 0.74, 0.70), fd = 0.0006, n = 0.0},
		{sky = "sky_night", d = Vector3(-0.8, -0.6, 0), c = Color(0.55, 0.66, 1.0), e = 0.36, a = 1.1, fog = Color(0.07, 0.09, 0.15), fd = 0.0022, n = 1.0}][time_i]
	night = T.n; var sky: String = T.sky; var e: float = T.e; var fog: Color = T.fog; var fd: float = T.fd; var am: float = T.a
	if time_i < 2: e *= lerpf(1.0, 0.22, nu); fog = fog.lerp(Color(0.60, 0.63, 0.66) if time_i == 0 else Color(0.52, 0.47, 0.47), nu); am = lerpf(am, 0.8 if time_i == 0 else 0.6, nu); night = maxf(night, 0.3 * nu); if nu > 0.5 and not Gfx.PC: sky = "sky_rain"
	fd = lerpf(fd, 0.0042 if time_i < 2 else 0.0045, nu)
	if neuf or (not Gfx.PC and sky != ciel_nom): ciel_nom = sky; var sk := Sky.new(); var pm := PanoramaSkyMaterial.new(); pm.panorama = City.tx(sky); sk.sky_material = pm; sk.radiance_size = Sky.RADIANCE_SIZE_128; env.sky = sk
	env.sky_rotation = Vector3(0, [0.0, -0.42, 0.0][time_i], 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if time_i == 2 else Environment.AMBIENT_SOURCE_SKY; env.ambient_light_color = Color(0.30, 0.38, 0.62) if time_i == 2 else Color(0.74, 0.74, 0.75); env.ambient_light_sky_contribution = [0.55, 0.85, 0.0][time_i]; env.tonemap_exposure = [0.92, 1.05, 1.25][time_i]
	env.ambient_light_energy = am; env.background_energy_multiplier = 1.0; env.fog_light_color = fog; env.fog_density = fd
	sun.rotation = T.d; sun.light_color = T.c; sun.light_energy = e; sun.shadow_opacity = 0.96
	if Gfx.PC: _time_pc(neuf, nu)
	RenderingServer.global_shader_parameter_set("sun_dir", sun.global_transform.basis.z if sun.is_inside_tree() else sun.transform.basis.z)
	city.set_time(night, meteo.H); life.set_night(night); Agent.nuit(night); bike.set_light(night); if neuf: meteo._envoie(); rain_mesh.visible = meteo.I > 0.01
var ciel_nom := ""

func _time_pc(neuf: bool, nu: float) -> void:
	if neuf: _ciel_pc()
	(env.sky.sky_material as ShaderMaterial).set_shader_parameter("nu", nu if time_i < 2 else 0.0); (env.sky.sky_material as ShaderMaterial).set_shader_parameter("disc", (1.0 - smoothstep(0.1, 0.6, nu)) if time_i < 2 else 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = [1.0, 1.0, 1.0][time_i]; sun.light_energy = ([2.5, 2.7, 0.30][time_i]) * (lerpf(1.0, 0.16, nu) if time_i < 2 else 1.0)
	sun.light_specular = lerpf(0.12, 0.04, nu) if time_i < 2 else 0.4; env.glow_hdr_threshold = [2.6, 2.0, 1.15][time_i]; env.glow_intensity = [0.40, 0.50, 0.65][time_i];      # de jour, pas d'eblouissement sur les vitres et les carrosseries
	_suite_pc(nu)
func _ciel_pc() -> void:
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/sky_pc.gdshader"); sm.set_shader_parameter("pano", (env.sky.sky_material as PanoramaSkyMaterial).panorama)
	sm.set_shader_parameter("amb_sat", [0.32, 0.45, 0.55][time_i]); sm.set_shader_parameter("amb_gain", [1.25, 1.2, 1.15][time_i]); sm.set_shader_parameter("amb_tint", [Color(1.0, 0.985, 0.96), Color(1.0, 0.97, 0.95), Color(1, 1, 1)][time_i]); sm.set_shader_parameter("pano2", City.tx("sky_rain"))
	var sk := Sky.new(); sk.sky_material = sm; sk.process_mode = Sky.PROCESS_MODE_QUALITY; env.sky = sk
	env.sky.radiance_size = Sky.RADIANCE_SIZE_256
func _suite_pc(nu: float) -> void:
	sun.light_color = [Color(1.0, 0.945, 0.86), Color(1.0, 0.80, 0.58), Color(0.55, 0.66, 1.0)][time_i]; env.tonemap_exposure = [1.22, 1.28, 1.5][time_i]; 
	env.background_energy_multiplier = [1.15, 1.15, 0.8][time_i]; env.volumetric_fog_albedo = [Color(0.86, 0.90, 0.95), Color(0.98, 0.86, 0.74), Color(0.6, 0.7, 0.9)][time_i]; env.volumetric_fog_density = lerpf([0.00025, 0.0010, 0.0016][time_i], 0.0035, nu)
	sun.shadow_enabled = time_i != 2; env.fog_density = lerpf([0.00014, 0.00022, 0.0009][time_i], 0.0024, nu); env.fog_aerial_perspective = 0.45; sun.light_angular_distance = 0.5 if quality >= 3 else 0.0

func _rain() -> void:
	rain_mesh = MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 4.5; c.bottom_radius = 4.5; c.height = 11.0; c.cap_top = false; c.cap_bottom = false; rain_mesh.mesh = c
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/rain.gdshader"); m.set_shader_parameter("amount", 1.0); rain_mesh.material_override = m; rain_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(rain_mesh)
	if Gfx.HQ: c.top_radius = 17.0; c.bottom_radius = 17.0; c.height = 26.0; m.set_shader_parameter("amount", 0.40)      # les vraies gouttes occupent les abords ; ce rideau ne fait que le fond
	var r2 := rain_mesh.duplicate(); r2.scale = Vector3(2.2, 1.3, 2.2); rain_mesh.add_child(r2)

func _coins() -> void:
	var g := Geo.new(); var m := StandardMaterial3D.new(); m.albedo_color = Color(1.0, 0.72, 0.2); m.metallic = 0.7; m.roughness = 0.25; m.emission_enabled = true; m.emission = Color(1, 0.6, 0.1); m.emission_energy_multiplier = 0.35
	g.tube(m, Vector3(0, 0, -0.03), Vector3(0, 0, 0.03), 0.3, 0.3, 20); g.tube(m, Vector3(0, 0, 0.03), Vector3(0, 0, -0.03), 0.3, 0.3, 20)
	coins = MultiMesh.new(); coins.transform_format = MultiMesh.TRANSFORM_3D; coins.mesh = g.mesh(); coins.instance_count = 160; coins.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new(); coins_node = mi; mi.multimesh = coins; mi.custom_aabb = AABB(Vector3(-6000, -20, -4000), Vector3(12500, 260, 8000)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
## pieces : rangees de cinq dans certaines rues, recalculees autour du joueur
func _coin_fill(p: Vector3) -> void:
	coin_at = p; coin_pos.clear(); coin_id.clear(); var seen := {}; var cx := floori(p.x / 64.0); var cz := floori(p.z / 64.0)
	for x in range(cx - 2, cx + 3):
		for z in range(cz - 2, cz + 3):
			for e in K.grid.get(x * 100000 + z, PackedInt32Array()):
				if seen.has(e): continue
				seen[e] = 1; var ty := K.etype(e); if not ty in [0, 2] or K.elen[e] < 60.0 or (e * 7919) % 11 > 2: continue
				var q := K.edge_pts(e); var o := minf(K.half(e) * 0.5, 2.0) * (1.0 if e % 2 else -1.0); var s := K.elen[e] * 0.5 - 14.0; var L := 0.0; var k := 0
				for i in q.size() - 1:
					var ln := q[i].distance_to(q[i + 1]); var d := (q[i + 1] - q[i]) / maxf(ln, 0.001)
					while k < 5 and s + k * 6.0 < L + ln: var w := q[i] + d * (s + k * 6.0 - L) + Vector2(-d.y, d.x) * o; coin_pos.append(Vector3(w.x, K.height(w.x, w.y) + 0.8, w.y)); coin_id.append(e * 8 + k); k += 1
					L += ln
				if coin_pos.size() > 150: return

func _markers() -> void:
	route_mat = ShaderMaterial.new(); route_mat.shader = load("res://shaders/route.gdshader")
	route_node = MeshInstance3D.new(); route_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(route_node)
	beacon = Node3D.new(); add_child(beacon); var g := Geo.new()
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.vertex_color_use_as_albedo = true
	for i in 28:
		var a := TAU * i / 28.0; var b := TAU * (i + 1) / 28.0; var p := Vector3(cos(a), 0, sin(a)) * 2.4; var q := Vector3(cos(b), 0, sin(b)) * 2.4
		g.quad(m, p, q, q + Vector3.UP * 2.2, p + Vector3.UP * 2.2, Rect2(0, 0, 1, 1), Color(1, 0.7, 0.2, 0.75), Color(1, 0.7, 0.2, 0.0)); g.quad(m, p * 0.12, q * 0.12, q * 0.12 + Vector3.UP * 45, p * 0.12 + Vector3.UP * 45, Rect2(0, 0, 1, 1), Color(1, 0.7, 0.2, 0.4), Color(1, 0.7, 0.2, 0.0))
	g.node(beacon, false); beacon.visible = false

var voix: MoteurSon
func _sounds() -> void:
	voix = MoteurSon.new(); add_child(voix)
	for n in ["wind", "sea", "rain", "city", "skid", "horn", "horn2", "frein", "papier", "coin", "crash", "win", "fail", "pick", "choc", "sifflet", "flash", "neon", "porte", "demarre", "tonnerre", "eclab", "pneu_eau", "tel", "tel_perdu"]:
		var p := AudioStreamPlayer.new(); var s: AudioStreamWAV = load("res://sounds/" + n + ".wav").duplicate()
		if n in ["wind", "sea", "rain", "city", "skid", "pneu_eau", "frein", "horn", "horn2"]: s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_begin = 0; s.loop_end = int(s.get_length() * s.mix_rate) - 1
		p.stream = s; add_child(p); snd[n] = p
		if s.loop_mode != AudioStreamWAV.LOOP_DISABLED: p.volume_db = -80; if not n.begins_with("horn"): p.play()
	life.klaxon.connect(_klaxon); life.choc_v.connect(_choc_voiture); life.touche_p.connect(_touche_pieton)
	snd.coin.volume_db = -8; snd.choc.volume_db = -6; snd.sifflet.volume_db = -10; snd.win.volume_db = -5; snd.pick.volume_db = -6; snd.fail.volume_db = -5

## avertisseur : il sonne tant que la touche est tenue
var hon_on := false; var hon_t := 0.0; var hon_v := 0.0
func klaxonne(on: bool) -> void:
	hon_on = on; if on: hon_t = 0.16; life.klax_t = 1.6
func _avertisseur(dt: float) -> void:
	hon_t = maxf(0.0, hon_t - dt); if hon_on and not (hud.held("horn") or Input.is_physical_key_pressed(KEY_H) or cde("klaxon") > 0.4): hon_on = false
	var on: bool = (hon_on or hon_t > 0.0) and hud.mode == "play"; hon_v = move_toward(hon_v, 1.0 if on else 0.0, dt * (28.0 if on else 18.0)); var p: AudioStreamPlayer = snd.horn if bike.modele in ["cuxi", "r15"] else snd.horn2
	if hon_v > 0.0 and not p.playing: p.play()
	elif hon_v <= 0.0: for q in [snd.horn, snd.horn2]: if q.playing: q.stop()
	if hon_v > 0.0: p.volume_db = linear_to_db(hon_v) - 7.0
var hons: Array = []
func _klaxon(p: Vector3) -> void:      # avertisseur d'une voiture, place dans la rue
	if headless or p.distance_to(bike.position) > 90.0: return
	var a: AudioStreamPlayer3D = null
	for q in hons: if not q.playing: a = q; break
	if a == null:
		if hons.size() >= 3: return
		a = AudioStreamPlayer3D.new(); a.unit_size = 9.0; a.max_distance = 120.0; a.volume_db = -5.0; add_child(a); hons.append(a)
	a.stream = load("res://sounds/klaxon%d.wav" % (2 + randi() % 3)); a.pitch_scale = randf_range(0.92, 1.10); a.position = p; a.play()

var sec_son := 0.0; var pieton_t := 0.0
func _choc_voiture(p: Vector3, f: float) -> void:      # deux voitures qui se heurtent
	if headless or p.distance_to(bike.position) > 80.0 or snd.choc.playing: return
	snd.choc.volume_db = lerpf(-20.0, -4.0, clampf(f / 9.0, 0.0, 1.0)); snd.choc.pitch_scale = randf_range(0.72, 0.85); snd.choc.play()
var renverses: Array = []; var fuite := {}; var bouscule_t := 0.0; var fuite_n := 0.0
## un habitant de mission n'est jamais traverse : la moto bute, il fait un pas de cote
func _bouscule(dt: float) -> void:
	bouscule_t -= dt; fuite_n -= dt; if not Gfx.PC or vis != null or absf(bike.v) < 0.8 or bike.fall > 0.0: return
	var f := bike.fwd(); var r := f.cross(Vector3.UP); var L: Array = clis.duplicate(); if hawma.actif: L.append_array(hawma.pnjs.values()); L.append_array(hawma.partis)
	for n: Pnj in L:
		if n.a == null or not n.visible or n.chute != null: continue
		var q := n.position - bike.position; var x := q.dot(r); if absf(q.dot(f)) > 1.25 + life.gab.y or absf(x) > 0.58 + life.gab.x or absf(q.y) > 1.5 or q.dot(f) * bike.v < -0.3: continue
		if bouscule_t <= 0.0:
			shake = maxf(shake, 0.25); bouscule_t = 2.5; hud.say("بالعقل! راك لاصق فيه", Color(1, 0.7, 0.45), 2.0); if not headless: snd.choc.volume_db = -18.0; snd.choc.pitch_scale = 0.6; snd.choc.play()
		var vb := absf(bike.v)
		if vb > 1.1 and renverses.size() < 5 and fuite_n <= 0.0:      # il est pousse pour de vrai : il titube, ou tombe si le choc est fort
			fuite_n = 0.4; renverses.append(Renverse.new(self, {k = n.a.genre, sc = 1.0, vr = 0.0, lp = [], pos = n.position, yaw = n.rotation.y, ph = 0.0, vit = 0.0, et = 9}, (bike.vel_dir() * bike.v * (0.85 if vb < 3.8 else 1.0) + r * signf(x) * 0.5) * 1.0, vb < 3.8, n)); bike.v *= bike.M / (bike.M + (55.0 if vb < 3.8 else 75.0)); return
		bike.v *= 0.15; if n.but == Vector3.INF: n.va(n.position + r * (1.0 if x >= 0.0 else -1.0) * 0.9 + f * 0.25 * signf(bike.v), 2.2)
## les passants a terre, et la suite : s'arreter aupres du blesse, ou fuir et avoir la police derriere soi
func _renverses(dt: float) -> void:
	for i in range(renverses.size() - 1, -1, -1):
		renverses[i].tick(dt); if renverses[i].fini: renverses.remove_at(i)
	if fuite.is_empty() or hud.mode != "play": return
	fuite.t += dt; var d: float = bike.position.distance_to(fuite.p)
	if absf(bike.v) < 0.6 and d < 20.0:
		fuite.a += dt; if fuite.a > 2.0: fuite = {}; hud.say("مليح، ما هربتش", Color(0.6, 1.0, 0.7), 2.5)
	elif d > 38.0: fuite = {}; garde.poursuite(2, 600); hud.say("هربت من حادث! الشرطة راهي وراك", Color(1.0, 0.45, 0.35), 4.0)
	elif fuite.t > 40.0: fuite = {}
func _touche_pieton(p: Dictionary, m: Vector2) -> void:      # contact avec un passant : il recule, la moto s'arrete presque
	var n := m.normalized() if m.length() > 0.05 else Vector2.RIGHT; p.esq = (p.esq + n * 0.35).limit_length(1.9)
	if pieton_t > 0.0 or bike.fall > 0.0: return
	if Gfx.PC and absf(bike.v) > 1.1 and absf(bike.v) <= 3.8 and renverses.size() < 4 and Agent.dispo(p.k) and p.et != 9:      # poussee : il perd l'equilibre et se rattrape
		renverses.append(Renverse.new(self, p, bike.vel_dir() * bike.v * 0.85 + Vector3(n.x, 0, n.y) * 0.5, true)); pieton_t = 0.5; bike.v *= bike.M / (bike.M + 55.0); if not headless: snd.choc.volume_db = -18.0; snd.choc.pitch_scale = 0.6; snd.choc.play()
		return
	if Gfx.PC and absf(bike.v) > 3.8 and renverses.size() < 4 and Agent.dispo(p.k) and p.et != 9:      # choc reel : le passant tombe
		var v0 := bike.vel_dir() * bike.v; renverses.append(Renverse.new(self, p, v0)); pieton_t = 0.5; bike.v *= bike.M / (bike.M + 78.0); bike.zfv += 0.6; if bike.auto == null: bike.lean_v += randf_range(-1.6, 1.6)
		shake = maxf(shake, 0.5); life.accident(bike.position); fuite = {p = bike.position, t = 0.0, a = 0.0}
		hud.say("ضربت مواطن! حبّس وعاونو", Color(1, 0.5, 0.35), 3.0); if not headless: snd.choc.volume_db = -8.0; snd.choc.pitch_scale = 0.7; snd.choc.play()
		return
	pieton_t = 1.2; bike.v *= 0.45; bike.zfv += 0.4; hud.say(["رد بالك على الناس!", "بالعقل يا خو!", "الرصيف للناس!"][randi() % 3], Color(1, 0.6, 0.4), 1.6)

const TOUCHES := {F = KEY_F, E = KEY_E, N = KEY_N, B = KEY_B, I = KEY_I, ENTER = KEY_ENTER, ESC = KEY_ESCAPE}
func _on_button(id: String) -> void:
	if id.begins_with("a:"):      # boutons du telephone : ils parlent le meme langage que le clavier
		for on in [true, false]: var ev := InputEventKey.new(); ev.physical_keycode = TOUCHES[id.substr(2)]; ev.keycode = ev.physical_keycode; ev.pressed = on; Input.parse_input_event(ev)
		return
	if hud.cmd: hud.action_cmd(id); return
	if hud.mode == "garage": atelier.action(id); return
	if id == "perso" or id == "pfin" or id.begins_with("pk:") or id.begins_with("pv:"): _prepare(id); return
	if id.begins_with("m_"): _moto(0, id.substr(2)); return
	if id.begins_with("cat_"): if (bike.auto != null) != (id == "cat_auto"): _moto(0, dernier[id.substr(4)] if Bike.dispo(dernier[id.substr(4)]) else Auto.premiere() if id == "cat_auto" else "tmax")
	if id.begins_with("cat_"): return
	if id.begins_with("c_"): bike.repeindre(int(id.substr(2))); _save(); return
	if id.length() == 2 and id[0] in "qfvr" and id[1].is_valid_int():      # reglages de la pause : chaque choix a son bouton
		var n := int(id[1])
		if id[0] == "q" and n != quality: quality = n; soft = 0; apply_quality(true)
		elif id[0] == "f": cap_i = n
		elif id[0] == "v": meteo.visiere = n
		elif id[0] == "r": Miroirs.ACTIF = n
		_save(); return
	if id.begins_with("g_"): hud.filtre = id.substr(2); return
	match id:
		"garage": atelier.entre()
		"tow": hud.mode = "play"; atelier.remorque()
		"start":
			if hangar != null and hangar.visible: hangar.part(); return
			start_game()
			if web_q.contains("virage"): to_bend()
		"histoire", "neuve":
			if hangar != null and hangar.visible: hawma.apercu(id == "neuve"); hangar.suite = id; hangar.part(); return
			campagne(id == "neuve")
		"abandon": hud.mode = "play"; hawma.abandonne()
		"tel": if hawma.actif and hawma.tel != null and vis == null: hawma.tel.bascule()
		"time": pass      # l'heure avance seule, partout
		"vis": meteo.visiere = (meteo.visiere + 1) % 3; _save()
		"pause": pause_game()
		"resume": hud.mode = "play"
		"qual": quality = (quality + 1) % QUAL.size(); soft = 0; apply_quality(true); _save()
		"fps": show_fps = not show_fps; _save()
		"menu": _save(); hawma.ferme(); hud.mode = "menu"; warm = 0 if hangar == null else 24; target = null; gps = null; beacon.visible = false; route = PackedVector3Array(); route_node.mesh = null; place_bike(dep, dep_yaw)
		"map":
			if hud.mode == "map": hud.mode = carte_de
			elif hud.mode in ["play", "pause"]: carte_de = hud.mode; hud.mode = "map"; hud.ouvre_carte()
		"zmoi": hud.mc_ = Vector2(bike.position.x, bike.position.z); if hud.pv != null: hud.pv.centre()
		"nord": if hud.pv != null: hud.pv.droit = true
		"va": hud.bascule_route()
		"zcp": hud.zoom_carte(1.35, hud.size * 0.5)
		"zcm": hud.zoom_carte(1.0 / 1.35, hud.size * 0.5)
		"cam":
			if Gfx.PC and bike.auto != null and hud.desk: cam_mode = {0: 1, 1: 2, 2: 4, 4: 5}.get(cam_mode, 0)      # voiture : loin, conducteur, capot, roue
			else: cam_mode = (cam_mode + 1) % 3 if hud.desk else (cam_mode + 1) % 4
			orb = 0.0; orp = 0.0; zoom = 1.0
		"show": cam_mode = 0 if cam_mode == 3 else 3; orb = 0.0; orp = 0.0; zoom = 1.0; show_a = 0.0
		"cap": cap_i = (cap_i + 1) % CAPS.size(); _save()
		"horn": klaxonne(true)
		"ville": _save(1 - Carte.VILLE); get_tree().reload_current_scene()
		"moto": _moto(1)
		"rot": hangar.auto = not hangar.auto; hangar.libre = 9.0
		"zp": hangar.zoome(1.0)
		"zm": hangar.zoome(-1.0)
		"rc": hangar.recentre()
		"shoe": bike.chaussure = "nike" if bike.chaussure == "tn" else "tn"; bike.build(bike.modele); _save()
		"cred": hud.cred = not hud.cred
		"cmd": hud.ouvre_cmd()
		"ressort": if hangar != null and hangar.visible: hangar.suite = "ville"; hangar.part()

## preparation au garage : la camera va a la piece, chaque choix se voit tout de suite
var coup := 0.0      # coup de gaz pour ecouter l'echappement choisi
func _prepare(id: String) -> void:
	if hangar == null or not hangar.visible or hangar.etat != "choix": return
	match id:
		"perso": hud.atl = str(Perso.categories(bike)[0][0]); hangar.vise(hud.atl)
		"pfin": hud.atl = ""; hangar.recentre(); _save()
		_:
			if id.begins_with("pk:"): hud.atl = id.substr(3); hangar.vise(hud.atl)
			else:
				var n := int(id.substr(3)); Perso.choisit(bike, hud.atl, n); if hud.atl == "p": coup = 1.9
				if hud.atl in ["j", "h"]: hangar.cale()
				if not headless: snd.coin.pitch_scale = 1.0; snd.coin.play()
				_save()
	hud.layout()
func _prepare_pas(cat: int, choix: int) -> void:
	var C := Perso.categories(bike); var i := 0; for k in C.size(): if C[k][0] == hud.atl: i = k
	if cat != 0: _prepare("pk:" + str(C[posmod(i + cat, C.size())][0]))
	if choix != 0: _prepare("pv:%d" % posmod(Perso.valeur(bike, hud.atl) + choix, int(C[i][2])))

## garage de la ville : la partie attend pendant qu'on change de vehicule, puis reprend devant la porte
var repaire: Repaire = null
var motos: Motos = null      # motards de la ville
func entre_repaire() -> void:
	if hangar == null or hangar.visible or hud.mode != "play": return
	coupe_visite(); inv = {}; bike.v = 0.0; hangar.ville = true; hangar.suite = "ville"; warm = 24; film = false; _show_world(false); repaire.visible = false; hud.mode = "menu"; hud.atl = ""; hangar.entre(false); hangar.voile = 1.0
func sort_repaire() -> void:
	hangar.ville = false; _show_world(true); repaire.visible = true; repaire.o = 1.0; repaire.seuil = 3.0; hud.mode = "play"; var d := repaire.devant; place_bike(d, repaire.cap); bike.v = 3.0
	bike.box_case.visible = not hawma.charge().is_empty() if hawma.actif else stage == 1; bike.set_light(night); if hawma.actif: hawma.monte(bike.modele)
	if target != null: beacon.visible = true
	cam_mode = 0; orb = 0.0; orp = 0.0; zoom = 1.0; _save()

## autre moto : d sens dans la liste, ou modele demande
var dernier := {moto = "tmax", auto = "golfr"}      # dernier choix de chaque famille
func gamme() -> Array:
	if hangar != null and hangar.ville and hawma.actif: return hawma.P.d.motos.filter(func(q): return Bike.dispo(q))      # campagne : seulement ce qui est a lui
	return (Auto.ORDRE if bike.auto != null else Bike.ORDRE).filter(func(q): return Bike.dispo(q))
func _moto(d: int, k := "") -> void:
	var L := gamme(); if L.size() < 2 and k == "": return
	var m: String = k if k != "" else L[posmod(L.find(bike.modele) + d, L.size())]; if m == bike.modele: return
	dernier["auto" if bike.auto != null else "moto"] = bike.modele; bike.build(m); dernier["auto" if bike.auto != null else "moto"] = m; _save()
	if hangar != null and hangar.visible: var u := hangar.ui; hangar.entre(false); hangar.voile = 0.35; hangar.ui = u
## campagne : nouvelle partie devant la maison des parents, ou reprise au dernier endroit sur
func campagne(neuve: bool) -> void:
	if hangar != null and hangar.visible: hangar.quitte()
	if hangar != null: _show_world(true); film = false
	meteo.auto = meteo_auto()
	cam_mode = 0; orb = 0.0; orp = 0.0; zoom = 1.0; done = 0; from_i = -1; gps = null; target = null; hud.mode = "play"; hawma.ouvre(neuve or not Partie.existe()); coins_node.visible = false
func meteo_auto() -> bool: return OS.get_environment("DZ_STAT") + OS.get_environment("DZ_SMOKE") + OS.get_environment("DZ_SHOT") == ""
func start_game() -> void:
	coupe_visite(); for z in clis: z.queue_free()
	clis.clear(); cli = null; cli_q = null
	for r in renverses: r._fin()
	renverses.clear(); fuite = {}
	if hawma != null and hawma.actif: hawma.ferme()
	if hangar != null and hangar.visible: hangar.quitte()
	if hangar != null: _show_world(true); film = false
	if not meteo.auto and meteo_auto(): meteo.auto = true; meteo.choisit(0)      # il fait beau au depart ; la suite vient toute seule
	cam_mode = 0; orb = 0.0; orp = 0.0; zoom = 1.0
	money = BOURSE; done = 0; from_i = -1; gps = null; target = null; coin_off.clear(); hud.mode = "play"; place_bike(dep, dep_yaw); new_pickup(true)

## prochaine adresse : le plus souvent dans le quartier, parfois a l'autre bout de la ville
func _pick(p: Vector3, a: float, b: float) -> int:
	var L := []; var best := -1; var bd := 1e9
	for i in city.places.size():
		if i == from_i: continue
		var d: float = city.places[i].pos.distance_to(p); if d >= a and d <= b: L.append(i)
		if d > 90.0 and absf(d - b) < bd: bd = absf(d - b); best = i
	return L[randi() % L.size()] if not L.is_empty() else best

func new_pickup(first := false) -> void:
	stage = 0; bike.box_case.visible = false; var i := _pick(bike.position + (bike.fwd() * 260.0 if first else Vector3.ZERO), 0.0 if first else 120.0, 230.0 if first else 650.0)      # la premiere adresse est devant
	from_i = i; set_target(i); hud.say(("اتبع الخط الأخضر باش تاخذ الطلبية" if fil else "اتبع السهم لفوق باش تاخذ الطلبية") if first else "طلبية جديدة", Color.WHITE, 4.0)

func set_target(i: int) -> void:
	target = city.places[i]; beacon.position = target.pos; beacon.visible = true; _reroute()

func _reach() -> void:
	if stage == 0:
		snd.pick.play(); stage = 1; bike.box_case.visible = true; var far := done > 0 and randf() < 0.3; var i := _pick(target.pos, 1300.0 if far else 300.0, 3600.0 if far else 1300.0)
		from_i = i; set_target(i); if vis == null: _tel_show("طلبية\n" + target.name)
		time_tot = maxf(30.0, path_len() / (minf(5.6 + done * 0.22, 9.0) if Carte.VILLE == 1 else minf(7.4 + done * 0.30, 12.0)) + 22.0); time_left = time_tot; hud.say("انطلق! الزبون ينتظر", Hud.GOLD)
	else:
		snd.win.play(); done += 1; var tip := int(time_left * 4.0); var pay := 200 + int(path_len_from * 0.4) + tip; money += pay; hud.say("تم التوصيل  +%d دج" % pay, Hud.GOLD, 3.5); _save(); new_pickup()
var path_len_from := 0.0
## telephone sorti au moment de prendre la commande : l'adresse s'affiche sur l'ecran, puis il est range
var tel: Node3D; var tel_t := 0.0; var tel_lb: Label3D
func _tel_show(txt: String) -> void:
	if headless: return
	if tel == null:
		tel = Node3D.new(); cam.add_child(tel); var m32 := ResourceLoader.exists("res://models/m32.glb"); var sc: Node = (load("res://models/m32.glb" if m32 else "res://models/tel.glb") as PackedScene).instantiate(); var a := StandardMaterial3D.new(); a.albedo_texture = load("res://models/tex/tel.png"); a.roughness = 0.35; a.metallic = 0.2; var e := StandardMaterial3D.new(); e.albedo_color = Color(0.03, 0.07, 0.14); e.emission_enabled = true; e.emission = Color(0.05, 0.13, 0.28); e.emission_energy_multiplier = 1.0; e.roughness = 0.1
		if m32:      # Samsung M32 : modele complet, l'ecran s'allume devant la vitre
			for c in sc.find_children("*", "MeshInstance3D", true, false): var mi := MeshInstance3D.new(); mi.mesh = c.mesh; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; tel.add_child(mi)
			var ec := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(0.0655, 0.1440); ec.mesh = qm; ec.material_override = e; ec.position = Vector3(0, -0.0015, 0.0049); ec.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; tel.add_child(ec)
		else: for c in sc.find_children("*", "MeshInstance3D", true, false): var mi := MeshInstance3D.new(); mi.mesh = c.mesh; mi.set_surface_override_material(0, a); mi.set_surface_override_material(1, e); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; tel.add_child(mi)
		sc.free(); tel_lb = Label3D.new(); tel_lb.font = load("res://assets/Tajawal-Bold.ttf"); tel_lb.font_size = 48; tel_lb.pixel_size = 0.00021 if m32 else 0.000145; tel_lb.outline_size = 0; tel_lb.position = Vector3(0, 0, 0.0054 if m32 else 0.0016); tel_lb.width = 270.0; tel_lb.autowrap_mode = TextServer.AUTOWRAP_WORD; tel_lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; tel.add_child(tel_lb)
	tel_lb.text = txt; tel_t = 3.6; tel.visible = true
func _tel(dt: float) -> void:
	if tel == null or not tel.visible: return
	tel_t -= dt; if tel_t <= 0.0: tel.visible = false; return
	var a := smoothstep(0.0, 1.0, clampf(minf(3.6 - tel_t, tel_t) * 2.6, 0.0, 1.0)); var k := tan(deg_to_rad(cam.fov) * 0.5) / tan(deg_to_rad(60.0) * 0.5); var asp := get_viewport().get_visible_rect().size.aspect()
	tel.position = Vector3(minf(0.112, 0.070 * asp) * k, lerpf(-0.34, -0.060, a) * k, -0.30); tel.rotation = Vector3(-0.10, -0.30, 0.05); tel.scale = Vector3.ONE * k

func path_len() -> float:
	var L := 0.0
	for i in route.size() - 1: L += route[i].distance_to(route[i + 1])
	path_len_from = L; return L

var dev: Dev = null
func _save(ville := -1) -> void:
	if dev != null and dev.essai: return      # scene de mise au point : la partie enregistree reste intacte
	var hw: bool = hawma != null and hawma.actif; if hw: hawma.sauve()
	if not hw: best = maxi(best, money - BOURSE)
	var cf := ConfigFile.new(); cf.set_value("s", "centre", true); cf.set_value("s", "best", best); cf.set_value("s", "soft", soft); cf.set_value("s", "quality" if Gfx.PC else "qualite2", quality); cf.set_value("s", "fps", show_fps); if temps != null: cf.set_value("s", "h24", temps.h)
	cf.set_value("s", "papiers", garde.pap.retenus_ if garde != null else {}); cf.set_value("s", "cap2", cap_i); cf.set_value("s", "mir", Miroirs.ACTIF); cf.set_value("s", "perso", Perso.C); cf.set_value("s", "manette", Commandes.C); cf.set_value("s", "fil", fil); cf.set_value("s", "crasse", Auto.SALE); cf.set_value("s", "ville", ville if ville >= 0 else Carte.VILLE); cf.set_value("s", "moto", hawma.garde_libre.moto if hw else bike.modele); cf.set_value("s", "shoe", hawma.garde_libre.shoe if hw else bike.chaussure); cf.set_value("s", "deg", hawma.garde_libre.deg if hw else bike.deg.pack()); cf.set_value("s", "teinte", hawma.garde_libre.teintes if hw else bike.teintes); cf.set_value("s", "vis", meteo.visiere); cf.save(SAVE)

## moteur mort : on previent, avec la solution
var panne_t := 0.0
func _panne(dt: float) -> void:
	panne_t -= dt
	if bike.deg.mort and panne_t <= 0.0 and absf(bike.v) < 2.0 and atelier.ici < 0: panne_t = 9.0; hud.say("المحرك معطل: اضغط T لطلب القاطرة" if hud.desk else "المحرك معطل: القاطرة في قائمة الاستراحة", Color(1, 0.6, 0.35), 4.0)
## telephone ouvert : la moto s'arrete, la rue continue de vivre, la camera passe devant le pilote
## ---- PC : le pilote descend et va voir la personne a pied (visite.gd) ----
var vis: Visite = null
func visite(q: Pnj, avec: bool, f := "", lourd := 0.0, caisse := true) -> bool:
	if not Gfx.PIED or auto: return false
	if inv.get("n") == q and inv.rep == "E": return false      # il prefere rester en selle
	if vis is Balade: return vis.et == "libre" and vis.va_voir(q, avec, f, lourd, caisse)
	if vis != null: return vis.n == q and not vis.retour
	if joueur_a_pied(): vis = Balade.lance(self, true, q.position); return vis != null and vis.va_voir(q, avec, f, lourd, caisse)
	if bike.auto != null: return false
	var t0 := Time.get_ticks_usec(); vis = Visite.essaie(self, q, avec, f, lourd, caisse); vis_ms = maxf(vis_ms, (Time.get_ticks_usec() - t0) / 1000.0); return vis != null
var vis_ms := 0.0
## le joueur descend et marche lui-meme (les essais sans ecran gardent l'aller-retour automatique)
var main_forcee := false
func joueur_a_pied() -> bool: return Gfx.PIED and not auto and (not headless or main_forcee)
## a l'arret pres de quelqu'un : F pour descendre et aller le voir, E pour rester en selle. Vrai tant qu'il n'a pas choisi.
var inv := {}
func invite(q: Pnj) -> bool:
	if not joueur_a_pied() or vis != null or q == null or q.a == null or hud.mode != "play" or not garde.chase.is_empty() or garde.en_controle(): return false
	if inv.get("n") != q or t - float(inv.t) > 1.0: inv = {n = q, t = t, rep = ""}
	inv.t = t; return inv.rep == ""
func invite_on() -> bool: return not inv.is_empty() and inv.rep == "" and t - float(inv.t) < 0.25 and is_instance_valid(inv.n) and vis == null
func libre_a_pied() -> bool: return vis is Balade and vis.libre()
func a_pied() -> void:      # descendre et marcher librement, ou remonter
	if hud.mode != "play": return
	if invite_on(): inv.rep = "F"; return
	if vis is Balade: vis.rentre()
	elif vis == null: vis = Balade.lance(self)
func coupe_visite() -> void:
	if vis != null: vis.coupe(); vis = null
func _a_pied(dt: float) -> void:
	life.scene = vis != null and not (vis is Balade and vis.et == "libre") or hawma.actif and absf(bike.v) < 2.0 and (hawma.fige or hawma.cine.on or hawma.recit.parle())
	life.gens.clear(); life.a_terre = Gfx.PC and bike.fall > 0.0 and bike.rel != null; if life.a_terre: life.gens.append(bike.rel.pos)
	for z in renverses: if z.et != "marche": life.gens.append(z.pos)
	for z in garde.chase + garde.libres: var pa_ = z.p if z is Dictionary else z; if pa_ != null and is_instance_valid(pa_.ag) and pa_.ag.u < 0.0: life.gens.append(pa_.ag.global_position)
	life.debout.clear(); for z: Pnj in Pnj.tous: life.debout.append(z.ici())
	if vis == null: return
	life.gens.append(vis.pos); life.debout.append(vis.pos)
	if not garde.chase.is_empty() and vis.et == "face" and vis.X.is_empty(): vis.repart()
	if vis.tick(dt):
		vis = null; if not hawma.actif and stage == 1 and target != null: _tel_show("طلبية\n" + target.name)
		bike.box_case.visible = not hawma.charge().is_empty() if hawma.actif else stage == 1
## mode libre : un vrai client attend au bord du trottoir
const CLIENTS := ["jeune", "cliente", "client", "vieux", "anis", "sarah", "walid", "hadja", "samir", "celia"]
const DIT_P := ["هاي الطلبية، بالعقل عليها خويا", "واجدة! وصّلها ربي يحفظك", "خذ، الزبون راه يستنى", "السلام! هاك الأمانة"]
const DIT_R := ["يعطيك الصحة خويا، وصلت في الوقت", "بارك الله فيك! هاك حقك", "صحّيت، ربي يعاونك", "مليح بزاف، تسلم"]
var cli: Pnj = null; var cli_q = null; var clis: Array = []; var cli_dit := false; var cli_n := 0
func _clients(dt: float) -> bool:      # vrai : la remise est en cours, la mission attend
	for i in range(clis.size() - 1, -1, -1):
		var z: Pnj = clis[i]; var D := z.position.distance_to(bike.position); z.tick(dt, D)
		if D > 60.0 or clis.size() > 4 and i == 0 and vis == null and not is_same(z, cli): clis.remove_at(i); z.queue_free()
	if target == null or auto: return false
	if vis is Plein: return true      # il fait le plein : le pompiste n'est pas le client, la commande attend
	var ou_ := vis.pos if libre_a_pied() else bike.position; var d := Vector2(ou_.x - target.pos.x, ou_.z - target.pos.z).length()
	if vis != null and not libre_a_pied():
		if vis.retour or not vis.place(): return true
		if not cli_dit: cli_dit = true; vis.echange("prend" if stage == 0 else "remet", stage == 1); hud.dit(Pnj.nom(cli.qui), (DIT_P if stage == 0 else DIT_R)[randi() % 4], 3.2); return true
		if vis.occupe() or hud.rep_t > 0.0: return true
		cli_dit = false; cli_q = null; cli = null; _reach(); vis.repart(); return true
	if not is_same(cli_q, target):
		cli = null; if d > 150.0: return false
		cli_q = target; cli_dit = false; cli_n += 1; var T := hawma.trottoir(target.pos); var z := Pnj.new(); add_child(z); z.pose(city, CLIENTS[(cli_n * 7 + int(absf(target.pos.x))) % CLIENTS.size()], T[0], atan2(-T[1].x, -T[1].z)); hawma.debout(z, T[0], T[1]); clis.append(z); cli = z
		if stage == 0: z.porte()
	if cli == null or not is_instance_valid(cli): return false
	cli.regard = bike.position if d < 40.0 else Vector3.INF
	if stage == 1: cli.geste = "signe" if d < 45.0 and d > 8.0 else ""
	if d < 11.0 and bike.fall <= 0.0:
		if absf(bike.v) < 0.8:
			if invite(cli): return true
			if inv.get("n") == cli and inv.rep == "E": inv = {}; cli_dit = false; cli_q = null; cli = null; _reach(); return true      # remise sans descendre
			if visite(cli, stage == 1, "", 0.0): cli.geste = "" if stage == 1 else "donne"; gps = null; beacon.visible = false; return true
			return false
		elif hud.msg_t <= 0.0: hud.say("احبس هنا", Color.WHITE, 0.6)
		return true
	return false
func _vie_tel(dt: float) -> void:
	if temps != null: temps.tick(dt)
	t += dt; city.update_signals(t); city.stream(bike.position); city.tick_trees(cam.position); bike.in_gas = 0.0; bike.in_steer = 0.0; bike.in_wheelie = false; bike.in_brake = 1.0 if absf(bike.v) > 0.3 else 0.0
	var n := ceili(dt / 0.0167)
	for i in n: bike.tick(dt / n)
	bike.update_tail(night); life.view = -cam.global_transform.basis.z; life.pfw = bike.fwd(); life.tick(dt, t, bike.position, absf(bike.v)); life.alerte = ""; meteo.tick(dt); if gomme != null: gomme.tick(dt)
	if not headless: _audio(dt)
	if absf(bike.v) < 2.0 and cam_mode != 3: _cam_plan(bike.position + Vector3.UP * 1.02, bike.yaw + PI - 0.62, 2.45, 0.34, 41.0, dt); cam.h_offset = 0.58 * smoothstep(0.0, 1.0, float(plan.k))
	else: _camera(dt)
## accident a grande vitesse : ralenti, camera basse au bord de la route, puis retour derriere la moto
func _ralenti(dt: float) -> float:
	var r: Releve = bike.rel; r.tr += dt; var k := 0.20 if r.frontal else 0.38
	if r.tr > (3.3 if r.frontal else 2.6) or r.et != "pantin": r.film = false; acc = {}; cam_pos = Vector3.ZERO; cam_rel = Vector3.INF; return 1.0
	return 1.0 if headless else lerpf(k, 1.0, smoothstep(0.85, 2.0, r.tr))
var acc := {}
## plan fixe qui se place en douceur : fouille, scenes de mission. angle : d'ou l'on regarde, autour du sujet
var plan := {}
func _cam_plan(foc: Vector3, angle: float, dist: float, haut: float, fov: float, dt: float) -> void:
	if plan.is_empty(): plan = {f = foc, a = angle, d = dist, h = haut, v = cam.fov, p = cam.position, k = 0.0}
	if absf(wrapf(angle - float(plan.a), -PI, PI)) > 1.2 and plan.k >= 1.0: plan.a = angle; plan.f = foc      # autre plan : coupe franche
	var e := 1.0 - exp(-dt * 2.2); plan.k = minf(1.0, plan.k + dt * 0.9); plan.f = (plan.f as Vector3).lerp(foc, 1.0 - exp(-dt * 4.0)); plan.a = lerp_angle(plan.a, angle, e); plan.d = lerpf(plan.d, dist, e); plan.h = lerpf(plan.h, haut, e)
	var D: float = plan.d; var o: Vector3 = plan.f; var v := Vector3(sin(plan.a), 0, cos(plan.a))
	for i in 9:      # un mur ou une voiture : on se rapproche
		var q := o + v * D * (i + 1) / 9.0; if city.blocked(Vector2(o.x, o.z), Vector2(q.x, q.z)) or _in_car(q + Vector3.UP * plan.h): D *= maxf(0.25, (i - 0.3) / 9.0); break
	var p := o + v * D + Vector3.UP * (float(plan.h) + (float(plan.d) - D) * 0.35); cam.position = (plan.p as Vector3).lerp(p, smoothstep(0.0, 1.0, plan.k)); cam.look_at(o); cam.fov = lerpf(plan.v, fov, smoothstep(0.0, 1.0, plan.k)); cam.h_offset = 0.0; cam.v_offset = 0.0; cam_pos = Vector3.ZERO
func charge_nom() -> String:      # ce qu'il transporte, pour l'agent qui ouvre la caisse
	if hawma != null and hawma.actif: return str(hawma.charge().get("n", ""))
	return "طلبية" if bike.box_case.visible else ""
func _cam_accident() -> void:
	var r: Releve = bike.rel; var c := r.corps.centre() if r.corps != null else bike.position
	if acc.is_empty():
		var f := r.mv.normalized() if not r.frontal and r.mv.length() > 1.0 else bike.fwd(); var s := f.cross(Vector3.UP); var o := bike.position; var bon := {}
		for q in [[2.6, 1.0, 4.6], [2.6, -1.0, 4.6], [5.5, 1.0, 3.2], [5.5, -1.0, 3.2], [0.4, 1.0, 5.2], [0.4, -1.0, 5.2], [3.0, 1.0, 2.4], [3.0, -1.0, 2.4]]:
			var p := o + f * float(q[0]) * (1.0 if r.frontal else 2.2) + s * float(q[1]) * float(q[2]); var ok := not city.blocked(Vector2(o.x, o.z), Vector2(p.x, p.z))
			p.y = city.base_y(p) + 0.75; ok = ok and not _in_car(p) and not _in_car(p.lerp(o + Vector3.UP * 0.8, 0.35)); if ok: bon = {p = p, f = f}; break
		acc = bon if not bon.is_empty() else {p = o - f * 4.5 + Vector3.UP * 2.6, f = f}; acc.v = c
	acc.v = (acc.v as Vector3).lerp(c.lerp(bike.position + Vector3.UP * 0.5, 0.28), 0.14); var z: float = smoothstep(0.0, 2.4, r.tr)
	cam.position = (acc.p as Vector3) + (acc.f as Vector3) * 0.7 * z + Vector3.UP * 0.25 * z; cam.look_at(acc.v); cam.fov = lerpf(54.0, 40.0, z) if cam.position.distance_to(acc.v) < 9.0 else lerpf(50.0, 26.0, z)
	cam.h_offset = randf_range(-0.03, 0.03) * shake; cam.v_offset = randf_range(-0.03, 0.03) * shake; shake = maxf(0.0, shake - 0.03)
## verre et plastique projetes a l'impact
func _eclats(p: Vector3, v: Vector3, n := 46) -> void:
	for k in 2:
		var q := CPUParticles3D.new(); q.top_level = true; q.one_shot = true; q.explosiveness = 0.97; q.amount = n if k == 0 else n / 3; q.lifetime = 1.8; q.direction = (v.normalized() + Vector3.UP * 0.8).normalized(); q.spread = 62.0; q.initial_velocity_min = 1.5; q.initial_velocity_max = 2.5 + v.length() * 0.22; q.gravity = Vector3(0, -9.8, 0); q.angular_velocity_min = -700.0; q.angular_velocity_max = 700.0; q.scale_amount_min = 0.35; q.scale_amount_max = 1.5
		var b := BoxMesh.new(); b.size = Vector3(0.022, 0.006, 0.030) if k == 0 else Vector3(0.075, 0.012, 0.050); var m := StandardMaterial3D.new(); m.albedo_color = Color(0.75, 0.80, 0.84) if k == 0 else Color(0.03, 0.03, 0.035); m.roughness = 0.08 if k == 0 else 0.5; m.metallic_specular = 0.9; b.material = m; q.mesh = b; add_child(q); q.global_position = p; q.emitting = true; q.finished.connect(q.queue_free)
func _on_crash() -> void:
	if Gfx.PC and not headless and bike.rel != null:
		life.accident(bike.position); acc = {}; if bike.rel.frontal: _eclats(bike.position + bike.fwd() * 0.8 + Vector3.UP * 0.7, bike.rel.fl)
		bike.rel.coup.connect(func(_p: Vector3, f: float): snd.choc.volume_db = lerpf(-20.0, -6.0, clampf((f - 2.5) / 8.0, 0.0, 1.0)); snd.choc.pitch_scale = randf_range(0.66, 0.82); snd.choc.play())
	snd.crash.play(); shake = 1.0; hud.say("آي! انتبه للطريق", Color(1, 0.5, 0.4), 2.2); if stage == 1: time_left -= 3.0

## --- itineraire : calcule sur le vrai plan des rues, refait seulement si le joueur s'en ecarte ---
func dest() -> Vector3: return gps.pos if gps != null else target.pos
func _reroute() -> void:
	if target == null and gps == null: return
	var f := bike.fwd(); var to := dest(); var r := K.route(Vector2(bike.position.x, bike.position.z), Vector2(to.x, to.z), Vector2(f.x, f.z), bike.position.y); var yr := bike.position.y; var o := PackedVector3Array()
	r.append(Vector2(to.x, to.z))
	for p in r: if o.is_empty() or Vector2(o[-1].x, o[-1].z).distance_to(p) > 0.4: yr = city.base_y(Vector3(p.x, yr + 0.6, p.y)); o.append(Vector3(p.x, yr, p.y))
	route = o; r_i = 0; route_off = 0; route_left = 0.0; for i in range(1, o.size()): route_left += o[i].distance_to(o[i - 1])
	_draw_route()
var r_i := 0; var route_off := 0; var route_left := 0.0
func _follow() -> void:
	if route.size() < 2: _reroute(); return
	var p := Vector2(bike.position.x, bike.position.z); var bd := 1e9; var bi := r_i; var L := 0.0
	for i in range(maxi(0, r_i - 1), route.size() - 1):
		var a := Vector2(route[i].x, route[i].z); var b := Vector2(route[i + 1].x, route[i + 1].z); var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
		if d < bd + (2.0 if i <= r_i + 2 and i > bi else 0.0): bd = minf(bd, d); bi = i      # a distance voisine, on avance : le virage est considere pris
		L += a.distance_to(b); if L > 260.0: break
	if auto: var ne := K.nearest(p, [], bike.position.y); if not ne.is_empty(): lane_a = clampf(K.half(ne[0]) - 2.95, 0.4, 1.3); axe_a = Carte.VILLE == 1 and K.nlanes(ne[0]) == 1 and K.permis(ne[0], true) and K.permis(ne[0], false) and K.half(ne[0]) > 3.0
	r_i = bi; route_off = route_off + 1 if bd > 17.0 else 0
	if route_off >= 3: _reroute()
	route_left = Vector2(route[r_i + 1].x, route[r_i + 1].z).distance_to(p) if r_i + 1 < route.size() else 0.0; for i in range(r_i + 1, route.size() - 1): route_left += route[i].distance_to(route[i + 1])
	if route_off < 3: _draw_route()
var fil := false      # trait vert sur la chaussee : au PC, seulement si le joueur le remet
func _draw_route() -> void:
	if headless: return
	if not fil: route_node.mesh = null; return
	# points regulierement espaces, virages adoucis, ruban pose sur la chaussee
	var p0 := Vector2(bike.position.x, bike.position.z); var Q := PackedVector2Array(); var L := 0.0; var nx := 3.0; var yd := bike.position.y; var pont := not K.tab.is_empty()
	for i in range(r_i, route.size() - 1):
		var a := Vector2(route[i].x, route[i].z); var b := Vector2(route[i + 1].x, route[i + 1].z); if i == r_i: a = Geometry2D.get_closest_point_to_segment(p0, a, b)
		var ln := a.distance_to(b); if ln < 0.05: continue
		while nx <= L + ln and nx < 140.0: Q.append(a.lerp(b, (nx - L) / ln)); nx += 1.6
		L += ln; if L > 140.0: break
	if Q.size() < 3: route_node.mesh = null; return
	for k in 2:
		var R2 := Q.duplicate(); for i in range(1, Q.size() - 1): R2[i] = Q[i] * 0.5 + (Q[i - 1] + Q[i + 1]) * 0.25
		Q = R2
	var V := PackedVector3Array(); var U := PackedVector2Array(); var C := PackedColorArray(); var I := PackedInt32Array(); var n := Q.size(); var far := n * 1.6
	for i in n:
		var d := (Q[mini(i + 1, n - 1)] - Q[maxi(i - 1, 0)]).normalized(); var r := Vector2(-d.y, d.x) * 0.72; var y := K.height(Q[i].x, Q[i].y) if not pont else city.base_y(Vector3(Q[i].x, yd + 0.6, Q[i].y)); yd = y; var s := i * 1.6; var al := smoothstep(0.0, 6.0, s) * (1.0 - smoothstep(far * 0.55, far, s))
		for sd: float in [-1.0, 1.0]: var w := Q[i] + r * sd; V.append(Vector3(w.x, (maxf(K.height(w.x, w.y), y - 0.1) if not pont else y) + 0.06, w.y)); U.append(Vector2(sd, route_left - s)); C.append(Color(1, 1, 1, al))
		if i > 0: var k := i * 2; I.append_array([k - 2, k - 1, k, k - 1, k + 1, k])
	var A := []; A.resize(Mesh.ARRAY_MAX); A[Mesh.ARRAY_VERTEX] = V; A[Mesh.ARRAY_TEX_UV] = U; A[Mesh.ARRAY_COLOR] = C; A[Mesh.ARRAY_INDEX] = I; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A); m.surface_set_material(0, route_mat); route_node.mesh = m

## --- qualite graphique ---
## Regle de surete : jamais de MSAA en meme temps qu'un tampon 3D intermediaire (resolution reduite, halo, reglages d'image).
## Sur Android, Godot perd alors de la memoire graphique a chaque image (godotengine/godot, tickets 124258 et 126228).
const QUAL := [
	{name = "منخفضة", scale = 0.56, msaa = 0, sh = 18.0, split = false, atlas = 1024, lod = 6.0, far = 0.50, vue = 165.0, pres = 100.0},
	{name = "متوسطة", scale = 0.74, msaa = 0, sh = 38.0, split = false, atlas = 1024, lod = 3.0, far = 0.70, vue = 225.0, pres = 125.0},
	{name = "عالية", scale = 1.0, msaa = 1, sh = 52.0, split = false, atlas = 2048, lod = 1.6, far = 0.90, vue = 330.0, pres = 170.0},
	{name = "قصوى", scale = 1.0, msaa = 1, sh = 110.0, split = true, atlas = 4096, lod = 0.7, far = 1.45, vue = 520.0, pres = 230.0}]
const QUAL_PC := [
	{name = "منخفضة", scale = 0.66, msaa = 0, sh = 90.0, atlas = 2048, lod = 2.0, far = 0.8, ssr = false, refl = false, vol = false, ssil = false, soft = 1, vue = 560.0, pres = 210.0},
	{name = "متوسطة", scale = 0.74, msaa = 0, sh = 100.0, atlas = 2048, lod = 1.0, far = 1.0, ssr = false, refl = true, vol = false, ssil = false, soft = 2, vue = 760.0, pres = 240.0},
	{name = "عالية", scale = 0.92, msaa = 0, sh = 145.0, atlas = 4096, lod = 0.8, far = 1.25, ssr = true, refl = true, vol = false, ssil = false, soft = 3, vue = 980.0, pres = 270.0},
	{name = "قصوى", scale = 1.0, msaa = 2, sh = 230.0, atlas = 8192, lod = 0.5, far = 1.7, ssr = true, refl = true, vol = true, ssil = true, soft = 4, vue = 1300.0, pres = 300.0}]
var quality := 2; var soft := 0; var show_fps := false; var base_scale := 1.0
var q_t := 0.0; var q_n := 0; var fps_now := 0.0; var fps_low := 0.0; var worst := 0.0
func quality_name() -> String: return QUAL[quality].name
func _quality_pc(buffers: bool) -> void:
	var Q: Dictionary = QUAL_PC[quality]; var S: Dictionary = QUAL_PC[maxi(0, quality - soft)]; var vp := get_viewport()
	if buffers: vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][Q.msaa]; vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA; RenderingServer.directional_shadow_atlas_set_size(Q.atlas, false)
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if S.scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR; vp.scaling_3d_scale = S.scale; vp.use_debanding = true; vp.texture_mipmap_bias = -0.45 if S.scale >= 1.0 else -0.8; vp.fsr_sharpness = 0.35
	if reflets != null and reflets.actif != S.refl: reflets.regle(S.refl)
	env.ssr_enabled = S.ssr; env.volumetric_fog_enabled = S.vol; env.ssil_enabled = S.ssil; env.ssao_enabled = true
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][S.soft])
	sun.directional_shadow_max_distance = S.sh; sun.light_angular_distance = 0.5 if S.soft >= 4 else 0.0; vp.mesh_lod_threshold = S.lod; _ranges(S)
func _ranges(S: Dictionary) -> void:
	city.far_k = S.far; city.r_far = S.vue; city.r_near = S.pres; city._cx = 1e9
	for n in city.find_children("*", "GeometryInstance3D", true, false):      # distances d'affichage
		if n.has_meta("r0"): n.visibility_range_end = float(n.get_meta("r0")) * city.far_k

func apply_quality(buffers: bool) -> void:
	if Gfx.PC: _quality_pc(buffers); return
	var Q: Dictionary = QUAL[quality]; var S: Dictionary = QUAL[maxi(0, quality - soft)]; var vp := get_viewport()
	if buffers:      # change la taille des tampons : seulement au lancement, dans le menu ou en pause
		var w := DisplayServer.window_get_size(); base_scale = clampf(1080.0 / float(maxi(1, mini(w.x, w.y))), 0.5, 1.0) * float(Q.scale)
		if Gfx.WEB: base_scale = 1.0; _taille_web([0.55, 0.85, 1.0, 1.35][quality])      # navigateur : la page regle la taille du dessin ; une echelle 3D sous 1 y ralentit (godotengine/godot#119317) et delave les couleurs
		if base_scale > 0.97: base_scale = 1.0
		vp.scaling_3d_scale = base_scale; vp.msaa_3d = Viewport.MSAA_2X if Q.msaa > 0 and base_scale == 1.0 else Viewport.MSAA_DISABLED
		RenderingServer.directional_shadow_atlas_set_size(Q.atlas, true)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if S.split else DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = S.sh; vp.mesh_lod_threshold = S.lod; _ranges(S); if Gfx.LEGER: sun.shadow_enabled = false
func _quality(dt: float) -> void:
	q_t += dt; q_n += 1; worst = maxf(worst, dt)
	if q_t < 1.0: return
	if web_q.contains("mesure"): print("MESURE %.0f img/s  script %.1f ms  appels %d  triangles %d  video %d Mo  qualite %d soft %d taille %.2f" % [q_n / q_t, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576), quality, soft, web_k])
	if Gfx.WEB: JavaScriptBridge.eval("window.dzEtat='%s %d img/s q%d'" % [hud.mode, int(q_n / q_t), quality])
	fps_now = q_n / q_t; fps_low = 1.0 / maxf(worst, 0.001); q_t = 0.0; q_n = 0; worst = 0.0
	if hud.mode != "play" or t < 8.0 or auto: slow = 0; return
	slow = slow + 1 if fps_now < ((90.0 if CAPS[cap_i] == 0 else minf(CAPS[cap_i], 90.0)) * 0.82 if Gfx.PC else 38.0 if Gfx.WEB else 32.0) else maxi(0, slow - 1)      # sous la cible d'images par seconde, la qualite s'allege d'elle-meme
	if slow >= 5 and soft < quality: slow = 0; soft += 1; apply_quality(false)      # allege sans toucher aux tampons
	elif slow >= 5 and Gfx.WEB and web_k > 0.5: slow = 0; web_k *= 0.8; _taille_web(web_t)
var web_k := 1.0; var web_t := 1.0
func _taille_web(k: float) -> void: web_t = k; JavaScriptBridge.eval("window.dzTaille && dzTaille(%.3f)" % (k * web_k))
var slow := 0

## limite d'images par seconde : sans elle, la carte graphique tourne a 100 % pour rien
const CAPS := [60, 90, 120, 0]
var cap_i := 0; var idle := false; var carte_de := "play"      # ecran d'ou la carte a ete ouverte
func cap_name() -> String: return "%d FPS" % CAPS[cap_i] if CAPS[cap_i] > 0 else "FPS ∞"
## menu, pause et carte : la ville n'est plus dessinee (image figee en fond de pause), la carte graphique se repose
func _rest(on: bool) -> void:
	var want: int = 60 if hud.mode == "menu" or hud.mode == "map" and hud.pv != null else 30 if on else CAPS[cap_i]; if Engine.max_fps != want: Engine.max_fps = want
	if on != idle: idle = on; get_viewport().disable_3d = on
func pause_game() -> void:
	if hud.mode != "play": return
	if headless or auto: hud.mode = "pause"; return
	hud.visible = false; await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image(); if im != null and not im.is_empty(): im.resize(maxi(2, im.get_width() / 2), maxi(2, im.get_height() / 2), Image.INTERPOLATE_BILINEAR); hud.fond = ImageTexture.create_from_image(im)
	hud.visible = true; hud.mode = "pause"

var warm := 0; var gener: Generique = null
## derriere l'ecran de chargement : la carte graphique prepare la ville, la pluie, la nuit puis le garage ; le film ne commence que lorsque les images s'enchainent
func _chauffe() -> void:
	get_viewport().disable_3d = false
	var im := func(n: int, k: float, t: String):
		for i in n: _camera(0.016); city.stream(bike.position); boot.avance(k, t); await get_tree().process_frame
	if not Gfx.PC:      # telephone et site : toutes les matieres, puis la rue, puis le garage, derriere la barre
		hud.visible = false; Engine.max_fps = 0; City.tx("sky_rain"); _camera(0.016); _show_world(false)
		var nb: int = await Prechauffe.lance(self, func(f: float): boot.avance(lerpf(0.80, 0.92, f), "ألوان المدينة")); print("Dzair Moto matieres ", nb, " a ", Time.get_ticks_msec(), " ms"); _show_world(true)
		for i in 3: await im.call(1, 0.92 + 0.01 * i, "شوارع العاصمة")
		warm = 24; _show_world(false); hangar.entre(false); bike.rider.visible = true; hangar.jour.light_energy = 1.0; bike.set_light(1.0)
		for i in 4: hangar.pose(0.35 if i == 0 else 1.0); boot.avance(0.95 + 0.01 * i, "المرأب"); await get_tree().process_frame
		film = false; await affiche(); return
	hud.visible = false; Engine.max_fps = 0; bike.set_light(1.0); var n1 := 10 if Gfx.PC else 4; var n2 := 8 if Gfx.PC else 3
	for i in n1: await im.call(1, lerpf(0.80, 0.87, float(i + 1) / n1), "شوارع العاصمة")
	var ti := time_i; var h0 := temps.h if temps != null else 0.0; var ra := rain; time_i = 2; rain = true; meteo.niveau = 2; meteo.I = 1.0; meteo.H = 1.0; meteo.F = 0.9; meteo.C = 1.0; apply_time(); rain_mesh.visible = true; rain_mesh.position = cam.position
	for i in n2: meteo.tick(0.02); city.tick_lamps(cam.position, -cam.global_transform.basis.z, night * city.courant); await im.call(1, lerpf(0.87, 0.92, float(i + 1) / n2), "المطر والليل")
	time_i = ti; rain = ra; meteo.choisit(0, true); if temps != null: temps.regle(h0)
	apply_time(); bike.set_light(0.35); await im.call(3 if Gfx.PC else 1, 0.93, "المطر والليل"); _show_world(false); warm = 24; hangar.entre(false)
	var bon := 0; var t0 := Time.get_ticks_msec()
	for i in 400:
		var a := Time.get_ticks_usec(); hangar.pose(0.35 if i % 3 == 0 else 1.0); await get_tree().process_frame; var d := (Time.get_ticks_usec() - a) / 1000.0; bon = bon + 1 if d < 55.0 else 0; boot.avance(minf(0.94 + i * 0.002, 0.99), "المرأب")
		if i > 8 and (bon >= 6 or Time.get_ticks_msec() - t0 > (4000 if Gfx.WEB else 20000)): break
	await affiche()
## le garage et ses boutons d'abord, le voile s'efface ensuite : jamais l'inverse
func affiche() -> void:
	if boot == null: return
	film = film and Gfx.PC; var b := boot; boot = null; warm = 24; _show_world(false)
	if film and OS.get_environment("DZ_SANS_FILM") == "": gener = Generique.new(); add_child(gener); gener.lance(self); hud.mode = "film"; film = false; set_process(true); set_process_input(true); set_process_unhandled_input(true); b.termine(); print("Dzair Moto affiche en ", Time.get_ticks_msec(), " ms"); return
	hangar.entre(film); hud.visible = true; set_process(true); set_process_input(true); set_process_unhandled_input(true)
	if not film:
		hangar.pose(1.0); hangar.ui = 1.0; bike.set_light(0.35)
		for i in 2: await get_tree().process_frame
	film = false; b.termine(); print("Dzair Moto affiche en ", Time.get_ticks_msec(), " ms")
## telephone et site, premiere nuit de la partie : le phare change les programmes de rendu, ils se preparent sous un voile au lieu de figer la route
var prep := -1.0; var nuit_ok := false
func _premiere_nuit() -> void:
	nuit_ok = true; prep = 0.0; _camera(0.016); await Prechauffe.lance(self, func(f: float): prep = f, true); prep = -1.0
func _show_world(on: bool) -> void:
	for n in [city, life, bike, garde, atelier]: if n.visible != on: n.visible = on
	if not on: rain_mesh.visible = false; if meteo.pl != null: meteo.pl.arrete()
	coins_node.visible = on and not (hawma != null and hawma.actif)

func _process(dt: float) -> void:
	_quality(dt)
	if prep >= 0.0: return
	if night > 0.5 and not nuit_ok and hud.mode == "play" and not Gfx.PC and not headless: _premiere_nuit(); return
	dt = minf(dt, 0.05)
	if gener != null:      # film d'entree, puis le rideau du garage
		if gener.tick(dt): gener.queue_free(); gener = null; warm = 24; _show_world(false); hangar.entre(true)
		return
	if bike.rel != null and bike.rel.film and hud.mode == "play": dt *= _ralenti(dt)
	if hud.mode == "menu":      # le menu couvre tout l'ecran : la ville est calculee une fois (chargement des shaders) puis masquee
		if hangar != null:
			if warm < 24: warm += 1; _rest(false); _camera(dt); city.stream(bike.position); return      # sous le voile : la ville prepare ses matieres
			if not hangar.visible: _show_world(false); hangar.entre(film); film = false
			_rest(false); hangar.tick(dt); _calme(dt); return
		warm += 1; if warm == 24: _show_world(false)
		if not headless: _rest(warm > 24)
		if warm > 24: return
	elif not city.visible: _show_world(true)
	if not headless and hud.mode != "menu": _rest(not hud.mode in ["play", "garage", "tel"])
	_mouse()
	if Gfx.PC and not headless and hawma.actif:
		if hawma.tel_main == null: hawma.tel_main = TelMain.new(); add_child(hawma.tel_main); hawma.tel_main.setup(bike)
		hawma.tel_main.tick(dt, hud.mode == "tel" and absf(bike.v) < 1.5)
	if hud.mode == "tel" and Gfx.PC and garde.chase.is_empty(): _vie_tel(dt); return
	if hud.mode == "pause" or hud.mode == "map" or hud.mode == "tel": return
	if hud.mode == "garage":      # a l'atelier : tout est fige, on tourne autour de la moto
		bike.deg.tick(dt); _camera(dt); return
	t += dt; city.update_signals(t); city.stream(bike.position); city.tick_trees(cam.position); if temps != null: temps.tick(dt)
	bike.retenu = false; life.gab = Vector2(bike.auto.hw - 0.30, bike.auto.hl - 0.90) if bike.auto != null else Vector2.ZERO
	if (hawma.actif and hawma.fige or vis != null) and hud.mode == "play": bike.retenu = true; bike.in_gas = 0.0; bike.in_steer = 0.0; bike.in_wheelie = false; bike.in_brake = 1.0 if absf(bike.v) > 0.3 else 0.0      # dialogue face a face, plein, depart de course
	elif hud.mode == "play" and garde.fouille != null: bike.retenu = true; bike.in_steer = 0.0; bike.in_brake = 1.0 if absf(bike.v) > 0.3 else 0.0; bike.in_gas = 1.0 if Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_Z) or Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_SPACE) else 0.0      # il est descendu de la moto
	elif hud.mode == "play" and garde.arret <= 0.0 and not garde.force: _controls()
	elif garde.arret > 0.0 or garde.force: bike.retenu = true; bike.in_gas = 0.0; bike.in_steer = 0.0; bike.in_brake = 1.0 if absf(bike.v) > 0.3 else 0.0      # controle de police : moto a l'arret
	else: bike.in_gas = 0.0; bike.in_brake = 0.0; bike.in_steer = 0.0
	if auto: _autopilot(dt); if bike.deg.mort: bike.deg.secours()
	var n := ceili(dt / 0.0167)
	for i in n: bike.tick(dt / n)
	if bike.secousse > 0.45 and bike.fall <= 0.0: shake = maxf(shake, bike.secousse * 0.22); if sec_son <= 0.0 and not headless: sec_son = 0.5; snd.choc.volume_db = lerpf(-24.0, -13.0, bike.secousse); snd.choc.pitch_scale = randf_range(0.52, 0.62); snd.choc.play()
	sec_son -= dt; if pieton_t > 0.0: pieton_t -= dt
	if bike.hit_force > 1.5 and bike.fall <= 0.0: shake = maxf(shake, bike.hit_force * 0.05)
	bike.update_tail(night)
	if Gfx.PC and night > 0.05 and Engine.get_process_frames() % 8 == 0: city.tick_lamps(cam.position, -cam.global_transform.basis.z, night * city.courant)
	if bike.rel != null and bike.rel.echec: _respawn()
	life.view = -cam.global_transform.basis.z if cam.is_inside_tree() else Vector3.ZERO; life.pfw = bike.fwd(); life.tick(dt, t, bike.position, absf(bike.v)); if motos != null: motos.tick(dt)
	if life.alerte != "": if hud.mode == "play": hud.say(life.alerte, Color(0.55, 0.78, 1.0), 3.0)
	life.alerte = ""
	if hud.mode == "play" and hawma.actif: hawma.tick(dt); garde.tick(dt); _zone(dt); atelier.tick(); _panne(dt)
	elif hud.mode == "play": _mission(dt); _coin(dt); _bonus(dt); garde.tick(dt); _zone(dt); atelier.tick(); _panne(dt)
	_bouscule(dt); _renverses(dt); _a_pied(dt); atelier.vit(dt)
	if hud.mode == "play": places.tick(dt); if repaire != null: repaire.tick(dt)
	_camera(dt); _tel(dt); meteo.tick(dt); if gomme != null: gomme.tick(dt)
	if reflets != null: reflets.mouille = meteo.H > 0.08; reflets.tick(bike.position, bike.vel_dir() * bike.v, dt)
	if not headless: _audio(dt)      # sans sortie son, les reglages de volume s'accumulent et bloquent le test

func _respawn() -> void:
	coupe_visite()
	var p := Vector2(bike.position.x, bike.position.z); var A := K.nearest(p, [0, 1, 2, 3, 4, 6, 7, 8], bike.position.y); if A.is_empty(): A = K.nearest(p, [0, 1, 2, 3, 4, 6, 7, 8])
	var d: Vector2 = A[6]; var f := bike.fwd(); var ty := K.etype(A[0]); if d.dot(Vector2(f.x, f.z)) < 0.0: d = -d
	var off := 7.75 if ty == 1 else minf(1.5, K.half(A[0]) * 0.4); if ty == 1 and Vector2(-A[6].y, A[6].x).dot(p - A[3]) * A[6].dot(d) < 0.0: d = -d      # reste sur la meme chaussee
	var q: Vector2 = A[3] + Vector2(-d.y, d.x) * off; var yh := 0.0
	if not K.ys.is_empty(): yh = lerpf(K.ys[K.eo[A[0]] + A[1]], K.ys[K.eo[A[0]] + A[1] + 1], A[2]); yh = city.base_y(Vector3(q.x, yh + 0.5, q.y))
	bike.reset_to(Vector3(q.x, yh, q.y), atan2(-d.x, -d.y)); cam_pos = Vector3.ZERO; cam_yaw = bike.yaw; route_off = 9; life.clear_near(bike.position, 8.0)

## nom du quartier a l'entree
func _zone(dt: float) -> void:
	zone_t += dt; if zone_t < 1.0: return
	zone_t = 0.0; var b = null; var bd := 1e9
	for q in city.places:
		if q.main: var d: float = Vector2(bike.position.x - q.c.x, bike.position.z - q.c.y).length(); if d < bd: bd = d; b = q
	if b != null and (zone == null or b.name != zone.name) and bd < 330.0: zone = b; hud.enter(b)
	var L := K.axe.size() / 4; var m := 1e9; var i := 0
	while i < L: m = minf(m, absf(K.axe[i * 4] - bike.position.x) + absf(K.axe[i * 4 + 1] - bike.position.z)); i += 4
	sea_d = m
var sea_d := 200.0

## clavier : raccourcis hors conduite
func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo: return
	if hud.cmd:
		if (e as InputEventKey).physical_keycode in [KEY_ESCAPE, KEY_BACKSPACE]: hud.action_cmd("k_stop" if hud.attente != "" else "k_fin")
		return
	if hud.mode == "menu" and hud.atl != "":
		match (e as InputEventKey).physical_keycode:
			KEY_LEFT: _prepare_pas(0, 1)
			KEY_RIGHT: _prepare_pas(0, -1)
			KEY_UP: _prepare_pas(-1, 0)
			KEY_DOWN: _prepare_pas(1, 0)
			KEY_ESCAPE, KEY_ENTER, KEY_BACKSPACE: _prepare("pfin")
		return
	if dev != null and dev.touche((e as InputEventKey).physical_keycode): return
	if (e as InputEventKey).physical_keycode == KEY_E and hud.mode == "play" and invite_on() and not (hawma.actif and hawma.recit.parle()): inv.rep = "E"; return
	if Gfx.PC and (e as InputEventKey).physical_keycode == KEY_E and atelier.sert_pompe(): return
	if hawma.actif and hawma.touche((e as InputEventKey).physical_keycode): return
	var kc := (e as InputEventKey).physical_keycode; if hud.mode == "map" and kc in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]: hud.pan_carte({KEY_LEFT: Vector2(130, 0), KEY_RIGHT: Vector2(-130, 0), KEY_UP: Vector2(0, 130), KEY_DOWN: Vector2(0, -130)}[kc]); return
	match (e as InputEventKey).physical_keycode:
		KEY_ESCAPE, KEY_P:
			if hud.mode == "play": pause_game()
			elif hud.mode == "pause" or hud.mode == "map": hud.mode = "play"
			elif hud.mode == "garage": atelier.sort()
		KEY_C: if hud.mode == "play": _on_button("cam")
		KEY_R: if hud.mode == "play" and (bike.fall > 0.8 or bike.fall <= 0.0 and absf(bike.v) < 6.0): _respawn()      # moto coincee : remise sur la route
		KEY_V: if hud.mode == "play": _on_button("show")
		KEY_G, KEY_E: if hud.mode == "play" and atelier.ici >= 0: atelier.entre()
		KEY_T: if hud.mode == "play": atelier.remorque()
		KEY_L: _on_button("cap")
		KEY_H: if hud.mode == "play": klaxonne(true)
		KEY_LEFT, KEY_RIGHT, KEY_SPACE:
			if hud.mode == "menu" and hangar != null and hangar.visible:
				if hangar.etat != "choix": hangar.saute()
				elif (e as InputEventKey).physical_keycode != KEY_SPACE: _moto(1 if (e as InputEventKey).physical_keycode == KEY_RIGHT else -1)
		KEY_TAB when hawma.actif: _on_button("tel")
		KEY_M, KEY_TAB: if hud.mode in ["play", "map"]: _on_button("map")
		KEY_F3: _on_button("fps")
		KEY_F:
			if Gfx.PIED: a_pied()
			else: _on_button("fps")
		KEY_ENTER, KEY_KP_ENTER:
			if hud.mode == "menu":
				if hangar != null and hangar.visible and hangar.etat != "choix": hangar.saute()
				elif hangar != null and hangar.ville: _on_button("ressort")
				else: _on_button("histoire")
			elif hud.mode == "pause": hud.mode = "play"
		KEY_F11: if not OS.has_feature("web"): DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
## souris prise par le jeu pendant la conduite (regard libre), rendue dans les menus
var grab := false; var grab_t := 0.0
func _mouse() -> void:
	if headless or not hud.desk: return
	var on := hud.mode == "play" and not auto; var got := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if on and grab and not got and grab_t > 0.8: grab = false; pause_game(); return      # navigateur : Echap a rendu la souris
	if not on:
		grab = false; grab_t = 0.0
		if got: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif got: grab = true; grab_t += get_process_delta_time()
func take_mouse() -> void: if hud.desk and hud.mode == "play" and not headless and not auto: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
func _unhandled_input(e: InputEvent) -> void:
	if hud != null and hud.mode == "menu" and hangar != null and hangar.visible:
		if hangar.etat != "choix":
			if (e is InputEventMouseButton or e is InputEventJoypadButton) and e.pressed: hangar.saute()
		elif hud.cmd: pass
		elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT and hud.touches.values().all(func(i): return i == ""): hangar.orbite(e.relative)
		elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: hangar.zoome(1.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0)
		return
	if hud == null or hud.mode != "play" or not hud.desk: return
	if e is InputEventMouseMotion and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or e.button_mask != 0): orbit(e.relative)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: wheel(1.0)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: wheel(-1.0)
		elif e.button_index == MOUSE_BUTTON_MIDDLE: orb = 0.0; orp = 0.0; zoom = 1.0
		elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and hud._hit(e.position) == "": take_mouse()
var manette: Manette = null
func _axis(a: int, dead := 0.18) -> float:
	if headless or Input.get_connected_joypads().is_empty(): return 0.0
	var v := Input.get_joy_axis(Input.get_connected_joypads()[0], a); return 0.0 if absf(v) < dead else (v - signf(v) * dead) / (1.0 - dead)
func _pad(b: int) -> bool: return not headless and not Input.get_connected_joypads().is_empty() and Input.is_joy_button_pressed(Input.get_connected_joypads()[0], b)

## force d'une action a la manette, 0 a 1 : gachette progressive ou simple bouton
func cde(id: String) -> float:
	var c := Commandes.code(id); return _axis(c - 100, 0.05) if c >= 100 else float(_pad(c))

## guidon relache dans une rue : la moto se remet doucement dans l'axe
func _aide_voie(dt: float) -> void:
	if Gfx.PC: return      # au PC, le vehicule ne tourne que si le joueur tourne
	if auto or bike.fall > 0.0 or absf(bike.in_steer) > 0.05 or bike.v < 5.0 or bike.wheelie > 0.05 or absf(bike.slip) > 0.1: return
	var A := K.nearest(Vector2(bike.position.x, bike.position.z), [], bike.position.y); if A.is_empty() or A[4] > K.half(A[0]) + 1.0: return
	var d: Vector2 = A[6]; var f := bike.fwd(); if d.dot(Vector2(f.x, f.z)) < 0.0: d = -d
	var e := wrapf(atan2(-d.x, -d.y) - bike.yaw, -PI, PI); if absf(e) < 0.26: bike.yaw += clampf(e * 1.5, -0.22, 0.22) * dt * smoothstep(5.0, 9.0, bike.v)
var places: Places
func gaz_voulu() -> bool: return hud.held("gas") or Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W) or cde("gaz") > 0.3
func _controls() -> void:
	var k := func(a, b): return Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b)
	bike.in_gas = 1.0 if hud.held("gas") or hud.held("wheelie") and bike.auto == null or k.call(KEY_UP, KEY_W) else 0.0
	bike.in_brake = 1.0 if hud.held("brake") or k.call(KEY_DOWN, KEY_S) else 0.0
	bike.in_steer = (1.0 if hud.held("right") or k.call(KEY_RIGHT, KEY_D) else 0.0) - (1.0 if hud.held("left") or k.call(KEY_LEFT, KEY_A) else 0.0)
	bike.in_wheelie = hud.held("wheelie") or Input.is_physical_key_pressed(KEY_SPACE) or cde("main") > 0.4
	# manette : gachettes et stick
	bike.in_gas = maxf(bike.in_gas, cde("gaz")); bike.in_brake = maxf(bike.in_brake, cde("frein")); var sx := _axis(JOY_AXIS_LEFT_X, 0.17 if Gfx.PC else 0.10); bike.in_steer = clampf(bike.in_steer + signf(sx) * pow(absf(sx), 1.35 if bike.auto == null else 1.7), -1.0, 1.0)
	var jx := Vector2(_axis(JOY_AXIS_RIGHT_X), _axis(JOY_AXIS_RIGHT_Y)); if jx != Vector2.ZERO: orbit(jx * 14.0)
	_aide_voie(get_process_delta_time())

func _mission(dt: float) -> void:
	if Gfx.PIED and (bike.auto == null or joueur_a_pied()) and _clients(dt): return      # en voiture, E : la livraison se fait a la portiere
	if vis != null: return
	if target == null: return
	beacon.rotation.y += dt; route_t += dt
	if route_t > 0.3: route_t = 0.0; _follow()
	if gps != null:
		if Vector2(bike.position.x - gps.pos.x, bike.position.z - gps.pos.z).length() < 30.0: hud.say("وصلت: " + gps.name, Hud.GOLD); gps = null; _reroute()
	var d := Vector2(bike.position.x - target.pos.x, bike.position.z - target.pos.z).length()
	if d < (5.0 if bike.auto == null else 8.0) and bike.fall <= 0.0:
		if absf(bike.v) < 5.0: gps = null; _reach()
		elif hud.msg_t <= 0.0: hud.say("توقف هنا", Color.WHITE, 0.6)
	if stage == 1:
		time_left -= 0.0 if garde.en_controle() else dt
		if time_left <= 0.0: snd.fail.play(); hud.say("فات الوقت، ضاعت الطلبية", Color(1, 0.45, 0.35), 3.5); new_pickup()

var wheelie_m := 0.0
func _bonus(dt: float) -> void:
	# roue arriere tenue et depassements serres
	if bike.fall > 0.0: wheelie_m = 0.0; return
	var sp := absf(bike.v)
	if bike.wheelie > 0.4 and sp > 4.0:
		wheelie_m += sp * dt
		if wheelie_m > 15.0: wheelie_m -= 15.0; money += 10; hud.pop("ويلي  +10")
	else: wheelie_m = 0.0
	var f := bike.fwd()
	for c in life.cars:
		c.nm = maxf(0.0, c.nm - dt)
		var d: Vector3 = c.pos - bike.position
		if absf(d.x) > 6.0 or absf(d.z) > 6.0: c.side = 0.0; continue
		var along := d.dot(f)
		if sp > 11.0 and absf(d.cross(f).y) < 2.5 and c.side > 0.0 and along <= 0.0 and c.nm <= 0.0 and bike.hit_force <= 0.0: c.nm = 4.0; money += 20; hud.pop("مرور قريب  +20"); snd.coin.play()
		c.side = 1.0 if along > 0.0 else -1.0

func _coin(_dt: float) -> void:
	if absf(bike.position.x - coin_at.x) + absf(bike.position.z - coin_at.z) > 30.0 or coin_at == Vector3.INF: _coin_fill(bike.position)
	var by := Basis(Vector3.UP, t * 2.6); var n := 0
	for i in coin_pos.size():
		var p: Vector3 = coin_pos[i]; if coin_off.get(coin_id[i], 0.0) > t: continue
		if absf(p.x - bike.position.x) < 1.1 and absf(p.z - bike.position.z) < 1.3 and bike.fall <= 0.0: coin_off[coin_id[i]] = t + 90.0; money += 10; snd.coin.play(); continue
		if n < 160: coins.set_instance_transform(n, Transform3D(by, p)); n += 1
	coins.visible_instance_count = n

## la souris (ou le doigt sur une zone vide) tourne la camera autour de la moto ; la molette rapproche ou eloigne
var orb := 0.0; var orp := 0.0; var orb_t := 9.0; var zoom := 1.0; var zoom_v := 1.0; var show_a := 0.0; var cam_acc := 0.0
func orbit(d: Vector2, k := 1.0) -> void:
	orb = wrapf(orb - d.x * 0.0042 * k, -PI, PI); orp = clampf(orp + d.y * 0.0032 * k, -0.42, 1.05); orb_t = 0.0
func wheel(d: float) -> void: zoom = clampf(zoom * (1.0 - d * 0.10), 0.42, 2.4); orb_t = minf(orb_t, 0.6)

var cam_k := 1.0; var cam_kv := 0.0; var cam_l := 0.0; var cam_h := 0.0      # recul permis par les obstacles, delai avant de reculer, hauteur gagnee au-dessus d'une voiture
var ctl_k := 0.0
func _camera(dt: float) -> void:
	rain_mesh.position = cam.position
	if hud.mode == "menu":
		var a := t * 0.12 + 0.6; cam.position = bike.position + Vector3(sin(a) * 4.2, 1.5, cos(a) * 4.2); cam.look_at(bike.position + Vector3.UP * 0.8); cam.fov = 50; return
	if Gfx.PC and bike.rel != null and bike.rel.film and not headless: _cam_accident(); return
	if garde != null and garde.fouille != null and garde.fouille.n >= 1 and not headless: _cam_plan(garde.fouille.foyer(), bike.yaw + (PI - 0.75 * garde.fouille.s if garde.fouille.et != "coffre" else 0.95 * garde.fouille.s), 3.3 if garde.fouille.et != "coffre" else 2.4, 0.45, 44.0, dt); return
	if vis != null and not headless: vis.filme(cam, dt); return
	plan = {}
	shake = maxf(0.0, shake - dt * 2.4); var sp := clampf(absf(bike.v) / 36.0, 0, 1)
	orb_t += dt; zoom_v = lerpf(zoom_v, zoom, 1.0 - exp(-dt * 9.0)); cam_acc = lerpf(cam_acc, clampf(bike.acc, -9.0, 6.0), 1.0 - exp(-dt * 3.5))
	var ctl_on: bool = garde != null and garde.pap.actif() and hud.mode == "play" and cam_mode in [0, 1]; ctl_k = move_toward(ctl_k, 1.0 if ctl_on and orb_t > 0.8 else 0.0, dt * 0.9)      # controle : la camera passe devant pour montrer les mains
	if ctl_on and orb_t > 0.8: orb = lerp_angle(orb, (PI - 0.42) * float(garde.pap.C.s), 1.0 - exp(-dt * 1.7)); orp = lerpf(orp, 0.02, 1.0 - exp(-dt * 2.0))
	if cam_mode != 3 and orb_t > 1.4 and absf(bike.v) > 2.0:      # en roulant, la camera revient derriere
		var bk := 1.0 - exp(-dt * lerpf(0.8, 2.6, clampf(orb_t - 1.4, 0.0, 1.0)) * clampf(absf(bike.v) / 9.0, 0.35, 1.3)); orb = lerp_angle(orb, 0.0, bk); orp = lerpf(orp, 0.0, bk)
	cam_yaw = lerp_angle(cam_yaw, bike.yaw + bike.slip * 0.45 - bike.steer * 0.17 * smoothstep(2.0, 7.0, absf(bike.v)) * (1.0 if bike.v > 0.0 else 0.0), 1.0 - exp(-dt * lerpf(4.6, 6.6, sp)))
	var foc := bike.position; var road := (bike.zf + bike.zr) * 0.10
	if bike.rel != null: foc = foc.lerp(bike.rel.pos, 0.35 * smoothstep(0.0, 0.6, bike.fall)); foc.y = bike.position.y; cam_rel = foc if cam_rel == Vector3.INF else cam_rel.lerp(foc, 1.0 - exp(-dt * (30.0 if bike.rel.et == "glisse" else 5.0))); foc = cam_rel
	elif cam_rel != Vector3.INF: cam_rel = cam_rel.lerp(foc, 1.0 - exp(-dt * 5.0)); foc = cam_rel if cam_rel.distance_to(foc) > 0.03 and cam_rel.distance_to(foc) < 12.0 else foc; if foc == bike.position: cam_rel = Vector3.INF
	if bike.auto != null: bike.auto.dedans = cam_mode == 2 and hud.mode != "garage" and not ctl_on; if bike.auto.tab != null and bike.auto.tab.g == null: bike.auto.tab.g = self
	var pr_ := 0.035 if bike.auto != null and bike.auto.dedans else PRES; if absf(cam.near - pr_) > 0.001: cam.near = pr_      # les manches passent tout pres de l'oeil
	if cam_mode == 2 and bike.auto != null and hud.mode != "garage":      # voiture : a la place du conducteur, volant et cadrans devant soi
		cam.transform = bike.chassis.global_transform * bike.auto.vue(orb, orp); cam.fov = lerpf(66, 78, sp) + cam_acc * 0.22
	elif cam_mode in [4, 5] and bike.auto != null and hud.mode != "garage":      # posee sur la voiture : elle vit avec la caisse, le vent et la route
		var A_ = bike.auto; var ct: Transform3D = bike.chassis.global_transform; var vb := clampf(absf(bike.v) / 42.0, 0.0, 1.0); var tv := t * (9.0 + 26.0 * vb); var tr := Vector3(sin(tv * 1.31) + 0.6 * sin(tv * 2.87), sin(tv * 1.73 + 1.0) + 0.6 * sin(tv * 3.11), 0.0) * 0.0011 * vb
		if cam_mode == 4: cam.transform = ct * Transform3D(Basis(Vector3.UP, clampf(orb, -2.4, 2.4)) * Basis(Vector3.RIGHT, -0.050 - clampf(orp, -0.6, 0.6) + tr.y) * Basis(Vector3.BACK, tr.x), Vector3(0, A_.I.get("capot", 1.14), -A_.hl * 0.50)); cam.fov = lerpf(66, 84, sp) + cam_acc * 0.25
		else: cam.transform = ct * Transform3D(Basis(Vector3.UP, 0.20 + clampf(orb, -2.4, 2.4)) * Basis(Vector3.RIGHT, 0.015 - clampf(orp, -0.5, 0.6) + tr.y) * Basis(Vector3.BACK, tr.x), Vector3(A_.hw + 0.50, 0.58, A_.hl * 0.80)); cam.fov = lerpf(58, 72, sp)
		if cam.global_position.y < city.base_y(cam.global_position) + 0.18: cam.global_position.y = city.base_y(cam.global_position) + 0.18
	elif cam_mode == 2 and bike.fall <= 0.0 and hud.mode != "garage":
		var hb := Basis(Vector3.UP, bike.yaw); var hv := hb * Vector3(bike.lean * 0.62, 1.56 + bike.wheelie * 0.4 - bike.bump * 0.7, -0.16 + cam_acc * 0.006)
		cam.transform = Transform3D(hb * Basis(Vector3.BACK, -bike.lean * 0.50) * Basis(Vector3.UP, clampf(orb - bike.steer * 0.10, -2.4, 2.4)) * Basis(Vector3.RIGHT, -0.13 + bike.wheelie * 0.7 - bike.pitch * 0.8 - clampf(orp, -0.6, 0.6)), foc + hv); cam.fov = lerpf(72, 90, sp)
	else:
		var m := cam_mode if cam_mode < 2 or cam_mode == 3 else 0; if hud.mode == "garage": m = 3
		var B := Basis(Vector3.UP, cam_yaw + orb); var look := 1.12; var ah := 1.6; var dist: float; var hh: float; var fov := lerpf(56, 74, sp)
		if m == 3: show_a += dt * (0.22 if orb_t > 1.2 else 0.0); B = Basis(Vector3.UP, bike.yaw + 0.65 + show_a + orb); dist = 2.75; hh = 1.18; look = 0.72; ah = 0.0; fov = 42.0      # presentation : la moto de tous les cotes
		else: dist = [lerpf(3.05, 3.75, sp), lerpf(5.4, 6.6, sp)][m] + cam_acc * 0.045; hh = [1.60, 2.5][m]
		if bike.auto != null:      # plus loin et plus haut : on voit toute la voiture
			if m == 3: dist = 5.1; hh = 1.45; look = 0.66
			else: dist = [lerpf(5.0, 6.1, sp), lerpf(7.4, 9.0, sp)][m] + bike.auto.hl - 2.1 + cam_acc * 0.05; hh = [2.02, 3.0][m]; look = 1.02; ah = 2.2
		var away := clampf(absf(orb) * 0.9, 0.0, 1.0); look = lerpf(look, lerpf(0.85, 1.12, ctl_k), away); dist *= lerpf(1.0, 0.82, ctl_k); ah = lerpf(ah, 0.0, away)      # de cote ou de face, on vise la moto
		dist *= zoom_v; hh = look + (hh - look) * minf(zoom_v, 1.5); var el := clampf(atan2(hh - look, dist) + orp, -0.24, 1.25); var R := sqrt(dist * dist + (hh - look) * (hh - look)); hh = look + sin(el) * R; dist = cos(el) * R
		var want := foc + B * Vector3(0, hh, dist)
		# obstacles entre la moto et la camera. Un mur rapproche la camera tout de suite ; une voiture qui suit la fait monter en douceur ; le recul revient lentement
		var km := 1.0; var kv := 1.0; var saute := false; var N_ := 14
		var f2 := Vector2(foc.x, foc.z); var bras := Vector2(want.x, want.z) - f2; var mg := 0.45 / maxf(bras.length(), 0.5)      # mur : distance exacte
		var libre_ := city.degage(f2, f2 + bras * (1.0 + mg)) * (1.0 + mg); if libre_ < 1.0 + mg - 0.001: km = clampf(libre_ - mg, 0.14, 1.0)
		if m < 2:      # de part et d'autre, elle voit venir l'angle du mur et se rapproche avant d'etre genee
			for q: Vector2 in [Vector2(0.20, 0.45), Vector2(-0.20, 0.45), Vector2(0.42, 0.75), Vector2(-0.42, 0.75)]:
				var l_ := city.degage(f2, f2 + bras.rotated(q.x)); if l_ < 1.0: kv = minf(kv, lerpf(maxf(0.30, l_ - mg), 1.0, q.y))
		for i in range(4, N_ + 1):
			var f := 0.14 + 0.86 * float(i) / N_; if f > km + 0.02: break
			var q := foc.lerp(want, f)
			if _in_car(q):
				if _in_car(q + Vector3.UP * 1.05): kv = maxf(0.30, f - 0.12)
				else: saute = true
				break
		var kk := minf(km, kv)
		if kk < cam_k: cam_l = 0.5
		else: cam_l -= dt
		if kk < cam_k or cam_l <= 0.0:      # ressort amorti : ni saut, ni rebond
			var om := (24.0 if km < cam_k - 0.02 else 11.0) if kk < cam_k else 3.2; var x_ := cam_k - kk; var ex := exp(-om * dt); var tm := (cam_kv + om * x_) * dt; cam_kv = (cam_kv - om * tm) * ex; cam_k = clampf(kk + (x_ + tm) * ex, 0.14, 1.0)
		else: cam_kv = move_toward(cam_kv, 0.0, dt * 6.0); cam_k = clampf(cam_k + cam_kv * dt, 0.14, 1.0)
		cam_h = lerpf(cam_h, 1.05 if saute else 0.0, 1.0 - exp(-dt * (4.5 if saute else 1.4)))
		if cam_pos == Vector3.ZERO: cam_k = kk; cam_kv = 0.0; cam_h = 0.0
		var p := foc.lerp(want, cam_k); p.y = maxf(foc.y + hh + (1.0 - cam_k) * 1.25 + cam_h, city.base_y(p) + 0.32)      # de tout pres, elle passe au-dessus du pilote au lieu d'entrer dedans
		cam_pos = p if cam_pos == Vector3.ZERO else Vector3(p.x, lerpf(cam_pos.y, p.y, 1.0 - exp(-dt * (8.0 if orb_t > 0.4 else 22.0))), p.z); cam.position = cam_pos - Vector3(0, road, 0)
		cam.look_at(foc + B * Vector3(0, look, -ah) + (bike.fwd().cross(Vector3.UP) * float(garde.pap.C.get("s", 0.0)) * 0.42 * ctl_k if garde != null else Vector3.ZERO)); cam.rotate_object_local(Vector3.BACK, -bike.lean * 0.16 * (1.0 - away))
		if bike.auto != null: cam.translate_object_local(Vector3(-bike.auto.tete.x * 2.2 * (1.0 - away), 0, 0)); cam.rotate_object_local(Vector3.BACK, -bike.auto.tincl * 0.30 * (1.0 - away))      # la camera accompagne la voiture, elle n'est pas vissee dessus
		cam.fov = lerpf(cam.fov, fov, 1.0 - exp(-dt * 6.0)) if cam.fov > 10.0 else fov
	if hud.mode == "garage": cam.h_offset = 0.75; cam.v_offset = 0; return
	if shake > 0.0: cam.h_offset = randf_range(-0.05, 0.05) * shake; cam.v_offset = randf_range(-0.05, 0.05) * shake
	else: cam.h_offset = 0; cam.v_offset = 0
	if hawma != null and hawma.actif and hawma.cine != null and hud.mode == "play": hawma.cine.filme(cam)

func _calme(dt: float) -> void:      # au garage : la ville se tait, le moteur ronronne quand le phare est allume
	for n in ["wind", "sea", "city", "rain", "skid", "pneu_eau"]: _vol(n, 0.0, dt)
	var d: bool = hangar.etat == "sortie"; var r: float = 0.55 + 0.75 * clampf(hangar.t - 0.7, 0.0, 1.2) if d else 0.52
	if coup > 0.0 and not d:      # deux coups de gaz
		coup -= dt; var x := 1.9 - coup; var g := 1.0 if x > 0.15 and x < 0.50 or x > 0.85 and x < 1.30 else 0.0; voix.joue(bike, 0.62 * smoothstep(0.0, 0.25, coup), dt, 0.74 if g > 0.0 else 0.10, g); return
	voix.joue(bike, (0.62 if d else 0.42) if d or hangar.etat == "intro" and hangar.t > 6.0 and hangar.t < 8.2 else 0.0, dt, clampf((r - 0.52) * 0.62, 0.0, 1.0), 0.75 if d and hangar.t > 1.0 else 0.05)
func _vol(n: String, x: float, dt: float) -> void:
	var p: AudioStreamPlayer = snd[n]; p.volume_db = linear_to_db(maxf(0.0001, lerpf(db_to_linear(p.volume_db), x, 1.0 - exp(-dt * 8.0))))
func _audio(dt: float) -> void:
	var sp := absf(bike.v); var on := hud.mode == "play" and bike.fall <= 0.0
	var tourne: bool = on and not bike.sec and not bike.deg.mort; voix.joue(bike, (1.18 if cam_mode == 2 else 1.0) if tourne else 0.0, dt)
	_vol("frein", 0.13 * bike.brk * smoothstep(1.0, 9.0, sp) * (1.0 - 0.6 * maxf(bike.skid_f, bike.skid_r)) if on else 0.0, dt); snd.frein.pitch_scale = lerpf(0.80, 1.12, clampf(sp / 22.0, 0.0, 1.0))
	_vol("wind", pow(clampf(sp / 36.0, 0, 1), 1.8) * 0.5, dt); _vol("sea", 0.22 * clampf(1.15 - sea_d / 260.0, 0.0, 1.0), dt); _vol("city", 0.16, dt); _vol("pneu_eau", 0.26 * minf(1.0, meteo.local.x) * clampf(sp / 22.0, 0.0, 1.0) if on else 0.0, dt); _vol("rain", 0.55 * sqrt(meteo.I) * lerpf(0.25, 1.0, meteo.ciel(cam.position)), dt)
	var sk := smoothstep(0.30, 0.95, maxf(maxf(bike.skid_r, bike.skid_f), (absf(bike.slip) - 0.14) * 2.6)) * clampf(sp / 6.0, 0.0, 1.0); _vol("skid", 0.24 * sk * lerpf(1.0, 0.5, minf(1.0, meteo.local.x)) if on else 0.0, dt); snd.skid.pitch_scale = lerpf(0.85, 1.15, clampf(sp / 25.0, 0.0, 1.0))
	if bike.hit_force > 1.5 and bike.fall <= 0.0 and not snd.choc.playing: snd.choc.volume_db = lerpf(-14.0, -2.0, clampf(bike.hit_force / 9.0, 0.0, 1.0)); snd.choc.pitch_scale = randf_range(0.9, 1.1); snd.choc.play()

func _notification(w: int) -> void:
	if w == NOTIFICATION_WM_GO_BACK_REQUEST and hud:
		if hud.mode == "play": pause_game()
		elif hud.mode == "pause": hud.mode = "play"
		else: get_tree().quit()
	elif w == NOTIFICATION_APPLICATION_FOCUS_OUT and grab: pause_game()
	elif w == NOTIFICATION_APPLICATION_PAUSED and hud and hud.mode == "play": pause_game()

## --- pilote automatique : sert aux tests ---
var seat := Vector3.ZERO; var seat_t := 0.0; var lane_a := 1.3; var axe_a := false; var side := 0.0; var dbg_a := ""
func _autopilot(dt: float) -> void:
	if target == null or route.size() < 2 or bike.fall > 0.0: return
	var pos := bike.position; var look := 7.0 + absf(bike.v) * 0.55; var acc := 0.0; var aim := target.pos as Vector3; var turn := 99.0
	for i in range(r_i, route.size() - 1):
		var a := route[i]; var b := route[i + 1]; if i == r_i: a = Geometry3D.get_closest_point_to_segment(pos, a, b)
		var ln := a.distance_to(b); if ln < 0.1: continue
		var d := (b - a) / ln
		if acc + ln > look:
			aim = a + d * (look - acc) + d.cross(Vector3.UP) * (lane_a if i < route.size() - 2 else 0.0); break
		acc += ln
	acc = 0.0; var cur := 14.0
	for i in range(r_i, route.size() - 2):
		acc += route[i].distance_to(route[i + 1]) if i > r_i else pos.distance_to(route[i + 1]); var d0 := (route[i + 1] - route[i]).normalized(); var d1 := (route[i + 2] - route[i + 1]).normalized()
		if acc > 60.0: break
		var k2 := i + 1; var far := 0.0      # changement de cap sur les 9 m qui suivent le sommet
		while k2 < route.size() - 2 and far < 9.0: far += route[k2].distance_to(route[k2 + 1]); k2 += 1
		var d2 := (route[k2] - route[maxi(k2 - 1, i + 1)]).normalized(); var an := maxf(acos(clampf(d0.dot(d1), -1.0, 1.0)), acos(clampf(d0.dot(d2), -1.0, 1.0)) if d2 != Vector3.ZERO else 0.0); var vt := clampf(14.5 - an * 9.5, 4.6, 14.0)
		cur = minf(cur, sqrt(vt * vt + 2.0 * 3.6 * maxf(0.0, acc - 5.0)))
		if d0.dot(d1) < 0.7 and route[i].distance_to(route[i + 1]) > 0.5 and turn > 98.0: turn = acc
	# vehicule lent devant : on passe a cote, comme un vrai livreur
	var rt := bike.fwd().cross(Vector3.UP); var blk := false; var lf := 0.0; var rg := 0.0
	for c in life.cars:
		var d: Vector3 = c.pos - pos; var f := d.dot(bike.fwd()); if f < -c.hl - 1.0 or f > 20.0 + c.hl: continue
		var s := d.dot(rt); if absf(s) < 1.7 and f > 0.0 and c.v < 5.0: blk = true
		if s < 0.0 and s > -5.0: lf += 1.0
		if s > 0.0 and s < 5.0: rg += 1.0
	side = move_toward(side, (-2.3 if lf <= rg else 2.3) if blk and signf(side) == 0.0 else signf(side) * 2.3 if blk else 0.0, dt * 2.5)
	if axe_a and blk: side = maxf(-lane_a, minf(side, 0.0))      # rue a double sens : entre les deux files, sur la ligne
	var arrete := false      # barrage : la file ouverte, sans doubler, et l'arret quand l'agent le demande
	for b in garde.posts:
		var z: Vector3 = b.pos - pos; var f := z.dot(b.dir); if f < -16.0 or f > 75.0 or absf(z.cross(b.dir).y) > 9.0 or absf(z.y) > 5.0 or bike.fwd().dot(b.dir) < 0.6: continue
		side = 0.0; aim = b.pos - b.dir * (f - minf(look, 9.0)); arrete = b.ordre and f > 1.0 and f < 12.0
	aim += rt * side; var to := aim - pos; var ang := wrapf(atan2(-to.x, -to.z) - bike.yaw, -PI, PI); bike.in_steer = clampf(-ang * 2.6, -1, 1)
	if bike.v > 5.0: bike.in_steer = clampf(atan(2.0 * bike.v * bike.v * sin(-ang) / maxf(to.length(), 4.0) / 11.0) / deg_to_rad(lerpf(13.0, 43.0, smoothstep(2.0, 14.0, bike.v))), -1.0, 1.0)      # inclinaison qui mene au point vise
	var dt_t := Vector2(target.pos.x - pos.x, target.pos.z - pos.z).length(); var tv := minf(minf(14.0, cur), 5.5 + maxf(0.0, turn - 9.0) * 0.4); tv = minf(tv, 2.5 + dt_t * 0.35); if absf(ang) > 0.8: tv = minf(tv, 4.0 if absf(ang) < 1.25 else 2.6)
	if side != 0.0: tv = minf(tv, 6.5)
	if arrete: tv = 0.0; seat_t = 0.0; stuck = 0.0
	if city.hillroad.owns(Vector2(pos.x, pos.z)): tv = minf(tv, 9.5)
	for c in life.cars:
		var d: Vector3 = c.pos - pos; var f := d.dot(bike.fwd()); if f > 0 and f < 34 and absf(d.cross(bike.fwd()).y) < (1.30 if axe_a else 1.35 + c.hw * 0.2): tv = minf(tv, maxf(0.0 if absf(side) < 1.0 else 2.2 if c.dir.dot(bike.fwd()) < 0.0 or absf(side) < 1.9 else 5.5, (f - c.hl - 3.0) * 0.45))      # entre les files, a l'allure d'un livreur
	stuck = stuck + dt if absf(bike.v) < 0.4 else 0.0
	seat_t += dt
	if seat_t > 14.0:      # n'avance plus, meme en se debattant
		if seat.distance_to(pos) < 5.0: _respawn()
		seat = bike.position; seat_t = 0.0
	if stuck > 5.0: tv = 5.0; if stuck > 9.0: _respawn(); stuck = 0.0
	dbg_a = "tv=%.1f cur=%.1f turn=%.0f side=%.1f ang=%.1f stuck=%.1f" % [tv, cur, turn, side, ang, stuck]
	bike.in_gas = 1.0 if bike.v < tv - 0.3 else 0.0; bike.in_brake = 1.0 if bike.v > tv + (0.1 if arrete else 1.2) else 0.0

func _plus_loin() -> void:      # essai automatique : quarante metres plus loin sur son trajet, comme un conducteur qui a fini par passer
	var k := r_i + 1; var l := 0.0
	while k < route.size() - 2 and l < 40.0: l += route[k].distance_to(route[k + 1]); k += 1
	if route.size() < 4 or k >= route.size() - 1: _respawn(); return
	var d: Vector3 = route[k + 1] - route[k]; place_bike(route[k], atan2(-d.x, -d.z))
func _smoke() -> void:
	await get_tree().process_frame
	if OS.get_environment("DZ_BASCULE") != "":      # essai du bouton de ville : on change de ville, la scene se recharge, puis on revient
		var nb := int(OS.get_environment("DZ_BASCULE")); print("SMOKE bascule : ville=", Carte.VILLE, " tuiles=", city.tiles.size(), " lieux=", city.places.size(), " depart=", dep.snapped(Vector3.ONE))
		if nb <= 0: get_tree().quit(0); return
		OS.set_environment("DZ_BASCULE", str(nb - 1)); _on_button("ville"); return
	var h := city.hillroad
	print("SMOKE scene ok, tuiles=", city.tiles.size(), " voitures=", life.cars.size(), " lieux=", city.places.size(), " rues=", K.elen.size(), " feux=", K.feux.size(), " montee=", int(h.total), "m")
	# l'ecran doit suivre le jeu : un appui sur « انطلق » lance la partie et l'affichage se redessine
	for i in 3: await get_tree().process_frame
	var dr0: int = hud.draws; var tp: Vector2 = hud.btn.start[0]
	for dn in [true, false]:
		var te = InputEventScreenTouch.new(); te.index = 0; te.position = tp; te.pressed = dn; get_viewport().push_input(te, true)
		for i in 3: await get_tree().process_frame
	var ecran: bool = hud.mode == "play" and hud.draws >= dr0 + 4
	print("SMOKE ecran=", ecran, " mode=", hud.mode, " dessins=", hud.draws - dr0)
	if not ecran: print("SMOKE ECHEC : ecran fige ou bouton sans effet"); get_tree().quit(1); return
	seed(int(OS.get_environment("DZ_SEED")) if OS.get_environment("DZ_SEED") != "" else 7); start_game(); auto = true
	var steps := 0; var picks := 0; var ls := 0; var cr := [0]; bike.crashed.connect(func(): cr[0] += 1; print("SMOKE   chute a ", bike.position.snapped(Vector3.ONE), _touched(), bike.dbg))
	var moved := 0.0; var lp := bike.position; var dt := 1.0 / 30.0; var bq := Vector3.INF
	set_process(false)
	while steps < 30 * 1500 and done < 3:
		_process(dt); steps += 1; moved += bike.position.distance_to(lp); lp = bike.position
		if steps % 900 == 0 and OS.get_environment("DZ_LOG") != "": print("SMOKE  .. ", steps / 30, "s ", bike.position.snapped(Vector3.ONE), " v=", snappedf(bike.v, 0.1), " cible=", int(target.pos.distance_to(bike.position)), " ", dbg_a, _touched())
		if steps % 1800 == 0:      # une minute sur place : il fait comme un joueur bloque, retour a la route (touche R), et on note ou
			if bq.distance_to(bike.position) < 8.0: print("SMOKE   bloque a ", bike.position.snapped(Vector3.ONE), " cible=", int(target.pos.distance_to(bike.position)) if target != null else -1, " etape=", stage, " but=", target.name if target != null else "-", " v=", snappedf(bike.v, 0.1), " cap=", snappedf(bike.yaw, 0.01), " trajet=", r_i, " ", Array(route.slice(r_i, r_i + 5)).map(func(q): return q.snapped(Vector3.ONE)), " ", dbg_a, _touched(), " voitures=", life.cars.filter(func(c): return c.pos.distance_to(bike.position) < 14.0).map(func(c): return [c.kind, snappedf(c.v, 0.1), c.pos.snapped(Vector3.ONE)])); _plus_loin(); auto = true
			bq = bike.position
		if stage == 1 and ls == 0: picks += 1
		ls = stage
		if Carte.VILLE == 1 and steps % 30 == 0 and absf(bike.position.y - city.base_y(bike.position)) > 3.0 and bike.fall <= 0.0: print("SMOKE   sous ou au-dessus du sol a ", bike.position.snapped(Vector3.ONE), " sol=", snappedf(city.base_y(bike.position), 0.1))
		if is_nan(bike.position.x) or bike.position.y < -2.0 or absf(bike.position.x) > 5300.0: print("SMOKE hors carte ", bike.position); get_tree().quit(1); return
	print("SMOKE livraisons=", done, " ramassages=", picks, " temps=", steps / 30, "s distance=", int(moved), "m chutes=", cr[0], " argent=", money)
	if Carte.VILLE == 1:      # Constantine : pour l'instant, seulement les livraisons
		var okc: bool = done >= 3 and picks >= 3; print("SMOKE all ok" if okc else "SMOKE ECHEC"); get_tree().quit(0 if okc else 1); return
	# montee au Maqam Echahid puis retour en ville
	var res := []
	target = null; var hb := h.pts[0]; from_i = -1
	if Centre.en_cours(): place_bike(dep, dep_yaw)
	else: place_bike(Vector3(hb.x, 0, hb.z), atan2(-h.tan[0].x, -h.tan[0].z))
	for nm in (["شقة التيليملي", "آغا"] if Centre.en_cours() else ["مقام الشهيد", "حديقة التجارب"]):      # montee vers les hauteurs, puis descente
		var k := 0
		for i in city.places.size(): if city.places[i].name == nm: k = i
		stage = 1; from_i = k; set_target(k); time_left = 9999.0; var d0 := done; steps = 0; var top := 0.0; var c0: int = cr[0]
		while steps < 30 * 520 and done == d0:
			_process(dt); steps += 1; top = maxf(top, bike.position.y); time_left = 9999.0
			if is_nan(bike.position.x) or bike.position.y < -1.0: print("SMOKE hors route ", bike.position); get_tree().quit(1); return
		res.append(done > d0); print("SMOKE ", "montee" if res.size() == 1 else "retour", "=", done > d0, " temps=", steps / 30, "s altitude max=", snappedf(top, 0.1), " chutes=", cr[0] - c0)
	# chute volontaire contre un mur
	# le compteur doit suivre le deplacement reel, meme quand la moto est bloquee contre un mur
	auto = false; var bad := 0.0; var wall_v := 0.0
	var fw: Array = _wall_spot(); target = null
	for tst in 2:
		if tst == 0: place_bike(dep, dep_yaw)
		else: place_bike(fw[0], fw[1])
		life.clear_near(bike.position, 90.0)      # la mesure porte sur la moto, pas sur un choc avec la circulation
		var acc := 0.0; var real := 0.0; var p2 := bike.position
		for k in 240:
			bike.in_gas = 1.0; bike.in_brake = 0.0; bike.in_steer = 0.0; bike.in_wheelie = false; bike.tick(dt * 0.5)
			if k >= 120: real += bike.position.distance_to(p2); acc += bike.shown * dt * 0.5
			p2 = bike.position
		bad = maxf(bad, absf(acc - real)); if tst == 1: wall_v = bike.shown
	print("SMOKE compteur=", bad < 2.0, " ecart=", snappedf(bad, 0.01), "m sur 2 essais, contre un mur=", snappedf(wall_v * 3.6, 0.1), "km/h")
	if bad >= 2.0: print("SMOKE ECHEC : compteur faux"); get_tree().quit(1); return
	auto = false; place_bike(fw[0], fw[1]); bike.v = 20.0; var c1: int = cr[0]      # 72 km/h contre un mur : la moto rebondit sans tomber
	for i in 200: bike.tick(1.0 / 60.0)
	var doux: bool = cr[0] == c1
	place_bike(fw[0], fw[1]); bike.v = 30.0      # 108 km/h : chute
	for i in 200: bike.tick(1.0 / 60.0)
	print("SMOKE chute=", cr[0] > c1, " sans chute sous 100 km/h=", doux)
	for m in 3: time_i = m; meteo.choisit(2 if m == 1 else 0, true); apply_time(); await get_tree().process_frame
	hud.mode = "play"; var gok := _garde_ok()
	if not gok: print("SMOKE police : second essai (circulation tiree au hasard)"); garde.remise(); gok = _garde_ok()
	var ok: bool = gok and done >= 3 and picks >= 3 and cr[0] > c1 and doux and res[0] and res[1]
	print("SMOKE all ok" if ok else "SMOKE ECHEC"); get_tree().quit(0 if ok else 1)

## les quatre systemes ensemble : nuit, pluie, radar et poursuite, accident leger, controle, reprise (lot 5)
func _integre_ok() -> bool:
	var G := garde; var R := {}; var d := 1.0 / 60.0; target = null; gps = null; stage = 0; money = 5000; G.amendes = 0; time_i = 2; meteo.choisit(2, true); apply_time(); var tm := 0.0
	var pas := func(n: int, gaz: float, frein: float): for i in n: bike.in_gas = gaz; bike.in_brake = frein; bike.in_steer = 0.0; t += d; bike.tick(d); _pas(d); atelier.tick(); meteo.tick(d)
	var rd: Dictionary = G.radars[0]; for q in G.radars: if q.lim <= 60 and G.posts.all(func(b): return b.pos.distance_to(q.pos) > 260.0): rd = q; break
	var A := K.nearest(Vector2(rd.pos.x, rd.pos.z), [], rd.pos.y); var rr: Vector3 = rd.dir.cross(Vector3.UP); var p: Vector3 = Vector3(A[3].x, 0, A[3].y) + rr * maxf(0.8, K.half(A[0]) - 1.8) - rd.dir * 24.0; p.y = city.base_y(Vector3(p.x, rd.pos.y + 0.6, p.z))
	for c in life.cars: if not c.fix: life._out(c)
	place_bike(p, atan2(-rd.dir.x, -rd.dir.z)); bike.v = (rd.lim + 25.0) / 3.6
	for i in 200: bike.v = maxf(bike.v, 12.0); pas.call(1, 0.4, 0.0); if G.chase.size() > 0: break
	if OS.get_environment("DZ_DEG") != "":      # moto deja bien abimee : direction desalignee, frein faible
		for z in ["fourche", "guidon", "jante_av", "opt_d", "retro_d"]: bike.deg.abime(z, float(OS.get_environment("DZ_DEG")), Vector3(0.2, 0.6, -0.5), Vector3(1, 0, 0))
		bike.deg.applique(); print("SMOKE   direction ", snappedf(bike.deg.tire, 0.03), " frein ", snappedf(bike.deg.k_frein, 0.01))
	R["radar puis poursuite, de nuit sous la pluie"] = G.chase.size() == 1 and G.amendes == 1 and night > 0.5 and meteo.H > 0.9
	bike.deg.choc(Vector2(bike.fwd().x, bike.fwd().z).orthogonal(), 3.2, Vector2(bike.fwd().x, bike.fwd().z) * 6.0, 0.0, 1.0, d); var nm: int = bike.deg.etat().m.size(); R["accident leger : marques sans casse majeure"] = nm > 0 and bike.fall <= 0.0 and not bike.deg.mort
	var chc: Patrouille = G.chase[0].p; var bien := true; var em := 0.0; var loin := 0.0
	for i in 900: pas.call(1, 0.0, 1.0 if absf(bike.v) > 0.3 else 0.0); tm += d; if G.stop_ok: break
	for i in 4200:
		bike.v = 0.0; pas.call(1, 0.0, 0.0); tm += d; if chc.et == "controle" and is_instance_valid(chc.ag): var ec := Vector2(chc.ag.global_position.x - bike.position.x, chc.ag.global_position.z - bike.position.z).length(); em = maxf(em, ec); loin = loin + d if ec >= 2.0 else 0.0; bien = bien and loin < 1.5; if ec >= 2.0 and OS.get_environment("DZ_LOG") == "1": print("SMOKE  ecart ", snappedf(ec, 0.01), " te ", snappedf(chc.te, 0.1), " moto ", bike.position, " arret ", G.stop_p, " but ", chc.but)
		if chc.et == "libre" or chc.fini: break
	R["controle complet apres l'accident"] = chc.journal.has("controle") and chc.journal[-1] == "libre" and G.amendes == 2 and bien; R["les degats restent apres le controle"] = bike.deg.etat().m.size() >= nm; R["la chaussee est restee mouillee"] = meteo.H > 0.8 and bike.adherence() < 1.0
	var q0 := bike.position; pas.call(240, 1.0, 0.0); R["le joueur repart"] = bike.position.distance_to(q0) > 12.0 and G.chase.is_empty()
	print("SMOKE   distance de dialogue maximale ", snappedf(em, 0.01), " m"); print("SMOKE   ", chc.journal, " en ", snappedf(tm, 0.1), " s, amendes ", G.amendes, ", adherence ", snappedf(bike.adherence(), 0.01), ", marques ", nm); time_i = 0; meteo.choisit(0, true); apply_time()
	var ok := true
	for k in R: print("SMOKE   ", k, " = ", R[k]); ok = ok and R[k]
	print("SMOKE integration=", ok); return ok

## chute, glissade, relevage et remise en route (test M02)
func _chute_ok() -> bool:
	var R := {}; var d := 1.0 / 60.0; target = null; gps = null; var plat := dep; var ya := dep_yaw
	if K.ys.is_empty(): var rc := K.rocade(1500.0, 7.7); plat = Vector3(rc[0].x, 0, rc[0].y); ya = atan2(-rc[1].x, -rc[1].y)
	var pente := dep; var yp := dep_yaw; var mp := 0.0      # la rue la plus en pente de la ville, assez longue et sans virage
	if not K.ys.is_empty():
		for e in K.elen.size():
			if K.elen[e] < 90.0 or K.half(e) < 3.0 or not K.permis(e, false): continue
			var P := K.edge_pts(e, false); var u := (P[-1] - P[0]).normalized(); if P[0].distance_to(P[-1]) < K.elen[e] * 0.97: continue
			var g := (K.prof(e, 10.0) - K.prof(e, 80.0)) / 70.0; if g > mp and g < 0.16: mp = g; var z := _sur(e, false, 14.0); pente = z; yp = atan2(-u.x, -u.y)
	for q in [["glissade a 110 km/h", plat, ya, 30.5, true, 1.0], ["choc a gauche", plat, ya, 11.0, false, -1.0], ["choc a droite", plat, ya, 11.0, false, 1.0], ["pente %.0f %%" % (mp * 100.0), pente, yp, 18.0, true, 1.0], ["a l'arret", plat, ya, 0.5, false, 1.0]]:
		for c in life.cars: if not c.fix: life._out(c)
		place_bike(q[1], q[2]); bike.v = q[3]; bike.lean = 0.3 * q[5]; var p0 := bike.position; bike.crash(-Vector2(bike.fwd().x, bike.fwd().z) * (0.4 if q[4] else 1.0), q[4]); var n := 0; var r := bike.rel; var gl := 0.0; var hm := 0.0; var pilote := 0.0
		while bike.fall > 0.0 and not r.echec and n < 2400:
			var b0 := bike.position; bike.in_gas = 0.0; bike.tick(d); n += 1; hm = maxf(hm, absf(bike.position.y - city.ground_y(bike.position))); pilote = maxf(pilote, absf(r.pos.y - city.ground_y(r.pos)) if not r.et in ["glisse", "pantin", "enfourche"] else 0.0); if r.et in ["glisse", "pantin"]: gl += b0.distance_to(bike.position)
		var arr := bike.position; var ok1: bool = bike.fall <= 0.0 and r.journal.slice(1) == ["leve", "marche", "saisit", "redresse", "enfourche"] and r.saut < 0.11 and hm < 0.05 and pilote < 0.05 and bike.rider.get_parent() == bike.chassis and bike.root.rotation.length() < 0.01
		for i in 90: bike.in_gas = 1.0; bike.in_steer = 0.0; bike.tick(d)
		print("SMOKE   ", q[0], " : glisse ", snappedf(gl, 0.1), " m, ", snappedf(n * d, 0.1), " s, pas max ", snappedf(r.saut, 0.01), ", etapes ", r.journal, " echec ", r.echec, " repart a ", snappedf(bike.v * 3.6, 0.1), " km/h apres ", snappedf(arr.distance_to(bike.position), 0.1), " m"); R["M02 " + q[0]] = ok1 and bike.v > 3.0
	place_bike(plat, ya); bike.v = 12.0; bike.crash(Vector2(1, 0)); for i in 100: bike.tick(d)
	_respawn(); R["M02 touche R : remise en selle immediate"] = bike.fall <= 0.0 and bike.rel == null and bike.rider.get_parent() == bike.chassis
	var ok := true
	for k in R: print("SMOKE   ", k, " = ", R[k]); ok = ok and R[k]
	print("SMOKE chute=", ok); return ok

## panneau de mise au point : pages lisibles, scenes identiques a chaque passage, sauvegarde intacte
func _dev_ok() -> bool:
	var R := {}; start_game(); money = 777; _save(); var av := FileAccess.get_md5(SAVE); var d := 1.0 / 60.0; var dg := str(bike.deg.pack())
	for k in Dev.SCENES.size():
		var H := []
		for z in 2:
			dev.joue(k); for i in 240: t += d; bike.in_gas = 0.4; bike.tick(d); _pas(d); meteo.tick(d)
			var S := ""; for c in life.cars: S += "%.2f %.2f|" % [c.pos.x, c.pos.z]
			H.append(hash(S + "%.3f %.3f %.3f %.3f" % [bike.position.x, bike.position.z, meteo.H, garde.stop_t]))
		R["scene %d %s : identique deux fois" % [k, Dev.SCENES[k]]] = H[0] == H[1]
		if k == Dev.SCENES.size() - 1 or OS.get_environment("DZ_LOG") == "1":
			for p in range(1, Dev.PAGES.size()): dev.page = p; var x: String = dev.texte(); R["page %d" % p] = x.length() > 40; if OS.get_environment("DZ_LOG") == "1": print("SMOKE --- ", Dev.SCENES[k], " / ", Dev.PAGES[p], "\n", x)
		money += 50; _save()
	R["sauvegarde intacte pendant les scenes"] = FileAccess.get_md5(SAVE) == av; dev.sort(); R["partie retrouvee"] = money == 777 and str(bike.deg.pack()) == dg and garde.chase.is_empty() and not dev.essai
	var ok := true
	for k in R: print("SMOKE   ", k, " = ", R[k]); ok = ok and R[k]
	print("SMOKE dev=", ok); return ok

## police : controle complet, interruptions, feu rouge, porte bloquee, deux patrouilles, agent a pied (tests P01 a P07 et F02)
func _police_ok() -> bool:
	var G := garde; var d := 1.0 / 30.0; var R := {}; target = null; gps = null; stage = 0; auto = false; var seul := OS.get_environment("DZ_CAS")
	var pas := func(n: int, v: float, frein := 0.0):      # avance tout droit ; frein : deceleration (m/s2)
		for i in n:
			bike.v = maxf(0.0, absf(bike.v) - frein * d) if frein > 0.0 else v; bike.position += bike.fwd() * bike.v * d; bike.position.y = city.base_y(bike.position); t += d; _pas(d)
	var pose := func(p: Vector3, dir: Vector3, vide := true):
		place_bike(p, atan2(-dir.x, -dir.z))
		if vide: for c in life.cars: if not c.fix: life._out(c)
	# un tronçon droit et large, loin des barrages : le bas-cote d'un radar
	var rd: Dictionary = G.radars[0]; for q in G.radars: if q.lim <= 60 and G.posts.all(func(b): return b.pos.distance_to(q.pos) > 260.0): rd = q; break
	var A0 := K.nearest(Vector2(rd.pos.x, rd.pos.z), [], rd.pos.y); var dd: Vector3 = rd.dir; var rr := dd.cross(Vector3.UP); var ax := Vector3(A0[3].x, 0, A0[3].y) + rr * maxf(0.8, K.half(A0[0]) - 1.3); ax.y = city.base_y(Vector3(ax.x, rd.pos.y + 0.5, ax.z))
	var lance := func(n := 1): money = 5000; G.amendes = 0; G.repliques.clear(); pose.call(ax - dd * 60.0, dd); pas.call(40, 14.0); G.poursuite(n, 400); pas.call(90, 9.0); pas.call(80, 9.0, 3.0)
	var saut := [0.0, 0.0, 0.0]      # plus grand pas de l'agent, vitesse de la voiture porte ouverte, distance de dialogue
	var suivi := func(p: Patrouille, n: int, stop: Callable) -> int:
		var a0: Vector3 = p.ag.global_position; var e0 := p.et
		for i in n:
			pas.call(1, 0.0)
			if not is_instance_valid(p.ag): return i
			if e0 == p.et and p.et in ["referme", "approche", "retour", "controle", "descend"]: saut[0] = maxf(saut[0], p.ag.global_position.distance_to(a0))
			if (p.porte > 0.0 or p.dehors()) and p.ag.u != 0.0 or p.porte > 0.0: saut[1] = maxf(saut[1], absf(p.c.v))
			if p.et == "controle": saut[2] = Vector2(p.ag.global_position.x - bike.position.x, p.ag.global_position.z - bike.position.z).length()
			a0 = p.ag.global_position; e0 = p.et
			if stop.call(p): return i
		return n
	var fini := func(p): return p.et == "libre"
	var ordre := ["gare", "frein", "ouvre", "descend", "referme", "approche", "controle", "retour", "rouvre", "remonte", "ferme", "demarre", "libre"]
	if seul == "" or seul.contains("P04"):
		lance.call(); var p: Patrouille = G.chase[0].p; var id0 := p.ag.get_instance_id(); var car0 = p.c; var n: int = suivi.call(p, 3600, fini)
		print("SMOKE   etapes ", p.journal, " en ", snappedf(n * d, 0.1), " s ; pas max ", snappedf(saut[0], 0.01), " m, dialogue a ", snappedf(saut[2], 0.01), " m, phrases ", G.repliques)
		R["P04 douze etapes dans l'ordre"] = p.journal == ordre; R["P04 meme agent, meme voiture"] = is_instance_valid(p.ag) and p.ag.get_instance_id() == id0 and is_same(p.c, car0) and p.ag.u == 0.0
		R["P04 voiture immobile tant que la porte est ouverte"] = saut[1] < 0.05; R["P04 aucun saut de l'agent"] = saut[0] < 0.16; R["P04 dialogue a portee de main (1,1 a 1,8 m)"] = saut[2] > 1.1 and saut[2] < 1.8
		R["P04 amende une seule fois (%d dj)" % (5000 - money)] = G.amendes == 1 and money == 4600; R["P04 phrases dites"] = G.repliques.has("ورّيني أوراق الموتو من فضلك") and G.repliques.has("صحّيت، تقدر تروح. ربي يحفظك"); var rl: float = p.c.v; pas.call(240, 0.0); R["P04 la patrouille reprend la route"] = G.chase.is_empty() and (p.fini or p.c.e >= 0) and not p.c.sir
	if seul == "" or seul.contains("P05"):
		for e in ["ouvre", "descend", "approche", "controle"]:
			lance.call(); var p: Patrouille = G.chase[0].p; suivi.call(p, 2400, func(x): return x.et == e)
			if e == "descend": suivi.call(p, 45, func(_x): return false)
			elif e == "controle": suivi.call(p, 260, func(_x): return G.ctl.get("paye", false))
			var ev := G.evades; var am := G.amendes; saut[1] = 0.0; pas.call(150, 10.0); var vu := p.journal.duplicate(); var nb := 0
			while nb < 1500 and not p.et in ["conduite", "gare", "libre"] and not p.fini: pas.call(1, 0.0 if nb > 60 else 6.0); nb += 1; if p.porte > 0.0: saut[1] = maxf(saut[1], absf(p.c.v))
			print("SMOKE   fuite pendant ", e, " : ", p.journal, " amendes ", am, " -> ", G.amendes, " evades ", G.evades - ev, " v porte ", snappedf(saut[1], 0.01), " et ", p.et, " fini ", p.fini, " u ", p.ag.u if is_instance_valid(p.ag) else -1.0)
			R["P05 fuite pendant " + e] = G.evades == ev + 1 and (p.fini or p.et in ["conduite", "gare", "libre"]) and saut[1] < 0.05 and G.amendes == am and (not is_instance_valid(p.ag) or p.ag.u == 0.0)
	if seul == "" or seul.contains("P03"):
		var arm := -1; var bon := -1
		for k in city.sig_arm: var e: int = k / 2; var rv: bool = k % 2 == 0; if K.elen[e] > 60.0 and K.feux.has(K.en[k]) and K.permis(e, rv) and G.posts.all(func(b): return b.e != e): arm = k; break
		if arm >= 0:
			var e: int = arm / 2; var rv: bool = arm % 2 == 0; var P := K.edge_pts(e, rv); var nd := K.en[e * 2 + (0 if rv else 1)]; var dv := (P[-1] - P[-2]).normalized(); var q: Vector2 = P[-1] - dv * (K.junction_r(nd) if K.has_method("junction_r") else 11.0) + Vector2(-dv.y, dv.x) * minf(1.8, K.half(e) * 0.5); var t0 := t
			while City.phase(nd, city.sig_arm[arm], t) == 0: t += 0.5
			var y0 := K.ys[K.eo[e]] if not K.ys.is_empty() else 0.0; pose.call(Vector3(q.x, y0 + 0.5, q.y), Vector3(dv.x, 0, dv.y)); G.poursuite(1, 400); var tf := t; var mal := false
			for i in 150: bike.v = 0.0; _pas(d); mal = mal or G.stop_ok      # l'horloge du feu reste au rouge
			R["P03 arret au feu rouge : pas un controle (%s)" % G.cause] = not mal and G.cause == "feu"; t = t0
		lance.call(); pas.call(80, 0.0); R["P03 arret sur le cote : reconnu"] = G.stop_ok
	if seul == "" or seul.contains("P06"):
		money = 5000; G.amendes = 0; pose.call(ax - dd * 60.0, dd); pas.call(40, 14.0); G.poursuite(1, 400); pas.call(90, 9.0); pas.call(80, 9.0, 3.0); var p: Patrouille = G.chase[0].p; suivi.call(p, 900, func(x): return x.et == "gare" and absf(x.c.v) < 0.3 and x.te > 0.2 or x.et == "frein")
		var o = null; for c in life.cars: if c.kind == "logan" and not c.fix: o = c; break
		life._out(o); o.e = -7; o.fix = true; o.pos = p.pt(Vector3(-p.c.hw - 1.55, 0, 0.0)); o.tilt = p.c.tilt; o.dir = p.c.dir; o.v = 0.0; p._va("gare"); var dans := false      # une voiture arretee colle la porte
		for i in 3000:
			pas.call(1, 0.0); if p.et == "libre" or p.fini: break
			if p.dehors(): var z: Vector3 = p.ag.global_position - o.pos; dans = dans or absf(z.dot(o.dir)) < o.hl and absf(z.dot(o.dir.cross(Vector3.UP))) < o.hw
		print("SMOKE   porte bloquee : ", p.journal, " recul ", p.recul, " amendes ", G.amendes, " dans ", dans); R["P06 porte bloquee : il se replace ou reste au volant"] = p.essais > 0 and G.amendes == 1 and not dans; o.fix = false; life._out(o)
	if seul == "" or seul.contains("P07"):
		lance.call(2); var a: Patrouille = G.chase[0].p; var b: Patrouille = G.chase[1].p; var deux := false
		for i in 2400: pas.call(1, 0.0); deux = deux or a.dehors() and b.dehors(); if a.et == "libre": break
		R["P07 une seule patrouille controle"] = not deux and a.journal.has("controle") and not b.journal.has("controle") and G.amendes == 1
		lance.call(2); pas.call(300, 0.0); place_bike(dep, dep_yaw); pas.call(10, 0.0); R["P07 changement de quartier : rien ne reste"] = G.chase.is_empty() and G.libres.is_empty() and G.get_children().filter(func(z): return z is Agent and not z.is_queued_for_deletion()).size() == 0 and life.cars.all(func(c): return not c.chase and not c.sep)
	if seul == "" or seul.contains("P02"):
		var b: Dictionary = G.posts[0]; for z in G.posts: if K.etype(z.e) != 1: b = z; break
		money = 5000; pose.call(b.pos - b.dir * 85.0, b.dir); pas.call(30, 9.0); pas.call(145, 19.0); var ida = b.ag[1].n; var p: Patrouille = G.equipe[0] if not G.equipe.is_empty() else null; var bien: bool = p != null and p.ag == ida; saut[1] = 0.0; var parti := false
		for i in 1500:
			if p == null or p.fini: break
			pas.call(1, 11.0 if i < 200 else 0.0); if p.porte > 0.0: saut[1] = maxf(saut[1], absf(p.c.v))
			if p.et in ["conduite", "libre"]: parti = true; break
		print("SMOKE   agent a pied : ", p.journal if p != null else "aucun", " meme agent ", bien, " parti ", parti, " vitesse porte ouverte ", saut[1]); R["P02 l'agent a pied rejoint sa voiture, ferme et part"] = bien and parti and saut[1] < 0.05 and p.journal.slice(0, 5) == ["retour", "rouvre", "remonte", "ferme", "demarre"]
	if seul == "" or seul.contains("P01"):
		var b: Dictionary = G.posts[0]; for z in G.posts: if K.etype(z.e) != 1: b = z; break
		pose.call(b.pos + b.dir * 24.0 + b.r * (K.half(b.e) + 2.2 - K.lane(b.e, b.rev, b.ln)), b.dir, false); var gs := {}; var vus := {}; var mv := []; for a in b.ag: mv.append(0.0)
		var p0 := []; pas.call(2, 0.0); for a in b.ag: p0.append(a.n.global_position)
		for i in 2700:
			pas.call(1, 0.0); if i % 450 == 0 and OS.get_environment("DZ_LOG") == "1":
				for c in life._near(b.pos - b.dir * 14.0): if c.e >= 0: print("SMOKE    file ", i, " ", c.kind, " e ", c.e, "/", b.e, " rev ", c.rev == b.rev, " f ", snappedf((b.pos - c.pos).dot(b.dir), 0.1), " lat ", snappedf((c.pos - b.pos).dot(b.r), 0.1), " v ", snappedf(c.v, 0.1), " ln ", c.ln)
			gs[b.ag[0].geste] = gs.get(b.ag[0].geste, 0) + 1
			for c in life.cars: if c.e == b.e and c.rev == b.rev and (c.pos - b.pos).dot(b.dir) > 4.0 and (c.pos - b.pos).dot(b.dir) < 14.0: vus[c.id] = true
			for j in 4: mv[j] = maxf(mv[j], b.ag[j].n.global_position.distance_to(p0[j]))
		print("SMOKE   barrage 90 s : gestes ", gs, " vehicules passes ", vus.size(), " deplacements ", mv.map(func(x): return snappedf(x, 0.1))); R["P01 gestes et passage des civils"] = gs.has("stop") and gs.has("va") and vus.size() >= 5
	if seul == "" or seul.contains("F02"):
		var N := []
		for i in 5: lance.call(); var p: Patrouille = G.chase[0].p; suivi.call(p, 3600, fini); bike.deg.choc(Vector2(1, 0), 7.0, Vector2(0, -3), 0.0, 1.4, d); atelier.ici = 0; money = 9000; hud.mode = "garage"; atelier.action("tout"); hud.mode = "play"; place_bike(dep, dep_yaw); pas.call(30, 0.0); N.append([G.get_children().filter(func(z): return not z.is_queued_for_deletion()).size(), life.get_child_count(), life.cars.size(), bike.deg.get_child_count()])
		print("SMOKE   cinq cycles poursuite, choc, atelier : noeuds ", N); R["F02 aucune accumulation"] = N[4] == N[1]
	var ok := true
	for k in R: print("SMOKE   ", k, " = ", R[k]); ok = ok and R[k]
	print("SMOKE police=", ok); return ok

## pluie, sechage, abri et adherence (tests R01, R03 et M03 de la mission)
func _pluie_ok() -> bool:
	var R := {}; var M := meteo; target = null; gps = null; stage = 0; auto = false; time_i = 0; var J := []
	for ips in [30.0, 60.0, 144.0]:      # meme averse a trois cadences : meme chaussee
		M.choisit(0, true); M.choisit(2); var n := 0; var L := []
		for sec in 420:
			if sec == 150: M.choisit(0)
			for i in int(ips): M.avance(1.0 / ips)
			if sec % 30 == 29: L.append(Vector3(M.I, M.H, M.F))
		J.append(L)
	var e := 0.0
	for i in J[0].size(): e = maxf(e, maxf((J[0][i] - J[1][i]).length(), (J[2][i] - J[1][i]).length()))
	R["R01 meme sechage a 30, 60 et 144 images/s (ecart %.4f)" % e] = e < 0.02
	var A: Array = J[1]; print("SMOKE   averse 150 s puis arret, toutes les 30 s (pluie, humidite, flaques) : ", A.map(func(v): return "%.2f/%.2f/%.2f" % [v.x, v.y, v.z]))
	R["R01 la chaussee reste humide apres la pluie"] = A[5].x < 0.05 and A[5].y > 0.6 and A[5].z > 0.3; R["R01 puis seche"] = A[13].y < 0.35 * A[4].y and A[13].z <= 0.02
	var saut := 0.0; M.choisit(0, true); M.choisit(2); var h0 := M.H; var i0 := M.I
	for i in 9000:
		M.avance(1.0 / 60.0)
		if i == 5000: M.choisit(0)
		saut = maxf(saut, maxf(absf(M.H - h0), absf(M.I - i0))); h0 = M.H; i0 = M.I
	R["R01 aucune marche (%.4f par image au plus)" % saut] = saut < 0.02
	# M03 : meme freinage, route de plus en plus mouillee, deux fois de suite
	var D := []; bike.deg.repare_tout()
	for w in [0.0, 0.0, 0.35, 0.7, 1.0, 1.0]:
		place_bike(dep, dep_yaw); bike.libre = true; bike.wet = w; bike.v = 20.0; var p0 := bike.position
		for i in 900:
			bike.in_gas = 0.0; bike.in_brake = 1.0; bike.in_steer = 0.0; bike.tick(1.0 / 60.0)
			if bike.v < 0.1: break
		D.append(snappedf(p0.distance_to(bike.position), 0.1)); bike.in_brake = 0.0; bike.libre = false
	R["M03 freinage a 72 km/h, sec sec 35%% 70%% trempe trempe : %s m" % str(D)] = absf(D[0] - D[1]) < 0.3 and absf(D[4] - D[5]) < 0.3 and D[2] > D[1] and D[3] > D[2] and D[4] > D[3] and D[4] < D[0] * 1.8
	if M.img_c != null:      # Constantine : galerie, colline au-dessus, dessus et dessous d'un pont
		M.choisit(2, true); var ok1 := true; var ok2 := true; var ok3 := true; var nb := 0
		for tb in K.tab:
			var Q: PackedVector3Array = tb[1]; var m := Q[Q.size() / 2]
			if tb[4]: print("SMOKE   galerie ", m, " ciel ", M.ciel(m + Vector3.UP * 0.2), " eau ", M.eau(m)); ok1 = ok1 and M.ciel(m + Vector3.UP * 0.2) < 0.05 and M.eau(m).x < 0.15; ok2 = ok2 and M.ciel(Vector3(m.x, K.height(m.x, m.z), m.z)) > 0.95
			else:
				var dessus := K.tab.any(func(q): return q != tb and Array(q[1]).any(func(z): return z.y > m.y + 3.0 and Vector2(z.x - m.x, z.z - m.z).length() < q[0] + 6.0)); if not dessus and M.ciel(m + Vector3.UP * 0.1) < 0.95: ok3 = false; print("SMOKE   pont ", m, " ciel ", M.ciel(m + Vector3.UP * 0.1))
				var g := K.height(m.x, m.z); if m.y - g > 6.0:
					nb += 1; if M.ciel(Vector3(m.x, g, m.z)) > 0.3: ok3 = false; print("SMOKE   dessous ", m, " sol ", g, " ciel ", M.ciel(Vector3(m.x, g, m.z)))
		R["R03 galeries abritees"] = ok1; R["R03 la colline au-dessus est sous la pluie"] = ok2; R["R03 ponts : dessus mouille, dessous abrite (%d ponts)" % nb] = ok3 and nb > 0
		var a := K.tab.filter(func(q): return q[4]); var Q: PackedVector3Array = a[0][1]; for q in a: if q[1].size() > Q.size(): Q = q[1]
		var d := (Q[2] - Q[1]).normalized(); place_bike(Q[1] - d * 12.0 + Vector3.UP * 0.4, atan2(-d.x, -d.z)); var bas := true; bike.v = 9.0; var vu := 1.0
		for i in 420:      # traverse la galerie a la vitesse du jeu en suivant son axe
			var bk := 0; var bd := 1e9
			for j in Q.size(): var dd := Q[j].distance_to(bike.position); if dd < bd: bd = dd; bk = j
			var c := Q[mini(bk + 2, Q.size() - 1)] - bike.position; if bk < Q.size() - 2: bike.yaw = atan2(-c.x, -c.z)
			bike.v = 9.0; bike.tick(1.0 / 60.0); M.tick(1.0 / 60.0); if bd < 3.0: bas = bas and absf(bike.position.y - Q[bk].y) < 1.2; vu = minf(vu, M.ciel(bike.position))
		R["R03 traversee de la galerie sans monter sur la colline"] = bas and vu < 0.05 and bike.fall <= 0.0
	M.choisit(0, true); var ok := true
	for k in R: print("SMOKE   ", k, " = ", R[k]); ok = ok and R[k]
	print("SMOKE pluie=", ok); return ok

## degats, atelier et sauvegarde (tests D01 a D05 de la mission)
func _degats_ok() -> bool:
	var R := {}; var D := bike.deg; var d := 1.0 / 60.0; target = null; gps = null; stage = 0; auto = false; var E0 := D.E.duplicate(true); var mod := bike.modele; var arg := money
	for mo in ["tmax", "s1000"]:
		if not Bike.dispo(mo): continue
		bike.build(mo); D = bike.deg; D.repare_tout(); place_bike(dep, dep_yaw); var f := Vector2(bike.fwd().x, bike.fwd().z); var dr := Vector2(-f.y, f.x)      # avant et droite de la moto, au sol
		var frotte := func(n: Vector2, v: float, s: float, vn := 0.4): for i in int(s * 60.0): D.tps += d; D.choc(n, vn, f * v, 0.0, 0.85, d)
		var cote := func(c: float) -> int: return D.etat().m.filter(func(m): return m[1] * c > 0.0).size()
		frotte.call(dr, 5.0, 1.5); R[mo + " D01 frottement a gauche"] = cote.call(-1.0) > 0 and cote.call(1.0) == 0 and D.liste().is_empty() and absf(D.etat().m[0][9]) > 0.8
		var m0: Array = D.etat().m.duplicate(true); frotte.call(dr, 0.0, 3.0, 0.1); R[mo + " D02 rien a l'arret"] = str(m0) == str(D.etat().m)
		D.repare_tout(); frotte.call(-dr, 5.0, 1.5); R[mo + " D01 frottement a droite"] = cote.call(1.0) > 0 and cote.call(-1.0) == 0
		var g := []
		for v in [1.0, 3.0, 7.0, 13.0]:
			D.repare_tout(); D.tps += 9.0
			for i in 40: D.tps += d; D.choc(-f, v if i == 0 else 0.3, Vector2.ZERO, 0.18, 0.95, d)
			var s := 0.0
			for z in D.etat().g: s += D.etat().g[z]
			g.append(snappedf(s, 0.01))
		R[mo + " D02 choc faible puis fort " + str(g)] = g[0] == 0.0 and g[1] <= 0.6 and g[2] > g[1] and g[3] > g[2] * 1.3
		D.repare_tout(); D.vide(); var e0 := head_e(); D.abime("opt_g", 1.0, Vector3(-0.2, 0.8, -0.8)); D.abime("retro_d", 1.2, Vector3(0.4, 1.1, -0.6), Vector3.RIGHT); D.applique(); var autre := "s1000" if mo == "tmax" else "tmax"
		R[mo + " D03 phare et miroir"] = D.absent("retro_d") and not D.absent("retro_g") and not bike.noeuds.retro_d[0].visible and bike.noeuds.retro_g[0].visible and head_e() < e0 * 0.75 and not D.E.get(autre, {g = {}}).g.has("opt_g") and D.debris.size() == 1
		D.abime("fourche", 0.9, Vector3(0.1, 0.4, -0.6)); D.abime("jante_av", 0.8); money = 5000; bike.teintes[mo] = 0; _save(); var av := D.pack(); D.E = {}; D.maj(); var cf := ConfigFile.new(); cf.load(SAVE); D.unpack(cf.get_value("s", "deg", {})); R[mo + " D04 sauvegarde relue"] = av[mo].g.keys().all(func(z): return absf(D.pack()[mo].g.get(z, -9.0) - av[mo].g[z]) < 0.0001) and D.pack()[mo].g.size() == av[mo].g.size() and D.pack()[mo].m.size() == av[mo].m.size() and D.absent("retro_d")
		frotte.call(dr, 5.0, 0.5); atelier.page = 0; var gr: Dictionary = D.etat().g.duplicate(); hud.mode = "garage"; atelier.action("peindre"); R[mo + " D04 repeindre ne repare rien"] = str(gr) == str(D.etat().g) and not D.usee() and money == 5000 - Atelier.PEINTURE and int(bike.teintes[mo]) == 1 % bike.D.paints.size()
		var i0 := D.liste().find("fourche"); var pf := D.prix("fourche"); var m1 := money; var t0 := D.tire; atelier.action("rep_%d" % i0); R[mo + " D04 reparation partielle"] = D.g("fourche") == 0.0 and D.absent("retro_d") and D.g("jante_av") > 0.7 and money == m1 - pf and absf(D.tire) < absf(t0)
		money = 0; atelier.action("tout"); var nn := D.liste().size(); D.abime("moteur", 1.0); var mort := D.mort; atelier.action("secours"); R[mo + " sans argent : remise en route gratuite"] = nn > 0 and mort and not D.mort and D.absent("retro_d"); money = 9000; atelier.action("tout"); R[mo + " tout reparer"] = D.liste().is_empty() and not D.usee() and D.k_frein == 1.0 and D.tire == 0.0 and bike.noeuds.retro_d[0].visible
		hud.mode = "play"; D.abime("moteur", 1.0); place_bike(dep, dep_yaw)
		for i in 120: bike.in_gas = 1.0; bike.tick(d)
		var im := absf(bike.v) < 0.5; money = 40; atelier.remorque(); atelier.tick(); R[mo + " depanneuse"] = im and atelier.ici >= 0 and money == 0; atelier.entre(); R[mo + " entree a l'atelier"] = hud.mode == "garage"; atelier.sort(); D.repare_tout()
		# freinage : meme vitesse, fourche et jante saines puis abimees ; conduite : la moto tire d'un cote
		var arret := func() -> float:
			place_bike(dep, dep_yaw); bike.libre = true; bike.v = 16.0; var p0 := bike.position
			for i in 600:
				bike.in_gas = 0.0; bike.in_brake = 1.0; bike.in_steer = 0.0; bike.tick(d)
				if bike.v < 0.2: break
			bike.in_brake = 0.0; bike.libre = false; return p0.distance_to(bike.position)
		var a0: float = arret.call(); D.abime("jante_av", 0.9); D.abime("fourche", 0.9, Vector3(-0.1, 0.4, -0.6)); var a1: float = arret.call(); R[mo + " freinage %.1f m sain, %.1f m abime" % [a0, a1]] = a1 > a0 * 1.03 and a1 < a0 * 1.8; D.repare_tout()
	D.unpack({}); R["D05 ancienne sauvegarde"] = D.liste().is_empty() and not D.usee() and D.k_frein == 1.0; D.unpack("abc"); D.unpack({tmax = {g = {retro_g = 7.0, inconnu = 1.0}, m = [1, [2]], f = 3}, autre = 4}); if bike.modele != "tmax": bike.build("tmax")
	R["D05 sauvegarde abimee"] = D.g("retro_g") == 1.0 and D.etat().m.is_empty() and not D.etat().g.has("inconnu")
	if bike.modele != mod: bike.build(mod)
	bike.deg.E = E0; bike.deg.maj(); money = arg; hud.mode = "play"; _save(); var ok := true
	for k in R: print("SMOKE   ", k, " = ", R[k]); ok = ok and R[k]
	print("SMOKE degats=", ok); return ok
func head_e() -> float: bike.set_light(1.0); return bike.head_light.light_energy

## radars, amendes, barrages et poursuites : chaque regle est jouee pour de vrai
func _garde_ok() -> bool:
	var G := garde; var d := 1.0 / 30.0; var R := {}; target = null; gps = null; stage = 0; auto = false
	var roule := func(n: int, v: float):      # avance tout droit a vitesse tenue
		for i in n: bike.v = v; bike.lean = 0.0; bike.position += bike.fwd() * v * d; bike.position.y = city.base_y(bike.position); t += d; _pas(d)
	var pose := func(p: Vector3, dir: Vector3): place_bike(p, atan2(-dir.x, -dir.z)); for c in life.cars: if not c.fix: life._out(c)
	var r: Dictionary = G.radars[0]; var ax: Vector3 = r.pos - r.dir.cross(Vector3.UP) * 7.0; money = 5000; G.amendes = 0
	pose.call(ax - r.dir * 45.0, r.dir); roule.call(75, (r.lim - 2.0) / 3.6); R["radar sous la limite"] = G.amendes == 0 and G.chase.is_empty()
	pose.call(ax - r.dir * 45.0, r.dir); roule.call(60, (r.lim + 30.0) / 3.6); R["radar : amende 400, sans poursuite"] = G.amendes == 1 and money == 4600 and G.chase.is_empty()
	pose.call(ax - r.dir * 45.0, r.dir); G.radars[0].t = 0.0; roule.call(60, (r.lim + 50.0) / 3.6); R["radar : poursuite"] = G.chase.size() == 1 and G.chase[0].c.kind in ["police", "patrol", "gend"]
	roule.call(2700, 0.0); if not G.chase.is_empty(): roule.call(2700, 0.0)
	R["pris : amende payee une fois, poursuite close"] = G.amendes == 2 and money == 3700 and G.chase.is_empty() and not G.acquitte
	pose.call(ax - r.dir * 45.0, r.dir); roule.call(60, (r.lim + 75.0) / 3.6); var n := G.chase.size(); bike.position += r.dir * 420.0; roule.call(330, 1.0); R["fuite reussie"] = n == 2 and G.chase.is_empty() and money == 1900
	var b: Dictionary = G.posts[0]; pose.call(b.pos - b.dir * 90.0, b.dir); roule.call(190, 18.0); R["barrage force : poursuite"] = G.chase.size() == 2
	pose.call(b.pos - b.dir * 90.0, b.dir); money = 3000; roule.call(5, 8.0); b.ordre = true; roule.call(int(80.0 / 8.0 * 30.0), 8.0); var o1: bool = b.ordre; roule.call(1200, 0.0); var o2: bool = b.ordre; roule.call(120, 6.0); R["barrage respecte"] = o1 and not o2 and G.chase.is_empty() and money == 3000
	place_bike(dep, dep_yaw); var sir := 0
	for i in 1800: t += d; _pas(d); for c in life.cars: if c.sir and not c.fix and c.kind in ["police", "patrol", "gend", "bri"]: sir += 1      # un barrage gare gyrophares allumes est normal
	R["police calme sans raison"] = sir == 0; var ok := true
	for k in R: print("SMOKE   ", k, " = ", R[k]); ok = ok and R[k]
	print("SMOKE garde=", ok); return ok
func _pas(d: float) -> void: life.view = bike.fwd(); life.pfw = bike.fwd(); life.tick(d, t, bike.position, absf(bike.v)); garde.tick(d)

## ce que la moto touche (journal des tests)
func _touched() -> String:
	var p := Vector2(bike.position.x, bike.position.z); var o := ""
	for w in city.cell(p)[0]: if Geometry2D.get_closest_point_to_segment(p, w[0], w[1]).distance_to(p) < 1.6: o += " mur" + str(w[3])
	for c in city.cell(p)[1]: if Vector2(c.x, c.y).distance_to(p) < c.z + 1.0: o += " rond"
	for c in life.cars: if c.pos.distance_to(bike.position) < c.hl + 1.6: o += " " + c.kind + " v=%.0f" % c.v
	var A := K.nearest(p)
	if not A.is_empty():
		var nn := Vector2(-A[6].y, A[6].x); o += " [rue type %d demi %.1f moto a %.1f" % [K.etype(A[0]), K.half(A[0]), nn.dot(p - A[3])]
		for w in city.cell(p)[0]: if w[3] == 5 and Geometry2D.get_closest_point_to_segment(p, w[0], w[1]).distance_to(p) < 1.8: o += " gare a %.1f r=%.2f" % [nn.dot((w[0] + w[1]) * 0.5 - A[3]), w[2]]
	return o + "]"
## un mur d'immeuble proche du depart, et la position face a lui (tests)
func _wall_spot() -> Array:
	var p := Vector2(places_at("ساحة أودان").x, places_at("ساحة أودان").z); city.stream(Vector3(p.x, 0, p.y), true)
	for r in 12:
		for a in 16:
			var q := p + Vector2.from_angle(a * TAU / 16.0) * r * 9.0
			for w in city.cell(q)[0]:
				if w[3] != 0 or w[0].distance_to(w[1]) < 14.0: continue
				var m: Vector2 = (w[0] + w[1]) * 0.5; var d: Vector2 = (w[1] - w[0]).normalized(); var n := Vector2(d.y, -d.x); var e := m + n * 7.0
				if city.blocked(m + n * 0.4, e) or K.nearest(e)[4] > 6.0: n = -n; e = m + n * 7.0
				if city.blocked(m + n * 0.4, e) or K.nearest(e)[4] > 6.0: continue
				return [Vector3(e.x, 0, e.y), atan2(n.x, n.y)]
	return [dep, dep_yaw + PI / 2]
func places_at(nm: String) -> Vector3:
	for q in city.places: if q.name == nm: return q.pos
	return dep

func _shots() -> void:
	show_fps = false; if OS.get_environment("DZ_MOTO") != "": bike.build(OS.get_environment("DZ_MOTO"))
	var dir := OS.get_environment("DZ_SHOT"); var only := OS.get_environment("DZ_ONLY"); set_process(false)
	var want := func(k: String) -> bool: return only == "" or k in only.split(",")
	var shot := func(n: String):
		_coin(0.0); hud._process(0.0); city.stream(cam.position, true); city.tick_trees(cam.position, true); life._place_parks(cam.position)
		if Gfx.PC: city.tick_lamps(cam.position, -cam.global_transform.basis.z, night * city.courant)
		for i in (13 if Gfx.PC else 4): await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(dir + "/" + n + ".jpg", 0.9); var vp := get_viewport()
		print("SHOT ", n, " appels=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " vram=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576, " textures=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576, " Mo ombres=", vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME), "/", vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME), " vues=", vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME), "/", vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
	# roule un peu a partir d'un point, puis photographie
	var ride := func(p: Vector3, yaw: float, sp: float):
		target = null; place_bike(p, yaw); bike.v = sp
		for i in 30: bike.in_gas = 1.0; bike.in_steer = 0.0; bike.tick(0.016); bike.update_tail(night); _camera(0.016)
		life.view = -cam.global_transform.basis.z; life.tick(0.0, t, cam.position, 0.0); life.tick(0.0, t, cam.position, 0.0)
	var street := func(nm: String, sp: float, types := [0, 2], back := false):      # dans la rue la plus proche d'un lieu
		var q := places_at(nm); var A := K.nearest(Vector2(q.x, q.z), types); var d: Vector2 = -A[6] if back else A[6]; var p: Vector2 = A[3] + Vector2(-d.y, d.x) * minf(1.6, K.half(A[0]) * 0.4); ride.call(Vector3(p.x, 0, p.y), atan2(-d.x, -d.y), sp)
	var roc := func(s: float, v: float, sp: float, back := false):
		var A := K.rocade(s, v); var d: Vector2 = -A[1] if back else A[1]; ride.call(Vector3(A[0].x, 0, A[0].y), atan2(-d.x, -d.y), sp)
	var on_hill := func(fr: float, sp: float, dn := false):
		var h = city.hillroad; var A: Array = h.at(h.total * fr); var f: Vector3 = -A[2] if dn else A[2]; ride.call(A[0] + f.cross(Vector3.UP).normalized() * 1.6, atan2(-f.x, -f.z), sp)
	var free := func(p: Vector3, q: Vector3, fv: float):
		hud.visible = false; cam.position = p; cam.look_at(q); cam.fov = fv; life.view = Vector3.ZERO; city.stream(p, true); life.populate(p)
	var run := func(n: int): for i in n: _process(1.0 / 60.0)
	if only.contains("atelier"):      # panneau de l'atelier, puis diagnostic
		time_i = 0; apply_time(); start_game(); money = 1450; target = null; hud.msg_t = 0.0; var l: Dictionary = atelier.lieux[0]; place_bike(l.pos, l.yaw); bike.tick(0.016); var D := bike.deg; D.repare_tout(); var f := Vector2(bike.fwd().x, bike.fwd().z); var dr := Vector2(-f.y, f.x)
		for i in 60: D.tps += 0.016; D.choc(dr, 0.4, f * 6.0, 0.0, 0.85, 0.016)
		D.tps += 3.0; D.choc(-f, 9.0, dr, 0.18, 0.95, 0.016); D.tps += 3.0; D.choc(dr, 6.5, f * 4.0, 0.0, 1.4, 0.016); D.applique(); atelier.tick(); for i in 40: _camera(0.016)
		life.tick(0.0, t, cam.position, 0.0); await shot.call("g1_rue"); atelier.entre(); show_a = 2.2; for i in 40: _camera(0.016)
		await shot.call("g2_atelier"); D.repare_tout(); D.vide(); hud.mode = "play"; if only == "atelier": get_tree().quit(); return
	if only.begins_with("m_chute"):      # chute et relevage, vus de trois quarts
		start_game(); target = null; route_node.mesh = null; beacon.visible = false; hud.visible = false; var rc := []; place_bike(dep, dep_yaw)
		if K.ys.is_empty(): rc = K.rocade(1500.0, 7.7); place_bike(Vector3(rc[0].x, 0, rc[0].y), atan2(-rc[1].x, -rc[1].y))
		life.clear_near(bike.position, 45.0); bike.v = 13.0; bike.lean = 0.3; bike.crash(-Vector2(bike.fwd().x, bike.fwd().z), false); var r := bike.rel; var n := 0; var k := 0
		for q in [["glisse", 0.30], ["glisse", 1.0], ["assis", 0.55], ["debout", 0.42], ["marche", 0.75], ["saisit", 0.45], ["redresse", 0.62], ["redresse", 0.95], ["enfourche", 0.42]]:
			while n < 2400 and (r.et != q[0] or r.te < q[1]) and not r.fini: bike.in_gas = 0.0; bike.tick(1.0 / 60.0); n += 1
			var c := (r.pos + bike.position) * 0.5; var f := bike.fwd(); var rt := f.cross(Vector3.UP); var L := maxf(1.6, r.pos.distance_to(bike.position)); free.call(c + (rt * bike.fall_dir * 0.75 - f * 0.65).normalized() * (2.0 + L * 0.9) + Vector3.UP * 1.45, c + Vector3.UP * 0.6, 50.0); life.clear_near(bike.position, 12.0); life._place_all(cam.position); await shot.call("m%d_%s" % [k, q[0]]); k += 1
		get_tree().quit(); return
	if only.begins_with("p_"):      # police : controle complet vu de cote, puis barrage habite
		start_game(); target = null; route_node.mesh = null; beacon.visible = false; hud.mode = "play"; var G := garde; var d := 1.0 / 30.0
		var pas := func(n: int, v: float, fr := 0.0):
			for i in n:
				bike.v = maxf(0.0, absf(bike.v) - fr * d) if fr > 0.0 else v; bike.position += bike.fwd() * bike.v * d; bike.position.y = city.base_y(bike.position); t += d; _pas(d)
		var vue := func(p: Vector3, q: Vector3, fv: float): cam.position = p; cam.position.y = maxf(p.y, city.base_y(p + Vector3.UP) + 0.5); cam.look_at(q); cam.fov = fv; life.view = -cam.global_transform.basis.z; life.tick(0.0, t, cam.position, 0.0); G._place(cam.position); bike.update_tail(night)
		var rd: Dictionary = G.radars[0]; for q in G.radars: if q.lim <= 60 and G.posts.all(func(b): return b.pos.distance_to(q.pos) > 260.0): rd = q; break
		var A0 := K.nearest(Vector2(rd.pos.x, rd.pos.z), [], rd.pos.y); var dd: Vector3 = rd.dir; var rr := dd.cross(Vector3.UP); var ax := Vector3(A0[3].x, 0, A0[3].y) + rr * maxf(0.8, K.half(A0[0]) - 1.3); ax.y = city.base_y(Vector3(ax.x, rd.pos.y + 0.5, ax.z))
		for nuit in 2:
			if not want.call("p_nuit" if nuit else "p_jour"): continue
			time_i = 2 if nuit else 0; meteo.choisit(1 if nuit else 0, true); apply_time(); place_bike(ax - dd * 60.0, atan2(-dd.x, -dd.z)); pas.call(40, 14.0); G.poursuite(1, 400); pas.call(90, 9.0); pas.call(80, 9.0, 3.0); var pt: Patrouille = G.chase[0].p; var k := 0
			for e in ["descend", "referme", "approche", "controle", "rouvre"]:
				var n := 0
				while n < 2400 and pt.et != e: pas.call(1, 0.0); n += 1
				pas.call({descend = 34, referme = 22, approche = 40, controle = 95, rouvre = 12}[e], 0.0); var a: Vector3 = pt.ag.global_position; var f := bike.fwd(); var r := f.cross(Vector3.UP)
				if e == "controle": hud.visible = true; vue.call(bike.position - r * 3.3 + f * 2.6 + Vector3.UP * 1.7, (a + bike.position) * 0.5 + Vector3.UP * 1.0, 50.0)
				else: hud.visible = false; vue.call(a - r * 4.2 + f * 3.4 + Vector3.UP * 1.6, a + Vector3.UP * 0.9 + r * 0.8, 52.0)
				if nuit: for i in 3: city.tick_lamps(cam.position, -cam.global_transform.basis.z, night * city.courant)
				await shot.call("p%d_%d_%s" % [nuit + 1, k, e]); k += 1
		for nuit in 2:
			if not want.call("p_barn" if nuit else "p_bar"): continue
			time_i = 2 if nuit else 0; meteo.choisit(0, true); apply_time(); hud.visible = false; var b: Dictionary = G.posts[0]; place_bike(b.pos + b.dir * 24.0 + b.r * (K.half(b.e) + 2.2 - K.lane(b.e, b.rev, b.ln)), atan2(-b.dir.x, -b.dir.z)); pas.call(700, 0.0); var k := 0
			for g in ["stop", "va"]:
				var n := 0
				while n < 1200 and b.ag[0].n.geste != g: pas.call(1, 0.0); n += 1
				pas.call(18, 0.0); var a: Vector3 = b.ag[0].n.global_position; vue.call(a + b.dir * 5.5 - b.r * 1.0 + Vector3.UP * 1.75, a - b.dir * 6.0 + Vector3.UP * 0.9, 58.0); if nuit: for i in 3: city.tick_lamps(cam.position, -cam.global_transform.basis.z, night * city.courant)
				await shot.call("p%d_%d_%s" % [3 + nuit, k, g]); k += 1
			var c1: Vector3 = b.ag[1].n.global_position; vue.call(c1 - b.dir * 4.5 + b.r * -2.4 + Vector3.UP * 1.6, c1 + Vector3.UP * 0.95, 55.0); await shot.call("p%d_2_gardes" % (3 + nuit))
		get_tree().quit(); return
	if only.begins_with("r_"):      # pluie : meme camera, sec puis humide puis flaques ; nuit avec patrouille et voiture qui freine ; galerie
		start_game(); target = null; hud.visible = false; var place := func(p: Vector3, yaw: float, sp: float): ride.call(p, yaw, sp); target = null; route_node.mesh = null; beacon.visible = false
		var voiture := func(k: int, kind: String, av: float, cote: float, frein: bool):      # pose un vehicule devant ou derriere la moto, dans le meme sens
			var c = null; for z in life.cars: if z.kind == kind and not z.fix and not z.get("pose", false): c = z; break
			if c == null: return
			c.pose = true; life._leave(c); c.e = -3 - k; var f := bike.fwd(); c.pos = bike.position + f * av + f.cross(Vector3.UP) * cote; c.pos.y = city.base_y(c.pos); c.dir = f; c.tilt = Basis.looking_at(f, Vector3.UP); c.fre = 9.0 if frein else 0.0; c.sir = kind in ["police", "patrol", "gend"]; c.v = 0.0
		var regle := func(h: float, fl: float, pl: float): meteo.niveau = 2 if pl > 0.0 else 0; meteo.cible = pl; meteo.I = pl; meteo.H = h; meteo.F = fl; meteo.C = 1.0 if pl > 0.0 else 0.0; rain = pl > 0.0; apply_time(); meteo._envoie(); meteo.tick(0.0); rain_mesh.position = cam.position
		var pos0 := func():
			if Carte.VILLE == 1: place.call(dep, dep_yaw, 5.0)
			else: var q := places_at("ساحة أول ماي"); var A := K.nearest(Vector2(q.x, q.z), [2]); var d: Vector2 = A[6]; var p: Vector2 = A[3] + Vector2(-d.y, d.x) * 1.6; place.call(Vector3(p.x, 0, p.y), atan2(-d.x, -d.y), 5.0)
		var lampes := func(): for i in 3: city.tick_lamps(cam.position, -cam.global_transform.basis.z, night * city.courant)
		if want.call("r_jour"):
			time_i = 0; pos0.call(); cam.position = bike.position + Vector3(-1.6, 1.5, 4.2).rotated(Vector3.UP, bike.yaw); cam.look_at(bike.position + Vector3(0.6, 0.2, -6).rotated(Vector3.UP, bike.yaw)); cam.fov = 60
			var k := 0
			for q in [[0.0, 0.0, 0.0], [0.45, 0.0, 0.35], [1.0, 0.9, 1.0], [0.55, 0.45, 0.0]]: regle.call(q[0], q[1], q[2]); await shot.call("r1_jour_%d" % k); k += 1
		if want.call("r_nuit"):
			time_i = 2; pos0.call(); life.clear_near(bike.position, 55.0); voiture.call(0, "police", 7.5, 2.6, false); voiture.call(1, "logan", 12.0, -1.2, true); voiture.call(2, "taxi", 22.0, -1.2, true)
			cam.position = bike.position + Vector3(-0.4, 1.55, 4.6).rotated(Vector3.UP, bike.yaw); cam.look_at(bike.position + Vector3(0.9, 0.5, -7).rotated(Vector3.UP, bike.yaw)); cam.fov = 62; var k := 0
			for q in [[0.0, 0.0, 0.0], [1.0, 0.05, 0.35], [1.0, 0.9, 1.0]]:
				regle.call(q[0], q[1], q[2]); lampes.call()
				for h in 40: life.hor = h * 0.037; if life.cars.any(func(c): return c.sir and Life.flash(life.hor, c.fr, 1)): break
				life._place_all(cam.position); life._tick_lights(); meteo._reflets(); print("SHOT sources ", meteo.n_src, " ", meteo.sources.slice(0, 5)); await shot.call("r2_nuit_%d" % k); k += 1
		if want.call("r_tun") and Carte.VILLE == 1:
			time_i = 0; regle.call(1.0, 0.8, 1.0); var g = null; for tb in K.tab: if tb[4] and (g == null or tb[1].size() > g[1].size()): g = tb
			var Q: PackedVector3Array = g[1]; var d := (Q[2] - Q[1]).normalized(); var r := d.cross(Vector3.UP); place.call(Q[1] - d * 13.0 + r * 1.5 + Vector3.UP * 0.3, atan2(-d.x, -d.z), 4.0); regle.call(1.0, 0.8, 1.0); await shot.call("r3_entree")
			var m := Q[Q.size() / 2]; var d2 := (Q[Q.size() / 2 + 1] - m).normalized(); place.call(m + d2.cross(Vector3.UP) * 1.5 + Vector3.UP * 0.3, atan2(-d2.x, -d2.z), 4.0); regle.call(1.0, 0.8, 1.0); print("SHOT abri dans la galerie : ciel=", meteo.ciel(bike.position), " film=", meteo.local); await shot.call("r4_dedans")
			free.call(Q[1] - d * 26.0 + Vector3(0, 9, 0) + r * 9.0, Q[2] + Vector3.UP * 3.0, 60.0); regle.call(1.0, 0.8, 1.0); await shot.call("r5_colline")
		if want.call("r_visiere"): time_i = 0; pos0.call(); hud.visible = true; hud.mode = "play"; cam_mode = 2; _camera(0.016); regle.call(1.0, 0.9, 1.0); meteo.vis_q = 0.9; meteo._visiere(0.0); await shot.call("r6_visiere"); cam_mode = 0
		get_tree().quit(); return
	if Carte.VILLE == 1:      # Constantine : gare, ponts, vieille ville, vues d'ensemble
		time_i = 0; apply_time(); start_game(); await get_tree().process_frame
		var pont := func(nm: String, fr: float, sp: float, back := false):      # sur le tablier le plus proche d'un lieu
			var c: Vector2 = Vector2.ZERO; for q in city.places: if q.name == nm: c = q.c
			var bt = null; var bd := 1e9
			for tb in K.tab: var Q: PackedVector3Array = tb[1]; var m := Q[Q.size() / 2]; var d := Vector2(m.x, m.z).distance_to(c); if d < bd and Q.size() > 6: bd = d; bt = tb
			var Q: PackedVector3Array = bt[1]; var i := clampi(int(Q.size() * fr), 1, Q.size() - 2); var dv := (Q[i + 1] - Q[i - 1]) * (-1.0 if back else 1.0); ride.call(Q[i] + Vector3(-dv.z, 0, dv.x).normalized() * 1.2, atan2(-dv.x, -dv.z), sp)
		if want.call("c_gare"): ride.call(dep, dep_yaw, 6.0); await shot.call("c1_gare")
		if want.call("c_mcid"): pont.call("جسر سيدي مسيد", 0.25, 8.0); await shot.call("c2_sidi_mcid")
		if want.call("c_kant"): pont.call("جسر القنطرة", 0.2, 8.0); await shot.call("c3_kantara")
		if want.call("c_rach"): pont.call("جسر سيدي راشد", 0.3, 8.0); await shot.call("c4_sidi_rached")
		if want.call("c_bey"): pont.call("جسر صالح باي", 0.3, 12.0); await shot.call("c5_salah_bey")
		if want.call("c_rue"): street.call("المسرح الجهوي", 7.0); await shot.call("c6_centre"); street.call("دار البلدية", 7.0, [0]); await shot.call("c7_rue")
		if want.call("c_q"):
			var k := 0
			for q in [["قصر الثقافة", [0]], ["البريد المركزي", [2]], ["مسجد الأمير عبد القادر", [0]], ["نصب الأموات", [0, 2]], ["فندق سيرتا", [0]], ["جامعة الأمير عبد القادر", [2]]]: street.call(q[0], 7.0, q[1], k % 2 == 1); await shot.call("d%d_quartier" % k); k += 1
		if want.call("c_nuit"): time_i = 2; apply_time(); street.call("البريد المركزي", 7.0, [2]); await shot.call("e1_nuit"); time_i = 0; meteo.choisit(2, true); apply_time(); pont.call("جسر القنطرة", 0.5, 8.0); await shot.call("e2_pluie"); meteo.choisit(0, true); apply_time()
		if want.call("c_vue"):
			free.call(Vector3(-250, 330, -1250), Vector3(330, 215, -780), 62.0); await shot.call("c8_gorges")
			free.call(Vector3(900, 420, 500), Vector3(150, 230, -500), 62.0); await shot.call("c9_ville")
		get_tree().quit(); return
	if want.call("log"):
		start_game(); auto = true; var t0 := Time.get_ticks_usec(); var mx := 0
		for i in 900: var t1 := Time.get_ticks_usec(); _process(1.0 / 60.0); mx = maxi(mx, Time.get_ticks_usec() - t1)
		print("SHOT logique par image = %.2f ms, max %.1f ms" % [(Time.get_ticks_usec() - t0) / 900000.0, mx / 1000.0]); auto = false; _on_button("menu")
	time_i = 1
	if want.call("menu"): run.call(3); await shot.call("01_menu")
	start_game(); hud.msg_t = 0.0; time_i = 0; apply_time()
	if want.call("dep"): auto = true; run.call(40); auto = false; await shot.call("02_depart")
	if want.call("poste"): var a := K.rocade(-34.0, 10.0); var b := K.rocade(30.0, 52.0); free.call(Vector3(a[0].x, 2.6, a[0].y), Vector3(b[0].x, 13, b[0].y), 62.0); await shot.call("03_poste"); hud.visible = true
	if want.call("ville"): street.call("ديدوش مراد", 9.0); await shot.call("04_didouche"); street.call("ساحة أودان", 8.0, [0, 2], true); await shot.call("05_audin")
	if want.call("ville2"): street.call("بلوزداد", 9.0); await shot.call("06_belouizdad"); street.call("الحراش", 9.0); await shot.call("07_harrach")
	if want.call("rocade"): roc.call(1500.0, 4.0, 24.0); await shot.call("08_rocade"); roc.call(5600.0, -14.0, 24.0, true); await shot.call("09_sablettes")
	if want.call("port"): roc.call(620.0, 4.0, 20.0, true); await shot.call("10_port")
	if want.call("sun"): time_i = 1; apply_time(); roc.call(2300.0, 4.0, 20.0, true); await shot.call("11_coucher")
	if want.call("night"): time_i = 2; apply_time(); street.call("ساحة أودان", 8.0); await shot.call("12_nuit"); var a := K.rocade(-34.0, 12.0); var b := K.rocade(30.0, 52.0); free.call(Vector3(a[0].x, 2.6, a[0].y), Vector3(b[0].x, 13, b[0].y), 62.0); await shot.call("13_poste_nuit"); hud.visible = true
	if want.call("rain"): time_i = 0; meteo.choisit(2, true); apply_time(); street.call("ساحة أول ماي", 9.0); await shot.call("14_pluie"); meteo.choisit(0, true)
	time_i = 0; apply_time()
	if want.call("hill"): on_hill.call(0.12, 9.0); await shot.call("15_montee"); on_hill.call(0.55, 10.0); await shot.call("16_lacet"); on_hill.call(0.8, 10.0, true); await shot.call("17_descente")
	if want.call("maqam"):
		var c := Vector3(Hill.EC.x, Hill.EH, Hill.EC.y); ride.call(c + Vector3(34, 0, 6), PI / 2, 3.0); await shot.call("18_maqam"); free.call(c + Vector3(-10, 14, 60), c + Vector3(500, -60, -1200), 66.0); await shot.call("19_vue_baie"); hud.visible = true
	if want.call("mosque"): roc.call(8900.0, 4.0, 22.0, true); await shot.call("20_mosquee"); var o := Vector3(K.J.mosq[0], 0, K.J.mosq[1]); free.call(o + Vector3(60, 14, -190), o + Vector3(30, 60, 0), 70.0); await shot.call("21_mosquee_vue"); hud.visible = true
	if want.call("aer"): free.call(Vector3(-2500, 130, -2500), Vector3(-2950, 10, -1500), 62.0); await shot.call("22_vue_ville"); free.call(Vector3(-1500, 220, -300), Vector3(-2100, 60, 1000), 62.0); await shot.call("23_vue_hamma"); free.call(Vector3(-2560, 34, -520), Vector3(-1900, 0, -760), 62.0); await shot.call("26_port_vue"); hud.visible = true
	if want.call("map"): start_game(); hud.mode = "map"; hud._process(0.0); await shot.call("24_carte"); hud.mode = "play"
	if want.call("cars"): street.call("ساحة أول ماي", 6.0, [2]); cam.position = bike.position + Vector3(-1.2, 1.25, 4.6).rotated(Vector3.UP, bike.yaw); cam.look_at(bike.position + Vector3(2.5, 0.7, -9).rotated(Vector3.UP, bike.yaw)); cam.fov = 55; await shot.call("25_voitures")
	if want.call("urg"):      # vehicules d'urgence cote a cote, barrage, presentation de la moto
		for tm in [0, 2]:
			time_i = tm; apply_time(); roc.call(1500.0, 7.7, 0.0); hud.visible = false; var f := bike.fwd(); var r := f.cross(Vector3.UP); var bp := bike.position; bike.visible = false; var i := 0; life.clear_near(bp, 60.0)
			for kd in ["ambu", "gend", "bri", "police", "patrol"]:
				for c in life.cars:
					if c.kind != kd or c.fix: continue
					c.e = -2; c.sir = true; c.fix = true; c.fr = i * 0.21; c.pos = bp + r * (i * 2.75 - 5.6) + f * (9.0 + absf(i - 2.0) * 0.8); c.pos.y = K.height(c.pos.x, c.pos.z); c.tilt = Basis.looking_at(-f.rotated(Vector3.UP, 0.42), Vector3.UP); c.dir = -c.tilt.z; i += 1; break
			cam.position = bp + Vector3(0, 1.75, 0) - r * 0.5; cam.look_at(bp + f * 9.0 + Vector3(0, 0.85, 0)); cam.fov = 68; life.view = Vector3.ZERO; life._place_all(cam.position); life._tick_lights(); await shot.call("50_urgences_%d" % tm)
			for c in life.cars: if c.e == -2 and c.sir: c.fix = false; c.sir = false; c.e = -1; c.pos = Vector3(0, -500, 0)
			bike.visible = true
		time_i = 0; apply_time(); hud.visible = true
	if want.call("barrage"):      # barrages, radar, conducteurs, poursuite
		time_i = 0; apply_time()
		for k in [0, 2, 3]:
			var b: Dictionary = garde.posts[k]; ride.call(b.pos - b.dir * 24.0 - b.r * (0.0 if k == 0 else 0.0), atan2(-b.dir.x, -b.dir.z), 3.0); hud.visible = false
			for q in 900: life.view = b.dir; life.pfw = b.dir; t += 0.033; life.tick(0.033, t, bike.position + b.r * 40.0, 6.0)
			bike.visible = false; cam.position = b.pos - b.dir * 13.0 + Vector3(0, 1.9, 0) - b.r * 1.2; cam.look_at(b.pos + b.dir * 6.0 + b.r * 1.6 + Vector3(0, 0.9, 0)); cam.fov = 62; life.view = b.dir; life._place_all(cam.position); garde._place(cam.position); await shot.call("51_barrage_%d" % k)
			if k == 0: var a: Dictionary = b.ag[0]; cam.position = a.x.origin + b.r * -2.6 - b.dir * 3.4 + Vector3(0, 1.55, 0); cam.look_at(a.x.origin + Vector3(0, 1.05, 0) + b.dir * 3.0); cam.fov = 48; b.signe = "stop"; garde._place(cam.position); await shot.call("52_agents")
			bike.visible = true
		hud.visible = true
	if want.call("radar"):
		time_i = 0; apply_time(); var r: Dictionary = garde.radars[0]; ride.call(r.pos - r.dir * 26.0 + r.dir.cross(Vector3.UP) * -7.5, atan2(-r.dir.x, -r.dir.z), 27.0); garde.tick(0.016); await shot.call("56_radar"); hud.visible = false; bike.visible = false; cam.position = r.pos - r.dir * 5.0 + r.dir.cross(Vector3.UP) * -2.4 + Vector3(0, 1.6, 0); cam.look_at(r.pos + Vector3(0, 1.1, 0)); cam.fov = 40; await shot.call("57_radar_pres"); hud.visible = true; bike.visible = true
	if want.call("tel"): roc.call(1500.0, 7.7, 8.0); hud.visible = true; _tel_show("طلبية\nساحة أودان"); _tel(1.6); await shot.call("61_telephone"); tel.visible = false
	if want.call("conduct"):
		time_i = 0; apply_time(); roc.call(1500.0, 7.7, 0.0); hud.visible = false; bike.visible = false; var f := bike.fwd(); var r := f.cross(Vector3.UP); var bp := bike.position; life.clear_near(bp, 90.0); var set1 := [["symbol", "pic", "tipo", "golf4"], ["expert", "j5", "tig", "may"], ["vanhool", "dyna", "renc", "toyota"]]
		for k in 3:
			var i := 0; for c in life.cars: if c.e == -3: c.e = -1; c.pos = Vector3(0, -500, 0)
			for kd in set1[k]:
				for c in life.cars:
					if c.kind != kd or c.fix or c.e == -3: continue
					var w: float = [2.6, 2.6, 3.6][k]; c.e = -3; c.pos = bp + r * ((i - 1.5) * w) + f * ([7.5, 8.0, 13.0][k]); c.pos.y = K.height(c.pos.x, c.pos.z); c.tilt = Basis.looking_at(-f.rotated(Vector3.UP, 0.30), Vector3.UP); c.dir = -c.tilt.z; c.sir = false; i += 1; break
			cam.position = bp + Vector3(0, [1.55, 1.8, 2.2][k], 0) + r * 1.2; cam.look_at(bp + f * 9.0 + Vector3(0, [0.95, 1.1, 1.5][k], 0)); cam.fov = [62, 62, 66][k]; life.view = Vector3.ZERO; life._place_all(cam.position); await shot.call("58_conducteurs_%d" % k)
		for c in life.cars: if c.e == -3: c.e = -1; c.pos = Vector3(0, -500, 0)
		hud.visible = true; bike.visible = true
	if want.call("chasse"):
		time_i = 0; apply_time(); roc.call(1650.0, 7.7, 24.0); hud.visible = true; hud.mode = "play"; for k in 90: _process(1.0 / 60.0); bike.v = 24.0
		garde.lim_now = 140; garde.poursuite(2, 400); for k in 420: _process(1.0 / 60.0); bike.v = 20.0
		orb = PI * 0.86; orb_t = 0.0; cam_pos = Vector3.ZERO; _camera(0.016); orb_t = 0.0; await shot.call("59_poursuite")
	if want.call("auto"):      # les six voitures du joueur : rue, place du conducteur, details
		var mo_ := bike.modele; time_i = 0; apply_time()
		for k in Auto.ORDRE:
			if not Auto.dispo(k): continue
			bike.build(k); roc.call(1500.0, 7.7, 0.0); hud.visible = false; cam_mode = 3
			for q in [["a", 0.35, 1.0], ["b", 2.75, 1.0]]: show_a = q[1]; zoom = q[2]; zoom_v = q[2]; orb = 0.0; orp = 0.0; orb_t = 0.0; cam_pos = Vector3.ZERO; _camera(0.016); await shot.call("70_%s_%s" % [k, q[0]])
			cam_mode = 2; orb_t = 9.0; for i in 20: _camera(0.016); bike.auto.visuel(0.016)
			await shot.call("70_%s_c" % k); cam_mode = 0
			var X_ := bike.chassis.global_transform; cam.fov = 40.0; cam.look_at_from_position(X_ * Vector3(1.7, 0.72, -bike.auto.hl - 0.55), X_ * Vector3(0.55, 0.48, -bike.auto.hl + 0.55)); await shot.call("70_%s_d" % k)
		bike.build(mo_); hud.visible = true
	if want.call("trafic"):
		for tm in [0, 1]: time_i = tm; apply_time(); roc.call([1320.0, 5900.0][tm], 7.7, 20.0, tm == 1); for i in 240: life.view = -cam.global_transform.basis.z; t += 0.033; city.update_signals(t); life.tick(0.033, t, bike.position, 20.0)
		time_i = 0; apply_time(); roc.call(1320.0, 7.7, 20.0); await shot.call("53_trafic"); roc.call(5900.0, 4.0, 20.0, true); await shot.call("54_trafic2")
	if want.call("tour"):
		roc.call(1500.0, 7.7, 0.0, true); hud.visible = false; bike.in_gas = 0.0; bike.v = 0.0; bike.reset_to(bike.position, bike.yaw)
		for q in [[-0.5, 0.65], [2.0, 0.7], [0.9, 0.8], [4.6, 0.8]]: cam_mode = 3; show_a = q[0]; zoom = q[1]; zoom_v = q[1]; orb = 0.0; orp = 0.0; orb_t = 0.0; cam_pos = Vector3.ZERO; _camera(0.016); await shot.call("55_tour_%d" % int(q[0] * 10))
		cam_mode = 0; zoom = 1.0; zoom_v = 1.0; hud.visible = true
	if want.call("virage"): time_i = 1; apply_time(); hud.visible = true; to_bend(); bike.v = 12.0; for i in 40: bike.in_gas = 1.0; bike.in_steer = 0.4; bike.tick(0.016); bike.update_tail(night); _camera(0.016)
	if want.call("virage"): life.tick(0.0, t, cam.position, 0.0); await shot.call("30_virage")
	if want.call("cam"):      # vues libres : DZ_CAM = "s,v,y,s,v,y,champ;..." dans le repere de la rocade, ou "x,z,y,x,z,y,champ,1"
		var kk := 0
		for q in OS.get_environment("DZ_CAM").split(";"):
			var a := q.split_floats(","); var P: Vector2 = Vector2(a[0], a[1]) if a.size() > 7 else K.rocade(a[0], a[1])[0]; var Q: Vector2 = Vector2(a[3], a[4]) if a.size() > 7 else K.rocade(a[3], a[4])[0]
			free.call(Vector3(P.x, K.height(P.x, P.y) + a[2], P.y), Vector3(Q.x, K.height(Q.x, Q.y) + a[5], Q.y), a[6]); await shot.call("60_cam_%d" % kk); kk += 1
	if want.call("moto"):
		time_i = 1; apply_time(); hud.visible = false; street.call("ديدوش مراد", 9.0); if bike.box_case: bike.box_case.visible = false
		var bp := bike.position; var bi := 0
		for v3 in [Vector3(0.5, 1.15, 2.7), Vector3(2.4, 1.0, -0.2)]: cam.position = bp + v3.rotated(Vector3.UP, bike.yaw); cam.look_at(bp + Vector3(0, 0.82, 0)); cam.fov = 46; await shot.call("40_moto_%d" % bi); bi += 1
	get_tree().quit()

## trajets au hasard sans trafic : cherche les itineraires ou le pilote tourne en rond
func _tours() -> void:
	set_process(false); await get_tree().process_frame; hud.mode = "play"; auto = true; seed(3); var bad := 0; var ok := 0; var total := 0
	for c in life.cars: if not c.fix: c.e = -1; c.pos = Vector3(0, -500, 0); c.fix = true
	for n in int(maxf(1.0, float(OS.get_environment("DZ_N")))):
		var a: Dictionary = city.places[randi() % city.places.size()]; var b := randi() % city.places.size(); var ds: float = city.places[b].pos.distance_to(a.pos); if ds < 150.0 or ds > 1500.0: continue
		var N := K.nearest(Vector2(a.pos.x, a.pos.z)); var d: Vector2 = N[6] * (1.0 if n % 2 else -1.0); place_bike(Vector3(N[3].x, 0, N[3].y), atan2(-d.x, -d.y)); for c in life.cars: c.e = -2; c.pos = Vector3(0, -500, 0)
		stage = 1; from_i = b; set_target(b); time_left = 9999.0; var d0 := done; var ref := bike.position; var L := 0.0; var lp := bike.position; total += 1
		for i in 30 * 130:
			_process(1.0 / 30.0); time_left = 9999.0; L += lp.distance_to(bike.position); lp = bike.position; if done > d0: ok += 1; break
			if i % 420 == 419:
				if ref.distance_to(bike.position) < 14.0 and L > 12.0: bad += 1; print("TOURS cercle a ", bike.position.snapped(Vector3.ONE), " cap ", bike.fwd().snapped(Vector3.ONE * 0.1), " r_i=", r_i, "/", route.size(), " ", dbg_a, _touched(), " ROUTE ", Array(route.slice(maxi(0, r_i - 1), r_i + 6)).map(func(q): return Vector2(q.x - bike.position.x, q.z - bike.position.z).snapped(Vector2.ONE * 0.1))); break
				ref = bike.position; L = 0.0
	print("TOURS arrives ", ok, "/", total, " cercles ", bad); get_tree().quit()

func pe_txt() -> String: return "-" if life.pe.is_empty() else "%d type %d s=%d/%d inv=%s" % [life.pe[0], K.etype(life.pe[0]), life.pe[2], K.elen[life.pe[0]], life.pe[1]]
## mesure du trafic : vehicules qui se touchent (boites orientees), voitures garees frolees, bouchons, vitesses
func _box(p: Vector3, f: Vector3, hl: float, hw: float) -> Array: return [Vector2(p.x, p.z), Vector2(f.x, f.z).normalized(), hl, hw]
func _prof(a: Array, b: Array) -> float:      # profondeur de penetration de deux voitures (m)
	var d: Vector2 = b[0] - a[0]; var m := 9.0
	for q in [a, b]:
		for k in 2:
			var ax: Vector2 = q[1] if k == 0 else Vector2(-q[1].y, q[1].x); var r := 0.0
			for w in [a, b]: r += absf(ax.dot(w[1])) * w[2] + absf(ax.dot(Vector2(-w[1].y, w[1].x))) * w[3]
			m = minf(m, r - absf(d.dot(ax)))
	return m
func _hit(a: Array, b: Array) -> bool:
	var d: Vector2 = b[0] - a[0]
	for q in [a, b]:
		for k in 2:
			var ax: Vector2 = q[1] if k == 0 else Vector2(-q[1].y, q[1].x); var r := 0.0
			for w in [a, b]: r += absf(ax.dot(w[1])) * w[2] + absf(ax.dot(Vector2(-w[1].y, w[1].x))) * w[3]
			if absf(d.dot(ax)) > r: return false
	return true
func _sur(e: int, rev: bool, x: float) -> Vector3:
	var P := K.edge_pts(e, rev); var s := 0.0
	for i in P.size() - 1:
		var L := P[i].distance_to(P[i + 1])
		if s + L >= x or i == P.size() - 2:
			var z := P[i].lerp(P[i + 1], clampf((x - s) / maxf(L, 0.01), 0.0, 1.0)); var u := (P[i + 1] - P[i]).normalized(); var ln := K.lane(e, rev, 0); life.pfw = Vector3(u.x, 0, u.y); return Vector3(z.x - u.y * ln, K.height(z.x, z.y) if K.ys.is_empty() else K.prof(e, K.elen[e] - x if rev else x), z.y + u.x * ln)
		s += L
	return Vector3.ZERO
func _trafic() -> void:
	set_process(false); await get_tree().process_frame; hud.mode = "play"; target = null; var d := 1.0 / 60.0; var tm := 0.0; var Q := []
	if Carte.VILLE == 1:
		var pr := func(x: float, z: float, y := INF) -> Vector3: var a := K.nearest(Vector2(x, z), [], y); var n := Vector2(-a[6].y, a[6].x) * (K.half(a[0]) + 5.0); return Vector3(a[3].x + n.x, K.prof(a[0], 0.0), a[3].y + n.y)
		Q = [["barrage", garde.posts[0].pos - garde.posts[0].dir * 50.0 + garde.posts[0].r * 9.0, 0.0, 0.0], ["centre", pr.call(-150.0, 20.0), 0.0, 0.0], ["giratoire ouest", pr.call(-440.0, 521.0), 0.0, 0.0], ["giratoire sud", pr.call(90.0, 1231.0), 0.0, 0.0], ["pont El Kantara", pr.call(553.0, -441.0), 0.0, 0.0], ["sous Salah Bey", pr.call(230.0, 800.0), 0.0, 0.0], ["route du nord", pr.call(300.0, -885.0), 0.0, 0.0], ["trajet roulant", dep, dep_yaw, 11.0]]
	else:
		var rc := K.rocade(1500.0, 7.7); Q = [["barrage", garde.posts[0].pos - garde.posts[0].dir * 60.0 + garde.posts[0].r * 12.0, 0.0, 0.0], ["barrage 3", garde.posts[-1].pos - garde.posts[-1].dir * 40.0 + garde.posts[-1].r * 12.0, 0.0, 0.0], ["ville", dep, dep_yaw, 0.0], ["rocade", Vector3(rc[0].x, 0, rc[0].y), atan2(-rc[1].x, -rc[1].y), 0.0], ["horloge", places_at("حديقة الساعة"), 0.0, 0.0], ["avenue roulant", dep, dep_yaw, 13.0], ["rocade roulant", Vector3(rc[0].x, 0, rc[0].y), atan2(-rc[1].x, -rc[1].y), 20.0]]
	var dpo := OS.get_environment("DZ_POS").split_floats(",", false); if dpo.size() == 2 and Carte.VILLE == 1: var za := K.nearest(Vector2(dpo[0], dpo[1]), []); var zn := Vector2(-za[6].y, za[6].x) * (K.half(za[0]) + 4.0); Q = [["point", Vector3(za[3].x + zn.x, K.prof(za[0], 0.0), za[3].y + zn.y), 0.0, 0.0]]
	var duree := float(OS.get_environment("DZ_DUREE")) if OS.get_environment("DZ_DUREE") != "" else 75.0
	var lieu := OS.get_environment("DZ_LIEU"); if lieu != "": Q = Q.filter(func(q): return q[0] == lieu)
	for q in Q:
		place_bike(q[1], q[2]); life.view = Vector3.ZERO; life.populate(bike.position); for i in life.cars.size(): life.cars[i].id = i
		var S := {}; var et := 0; var hp := 0; life.journal.clear(); var hg := 0; var n := 0; var vs := 0.0; var vn := 0; var stuck := {}; var worst := {}; var pos: Vector3 = bike.position; var types := {}; var paires := {}
		for f in int(duree / d):
			tm += d
			if q[3] > 0.0:      # suit la rue a vitesse constante
				if life.pe.is_empty(): life._player_edge(pos)
				var w: Array = life._along(q[3] * d); if not w.is_empty(): pos = _sur(w[0], w[1], w[2]); life.pe = [w[0], w[1], w[2]]
			life.view = life.pfw; life.tick(d, tm, pos, q[3])
			if duree > 100.0 and f % 1800 == 1799: print("STAT    a ", int(f * d), " s : ", life.cars.filter(func(c): return c.e >= 0 and c.v < 0.3).size(), " a l'arret, ", life.cars.filter(func(c): return c.e >= 0 and c.arr > 25.0).size(), " depuis plus de 25 s, moyenne ", snappedf(vs / maxf(1, vn) * 3.6, 0.1), " km/h")
			if f % 6 != 0: continue
			n += 1; var B := []
			for c in life.cars:
				if c.e < 0: continue
				if not K.ys.is_empty() and c.s < c.stop and absf(c.pos.y - K.prof(c.e, K.elen[c.e] - c.s - c.a0 if c.rev else c.s + c.a0)) > 1.6: et += 1; if et < 4: print("STAT    etage ", c.kind, " rue ", c.e, " s=", snappedf(c.s, 1), " y=", snappedf(c.pos.y, 0.1), " attendu ", snappedf(K.prof(c.e, K.elen[c.e] - c.s - c.a0 if c.rev else c.s + c.a0), 0.1))
				vs += c.v; vn += 1; B.append([c, _box(c.pos, c.dir, c.hl - 0.08, c.hw - 0.05)]); stuck[c.id] = stuck.get(c.id, 0) + 1 if c.v < 0.2 else 0
				if stuck[c.id] == 250: S[c.id] = [c.kind, K.etype(c.e), snappedf(c.s, 1), snappedf(c.stop, 1), snappedf(c.gap, 0.1), c.lit, c.hn == c.node, snappedf(c.jw, 1), snappedf(c.wait, 1), c.node, "->", c.ne, c.nl, "gene", "-" if c.why == null else str([c.why.kind, c.why.e, c.why.ln, snappedf(c.why.s, 1), snappedf(c.why.stop, 1), snappedf(c.why.v, 0.1), c.why.hn, c.why.ne, snappedf(c.why.jw, 1), snappedf(c.why.gap, 0.1)])]
			for i in B.size():
				for j in range(i + 1, B.size()):
					if B[i][0].pos.distance_squared_to(B[j][0].pos) < 200.0 and absf(B[i][0].pos.y - B[j][0].pos.y) < 1.8 and _hit(B[i][1], B[j][1]):
						hp += 1; var x = B[i][0]; var y = B[j][0]; var pr := _prof(B[i][1], B[j][1]); var kp := "%d-%d" % [x.id, y.id]; var dp: Array = paires.get(kp, [0, 0.0, []]); dp[0] += 1
						if pr > dp[1]: dp[1] = pr; dp[2] = [x.kind, y.kind, "rue", x.e, y.e, "s", snappedf(x.s, 0.1), snappedf(y.s, 0.1), "stop", snappedf(x.stop, 0.1), snappedf(y.stop, 0.1), "v", snappedf(x.v, 0.1), snappedf(y.v, 0.1), "noeud", x.node, y.node, "pris", x.hn, y.hn]
						paires[kp] = dp; var al: float = x.dir.dot(y.dir); var k := ("meme sens" if al > 0.8 else "face" if al < -0.8 else "croisement") + (" meme rue" if x.e == y.e else "") + (" bus" if x.big or y.big else ""); types[k] = types.get(k, 0) + 1
						if not worst.has(k): worst[k] = [x.kind, y.kind, x.e, y.e, x.ln, y.ln, snappedf(x.s, 0.1), snappedf(y.s, 0.1), snappedf(x.stop, 0.1), snappedf(y.stop, 0.1), snappedf(x.lat + x.yo, 0.1), snappedf(y.lat + y.yo, 0.1), snappedf(x.v, 0.1), snappedf(y.v, 0.1), x.hn, y.hn, snappedf(K.wide(x.e), 0.1), "age", life._fr - x.t0, life._fr - y.t0, "chg", life._fr - x.t1, life._fr - y.t1, "entree", life._fr - x.t2, life._fr - y.t2, "gap", snappedf(x.gap, 0.1), snappedf(y.gap, 0.1), x.gho, y.gho, x.stun, y.stun]
			for t in city.near_tiles(pos, 200.0):
				for g in life._tile_parks(t):
					var gb := _box(g[0].origin, -g[0].basis.z, 2.1, 0.84)
					for b in B: if b[0].pos.distance_squared_to(g[0].origin) < 90.0 and _hit(b[1], gb): hg += 1; break
		print("STAT ", q[0], " : ", life.cars.filter(func(c): return c.e >= 0).size(), " vehicules, vitesse moyenne ", snappedf(vs / maxf(1, vn) * 3.6, 0.1), " km/h, paires qui se touchent a un instant ", snappedf(hp / float(n), 0.01), " ", types, " voitures garees touchees ", snappedf(hg / float(n), 0.01), " bloques > 25 s : ", S.size(), " mauvais etage : ", snappedf(et / float(n), 0.01))
		var pk := paires.values(); pk.sort_custom(func(m, z): return m[0] * m[1] > z[0] * z[1]); var gr := pk.filter(func(m): return m[1] > 0.35 and m[0] > 15).size(); print("STAT ", q[0], " imbriquees plus de 1,5 s et 0,35 m : ", gr)
		for m in pk.slice(0, 4): print("STAT    paire ", snappedf(m[0] * 0.1, 0.1), " s, profondeur ", snappedf(m[1], 0.01), " m ", m[2])
		for j in life.journal.slice(0, 40): if j.gene != "" or j.gap > 6.0: print("STAT    journal ", j)
		for k in worst: print("STAT    ", k, " ", worst[k])
		for k in S.keys().slice(0, 5): print("STAT    bloque ", S[k])
		if OS.get_environment("DZ_ETAT") != "":
			for c in life.cars: if c.e >= 0 and c.pos.distance_to(pos) < float(OS.get_environment("DZ_ETAT")): print("STAT    etat #%d %s rue %d%s v%d s=%.1f/%.1f/%.1f v=%.1f %s gap=%.1f jw=%.0f att=%.0f hn=%d h2=%d noeud %d -> %d v%d pos %.0f,%.0f %s" % [c.id, c.kind, c.e, "*" if K.rond(c.e, c.rev) else "", c.ln, c.s, c.stop, c.arc[-1], c.v, life.GENRE[c.mot], c.gap, c.jw, c.arr, c.hn, c.h2, c.node, c.ne, c.nl, c.pos.x, c.pos.z, "" if c.why == null else "<- #%d" % c.why.id])
	get_tree().quit()
## mesures : performances de la moto, densite du trafic, passages d'urgence
func _stat() -> void:
	set_process(false); await get_tree().process_frame; hud.mode = "play"; target = null; var d := 1.0 / 60.0
	var a := K.rocade(1500.0, 7.7); var P := Vector3(a[0].x, 0, a[0].y); var Y := atan2(-a[1].x, -a[1].y)
	for w in 2:
		meteo.choisit(2 if w == 1 else 0, true); apply_time(); bike.wet = float(w == 1); bike.libre = true; place_bike(P, Y); for c in life.cars: c.e = -1; c.pos = Vector3(0, -500, 0); c.fix = true
		var tt := 0.0; var t50 := 0.0; var t100 := 0.0; var q := bike.position; var zmin := 0.0; var zmax := 0.0
		while tt < 22.0: bike.in_gas = 1.0; bike.tick(d); tt += d; zmin = minf(zmin, bike.zf); t50 = tt if t50 == 0.0 and bike.v > 13.89 else t50; t100 = tt if t100 == 0.0 and bike.v > 27.78 else t100
		var vm := bike.v; place_bike(P, Y); bike.v = 27.78; q = bike.position; tt = 0.0; bike.in_gas = 0.0; var sk := 0.0
		while bike.v > 0.05 and tt < 15.0: bike.in_brake = 1.0; bike.tick(d); tt += d; zmax = maxf(zmax, bike.zf); sk = maxf(sk, bike.skid_r)
		print("STAT ", "pluie" if rain else "sec", " 0-50=", snappedf(t50, 0.1), "s 0-100=", snappedf(t100, 0.1), "s max=", snappedf(vm * 3.6, 1), "km/h freinage 100-0=", snappedf(q.distance_to(bike.position), 0.1), "m plongee=", snappedf(zmax * 100, 0.1), "cm blocage ar=", snappedf(sk, 0.01), " cabre=", snappedf(zmin * 100, 0.1)); bike.in_brake = 0.0
		for vv in [7.0, 14.0, 25.0]:
			place_bike(P, Y); bike.v = vv; var y0 := bike.yaw; var ms := 0.0; bike.slope = 0.0; tt = 0.0; var ml := 0.0; var fl := false
			while tt < 2.0: bike.in_steer = 1.0; bike.in_gas = 1.0 if bike.v < vv else 0.0; bike.tick(d); tt += d; ms = maxf(ms, absf(bike.slip)); ml = maxf(ml, absf(bike.lean)); if bike.fall > 0.0: fl = true; break
			var r1 := absf(bike.yaw - y0) / maxf(tt, 0.1); print("STAT   virage a ", vv * 3.6, " km/h : rayon=", snappedf(vv / maxf(r1, 0.01), 0.1), " angle max=", snappedf(rad_to_deg(ml), 1), " derive=", snappedf(rad_to_deg(ms), 0.1), " chute=", fl); bike.in_steer = 0.0; bike.in_gas = 0.0
		place_bike(P, Y); bike.v = 22.0; tt = 0.0; var ms2 := 0.0; var f2 := false
		while tt < 1.8: bike.in_steer = 1.0; bike.in_brake = 1.0; bike.tick(d); tt += d; ms2 = maxf(ms2, absf(bike.slip)); if bike.fall > 0.0: f2 = true; break
		print("STAT   freinage a fond en virage : derive=", snappedf(rad_to_deg(ms2), 1), " chute=", f2); bike.in_steer = 0.0; bike.in_brake = 0.0
	meteo.choisit(0, true); apply_time(); bike.libre = false
	life.free(); life = Life.new(); add_child(life); life.setup(city); bike.life = life
	for q in [["depart", -46.0, 9.0], ["rocade", 1500.0, 22.0], ["avenue", 0.0, 10.0]]:
		if q[0] == "depart": place_bike(dep, dep_yaw)
		elif q[0] == "rocade": place_bike(P, Y)
		else: place_bike(places_at("ديدوش مراد"), 0.0); var e := K.nearest(Vector2(bike.position.x, bike.position.z), [2]); place_bike(Vector3(e[3].x, 0, e[3].y), atan2(-e[6].x, -e[6].y))
		life.view = bike.fwd(); var n1 := 0.0; var n2 := 0.0; var tot := 0.0; var ur := 0; var vm := 0.0; var k := 0; var us := 0; var jam := 0; var ch := {}; var ov := 0; var t0 := Time.get_ticks_usec(); var tk := 0
		for i in 2400:
			if q[0] != "avenue":
				var s: float = q[1] + i * d * q[2]; var u := K.rocade(s, 7.7); bike.position = Vector3(u[0].x, 0, u[0].y); bike.yaw = atan2(-u[1].x, -u[1].y); bike.v = q[2]; life.view = bike.fwd()
			t += d; var t1 := Time.get_ticks_usec(); life.pfw = bike.fwd(); life.tick(d, t, bike.position, q[2]); tk += Time.get_ticks_usec() - t1
			if q[0] == "depart" and i % 240 == 0:
				var L := []; for c in life.cars: if c.e >= 0: var dd: Vector3 = c.pos - bike.position; var f := dd.dot(bike.fwd()); if f > -20.0 and f < 250.0 and dd.cross(bike.fwd()).length() < 32.0: L.append("%d/%d v%d%s" % [f, dd.dot(bike.fwd().cross(Vector3.UP)), c.v, "" if c.dir.dot(bike.fwd()) > 0.0 else "<"])
				L.sort(); print("STAT   depart t=", i / 60, "s rue=", pe_txt(), " ", " | ".join(L))
			if i % 30 == 0 and i > 200:
				k += 1; var sir := false
				for c in life.cars:
					if c.e < 0: continue
					var dd: Vector3 = c.pos - bike.position; var f := dd.dot(bike.fwd()); var r := dd.cross(bike.fwd()).length(); if dd.length() < 300.0: tot += 1.0; vm += c.v
					if f > 0.0 and f < 150.0 and r < 14.0: n1 += 1.0 if c.dir.dot(bike.fwd()) > 0.0 else 0.0
					if f > 0.0 and f < 150.0 and r < 32.0: n2 += 1.0
					if c.sir and dd.length() < 150.0: sir = true
					for o in life.cars: if not is_same(o, c) and o.e >= 0 and o.pos.distance_to(c.pos) < 1.9: ov += 1
				if sir: us += 1
		print("STAT trafic ", q[0], " devant 150 m meme sens=", snappedf(n1 / k, 0.1), " deux sens=", snappedf(n2 / k, 0.1), " dans 300 m=", snappedf(tot / k, 0.1), " vitesse moy=", snappedf(vm / maxf(tot, 1.0) * 3.6, 1), "km/h  urgences visibles=", int(100.0 * us / k), "% chevauchements=", ov, " calcul=", snappedf(tk / 2400.0 / 1000.0, 0.01), " ms/image")
	get_tree().quit()

func _audit(n: Node, acc: Dictionary, path := "") -> void:
	var cnt := 0; var inst := 1; var m: Mesh = null
	if n is MultiMeshInstance3D: m = n.multimesh.mesh; inst = n.multimesh.visible_instance_count if n.multimesh.visible_instance_count >= 0 else n.multimesh.instance_count
	elif n is MeshInstance3D: m = n.mesh
	if m:
		for i in m.get_surface_count():
			var a := m.surface_get_arrays(i); cnt += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] != null and a[Mesh.ARRAY_INDEX].size() > 0 else a[Mesh.ARRAY_VERTEX].size()) / 3
		var k := "%s|%d tri|ombre %d|far=%d" % [path.get_slice("/", 1), cnt, n.cast_shadow, int(n.visibility_range_end)]
		acc[k] = acc.get(k, Vector3i.ZERO) + Vector3i(cnt * inst, 1, inst)
	for c in n.get_children(): _audit(c, acc, path + "/" + c.name)
