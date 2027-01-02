class_name Temps
extends RefCounted
## PC : l'heure avance sans a-coup. Une journee de jeu dure 48 minutes ; soleil, ombres, ciel, brume, lampadaires, feux et affluence suivent la meme horloge.
## main.time_i (0 jour, 1 soleil bas, 2 nuit) en decoule ; l'ecrire ailleurs regle l'horloge sur l'heure correspondante.
const JOURNEE := 2880.0; const LEVER := 6.5; const COUCHER := 19.0; const REP := [10.5, 18.4, 21.75]
## heures de pointe d'une ville algerienne : 8 h, midi, 16 h 30. Entre elles la rue reste aussi pleine qu'avant (0,85 x 140 = 119 voitures sur ordinateur)
const AFFLUENCE := [[0.0, 0.32], [3.0, 0.21], [5.5, 0.34], [7.0, 0.84], [7.75, 1.0], [8.75, 1.0], [9.5, 0.85], [11.5, 0.86], [12.0, 1.0], [12.9, 1.0], [13.6, 0.85], [15.9, 0.87], [16.5, 1.0], [17.6, 1.0], [18.6, 0.88], [20.0, 0.74], [22.0, 0.52], [24.0, 0.32]]
const PIETONS := [[0.0, 0.16], [3.0, 0.06], [5.5, 0.18], [7.0, 0.70], [9.0, 0.95], [12.0, 1.0], [14.0, 0.80], [17.0, 1.0], [19.5, 0.95], [21.5, 0.60], [24.0, 0.16]]
var g: Node; var h := 10.0; var vers := -1.0; var vit := 0.0; var el := 40.0; var ciel_t := 9.0; var sm: ShaderMaterial; var minuit := 0; var marche := true; var w := Vector3(1, 0, 0)
static var ecrit := true      # faux pendant que l'horloge met a jour main.time_i elle-meme
func _init(jeu: Node) -> void: g = jeu
static func courbe(T: Array, x: float) -> float:
	for i in T.size() - 1: if x <= T[i + 1][0]: return lerpf(T[i][1], T[i + 1][1], (x - T[i][0]) / (T[i + 1][0] - T[i][0]))
	return T[-1][1]
## hauteur du soleil en degres (negative la nuit) et azimut : est le matin, sud a midi, ouest le soir
static func hauteur(x: float) -> float: return 60.0 * sin(PI * (x - LEVER) / (COUCHER - LEVER)) if x >= LEVER and x <= COUCHER else -34.0 * sin(PI * fposmod(x - COUCHER, 24.0) / (24.0 - COUCHER + LEVER))
static func azimut(x: float) -> float: return lerpf(1.66, -1.66, (x - LEVER) / (COUCHER - LEVER))
func phase() -> int: return 2 if el < -4.0 else 1 if el < 15.0 else 0
func texte() -> String: var m := int(h * 60.0) % 1440; return "%02d:%02d" % [m / 60, m % 60]
func moment() -> String: return "الليل" if h < 5.0 or h >= 20.0 else "الصباح" if h < 11.5 else "منتصف النهار" if h < 14.0 else "العشية" if h < 17.8 else "المغرب"
func regle(x: float) -> void: h = fposmod(x, 24.0); vers = -1.0; el = hauteur(h); ciel_t = 9.0
## une mission demande une autre heure : le temps file sous les yeux du joueur, toujours vers l'avant
func file(x: float) -> void: vers = fposmod(x - h, 24.0); vit = maxf(1.2, vers / 4.5)
func tick(dt: float) -> void:
	var a := h; var d := dt * 24.0 / JOURNEE if marche else 0.0
	if vers >= 0.0: d = minf(vers, vit * dt * clampf(vers / (vit * 0.7), 0.25, 1.0)); vers = vers - d if vers - d > 0.0005 else -1.0
	h += d; if h >= 24.0: h -= 24.0; minuit += 1
	el = hauteur(h); var p := phase(); if p != g.time_i: ecrit = false; g.time_i = p; ecrit = true
	g.life.affluence = courbe(AFFLUENCE, h) * lerpf(1.0, 0.86, g.meteo.I); g.life.passants = courbe(PIETONS, h) * lerpf(1.0, 0.45, g.meteo.I)
	_soleil(); ciel_t += dt; if ciel_t > (0.10 if vers >= 0.0 else 1.0) or a > h: ciel_t = 0.0; _ciel()
## direction et force de la lumiere : le soleil s'eteint sous l'horizon, la lune prend le relais quand il n'eclaire plus
func _soleil() -> void:
	var s: DirectionalLight3D = g.sun; var nu: float = g.meteo.C
	if el > -1.5:
		var k := clampf(el, 0.0, 60.0); s.rotation = Vector3(-deg_to_rad(maxf(el, 2.6)), azimut(h), 0)
		var c := Color(1.0, 0.44, 0.20).lerp(Color(1.0, 0.66, 0.40), smoothstep(0.0, 6.0, k)).lerp(Color(1.0, 0.80, 0.58), smoothstep(5.0, 15.0, k)).lerp(Color(1.0, 0.945, 0.86), smoothstep(14.0, 36.0, k)); s.light_color = c
		s.light_energy = smoothstep(-1.2, 7.0, el) * lerpf(2.7, 2.65, smoothstep(15.0, 40.0, k)) * lerpf(1.0, 0.16, nu) * (1.0 - 0.45 * nuage()); s.shadow_enabled = s.light_energy > 0.02; s.light_specular = 0.0      # un soleil ponctuel sur une laque lisse fait des eclairs qui sautent d'une voiture a l'autre : son reflet doux vient du ciel (sky_temps)
	else: s.rotation = Vector3(-0.8, -0.6, 0); s.light_color = Color(0.60, 0.70, 1.0); s.light_energy = 0.40 * smoothstep(-1.5, -8.0, el); s.shadow_enabled = false; s.light_specular = 0.12
	s.shadow_opacity = 0.96; s.light_angular_distance = (0.5 + 1.6 * nuage()) if g.quality >= 3 else 0.0
	RenderingServer.global_shader_parameter_set("sun_dir", s.global_transform.basis.z if s.is_inside_tree() else s.transform.basis.z)
## un nuage passe devant le soleil de temps en temps : la lumiere baisse et les ombres s'adoucissent quelques secondes
func nuage() -> float: var x := (h + minuit * 24.0) * 60.0; return smoothstep(0.66, 0.88, 0.5 + 0.5 * sin(x * 0.131) * sin(x * 0.047 + 1.7)) * (1.0 - float(g.meteo.C))
func _m(a: float, b: float, c: float) -> float: return a * w.x + b * w.y + c * w.z
func _mc(a: Color, b: Color, c: Color) -> Color: return a * w.x + b * w.y + c * w.z
func _ciel() -> void:
	var e: Environment = g.env; var nu: float = g.meteo.C; var wn := smoothstep(-2.5, -14.0, el); var wd := smoothstep(11.0, 27.0, el); w = Vector3(wd, maxf(0.0, 1.0 - wd - wn), wn); var nj := nu * (1.0 - w.z)
	if sm == null or e.sky == null or e.sky.sky_material != sm:
		sm = ShaderMaterial.new(); sm.shader = load("res://shaders/sky_temps.gdshader"); for q in [["jour", "sky_day"], ["soir", "sky_sunset"], ["nuit_", "sky_night"], ["couvert", "sky_rain"]]: sm.set_shader_parameter(q[0], City.tx(q[1]))
		var sk := Sky.new(); sk.sky_material = sm; sk.process_mode = Sky.PROCESS_MODE_INCREMENTAL; sk.radiance_size = Sky.RADIANCE_SIZE_256; e.sky = sk
	var az := azimut(h) if el > -20.0 and h > 2.0 and h < 23.0 else 0.0; var er := deg_to_rad(el); sm.set_shader_parameter("w", w); sm.set_shader_parameter("nu", nu); sm.set_shader_parameter("az", az / TAU); sm.set_shader_parameter("elev", el)
	sm.set_shader_parameter("sdir", Vector3(sin(az) * cos(er), sin(er), cos(az) * cos(er))); var sc: Color = g.sun.light_color if el > -1.5 else Color(1.0, 0.44, 0.20); sm.set_shader_parameter("scol", Vector3(sc.r, sc.g, sc.b)); sm.set_shader_parameter("disque", (1.0 - smoothstep(0.1, 0.6, nu)) * smoothstep(-3.0, 0.0, el) * 1.9)
	sm.set_shader_parameter("fonce", lerpf(0.10, 1.0, smoothstep(-13.0, 4.0, el))); var ro := smoothstep(9.0, 0.0, el); sm.set_shader_parameter("teinte", Vector3(1.0, 1.0, 1.0).lerp(Vector3(1.06, 0.84, 0.74), ro)); sm.set_shader_parameter("gris", _m(1.0, lerpf(0.35, 0.85, smoothstep(-6.0, 10.0, el)), 0.10))
	sm.set_shader_parameter("amb_sat", _m(0.32, 0.45, 0.55)); sm.set_shader_parameter("amb_gain", _m(1.04, 1.12, 1.45)); sm.set_shader_parameter("ville", w.z * float(g.city.courant)); sm.set_shader_parameter("derive", fposmod(h * 0.006, 1.0)); var t := _mc(Color(1.0, 0.985, 0.96), Color(1.0, 0.97, 0.95), Color(1, 1, 1)); sm.set_shader_parameter("amb_tint", Color(t.r, t.g, t.b))
	e.sky_rotation = Vector3.ZERO; e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.ambient_light_sky_contribution = 1.0; e.ambient_light_energy = 1.0
	e.glow_hdr_threshold = _m(2.6, 2.0, 1.15); e.glow_intensity = _m(0.40, 0.50, 0.65); e.tonemap_exposure = _m(1.0, 1.15, 1.66); e.background_energy_multiplier = _m(1.02, 1.08, 1.0)
	e.adjustment_contrast = _m(1.14, 1.13, 1.05); e.adjustment_saturation = _m(1.12, 1.16, 1.06)
	var f := _mc(Color(0.74, 0.80, 0.86), Color(0.86, 0.74, 0.70) * lerpf(0.30, 1.0, smoothstep(-7.0, 4.0, el)), Color(0.07, 0.09, 0.15)); f = f.lerp(_mc(Color(0.60, 0.63, 0.66), Color(0.52, 0.47, 0.47) * lerpf(0.35, 1.0, smoothstep(-6.0, 6.0, el)), Color(0.07, 0.09, 0.15)), nj); f.a = 1.0
	e.fog_light_color = f; e.fog_density = lerpf(_m(0.00014, 0.00022, 0.0009), 0.0024, nu); e.fog_aerial_perspective = 0.45
	var v := _mc(Color(0.86, 0.90, 0.95), Color(0.98, 0.86, 0.74), Color(0.6, 0.7, 0.9)); v.a = 1.0; e.volumetric_fog_albedo = v; e.volumetric_fog_density = lerpf(_m(0.00025, 0.0010, 0.0016), 0.0035, nu)
	g.night = maxf(smoothstep(4.0, -6.0, el), 0.3 * nj); g.city.set_time(g.night, g.meteo.H); g.life.set_night(g.night); Agent.nuit(g.night); g.bike.set_light(g.night); g.rain_mesh.visible = g.meteo.I > 0.01
func applique(neuf: bool) -> void:
	el = hauteur(h); _soleil(); _ciel(); if neuf: g.meteo._envoie()
