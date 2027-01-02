class_name Hawma
extends Node3D
## Moteur de la campagne « ولد الحومة » : missions a etapes, habitants, chargement, passager, carburant, reprise et paiement unique.
## Une mission est une liste d'etapes (src/contenu). L'etape en cours, le chargement et les choix sont ecrits dans la partie a chaque point de reprise.
var game: Node; var city: City; var K: Carte; var bike: Bike; var P: Partie; var recit: Recit; var tel: Node = null
var actif := false; var cine: Cine; var marques: Marques
var M := {}; var i := -1; var S: Array = []; var st := {}      # mission, etape, etat de l'etape
var pnjs := {}; var passager: Passager = null; var rival: Rival = null; var decor: Node3D = null; var fuyard: Fuyard = null
var attente := 8.0; var offre := ""; var libre := {}      # delai avant la prochaine proposition, mission proposee, commande libre
var intr: Intrigue; var act: Action; var fige := false; var sauve_t := 0.0; var echec := false; var photo := false; var hors_t := 0.0; var indice := 0
const REPRISE := ["va", "cherche", "photo", "sonnerie", "course", "defi", "atelier", "controle", "attend", "choix", "diag", "travaux", "achat", "ordre", "finance", "poursuite", "file", "semer", "fouille", "ecoute", "cortege", "roule", "tournee", "attaque", "rattrape", "decharge"]

func setup(g: Node) -> void:
	game = g; city = g.city; K = city.K; bike = g.bike; P = Partie.new(); recit = Recit.new(); recit.h = self; g.hud.get_parent().add_child(recit); recit.set_anchors_preset(Control.PRESET_TOP_LEFT); recit.choisi.connect(_choisi)
	vie = Vie.new(self); evts = Evts.new(self); Gens.ville = city; tel = Telephone.new(); tel.h = self; tel.P = P; tel.monte_dans(g.hud.get_parent())
	intr = Intrigue.new(); add_child(intr); intr.setup(self); cine = Cine.new(); add_child(cine); cine.setup(self); marques = Marques.new(); add_child(marques); marques.setup(self); marques.visible = false; act = Action.new(); add_child(act); act.setup(self)
	bike.crashed.connect(func(): if actif: P.d.chutes = int(P.d.chutes) + 1; _choc(38.0))

## ---------------------------------------------------------------- a pied (PC)
const PARLE := ["dit", "moi", "choix", "prend", "remet", "diag", "ordre", "finance", "achat", "effet", "saut", "saut_si_pas", "equip", "local", "embauche", "revise", "rend_moto", "coupure", "meteo", "foule", "histoire_fin", "repare", "casse", "heure", "tel", "ellipse", "saut_si_riche"]
func lui() -> Vector3: return game.vis.pos if game.vis != null else bike.position
func _apres() -> Array:      # ce qui se passe sur place, avant de reprendre la route
	var L := []
	for j in range(i + 1, M.E.size()):
		L.append(M.E[j][0]); if not M.E[j][0] in PARLE: break
	return L
func _a_voir(n: Pnj) -> bool:      # cette etape se joue a pied, face a la personne
	if not Gfx.PIED or n == null or passager != null: return false
	var L := _apres(); return not (L.is_empty() or L.all(func(z): return not z in ["dit", "choix", "prend", "remet", "diag", "achat", "ordre", "finance"]) or L[-1] in ["passager", "moto", "poursuite", "roule", "rattrape", "attaque"])
func _descend_voir(n: Pnj) -> bool:
	if not Gfx.PIED or n == null or passager != null: return false
	var L := _apres(); if L.is_empty() or L.all(func(z): return not z in ["dit", "choix", "prend", "remet", "diag", "achat", "ordre", "finance"]) or L[-1] in ["passager", "moto", "poursuite", "roule", "rattrape", "attaque"]: return false
	var c := charge(); var av: bool = L.has("remet") and not c.is_empty(); var f := str(c.get("f", "")); var lo := float(c.get("lourd", 0.0))
	if not av and L.has("prend"): for j in range(i + 1, M.E.size()): if M.E[j][0] == "prend": f = str(M.E[j][1].f); lo = float(M.E[j][1].get("lourd", 0.0)); break
	return game.visite(n, av, f, lo, av or L.has("prend") or not c.is_empty())
var partis: Array = []      # ceux qu'on vient de quitter : ils restent dans la rue et rentrent a pied
func _laisse(q: String) -> void:
	var n: Pnj = pnjs[q]; if not Gfx.PIED or n.a == null or loin(n.position) > 45.0: _enleve(q); return
	pnjs.erase(q); partis.append(n)
func _sen_va(q: String) -> void:      # il quitte la scene a pied, le long du trottoir
	if not pnjs.has(q): return
	var n: Pnj = pnjs[q]; _laisse(q); if not partis.has(n): return
	var T := trottoir(n.position); var d := Vector3(T[1].z, 0, -T[1].x); if d.dot(n.position - lui()) < 0.0: d = -d
	n.geste = ""; n.regard = Vector3.INF; n.maison = Vector3.INF; n.va(trottoir(n.position + d * 12.0)[0], 1.4); n.chemin = [trottoir(n.position + d * 26.0)[0], trottoir(n.position + d * 42.0)[0]]
func _tick_partis(dt: float) -> void:
	for j in range(partis.size() - 1, -1, -1):
		var n: Pnj = partis[j]; var d := loin(n.position); n.tick(dt, d)
		if n.geste in ["signe", "parle", "montre"]: n.geste = ""
		if d > 50.0 or partis.size() > 5 and j == 0 and (game.vis == null or game.vis.n != n): partis.remove_at(j); n.queue_free(); continue
		if d > 7.0 and n.arrive: n.regard = Vector3.INF; if n.maison != Vector3.INF and n.position.distance_to(n.maison) > 0.7: n.va(n.maison)

## ---------------------------------------------------------------- partie
var garde_libre := {}      # etat de la moto du mode libre, remis en place a la sortie
func _note_libre() -> void: if garde_libre.is_empty(): garde_libre = {deg = bike.deg.pack(), teintes = bike.teintes.duplicate(), moto = bike.modele, shoe = bike.chaussure}
func apercu(neuve: bool) -> void:      # au garage : la moto de la campagne remplace celle du mode libre avant la sortie
	_note_libre(); var q := Partie.new(); if neuve or not q.charge(): q.d = Partie.neuf()
	var m := str(q.d.moto); if m != bike.modele and Bike.dispo(m): bike.teintes[m] = int(q.d.teinte.get(m, 0)); bike.build(m)
func ouvre(neuve: bool) -> void:
	if not neuve and not P.charge(): neuve = true
	if neuve: P.d = Partie.neuf()
	P.jeu = null; _note_libre()
	actif = true; game.money = int(P.d.cash); P.jeu = game; bike.deg.unpack(P.d.deg); bike.teintes = {}; for k in P.d.teinte: bike.teintes[k] = int(P.d.teinte[k])
	bike.chaussure = str(P.d.chaussure); monte(str(P.d.moto)); game.time_i = clampi(int(P.d.heure), 0, 2); if game.temps != null: game.temps.regle(float(P.d.get("h24", [8.5, 18.4, 21.75][clampi(int(P.d.heure), 0, 2)]))); vie.cale()
	game.apply_time(); game.target = null; game.gps = null; game.done = 0; game.stage = 0; bike.box_case.visible = false
	vie.P = P; tel.P = P; applique_param(); var p := game.dep as Vector3; var y: float = game.dep_yaw; var q: Array = P.d.pos
	if q.size() == 4 and Centre.dans(Vector2(q[0], q[2])): p = Vector3(q[0], q[1], q[2]); y = q[3]
	else: var z := devant(lieu("maison").pos, 26.0); p = z[0]; y = z[1]      # nouvelle partie, ou position perdue : devant la maison des parents
	game.place_bike(p, y); M = {}; i = -1; st = {}; attente = 5.0 if neuve else 6.0; offre = ""
	casque(); if neuve: vie.message("mere", "وليدي، رد بالك على روحك في الطريق. الكاسك!", "Mon fils, fais attention sur la route. Le casque !"); P.sauve()
	tel.compte(); service = false; marques.cle = ""; if neuve: game.hud.say("العب كيما تحب: دور، وصّل (J)، ولا المهمات (!)" if game.hud.desk else "العب كيما تحب: دور، وصّل من التيليفون، ولا المهمات (!)", Hud.GOLD, 7.0)
	var c: Dictionary = P.d.cours; if c.has("id") and Contenu.existe(c.id): _charge_mission(c.id); recit.fondu(0.0)
	if c.has("id") and not M.is_empty() and int(c.get("nb", -1)) != M.E.size(): c.i = 0; c.v = {}; c.charge = {}; c.erase("charge0"); c.erase("passager"); c.nb = M.E.size()      # l'histoire de cette mission a change : on la reprend au debut
	if c.has("id") and not M.is_empty(): _pas(clampi(int(c.i), 0, M.E.size() - 1), true); recit.dit("moi", "نكمّل من وين حبست", "Je reprends où je m’étais arrêté", false, 2.6)
func ferme() -> void:      # retour au menu : la campagne est ecrite, l'etat du mode libre revient
	if not actif: return
	game.coupe_visite(); sauve(true); _nettoie(); for z in partis: z.queue_free()
	partis.clear(); tel.visible = false; tel.actif = false; voisin = ""; photo = false; actif = false; marques.visible = false; fige = false; P.jeu = null; recit.tais(); recit.retire(); recit.voile = 0.0; recit.voile_but = 0.0; M = {}; bike.sec = false; bike.surcharge = 0.0
	bike.deg.unpack(garde_libre.deg); bike.teintes = garde_libre.teintes; bike.chaussure = garde_libre.shoe; bike.build(garde_libre.moto); garde_libre = {}
func sauve(force := false) -> void:
	if not actif: return
	P.d.cash = game.money; P.d.moto = bike.modele; P.d.deg = bike.deg.pack(); P.d.teinte = bike.teintes.duplicate(); P.d.chaussure = bike.chaussure; P.d.heure = game.time_i; if game.temps != null: P.d.h24 = snappedf(game.temps.h, 0.001)
	if bike.fall <= 0.0 and game.garde.chase.is_empty() and Centre.dans3(bike.position) and not (game.hangar != null and game.hangar.visible) and (force or absf(bike.v) < 30.0): P.d.pos = [snappedf(bike.position.x, 0.01), snappedf(bike.position.y, 0.01), snappedf(bike.position.z, 0.01), snappedf(bike.yaw, 0.001)]
	P.sauve()
func monte(m: String) -> void:      # change de moto : la jauge, l'usure et les degats sont propres a chacune
	if game.vis != null: game.coupe_visite()
	if not Bike.MOTOS.has(m): m = "cuxi"
	if bike.modele != m or bike.rider == null: var b := bike.box_case != null and bike.box_case.visible; bike.build(m); bike.box_case.visible = b
	else: bike.deg.charge(); bike.deg.applique()
	P.d.moto = m; if not P.d.essence.has(m): P.d.essence[m] = Partie.RESERVOIR[m] * 0.5
	bike.sec = float(P.d.essence[m]) <= 0.0

## ---------------------------------------------------------------- missions
func _charge_mission(id: String) -> void: M = Contenu.mission(id).duplicate(true); M.id = id; M.E = _aplatit(M.E)
static func _aplatit(E: Array) -> Array:      # « si » devient un saut : l'indice d'etape reste un simple nombre a sauvegarder
	var o := []
	for s in E:
		if s[0] == "tant_pauvre": var b2 := _aplatit(s[2]); o.append(["saut_si_riche", s[1], b2.size() + 1]); o.append_array(b2); o.append(["saut", -(b2.size() + 2)]); continue      # petites courses tant que la somme n'est pas reunie
		if s[0] != "si": o.append(s); continue
		var a := _aplatit(s[3]); var b := _aplatit(s[4]) if s.size() > 4 else []; o.append(["saut_si_pas", s[1], s[2], a.size() + (1 if not b.is_empty() else 0)]); o.append_array(a)
		if not b.is_empty(): o.append(["saut", b.size()]); o.append_array(b)
	return o
func V() -> Dictionary: return P.d.cours.get("v", {})
func lance(id: String) -> bool:
	if not Contenu.existe(id): return false
	_nettoie(); _charge_mission(id); libre = {}; offre = ""; echec = false; P.d.refus.erase(id); recit.annonce(M, id); P.d.cours = {id = id, nb = M.E.size(), i = 0, v = {}, charge = {}, t0 = P.d.km, chutes = P.d.chutes}; _pas(0); sauve(); return true
func abandonne() -> void:
	if M.is_empty(): return
	var id: String = M.id; _nettoie(); M = {}; P.d.cours = {}; P.d.refus[id] = int(P.d.refus.get(id, 0)) + 1; attente = 40.0; echec = false; game.hud.say("حبّست المهمة، تقدر تعاودها من التيليفون", Color.WHITE, 3.0); sauve()
func delai(o: Dictionary) -> float:      # trajet reel, marge de la mission et du chapitre, et 25 % de plus a chaque reprise de la meme etape
	return maxf(25.0, game.path_len() / 7.2 * maxf(1.3, float(o.temps)) + 14.0) * float(Dosage.TEMPS[rang()]) * (1.0 + 0.25 * mini(3, int(V().get("rep%d" % i, 0))))
func rang() -> int: return Dosage.rang(M, P)
func aise() -> bool: return V().get("aise%d" % i, false)      # etape passee apres deux echecs : plus aucune condition
func _opt() -> Dictionary: return S[-1] if not S.is_empty() and S[-1] is Dictionary else {}      # « cle » : le resultat de l'etape (1 reussie, 0 manquee) decide de la suite du recit
func _acquis() -> void: if not M.is_empty() and i + 1 < M.E.size(): P.d.cours.i = i + 1      # argent verse, dette notee : recharger la partie ne repasse jamais par cette etape
func su(k: String, v = 1) -> bool: return str(V().get(k, P.d.choix.get(k, ""))) == str(v)      # le joueur sait, ou a choisi
func _chrono(o: Dictionary) -> void: if o.has("temps") and Dosage.TEMPS[rang()] > 0.0 and not aise(): st.max = delai(o); st.reste = st.max
func rate(a: String, f: String) -> void:
	if echec or M.is_empty(): return
	V()["rep%d" % i] = int(V().get("rep%d" % i, 0)) + 1
	V().ratages = int(V().get("ratages", 0)) + 1; if not game.headless: game.snd.fail.play()
	if S[0] == "defi" and rang() == 0 and int(V()["rep%d" % i]) < 2: game.hud.say(a, Color(1, 0.75, 0.45), 2.2); _reprend(); return      # premieres lecons : on recommence aussitot, sans question
	echec = true; var L := [["نعاود من آخر نقطة", "Reprendre au dernier point"], ["نحبّس المهمة", "Abandonner la mission"]]
	if _opt().has("cle") and Contenu.genre(M.id) != "d": L.insert(1, ["كمّل القصة هكذا", "Continuer l’histoire avec cette conséquence"])
	elif int(V()["rep%d" % i]) >= 2 and Contenu.genre(M.id) != "d": L.insert(1, ["فوّت هاذ الخطوة وكمّل", "Passer cette étape et continuer"])
	recit.demande("", a, f, L)
## nouvel essai : chargement, passager et compte des chutes repartent sur une base jouable
func _reprend() -> void:
	game.coupe_visite()
	if S[0] == "defi": V().direct = true
	var c: Dictionary = P.d.cours; c.charge = c.get("charge0", {}).duplicate(true); c.chutes = int(P.d.chutes); if c.has("confort"): c.confort = maxf(80.0, float(c.confort))
	if c.charge.has("choc"): c.charge.choc = minf(float(c.charge.choc), 20.0); if c.charge.chaud: c.charge.temp = maxf(float(c.charge.temp), 64.0)
	_pas(int(c.i), true)
## deux echecs au meme endroit : l'etape est comptee comme faite, sans prime, et l'histoire continue
func _passe() -> void:
	V().passe = int(V().get("passe", 0)) + 1; V()["aise%d" % int(P.d.cours.i)] = true; _reprend(); V().erase("direct")
	match S[0]:
		"va", "travaux":
			var o: Dictionary = S[2] if S.size() > 2 else {}; if o.has("change"): var c: Dictionary = o.change; st.chg = true; _cible(lieu(c.l)); st.pnj = c.get("pnj", st.get("pnj", c.qui))      # directement a la derniere adresse
			recit.voile = 1.0; recit.voile_txt = ""; var p: Vector3 = game.target.pos if game.target != null else lieu(S[1]).pos; var z := devant(p); st.ray = rayon(p); if (z[0] as Vector3).distance_to(p) > st.ray: z[0] = p
			game.garde.remise(); game.place_bike(z[0], z[1]); V().tard = true
		"defi": V().medaille = 1; V().score = 0.0; Defis.fin(self); _suite()
		"poursuite": st.colle = 99.0; fuyard.fini = true; bike.v = 0.0; var z := devant(fuyard.position, 7.0); recit.voile = 1.0; recit.voile_txt = ""; game.place_bike(z[0], z[1])
		_: _suite()
func _choisi(k: int) -> void:
	if tel != null and tel.has_method("choisi") and tel.choisi(k): return
	if echec:
		echec = false; var passe := recit.nb == 3
		if k == 0: _reprend()
		elif passe and k == 1: _passe()
		else: abandonne()
		return
	if offre != "":
		var id := offre; offre = ""
		if k == 0: lance(id)
		else: P.d.refus[id] = int(P.d.refus.get(id, 0)) + 1; attente = 75.0; recit.dit("moi", "ماشي دروك، من بعد نشوفو", "Pas maintenant, on verra plus tard")
		return
	if evt_choix.is_valid(): var ev := evt_choix; evt_choix = Callable(); ev.call(k); return
	if M.is_empty(): return
	match S[0]:
		"choix":
			var c: Array = st.op[k]; var e: Dictionary = c[2] if c.size() > 2 else {}
			if int(e.get("cash", 0)) < 0 and P.total() < -int(e.cash): game.hud.say("ما عندكش الدراهم الكافية", Color(1, 0.5, 0.4)); _choix(); return
			if e.get("report", false): abandonne(); return      # il remet la mission a plus tard, sans rien perdre
			_effets(e); if S.size() > 5: V()[S[5]] = S[4].find(c)
			if e.has("dit"): recit.dit(e.dit[0], e.dit[1], e.dit[2]); st.rep = true
			else: _suite()
		"diag": _diag(k)
		"ordre": _ordre(k)
		"finance":
			match str(st.fi[k][2]):
				"banque": P.d.pret = int(P.d.pret) + int(int(st.man) * 1.12); P.gagne(int(st.man), "قرض من البنكة", "Prêt bancaire", true); _effets({axe = {ent = 1}, choix = {finance = "banque"}})
				"quartier": P.d.pret = int(P.d.pret) + int(st.man); P.gagne(int(st.man), "جمعية الحومة", "Tontine du quartier"); _effets({axe = {quart = 2}, choix = {finance = "quartier"}})
				"adel": P.d.pret = int(P.d.pret) + int(st.man); P.gagne(int(st.man), "تسبيق من عادل", "Avance d’Adel", true); _effets({axe = {ent = 1}, rel = {adel = 1}, choix = {finance = "adel"}})
				"r15": st.sur = true; recit.demande(S[2], "نعطيك 62 ألف على الـ R15. متأكد؟", "Je reprends ta R15 à 62 000. Tu confirmes ?", [["إيه، خذها", "Oui, prends-la"], ["لا، نخليها", "Non, je la garde"]]); st.fi = [["", "", "oui"], ["", "", "non"]]; return
				"oui":
					if bike.modele == "r15": monte("cuxi")
					P.d.motos.erase("r15"); P.gagne(62000, "الـ R15 في الصفقة", "Reprise de la R15"); P.d.choix.r15 = "vendue"; sauve(true); _finance(); return
				"non": _finance(); return
				_: abandonne(); return
			_acquis(); _suite()
		"achat":
			var paye: bool = k == 0 and P.depense(int(S[1]), S[2], S[3]); if paye and not game.headless: game.snd.coin.play()
			if paye: _acquis()
			elif k == 0: game.hud.say("ما عندكش الدراهم الكافية", Color(1, 0.5, 0.4)); _achat(); return
			else: abandonne(); return
			_suite()
func _sus(x) -> bool:      # une information, ou plusieurs a la fois
	if x is String: return su(x)
	for k in x: if not su(k): return false
	return true
func _finance() -> void:
	var man := maxi(0, int(S[1]) + 2000 - P.total()); st.man = man; if man <= 0: _suite(); return
	st.fi = [["قرض من البنكة", "Un prêt de la banque (+12 %)", "banque"], ["جمعية تاع الحومة", "La tontine du quartier", "quartier"]]
	st.fi.append(["نعطي الـ R15 في الصفقة (62 ألف)", "Je donne la R15 en reprise (62 000)", "r15"] if P.d.motos.has("r15") else ["تسبيق من عادل على الخدمة", "Une avance d’Adel sur le travail", "adel"]); st.fi.append(["نزيد نخدم ونرجع", "Je travaille encore et je reviens", "tard"])
	recit.demande(S[2], S[3] + "   (عندك %s، ناقص %s)" % [Dessin.da(P.total()), Dessin.da(man)], S[4] + " — tu as %d DZD, il manque %d DZD" % [P.total(), man], st.fi)
func _choix() -> void:      # une reponse qui coute affiche le solde ; celles qui dependent d'une information ne sortent que si elle est connue
	st.op = []; var cher := false
	for c: Array in S[4]:
		var e: Dictionary = c[2] if c.size() > 2 else {}
		if e.has("si") and not _sus(e.si) or e.has("sauf") and _sus(e.sauf) or e.has("pauvre") and P.total() >= int(e.pauvre): continue
		st.op.append(c); cher = cher or int(e.get("cash", 0)) < 0
	recit.demande(S[1], mots(S[2]) + ("   (عندك %s)" % Dessin.da(P.total()) if cher else ""), mots(S[3]) + (" — tu as %d DZD" % P.total() if cher else ""), st.op)
var evt_choix := Callable()
func _effets(e: Dictionary) -> void:
	for q in e.get("rel", {}): P.lie(q, int(e.rel[q]))
	var kx := 1.0 if not M.is_empty() and Contenu.genre(M.id) == "p" else 0.25      # les activites annexes comptent moins que la campagne dans le choix de la fin
	for a in e.get("axe", {}): P.d.axe[a] = float(P.d.axe[a]) + float(e.axe[a]) * kx
	for k in e.get("choix", {}): P.d.choix[k] = e.choix[k]
	if e.has("cash") and int(e.cash) >= 0: P.gagne(int(e.cash), e.get("mot", "مبلغ"), e.get("mot_fr", "Somme reçue"))
	elif e.has("cash"): P.depense(mini(-int(e.cash), P.total()), e.get("mot", "مصروف"), e.get("mot_fr", "Dépense"))
	for k in e.get("v", {}): V()[k] = e.v[k]
	for k in e.get("objet", []): P.d.objets[k] = int(P.d.objets.get(k, 0)) + 1; game.hud.say("عندك: " + k, Hud.GOLD, 2.2)
	if e.has("rep"): P.d.sante = clampi(int(P.d.sante) + int(e.rep), 0, 100)
	if e.has("xp"): P.d.xp = int(P.d.xp) + int(e.xp)
	for k in e.get("dette", {}): if k != "kader" or not P.d.dettes.has(k): P.d.dettes[k] = int(P.d.dettes.get(k, 0)) + int(e.dette[k])
	for k in e.get("preuve", []): if not P.d.preuves.has(k): P.d.preuves[k] = int(P.d.jour)
	if e.has("verse"): P.verse("%s-%d" % [M.get("id", "x"), i], str(e.verse[0]), int(e.verse[1]))
	if e.has("mois") and not P.d.fait.has(M.get("id", "")): P.d.mois = int(e.mois)
	for k in e.get("use", {}): P.d.use_k[k] = float(e.use[k])
	if e.has("charge"): P.d.cours.charge = {}; bike.box_case.visible = false; _retire_colis()      # la marchandise n'est plus a livrer
	if e.has("comble"):      # seulement ce qui manque pour atteindre la somme
		var n := maxi(0, int(e.comble) - P.total()); P.gagne(n, e.get("mot", "مبلغ"), e.get("mot_fr", "Somme reçue")); if e.has("pret"): P.d.pret = int(P.d.pret) + int(n * float(e.pret))
	if e.has("avance_de"):      # client qui paie d'avance selon sa confiance : autant de travail a rendre
		var n := clampi(P.rel(e.avance_de) * 450, 600, 3000) / 100 * 100; P.gagne(n, "خلاص مسبق", "Avance d’un client"); P.d.dettes.avances = int(P.d.dettes.get("avances", 0)) + n; game.hud.say("+ %s، خدمة مخلوصة مسبقا" % Dessin.da(n), Hud.GOLD, 2.6)
	if e.has("caisse"): P.d.caisse = int(P.d.caisse) + int(e.caisse)      # collecte : jamais melangee a l'argent du joueur
	if e.has("collecte"): P.d.caisse = int(P.d.caisse) + 2000 + 700 * int(P.d.choix.get("temoins", 0)) + 1500 * int(V().get("medaille", 1))
	if e.has("calcule"): P.calcule()
	if e.has("comble") or e.has("avance_de") or e.has("caisse") or e.has("collecte"): _acquis()
	if e.has("cash") or e.has("dette") or e.has("verse") or e.has("preuve"): _acquis()
func _effets_simples(e: Dictionary) -> void:      # hors mission : aucune variable d'etape
	var q := e.duplicate(); q.erase("v"); _effets(q)
func _suite() -> void:
	if M.is_empty(): return
	var o := _opt(); if o.has("cle"): V()[o.cle] = 0 if aise() else 1
	if i + 1 >= M.E.size(): _fin(); return
	_pas(i + 1)
func mots(t: String) -> String:      # {temoins}, {caisse}, {solde} : valeurs reelles de la partie
	if not t.contains("{"): return t
	return t.replace("{temoins}", str(int(P.d.choix.get("temoins", 0)))).replace("{caisse}", Dessin.da(int(P.d.caisse))).replace("{solde}", Dessin.da(P.total()))
func suite_intrigue() -> void: intr.fin(); _suite()
func _pas(n: int, reprise := false) -> void:
	if intr.actif(): intr.fin()
	if act.actif(): act.fin()
	i = n; S = M.E[n]; st = {t = 0.0}; fige = false; var c: Dictionary = P.d.cours
	if S[0] in REPRISE or n == 0: c.i = n; c.charge0 = c.get("charge", {}).duplicate(true); if not reprise: sauve()
	if reprise and c.has("passager") and passager == null: _embarque(str(c.passager))
	bike.box_case.visible = not c.get("charge", {}).is_empty()
	match S[0]:
		"tel":
			if n == 0 or M.E[n - 1][0] != "tel": _sonne()
			recit.dit(S[1], mots(S[2]), mots(S[3]), true)
		"dit":
			recit.dit(S[1], mots(S[2]), mots(S[3])); fige = absf(bike.v) < 4.0; var p := _pnj(S[1])
			if p != null: p.geste = S[4] if S.size() > 4 else "parle"; p.regard = lui()
		"moi": recit.dit("moi", mots(S[1]), mots(S[2]))
		"choix": fige = true; _choix()
		"saut": _suite_de(int(S[1]))
		"saut_si_pas":
			if str(V().get(S[1], P.d.choix.get(S[1], ""))) == str(S[2]): _suite()
			else: _suite_de(int(S[3]))
		"saut_si_riche":
			if P.total() >= int(S[1]): _suite_de(int(S[2]))
			else: _suite()
		"va":
			var l := lieu(S[1]); var o: Dictionary = S[2] if S.size() > 2 else {}; _cible(l); if o.has("pnj"): st.pnj = o.pnj
			if not aise(): V().erase("tard")
			if o.has("tard") and aise():      # arrive trop tard : ceux qui l'attendaient sont partis
				st.pnj = o.tard; st.avec = true; for q in [o.pnj] + o.get("avec", []): if q != o.tard and pnjs.has(q): _laisse(q)
			if Gfx.PIED and not st.has("pnj") and n + 1 < M.E.size() and M.E[n + 1][0] == "prend": st.pnj = "cliente" if n % 2 == 0 else "jeune"      # il y a toujours quelqu'un pour donner le colis
			_chrono(o)
		"cherche": _cherche_debut()
		"prend":
			var q: Dictionary = S[1]; c.charge = {n = q.n, f = q.f, chaud = q.get("chaud", false), fragile = q.get("fragile", false), temp = 82.0, choc = 0.0, lourd = q.get("lourd", 0.0), pile = int(q.get("pile", 0)), pile0 = int(q.get("pile", 0))}; c.charge0 = c.charge.duplicate(true); bike.box_case.visible = true; _retire_colis(); var d: Pnj = _pnj(cine.qui); if d == null: for z in pnjs: if cine.pres(pnjs[z]): d = pnjs[z]
			if not reprise and game.vis != null and game.vis.echange("prend"): fige = true; return
			if not reprise and cine.echange(d, "prend"): fige = true; return
			if not game.headless: game.snd.pick.play()
			_suite()
		"remet": _remet()
		"passager":
			var p := _pnj(S[1]); if p == null: _embarque(S[1]); _suite()
			else: p.geste = ""; p.va(_cote(1.05))
			fige = true
		"descend": _debarque(); _suite()
		"repare":
			if S[1] is String: bike.deg.repare_tout()
			else: for z in S[1]: bike.deg.repare(z)
			_suite()
		"rend_moto": P.d.motos.erase(S[1]); _suite()
		"local": P.d.local = S[1]; _suite()
		"equip": P.d.equip.append_array(S[1]); _suite()
		"embauche": P.d.perso.append(str(P.d.choix.get("meca", "jeune"))); _suite()
		"revise": P.d.use_k.erase(S[1]); P.d.usure[S[1]] = 0.0; P.d.sale[S[1]] = 0.0; bike.usure = float(P.d.usure.get(bike.modele, 0.0)); _suite()
		"diag": fige = true; st.essais = 0; _diag_menu()
		"photo": _cible(lieu(S[1]))
		"sonnerie": _sonnerie_debut()
		"meteo": game.meteo.choisit(int(S[1])); _suite()
		"heure":
			if game.temps != null:
				if game.time_i != int(S[1]): game.temps.file(Temps.REP[int(S[1])]); st.file = true; game.hud.say(["الوقت يجري... حتى للصباح", "الوقت يجري... حتى للمغرب", "الوقت يجري... حتى لليل"][int(S[1])], Hud.GOLD, 3.0)
				else: _suite()
			elif game.time_i != int(S[1]): recit.fondu(1.0, 3.0, ["في الصباح", "في المغرب", "في الليل"][int(S[1])]); st.heure = true
			else: _suite()
		"ellipse": recit.fondu(1.0, 2.2, S[1]); st.reste = 2.6; fige = true      # le temps passe ; les personnages cites ne sont plus la quand l'image revient
		"casse": bike.deg.abime(S[1], float(S[2]), Vector3(0.2, 0.6, 0), Vector3.RIGHT); _suite()
		"travaux": _travaux_debut()
		"coupure": city.courant = 0.0 if S[1] else 1.0; game.apply_time(); _suite()
		"ordre": fige = true; st.k = 0; _ordre_menu()
		"foule": _foule(int(S[1])); _suite()
		"finance":
			fige = true; _finance()
		"histoire_fin": _histoire_fin()
		"poursuite":
			if fuyard == null: fuyard = Fuyard.new(); add_child(fuyard); fuyard.prepare(self, S[1], bike.position + bike.fwd() * 8.0, float(S[2].long))
			game.target = null; game.beacon.visible = false; game.route = PackedVector3Array(); game.route_node.mesh = null
			st.reste = float(S[2].temps) * maxf(1.0, float(Dosage.TEMPS[rang()]) if rang() > 0 else 2.4); st.colle = 0.0; st.perdu = 0.0
		"atelier": _cible({name = "ورشة الدراجات", pos = _proche(game.atelier.lieux), quarter = "", fr = "Atelier moto"})
		"controle":
			var b = _barrage(); if b == null: _suite(); return
			_cible({name = "الحاجز الأمني", pos = b.pos - b.dir * 2.0, quarter = "", fr = "Barrage de police"}); b.fait = 0.0; b.vu = false; b.oblige = true
		"achat": fige = true; _achat()
		"moto":
			if not P.d.motos.has(S[1]): P.d.motos.append(S[1]); P.d.essence[S[1]] = Partie.RESERVOIR[S[1]] * 0.6
			if S.size() < 3 or S[2]: monte(S[1])
			_suite()
		"effet": _effets(S[1]); _suite()
		"attend": st.reste = float(S[1]); if S.size() > 2: recit.dit(S[2], S[3], S[4])
		"course": _course_debut()
		"defi": Defis.debut(self, S[1])
		"file", "semer", "fouille", "ecoute", "cortege": intr.debut(S)
		"roule", "tournee", "attaque", "rattrape", "decharge": act.debut(S)
		"part": _sen_va(S[1]); _suite()
		"entend":      # il parle au telephone sans savoir qu'on l'ecoute
			recit.dit(S[1], S[2], S[3]); var e := _pnj(S[1]); if e != null: e.geste = "tel"; e.regard = Vector3.INF
		"fin": _suite_de(M.E.size())
		_: push_error("etape inconnue " + str(S[0])); _suite()
func _suite_de(n: int) -> void: i += n; _suite()
func _sonne() -> void: if not game.headless and game.snd.has("tel"): game.snd.tel.play()
func _achat() -> void: recit.demande(S[4] if S.size() > 4 else "", S[2] + "   (" + Dessin.da(int(S[1])) + ")", "%s — %d DZD (tu as %d DZD)" % [S[3], int(S[1]), P.total()], [["نخلّص", "Payer"], ["نولّي من بعد", "Revenir plus tard"]])

func _fin() -> void:
	var id: String = M.id; var v := V(); var L := []; var prix := int(M.get("prix", 0)); var tip := int(v.get("tip", 0)); var xp := int(M.get("xp", 60)); var deja: bool = P.d.fait.has(id); var tag := Contenu.genre(id)
	if v.get("ratages", 0) == 0: xp = int(xp * 1.15)
	if tag == "d":      # defi : le record est garde ; chaque medaille n'est payee qu'une fois
		var o: Dictionary = {}; for e in M.E: if e[0] == "defi": o = e[1]
		var m := int(v.get("medaille", 0)); var sc := float(v.get("score", 0.0)); var a: Dictionary = P.d.defis.get(id, {}); var m0 := int(a.get("m", 0)); var mieux: bool = a.is_empty() or (sc > float(a.s) if o.k == "equilibre" else sc < float(a.s)); tip = 0; xp = 0; deja = false
		P.d.defis[id] = {m = maxi(m, m0), s = sc if mieux else float(a.s)}; prix = 0; for k in range(m0 + 1, m + 1): prix += [0, 250, 450, 800][k]; xp += int(M.xp) * k / 3
		L.append(["النتيجة", Defis.valeur(o, sc) + "  " + ["", "برونز", "فضة", "ذهب"][m]]); if mieux and not a.is_empty(): L.append(["رقم جديد", Defis.valeur(o, float(a.s)) + " ←"])
		if m > m0 and m == 3: P.d.axe.cond = float(P.d.axe.cond) + 0.25
	var ps := int(v.get("passe", 0)); if ps > 0 and tag != "d": prix = int(prix * maxf(0.25, 1.0 - 0.25 * ps) / 10.0) * 10; xp = int(xp * maxf(0.4, 1.0 - 0.2 * ps)); L.append(["خطوات ما كملتش", str(ps)])
	if v.has("rabais"): prix = int(prix * float(v.rabais) / 10.0) * 10; L.append(["تفاهم على السعر", "×%.2f" % float(v.rabais)])
	if deja: prix = prix / 4; xp = xp / 5      # rejouer une mission reste possible, sans double recompense
	var n0 := P.niveau(); P.d.fait[id] = {j = P.d.jour, r = int(v.get("ratages", 0))}; P.d.cours = {}      # notee faite avant le versement, dans la meme ecriture
	if prix > 0: P.gagne(prix, M.t, M.f); L.append(["الأجرة", "+" + Dessin.da(prix)])
	if tip > 0 and not deja: P.gagne(tip, "بقشيش", "Pourboire"); L.append(["البقشيش", "+" + Dessin.da(tip)])
	if not deja: _effets(M.get("gain", {}))
	P.d.xp = int(P.d.xp) + xp; L.append(["الخبرة", "+%d" % xp]); var n1 := P.niveau(); if n1 > n0: L.append(["المستوى", "%d  %s" % [n1, P.titre()[1]]])
	var mot := _mot_fin(); _nettoie(); var t: String = M.t; var f: String = M.f; M = {}; i = -1; S = []; attente = 14.0 if tag == "p" else 9.0
	recit.bilan = {ar = t, fr = f + " — terminé", c = Dessin.OR, t = 0.0, d = 6.0, lignes = L}; if not game.headless: game.snd.win.play()
	if not deja and tag != "d": P.d.suivis = int(P.d.suivis) + 4 + randi() % 9; vie.publie(str(Contenu.mission(id).appel[0]), "ولد الحومة كمّل «%s». صحّيت!" % t, "Mission « %s » accomplie. Bravo !" % f)
	if mot != "": recit.dit("moi", mot, "", false, maxf(4.0, recit.duree(mot)))
	sauve(); if tel != null: tel.nouvelle(id)
func _mot_fin() -> String:      # « suite » : une phrase, ou une liste [information, valeur, phrase] dont la premiere vraie est dite
	var x = M.get("suite", ""); if x is String: return x
	for z in x: if z is String or su(z[0], z[1]): return z if z is String else z[2]
	return ""
func _nettoie() -> void:
	cine.arrete()
	if not guichet.is_empty(): game.garde.pap.ferme(); guichet = {}
	evts.arrete()
	for k in pnjs.keys(): if k != voisin or not M.is_empty(): _laisse(k)
	if not pnjs.has(voisin): voisin = ""
	if passager != null: passager.queue_free(); passager = null; bike.surcharge = 0.0
	if rival != null: rival.queue_free(); rival = null
	if decor != null: decor.queue_free(); decor = null
	if fuyard != null: fuyard.queue_free(); fuyard = null
	for z in rues_f: city.centre.rouvre(z)
	rues_f.clear()
	if city.courant < 1.0: city.courant = 1.0; game.apply_time()
	if recit.voile_but > 0.0: recit.fondu(0.0, 2.0)      # une mission quittee pendant un fondu ne laisse pas l'ecran noir
	intr.fin(); act.fin(); Defis.fin(self); photo = false; fige = false; recit.retire(); recit.tais(); bike.box_case.visible = false; game.target = null; game.beacon.visible = false; game.route = PackedVector3Array(); game.route_node.mesh = null; for b in game.garde.posts: b.oblige = false
	if game.snd.has("tel_perdu") and not game.headless: game.snd.tel_perdu.stop()

## ---------------------------------------------------------------- lieux
func lieu(n) -> Dictionary:
	if n is Dictionary: return n
	for q in city.places: if q.name == n or q.get("genre", "") == n: return q
	match n:
		"cour": var a := Centre.trace()[0]; return {name = "ساحة الموتو", fr = "Cour du quai", pos = Vector3(a.x, 0, a.y), quarter = "الرصيف"}
		"station": return {name = "محطة البنزين", fr = "Station-service", pos = Centre.POMPE, quarter = "الرصيف"}
		"atelier": return {name = "ورشة مراد", fr = "Atelier de Mourad", pos = game.atelier.lieux[0].pos, quarter = ""}
		"maison": return lieu("عمارة الوالدين")
		"local": return lieu(P.d.local if P.d.local != "" else "كراج قديم")
	push_error("lieu inconnu " + str(n)); return city.places[0]
func devant(p: Vector3, recul := 0.0) -> Array:      # [point sur la voie de droite, cap] pres d'un lieu
	K.ouvertes = true; var A := K.nearest(Vector2(p.x, p.z), [], p.y); K.ouvertes = false; var d: Vector2 = A[6]
	if K.drapeau(A[0], false) & 9: d = -d
	var c: Vector2 = A[3] - d * recul; var q := K.nearest(c, [], p.y); c = q[3]; d = (q[6] as Vector2) * signf((q[6] as Vector2).dot(d)); c += Vector2(-d.y, d.x) * minf(1.5, K.half(q[0]) * 0.42); return [Vector3(c.x, K.height(c.x, c.y), c.y), atan2(-d.x, -d.y)]
func accessible(p: Vector3) -> bool: var z: Vector3 = devant(p)[0]; return Vector2(z.x - p.x, z.z - p.z).length() < 12.0 and absf(z.y - p.y) < 3.0
func _proche(L: Array) -> Vector3:
	var b: Vector3 = L[0].pos; for l in L: if l.pos.distance_to(bike.position) < b.distance_to(bike.position): b = l.pos
	return b
func _barrage():
	var b = null; for q in game.garde.posts: if b == null or q.pos.distance_to(bike.position) < b.pos.distance_to(bike.position): b = q
	return b
func _cible(l: Dictionary, balise := true) -> void: game.gps = null; game.target = l; game.beacon.position = l.pos; game.beacon.visible = balise; game._reroute()
## point du trottoir devant un lieu : [trottoir, sens vers la chaussee]
func trottoir(p: Vector3) -> Array:
	K.ouvertes = true; var A := K.nearest(Vector2(p.x, p.z), [], p.y); K.ouvertes = false
	if A.is_empty(): return [p, Vector3.FORWARD]
	var d: Vector2 = A[6]; var n := Vector2(-d.y, d.x); var s := signf((Vector2(p.x, p.z) - A[3]).dot(n)); if s == 0.0: s = 1.0
	if Gfx.PIED and A[4] > 16.0:      # superette, station : sur une esplanade loin de la rue, la personne attend sur place
		for a in 8: var z := Vector2(p.x, p.z) + n.rotated(a * PI / 4.0) * s * 2.6; if not city.blocked(Vector2(p.x, p.z), z): return [Vector3(z.x, p.y, z.y), Vector3(p.x - z.x, 0, p.z - z.y).normalized()]
	var q: Vector2 = A[3] + n * s * (K.half(A[0]) + 0.75); if not Gfx.PIED or _hors_chaussee(q, p.y): return [Vector3(q.x, p.y, q.y), Vector3(-n.x * s, 0, -n.y * s)]
	for l: float in [5.0, -5.0, 9.0, -9.0, 13.0, -13.0, 18.0, -18.0, 24.0, -24.0]:      # pres d'un carrefour, ce point tomberait sur l'autre rue : on longe jusqu'a un vrai trottoir
		for c: float in [s, -s]:
			var z: Vector2 = A[3] + d * l + n * c * (K.half(A[0]) + 0.75); if _hors_chaussee(z, p.y) and not city.blocked(A[3] + d * l, z): return [Vector3(z.x, p.y, z.y), Vector3(-n.x * c, 0, -n.y * c)]
	return [Vector3(q.x, p.y, q.y), Vector3(-n.x * s, 0, -n.y * s)]
## la place la plus proche de p ou personne ne se tient, le long du trottoir : sur la terre ferme, sans mur ni voiture entre les deux
func libre_a(p: Vector3, vers: Vector3, moi: Pnj = null, pas := 2.1) -> Vector3:
	if not Pnj.prise(p, moi) and not _passant(p) and (not Gfx.PIED or _hors_chaussee(Vector2(p.x, p.z), p.y)): return p
	var ax := vers.cross(Vector3.UP).normalized(); if ax.length() < 0.5: ax = Vector3.RIGHT
	for strict in [true, false]:
		for o: float in [1.0, -1.0, 0.62, -0.62, 1.6, -1.6, 2.3, -2.3, 3.2, -3.2, 4.4, -4.4]:
			for rec: float in [0.0, 0.7]:
				var z := p + ax * o * pas - vers * rec; z.y = city.ground_y(z + Vector3.UP * 0.6); if absf(z.y - p.y) > 0.7 or Pnj.prise(z, moi) or city.blocked(Vector2(p.x, p.z), Vector2(z.x, z.z)) or game._in_car(z + Vector3.UP * 0.4): continue
				if strict and (_passant(z) or Gfx.PIED and not _hors_chaussee(Vector2(z.x, z.z), p.y)): continue
				return z
	return p
func _passant(p: Vector3) -> bool:      # un passant arrete a cet endroit
	for q in game.life.peds: if q.et == 1 and absf(q.pos.y - p.y) < 1.6 and Vector2(q.pos.x - p.x, q.pos.z - p.z).length() < 0.9: return true
	return false
func debout(n: Pnj, p: Vector3, vers: Vector3) -> void:      # sa place a lui, jamais celle d'un autre
	var z := libre_a(p, vers, n); z.y = city.ground_y(z + Vector3.UP * 0.6); n.position = z; n.maison = z
## personne ne reste plante au milieu de la rue : au bout de deux secondes, il rejoint le trottoir
var _ru := 0.0; var _rd := {}
func _degage_rue(dt: float) -> void:
	_ru -= dt; if _ru > 0.0 or not Gfx.PIED: return
	_ru = 0.5; if cine.on: _rd.clear(); return
	for n: Pnj in Pnj.tous:
		if not is_instance_valid(n) or n.but != Vector3.INF or game.vis != null and game.vis.n == n or loin(n.position) > 110.0: continue
		var i := n.get_instance_id(); if not K.sur_chaussee(Vector2(n.position.x, n.position.z), -0.45, n.position.y): _rd.erase(i); continue
		_rd[i] = int(_rd.get(i, 0)) + 1; if _rd[i] >= 4: _rd.erase(i); var T := trottoir(n.position); if T[0].distance_to(n.position) < 30.0: n.maison = T[0]; n.va(T[0], 1.5)
var _ec := 0.0
func _ecarte(dt: float) -> void:      # filet : deux personnes trop serrees, celle qui n'est pas dans la scene fait quelques pas
	_ec -= dt; if _ec > 0.0: return
	_ec = 0.4; var oc: Array = [cine.X.get("n", null), game.vis.n if game.vis != null else null, guichet.get("n", null), _pnj(str(S[1])) if S.size() > 1 and S[1] is String else null, _pnj(str(st.get("pnj", ""))), game.cli]
	var L: Array = pnjs.values() + partis + game.clis
	for a in L.size():
		for b in range(a + 1, L.size()):
			var m: Pnj = L[a]; var n: Pnj = L[b]; if absf(m.position.y - n.position.y) > 1.6 or Vector2(m.position.x - n.position.x, m.position.z - n.position.z).length() > 0.78: continue
			if m.but != Vector3.INF or n.but != Vector3.INF: continue
			var q := n if not n in oc else m; if q in oc and (not cine.X.is_empty() or game.vis != null and is_same(game.vis.n, q)): continue
			q.maison = Vector3.INF; var z := libre_a(q.position, trottoir(q.position)[1], q, 1.5); if z.distance_to(q.position) > 0.4: q.va(z, 1.1); q.maison = z
func _hors_chaussee(z: Vector2, y: float) -> bool:
	var B := K.nearest(z, [], y); return B.is_empty() or B[4] > K.half(B[0]) + 0.35
func _cote(k: float) -> Vector3:      # a cote de la moto, du cote du trottoir le plus proche
	var T := trottoir(bike.position); var r := bike.fwd().cross(Vector3.UP); var s := 1.0 if r.dot(T[0] - bike.position) >= 0.0 else -1.0; return bike.position + r * s * k

## ---------------------------------------------------------------- habitants
func _pnj(q: String) -> Pnj: return pnjs.get(q, null)
func amene(q: String, p: Vector3, y := INF) -> Pnj:
	if q == voisin and pnjs.has(q) and pnjs[q].position.distance_to(p) > 12.0: _enleve(q); voisin = ""      # il est attendu ailleurs : jamais deux fois le meme personnage
	if q == voisin: voisin = ""
	if pnjs.has(q) and Gfx.PIED and q in ["client", "cliente", "jeune", "vieux", "hadja"] and pnjs[q].position.distance_to(p) > 70.0: _laisse(q)
	if pnjs.has(q): return pnjs[q]
	for n in partis:
		if n.qui == q and n.position.distance_to(p) < 16.0: partis.erase(n); pnjs[q] = n; return n
	var T := trottoir(p); var n := Pnj.new(); add_child(n); n.pose(city, q, T[0], atan2(-T[1].x, -T[1].z) if y == INF else y); debout(n, T[0], T[1]); pnjs[q] = n; return n
func _enleve(q: String) -> void: if pnjs.has(q): pnjs[q].queue_free(); pnjs.erase(q)
func _retire_colis() -> void: for q in pnjs: pnjs[q].pose_colis()
func _embarque(q: String) -> void:
	_enleve(q); passager = Passager.new(); bike.chassis.add_child(passager); passager.monte(bike, q); bike.surcharge = 68.0; P.d.cours.passager = q; P.d.cours.confort = float(P.d.cours.get("confort", 100.0))
func _debarque() -> void:
	if passager == null: return
	var q := passager.qui; passager.queue_free(); passager = null; bike.surcharge = 0.0; P.d.cours.erase("passager"); var n := Pnj.new(); add_child(n); n.pose(city, q, _cote(0.95), bike.yaw); n.regard = bike.position; pnjs[q] = n; var T := trottoir(bike.position); n.va(libre_a(T[0], T[1], n)); V().tip = int(V().get("tip", 0)) + int(maxf(0.0, float(P.d.cours.get("confort", 100.0)) - 40.0) * 5.0)

## ---------------------------------------------------------------- chargement
func charge() -> Dictionary: return P.d.cours.get("charge", {}) if not M.is_empty() else libre.get("charge", {})
var _fr := 0.0
func _choc(n: float) -> void:
	var r := rang(); n *= float(Dosage.CHOC[r]) if not M.is_empty() else 0.6; var doux := r == 0 or not M.is_empty() and aise()      # premier chapitre : la marchandise souffre, elle ne casse jamais
	var c := charge(); if not c.is_empty(): c.choc = minf(70.0 if doux else 100.0, float(c.choc) + n * (1.4 if c.fragile else 0.55))
	if passager != null: P.d.cours.confort = maxf(52.0 if doux else 0.0, float(P.d.cours.confort) - n * 0.8)
var _hf := 0.0; var _ab := 0.0
func _suivi_charge(dt: float) -> void:
	if bike.hit_force > 2.0 and _hf <= 0.0: _hf = 0.5; _choc(minf(45.0, bike.hit_force * 3.2))
	_hf = maxf(0.0, _hf - dt); _ab = maxf(0.0, _ab - dt)
	_fr = _fr + dt if bike.acc < -8.8 and bike.v > 13.0 else 0.0      # freinage d'urgence tenu
	if _ab <= 0.0 and (absf(bike.zfv) > 1.5 or bike.wheelie > 0.25 or _fr > 0.7): _ab = 0.7; _fr = 0.0; _choc(2.5 if bike.wheelie <= 0.25 else 7.0)
	var c := charge(); if not c.is_empty() and c.chaud: c.temp = maxf(18.0, float(c.temp) - dt * (0.17 + 0.16 * game.meteo.I * game.meteo.local.z))
static func note_charge(c: Dictionary) -> float:      # 0 a 1 : ce que le client pense de l'etat du colis
	var k := 1.0 - clampf(float(c.choc) / 100.0, 0.0, 1.0) * 0.75; if c.chaud: k *= clampf((float(c.temp) - 32.0) / 38.0, 0.15, 1.0)
	if int(c.get("pile0", 0)) > 0: k *= 0.45 + 0.55 * float(c.pile) / float(c.pile0)
	return k
func _remet() -> void:
	var c := charge(); var q: String = S[1]; var n := _pnj(q); if c.is_empty(): _suite(); return
	var k := note_charge(c); V().note = k; var tip := int(roundf(float(S[2] if S.size() > 2 else 300) * k / 10.0)) * 10; var tard: bool = V().get("tard", false); V().erase("tard"); if tard: tip = 0
	V().intact = 1 if k > 0.38 and not tard else 0; if tard or k <= 0.38: V().abime = int(V().get("abime", 0)) + 1
	V().tip = int(V().get("tip", 0)) + tip; P.d.cours.charge = {}; bike.box_case.visible = false; if not game.headless: game.snd.pick.play()
	if n != null: n.regard = lui(); if not (game.vis != null and game.vis.echange("remet", tip > 0)) and not cine.echange(n, "remet", tip > 0): n.porte(); n.geste = "donne"
	var L := [["يعطيك الصحة، كلش مليح!", "Que Dieu te donne la santé, tout est parfait !"], ["صحّيت خويا، شوية متخبّط بصح معليش", "Merci mon frère, un peu secoué mais ça va"], ["واش هذا؟ راه تخبّط كامل...", "C’est quoi ça ? Tout a pris des coups…"]]
	if c.chaud: L = [["سخونة كيما خرجت من الفور! يعطيك الصحة", "Chaude comme à la sortie du four ! Merci"], ["بردت شوية، بصح معليش", "Un peu refroidie, mais ça va"], ["باردة ومتخبطة... خسارة", "Froide et secouée… dommage"]]
	var z: Array = ["وصلت بعد الوقت... هاذ المرة بلا بقشيش", "Tu arrives après l’heure… pas de pourboire cette fois"] if tard else L[0 if k > 0.72 else 1 if k > 0.38 else 2]; fige = true; recit.dit(q, z[0], z[1]); st.rep = true

## ---------------------------------------------------------------- chaque image
func arrete() -> bool: return absf(bike.v) < 1.2 and bike.fall <= 0.0
func loin(p: Vector3) -> float: var o: Vector3 = game.vis.pos if game.libre_a_pied() else bike.position; return Vector2(p.x - o.x, p.z - o.z).length()
func tick(dt: float) -> void:
	if not actif: return
	_essence(dt); _limite(dt); vie.tick(dt); _rencontres(dt); _services(dt)
	if evts != null: evts.tick(dt)
	for q in pnjs:
		var z: Pnj = pnjs[q]; z.tick(dt, loin(z.position)); if z.a != null: z.a.parle = recit.qui == q and recit.parle() and not recit.appel
	if not partis.is_empty(): _tick_partis(dt)
	_ecarte(dt); _degage_rue(dt)
	cine.tick(dt); marques.tick(dt)
	if passager != null: passager.tick(dt)
	if rival != null: rival.tick(dt)
	sauve_t += dt; if sauve_t > 45.0 and bike.fall <= 0.0 and arrete(): sauve_t = 0.0; sauve()
	game.route_t += dt; if game.route_t > 0.3 and game.target != null: game.route_t = 0.0; game._follow()
	if game.gps != null and loin(game.gps.pos) < 24.0:
		game.hud.say("وصلت: " + game.gps.name, Hud.GOLD); game.gps = null
		if game.target == null: game.route = PackedVector3Array(); game.route_node.mesh = null
		else: game._reroute()
	_deverrouille(dt)
	if game.vis != null and not M.is_empty() and S[0] == "controle": game.vis.repart(); return      # main.gd retient la moto tant qu'il est a pied : fige ne doit pas lui survivre
	if not M.is_empty() and not echec and S[0] == "controle": _controle(dt); return      # l'etape suit le controle lui-meme
	if not guichet.is_empty(): _guichet(dt); return
	if game.garde.en_controle() or echec: return
	_suivi_charge(dt)
	if game.vis != null and not (game.libre_a_pied() and (M.is_empty() and not libre.is_empty() or not M.is_empty() and S[0] in ["va", "cherche", "file", "fouille", "ecoute", "entend", "decharge"])):      # a pied : la suite attend qu'il soit remonte en selle, sauf s'il va voir quelqu'un a pied
		if M.is_empty() and libre.is_empty() and not recit.parle(): game.vis.repart()
		if not M.is_empty() and not st.has("vient") and not st.has("joint") and (not S[0] in PARLE or S[0] == "tel"):
			game.vis.repart()
			if S[0] != "tel": return
		if M.is_empty() and libre.is_empty(): return
	if M.is_empty(): _entre_missions(dt); return
	st.t += dt; var c := charge()
	if not c.is_empty() and float(c.choc) >= 100.0: rate("السلعة تكسّرت كامل! لازم تعاود", "La marchandise est détruite ! Il faut recommencer"); return
	if passager != null and float(P.d.cours.confort) <= 0.0: rate("حبّس! ما نزيدش نركب معاك هكذا!", "Arrête ! Je ne monte plus avec toi comme ça !"); return
	match S[0]:
		"tel", "moi": if not recit.parle(): _suite()
		"entend":
			if not recit.parle():
				var e := _pnj(S[1]); if e != null: e.geste = ""
				_suite()
		"dit":
			var p := _pnj(S[1]); if p != null: p.regard = lui()
			if not recit.parle():
				if p != null: p.geste = ""
				_suite()
		"prend": if cine.X.is_empty() and not (game.vis != null and game.vis.occupe()): fige = false; _suite()
		"remet":
			if st.get("rep", false) and not recit.parle() and cine.X.is_empty() and not (game.vis != null and game.vis.occupe()):
				if game.vis == null: _retire_colis()
				_suite()
		"choix": if st.get("rep", false) and not recit.parle(): _suite()
		"va", "travaux": _va(dt)
		"poursuite": _poursuite(dt)
		"ordre": if st.get("rep", false) and not recit.parle(): st.rep = false; _ordre_menu()
		"histoire_fin": if st.get("rep", false) and not recit.parle(): _histoire_suite()
		"cherche": _cherche(dt)
		"passager":
			var p := _pnj(S[1]); if p == null: return
			if p.arrive and st.t > 0.6: _embarque(S[1]); _suite()
		"diag":
			if st.get("rep", false) and not recit.parle():
				st.rep = false
				if st.get("ok", false): _suite()
				else: _diag_menu()
		"photo": _photo(dt)
		"sonnerie": _sonnerie(dt)
		"heure":
			if st.has("file"):
				if game.temps.vers < 0.0: st.erase("file"); P.d.heure = game.time_i; _suite()
			elif recit.voile >= 1.0 and st.has("heure"): st.erase("heure"); heure(int(S[1])); recit.fondu(0.0, 1.4); _suite()
		"atelier":
			var D: Degats = bike.deg; if S[1] is String and D.liste().is_empty() and not D.usee() or S[1] is Array and S[1].all(func(z): return D.g(z) <= 0.02): _suite()
		"controle": _controle(dt)
		"attend": st.reste -= dt; if st.reste <= 0.0: _suite()
		"ellipse":
			st.reste -= dt
			if st.reste <= 1.2 and not st.has("ote"):
				st.ote = true; for q in (S[2] if S.size() > 2 else []): _enleve(q)
			if st.reste <= 0.0: recit.fondu(0.0, 1.2); _suite()
		"course": _course(dt)
		"defi": Defis.tick(self, dt)
		"file", "semer", "fouille", "ecoute", "cortege": intr.tick(dt)
		"roule", "tournee", "attaque", "rattrape", "decharge": act.tick(dt)
func verbalise(f: int, m: String) -> void: P.d.amendes.append({n = f * (1 if vie.assuree(bike.modele) else 2), m = m if m != "" else "مخالفة مرورية", j = int(P.d.jour)}); if tel != null: tel.nouvelle("amende")
func heure(n: int) -> void: game.time_i = n; P.d.heure = n; game.apply_time()

## pendant le trajet : appels, et parfois un client qui change d'adresse
func _en_route(o: Dictionary, d: float) -> void:
	if not st.has("d0"): st.d0 = maxf(60.0, d); st.ra = 0
	var u: float = 1.0 - d / st.d0; if recit.parle() or not recit.choix.is_empty() or game.garde.chase.size() > 0: return
	var A: Array = o.get("radio", []); if int(st.ra) < A.size() and u > float(A[st.ra][0]): var z: Array = A[st.ra]; st.ra += 1; _sonne(); recit.dit(z[1], z[2], z[3], true); return
	if o.has("change") and not st.has("chg") and u > float(o.change.a):
		var c: Dictionary = o.change; st.chg = true; _sonne(); recit.dit(c.qui, c.ar, c.fr, true); if st.has("pnj") and pnjs.has(st.pnj): _enleve(st.pnj)
		_cible(lieu(c.l)); st.pnj = c.get("pnj", st.get("pnj", c.qui)); st.ray = rayon(game.target.pos); st.d0 = maxf(60.0, loin(game.target.pos)); _chrono(o)
func rayon(p: Vector3) -> float:      # certains lieux sont en retrait : s'arreter sur la chaussee, juste devant, doit suffire
	var z: Vector3 = devant(p)[0]; return clampf(Vector2(z.x - p.x, z.z - p.z).length() + 4.5, 7.0, 15.0)
func _va(dt: float) -> void:
	if st.has("vient"):      # il vient jusqu'a la moto
		st.va_t += dt; var v := _pnj(st.vient)
		if game.vis != null and not game.vis.place() and (st.va_t < 40.0 or game.vis is Balade): return
		if game.vis == null and st.get("pied", false): st.erase("vient"); st.erase("pied"); fige = false; return      # il est remonte sans lui parler : on recommence
		if game.vis != null or v == null or v.arrive or st.va_t > 14.0 or not arrete(): fige = false; st.erase("vient"); _suite()
		return
	var l: Dictionary = game.target if game.target != null else lieu(S[1]); var o: Dictionary = S[2] if S.size() > 2 else {}; var d := loin(l.pos)
	if st.has("pnj") and d < 160.0 and not pnjs.has(st.pnj): var n := amene(st.pnj, l.pos); if o.get("porte", false): n.porte()
	if d < 150.0 and o.has("avec") and not st.has("avec"): st.avec = true; for q in o.avec: amene(q, l.pos)
	if st.has("pnj") and pnjs.has(st.pnj): var n: Pnj = pnjs[st.pnj]; n.regard = bike.position if d < 40.0 else Vector3.INF; if not o.get("porte", false): n.geste = "signe" if d < 45.0 and d > 7.0 else ""
	if st.has("reste"): st.reste -= dt; if st.reste <= 0.0: rate(o.get("rate", "فات الوقت"), o.get("rate_fr", "Trop tard")); return
	if o.has("doux") and float(P.d.cours.get("confort", 100.0)) < float(o.doux): rate("بالعقل! راني خايف", "Doucement ! J’ai peur"); return
	if o.has("vmax") and absf(bike.v) * 3.6 > float(o.vmax) + 6.0: st.trop = float(st.get("trop", 0.0)) + dt; if game.hud.msg_t <= 0.0: game.hud.say("خفّف! ما تفوتش %d" % int(o.vmax), Color(1, 0.6, 0.4), 1.0)
	if st.get("trop", 0.0) > float(Dosage.TROP[rang()]) and not aise(): rate("سقت بزاف السرعة", "Tu as roulé trop vite"); return
	if o.has("chutes") and int(P.d.chutes) - int(P.d.cours.chutes) > int(o.chutes) + int(Dosage.CHUTES[rang()]) and not aise(): rate("طحت! الاتفاق كان بلا حادث", "Chute ! Le contrat était sans incident"); return
	if not st.has("ray"): st.ray = rayon(l.pos)
	if o.has("radio") or o.has("change"): _en_route(o, d); if game.target != null and not is_same(game.target, l): return      # nouvelle adresse
	if o.get("passe", false) and d < maxf(float(o.get("r", 11.0)), st.ray): _suite(); return      # point de passage : inutile de s'arreter
	if d < maxf(float(o.get("r", 7.0)), st.ray) and bike.fall <= 0.0:
		if arrete():
			if st.has("pnj") and _a_voir(_pnj(st.pnj)) and game.invite(_pnj(st.pnj)): return      # F : il descend, E : il reste en selle
			if st.has("pnj") and pnjs.has(st.pnj): var n: Pnj = pnjs[st.pnj]; n.geste = "salut" if not o.get("porte", false) else "donne"
			game.beacon.visible = false; game.target = null; game.route = PackedVector3Array(); game.route_node.mesh = null
			if st.has("pnj") and _descend_voir(_pnj(st.pnj)): _pnj(st.pnj).geste = "donne" if o.get("porte", false) else ""; st.vient = st.pnj; st.va_t = 0.0; st.pied = game.vis is Balade; fige = true; return
			if st.has("pnj") and not o.get("porte", false) and cine.approche(_pnj(st.pnj)): st.vient = st.pnj; st.va_t = 0.0; fige = true; return
			_suite()
		elif game.hud.msg_t <= 0.0: game.hud.say("احبس هنا", Color.WHITE, 0.6)

## ---- retrouver un client avec une indication orale : deux endroits se ressemblent, l'indication depend de la position reelle
static func cote_ar(b: Vector3, f: Vector3, p: Vector3) -> Array:
	var d := p - b; d.y = 0.0; var x := d.dot(f.cross(Vector3.UP)); var z := d.dot(f)
	if z < -absf(x): return ["وراك", "derrière toi"]
	if absf(x) < z * 0.35: return ["قدّامك", "devant toi"]
	return ["على يمينك", "sur ta droite"] if x > 0.0 else ["على يسارك", "sur ta gauche"]
func _cherche_debut() -> void:
	var o: Dictionary = S[1]; var A: Array = o.l; if not V().has("bon"): V().bon = int(o.get("bon", randi() % A.size()))
	var L := A.map(func(n): return lieu(n)); st.L = L; st.bon = L[int(V().bon) % L.size()]; st.dit = false; st.faux = {}; st.arret = 0.0; st.aide = int(V().get("aide", 0)); var c := Vector3.ZERO; for l in L: c += l.pos / L.size()
	_cible({name = o.n, fr = o.f, pos = c, quarter = "", vague = true}, false); amene(o.qui, st.bon.pos); amene("vendeur", (L[0] if st.bon != L[0] else L[1]).pos)
	if decor == null: decor = Node3D.new(); add_child(decor); for l in L: _devanture(l, is_same(l, st.bon), o)
func _devanture(l: Dictionary, bon: bool, _o: Dictionary) -> void:      # store tendu et arbre en bac : bleu pour le bon, vert pour l'autre
	var T := trottoir(l.pos); var n := Node3D.new(); decor.add_child(n); var p: Vector3 = T[0] - T[1] * 1.5; p.y = city.ground_y(p + Vector3.UP * 0.5); n.transform = Transform3D(Basis.looking_at(T[1], Vector3.UP), p); var g := Geo.new(); var M2: Dictionary = city.M; var c := Color(0.03, 0.12, 0.52) if bon else Color(0.03, 0.30, 0.10)
	for k in 8: g.box(M2.paint, Vector3(-1.4 + k * 0.4, 2.62, -0.35), Vector3(0.4, 0.05, 1.5), c if k % 2 == 0 else Color(0.85, 0.85, 0.82)); g.box(M2.paint, Vector3(-1.4 + k * 0.4, 2.48, -1.09), Vector3(0.4, 0.26, 0.03), c if k % 2 == 0 else Color(0.85, 0.85, 0.82))
	for x in [-1.55, 1.55]: g.tube(M2.metal, Vector3(x, 0, -1.02), Vector3(x, 2.6, -1.02), 0.025, 0.025, 6, Color(0.4, 0.4, 0.42))
	g.box(M2.beton, Vector3(-2.3, 0.25, -0.6), Vector3(0.6, 0.5, 0.6), Color(0.55, 0.53, 0.5)); g.tube(M2.paint, Vector3(-2.3, 0.5, -0.6), Vector3(-2.3, 1.7, -0.6), 0.05, 0.035, 8, Color(0.16, 0.09, 0.04))
	var fe := SphereMesh.new(); fe.radius = 0.62; fe.height = 1.15; fe.radial_segments = 14; fe.rings = 8; var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.05, 0.16, 0.035); fm.roughness = 0.95; var mi := MeshInstance3D.new(); mi.mesh = fe; mi.material_override = fm; mi.position = Vector3(-2.3, 2.05, -0.6); n.add_child(mi); g.node(n, true, 160.0)
func aide() -> void:      # touche I : le joueur demande une indication
	if M.is_empty() or S[0] != "cherche" or recit.parle(): return
	st.aide += 1; V().aide = st.aide; var o: Dictionary = S[1]; var ru := Centre.rue(Vector2(st.bon.pos.x, st.bon.pos.z), 90.0); var c := cote_ar(bike.position, bike.fwd(), st.bon.pos)
	if st.aide == 1: recit.dit(o.qui, "راني قريب من %s، راك تشوف الستار؟" % (ru.n if not ru.is_empty() else "الساحة"), "Je suis près de %s, tu vois le store ?" % (ru.f if not ru.is_empty() else "la place"), true)
	else: recit.dit(o.qui, "المحل راه %s، على حوالي %d ميترو" % [c[0], int(loin(st.bon.pos) / 10.0) * 10], "Le commerce est %s, à environ %d m" % [c[1], int(loin(st.bon.pos) / 10.0) * 10], true)
func _cherche(dt: float) -> void:
	var o: Dictionary = S[1]; var d := loin(st.bon.pos); var n: Pnj = pnjs[o.qui]; n.regard = bike.position if d < 60.0 else Vector3.INF
	if game.target != null and loin(game.target.pos) < float(o.get("r", 90.0)): game.target = null; game.route = PackedVector3Array(); game.route_node.mesh = null; recit.dit(o.qui, o.ar1, o.fr1, true)
	if pnjs.has("vendeur"): pnjs.vendeur.regard = bike.position if loin(pnjs.vendeur.position) < 14.0 else Vector3.INF
	if d < 46.0 and not st.dit and not recit.parle():
		st.dit = true; var c := cote_ar(bike.position, bike.fwd(), n.position); recit.dit(o.qui, "راني تحت الستار لزرق، شوف %s" % c[0], "Je suis sous le store bleu, regarde %s" % c[1], true)
	if not st.has("joint"): n.geste = "signe" if st.dit and d < 50.0 else "tel"
	if st.has("joint"):
		if game.vis != null:
			if game.vis.place(): _enchaine_client(n)
			return
		if st.get("pied", false): st.erase("joint"); st.erase("pied"); st.arret = 0.0; fige = false; return
		if n.arrive: _enchaine_client(n); return
		if loin(st.bon.pos) > 26.0: st.erase("joint"); n.va(st.maison)
		return
	if not arrete(): st.arret = 0.0; return
	st.arret += dt
	if d < 17.0 and st.arret > 0.5 and _a_voir(n) and game.invite(n): return
	if d < 17.0 and st.arret > 0.5 and _descend_voir(n): st.maison = n.position; st.joint = true; st.pied = game.vis is Balade; n.geste = ""; fige = true; return
	if d < 17.0 and st.arret > 0.5: st.maison = n.position; st.joint = true; n.geste = ""; n.va(_cote(1.15), 1.5); return      # il vient au bord du trottoir
	for l in st.L:
		if is_same(l, st.bon) or loin(l.pos) > 11.0 or st.faux.has(l.name) or st.arret < 0.8: continue
		st.faux[l.name] = true; pnjs.vendeur.geste = "parle"; recit.dit("vendeur", "ماشي هنا خويا، أنا ما طلبت والو. شوف الحانوت لاخر", "Pas ici mon frère, je n’ai rien commandé. Va voir l’autre commerce")
func _enchaine_client(n: Pnj) -> void:
	n.regard = lui(); st.erase("joint")
	if n.bloque and game.vis == null: recit.dit(S[1].qui, "ما نقدرش نوصل ليك، حطها على الرصيف نديها", "Je n’arrive pas jusqu’à toi, pose-la sur le trottoir, je la prends")
	V().tip = int(V().get("tip", 0)) + maxi(0, 120 - 60 * int(st.aide)); _suite()

## ---- travaux sur le trajet : une rue de l'itineraire ferme, un autre chemin existe toujours
var rues_f: Array = []
func ferme_sur_trajet(but: Vector3, mini_d := 90.0, maxi_d := 420.0) -> int:
	var f := bike.fwd(); var A := K.route(Vector2(bike.position.x, bike.position.z), Vector2(but.x, but.z), Vector2(f.x, f.z), bike.position.y); var L0 := 0.0; for i in A.size() - 1: L0 += A[i].distance_to(A[i + 1])
	var s := 0.0; var vu := {}
	for i in A.size() - 1:
		s += A[i].distance_to(A[i + 1]); if s < mini_d or s > minf(maxi_d, L0 - 60.0): continue
		var q := K.nearest(A[i], [0, 2, 7]); if q.is_empty() or q[4] > 5.0 or vu.has(q[0]): continue
		var e: int = q[0]; vu[e] = true; if Centre.libre[e] == 0 or K.elen[e] < 22.0 or K.en[e * 2] == K.en[e * 2 + 1] or city.places.any(func(z): return Vector2(z.pos.x, z.pos.z).distance_to(q[3]) < 26.0): continue
		var a := K.en[e * 2]; var b := K.en[e * 2 + 1]; if not K.nav.are_points_connected(a, b): continue
		K.nav.disconnect_points(a, b); var B := K.route(Vector2(bike.position.x, bike.position.z), Vector2(but.x, but.z), Vector2(f.x, f.z), bike.position.y); var L1 := 0.0; for j in B.size() - 1: L1 += B[j].distance_to(B[j + 1])
		K.nav.connect_points(a, b)
		if B.is_empty() or B[-1].distance_to(Vector2(but.x, but.z)) > 45.0 or L1 > L0 * 2.4 + 200.0 or not K.nav.are_points_connected(a, b): continue
		return e
	return -1
func _travaux_debut() -> void:
	var l := lieu(S[1]); if rues_f.is_empty(): var e := ferme_sur_trajet(l.pos); if e >= 0: rues_f.append(city.centre.ferme_rue(e, game.life))
	_cible(l); var o: Dictionary = S[2] if S.size() > 2 else {}; if o.has("pnj"): st.pnj = o.pnj
	_chrono(o)

## ---- remontage : les gestes dans le bon ordre
func _ordre_menu() -> void:
	var L: Array = S[1].l; if int(st.k) >= L.size(): _suite(); return
	var R := range(int(st.k), mini(L.size(), int(st.k) + 3)); R.shuffle(); st.R = R; recit.demande("moi", "%s  (%d من %d)" % [S[1].ar, int(st.k) + 1, L.size()], S[1].fr, R.map(func(j): return L[j]))
func _ordre(k: int) -> void:
	if int(st.R[k]) == int(st.k): st.k += 1; _ordre_menu(); return
	V().erreurs = int(V().get("erreurs", 0)) + 1; st.rep = true; recit.dit(S[1].get("qui", "mourad"), "لا، ماشي هذي دروك. فكّر شوية", "Non, pas celle-là maintenant. Réfléchis")

## ---- public de la cour
func _foule(n: int) -> void:
	var G := ["jeune", "client", "cliente", "vieux", "nabil", "hakim", "sarah", "bilal", "anis", "zohra"]; var C := Centre.COUR
	for k in n:
		if pnjs.has("f%d" % k): continue
		var t := k / float(maxi(1, n)); var p := Vector2(lerpf(C.position.x + 24.0, C.end.x - 22.0, t), C.end.y - 2.6); var q := Pnj.new(); add_child(q); q.pose(city, G[k % G.size()], Vector3(p.x, 0, p.y), 0.0); q.geste = ["signe", "parle", "", "tel", "merci"][k % 5]; pnjs["f%d" % k] = q

## ---- fin de la campagne : trois conclusions, puis le generique ; la ville reste ouverte ensuite
const GENERIQUE := [["ولد الحومة", "Dzair Moto"], ["قصة وسط العاصمة", "Une histoire d’Alger-Centre"], ["فكرة وإنتاج: صاحب اللعبة", "Idée et production : l’auteur du jeu"], ["الشخصيات: Rocketbox (Microsoft)", "Personnages : Rocketbox (Microsoft)"], ["الخريطة: OpenStreetMap", "Carte : © OpenStreetMap"], ["شكرا على اللعب", "Merci d’avoir joué"], ["المدينة مازالت مفتوحة ليك", "La ville te reste ouverte"]]
func _histoire_fin() -> void:
	var f := P.fin_calculee(); P.d.fin = f; st.f = f; st.k = 0; st.ep = FinHistoire.lignes(f, P.d.choix, P); recit.dit("moi", "النهاية: " + Partie.FINS[f][0], "Fin : " + Partie.FINS[f][1], false, 4.0); st.rep = true
func _histoire_suite() -> void:
	var L: Array = st.ep; var k: int = st.k; st.k = k + 1
	if k < L.size(): recit.dit(L[k][0], L[k][1], L[k][2])
	elif k == L.size(): recit.generique = GENERIQUE.duplicate(); recit.gen_t = 0.0; recit.dit("", " ", "", false, GENERIQUE.size() * 2.4)
	else: recit.generique = []; _suite()

## ---- diagnostic : chaque controle une fois, puis un verdict
func _diag_menu() -> void:      # tous les controles sont permis, un par un ; chacun n'est propose qu'une fois
	var o: Dictionary = S[1]; if not st.has("fa"): st.fa = []
	st.re = range(o.tests.size()).filter(func(q): return not q in st.fa)
	if st.essais < 9 and not st.re.is_empty(): st.phase = "test"; recit.demande("moi", o.ar if st.essais == 0 else "نزيد نجرّب حاجة ولا نعطي رايي؟", o.fr if st.essais == 0 else "J’essaie autre chose ou je donne mon avis ?", st.re.map(func(q): return [o.tests[q][0], o.tests[q][1]]) + ([["عرفت المشكل", "J’ai trouvé la panne"]] if st.essais > 0 else []))
	else: st.phase = "verdict"; recit.demande("moi", "واش راه المشكل؟", "Quelle est la panne ?", o.pannes)
func _diag(k: int) -> void:
	var o: Dictionary = S[1]
	if st.phase == "test":
		if k < st.re.size(): var q: int = st.re[k]; st.fa.append(q); st.essais += 1; recit.dit("moi", o.tests[q][2], o.tests[q][3]); st.rep = true
		else: st.essais = 9; _diag_menu()
	elif k == int(o.bon): st.ok = true; st.rep = true; recit.dit(o.get("qui", "moi"), o.oui[0], o.oui[1])
	else: st.essais = 1; st.rep = true; V().erreurs = int(V().get("erreurs", 0)) + 1; V().tip = maxi(0, int(V().get("tip", 0)) - 100); recit.dit(o.get("qui", "moi"), "لا لا، ماشي هذا. عاود شوف مليح", "Non non, ce n’est pas ça. Regarde mieux")

## ---- photo : le sujet doit etre cadre, moto arretee
func _photo(_dt: float) -> void:
	if game.target != null and loin(game.target.pos) < 9.0 and arrete(): game.target = null; game.beacon.visible = false; game.route = PackedVector3Array(); game.route_node.mesh = null; photo = true; game.cam_mode = 2; game.orb = 0.0; game.orp = 0.0; game.hud.say("دوّر الكاميرا بالفأرة، صوّر بـ Enter", Color.WHITE, 4.0)
	if photo and absf(bike.v) > 3.0: photo = false; _cible(lieu(S[1]))
func sujet() -> Vector3: var o: Dictionary = S[2]; return Vector3(o.p[0], o.p[1], o.p[2]) if o.has("p") else lieu(o.l).pos + Vector3.UP * float(o.get("h", 6.0))
func cadrage() -> float:      # 1 : au centre de l'image, 0 : hors champ
	var c: Camera3D = game.cam; var d := (sujet() - c.global_position).normalized(); return clampf(1.0 - acos(clampf(d.dot(-c.global_transform.basis.z), -1.0, 1.0)) / deg_to_rad(float(S[2].get("tol", 22.0))), 0.0, 1.0)
func declenche() -> void:
	if not photo or M.is_empty(): return
	var k := cadrage(); game.hud.flash = 0.8; if not game.headless and game.snd.has("flash"): game.snd.flash.play()
	if k <= 0.12: game.hud.say("ما تبانش مليح، عاود", Color(1, 0.6, 0.4), 2.0); return
	photo = false; game.cam_mode = 0; V().note = k; V().tip = int(V().get("tip", 0)) + int(k * float(S[2].get("tip", 200))); if tel != null: tel.photo(M.t, M.f)
	_suite()

## ---- telephone perdu : la sonnerie grandit en approchant
func _sonnerie_debut() -> void:
	var o: Dictionary = S[1]; st.but = trottoir(lieu(o.l).pos)[0]; var z: Dictionary = lieu(o.zone); _cible({name = o.n, fr = o.f, pos = z.pos, quarter = "", vague = true}, false)
	if decor == null: decor = Node3D.new(); add_child(decor); var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(0.08, 0.012, 0.16); m.mesh = b; var e := StandardMaterial3D.new(); e.albedo_color = Color(0.1, 0.2, 0.5); e.emission_enabled = true; e.emission = Color(0.4, 0.7, 1.0); e.emission_energy_multiplier = 3.0; m.material_override = e; m.position = st.but; m.position.y = city.ground_y(st.but + Vector3.UP * 0.5) + 0.02; decor.add_child(m)
func sonnerie_force() -> float: return clampf(1.0 - (loin(st.but) - 4.0) / 130.0, 0.0, 1.0) if st.has("but") else 0.0
func _sonnerie(_dt: float) -> void:
	if game.target != null and loin(game.target.pos) < 60.0: game.target = null; game.route = PackedVector3Array(); game.route_node.mesh = null; recit.dit("moi", "راني نسمع فيه يصوني... كل ما نقرب يعلا الصوت", "Je l’entends sonner… plus j’approche, plus c’est fort")
	if not game.headless and game.snd.has("tel_perdu"):
		var s: AudioStreamPlayer = game.snd.tel_perdu; s.volume_db = linear_to_db(maxf(0.0001, pow(sonnerie_force(), 2.0) * 0.9))
		if not s.playing: s.play()
	if loin(st.but) < 6.5 and arrete():
		if game.snd.has("tel_perdu") and not game.headless: game.snd.tel_perdu.stop()
		if decor != null: decor.queue_free(); decor = null
		_suite()

## ---- controle de police voulu par la mission
func _controle(_dt: float) -> void:
	var G: Garde = game.garde
	if not st.has("b"): st.b = _barrage(); st.vu = false
	var b: Dictionary = st.b
	if not b.ctl.is_empty(): st.vu = true
	elif st.vu and b.lib > 0.0: b.oblige = false; game.target = null; _suite(); return
	if not G.chase.is_empty(): st.fuite = true
	elif st.has("fuite"): b.oblige = true; b.fait = 0.0; b.vu = false; st.erase("fuite"); rate("هربت من المراقبة، هكذا ما تمشيش", "Tu as fui le contrôle, ça ne marche pas comme ça")

## ---- suivre un fuyard : rester derriere lui sans le perdre, jusqu'a ce qu'il s'arrete
func _poursuite(dt: float) -> void:
	var d := loin(fuyard.position); fuyard.tick(dt, d); st.reste -= dt; var suit: bool = S[2].get("suit", false)
	if d < (16.0 if suit else 11.0): st.colle += dt
	var pr: Array = Dosage.PERDU[rang()]; st.perdu = st.perdu + dt if d > float(pr[0]) else 0.0
	if st.perdu > float(pr[1]): rate("ضيّعتو! ما بقا يبان", "Tu l’as perdu de vue !"); return
	if st.reste <= 0.0: rate("فات الوقت", "Trop tard"); return
	if d < 1.6 and absf(bike.v) > 3.0 and not suit: _choc(6.0); game.hud.say("بالعقل! ما تدعسوش!", Color(1, 0.6, 0.4), 1.0)
	if not (fuyard.fini and d < 14.0 or not suit and st.colle > 14.0): return
	fuyard.fini = true; var n: Array = M.E[mini(i + 1, M.E.size() - 1)]
	if n[0] == "dit" and n[1] != "moi":      # celui qui parle ensuite est arrive sur place
		if fuyard.pnj != null: fuyard.pnj.visible = false
		_enleve(n[1]); amene(n[1], fuyard.position)
	_suite()

## ---- course contre un rival, dans la cour fermee
func _course_debut() -> void:
	var o: Dictionary = S[1]; _cible(lieu("cour")); st.phase = "va"; if rival == null: rival = Rival.new(); add_child(rival); rival.prepare(self, o.get("qui", "reda"), o.get("moto", "r15"), float(o.get("niv", 0.8)) * float(Dosage.RIVAL[rang()]) * (1.0 - 0.06 * mini(3, int(V().get("rep%d" % i, 0)))))
func _course(dt: float) -> void:
	var o: Dictionary = S[1]; var T := Centre.trace(); var n := T.size()
	match st.phase:
		"va":
			if loin(game.target.pos) < 7.0 and arrete(): st.phase = "depart"; st.cpt = 4.0; game.target = null; game.beacon.visible = false; game.route = PackedVector3Array(); game.route_node.mesh = null; var d := (T[1] - T[0]).normalized(); var r := Vector2(-d.y, d.x); var a := T[0] - d * 2.5 - r * 1.6; bike.reset_to(Vector3(a.x, 0, a.y), atan2(-d.x, -d.y)); game.cam_yaw = bike.yaw; rival.place(T[0] - d * 2.5 + r * 1.6, d); st.tour = 0; st.k = 0; fige = true; recit.voile = 1.0; recit.voile_txt = ""
		"depart":
			var c0 := ceili(st.cpt); st.cpt -= dt; if ceili(st.cpt) != c0: game.hud.say(["انطلق!", "1", "2", "3"][clampi(ceili(st.cpt), 0, 3)], Hud.GOLD, 0.9)
			if st.cpt <= 0.0: st.phase = "course"; st.t = 0.0; fige = false; rival.va = true
		"course":
			var p := Vector2(bike.position.x, bike.position.z); var k: int = st.k
			for j in range(1, 9): if p.distance_to(T[(k + j) % n]) < 7.5: st.k = k + j
			if int(st.k) / n > int(st.tour): st.tour = int(st.k) / n; game.hud.say("الدورة %d" % (int(st.tour) + 1), Hud.GOLD, 1.5)
			var but := int(o.get("tours", 2)) * n
			if int(st.k) >= but: rival.va = false; V().temps = st.t; _suite()
			elif rival.k >= but: rival.va = false; rate("رضا وصل قبلك!" if o.get("qui", "reda") == "reda" else "الخصم وصل قبلك!", "Ton rival a passé la ligne avant toi !")

## ---------------------------------------------------------------- entre deux missions
var evts: Evts = null; var vie: Vie
func _entre_missions(dt: float) -> void:
	if recit.parle() or not recit.choix.is_empty() or not game.garde.chase.is_empty() or bike.fall > 0.0: return
	if not libre.is_empty(): _livraison(dt); return
	attente -= dt; if attente > 0.0: return
	attente = 4.0; var id := Contenu.suivante(P)
	if id != "" and str(P.d.annonce) != id: P.d.annonce = id; var a: Array = Contenu.mission(id).appel; vie.message(a[0], a[1], a[2]); game.hud.say("القصة تكمل: «%s» عند %s" % [Contenu.mission(id).t, marques.depart(id).name], Hud.GOLD, 5.0); return      # un message, jamais un appel impose
	if service: _prochaine_course()
func propose(id: String) -> void:
	var m := Contenu.mission(id); offre = id; _sonne(); var a: Array = m.appel; recit.demande(a[0], a[1], a[2], [["واه، راني جاي", "D’accord, j’arrive"], ["من بعد", "Plus tard"]])

## ---- livraisons libres (touche J ou application « توصيل ») : le travail de tous les jours, toujours disponible
var service := false      # en service : une course arrive des que la precedente est finie
var tel_main: TelMain = null
func bascule_service() -> void:
	if not M.is_empty(): game.hud.say("كمّل المهمة أولا ولا حبّسها", Color(1, 0.8, 0.45), 2.0); return
	service = not service; attente = minf(attente, 0.6); game.hud.say("راك في الخدمة: الطلبيات تجيك وحدها" if service else "خرجت من الخدمة، راك حر", Hud.GOLD if service else Color.WHITE, 2.6)
	if not service and not libre.is_empty() and libre.et == 0: libre = {}; _nettoie()
func _prochaine_course() -> void:      # la plus proche du joueur
	var L: Array = vie.offres(); var b := 0; for k in L.size(): if loin(L[k].a.pos) < loin(L[b].a.pos): b = k
	if L.is_empty(): return
	var o: Dictionary = L[b]; L.remove_at(b); commande(o)
func commande(o: Dictionary) -> void:
	if o.has("pain"): P.d.choix.pain_jour = int(P.d.jour)
	_nettoie(); libre = o; libre.et = 0; libre.charge = {}; _cible(o.a); game.hud.say("طلبية: خذها من " + o.a.name, Hud.GOLD, 3.0)
func _livraison(dt: float) -> void:
	if libre.et == 1 and libre.has("reste") and game.vis == null:
		libre.reste -= dt
		if libre.reste <= 0.0:
			libre = {}; _nettoie()
			if not game.headless: game.snd.fail.play()
	if libre.is_empty(): game.hud.say("فات الوقت، ضاعت الطلبية", Color(1, 0.45, 0.35), 3.0); return
	if game.target == null: _cible(libre.a if libre.et == 0 else libre.b)
	if game.vis is Plein: return      # le pompiste n'est pas le client : la commande attend la fin du plein
	if Gfx.PIED:      # un vrai vendeur, un vrai client
		var q: String = ["jeune", "cliente", "vieux", "samir"][int(absf(libre.a.pos.x)) % 4] if libre.et == 0 else "client"; var D := loin(game.target.pos)
		if game.vis != null and not game.libre_a_pied():
			if game.vis.retour or not game.vis.place(): return
			if not libre.has("ech"):
				libre.ech = true; game.vis.echange("prend" if libre.et == 0 else "remet", true); var mots: Array = [["هاي الطلبية، بالعقل عليها خويا", "Voilà la commande, doucement avec elle"], ["خذ، الزبون راه يستنى", "Tiens, le client attend"]] if libre.et == 0 else [["يعطيك الصحة خويا! هاك حقك", "Merci mon frère ! Voilà ton dû"], ["وصلت في الوقت، بارك الله فيك", "Pile à l’heure, merci beaucoup"]]; var w: Array = mots[randi() % 2]; recit.dit(q, w[0], w[1]); return
			if game.vis.occupe() or recit.parle(): return
			libre.erase("ech"); game.vis.repart()
		else:
			if D < 150.0 and not pnjs.has(q):
				var z := amene(q, game.target.pos)
				if libre.et == 0: z.porte()
			if pnjs.has(q): pnjs[q].regard = bike.position if D < 40.0 else Vector3.INF; pnjs[q].geste = "donne" if libre.et == 0 else "signe" if D < 45.0 and D > 8.0 else ""
			if D < 14.0 and arrete() and D <= rayon(game.target.pos) and pnjs.has(q) and not libre.has("non"):
				if game.invite(pnjs[q]): return
				if game.visite(pnjs[q], libre.et == 1, str(libre.f)): return
				libre.non = true
	if loin(game.target.pos) > 14.0 or not arrete() or loin(game.target.pos) > rayon(game.target.pos): return
	if libre.et == 0:
		libre.et = 1; libre.charge = {n = libre.n, f = libre.f, chaud = libre.chaud, fragile = libre.fragile, temp = 82.0, choc = 0.0, lourd = 0.0}; bike.box_case.visible = true; libre.erase("non"); if Gfx.PIED: for k in pnjs.keys(): if k != voisin: _laisse(k)
		_cible(libre.b); if int(P.d.livr) >= 5: libre.reste = maxf(40.0, game.path_len() / 7.0 * maxf(1.35, 2.4 - 0.03 * int(P.d.livr)) + 30.0)
		if not game.headless: game.snd.pick.play()
		amene("client", libre.b.pos); return
	var k := note_charge(libre.charge); var tip := int(k * libre.prix * 0.25 / 10.0) * 10; var pr: int = libre.prix; var vip := int(P.d.choix.get("vip", 0)); if vip > 0: P.d.choix.vip = vip - 1; pr = 0
	libre = {}; _nettoie(); P.d.livr = int(P.d.livr) + 1; P.d.xp = int(P.d.xp) + 14; if pr > 0: P.gagne(pr, "توصيلة", "Livraison"); _retenue(pr)
	if vip == 1: P.lie("adel", 2); _effets_simples({axe = {ent = 2}})      # contrat VIP termine
	pass; if tip > 0: P.gagne(tip, "بقشيش", "Pourboire")
	if not game.headless: game.snd.win.play()
	game.hud.say("تم التوصيل  +%d دج" % (pr + tip) if vip <= 0 else "توصيلة VIP مخلوصة مسبقا، باقي %d" % (vip - 1) if vip > 1 else "عقد الـ VIP كمل، صحّيت", Hud.GOLD, 3.0); sauve()

func _retenue(pr: int) -> void:      # avance d'Adel : un cinquieme de chaque course jusqu'au dernier dinar, inscrit au registre
	var du := int(P.d.dettes.get("adel", 0)); if int(P.d.choix.get("nego_ouverte", 0)) == 1: P.d.choix.nego_n = int(P.d.choix.get("nego_n", 0)) + 1
	var av := int(P.d.dettes.get("avances", 0)); if av > 0: var z := mini(av, int(pr * 0.3 / 10.0) * 10); if z > 0 and P.depense(z, "خدمة مخلوصة مسبقا", "Travail déjà payé d’avance"): P.verse("avances-livr-%d" % int(P.d.livr), "avances", z)
	if du <= 0: return
	var n := mini(du, int(pr * 0.2 / 10.0) * 10); if n > 0 and P.depense(n, "اقتطاع من تسبيق عادل", "Retenue sur l’avance d’Adel"): P.verse("adel-livr-%d" % int(P.d.livr), "adel", n)

## ---------------------------------------------------------------- carburant, limites du secteur, clavier
func _essence(dt: float) -> void:
	var m: String = bike.modele; var q := float(P.d.essence.get(m, 1.0)); var v := absf(bike.shown); if plein: _plein(dt, m); return      # avant le test suivant : pendant le plein, la moto est retenue (fige)
	if fige or bike.fall > 0.0: return
	var conso: float = Partie.CONSO[m] / 100000.0 * Partie.ACCELERE; var eff := 0.55 + 0.75 * bike.load_e + 0.35 * pow(v / maxf(10.0, bike.VMAX), 2.0); P.d.km = float(P.d.km) + v * dt / 1000.0; P.d.usure[m] = minf(1.0, float(P.d.usure.get(m, 0.2)) + v * dt * 0.0000028 * float(P.d.use_k.get(m, 1.0))); P.d.sale[m] = minf(1.0, float(P.d.sale.get(m, 0.1)) + v * dt * (0.0000045 + 0.00002 * game.meteo.H))
	q = maxf(0.0, q - v * dt * conso * eff - dt * 0.00012); P.d.essence[m] = q; bike.sec = q <= 0.0; bike.usure = float(P.d.usure[m])
	if q <= 0.0 and v < 1.0: sec_t -= dt
	if q <= 0.0 and v < 1.0 and sec_t <= 0.0: sec_t = 10.0; game.hud.say("خلاص ليسانس: اضغط T للقاطرة أو عيّط لجارك من التيليفون", Color(1, 0.6, 0.35), 4.0)
	if a_la_pompe() and Partie.RESERVOIR[m] - q > 0.15 and not plein and game.hud.msg_t <= 0.0 and M.is_empty(): game.hud.say("اضغط E باش تعمّر", Hud.GOLD, 1.0)
var sec_t := 0.0; var plein := false; var plein_n := 0.0
func a_la_pompe() -> bool: return actif and arrete() and loin(game.atelier.pompe_pres(bike.position)) < 7.0
func _plein(dt: float, m: String) -> void:
	if not plein: return
	var c := minf(dt * 1.1, Partie.RESERVOIR[m] - float(P.d.essence[m])); plein_n += c * Partie.PRIX_L; P.d.essence[m] = float(P.d.essence[m]) + c; bike.sec = false
	if c < dt * 0.5 or plein_n >= P.total() or not a_la_pompe(): plein = false; fige = false; var n := int(ceilf(plein_n)); P.depense(mini(n, P.total()), "ليسانس", "Carburant"); game.hud.pop("-%d دج" % n); game.hud.say("عمّرت الموتو", Hud.GOLD, 2.0); sauve()
func _limite(dt: float) -> void:      # filet de securite : jamais de coupure brutale
	if not Centre.borne() or Centre.dans3(bike.position): hors_t = 0.0; return
	hors_t += dt; if hors_t > 0.6 and game.hud.msg_t <= 0.0: game.hud.say("هنا يحبس وسط العاصمة، ارجع", Color(1, 0.8, 0.4), 1.5)
	if hors_t > 7.0 and arrete() or hors_t > 20.0: hors_t = 0.0; recit.fondu(1.0, 4.0); await get_tree().create_timer(0.35).timeout; game._respawn(); recit.fondu(0.0, 2.0)
## ---------------------------------------------------------------- services : arrete devant un commerce, touche B
const SERVICES := {"lv": ["غسيل الموتو", "Laver la moto", 150], "cf": ["قهوة", "Un café", 50], "rs": ["فطور", "Un repas", 250], "pz": ["بيتزا", "Une pizza", 200], "pt": ["قاطو", "Un gâteau", 120], "bl": ["كسرة سخونة", "Une galette chaude", 60], "at": ["لاريفيزيون", "Révision complète", 900],
	"bq": ["البنكة", "Guichet", 0], "ag": ["العقار", "Agence", 0], "as": ["الأسيرونس", "Assurance", 0], "vt": ["اللبسة", "Vêtements", 0], "fo": ["الفوريار", "Fourrière", 0], "tl": ["التيليفونات", "Accessoires", 0], "im": ["الدار", "Logement", 0]}
var srv := ""; var srv_t := 0.0
func _services(dt: float) -> void:
	srv_t -= dt; if srv_t > 0.0: return
	srv_t = 0.4; srv = ""; if not M.is_empty() or not libre.is_empty() or not arrete(): return
	if game.atelier.ici >= 0: srv = "at"
	else:
		for q in city.places: if q.has("genre") and SERVICES.has(q.genre) and loin(q.pos) < 9.0 and (q.genre != "im" or q.name == Vie.LOGIS[P.d.logement][4]): srv = q.genre
	if srv != "" and game.hud.msg_t <= 0.3 and not recit.parle() and recit.choix.is_empty() and offre == "":
		var z: Array = SERVICES[srv]; if srv == "fo" and not game.garde.pap.retenus().is_empty(): z = ["رجّع أوراقك", "Récupérer tes papiers", game.garde.pap.du_total()]
		game.hud.say(("E: اهدر مع %s     " % Pnj.nom(voisin) if d_voisin() < 9.0 else "") + "B: " + z[0] + (" (%d دج)" % int(z[2]) if int(z[2]) > 0 else ""), Color.WHITE, 0.9)
## recuperer ses papiers : l'agent sort, vient a cote de la moto et les rend de la main a la main
var guichet := {}
func _guichet_debut() -> void:
	var n := amene("agent", trottoir(bike.position)[0]); var r := bike.fwd().cross(Vector3.UP); var s := 1.0 if r.dot(n.position - bike.position) >= 0.0 else -1.0; guichet = {n = n, s = s, t = 0.0, la = false}; fige = true; var b := bike.position + r * s * 1.18 + bike.fwd() * 0.22; b.y = city.ground_y(b + Vector3.UP * 0.5); n.va(b)
func _guichet(dt: float) -> void:
	var n: Pnj = guichet.n; var p: Papiers = game.garde.pap; guichet.t += dt; n.regard = bike.position
	if not guichet.la:
		if n.a == null: _guichet_fin(); p._regle(p.du_total()); p.rend(); recit.dit("agent", "خلّصت، هاك أوراقك", "C’est réglé, voici tes papiers"); return      # version legere
		if not n.arrive and guichet.t < 12.0: return
		guichet.la = true; p.ouvre(n.a, guichet.s, "الشرطي", "السلام عليكم", 0, func(x: String): n.geste = x)
	if p.tick(dt): n.geste = ""; n.regard = Vector3.INF; var T := trottoir(bike.position); n.va(libre_a(T[0], T[1], n)); _guichet_fin(); sauve()
## filet de securite : gaz ouverts, moto retenue, et rien a l'ecran ne l'explique (ni parole, ni choix, ni controle, ni scene) : elle repart
var verrou_t := 0.0; var verrous := 0
func _deverrouille(dt: float) -> void:
	var scene: bool = recit.parle() or not recit.choix.is_empty() or recit.voile_but > 0.0 or not cine.X.is_empty() or game.vis != null or game.garde.en_controle() or not guichet.is_empty() or plein or echec or st.has("vient") or M.is_empty() == false and S[0] in ["diag", "ordre", "achat", "defi", "course", "atelier"]
	verrou_t = verrou_t + dt if fige and not scene and absf(bike.v) < 0.3 and game.gaz_voulu() else 0.0
	if verrou_t > 1.2: verrou_t = 0.0; verrous += 1; fige = false; print("Dzair Moto : moto liberee, etape ", "-" if M.is_empty() else "%s %d %s" % [M.id, i, S[0]])
func _guichet_fin() -> void: guichet = {}; fige = false
func sert() -> void:
	if srv == "fo" and game.garde.pap.a_payer() and guichet.is_empty(): _guichet_debut(); return
	var z: Array = SERVICES[srv]; var m: String = bike.modele
	if int(z[2]) == 0: tel.ouvre_sur({"bq": "banque", "ag": "immo", "as": "assur", "vt": "marche", "fo": "docs", "tl": "marche", "im": "immo"}[srv]); return
	if not P.depense(int(z[2]), z[0], z[1]): game.hud.say("ما عندكش الدراهم الكافية", Color(1, 0.5, 0.4), 2.0); return
	match srv:
		"lv": P.d.sale[m] = 0.0; recit.dit("", "الموتو تلمع كي الجديدة", "La moto brille comme neuve", false, 2.4)
		"at": P.d.use_k.erase(m); P.d.usure[m] = 0.0; bike.usure = 0.0; recit.dit("mourad", "زيت، فيلتر، فرانات. راهي كي الساعة", "Huile, filtre, freins. Elle tourne comme une horloge", false, 3.0)
		"cf": P.d.fatigue = maxf(0.0, float(P.d.fatigue) - 0.45); recit.dit("moi", "آه... القهوة تاع الحومة", "Ah… le café du quartier", false, 2.2)
		_: P.d.faim = 0.0; recit.dit("moi", "بنين! دروك نقدر نكمّل", "Délicieux ! Je peux continuer", false, 2.2)
	if not game.headless: game.snd.coin.play()
	sauve()

## ---------------------------------------------------------------- gens du quartier, appels
var voisin := ""; var ren_t := 0.0
func _rencontres(dt: float) -> void:      # le personnage est vraiment la ou sa routine le place
	ren_t -= dt; if ren_t > 0.0: return
	ren_t = 0.8; var b := ""; var bd := 120.0
	for q in Gens.LISTE:
		if pnjs.has(q) and q != voisin: continue
		var d := loin(Gens.ou(P, q).pos); if d < bd: bd = d; b = q
	if voisin != "" and (b != voisin and loin(Gens.ou(P, voisin).pos) > 135.0 or not M.is_empty() and S.size() > 1 and S[1] is String and S[1] == voisin): _enleve(voisin); voisin = ""
	if voisin == "" and b != "" and bd > 24.0 and not pnjs.has(b): var n := amene(b, Gens.ou(P, b).pos); n.geste = ""; voisin = b
	if voisin == "" or not pnjs.has(voisin): return
	var v: Pnj = pnjs[voisin]; var dv := loin(v.position); v.regard = bike.position if dv < 16.0 else Vector3.INF
	if dv < 26.0 and dv > 9.0 and absf(bike.v) > 2.0 and P.rel(voisin) >= 2: v.geste = "signe"
	if d_voisin() < 8.0 and srv == "" and arrete() and M.is_empty() and game.hud.msg_t <= 0.0 and not recit.parle() and recit.choix.is_empty(): game.hud.say("E: اهدر مع " + Pnj.nom(voisin), Color.WHITE, 1.0)
func d_voisin() -> float: return loin(pnjs[voisin].position) if voisin != "" and pnjs.has(voisin) else 1e9
func cause() -> void:
	var n: Pnj = pnjs[voisin]; n.geste = "parle"; n.regard = bike.position; var k := int(P.d.stats.get("mot_" + voisin, 0)); P.d.stats["mot_" + voisin] = k + 1; var z := Gens.parole(P, voisin, k); recit.dit(voisin, z[0], z[1])
	if int(P.d.stats.get("vu_" + voisin, 0)) != int(P.d.jour): P.d.stats["vu_" + voisin] = int(P.d.jour); P.lie(voisin, 1)      # une visite par jour compte
func appelle(q: String) -> void:
	_sonne(); var k := int(P.d.stats.get("tel_" + q, 0)); P.d.stats["tel_" + q] = k + 1
	if offre == "" and M.is_empty() and libre.is_empty():
		var id := Contenu.suivante(P)
		if id != "" and Contenu.mission(id).appel[0] == q: propose(id); return
		for s in Contenu.liste("s") + Contenu.liste("r"): if Contenu.ouverte(P, s) and not P.d.fait.has(s) and Contenu.mission(s).appel[0] == q: propose(s); return
	var z := Gens.parole(P, q, k) if Gens.R.has(q) else ["ما يجاوبش دروك", "Il ne répond pas pour l’instant"]; recit.dit(q, z[0], z[1], true)
func depanne() -> void:      # jamais bloque : un voisin apporte de l'essence, meme sans argent
	var m: String = bike.modele; if float(P.d.essence[m]) > 1.5: recit.dit("samir", "مازال عندك ليسانس يا خو!", "Il te reste de l’essence, frère !", true); return
	var n := mini(90, P.total()); P.depense(n, "ليسانس من الجار", "Essence du voisin"); fige = true; recit.fondu(1.0, 3.0, "بعد شوية..."); if not game.headless: await get_tree().create_timer(0.8).timeout
	P.d.essence[m] = float(P.d.essence[m]) + 1.5; bike.sec = false; fige = false; recit.fondu(0.0, 1.5); recit.dit("samir", "هاك يا خو، لتر ونص. روح عمّر في المحطة" if n > 0 else "خليها عليا، المرة الجاية انت", "Tiens, un litre et demi. Va faire le plein à la station" if n > 0 else "C’est pour moi, la prochaine fois c’est toi")
func casque() -> void:      # couleur du casque choisi
	var c: Color = Vie.CASQUES.get(P.d.casque, Vie.CASQUES.noir)[3]; var hm: Node3D = (bike.rider as Rider).helmet; if hm != null and hm.get_child_count() > 0: hm.get_child(0).material_override = bike.pbr(c, 0.16)
func applique_param() -> void: recit.fr_on = bool(P.d.param.fr); game.garde.bareme = int(P.d.param.amende)
func recharge_deg(m: String) -> void: var o := bike.deg.pack(); o[m] = P.d.deg[m]; bike.deg.unpack(o)
func refait_route() -> void:
	if game.target != null or game.gps != null: game._reroute()
	else: game.route = PackedVector3Array(); game.route_node.mesh = null
func photo_libre() -> void: photo = true; game.cam_mode = 2; game.orb = 0.0; game.orp = 0.0; game.hud.say("Enter: صوّر    Esc: خروج" if game.hud.desk else "وجّه الكاميرا بصبعك", Color.WHITE, 3.0)
func touche(k: int) -> bool:
	if not actif or game.hud.mode != "play": return false
	if k == KEY_ESCAPE and photo and M.is_empty(): photo = false; game.cam_mode = 0; return true
	match k:
		KEY_I: aide(); return true
		KEY_N: return marques.prend()
		KEY_J: bascule_service(); return true
		KEY_B: if srv != "" and arrete() and recit.choix.is_empty(): sert(); return true
		KEY_E, KEY_ENTER:
			if photo and not M.is_empty(): declenche(); return true
			if photo: photo = false; game.hud.flash = 0.8; tel.photo("صورة من " + (game.zone.name if game.zone != null else "وسط العاصمة"), "", 0.6); game.cam_mode = 0; return true
			if a_la_pompe() and not plein and Partie.RESERVOIR[bike.modele] - float(P.d.essence[bike.modele]) > 0.15 and P.total() > 20: plein = true; plein_n = 0.0; fige = true; return true
			if M.is_empty() and d_voisin() < 9.0 and arrete() and not recit.parle(): cause(); return true
	return false

## ce que l'interface affiche en haut de l'ecran
func objectif() -> Dictionary:
	if plein: return {titre = "المحطة", ar = "راك تعمّر: %.1f لتر" % float(P.d.essence[bike.modele]), fr = "Plein en cours", barres = [["الخزان", float(P.d.essence[bike.modele]) / Partie.RESERVOIR[bike.modele], Dessin.OR]]}
	var o := {}; var c := charge(); var b := []
	if not c.is_empty():
		if c.chaud: b.append(["السخانة %d°" % int(c.temp), (float(c.temp) - 18.0) / 64.0, Dessin.OR if c.temp > 50.0 else Dessin.BLEU])
		if int(c.get("pile", 0)) > 0: b.append(["التوازن · %d علب" % int(c.pile), act.equilibre(), Dessin.VERT if act.equilibre() > 0.45 else Dessin.ROUGE])
		else: b.append(["الحالة", 1.0 - float(c.choc) / 100.0, Dessin.VERT if c.choc < 40.0 else Dessin.ROUGE])
	if passager != null: b.append(["راحة الراكب", float(P.d.cours.confort) / 100.0, Dessin.VERT if P.d.cours.confort > 50.0 else Dessin.ROUGE])
	if not libre.is_empty(): o = {titre = "توصيلة", ar = ("خذ %s من: %s" % [libre.n, libre.a.name]) if libre.et == 0 else "وصّل %s لـ: %s" % [libre.n, libre.b.name], fr = ("Prendre : " + str(libre.a.get("fr", ""))) if libre.et == 0 else "Livrer : " + str(libre.b.get("fr", ""))}
	elif M.is_empty(): return {}
	else:
		o = {titre = M.t, ar = "", fr = ""}
		match S[0]:
			"va": var q: Dictionary = S[2] if S.size() > 2 else {}; var l := lieu(S[1]); o.ar = q.get("ar", "روح لـ " + l.name); o.fr = q.get("fr", "Va à : " + str(l.get("fr", l.name))); if st.has("reste"): o.chrono = st.reste
			"cherche": o.ar = S[1].n if game.target != null else S[1].cherche; o.fr = S[1].f if game.target != null else S[1].cherche_fr + "  (I : indice)"
			"photo": o.ar = S[2].ar; o.fr = S[2].fr; if photo: b = [["الإطار", cadrage(), Dessin.VERT if cadrage() > 0.5 else Dessin.OR]]
			"sonnerie": o.ar = S[1].n; o.fr = S[1].f; if game.target == null: b = [["الصوت", sonnerie_force(), Dessin.BLEU]]
			"atelier": o.ar = S[2] if S.size() > 2 else "صلّح الموتو في الورشة"; o.fr = S[3] if S.size() > 3 else "Répare la moto à l’atelier"
			"controle": o.ar = "احبس عند الحاجز واتبع الشرطي"; o.fr = "Arrête-toi au barrage et suis les consignes"
			"course": o.ar = "روح للساحة" if st.phase == "va" else "الدورة %d من %d" % [mini(int(st.get("tour", 0)) + 1, int(S[1].get("tours", 2))), int(S[1].get("tours", 2))]; o.fr = "Rejoins la cour du quai" if st.phase == "va" else ("Tu es devant" if int(st.get("k", 0)) >= rival.k else "Il est devant toi")
			"poursuite":
				o.ar = "اتبعو وما تضيّعوش!"; o.fr = "Suis-le de près sans le perdre"; o.chrono = st.reste; o.dist = "%d م" % int(loin(fuyard.position))
				if not S[2].get("suit", false): b = [["قريب", clampf(float(st.colle) / 14.0, 0.0, 1.0), Dessin.VERT]]
			"file", "semer", "fouille", "ecoute", "cortege": var q := intr.texte(); o.ar = q.ar; o.fr = q.fr; b = q.get("barres", b); if q.has("dist"): o.dist = q.dist
			"roule", "tournee", "attaque", "rattrape", "decharge":
				var q := act.texte(); o.ar = q.ar; o.fr = q.fr; b = (q.barres as Array) + b.slice(0, 2); if q.has("dist"): o.dist = q.dist
				if q.has("chrono"): o.chrono = q.chrono
			"defi": var q := Defis.texte(self); o.ar = q.ar; o.fr = q.fr; b = q.get("barres", b); if q.has("chrono"): o.chrono = q.chrono
			_:
				if b.is_empty(): return {}      # pendant un dialogue, le bandeau s'efface
				o.ar = "كمّل المهمة"; o.fr = M.f
	if not libre.is_empty() and libre.has("reste"): o.chrono = libre.reste
	if game.target != null: var d: float = maxf(game.route_left, loin(game.target.pos)); o.dist = "%d م" % int(d)
	if not b.is_empty(): o.barres = b
	return o
