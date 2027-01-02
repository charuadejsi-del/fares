class_name Motard
extends Node3D
## Une autre moto dans la circulation : elle suit un vrai trajet du plan, prend les virages couchee, passe entre les voitures et freine quand il faut.
var h: Node; var g: Node; var b: Bike; var L := PackedVector2Array(); var s := 0.0; var o := 0.0; var v := 0.0; var bout := Vector2.ZERO; var pj := 0.0; var gare := false; var serre := 0.0
var _y := INF; var _l := 0.0; var tit := 0.0; var t := 0.0; var bloc := 0.0; var son: AudioStreamPlayer3D
func prepare(H: Node, m: String, teinte: int) -> void:
	h = H; g = H.game; b = Bike.new(); b.city = H.city; b.life = g.life; b.sans_fx = true; add_child(b); if not Bike.dispo(m) or Auto.AUTOS.has(m): m = "cuxi"
	b.teintes[m] = clampi(teinte, 0, (Bike.MOTOS[m].paints as Array).size() - 1); b.build(m); b.deg.actif = false; b.set_light(g.night); b.visible = false; var no := ["%05d" % (1000 + randi() % 88000), "%d%02d 16" % [randi_range(1, 4), randi_range(8, 26)]]; var k := 0
	for x in b.find_children("*", "Label3D", true, false): if x.text in ["02947", "126 06"]: x.text = no[k % 2]; k += 1      # sa propre immatriculation
	if not g.headless and Gfx.PC: son = AudioStreamPlayer3D.new(); son.stream = Life.loop_wav("mot_%s_1c" % m); son.unit_size = 7.0; son.max_distance = 90.0; son.volume_db = -6.0; b.add_child(son)
func lg() -> float: return maxf(0.0, (L.size() - 1) * 2.0)
func a(x: float) -> Vector2:      # point du trajet a x metres ; au-dela, tout droit dans le sens du bout
	var n := L.size(); if n == 0: return Vector2.ZERO
	if x >= (n - 1) * 2.0: return L[n - 1] + bout * (x - (n - 1) * 2.0)
	var i := clampi(int(x / 2.0), 0, n - 1); return L[i].lerp(L[mini(i + 1, n - 1)], clampf(x / 2.0 - i, 0.0, 1.0))
func sens(x: float) -> Vector2: var d := a(x + 2.0) - a(x - 1.0); return d.normalized() if d.length() > 0.05 else (bout if bout != Vector2.ZERO else Vector2.UP)
func pose_a(x: float, ec: float, y: float) -> void:
	s = x; o = ec; var d := sens(s); var p := a(s) + Vector2(-d.y, d.x) * o; var z := Vector3(p.x, y, p.y); b.reset_to(z, atan2(-d.x, -d.y)); _y = b.yaw; b.visible = true; if son != null and not son.playing: son.play()
## ou en est le joueur sur ce trajet : [metres, ecart]
func projette(p: Vector3) -> Array:
	var q := Vector2(p.x, p.z); var bi := 0; var bd := 1e9; var i0 := maxi(0, int(pj / 2.0) - 12); var i1 := mini(L.size() - 1, int(pj / 2.0) + 45)
	for i in range(i0, i1 + 1): var d := L[i].distance_to(q); if d < bd: bd = d; bi = i
	pj = bi * 2.0; return [pj, bd]
func avance(dt: float, vt: float, veut := 0.0, amax := 4.2) -> void:
	if dt <= 0.0 or L.size() < 2: return
	t += dt; var d0 := sens(s); var d1 := sens(s + 9.0 + v * 0.5); var vx := vt * clampf(1.2 - absf(d0.angle_to(d1)) * 1.05, 0.34, 1.0); var d3 := Vector3(d0.x, 0, d0.y); var r3 := Vector3(-d0.y, 0, d0.x); var cible := veut
	for z in g.life._near(b.position):      # elle double comme un deux-roues : par la gauche d'abord, a droite s'il y a la place, sinon elle attend
		var e: Vector3 = z.pos - b.position; if absf(e.y) > 2.2: continue
		var f := e.dot(d3); var la := e.dot(r3) + o; if f < -z.hl - 1.2 or f > z.hl + 5.0 + v * 1.1: continue
		var w: float = z.hw + 0.72; if cible < la - w or cible > la + w: continue
		var ga := la - w; var dr := la + w; cible = ga if ga > -3.4 or dr > 1.7 else dr
		if absf(o - la) < w - 0.15 and f > 0.0 and bloc < 3.0: vx = minf(vx, maxf(0.0, z.v + (f - z.hl - 1.6) * 0.9))
	bloc = bloc + dt if vx < 0.5 and vt > 3.0 else maxf(0.0, bloc - dt)
	v = move_toward(v, vx, dt * (amax if vx > v else 7.5)); o = move_toward(o, cible, dt * clampf(v * 0.32, 0.0, 2.9)); var p0 := b.position; s += v * dt; var d := sens(s); var p := a(s) + Vector2(-d.y, d.x) * o; var q := Vector3(p.x, p0.y + 0.9, p.y); q.y = g.city.ground_y(q)
	if absf(q.y - p0.y) > 1.6: q.y = lerpf(p0.y, q.y, 1.0 - exp(-dt * 6.0))
	var de := Vector2(q.x - p0.x, q.z - p0.z); if de.length() > 0.02 * maxf(1.0, v * dt) and v > 0.4: _y = atan2(-de.x, -de.y)
	var y0 := b.yaw; b.yaw = lerp_angle(b.yaw, _y, 1.0 - exp(-dt * 9.0)); var tx := -wrapf(b.yaw - y0, -PI, PI) / dt; b.position = q
	_l = lerpf(_l, clampf(atan(tx * v / 12.5), -0.72, 0.72), 1.0 - exp(-dt * 6.5)); tit = maxf(0.0, tit - dt * 0.8); var l0 := b.lean; b.lean = _l + sin(t * 11.0) * 0.24 * tit; b.lean_v = (b.lean - l0) / dt; b.acc = lerpf(b.acc, clampf((vx - v) * 2.0, -7.0, 4.0), 1.0 - exp(-dt * 6.0))
	b.steer = clampf(_l * 1.2, -1.0, 1.0); b.v = v; b.shown = v; b.rpm = 0.2 + 0.75 * clampf(v / 24.0, 0.0, 1.0); b.slope = lerpf(b.slope, clampf((g.city.base_y(q + b.fwd()) - g.city.base_y(q - b.fwd())) * 0.5, -0.4, 0.4), 1.0 - exp(-dt * 8.0)); b._visual(dt); b.in_brake = 1.0 if vx < v - 0.6 else 0.0; b.update_tail(g.night)
	if son != null: son.pitch_scale = clampf(0.55 + v / 24.0 * 0.95, 0.5, 1.6); son.volume_db = -9.0 + 5.0 * clampf(v / 18.0, 0.0, 1.0)
func descend() -> void:      # garee : le pilote n'est plus dessus
	gare = true; v = 0.0; b.v = 0.0; b.lean = -0.10; b.steer = 0.25; b._visual(0.016); b.rider.visible = false; b.set_light(0.0); if son != null: son.stop()
