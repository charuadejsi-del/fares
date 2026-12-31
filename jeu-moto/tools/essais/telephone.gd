extends SceneTree
# ouvre les 17 applications, appuie sur chaque ligne et chaque bouton, et verifie l'argent, les motos et les ecritures
var g; var h; var T; var n := 0; var pb := 0
func _init() -> void: _go()
func ouvre() -> void: h._nettoie(); h.M = {}; h.libre = {}; h.recit.retire(); h.recit.tais(); g.hud.mode = "play"; g.bike.v = 0.0; h.photo = false; T.visible = false; T.bascule()
func ids() -> Array: T.queue_redraw(); await process_frame; await process_frame; return T.zones.map(func(z): return z[1])
func _go() -> void:
	g = load("res://main.tscn").instantiate(); root.add_child(g); await process_frame; g.set_process(false); h = g.hawma; g.campagne(true); T = h.tel; var P = h.P
	P.gagne(900000, "essai", "essai", true); P.d.xp = 20000; P.d.amendes = [{n = 400, m = "x", j = 1}, {n = 800, m = "y", j = 1}]; P.d.fourriere = ["cuxi"]; P.d.photos = [{f = "", t = "صورة", k = 0.5, j = 1}]
	for a in T.APPS:
		ouvre(); T.fais("app:" + a[0]); T.y0 = 0.0; var vus := {}; var L = await ids(); var k := 0
		T.y0 = 400.0; for x in await ids(): if not L.has(x): L.append(x)
		if L.size() < 1: pb += 1; print("TEL ECHEC app vide ", a[0])
		for x in L:
			if x == "retour" or x.begins_with("app"): continue
			ouvre(); T.fais("app:" + a[0]); await ids(); var m0: int = P.total(); T.fais(x); n += 1; k += 1
			if T.visible and T.page != "":
				for y in await ids(): if y != "retour" and k < 40: ouvre(); T.fais("app:" + a[0]); T.fais(x); T.fais(y); n += 1
			for i in 4: h.recit._process(0.1); g._process(0.033)
			if P.total() < 0: pb += 1; print("TEL ECHEC solde negatif apres ", x)
			g.hud.mode = "play"
		print("TEL ", a[0], " actions=", L.size())
	for i in 9: h.vie.avance(); await process_frame
	print("TEL jours=", P.d.jour, " logement=", P.d.logement, " motos=", P.d.motos, " total=", P.total(), " pret=", P.d.pret, " assure=", P.d.assure.keys(), " msgs=", P.d.msgs.size())
	print("TEL fin actions=", n, " problemes=", pb); quit(1 if pb > 0 else 0)
