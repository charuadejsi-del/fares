class_name TempsLeger
extends Temps
## Telephone et site : la meme horloge que sur ordinateur, avec les lumieres du rendu leger. Le ciel se fond par des uniformes globaux, sans recalculer
## son eclairage a chaque image ; cet eclairage est refait par petites etapes, quand la lumiere a vraiment change.
var wr := Vector4(-9, 0, 0, 0); var refait := 0.0; var n_av := -9.0; var h_av := -9.0
func _soleil() -> void:
	var s: DirectionalLight3D = g.sun; var nu: float = g.meteo.C
	if el > -1.5:
		var k := clampf(el, 0.0, 60.0); s.rotation = Vector3(-deg_to_rad(maxf(el, 15.0)), azimut(h), 0)      # ombres jamais plus longues que quatre fois l'objet : elles coutent cher ici
		s.light_color = Color(1.0, 0.55, 0.32).lerp(Color(1.0, 0.85, 0.68), smoothstep(1.0, 14.0, k)).lerp(Color(1.0, 0.92, 0.78), smoothstep(14.0, 34.0, k)); s.light_energy = smoothstep(-1.2, 7.0, el) * 1.62 * lerpf(1.0, 0.22, nu)
	else: s.rotation = Vector3(-0.8, -0.6, 0); s.light_color = Color(0.55, 0.66, 1.0); s.light_energy = 0.36 * smoothstep(-1.5, -8.0, el)
	s.shadow_opacity = 0.96; s.light_specular = 0.06; RenderingServer.global_shader_parameter_set("sun_dir", s.global_transform.basis.z if s.is_inside_tree() else s.transform.basis.z)
func _ciel() -> void:
	var e: Environment = g.env; var nu: float = g.meteo.C; var wn := smoothstep(-2.5, -14.0, el); var wd := smoothstep(11.0, 27.0, el); w = Vector3(wd, maxf(0.0, 1.0 - wd - wn), wn); var nj := nu * (1.0 - w.z)
	if sm == null or e.sky == null or e.sky.sky_material != sm:
		sm = ShaderMaterial.new(); sm.shader = load("res://shaders/sky_leger.gdshader"); for q in [["jour", "sky_day"], ["soir", "sky_sunset"], ["nuit_", "sky_night"], ["couvert", "sky_rain"]]: sm.set_shader_parameter(q[0], City.tx(q[1]))
		var sk := Sky.new(); sk.sky_material = sm; sk.process_mode = Sky.PROCESS_MODE_INCREMENTAL; sk.radiance_size = Sky.RADIANCE_SIZE_128; e.sky = sk; wr = Vector4(w.x, w.y, w.z, nu)
	var az := azimut(h) if el > -20.0 and h > 2.0 and h < 23.0 else 0.0; var fo := lerpf(0.10, 1.0, smoothstep(-13.0, 4.0, el)); var z := Vector4(w.x, w.y, w.z, nu)
	RenderingServer.global_shader_parameter_set("ciel_w", z); RenderingServer.global_shader_parameter_set("ciel_s", Vector4(az / TAU, el, fo, _m(1.0, lerpf(0.35, 0.85, smoothstep(-6.0, 10.0, el)), 0.10)))
	var t := Time.get_ticks_msec() * 0.001; if (z - wr).length() > 0.14 and t - refait > 12.0 or (z - wr).length() > 0.5: refait = t; wr = z; sm.set_shader_parameter("maj", fposmod(t, 1000.0))
	e.sky_rotation = Vector3.ZERO; e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.ambient_light_sky_contribution = _m(0.55, 0.80, 0.0); var a := _mc(Color(0.74, 0.74, 0.75), Color(0.74, 0.74, 0.75), Color(0.30, 0.38, 0.62)); a.a = 1.0; e.ambient_light_color = a
	e.ambient_light_energy = lerpf(_m(1.18, lerpf(0.70, 1.0, smoothstep(-8.0, 6.0, el)), 1.1), _m(0.8, 0.6, 1.1), nj); e.tonemap_exposure = _m(0.92, 1.05, 1.25); e.background_energy_multiplier = 1.0
	var f := _mc(Color(0.74, 0.80, 0.86), Color(0.86, 0.74, 0.70) * lerpf(0.30, 1.0, smoothstep(-7.0, 4.0, el)), Color(0.07, 0.09, 0.15)); f = f.lerp(_mc(Color(0.60, 0.63, 0.66), Color(0.52, 0.47, 0.47) * lerpf(0.35, 1.0, smoothstep(-6.0, 6.0, el)), Color(0.07, 0.09, 0.15)), nj); f.a = 1.0
	e.fog_light_color = f; e.fog_density = lerpf(_m(0.0005, 0.0006, 0.0022), _m(0.0042, 0.0042, 0.0045), nu)
	g.night = maxf(smoothstep(4.0, -6.0, el), 0.3 * nj); g.rain_mesh.visible = g.meteo.I > 0.01
	if absf(g.night - n_av) > 0.015 or absf(g.meteo.H - h_av) > 0.03: n_av = g.night; h_av = g.meteo.H; g.city.set_time(g.night, g.meteo.H); g.life.set_night(g.night); Agent.nuit(g.night); g.bike.set_light(g.night)
func applique(neuf: bool) -> void:
	el = hauteur(h); if neuf: n_av = -9.0
	_soleil(); _ciel(); if neuf: g.meteo._envoie()
