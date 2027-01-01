class_name Colis
extends RefCounted
## Ce qu'il transporte, en vrai : carton, boite a pizza, sac de pain, medicaments, dossier, boite a gateau, grosse piece. L'origine est au centre de l'objet.
const PETIT := ["médicament", "sirop", "sang", "échantillon", "lunettes", "bague", "montre", "alliance", "clé", "ampoule", "klaxon", "courroie", "bougie"]
const PAPIER := ["livre", "dossier", "cahier", "affiche", "contrat", "papier", "document"]
const SAC := ["pain", "légume", "salade", "café", "vêtement", "casquette", "épice", "fruit"]
const FETE := ["gâteau", "couscous", "repas", "pâtisserie", "plat", "roses"]
const GROS := ["groupe", "compresseur", "fourche", "carénage", "tapis", "roue", "coq", "derbouka", "outils", "pièces", "casque"]
static func genre(f: String, lourd := 0.0) -> String:
	var z := f.to_lower()
	if z.contains("pizza"): return "pizza"
	for q in [[GROS, "gros"], [PETIT, "petit"], [PAPIER, "papier"], [FETE, "fete"], [SAC, "sac"]]:
		if (q[0] as Array).any(func(x): return z.contains(x)): return q[1]
	return "gros" if lourd > 0.0 else "carton"
const TAILLE := {pizza = Vector3(0.34, 0.045, 0.34), petit = Vector3(0.19, 0.10, 0.13), papier = Vector3(0.24, 0.05, 0.31), fete = Vector3(0.28, 0.15, 0.28), sac = Vector3(0.25, 0.27, 0.16), gros = Vector3(0.38, 0.26, 0.31), carton = Vector3(0.30, 0.17, 0.24)}
static func _m(c: Color, r := 0.85) -> StandardMaterial3D: var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = r; return m
static func modele(k: String, med := false) -> Mesh:
	var g := Geo.new(); var t: Vector3 = TAILLE[k]; var w := Color.WHITE; var kraft := _m(Color(0.37, 0.28, 0.19)); var blanc := _m(Color(0.88, 0.87, 0.84), 0.6); var ruban := _m(Color(0.78, 0.70, 0.52), 0.35)
	match k:
		"pizza": g.box(blanc, Vector3.ZERO, t, w, 1.0, 0.0, true); var ro := _m(Color(0.62, 0.05, 0.04), 0.6); g.box(ro, Vector3(0, t.y * 0.5, 0), Vector3(0.20, 0.002, 0.20)); g.box(ro, Vector3(0, 0, 0), Vector3(t.x + 0.002, 0.012, t.z + 0.002))
		"petit": g.box(blanc, Vector3.ZERO, t, w, 1.0, 0.0, true); var ve := _m(Color(0.03, 0.42, 0.20) if med else Color(0.06, 0.07, 0.10), 0.5); g.box(ve, Vector3(0, t.y * 0.5, 0), Vector3(0.055, 0.002, 0.018)); g.box(ve, Vector3(0, t.y * 0.5, 0), Vector3(0.018, 0.002, 0.055)); g.box(ve, Vector3(0, -0.03, 0), Vector3(t.x + 0.002, 0.016, t.z + 0.002))
		"papier": g.box(_m(Color(0.62, 0.46, 0.26)), Vector3.ZERO, t, w, 1.0, 0.0, true); g.box(blanc, Vector3(0, 0, 0.004), Vector3(t.x - 0.012, t.y - 0.012, t.z)); g.box(_m(Color(0.45, 0.05, 0.05)), Vector3(0, 0, 0), Vector3(0.018, t.y + 0.003, t.z + 0.003))
		"fete": g.box(blanc, Vector3.ZERO, t, w, 1.0, 0.0, true); var rs := _m(Color(0.80, 0.22, 0.36), 0.4); g.box(rs, Vector3.ZERO, Vector3(t.x + 0.003, t.y + 0.003, 0.022)); g.box(rs, Vector3.ZERO, Vector3(0.022, t.y + 0.003, t.z + 0.003)); for s in [-1.0, 1.0]: g.tube(rs, Vector3(0, t.y * 0.5, 0), Vector3(0.05 * s, t.y * 0.5 + 0.035, 0.0), 0.006, 0.018, 7)
		"sac":
			g.box(kraft, Vector3(0, -0.02, 0), t - Vector3(0, 0.04, 0), w, 1.0, 0.0, true); g.box(_m(Color(0.28, 0.20, 0.13)), Vector3(0, t.y * 0.5 - 0.05, 0), Vector3(t.x + 0.004, 0.025, t.z + 0.004))
			var pa := _m(Color(0.52, 0.35, 0.18), 0.85)
			for i in 4: var x := -0.075 + 0.05 * i; g.tube(pa, Vector3(x, -0.02, 0.02 * (i % 2)), Vector3(x * 1.25, t.y * 0.5 + 0.08 + 0.03 * (i % 3), 0.01 - 0.03 * (i % 2)), 0.026, 0.017, 9)
		"gros": g.box(kraft, Vector3.ZERO, t, w, 1.0, 0.0, true); g.box(ruban, Vector3.ZERO, Vector3(t.x + 0.002, t.y + 0.002, 0.05)); g.box(_m(Color(0.55, 0.05, 0.04)), Vector3(0.09, 0.02, t.z * 0.5), Vector3(0.07, 0.07, 0.003))
		_: g.box(kraft, Vector3.ZERO, t, w, 1.0, 0.0, true); g.box(ruban, Vector3.ZERO, Vector3(t.x + 0.002, t.y + 0.002, 0.035)); g.box(blanc, Vector3(0.07, t.y * 0.5, 0.05), Vector3(0.09, 0.002, 0.06))
	return g.mesh()
