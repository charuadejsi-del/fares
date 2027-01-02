class_name Vie
extends RefCounted
## Vie quotidienne : heures et jours, meteo prevue, logement, sommeil, factures, assurances, fourriere, annonces, commandes, messages.
## Tous les prix sont des prix de jeu, en dinars.
const DUREE := 520.0      # secondes de jeu par moment de la journee (matin, coucher, nuit)
const LOGIS := {parents = ["عند الوالدين", "Chez les parents", 0, 0, "عمارة الوالدين"], studio = ["ستوديو في وسط البلاد", "Studio au centre", 1200, 6000, "استوديو للكراء"], appart = ["شقة في التيليملي", "Appartement au Télemly", 0, 160000, "شقة التيليملي"]}      # loyer par jour, prix d'entree
const ASSUR := {tiers = ["ضد الغير", "Au tiers", 900, 7], tous = ["ضد كل الأخطار", "Tous risques", 2400, 7]}
const CASQUES := {noir = ["كاسك أكحل", "Casque noir", 0, Color(0.020, 0.021, 0.024)], blanc = ["كاسك أبيض", "Casque blanc", 1800, Color(0.62, 0.62, 0.60)], rouge = ["كاسك أحمر", "Casque rouge", 2200, Color(0.42, 0.02, 0.02)], vert = ["كاسك أخضر", "Casque vert", 2200, Color(0.02, 0.26, 0.10)], bleu = ["كاسك أزرق", "Casque bleu", 2200, Color(0.03, 0.10, 0.42)]}
var h: Node; var P: Partie; var commandes: Array = []; var rng := RandomNumberGenerator.new(); var avis_t := 30.0
func _init(H: Node) -> void: h = H; P = H.P; rng.randomize()
func moment() -> String: return h.game.temps.moment() if h.game.temps != null else ["الصباح", "المغرب", "الليل"][clampi(int(P.d.heure), 0, 2)]
func montre() -> String:
	if h.game.temps != null: return h.game.temps.texte()
	var t: float = [8.0, 17.5, 21.0][clampi(int(P.d.heure), 0, 2)] + [9.0, 3.0, 5.0][clampi(int(P.d.heure), 0, 2)] * clampf(float(P.d.temps) / DUREE, 0.0, 0.99); return "%02d:%02d" % [int(t) % 24, int(fposmod(t, 1.0) * 60.0)]
func tick(dt: float) -> void:
	P.d.temps = float(P.d.temps) + dt
	if bool(P.d.param.vie):
		avis_t -= dt
		if avis_t <= 0.0 and h.M.is_empty() and not h.recit.parle(): 
			avis_t = 90.0
			if float(P.d.fatigue) > 0.75: h.recit.dit("moi", "عييت... قهوة ولا نرقد", "Je fatigue… un café ou un lit", false, 2.6)
			elif float(P.d.faim) > 0.75: h.recit.dit("moi", "الجوع! وين ناكل؟", "J’ai faim ! Où manger ?", false, 2.6)
		P.d.fatigue = minf(1.0, float(P.d.fatigue) + dt / 2600.0); P.d.faim = minf(1.0, float(P.d.faim) + dt / 2000.0)
	if h.game.temps != null: _horloge(); return
	if float(P.d.temps) > DUREE and h.M.is_empty() and h.libre.is_empty() and h.arrete() and h.game.garde.chase.is_empty() and not h.recit.parle() and h.recit.choix.is_empty() and not h.plein: avance()      # le temps passe quand la moto est arretee, jamais en pleine rue
## PC : le nouveau jour commence a 6 h ; le temps qu'il fait change a 6 h, 14 h et 20 h, hors mission
var hp := -1.0
func cale() -> void: hp = h.game.temps.h
func _horloge() -> void:
	var x: float = h.game.temps.h; if hp < 0.0: hp = x
	if x == hp: return
	var de := hp; hp = x; P.d.heure = h.game.time_i
	for q: float in [6.0, 14.0, 20.0]:
		if not (q > de and q <= x if x > de else q > de or q <= x): continue
		if q == 6.0: _nouveau_jour(); h.game.hud.say("صباح جديد، اليوم %d" % int(P.d.jour), Hud.GOLD, 3.0)
		P.d.prev.pop_front(); while P.d.prev.size() < 4: P.d.prev.append([0, 0, 0, 1, 1, 2][rng.randi() % 6])
		if h.M.is_empty(): h.game.meteo.choisit(int(P.d.prev[0]))
func avance() -> void:
	P.d.temps = 0.0; var n := int(P.d.heure) + 1
	if n > 2: n = 0; _nouveau_jour()
	P.d.prev.pop_front(); while P.d.prev.size() < 4: P.d.prev.append([0, 0, 0, 1, 1, 2][rng.randi() % 6])
	_change(n, ["في الصباح", "في المغرب", "في الليل"][n])
func _change(n: int, t: String) -> void:
	h.recit.fondu(1.0, 3.0, t); P.d.heure = n; if not h.game.headless: await h.get_tree().create_timer(0.55).timeout
	if h.actif: h.heure(n); if h.game.temps != null and n == 0: h.game.temps.regle(7.3); hp = 7.3; h.game.apply_time()
	if h.actif: h.game.meteo.choisit(int(P.d.prev[0])); h.recit.fondu(0.0, 1.2); h.sauve()
func dort() -> void:      # nuit complete : on se reveille reposé, le lendemain matin
	P.d.fatigue = 0.0; P.d.temps = 0.0; _nouveau_jour(); P.d.prev.pop_front(); P.d.prev.append([0, 0, 1, 2][rng.randi() % 4]); _change(0, "صباح جديد، اليوم %d" % int(P.d.jour))
func _nouveau_jour() -> void:
	P.d.jour = int(P.d.jour) + 1; commandes.clear(); P.d.annonces = []; var j := int(P.d.jour); P.d.appels = []
	var l := int(LOGIS[P.d.logement][2])
	if l > 0 and not P.depense(l, "كراء الدار", "Loyer"): message("nadia", "الكراء ما خلصتوش. رجّعنا المفتاح، رجعت لدار والديك", "Loyer impayé : la clé est rendue, tu retournes chez tes parents"); P.d.logement = "parents"
	var fixe := 400 if str(P.d.choix.get("contrat_adel", "")) == "regulier" or P.d.fait.has("p16") else 0      # contrat regulier : une part fixe par jour, si le joueur a livre la veille
	if fixe > 0 and int(P.d.livr) > int(P.d.choix.get("livr_veille", 0)): P.gagne(fixe, "الأجرة الثابتة تاع عادل", "Part fixe du contrat d’Adel", true)
	P.d.choix.livr_veille = int(P.d.livr)
	if int(P.d.pret) > 0:
		var r := mini(int(P.d.pret), maxi(400, int(P.d.pret) / 12)); if P.depense(r, "قسط القرض", "Mensualité du prêt"): P.d.pret = int(P.d.pret) - r
		else: P.d.pret = int(P.d.pret) + 200; message("nadia", "قسط القرض ما داش. زدنا 200 دج", "La mensualité n’est pas passée : 200 DZD de frais")
	for m in P.d.assure.keys(): if int(P.d.assure[m].fin) <= j: P.d.assure.erase(m); message("nadia", "أسيرونس %s خلاصت" % Hud.COURT.get(m, m), "L’assurance de la %s a expiré" % Hud.COURT.get(m, m))
	if P.d.amendes.size() > 0 and j - int(P.d.amendes[0].j) >= 6 and not P.d.fourriere.has(P.d.moto) and P.d.motos.size() > 1: P.d.fourriere.append(P.d.moto); message("nadia", "الموتو راحت للفوريار على خاطر المخالفات", "Moto en fourrière : contraventions impayées")
	if P.d.local != "": _garage()
## garage du joueur : clients selon la reputation et l'equipement, salaires, loyer, pieces
func _garage() -> void:
	var nb: int = mini(1 + int(P.d.sante) / 22 + P.d.equip.size() / 2, 2 + 2 * P.d.perso.size()); var ca := 0; for k in nb: ca += rng.randi_range(700, 1500) + 180 * P.d.equip.size()
	var fr: int = 900 + 1100 * P.d.perso.size() + int(ca * 0.28); P.d.clients = int(P.d.clients) + nb; P.gagne(ca, "مدخول الكراج (%d كليان)" % nb, "Recettes du garage (%d clients)" % nb, true)
	if not P.depense(fr, "مصاريف الكراج", "Charges du garage"): P.d.sante = maxi(0, int(P.d.sante) - 6)
	P.d.stats.garage = [ca, fr, nb]
func message(q: String, a: String, f: String) -> void:
	P.d.msgs.push_front({q = q, a = a, f = f, j = int(P.d.jour), lu = false}); if P.d.msgs.size() > 60: P.d.msgs.resize(60)
	if h.tel != null: h.tel.compte()
func publie(q: String, a: String, f: String) -> void: P.d.posts.push_front({q = q, a = a, f = f, j = int(P.d.jour), n = rng.randi_range(8, 60) + int(P.d.suivis) / 6}); if P.d.posts.size() > 30: P.d.posts.resize(30)
## commandes du jour : prix selon la distance reelle par la route
const MARCH := [["بيتزا", "Pizza", true, true], ["قاطو", "Gâteau", false, true], ["دوا", "Médicaments", false, false], ["خبز", "Pain", true, false], ["لبسة", "Vêtements", false, false], ["تيليفون مصلّح", "Téléphone réparé", false, true], ["ورد", "Fleurs", false, true], ["كتب", "Livres", false, false], ["قطع غيار", "Pièces", false, false], ["كسكسي سخون", "Couscous chaud", true, false]]
## les retraits sont pres du joueur ; la longueur des trajets grandit avec l'experience, jusqu'a traverser la ville
var _bords: Array = []
func offres() -> Array:
	if _bords.is_empty(): _bords = h.city.places.filter(func(q): return (not q.main or q.has("genre")) and h.accessible(q.pos))
	commandes = commandes.filter(func(o): return h.loin(o.a.pos) < 1900.0); var L: Array = _bords.duplicate(); L.sort_custom(func(x, y): return h.loin(x.pos) < h.loin(y.pos)); var pres := 6; while pres < L.size() and h.loin(L[pres].pos) < 900.0: pres += 1
	var mx := minf(800.0 + 130.0 * int(P.d.livr), 6500.0); var garde := 0
	while commandes.size() < 5 and garde < 400:
		garde += 1; var a: Dictionary = L[rng.randi() % pres]; var b: Dictionary = L[rng.randi() % L.size()]; var d: float = a.pos.distance_to(b.pos); if d < 260.0 or d > maxf(mx, 800.0 + garde * 12.0) or a.name == b.name: continue
		var m: Array = MARCH[rng.randi() % MARCH.size()]; commandes.append({a = a, b = b, n = m[0], f = m[1], chaud = m[2], fragile = m[3], prix = int((190 + d * 0.42 + (60 if m[3] else 0) + 12 * P.niveau()) * P.tarif() / 10.0) * 10, d = int(d)})
	var pain := str(P.d.choix.get("contrat_pain", ""))      # mission 02 : le pain de Hakim, une fois par matin, jamais obligatoire
	if pain != "" and int(P.d.heure) == 0 and int(P.d.choix.get("pain_jour", 0)) != int(P.d.jour) and not commandes.any(func(o): return o.has("pain")):
		var a: Dictionary = h.lieu("خبازة لالة الزهرة"); var b: Dictionary = h.lieu("قهوة الرايس"); commandes.push_front({a = a, b = b, n = "خبز الصباح تاع حكيم", f = "pain du matin pour Hakim", chaud = true, fragile = false, prix = 560 if pain == "matin" else 420, d = int(a.pos.distance_to(b.pos)), pain = true})
	return commandes
## annonces du jour : une moto d'occasion vaut selon son etat ; le vendeur a son prix plancher
func annonces() -> Array:
	if P.d.annonces.is_empty():
		var V := ["sofiane", "samir", "nabil", "reda", "anis"]
		for k in 5:
			var m: String = ["cuxi", "r15", "r15", "r3", "tmax", "vmax", "s1000"][rng.randi() % 7]; var e := rng.randf_range(0.35, 0.92); var px := int(Partie.PRIX[m] * (0.42 + 0.62 * e) / 500.0) * 500
			P.d.annonces.append({m = m, e = snappedf(e, 0.01), px = px, min = int(px * rng.randf_range(0.80, 0.93) / 500.0) * 500, q = V[k], km = int((1.0 - e) * 62000.0) + 3000, vu = false, neg = 0, defaut = Degats.C.keys()[rng.randi() % 20]})
	return P.d.annonces
func cote(m: String) -> int:      # ce que vaut ma moto aujourd'hui
	var u := float(P.d.usure.get(m, 0.2)); var g: Dictionary = P.d.deg.get(m, {}).get("g", {}) if m != h.bike.modele else h.bike.deg.etat().g; var x := 0.0; for z in g: x += float(g[z])
	return int(maxf(0.18, 0.96 - 0.45 * u - 0.06 * x - 0.05 * float(P.d.sale.get(m, 0.0))) * Partie.PRIX[m] / 500.0) * 500
func assuree(m: String) -> bool: return P.d.assure.has(m)
