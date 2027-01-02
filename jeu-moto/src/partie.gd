class_name Partie
extends RefCounted
## Campagne « ولد الحومة » : tout ce qui se garde. Un seul fichier JSON, ecrit d'un bloc, avec copie de secours.
## Une recompense est notee comme versee dans la meme ecriture que l'argent : recharger ne paie jamais deux fois.
const F := "user://hawma.json"; const F2 := "user://hawma.bak.json"; const VERSION := 1
const TITRES := [[1, "ولد الحومة", "Enfant du quartier"], [5, "مول CUXi", "Maître de la CUXi"], [10, "ليفرور محترف", "Livreur professionnel"], [15, "مول الموتو", "Le motard"], [20, "ملك الطريق", "Roi de la route"], [30, "محترف وسط العاصمة", "Pro du centre-ville"], [40, "أسطورة الحومة", "Légende du quartier"], [50, "أسطورة الدراجات الجزائرية", "Légende de la moto algérienne"]]
const RESERVOIR := {cuxi = 4.5, r15 = 11.0, r3 = 14.0, tmax = 15.0, s1000 = 16.5, vmax = 15.0, golf2 = 55.0, symbol = 50.0, clio5 = 42.0, p208 = 44.0, golfr = 55.0, rs5 = 58.0}      # litres
const CONSO := {cuxi = 2.4, r15 = 2.5, r3 = 3.8, tmax = 5.0, s1000 = 6.4, vmax = 8.8, golf2 = 8.4, symbol = 7.0, clio5 = 6.2, p208 = 6.0, golfr = 9.8, rs5 = 12.2}               # litres aux 100 km
const ACCELERE := 4.5        # la ville fait 10 km : la consommation reste multipliee pour que le plein compte
const PRIX_L := 48           # DZD le litre, prix de jeu
const PRIX := {cuxi = 28000, r15 = 65000, r3 = 110000, tmax = 180000, s1000 = 260000, vmax = 240000}      # occasions, prix de jeu
var d := {}
static func neuf() -> Dictionary:
	return {v = VERSION, jour = 1, heure = 0, cash = 1200, banque = 0, dette = 0, xp = 0, moto = "cuxi", motos = ["cuxi"], essence = {cuxi = 2.6}, usure = {cuxi = 0.35}, sale = {cuxi = 0.3}, deg = {}, teinte = {cuxi = 0},
		casque = "noir", casques = ["noir"], chaussure = "tn", logement = "parents", loyer = 0, local = "", equip = [], perso = [], clients = 0, sante = 70, assure = {}, amendes = [], papiers = {}, fourriere = [], fatigue = 0.0, faim = 0.0, vie = false,
		rel = {}, axe = {ent = 0.0, cond = 0.0, quart = 0.0}, choix = {}, fait = {}, refus = {}, defis = {}, evts = {}, objets = {}, cours = {}, msgs = [], releve = [], photos = [], suivis = 34, temps = 0.0, prev = [0, 0, 1, 0], pret = 0, dettes = {}, registre = [], preuves = {}, mois = 0, use_k = {}, param = {fr = true, amende = 2, vie = false}, appels = [], posts = [], annonces = [], fin = "", pos = [], livr = 0, km = 0.0, chutes = 0, prop = 0, stats = {}, annonce = ""}
func _init() -> void: d = neuf()
static func existe() -> bool: return FileAccess.file_exists(F) or FileAccess.file_exists(F2)
static func _lis(f: String) -> Dictionary:
	if not FileAccess.file_exists(f): return {}
	var j = JSON.parse_string(FileAccess.get_file_as_string(f)); return j if j is Dictionary and j.has("v") else {}
func charge() -> bool:
	var j := _lis(F); if j.is_empty(): j = _lis(F2)
	if j.is_empty(): return false
	d = neuf(); _verse(d, j); _savoir(); return true
func _savoir() -> void:      # parties commencees avant la 0.59 : ce que le joueur avait deja appris garde son nouveau nom
	var c: Dictionary = d.choix
	if str(c.get("a_entendu", "")) == "1" or str(c.get("sait_dette", "")) == "1": c.kader_connu = 1
	if str(c.get("sait_dette", "")) == "1": c.dette_connue = 1
	if c.has("plaque") and not c.has("plaque_connue"): c.plaque_connue = 1
	if d.fait.has("p08") and not d.dettes.has("kader"): d.dettes.kader = 800000; c.kader_connu = 1; c.dette_connue = 1; d.mois = 3 if d.fait.has("p24") else 5 if d.fait.has("p14") else 6
	if str(c.get("pret_pere", "")) == "1" and not d.dettes.has("pere"): d.dettes.pere = 1800
static func _verse(a: Dictionary, b: Dictionary) -> void:      # garde les cles nouvelles, reprend tout ce qui etait enregistre
	for k in b:
		if a.has(k) and a[k] is int and b[k] is float: a[k] = int(b[k])
		elif a.has(k) and a[k] is Dictionary and b[k] is Dictionary and not a[k].is_empty(): _verse(a[k], b[k])
		else: a[k] = b[k]
var muet := false      # essais : rien n'est ecrit
func sauve() -> bool:
	if muet: return true
	var t := FileAccess.open(F + ".tmp", FileAccess.WRITE); if t == null: return false
	t.store_string(JSON.stringify(d)); t.close(); if _lis(F + ".tmp").is_empty(): return false
	var D := DirAccess.open("user://"); if FileAccess.file_exists(F): D.remove(F2.get_file()); D.rename(F.get_file(), F2.get_file())
	return D.rename((F + ".tmp").get_file(), F.get_file()) == OK

## --- niveaux ---
static func palier(n: int) -> int: return 60 * (n - 1) + int(4.6 * (n - 1) * (n - 1))
func niveau() -> int:
	var n := 1; while n < 50 and int(d.xp) >= palier(n + 1): n += 1
	return n
func titre(n := -1) -> Array:
	if n < 0: n = niveau()
	var r: Array = TITRES[0]; for q in TITRES: if n >= q[0]: r = q
	return r
func rel(q: String) -> int: return int(d.rel.get(q, 0))
func lie(q: String, n: int) -> void: d.rel[q] = clampi(rel(q) + n, -10, 20)

## --- argent : especes en poche (partage avec le jeu) et compte en banque ---
var jeu: Node      # game.money est l'argent liquide
func cash() -> int: return jeu.money if jeu != null else int(d.cash)
func total() -> int: return cash() + int(d.banque)
func note(n: int, ar: String, fr: String) -> void:
	d.releve.push_front([int(d.jour), n, ar, fr]); if d.releve.size() > 40: d.releve.resize(40)
func gagne(n: int, ar: String, fr: String, banque := false) -> void:
	if n == 0: return
	if banque or jeu == null: d.banque = int(d.banque) + n
	else: jeu.money += n
	note(n, ar, fr)
func depense(n: int, ar: String, fr: String) -> bool:      # poche d'abord, puis carte
	if n <= 0: return true
	if total() < n: return false
	var c := mini(cash(), n); if jeu != null: jeu.money -= c
	else: d.cash = int(d.cash) - c
	d.banque = int(d.banque) - (n - c); note(-n, ar, fr); return true

## dettes de l'histoire : chaque versement porte la cle de son etape et n'entre qu'une fois au registre
func verse(cle: String, qui: String, n: int) -> bool:
	for z in d.registre: if z[0] == cle: return false
	d.registre.append([cle, qui, n, int(d.jour)]); d.dettes[qui] = maxi(0, int(d.dettes.get(qui, 0)) - n); return true
func tarif() -> float:      # ce que le contrat avec Adel change sur chaque course
	var c: Dictionary = d.choix; return (1.15 if str(c.get("tarif15", "")) == "1" else 1.0) * (1.08 if str(c.get("contrat_adel", "")) == "libre" and not d.fait.has("p16") else 1.0)
func verse_total(qui: String) -> int:
	var t := 0; for z in d.registre: if z[1] == qui: t += int(z[2])
	return t

## --- fins : la plus haute des trois notes ; a egalite, la derniere grande decision tranche, puis quartier, entreprise, conduite ---
const FINS := {ent = ["رجل أعمال معروف", "Entrepreneur reconnu"], cond = ["بطل السياقة", "Champion de conduite"], quart = ["عماد الحومة", "Pilier du quartier"]}
func fin_calculee() -> String:
	var A: Dictionary = d.axe; var m := maxf(float(A.ent), maxf(float(A.cond), float(A.quart))); var L := []
	for k in ["quart", "ent", "cond"]: if absf(float(A[k]) - m) < 0.01: L.append(k)
	var der: String = str(d.choix.get("derniere", "")); return der if der in L else L[0]

## --- ancienne partie (avant Alger-Centre) : copie conservee, moto, degats, teintes et meilleur gain repris une seule fois ---
static func migre(cf: ConfigFile) -> Dictionary:
	var o := {}; var src := "user://dzair.cfg"; if not FileAccess.file_exists(src) or bool(cf.get_value("s", "centre", false)): return o
	var bak := "user://dzair_avant_centre.cfg"; if not FileAccess.file_exists(bak): DirAccess.copy_absolute(ProjectSettings.globalize_path(src), ProjectSettings.globalize_path(bak))
	o.moto = str(cf.get_value("s", "moto", "tmax")); o.best = int(cf.get_value("s", "best", 0)); o.deg = cf.get_value("s", "deg", {}); return o
