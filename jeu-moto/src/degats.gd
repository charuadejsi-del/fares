class_name Degats
extends Node3D
## Etat des pieces de la moto : chocs localises, frottements, pieces cassees, effets de conduite, reparation.
## Chaque modele garde son propre etat ; rien n'est partage entre deux motos.
signal casse(piece: String)
const P := ["", "retro_g", "retro_d", "bulle", "clig_g", "clig_d", "opt_g", "opt_d", "gb", "coque_g", "coque_d", "nez", "arriere", "pot", "feu", "jante_av", "jante_ar", "fourche", "guidon", "moteur", "clig_ag", "clig_ad"]
## [vitesse d'approche qui abime, qui casse (m/s), prix a neuf, nom, se detache]
const C := {
	retro_g = [2.4, 5.5, 120, "المرآة اليسرى", true], retro_d = [2.4, 5.5, 120, "المرآة اليمنى", true], bulle = [4.5, 10.0, 250, "الزجاج الأمامي", true],
	clig_g = [2.5, 6.0, 80, "الغماز الأمامي الأيسر", true], clig_d = [2.5, 6.0, 80, "الغماز الأمامي الأيمن", true], clig_ag = [2.5, 6.0, 80, "الغماز الخلفي الأيسر", true], clig_ad = [2.5, 6.0, 80, "الغماز الخلفي الأيمن", true],
	opt_g = [4.0, 8.5, 300, "الضوء الأيسر", false], opt_d = [4.0, 8.5, 300, "الضوء الأيمن", false], gb = [4.0, 9.5, 160, "رفرف العجلة", true],
	coque_g = [4.0, 12.0, 280, "الهيكل الأيسر", false], coque_d = [4.0, 12.0, 280, "الهيكل الأيمن", false], nez = [4.0, 11.5, 320, "المقدمة", false], arriere = [4.5, 12.0, 240, "المؤخرة", false],
	pot = [4.5, 13.0, 350, "العادم", false], feu = [4.0, 8.0, 140, "الضوء الخلفي", false], jante_av = [6.5, 14.5, 420, "الجنط الأمامي", false], jante_ar = [6.5, 14.5, 420, "الجنط الخلفي", false],
	fourche = [7.5, 17.0, 500, "الشوكة", false], guidon = [4.5, 13.0, 180, "المقود", false], moteur = [8.5, 20.0, 650, "المحرك", false]}
## un choc violent se transmet a la structure derriere la piece touchee
const LIEN := {jante_av = [["fourche", 0.85]], gb = [["fourche", 0.6]], nez = [["guidon", 0.5], ["moteur", 0.35]], coque_g = [["moteur", 0.55]], coque_d = [["moteur", 0.55]], pot = [["moteur", 0.5]], retro_g = [["guidon", 0.4]], retro_d = [["guidon", 0.4]]}
const MK := 12; const MAXM := 48
var bike: Bike
var E := {}                    # modele -> {g : {piece : 0..1}, m : marques, f : {piece : centre de la felure}}
var T := PackedFloat32Array()  # silhouette du modele : direction, tranche, piece, point, normale
var idx: Array = []            # direction -> lignes de T
var ev := {t = -9.0, n = Vector2.ZERO, v = 0.0, id = 0}      # choc en cours : un seul evenement par contact continu
var hist: Array = []           # derniers chocs (journal borne)
var tps := 0.0; var sale := false; var rng := RandomNumberGenerator.new(); var actif := true
# effets sur la conduite
var tire := 0.0                # direction desalignee (inclinaison ajoutee, rad)
var k_frein := 1.0; var k_moteur := 1.0; var voile_av := 0.0; var voile_ar := 0.0; var mort := false
var etin: CPUParticles3D; var fumee: CPUParticles3D; var et_t := 0.0; var debris: Array = []

func etat() -> Dictionary:
	if not E.has(bike.modele): E[bike.modele] = {g = {}, m = [], f = {}}
	return E[bike.modele]
func nom(z: String) -> String: return Auto.PIECES.get(z, C[z][3]) if bike.auto != null else C[z][3]
func g(z: String) -> float: return etat().g.get(z, 0.0)
func absent(z: String) -> bool: return C[z][4] and g(z) >= 1.0
func existe(z: String) -> bool: return Auto.PIECES.has(z) if bike.auto != null else not C[z][4] and not z.begins_with("opt") or bike.noeuds.has(z)
func charge() -> void:         # nouveau modele monte
	T = bike.auto.silhouette() if bike.auto != null else FileAccess.get_file_as_bytes("res://carte/m_%s.bin" % bike.modele).to_float32_array(); idx = []; for i in 32: idx.append([])
	for i in T.size() / 9: idx[int(T[i * 9])].append(i)
	ev.t = -9.0; sale = true; maj()

## pieces touchees dans la direction d (repere de la moto) entre deux hauteurs, la plus avancee d'abord
func contact(d: Vector3, h0: float, h1: float, prof: float) -> Array:
	if idx.is_empty(): return []
	var k := posmod(roundi(atan2(d.x, -d.z) / TAU * 32.0), 32); var u := Vector3(d.x, 0, d.z).normalized(); var best := {}; var top := -9.0
	for i in idx[k]:
		var y := T[i * 9 + 4]; if y < h0 or y > h1: continue
		var z: String = P[int(T[i * 9 + 2])]; if absent(z): continue
		var p := Vector3(T[i * 9 + 3], y, T[i * 9 + 5]); var s := p.dot(u); top = maxf(top, s)
		if not best.has(z) or s > best[z][2]: best[z] = [p, Vector3(T[i * 9 + 6], T[i * 9 + 7], T[i * 9 + 8]), s]
	var o := []
	for z in best: if best[z][2] > top - prof: o.append([z, best[z][0], best[z][1], best[z][2]])
	o.sort_custom(func(a, b): return a[3] > b[3]); return o

## contact avec un obstacle. n : normale sortante de l'obstacle, vn : vitesse d'approche, vt : glissement le long, h0 h1 : hauteurs de l'obstacle
func choc(n: Vector2, vn: float, vt: Vector2, h0: float, h1: float, dt: float) -> void:
	if not actif: return
	var B := bike.root.global_basis.orthonormalized().inverse(); var dl := B * Vector3(-n.x, 0, -n.y); var vl := B * Vector3(vt.x, 0, vt.y)
	if tps - ev.t > 0.35 or (ev.n as Vector2).dot(n) < 0.7: ev = {t = tps, n = n, v = 0.0, id = ev.id + 1}; rng.seed = hash([bike.modele, ev.id, etat().m.size(), roundi(vn * 10.0)])
	ev.t = tps; var L := contact(dl, h0, h1, 0.02 + minf(vn, 14.0) * 0.022); if L.is_empty(): return
	if vn > ev.v + 0.25:      # le choc grandit : seule la difference compte, pas chaque image
		var v0: float = ev.v; ev.v = vn; var k := 0
		for q in L.slice(0, 5):
			var w: float = [1.0, 0.85, 0.7, 0.6, 0.5][k] * rng.randf_range(0.78, 1.18); k += 1; _frappe(q[0], q[1], q[2], v0 * w, vn * w, vl)
		if vn > 1.2: _note(L[0][0], vn, vt.length())
	var gl := vl.length() * dt      # frottement : l'usure suit la distance parcourue au contact ; a l'arret, rien
	if gl > 0.004: for q in L.slice(0, 2): _frotte(q[0], q[1], q[2], vl, gl, clampf(0.4 + vn * 0.35, 0.4, 1.6))

func _sev(z: String, u: float) -> float:      # une voiture encaisse bien plus qu'une moto : ses propres seuils, et une entree en matiere plus douce
	var q: Array = Auto.SEUIL.get(z, C[z]) if bike.auto != null else C[z]; var d := 0.10 if bike.auto != null else 0.25
	return 0.0 if u <= q[0] else clampf(d + (1.0 - d) * (u - q[0]) / (q[1] - q[0]), 0.0, 1.0)
func _frappe(z: String, p: Vector3, n: Vector3, u0: float, u: float, vl: Vector3) -> void:
	if u > 0.9: marque(z, p, n, vl, clampf(0.018 + u * 0.0065, 0.02, 0.10), clampf(0.012 + vl.length() * 0.008, 0.012, 0.12), clampf(0.12 + u * 0.075, 0.15, 1.0))
	abime(z, _sev(z, u) - _sev(z, u0), p, n)
	if u > (9.0 if bike.auto != null else 6.5): for q in (Auto.LIEN if bike.auto != null else LIEN).get(z, []): abime(q[0], _sev(q[0], u * q[1]) - _sev(q[0], u0 * q[1]), p, n)
func abime(z: String, dg: float, p := Vector3.ZERO, n := Vector3.UP) -> void:
	if dg <= 0.0 or not existe(z): return
	var S := etat(); var a: float = S.g.get(z, 0.0); if a >= 1.0: return
	if z in ["fourche", "guidon"] and a < 0.2 and absf(p.x) > 0.02: S.sens = -signf(p.x)      # la direction part du cote oppose au choc
	var b := minf(1.0, a + dg); S.g[z] = b; if not S.f.has(z): S.f[z] = [p.x, p.y, p.z]
	sale = true; maj()
	if b >= 1.0 and C[z][4]: _detache(z, n); casse.emit(z)
func _frotte(z: String, p: Vector3, n: Vector3, vl: Vector3, gl: float, charge_: float, R := 0.0) -> void:
	marque(z, p, n, vl, maxf(R, 0.016 + 0.010 * charge_), 0.03, 0.0, gl * charge_)
	if z in ["pot", "guidon", "moteur", "jante_av", "jante_ar", "fourche"] and vl.length() > 4.0: _etincelles(p, vl)
	if vl.length() > 6.0 and C[z][4] and z.begins_with("retro"): abime(z, gl * 0.02 * charge_, p, n)      # un retroviseur traine contre un mur finit par ceder
## ajoute ou prolonge une marque. us > 0 : distance frottee depuis la derniere image
func marque(z: String, p: Vector3, n: Vector3, v: Vector3, R: float, L: float, dep: float, us := 0.0) -> void:
	var nd := noeud(z); if n.length() < 0.1: n = Vector3(signf(p.x), 0, 0)
	n = n.normalized(); if nd.begins_with("roue"): return      # la jante a son propre rendu
	var d := v - n * v.dot(n); if d.length() < 0.05: d = Vector3(0, 0, 1) - n * n.z; if d.length() < 0.05: d = Vector3(0, 1, 0)
	d = d.normalized(); var M: Array = etat().m; var nb := 0; var faible := -1
	for i in M.size():
		var m: Array = M[i]; if m[0] != nd: continue
		nb += 1; if faible < 0 or m[12] < M[faible][12]: faible = i
		var q := Vector3(m[1], m[2], m[3]); var ds := p.distance_to(q)
		if ds < (m[10] + m[11]) * 0.7 + 0.03 and Vector3(m[4], m[5], m[6]).dot(n) > 0.6 and (us > 0.0 or absf(Vector3(m[7], m[8], m[9]).dot(d)) > 0.8):
			m[10] = clampf(maxf(m[10], R) + us * 0.004, 0.0, 0.10); m[11] = clampf(maxf(m[11], L) + us * 0.05, 0.0, 0.26); m[12] = clampf(maxf(m[12], dep) + us * 0.10 + (0.08 if us <= 0.0 else 0.0), 0.0, 1.0); sale = true; return
	var o := [nd, p.x, p.y, p.z, n.x, n.y, n.z, d.x, d.y, d.z, R, L, maxf(dep, 0.10)]
	if nb >= MK or M.size() >= MAXM and faible >= 0: M[faible] = o
	elif M.size() < MAXM: M.append(o)
	sale = true
func noeud(z: String) -> String:
	if bike.noeuds.has(z): return z
	return "fourche" if z in ["fourche", "gb"] else "guidon" if z == "guidon" else "roue_av" if z == "jante_av" else "roue_ar" if z == "jante_ar" else "corps"
func _note(z: String, vn: float, vt: float) -> void:
	hist.append({id = ev.id, t = snappedf(tps, 0.1), moto = bike.modele, piece = z, choc = snappedf(vn, 0.1), glisse = snappedf(vt, 0.1)}); if hist.size() > 24: hist.pop_front()

## chute : le flanc cogne puis racle le sol
func chute(cote: float, v: float) -> void:
	if not actif: return
	ev = {t = tps, n = Vector2.ZERO, v = 0.0, id = ev.id + 1}; rng.seed = hash([bike.modele, ev.id, "chute", roundi(v * 10.0)]); var L := contact(Vector3(cote, 0, 0), 0.05, 1.3, 0.16); var u := 3.0 + v * 0.13; var k := 0
	for q in L.slice(0, 5): _frappe(q[0], q[1], q[2], 0.0, u * [1.0, 0.95, 0.8, 0.7, 0.6][k] * rng.randf_range(0.8, 1.2), Vector3(0, 0, v)); k += 1
	if not L.is_empty(): _note(L[0][0], u, v)
func racle(cote: float, v: float, dt: float) -> void:
	if not actif or v < 0.3: return
	for q in contact(Vector3(cote, 0, 0), 0.05, 1.3, 0.17).slice(0, 5): _frotte(q[0], q[1], q[2], Vector3(0, 0, v), v * dt, 1.0, 0.055)

## traduit l'etat en effets et l'envoie aux matieres
func maj() -> void:
	var S := etat(); var f := g("fourche"); var gd := g("guidon"); var sg := 1.0 if float(S.get("sens", 1.0)) >= 0.0 else -1.0
	tire = sg * (0.018 * smoothstep(0.65, 1.0, f) + 0.007 * smoothstep(0.75, 1.0, gd)) if Gfx.PC else sg * (0.055 * smoothstep(0.2, 1.0, f) + 0.025 * smoothstep(0.3, 1.0, gd)); k_frein = 1.0 - 0.28 * smoothstep(0.25, 1.0, g("jante_av")) - 0.16 * smoothstep(0.3, 1.0, f) - 0.10 * smoothstep(0.4, 1.0, gd)
	k_moteur = 1.0 - 0.45 * smoothstep(0.45, 1.0, g("moteur")); mort = g("moteur") >= 1.0; voile_av = smoothstep(0.25, 1.0, g("jante_av")); voile_ar = smoothstep(0.25, 1.0, g("jante_ar"))
func phare(z: String) -> float:      # part de lumiere restante d'une optique
	var a := g(z); return 0.0 if a >= 0.9 else 1.0 - 0.75 * smoothstep(0.25, 0.9, a)
func phares() -> float: return 0.5 * (phare("opt_g") + phare("opt_d"))
func applique() -> void:
	sale = false; var S := etat(); var par := {}
	for m in S.m:
		if not par.has(m[0]): par[m[0]] = []
		par[m[0]].append(m)
	for nd in bike.mats_n:
		var L: Array = par.get(nd, []); var a := PackedVector4Array(); var b := PackedVector4Array(); var c := PackedVector4Array(); a.resize(MK); b.resize(MK); c.resize(MK); var n := mini(L.size(), MK)
		for i in n: var m: Array = L[i]; a[i] = Vector4(m[1], m[2], m[3], m[10]); b[i] = Vector4(m[7], m[8], m[9], m[11]); c[i] = Vector4(m[4], m[5], m[6], m[12])
		var fe := 0.0 if not C.has(nd) else g(nd); var fc: Array = S.f.get(nd, [0, 0, 0]); var ja := g("jante_av") if nd == "roue_av" else g("jante_ar") if nd == "roue_ar" else 0.0
		for mt: ShaderMaterial in bike.mats_n[nd]:
			mt.set_shader_parameter("mk_n", n); mt.set_shader_parameter("mk_p", a); mt.set_shader_parameter("mk_d", b); mt.set_shader_parameter("mk_q", c); mt.set_shader_parameter("jan", ja)
			mt.set_shader_parameter("fel", 0.0 if fe < 0.2 or nd in ["gb"] else fe); mt.set_shader_parameter("fel_c", Vector3(fc[0], fc[1], fc[2])); mt.set_shader_parameter("fel_n", Vector3(0, 0, 1) if nd.begins_with("retro") else Vector3(0, 0.3, -0.95))
	if bike.auto != null: bike.auto.degats()
	for z in bike.noeuds: if C.has(z): for mi in bike.noeuds[z]: mi.visible = not absent(z)
	bike.set_light(bike.nuit)

func tick(dt: float) -> void:
	tps += dt; if sale: applique()
	et_t -= dt; if etin != null and et_t <= 0.0 and etin.emitting: etin.emitting = false
	var mo := g("moteur")
	if mo > 0.75 and fumee == null and not bike.sans_fx: fumee = _part(26, 1.6, Color(0.32, 0.32, 0.34, 0.30), 0.34, Vector3(0, 0.55, 0.05)); fumee.gravity = Vector3(0, 1.1, 0); fumee.initial_velocity_max = 0.5
	if fumee != null: fumee.emitting = mo > 0.75; fumee.global_position = bike.global_position + Vector3(0, 0.55, 0) + (Vector3(0, 0.30, 0) + bike.fwd() * 1.55 if bike.auto != null else Vector3.ZERO)
	for i in range(debris.size() - 1, -1, -1):
		var d: Dictionary = debris[i]; d.t += dt; var nn: Node3D = d.n
		if d.t > 14.0 and (bike.city == null or d.t > 40.0 or nn.global_position.distance_to(bike.global_position) > 25.0): nn.queue_free(); debris.remove_at(i); continue
		if d.pose: continue
		d.v.y -= 9.8 * dt; nn.global_position += d.v * dt; nn.rotate(d.ax, d.w * dt); var y: float = (bike.city.ground_y(nn.global_position + Vector3.UP * 0.4) if bike.city != null else 0.0) + 0.03
		if nn.global_position.y < y: nn.global_position.y = y; d.v = Vector3(d.v.x * 0.55, absf(d.v.y) * 0.25, d.v.z * 0.55); d.w *= 0.5; if d.v.length() < 0.35: d.pose = true
## une piece se detache : le meme maillage tombe a cote, la moto ne le touche plus
func _detache(z: String, n: Vector3) -> void:
	if bike.sans_fx or not bike.noeuds.has(z) or not bike.is_inside_tree(): return
	if debris.size() >= 6: debris[0].n.queue_free(); debris.remove_at(0)
	var h := Node3D.new(); h.top_level = true; add_child(h); var c := Vector3.ZERO; var L: Array = bike.noeuds[z]
	for mi: MeshInstance3D in L: c += mi.get_aabb().get_center() / L.size()
	for mi: MeshInstance3D in L:
		var q := MeshInstance3D.new(); q.mesh = mi.mesh; h.add_child(q); q.position = -c
		for i in mi.mesh.get_surface_count(): var m: Material = mi.get_surface_override_material(i); q.set_surface_override_material(i, m.duplicate() if m != null else null)
	var X: Transform3D = L[0].global_transform; h.global_transform = Transform3D(X.basis, X * c); var out: Vector3 = X.basis * Vector3(signf(c.x) if absf(c.x) > 0.1 else 0.0, 0.0, 0.0)
	debris.append({n = h, t = 0.0, pose = false, v = bike.vel_dir() * bike.v * 0.45 + out * 1.4 + Vector3(0, 1.6, 0), ax = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), 0.4).normalized(), w = rng.randf_range(6.0, 13.0)})
func vide() -> void:      # retire les morceaux tombes
	for d in debris: d.n.queue_free()
	debris.clear()
static func mat_part() -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.albedo_texture = City.tx("glow"); m.vertex_color_use_as_albedo = true; return m
func _part(n: int, life: float, c: Color, s: float, _p: Vector3) -> CPUParticles3D:
	var q := CPUParticles3D.new(); q.amount = n; q.lifetime = life; q.top_level = true; q.emitting = false; q.spread = 40.0; q.direction = Vector3.UP; var me := QuadMesh.new(); me.size = Vector2(s, s); var m := mat_part(); m.albedo_color = c; me.material = m; q.mesh = me
	var g_ := Gradient.new(); g_.set_color(0, Color(1, 1, 1, 1)); g_.set_color(1, Color(1, 1, 1, 0)); q.color_ramp = g_; add_child(q); return q
func _etincelles(p: Vector3, vl: Vector3) -> void:
	if bike.sans_fx: return
	if etin == null: etin = _part(28, 0.45, Color(1.0, 0.72, 0.30, 0.95), 0.022, Vector3.ZERO); etin.spread = 28.0; etin.gravity = Vector3(0, -7.0, 0); (etin.mesh.material as StandardMaterial3D).blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	etin.global_position = bike.root.global_transform * p; var w := (bike.root.global_basis * vl).normalized(); etin.direction = (w * -1.0 + Vector3(0, 0.35, 0)).normalized(); etin.initial_velocity_min = 2.0; etin.initial_velocity_max = 2.0 + vl.length() * 0.35; etin.emitting = true; et_t = 0.10

## --- atelier ---
func prix(z: String) -> int: return 0 if g(z) <= 0.02 else maxi(20, int(ceilf(C[z][2] * lerpf(0.35, 1.0, g(z)) / 10.0)) * 10)
func liste() -> Array:      # pieces a reparer, la plus chere d'abord
	var o := []
	for z in C: if existe(z) and g(z) > 0.02: o.append(z)
	o.sort_custom(func(a, b): return prix(a) > prix(b)); return o
func usee() -> bool: return not etat().m.is_empty()
func total() -> int:
	var s := 0
	for z in liste(): s += prix(z)
	return s
## repare une piece : son etat, ses marques, ses lumieres et ses effets
func repare(z: String) -> void:
	var S := etat(); S.g.erase(z); S.f.erase(z); var nd := noeud(z)
	S.m = S.m.filter(func(m): return m[0] != nd or (nd in ["corps", "fourche", "guidon"] and _zone(m) != z)); maj(); applique()
func _zone(m: Array) -> String:      # piece fixe sous une marque
	if m[0] in ["fourche", "guidon"]: return m[0]
	var p := Vector3(m[1], m[2], m[3]); var b := ""; var bd := 9.0
	for i in T.size() / 9: var d := p.distance_squared_to(Vector3(T[i * 9 + 3], T[i * 9 + 4], T[i * 9 + 5])); if d < bd: bd = d; b = P[int(T[i * 9 + 2])]
	return b
func repare_tout() -> void: var S := etat(); S.g = {}; S.f = {}; S.m = []; maj(); applique()
## peinture : efface les rayures, ne redresse rien et ne remet aucune piece
func repeint() -> void: etat().m = []; applique()
## remise en route gratuite : assez pour rouler, pas une reparation
func secours() -> void:
	var S := etat(); for z in ["moteur", "fourche", "guidon", "jante_av", "jante_ar"]: if S.g.get(z, 0.0) > 0.6: S.g[z] = 0.6
	maj(); applique()

## sauvegarde : par modele et par nom de piece ; une ancienne sauvegarde donne une moto neuve
func pack() -> Dictionary:
	var o := {}
	for k in E:
		var S: Dictionary = E[k]; var M := []; for m in S.m: M.append(m.map(func(x): return x if x is String else snappedf(x, 0.001)))
		o[k] = {g = S.g.duplicate(), m = M, f = S.f.duplicate(true), s = S.get("sens", 1.0)}
	return o
func unpack(v) -> void:
	E = {}; if not v is Dictionary: maj(); return
	for k in v:
		if not (Bike.MOTOS.has(k) or Auto.AUTOS.has(k)) or not v[k] is Dictionary: continue
		var S := {g = {}, m = [], f = {}, sens = float(v[k].get("s", 1.0))}; var G = v[k].get("g", {}); var F = v[k].get("f", {})
		if G is Dictionary: for z in G: if C.has(z): S.g[z] = clampf(float(G[z]), 0.0, 1.0)
		if F is Dictionary: for z in F: if C.has(z) and F[z] is Array and F[z].size() == 3: S.f[z] = F[z]
		for m in v[k].get("m", []): if m is Array and m.size() == 13 and m[0] is String and S.m.size() < MAXM: S.m.append(m)
		E[k] = S
	maj(); sale = true
