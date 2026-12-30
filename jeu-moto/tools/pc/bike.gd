extends Node3D
# planche de controle du scooter (non exportee)
func _ready() -> void:
	var out := OS.get_environment("DZ_OUT")
	var we := WorldEnvironment.new(); var e := Environment.new(); we.environment = e; add_child(we)
	e.background_mode = Environment.BG_SKY; e.sky = Sky.new(); var pm := PanoramaSkyMaterial.new(); pm.panorama = load("res://assets/sky_day.png"); e.sky.sky_material = pm
	e.tonemap_mode = Environment.TONE_MAPPER_AGX; e.tonemap_exposure = 1.1; e.ssao_enabled = true; e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	var s := DirectionalLight3D.new(); s.rotation = Vector3(-0.7, 0.6, 0); s.light_energy = 1.8; s.light_color = Color(1, 0.93, 0.82); s.shadow_enabled = true; s.directional_shadow_max_distance = 20; add_child(s)
	var g := MeshInstance3D.new(); var pl := PlaneMesh.new(); pl.size = Vector2(60, 60); g.mesh = pl; var gm := StandardMaterial3D.new(); gm.albedo_texture = load("res://assets/asphalt.png"); gm.uv1_scale = Vector3(20, 20, 20); gm.roughness = 0.9; g.material_override = gm; add_child(g)
	var b := Bike.new(); var mk := OS.get_environment("DZ_MOTO"); b.chaussure = "nike" if mk == "s1000" else "tn"; b.build(mk if mk != "" else "tmax"); add_child(b); var cam := Camera3D.new(); add_child(cam); cam.fov = 36; get_viewport().msaa_3d = Viewport.MSAA_4X
	if OS.get_environment("DZ_NORIDER") != "": b.rider.visible = false
	b.steer = float(OS.get_environment("DZ_STEER")); b.v = float(OS.get_environment("DZ_V")); b.lean = float(OS.get_environment("DZ_LEAN")); b._visual(0.016)
	var k := 0
	for v in [Vector3(0, 1.3, 4.3), Vector3(3.6, 1.1, 1.6), Vector3(-3.4, 1.0, -2.0), Vector3(-3.9, 0.9, 0.0), Vector3(1.4, 2.0, 2.0), Vector3(0, 1.1, -3.9)]:
		var foc := Vector3(0, 0.78, 0) if k != 4 else Vector3(0, 1.05, -0.35); cam.position = v; cam.look_at(foc)
		for f in 4: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg(out + "/%s_%d.jpg" % [b.modele, k], 0.92); k += 1
	get_tree().quit()
