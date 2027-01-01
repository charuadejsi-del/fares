class_name Cine
extends Node3D
## Mise en scene des missions : l'habitant vient jusqu'a la moto, la camera alterne les plans, le colis passe de main en main,
## l'argent va dans la poche. Tout reste passable avec E, et rien n'est obligatoire pour la suite de la mission.
var h: Node; var bike: Bike; var k := 0.0; var on := false; var plan := ""; var t := 0.0; var cote := 1.0; var qui := ""; var pos := Vector3.ZERO; var vise := Vector3.ZERO; var fov := 40.0; var neuf := true
var X := {}                 # echange en cours : {n, sens, et, t, prix}
var colis: MeshInstance3D; var de := Transform3D.IDENTITY; var lie := 1.0; var ou := ""
func setup(H: Node) -> void:
	h = H; bike = H.bike; colis = MeshInstance3D.new(); var g := Geo.new(); var m := StandardMaterial3D.new(); m.albedo_color = Color(0.50, 0.33, 0.17); m.roughness = 0.85; var b := StandardMaterial3D.new(); b.albedo_color = Color(0.78, 0.70, 0.52); b.roughness = 0.4
	g.box(m, Vector3.ZERO, Vector3(0.30, 0.10, 0.24), Color.WHITE, 1.0, 0.0, true); g.box(b, Vector3(0, 0.0, 0), Vector3(0.302, 0.102, 0.035), Color.WHITE, 1.0, 0.0, true); colis.mesh = g.mesh(); colis.top_level = true; colis.visible = false; add_child(colis)

## ---- l'habitant s'approche ----
func place(n: Pnj) -> Vector3:      # a portee de main, du cote ou il se trouve
	var r := bike.fwd().cross(Vector3.UP); var s := 1.0 if r.dot(n.position - bike.position) >= 0.0 else -1.0; var p := bike.position + r * s * 1.16 + bike.fwd() * 0.18; p.y = h.city.ground_y(p + Vector3.UP * 0.5)
	if Pnj.prise(p, n, 0.8): for o: float in [-0.75, 0.75, -1.1]: var q := p + bike.fwd() * o; if not Pnj.prise(q, n, 0.8): q.y = h.city.ground_y(q + Vector3.UP * 0.5); return q      # un autre est deja a cote de la moto
	return p
func _passe(a: Vector3, b: Vector3) -> bool:      # ni mur ni voiture garee entre deux points
	var n := maxi(2, ceili(a.distance_to(b) / 0.7))
	for i in range(1, n + 1):
		var p := a.lerp(b, i / float(n)); if h.game.garde.mur(a.lerp(b, (i - 1) / float(n)), p) or h.game._in_car(p + Vector3.UP * 0.5): return false
	return true
func route(n: Pnj, p: Vector3, axe: Vector3) -> Array:      # tout droit, ou en contournant une voiture garee
	if n.position.distance_to(p) > 13.0 or absf(n.position.y - p.y) > 2.4: return []
	for c in h.game.life._near(p):
		if c.v > 2.0: var d: Vector3 = p - c.pos; var f := d.dot(c.dir); if f > 0.0 and f < 6.0 + c.v * 2.5 and absf(d.dot(c.dir.cross(Vector3.UP))) < c.hw + 0.7 and absf(d.y) < 2.5: return []
	if _passe(n.position, p): return [p]
	for o: float in [2.6, -2.6, 4.4, -4.4, 6.2, -6.2, 8.0, -8.0]:
		var A := n.position + axe * o; var B := p + axe * o; if _passe(n.position, A) and _passe(A, B) and _passe(B, p): return [A, B, p]
	return []
func approche(n: Pnj) -> bool:      # vrai s'il se met en route
	if n == null or n.a == null or n.position.distance_to(bike.position) < 1.55: return false
	n.axe = bike.fwd(); var L := route(n, place(n), n.axe); if L.is_empty(): return false
	n.suit(L, 1.5 if L.size() == 1 else 1.9); return true
func pres(n: Pnj) -> bool: return n != null and n.a != null and Vector2(n.position.x - bike.position.x, n.position.z - bike.position.z).length() < 1.75
var ren := 0.0
func rentre(dt: float) -> void:      # la moto repartie, chacun retourne au bord du trottoir
	ren -= dt; if ren > 0.0: return
	ren = 0.7
	for q in h.pnjs:
		var n: Pnj = h.pnjs[q]; if n.maison == Vector3.INF or n.but != Vector3.INF or n.position.distance_to(n.maison) < 0.6 or h.loin(n.position) < 5.5: continue
		n.regard = Vector3.INF; var L := route(n, n.maison, n.axe)
		if not L.is_empty(): n.suit(L)
		elif h.loin(n.position) > 30.0: n.position = n.maison      # hors de vue
## ---- de la main a la main ---- sens : "prend" (il donne le colis) ou "remet" (il le recoit, puis paie)
func echange(n: Pnj, sens: String, paie := false) -> bool:
	if not pres(n): return false
	var r := bike.fwd().cross(Vector3.UP); var s := 1.0 if r.dot(n.position - bike.position) >= 0.0 else -1.0; n.pose_colis(); n.regard = bike.position; n.a.sans_papier = true; X = {n = n, sens = sens, et = "sort" if sens == "remet" else "tend", t = 0.0, s = s, paie = paie}
	bike.main = {k = 1 if s > 0.0 else 0, p = _coffre(s), fx = Vector3(0.3 * s, 0.1, 0.95), fy = Vector3(-0.4 * s, 0.9, 0.1), serre = 0.35, w = 0.0}; ou = "agent" if sens == "prend" else ""; lie = 1.0; n.geste = "donne" if sens == "prend" else "donne"; bike.box_case.visible = sens == "remet"; return true
func _coffre(s: float) -> Vector3: var b: Vector3 = bike.D.box; return Vector3(0.23 * s, b.y + 0.12, b.z - 0.20)
func _rencontre(n: Pnj, s: float) -> Vector3:
	var z: Vector3 = bike.D.hip; var p: Vector3 = bike.chassis.global_transform.affine_inverse() * n.to_global(Vector3(0.0, 1.12, -0.50)); return Vector3(clampf(absf(p.x), 0.50, 0.72) * s, 1.10, clampf(p.z, z.z - 0.55, z.z - 0.05))
func _main(s: float) -> Transform3D: var m := Papiers._main(bike.rider, "R " if s > 0.0 else "L "); return Transform3D(m.basis, m.origin + Vector3.UP * 0.035)
func _tenu(n: Pnj) -> Transform3D: return Transform3D(n.global_transform.basis.orthonormalized(), n.to_global(Vector3(0.0, 1.17, -0.50)))
func _source() -> Transform3D: return _tenu(X.n) if ou == "agent" else _main(X.s)
func _vers(o: String) -> void: if ou != o: de = colis.global_transform; lie = 0.0 if colis.visible else 1.0; ou = o; if not h.game.headless and o != "": h.game.snd.pick.play()
const DUR := {sort = 0.75, tend = 0.85, range = 0.80, prix = 1.15, poche = 0.75, fin = 0.35}
func _echange(dt: float) -> bool:      # vrai quand c'est fini
	var n: Pnj = X.n; if not is_instance_valid(n) or bike.v > 1.6 or bike.fall > 0.0: arrete(); return true
	X.t += dt; var B: Dictionary = bike.main; var s: float = X.s; var M := _rencontre(n, s); var but := _coffre(s); var fx := Vector3(0.35 * s, 0.05, 0.93); var fy := Vector3(-0.35 * s, 0.93, 0.0); var libre_ := false; var pp: Papiers = h.game.garde.pap; bike.vers = n.global_position + Vector3.UP * 1.5
	match X.et:
		"sort": if X.t > 0.5: _vers("pilote")
		"tend": but = M; fx = Vector3(0.88 * s, 0.05, -0.45); fy = Vector3(-0.05 * s, 0.99, 0.05)
		"prix": but = M; fx = Vector3(0.80 * s, 0.05, -0.55); fy = Vector3(0, 1, 0); n.a.main_d = bike.chassis.global_transform * M if X.t > 0.15 else Vector3.INF
		"poche": var a: float = bike.D.tilt + 0.10; var z: Vector3 = bike.D.hip; but = z + Vector3(-0.035 * s, 0.36 * cos(a), -0.36 * sin(a) - 0.17); fx = Vector3(-0.86 * s, 0.20, 0.42); fy = Vector3(0.15 * s, 0.05, 0.98)
		"fin": libre_ = true
	B.w = move_toward(B.w, 0.0 if libre_ else 1.0, dt * 3.0); var k_ := 1.0 - exp(-dt * 8.5); B.p = (B.p as Vector3).lerp(but, k_); B.fx = (B.fx as Vector3).lerp(fx.normalized(), k_); B.fy = (B.fy as Vector3).lerp(fy.normalized(), k_); bike.main = B
	lie = move_toward(lie, 1.0, dt * 4.5); colis.visible = ou != ""; if colis.visible: var q := _source(); colis.global_transform = q if lie >= 1.0 else de.interpolate_with(q, smoothstep(0.0, 1.0, lie))
	if X.et in ["prix", "poche"]: pp.billets.visible = X.t < 0.62 or X.et == "prix"; pp.billets.global_transform = Papiers._main(n.a, "R ") if X.et == "prix" and X.t < 0.95 else Papiers._main(bike.rider, "R " if s > 0.0 else "L ")
	var d: float = DUR[X.et]; if X.t < d or X.et == "tend" and X.t < d + 0.8 and (bike.chassis.global_transform * M).distance_to(_main(s).origin) > 0.16: return false
	X.t = 0.0
	match X.et:
		"sort": X.et = "tend"; bike.box_case.visible = false
		"tend":
			if X.sens == "prend": _vers("pilote"); n.geste = ""; X.et = "range"
			else: _vers("agent"); n.geste = "donne"; X.et = "prix" if X.paie else "fin"
		"range": ou = ""; colis.visible = false; bike.box_case.visible = true; X.et = "fin"
		"prix": X.et = "poche"; if X.sens == "remet": n.geste = "donne"
		"poche": pp.billets.visible = false; X.et = "fin"; if not h.game.headless: h.game.snd.coin.play()
		"fin": arrete(); return true
	return false
func arrete() -> void:
	if X.is_empty(): return
	var n = X.n
	if is_instance_valid(n) and n.a != null:
		n.a.main_d = Vector3.INF; n.a.sans_papier = false
		if X.sens == "remet" and ou == "agent": n.porte(Color(0.50, 0.33, 0.17)); n.geste = "donne"
		elif X.sens == "prend": n.geste = ""
	bike.box_case.visible = not h.charge().is_empty(); colis.visible = false; ou = ""; h.game.garde.pap.billets.visible = false; bike.main = {}; bike.vers = Vector3.INF; X = {}

## ---- camera ----
func tick(dt: float) -> void:
	if not X.is_empty(): _echange(dt)
	rentre(dt)
	if h.game.vis is Balade and h.game.vis.et != "face": on = false; k = move_toward(k, 0.0, dt * 2.6); h.game.hud.modulate.a = 1.0 - k; return      # il marche lui-meme : l'ecran reste complet
	if h.game.vis != null: on = false; k = move_toward(k, 1.0, dt * 2.6); h.game.hud.modulate.a = 1.0 - k; return      # a pied : la visite a ses propres plans
	var n: Pnj = null; var et: String = h.S[0] if not h.M.is_empty() and not h.S.is_empty() else ""
	if et in ["dit", "choix", "remet", "prend", "moi", "diag"] or not X.is_empty() or h.st.has("vient"):
		var q := str(h.S[1]) if h.S.size() > 1 and h.S[1] is String and h.pnjs.has(h.S[1]) else qui if h.pnjs.has(qui) else str(h.st.get("vient", "")); if h.pnjs.has(q): n = h.pnjs[q]; qui = q
	var veut: bool = n != null and n.a != null and h.arrete() and h.game.hud.mode == "play" and h.loin(n.position) < 5.0 and not h.game.garde.en_controle() and not h.photo and h.game.orb_t > 0.7 and h.game.cam_mode != 3
	if veut and not on: neuf = true; t = 0.0
	on = veut; k = move_toward(k, 1.0 if on else 0.0, dt * 2.6); h.game.hud.modulate.a = 1.0 - k; if on: t += dt; _cadre(n, et, dt)
func _cadre(n: Pnj, et: String, dt: float) -> void:
	var H := bike.position + Vector3.UP * 1.50 - bike.fwd() * 0.12; var N := n.position + Vector3.UP * 1.58; var a := N - H; a.y = 0.0; var L := a.length(); a = a.normalized(); var s := a.cross(Vector3.UP); var pl: String
	if not X.is_empty() or h.st.has("vient") or et in ["remet", "prend"]: pl = "deux"
	elif et == "moi": pl = "pilote"
	else: pl = "deux" if h.recit.t < 1.3 and et == "dit" and h.recit.dur > 3.4 else "lui"
	if pl != plan or neuf:
		if neuf: cote = 1.0 if s.dot(h.game.cam.position - H) >= 0.0 else -1.0
		plan = pl; t = 0.0; neuf = false
	for essai in 2:      # si un mur ou une voiture coupe le plan, l'autre cote de la ligne
		match plan:
			"deux": var m := H.lerp(N, 0.5); pos = m + s * cote * (1.75 + L * 0.62) + Vector3.UP * 0.04 - a * 0.25; vise = m - Vector3.UP * 0.26; fov = 42.0 - t * 0.5
			"lui": pos = H - a * 0.62 + s * cote * 0.46 + Vector3.UP * 0.10; vise = N - Vector3.UP * 0.10 + s * cote * 0.10; fov = 34.0 - t * 0.35
			"pilote": pos = N + a * 0.62 + s * cote * 0.46 + Vector3.UP * 0.12; vise = H - Vector3.UP * 0.06 + s * cote * 0.10; fov = 34.0 - t * 0.35
		var c := Vector2(pos.x, pos.z); if not h.city.blocked(Vector2(H.x, H.z), c) and not h.game._in_car(pos) and not h.game._in_car(pos.lerp(vise, 0.3)) and Pnj.entre(pos, vise, [n], 0.42) == null: break
		cote = -cote
	fov = maxf(fov, 28.0); pos.y = maxf(pos.y, h.city.base_y(pos) + 0.4)
## appele par la camera du jeu, une fois sa position calculee
func filme(cam: Camera3D) -> void:
	if not on: return
	cam.position = pos + Vector3(sin(t * 0.9) * 0.006, sin(t * 1.3) * 0.005, 0); cam.look_at(vise); cam.fov = fov; cam.h_offset = 0.0; cam.v_offset = 0.0
