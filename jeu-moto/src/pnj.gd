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
	mere = ["يمّا", "Maman", "f06", "يمّاك", "Ta mère"],
	pere = ["بابا", "Papa", "m15", "باباك", "Ton père"],
	nadia = ["مدام نادية", "Mme Nadia", "bf1", "البنكة والعقار", "Banque et immobilier"],
	client = ["الزبون", "Le client", "m02", "زبون", "Client"], cliente = ["الزبونة", "La cliente", "f09", "زبونة", "Cliente"],
	pompiste = ["عمي رابح", "Ammi Rabah", "m05", "عامل محطة البنزين", "Pompiste"],
	agent = ["الشرطي", "Le policier", "pol", "شرطي في الفوريار", "Policier au guichet"],
	vieux = ["عمي الطاهر", "Ammi Tahar", "m15", "جار قديم", "Vieux voisin"], hadja = ["الحاجة فاطمة", "Hadja Fatma", "f10", "جارة", "Voisine"], jeune = ["الشاب", "Un jeune", "m20", "شاب من الحومة", "Jeune du quartier"], moi = ["أنت", "Toi", "", "", ""]}
static func nom(q: String) -> String: return GENS[q][0] if GENS.has(q) else q
static func nom_fr(q: String) -> String: return GENS[q][1] if GENS.has(q) else q
var axe := Vector3.FORWARD; var maison := Vector3.INF      # sa place au bord du trottoir
var qui := ""; var a: Agent = null; var city: City; var cap := 0.0; var but := Vector3.INF; var vite := 1.25; var geste := ""; var regard := Vector3.INF; var arrive := true; var bloque := false; var colis: MeshInstance3D
static var _teint := {}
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
	var v := 0.0; var c := cap
	if but != Vector3.INF:
		var to := but - position; to.y = 0.0; var L := to.length()
		if L < 0.45 and not chemin.is_empty(): but = chemin.pop_front()
		elif L < 0.12: but = Vector3.INF; arrive = true
		else:
			c = atan2(-to.x, -to.z); v = minf(vite, 0.25 + L * 2.0); var q := position + to.normalized() * minf(v * dt, L)
			if _obstacle(position, q + to.normalized() * 0.35): v = 0.0; bloque = true; but = Vector3.INF; chemin = []; arrive = true
			elif absf(wrapf(c - rotation.y, -PI, PI)) < 0.9: q.y = city.ground_y(q + Vector3.UP * 0.5); position = q
			else: v = 0.0
	elif regard != Vector3.INF: var r := regard - position; c = atan2(-r.x, -r.z)
	rotation.y += clampf(wrapf(c - rotation.y, -PI, PI), -dt * 3.4, dt * 3.4); if but == Vector3.INF and regard != Vector3.INF: cap = rotation.y
	visible = loin < 170.0
	if a != null and bras != Vector3.INF: a.main_g = to_global(bras)
	if a != null and visible: a.regard = regard + Vector3.UP * 1.45 if regard != Vector3.INF else Vector3.INF; a.geste = geste if v < 0.2 or geste in ["tel", "donne"] else ""; a.anime(dt, v)
func _obstacle(p: Vector3, q: Vector3) -> bool:
	var z := Vector2(q.x, q.z); var o := Vector2(p.x, p.z)
	for w in city.cell(z)[0]: if w[3] != 5 and Geometry2D.segment_intersects_segment(o, z, w[0], w[1]) != null: return true
	return false
