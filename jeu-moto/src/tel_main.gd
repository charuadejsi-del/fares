class_name TelMain
extends Node3D
## Le telephone dans la main du pilote : il le sort de la poche, le regarde pendant que l'ecran est ouvert, puis le range.
var bike: Bike; var obj: MeshInstance3D; var ecran: StandardMaterial3D; var lum: OmniLight3D; var k := 0.0
func setup(b: Bike) -> void:
	bike = b; top_level = true; obj = MeshInstance3D.new(); obj.top_level = true; var g := Geo.new(); var c := StandardMaterial3D.new(); c.albedo_color = Color(0.05, 0.05, 0.06); c.metallic = 0.6; c.roughness = 0.25
	ecran = StandardMaterial3D.new(); ecran.albedo_color = Color.BLACK; ecran.emission_enabled = true; ecran.emission_texture = load("res://assets/cover.jpg"); ecran.emission_energy_multiplier = 1.1; ecran.uv1_scale = Vector3(0.28, 1.0, 1.0); ecran.uv1_offset = Vector3(0.46, 0.0, 0.0); ecran.roughness = 0.08
	g.box(c, Vector3.ZERO, Vector3(0.074, 0.152, 0.0085), Color.WHITE, 1.0, 0.0, true); g.quad(ecran, Vector3(-0.034, -0.072, 0.0045), Vector3(0.034, -0.072, 0.0045), Vector3(0.034, 0.072, 0.0045), Vector3(-0.034, 0.072, 0.0045)); obj.mesh = g.mesh(); obj.visible = false; add_child(obj)
	lum = OmniLight3D.new(); lum.omni_range = 0.9; lum.light_energy = 0.0; lum.light_color = Color(0.72, 0.82, 1.0); lum.shadow_enabled = false; lum.visible = false; add_child(lum)
## on : ecran ouvert ; vrai tant que la main est occupee
func tick(dt: float, on: bool) -> void:
	if on and k <= 0.0 and (bike.main.get("w", 0.0) > 0.0 or bike.fall > 0.0): return      # la main tient deja autre chose
	if not on and k <= 0.0: return
	k = move_toward(k, 1.0 if on else 0.0, dt * (1.15 if on else 1.7)); var h: Vector3 = bike.D.hip; var a: float = bike.D.tilt + 0.10; var po := h + Vector3(0.16, 0.02, -0.06); var de := h + Vector3(0.10, 0.37 * cos(a), -0.37 * sin(a) - 0.43); var u := smoothstep(0.42, 1.0, k)
	# poche du pantalon, puis devant la poitrine, paume vers le visage
	bike.main = {k = 1, p = po.lerp(de, u) + Vector3(0.10, 0.0, -0.04) * sin(u * PI), fx = Vector3(0.1, -0.9, -0.3).lerp(Vector3(-0.70, 0.48, -0.52), u).normalized(), fy = Vector3(-0.9, -0.1, 0.2).lerp(Vector3(-0.15, 0.55, 0.82), u).normalized(), serre = lerpf(0.55, 0.34, u), w = smoothstep(0.0, 0.42, k)}
	bike.bas = move_toward(bike.bas, 1.0 if on and k > 0.5 else 0.0, dt * 2.6); obj.visible = k > 0.40
	if obj.visible:
		var r: Rider = bike.rider; var W := Papiers._main(r, "R "); var H := r.sk.global_transform * r.gp[r.bi("Head")].origin; var n := (H - W.origin).normalized(); var up := (Vector3.UP - n * n.y).normalized(); var o := W.origin + n * 0.030 + up * 0.055; obj.global_transform = Transform3D(Basis(up.cross(n), up, n), o); lum.visible = bike.nuit > 0.3 and u > 0.6; lum.global_position = o + n * 0.10; lum.light_energy = 0.5 * u
	else: lum.visible = false
	if k <= 0.0: bike.main = {}; obj.visible = false; bike.bas = 0.0
