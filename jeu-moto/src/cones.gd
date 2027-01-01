class_name Cones
extends MultiMeshInstance3D
## Cones d'un barrage : de vrais objets. Heurtes par la moto ou une voiture, ils partent, culbutent, rebondissent, roulent et restent couches ; les agents les relevent quand le joueur est loin.
const R := 0.17; const H := 0.66
var g; var P: Array = []; var bouge := 0; var touches := 0
func pose(garde, L: Array) -> void:
	g = garde; var o := Geo.new(); var m = g.city.M.paint; var or_ := Color(0.95, 0.20, 0.02); var wh := Color(0.85, 0.85, 0.82)
	o.box(m, Vector3.UP * 0.02, Vector3(0.36, 0.04, 0.36), Color(0.03, 0.03, 0.03), 1.0, 0.0, true); o.tube(m, Vector3.ZERO, Vector3.UP * 0.24, 0.15, 0.105, 10, or_); o.tube(m, Vector3.UP * 0.24, Vector3.UP * 0.42, 0.105, 0.065, 10, wh); o.tube(m, Vector3.UP * 0.42, Vector3.UP * 0.66, 0.065, 0.022, 10, or_)
	multimesh = MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D; multimesh.mesh = o.mesh(); multimesh.instance_count = L.size(); visibility_range_end = 240.0; var bb := AABB(L[0], Vector3.ZERO)
	for i in L.size(): P.append({p = L[i], p0 = L[i], v = Vector3.ZERO, q = Basis.IDENTITY, w = Vector3.ZERO, st = 0}); bb = bb.expand(L[i]); _met(i)
	custom_aabb = bb.grow(14.0)
func _met(i: int) -> void: var c: Dictionary = P[i]; multimesh.set_instance_transform(i, Transform3D(c.q, c.p))
func remet() -> void: for i in P.size(): if P[i].st != 0: P[i].p = P[i].p0; P[i].q = Basis.IDENTITY; P[i].v = Vector3.ZERO; P[i].w = Vector3.ZERO; P[i].st = 0; _met(i)
func _frappe(c: Dictionary, n: Vector3, vr: float, ve: Vector3) -> void:
	var k := minf(vr, 15.0); c.v += n * k * 0.66 + ve * 0.08 + Vector3.UP * minf(2.6, 0.4 + k * 0.15); c.v = c.v.limit_length(11.5); c.w = Vector3.UP.cross(n) * minf(14.0, vr * 1.7) + Vector3(0, randf_range(-5, 5), 0); c.st = 1; touches += 1
func tick(dt: float) -> void:
	var b: Bike = g.bike; var bp := b.position; if bp.distance_squared_to(P[0].p0) > 16000.0: return
	var f := b.fwd(); var vb := b.vel_dir() * b.v; var autos: Array = g.life._near(P[P.size() / 2].p0).filter(func(c): return c.v > 0.8)
	for i in P.size():
		var c: Dictionary = P[i]; var d: Vector3 = c.p - bp; d.y = 0.0
		if d.length_squared() < 3.2 and b.fall <= 0.0 or d.length_squared() < 2.0:
			var a := clampf(d.dot(f), -0.85, 0.85); var e := d - f * a; var L := e.length(); var s := R + (0.30 if b.fall <= 0.0 else 0.50)
			if L < s and c.p.y - bp.y < 0.9:
				var n := e / L if L > 0.01 else f; if n.dot(f) < 0.2 and absf(a) > 0.84: n = (n + f * signf(a)).normalized()
				var vr: float = (vb - Vector3(c.v.x, 0, c.v.z)).dot(n); c.p += n * (s - L)
				if vr > 0.9:
					_frappe(c, n, vr, vb); if b.fall <= 0.0: b.v *= 0.975; b.lean_v += n.dot(f.cross(Vector3.UP)) * -0.35; b.secousse = maxf(b.secousse, 0.5)
				elif vr > 0.0 and c.st == 0: c.p0 = c.p0; _met(i)
		for o: Dictionary in autos:
			var z: Vector3 = c.p - o.pos; var fz: float = z.dot(o.dir); var r := Vector3(-o.dir.z, 0, o.dir.x); var sz: float = z.dot(r); if absf(fz) > o.hl + R or absf(sz) > o.hw + R or c.p.y - o.pos.y > 0.8: continue
			var n: Vector3 = o.dir if o.hl - absf(fz) < o.hw - absf(sz) + 0.4 else r * signf(sz); var vr: float = (o.dir * o.v - c.v).dot(n); c.p += n * 0.05
			if vr > 0.9: _frappe(c, n, vr, o.dir * o.v)
		if c.st != 1: continue
		c.v.y -= 9.8 * dt; c.p += c.v * dt; var up: Vector3 = c.q.y; var couche := 1.0 - absf(up.y); var so: float = g.city.ground_y(c.p + Vector3.UP * 0.5) + 0.13 * couche
		var wl: float = c.w.length(); if wl > 0.01: c.q = (Basis(c.w / wl, wl * dt) * c.q).orthonormalized()
		if c.p.y <= so:
			c.p.y = so; if c.v.y < -1.0: c.v.y *= -0.32; c.w *= 0.72
			else: c.v.y = 0.0
			var h := Vector2(c.v.x, c.v.z); h = h.move_toward(Vector2.ZERO, dt * lerpf(7.0, 3.9, couche)); c.v.x = h.x; c.v.z = h.y      # debout il frotte, couche il roule
			if h.length() < 3.0:      # il retombe sur le flanc ou, s'il penche peu, sur sa base
				var but := Vector3.UP if up.y > 0.80 and wl < 3.0 else Vector3(up.x, 0.10, up.z).normalized() if Vector2(up.x, up.z).length() > 0.05 else Vector3.RIGHT
				var ax := up.cross(but); var an := up.angle_to(but); if an > 0.01 and ax.length() > 0.001: c.q = (Basis(ax.normalized(), minf(an, dt * 7.0)) * c.q).orthonormalized()
				c.w *= exp(-dt * 6.0); if h.length() < 0.06 and an < 0.06 and c.v.y == 0.0: c.st = 2 if up.y < 0.5 else 0; c.v = Vector3.ZERO; c.w = Vector3.ZERO
		for w in g.city.cell(Vector2(c.p.x, c.p.z))[0]:
			if w[3] == 5: continue
			var q := Geometry2D.get_closest_point_to_segment(Vector2(c.p.x, c.p.z), w[0], w[1]); var e := Vector2(c.p.x, c.p.z) - q; if e.length() < R and e.length() > 0.001: var n2 := e.normalized(); c.p.x = q.x + n2.x * R; c.p.z = q.y + n2.y * R; var vn := Vector2(c.v.x, c.v.z).dot(n2); if vn < 0.0: c.v.x -= n2.x * vn * 1.3; c.v.z -= n2.y * vn * 1.3
		_met(i)
