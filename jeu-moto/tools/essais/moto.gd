extends SceneTree
# mesures de conduite : vitesse de pointe, freinage, rayon de braquage
func _init() -> void: _go()
func _go() -> void:
	var g = load("res://main.tscn").instantiate(); root.add_child(g); await process_frame; g.set_process(false); var b: Bike = g.bike; var D := 1.0 / 60.0; b.libre = true
	for m in Bike.ORDRE:
		if not Bike.dispo(m): continue
		b.build(m); b.usure = 0.35 if m == "cuxi" else 0.0; var p0: Vector3 = g.dep; var plat := func(): b.position = p0; b.slope = 0.0
		b.reset_to(p0, 0.0); b.in_steer = 0.0; b.in_brake = 0.0; b.in_gas = 1.0; var t60 := -1.0
		for i in 60 * 70:
			b.tick(D); plat.call(); if t60 < 0.0 and b.v > 16.67: t60 = i * D
		var vm := b.v * 3.6; b.v = 60.0 / 3.6; b.in_gas = 0.0; b.in_brake = 1.0; var d := 0.0; var amax := 0.0; var glisse := 0.0
		while b.v > 0.05: d += b.v * D; b.tick(D); plat.call(); amax = minf(amax, b.acc); glisse = maxf(glisse, maxf(b.skid_r, b.skid_f))
		var R := []
		for v in [25.0, 40.0, 60.0]:
			b.reset_to(p0, 0.0); b.in_brake = 0.0; b.in_gas = 0.0; b.in_steer = 1.0
			for i in 150: b.v = v / 3.6; b.tick(D); plat.call()
			R.append(snappedf(v / 3.6 / maxf(0.001, absf(b.lat / maxf(1.0, b.v))), 0.1))
		print("MOTO ", m, " pointe ", int(round(vm)), " km/h, 0-60 en ", snappedf(t60, 0.1), " s, freinage 60-0 ", snappedf(d, 0.1), " m (", snappedf(amax, 0.1), " m/s2, blocage ", snappedf(glisse, 0.01), "), rayon a 25/40/60 km/h ", R, " m")
	quit()
