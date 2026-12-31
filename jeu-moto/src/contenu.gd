class_name Contenu
## Registre des missions : p.. principales, s.. secondaires, r.. humoristiques, d.. defis. Les textes et les etapes sont dans src/contenu.
const FICHIERS := ["ch1", "ch2", "ch3", "ch4", "ch5", "sec", "rire", "defis"]
const CHAP := [["ولد الحومة", "Enfant du quartier"], ["ليفرور العاصمة", "Livreur de la capitale"], ["أسرار وسط العاصمة", "Secrets du centre"], ["حلم الـ TMAX", "Le rêve TMAX"], ["مول المشروع", "Le patron"]]
static var _t := {}; static var ordre: Array = []
static func tout() -> Dictionary:
	if _t.is_empty():
		for f in FICHIERS:
			var d: Dictionary = load("res://src/contenu/%s.gd" % f).D
			for k in d: _t[str(k)] = d[k]; ordre.append(str(k))
	return _t
static func existe(id: String) -> bool: return tout().has(id)
static func mission(id: String) -> Dictionary: return tout()[id]
static func genre(id: String) -> String: return id.left(1)
static func liste(g: String) -> Array: tout(); return ordre.filter(func(k): return k.left(1) == g)
static func ouverte(P: Partie, id: String) -> bool:      # conditions d'acces, sans jamais mentir au joueur sur ce qui manque
	if not existe(id): return false
	var m := mission(id); var c: Dictionary = m.get("si", {})
	var L := liste("p"); var n := L.find(id); if n > 0 and not P.d.fait.has(L[n - 1]): return false
	if P.niveau() < int(c.get("niv", 1)): return false
	for k in c.get("fait", []): if not P.d.fait.has(k): return false
	for k in c.get("choix", {}): if str(P.d.choix.get(k, "")) != str(c.choix[k]): return false
	return true
static func suivante(P: Partie) -> String:
	for id in liste("p"): if not P.d.fait.has(id): return id if ouverte(P, id) else ""
	return ""
