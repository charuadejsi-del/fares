class_name Motos
extends Node3D
## Les deux-roues de la ville, hors mission : quelques motards qui vont vraiment quelque part, chacun a sa maniere. Ils doublent, remontent les files,
## s'arretent aux feux (presque tous), saluent le joueur quand ils roulent a cote de lui.
var g: Node; var M: Array = []; var attente := 4.0
const GENS := [["cuxi", 1, 0.25], ["tmax", 2, 0.75], ["r15", 0, 0.95], ["cuxi", 3, 0.45]]      # modele, teinte, temperament
func setup(jeu: Node) -> void:
	g = jeu
	for i in (4 if g.quality >= 2 else 2):
		var q: Array = GENS[i]; var m := Motard.new(); add_child(m); m.prepare(null, q[0], q[1], g); m.style = q[2]; m._retire(); m.set_meta("x", {on = false, t = 2.0 + 5.0 * i, feux = [], cote = 0.0, salue = -60.0, suit = 0.0}); M.append(m)
func _occupe() -> bool: return g.hawma != null and g.hawma.actif and (not g.hawma.act.ms.is_empty() or g.hawma.cine.on)
func _range(m: Motard) -> void: m.get_meta("x").on = false; m.get_meta("x").t = randf_range(3.0, 12.0); m.b.visible = false; m.b.position = Vector3(0, -500, 0); m._retire(); if m.son != null: m.son.stop()
func _vu(p: Vector3) -> bool: var d: Vector3 = p - g.bike.position; return d.length() < 150.0 and (g.life.view == Vector3.ZERO or d.dot(g.life.view) > -4.0)
func _vers(m: Motard, p: Vector3, f: Vector3) -> PackedVector2Array:
	var L: Array = g.city.places.filter(func(q): return q.pos.distance_to(p) > 350.0 and q.pos.distance_to(p) < 1300.0); return PackedVector2Array() if L.is_empty() else Motard.trace(g.K, p, L[randi() % L.size()].pos, f, 1.6)
func _part(m: Motard) -> bool:
	var pp: Vector3 = g.bike.position; var f: Vector3 = g.bike.fwd()
	for e in 8:
		var an := randf() * TAU; var z := Vector2(pp.x, pp.z) + Vector2(cos(an), sin(an)) * randf_range(95.0, 175.0); var A: Array = g.K.nearest(z, [0, 2, 7]); if A.is_empty() or A[4] > 40.0 or Centre.libre[A[0]] == 0: continue
		var p := Vector3(A[3].x, g.K.height(A[3].x, A[3].y), A[3].y); if p.distance_to(pp) < 80.0 or _vu(p) and p.distance_to(pp) < 145.0 or g.life._near(p).any(func(c): return c.pos.distance_to(p) < 9.0): continue
		var L := _vers(m, p, Vector3(A[6].x, 0, A[6].y) * (1.0 if (pp - p).dot(Vector3(A[6].x, 0, A[6].y)) > 0.0 else -1.0)); if L.size() < 60: continue
		m.L = L; m.bout = Vector2.ZERO; m.pj = 0.0; m.v = 7.0; m.pose_a(4.0, 0.0, p.y); var x: Dictionary = m.get_meta("x"); x.on = true; x.feux = _feux(L); x.suit = 0.0; x.cote = 0.0; return true
	return false
## feux du trajet : [ou s'arreter, carrefour, groupe]
func _feux(L: PackedVector2Array) -> Array:
	var O := []; var K: Carte = g.K
	for n in K.feux:
		var c: Vector2 = K.nodes[n]; var bi := -1; var bd := 15.0
		for i in range(0, L.size(), 2): var d := L[i].distance_to(c); if d < bd: bd = d; bi = i
		if bi < 9: continue
		var p := L[bi - 8]; var d := (L[bi - 6] - L[bi - 9]).normalized(); var A := K.nearest(p); if A.is_empty(): continue
		var e: int = A[0]; var rev: bool = (A[6] as Vector2).dot(d) < 0.0; if K.en[e * 2 + (0 if rev else 1)] != n: continue
		O.append([bi * 2.0 - g.life._rad(n, e) - 1.0, n, g.city.sig_arm.get(e * 2 + (0 if rev else 1), 0)])
	O.sort_custom(func(x, y): return x[0] < y[0]); return O
func tick(dt: float) -> void:
	if dt <= 0.0 or g.hud.mode != "play": return
	var B: Bike = g.bike; var oc := _occupe()
	for m: Motard in M:
		var x: Dictionary = m.get_meta("x")
		if not x.on:
			x.t -= dt; if x.t <= 0.0 and not oc: x.t = 1.0; _part(m)
			continue
		var d: float = m.b.position.distance_to(B.position); if d > 230.0 or oc and not _vu(m.b.position) or m.bloc > 20.0 and not _vu(m.b.position): _range(m); continue
		var A: Array = [] if x.get("n", 0) % 10 else g.K.nearest(Vector2(m.b.position.x, m.b.position.z), [], m.b.position.y); x.n = int(x.get("n", 0)) + 1; if not A.is_empty(): x.ty = g.K.etype(A[0])
		var vt: float = {1: 27.0, 2: 17.5, 7: 14.0}.get(x.get("ty", 0), 11.8) * lerpf(0.72, 1.18, m.style)
		while not x.feux.is_empty() and float(x.feux[0][0]) < m.s - 1.5: x.feux.pop_front()
		if not x.feux.is_empty() and m.style < 0.9: var re: float = x.feux[0][0] - m.s; if re < 45.0 and City.phase(x.feux[0][1], x.feux[0][2], g.t) != 0: vt = minf(vt, sqrt(maxf(0.0, re - 0.4) * 2.0 * 3.4))
		for b in g.life.barr: if b.pos.distance_to(m.b.position) < 42.0: vt = minf(vt, 5.0)
		# a cote du joueur : un coup de klaxon, quelques secondes ensemble, puis il reprend sa route
		var e: Vector3 = m.b.position - B.position; var f := B.fwd(); var la := absf(e.dot(f.cross(Vector3.UP))); var cote := d < 9.0 and la < 4.5 and absf(B.v) > 5.0 and m.b.fwd().dot(f) > 0.8; x.cote = float(x.cote) + dt if cote else 0.0
		if float(x.cote) > 1.0 and m.t - float(x.salue) > 45.0: x.salue = m.t; x.suit = 5.5; g.life.klaxon.emit(m.b.position)
		if float(x.suit) > 0.0: x.suit = float(x.suit) - dt; if cote: vt = minf(vt * 1.25, absf(B.v) + 0.4 - clampf(e.dot(f) * 0.5, -3.0, 3.0))
		if m.s > m.lg() - 60.0:
			var z := m.a(m.lg()); var W := _vers(m, Vector3(z.x, m.b.position.y, z.y), Vector3(m.sens(m.lg() - 2.0).x, 0, m.sens(m.lg() - 2.0).y)); if W.size() > 8: var l0 := m.lg(); m.L.append_array(W.slice(1)); m.adoucit(); for q in _feux(W): x.feux.append([q[0] + l0, q[1], q[2]])
			else: m.L.append(m.a(m.lg()) + m.sens(m.lg() - 2.0) * 2.0)
		m.avance(dt, vt, 0.0, lerpf(3.2, 6.2, m.style)); m.b.visible = d < 185.0
