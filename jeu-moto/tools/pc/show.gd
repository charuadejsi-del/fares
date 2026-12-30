extends Node3D
# planche de controle des vehicules (non exportee)
func _ready() -> void:
	var out := OS.get_environment("DZ_OUT"); var lod := int(OS.get_environment("DZ_LOD")); var nm := OS.get_environment("DZ_VEH").split(" ")
	var we := WorldEnvironment.new(); var e := Environment.new(); we.environment = e; add_child(we)
	e.background_mode = Environment.BG_SKY; e.sky = Sky.new(); var pm := PanoramaSkyMaterial.new(); pm.panorama = load("res://assets/sky_sunset.png"); e.sky.sky_material = pm
	e.tonemap_mode = Environment.TONE_MAPPER_AGX; e.tonemap_exposure = 1.1; e.ssao_enabled = true; e.ssr_enabled = true; e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.sky_rotation = Vector3(0, 1.2, 0)
	var s := DirectionalLight3D.new(); s.rotation = Vector3(-0.6, 0.7, 0); s.light_energy = 1.8; s.light_color = Color(1, 0.9, 0.76); s.shadow_enabled = true; s.light_angular_distance = 0.6; add_child(s)
	var g := MeshInstance3D.new(); var pl := PlaneMesh.new(); pl.size = Vector2(200, 200); g.mesh = pl; var gm := StandardMaterial3D.new(); gm.albedo_texture = load("res://assets/asphalt.png"); gm.normal_enabled = true; gm.normal_texture = load("res://assets/asphalt_n.png"); gm.uv1_scale = Vector3(60, 60, 60); gm.roughness = 0.9; g.material_override = gm; add_child(g)
	var cols := [Color(0.72, 0.72, 0.70), Color(0.05, 0.09, 0.2), Color(0.30, 0.02, 0.02), Color(0.03, 0.03, 0.035), Color(0.35, 0.36, 0.38)]
	var cam := Camera3D.new(); add_child(cam); cam.fov = 38; var i := 0
	for v in nm:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = Veh.mesh(v, lod); mm.instance_count = 1
		var c: Color = cols[i % cols.size()]; mm.set_instance_transform(0, Transform3D.IDENTITY); mm.set_instance_custom_data(0, Color(0.4, c.r, c.g, c.b))
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.position = Vector3(i * 40.0, 0, 0); add_child(mi); i += 1
	i = 0
	for v in nm:
		var L: float = Veh.INFO[v].L; var k := 0
		for a in [0.55, PI - 0.6]:
			var p := Vector3(i * 40.0, L * 0.13, 0); cam.position = p + Vector3(sin(a), 0.22, -cos(a)) * L * 1.12; cam.look_at(p); g.position = Vector3(p.x, 0, 0)
			for f in 5: await get_tree().process_frame
			await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg(out + "/%s_%d_%d.jpg" % [v, lod, k], 0.92); k += 1
		i += 1
	get_tree().quit()
