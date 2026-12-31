class_name Rival
extends Node3D
## Adversaire de la cour fermee : une vraie moto du jeu, meme physique que le joueur, conduite par poursuite de trajectoire.
var b: Bike; var h: Node; var k := 0; var va := false; var niv := 0.8; var bloc := 0.0
func prepare(H: Node, _q: String, m: String, n: float) -> void:
	h = H; niv = n; b = Bike.new(); b.city = H.city; b.life = H.game.life; b.sans_fx = true; add_child(b); b.build(m if Bike.dispo(m) else "cuxi"); b.deg.actif = false; var T := Centre.trace(); place(T[0], (T[1] - T[0]).normalized())
	b.set_light(H.game.night)
func place(p: Vector2, d: Vector2) -> void: b.reset_to(Vector3(p.x, 0, p.y), atan2(-d.x, -d.y)); k = 0; va = false
func tick(dt: float) -> void:
	var T := Centre.trace(); var n := T.size(); var p := Vector2(b.position.x, b.position.z)
	for j in range(1, 7): if p.distance_to(T[(k + j) % n]) < 6.5: k += j; break
	b.in_wheelie = false
	if not va: b.in_gas = 0.0; b.in_steer = 0.0; b.in_brake = 1.0 if absf(b.v) > 0.3 else 0.0
	else:
		var L := 5.0 + absf(b.v) * 0.45; var a := p; var j := 1; var s := 0.0
		while s < L and j < 30: var q := T[(k + j) % n]; s += a.distance_to(q); a = q; j += 1
		var to := a - p; var ang := wrapf(atan2(-to.x, -to.y) - b.yaw, -PI, PI); b.in_steer = clampf(-ang * 2.4, -1.0, 1.0)
		if b.v > 5.0: b.in_steer = clampf(atan(2.0 * b.v * b.v * sin(-ang) / maxf(to.length(), 4.0) / 11.0) / deg_to_rad(lerpf(13.0, 43.0, smoothstep(2.0, 14.0, b.v))), -1.0, 1.0)
		var vm := 40.0; s = 0.0
		for z in range(1, 26):
			var x := T[(k + z - 1) % n]; var y := T[(k + z) % n]; var w := T[(k + z + 1) % n]; s += x.distance_to(y); var an := absf((y - x).angle_to(w - y)); var R := y.distance_to(w) / maxf(an, 0.01); vm = minf(vm, sqrt(minf(R, 400.0) * 6.2 * niv * niv + 2.0 * 5.5 * niv * maxf(0.0, s - 3.0)))
		b.in_gas = 1.0 if b.v < vm - 0.4 else 0.0; b.in_brake = 1.0 if b.v > vm + 0.8 else 0.0
		bloc = bloc + dt if absf(b.v) < 1.0 else 0.0
		if bloc > 3.0: bloc = 0.0; var q := T[k % n]; var d := (T[(k + 1) % n] - q).normalized(); b.reset_to(Vector3(q.x, 0, q.y), atan2(-d.x, -d.y))
	var m := ceili(dt / 0.0167)
	for i in m: b.tick(dt / m)
	b.update_tail(h.game.night)
