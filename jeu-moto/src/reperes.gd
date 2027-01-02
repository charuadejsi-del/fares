class_name Reperes
## Genre de chaque lieu de la ville : dessin, couleur et nom, pour la grande carte.
const M := Color(0.985, 0.455, 0.180); const V := Color(0.480, 0.370, 0.960); const S := Color(0.160, 0.480, 0.980); const R := Color(0.935, 0.250, 0.400); const N := Color(0.130, 0.640, 0.330); const O := Color(0.800, 0.560, 0.120); const H := Color(0.360, 0.450, 0.580); const T := Color(0.030, 0.600, 0.690)
const G := {
	"bl": ["p_pain", M, "مخبزة"], "cf": ["p_tasse", M, "قهوة"], "rs": ["p_resto", M, "مطعم"], "pz": ["p_pizza", M, "بيتزيريا"], "pt": ["p_gateau", M, "حلويات"], "ep": ["p_panier", M, "حانوت"], "fr": ["p_pomme", M, "خضار"], "bc": ["p_viande", M, "جزارة"],
	"ph": ["p_gelule", R, "صيدلية"], "cl": ["p_coeur", R, "عيادة"], "li": ["p_livre", V, "مكتبة"], "vt": ["p_habit", V, "ملابس"], "ct": ["p_habit", V, "خياطة"], "fl": ["p_fleur", V, "زهور"], "bj": ["p_diamant", V, "مجوهرات"], "op": ["p_lunettes", V, "نظارات"], "tl": ["tel", V, "تيليفونات"], "mg": ["p_panier", V, "محل"], "st": ["camera", V, "تصوير"],
	"bq": ["p_billet", S, "بنك"], "ag": ["p_clef", S, "وكالة"], "as": ["p_parasol", S, "تأمين"], "ae": ["p_volant", S, "مدرسة السياقة"], "lc": ["p_clef", S, "محل للكراء"], "ho": ["p_lit", S, "فندق"], "sf": ["p_note", S, "قاعة حفلات"], "po": ["p_enveloppe", O, "البريد"],
	"pm": ["p_outil", T, "قطع غيار"], "at": ["p_outil", T, "ورشة"], "lv": ["p_goutte", T, "مغسلة"], "cb": ["p_moto", T, "نادي الموتو"], "ga": ["p_carton", T, "كراج"], "dp": ["p_carton", T, "مخزن"], "fo": ["depanne", T, "فورْيان"], "bu": ["p_bus", T, "محطة الحافلات"], "tr": ["p_train", T, "القطار"], "ba": ["p_bateau", T, "الميناء"],
	"im": ["p_immeuble", H, "عمارة"], "pc": ["p_arbre", N, "حديقة"], "pg": ["p_parasol", N, "شاطئ"], "ve": ["p_vague", N, "واد"], "pn": ["p_pont", O, "جسر"], "hi": ["p_fer", N, "ميدان السباق"], "pl": ["p_fontaine", O, "ساحة"], "mq": ["p_maqam", O, "معلم"], "mo": ["p_mosquee", O, "جامع"], "qu": ["", H, "حي"], "ru": ["", H, "شارع"], "ad": ["ici", H, "عنوان"]}
const MOTS := {"مخبزة": "bl", "صيدلية": "ph", "مقهى": "cf", "مطعم": "rs", "مكتبة": "li", "عيادة": "cl", "محل": "mg", "عمارة": "im", "فندق": "ho", "ورشة": "at", "سوبيرات": "ep", "فيلا": "im"}
const GRANDS := {"Grande Poste": "po", "Émir Abdelkader": "pl", "Jardin de l’Horloge": "pc", "Place Audin": "pl", "Didouche Mourad": "ru", "Tafourah": "bu", "L’Agha": "tr", "1er Mai": "pl", "Le port": "ba", "Hassiba Ben Bouali": "ru", "Jardin d’essai": "pc", "Maqam Echahid": "mq", "Les Fusillés": "pl", "Les Sablettes": "pg", "Hippodrome": "hi", "La promenade": "pg", "Oued El Harrach": "ve", "Pont El Harrach": "pn", "Djamaâ El Djazaïr": "mo", "Pins maritimes": "pc"}
static func genre(q: Dictionary) -> String:
	if q.has("rep"): return q.rep
	var k: String = q.get("genre", ""); if not G.has(k): k = GRANDS.get(q.get("fr", ""), "qu") if q.get("main", false) else MOTS.get(str(q.name).split(" ")[0], "ad")
	q.rep = k; return k
## « الكل » montre tout ; les autres filtres ne gardent qu'une famille
static func famille(k: String) -> String: return "f" if G[k][1] == M else "c" if G[k][1] == V else ""
