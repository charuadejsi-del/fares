class_name Pnj
extends Node3D
## Habitant avec squelette : attend, regarde, fait signe, marche jusqu'au bord du trottoir. Sans squelette (version legere), un simple repere au sol.
const GENS := {      # cle : [nom, nom francais, modele, role arabe, role francais]
	amine = ["أمين", "Amine", "m20", "صاحبك من الصغر", "Ami d’enfance"],
	yacine = ["ياسين", "Yacine", "m08", "ليفرور قديم", "Livreur expérimenté"],
	bilal = ["بلال", "Bilal", "m10", "مول الخضرة", "Primeur"],
	sofiane = ["سفيان", "Sofiane", "m07", "يبيع ويشري الموتوات", "Revendeur de motos"],
	karim = ["كريم", "Karim", "b07", "مول البيتزيريا", "Patron de la pizzeria"],
	nabil = ["نبيل", "Nabil", "m08", "مول التيليفونات", "Vendeur de téléphones"],
	samir = ["سمير", "Samir", "m13", "طاكسيور", "Chauffeur de taxi"],
	mourad = ["مراد", "Mourad", "m05", "الميكانيسيان", "Mécanicien"],
	reda = ["رضا", "Reda", "m10", "الخصم تاعك في السباق", "Ton rival de course"],
	anis = ["أنيس", "Anis", "m20", "طالب جامعي", "Étudiant"],
	walid = ["وليد", "Walid", "m07", "مصوّر وسط العاصمة", "Photographe du centre"],
	hakim = ["حكيم", "Hakim", "m02", "مول القهوة", "Cafetier"],
	farid = ["فريد", "Farid", "b07", "طبيب الحومة", "Médecin du quartier"],
	mehdi = ["مهدي", "Mehdi", "m05", "خبير قطع الغيار", "Spécialiste des pièces"],
	adel = ["عادل", "Adel", "m13", "مسؤول التوصيل في شركة", "Responsable logistique"],
	celia = ["سيليا", "Célia", "f14", "مولات الحلويات", "Pâtissière"],
	sarah = ["سارة", "Sarah", "f09", "مولات محل الملابس", "Commerçante"],
	zohra = ["خالتي زهرة", "Khalti Zohra", "f10", "الخياطة، تعرف الحومة كامل", "Couturière, mémoire du quartier"],
	expert = ["الميكانيسيان الخبير", "Le mécanicien expert", "m15", "ميكانيسيان خبير", "Mécanicien expérimenté"],
	lalla = ["لالة الزهرة", "Lalla Zohra", "f09", "الخبازة", "Boulangère"],
	mere = ["يمّا", "Maman", "f06", "يمّاك", "Ta mère"],
	pere = ["بابا", "Papa", "m15", "باباك", "Ton père"],
	nadia = ["مدام نادية", "Mme Nadia", "bf1", "البنكة والعقار", "Banque et immobilier"],
	client = ["الزبون", "Le client", "m02", "زبون", "Client"], cliente = ["الزبونة", "La cliente", "f09", "زبونة", "Cliente"],
	kader = ["سي قادر", "Si Kader", "m13", "يسلّف الدراهم... ويدّي الحوانت", "Prêteur, il prend les magasins"], nmer = ["النمر", "Le Tigre", "m08", "ذراع سي قادر", "Homme de main de Si Kader"], zaki = ["زاكي", "Zaki", "m10", "عين العصابة في الحومة", "Guetteur de la bande"], hichem = ["هشام", "Hichem", "m07", "خو أمين الصغير", "Petit frère d’Amine"],
	pompiste = ["عمي رابح", "Ammi Rabah", "m05", "عامل محطة البنزين", "Pompiste"],
	agent = ["الشرطي", "Le policier", "pol", "شرطي في الفوريار", "Policier au guichet"],
	vieux = ["عمي الطاهر", "Ammi Tahar", "m15", "جار قديم", "Vieux voisin"], hadja = ["الحاجة فاطمة", "Hadja Fatma", "f10", "جارة", "Voisine"], jeune = ["الشاب", "Un jeune", "m20", "شاب من الحومة", "Jeune du quartier"], moi = ["أنت", "Toi", "", "", ""]}
static func nom(q: String) -> String: return GENS[q][0] if GENS.has(q) else q
static func nom_fr(q: String) -> String: return GENS[q][1] if GENS.has(q) else q
var axe := Vector3.FORWARD; var maison := Vector3.INF      # sa place au bord du trottoir
var qui := ""; var a: Agent = null; var city: City; var cap := 0.0; var but := Vector3.INF; var vite := 1.25; var geste := ""; var regard := Vector3.INF; var arrive := true; var bloque := false; var colis: MeshInstance3D
static var _teint := {}
## Personne n'occupe la place d'un autre : tous les habitants presents, leur place reservee, et l'espace laisse entre deux personnes
const ECART := 1.10
static var tous: Array = []
func _enter_tree() -> void: tous.append(self)
func _exit_tree() -> void: tous.erase(self)
var chute = null      # renverse ou bouscule : Renverse joue son squelette, puis le lui rend
func ici() -> Vector3: return chute.pos if chute != null else global_position
static func prise(p: Vector3, moi: Pnj = null, e := ECART) -> bool:      # quelqu'un y est, y va, ou y a sa place
	for n: Pnj in tous:
		if is_same(n, moi) or n.is_queued_for_deletion(): continue
		for z: Vector3 in [n.ici(), n.but, n.maison]: if z != Vector3.INF and absf(z.y - p.y) < 1.6 and Vector2(z.x - p.x, z.z - p.z).length() < e: return true
	return false
static func entre(a: Vector3, z: Vector3, sauf: Array, e := 0.55) -> Pnj:      # quelqu'un debout sur la ligne a-z
	for n: Pnj in tous:
		if n in sauf or n.is_queued_for_deletion() or absf(n.ici().y - a.y) > 2.0: continue
		var c := Geometry2D.get_closest_point_to_segment(Vector2(n.ici().x, n.ici().z), Vector2(a.x, a.z), Vector2(z.x, z.z)); if c.distance_to(Vector2(n.ici().x, n.ici().z)) < e: return n
	return null
func _contourne(d: Vector3, L: float) -> Vector3:      # il passe a cote de ceux qui sont debout ; INF : sa place est occupee, il s'arrete devant
	var r := d.cross(Vector3.UP); var o := d
	for n: Pnj in tous:
		if is_same(n, self) or n.is_queued_for_deletion(): continue
		var v := n.ici() - position; if absf(v.y) > 1.6: continue
		v.y = 0.0; var f := v.dot(d); var x := v.dot(r); if f < -0.15 or f > 1.7 or absf(x) > 0.85: continue
		if L < f + 0.55 and L < 1.2 and Vector2(n.ici().x - but.x, n.ici().z - but.z).length() < 0.70: return Vector3.INF
		if f < L + 0.5: o -= r * (1.0 if x >= 0.0 else -1.0) * (1.0 - absf(x) / 0.85) * clampf(1.9 - f, 0.0, 1.8)
	return o.normalized()
func pose(c: City, q: String, p: Vector3, y: float) -> void:
	city = c; qui = q; cap = y; var G: Array = GENS.get(q, GENS.client); p.y = c.ground_y(p + Vector3.UP * 0.6); position = p; rotation.y = y
	if G[2] != "" and Agent.dispo(G[2]):
		a = Agent.new(); add_child(a); a.batir(G[2], fposmod(hash(q) * 0.0137, 1.0))
		if ResourceLoader.exists("res://models/peds/t_%s.png" % q):      # memes modeles, autres vetements (tools/pc/agents/teintes.py)
			var mi: MeshInstance3D = a.sk.get_node("Corps")
			for i in mi.mesh.get_surface_count():
				if mi.mesh.surface_get_material(i).resource_name.get_slice("_", 1) != "body": continue
				if not _teint.has(q): var m: StandardMaterial3D = mi.get_surface_override_material(i).duplicate(); m.albedo_texture = load("res://models/peds/t_%s.png" % q); _teint[q] = m
				mi.set_surface_override_material(i, _teint[q])
	else: var g := Geo.new(); var m := StandardMaterial3D.new(); m.albedo_color = Color(1.0, 0.74, 0.26); m.emission_enabled = true; m.emission = Color(1.0, 0.6, 0.1); g.tube(m, Vector3.ZERO, Vector3(0, 1.5, 0), 0.22, 0.14, 12); g.tube(m, Vector3(0, 1.6, 0), Vector3(0, 1.85, 0), 0.13, 0.13, 12); g.node(self, true)
func porte(c := Color(0.55, 0.36, 0.18)) -> void:      # colis tenu devant lui
	colis = MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(0.34, 0.09, 0.34); colis.mesh = b; var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.8; colis.material_override = m; colis.position = Vector3(0, 1.17, -0.50); add_child(colis); geste = "donne"
func pose_colis() -> void:
	bras = Vector3.INF
	if a != null: a.main_g = Vector3.INF
	if colis != null: colis.queue_free(); colis = null; geste = ""
var bras := Vector3.INF      # main gauche sous un colis garde contre lui
func garde(m: Mesh, p: Vector3) -> void:
	if colis != null: colis.queue_free()
	colis = MeshInstance3D.new(); colis.mesh = m; colis.position = p; add_child(colis)
var chemin: Array = []      # detours : contourner une voiture garee
func suit(L: Array, v := 1.25) -> void: va(L[0], v); chemin = L.slice(1)
func va(p: Vector3, v := 1.25) -> void: chemin = []; but = p; vite = v; arrive = false; bloque = false
func tick(dt: float, loin: float) -> void:
	if chute != null: visible = true; return
	var v := 0.0; var c := cap
	if but != Vector3.INF:
		var to := but - position; to.y = 0.0; var L := to.length()
		if L < 0.45 and not chemin.is_empty(): but = chemin.pop_front()
		elif L < 0.12: but = Vector3.INF; arrive = true
		else:
			var di := to.normalized(); var ev := _contourne(di, L)
			if ev == Vector3.INF: but = Vector3.INF; chemin = []; arrive = true; return _fin_tick(dt, loin, 0.0, c)
			if not _obstacle(position, position + ev * 0.45): di = ev
			c = atan2(-di.x, -di.z); v = minf(vite, 0.25 + L * 2.0); var q := position + di * minf(v * dt, L)
			if _obstacle(position, q + di * 0.35): v = 0.0; bloque = true; but = Vector3.INF; chemin = []; arrive = true
			elif absf(wrapf(c - rotation.y, -PI, PI)) < 0.9: q.y = city.ground_y(q + Vector3.UP * 0.5); position = q
			else: v = 0.0
	elif regard != Vector3.INF: var r := regard - position; c = atan2(-r.x, -r.z)
	_fin_tick(dt, loin, v, c)
func _fin_tick(dt: float, loin: float, v: float, c: float) -> void:
	rotation.y += clampf(wrapf(c - rotation.y, -PI, PI), -dt * 3.4, dt * 3.4); if but == Vector3.INF and regard != Vector3.INF: cap = rotation.y
	visible = loin < 170.0
	if a != null and bras != Vector3.INF: a.main_g = to_global(bras)
	if a != null and visible: a.regard = regard + Vector3.UP * 1.45 if regard != Vector3.INF else Vector3.INF; a.geste = geste if v < 0.2 or geste in ["tel", "donne"] else ""; a.anime(dt, v)
func _obstacle(p: Vector3, q: Vector3) -> bool:
	var z := Vector2(q.x, q.z); var o := Vector2(p.x, p.z)
	for w in city.cell(z)[0]: if w[3] != 5 and Geometry2D.segment_intersects_segment(o, z, w[0], w[1]) != null: return true
	return false
