extends SceneTree
# missions chronometrees conduites par le pilote automatique, dans la circulation : dit si les delais tiennent. CH=p07,p10
var g; var h; var R; const D := 1.0 / 30.0
func _init() -> void: _go()
func _go() -> void:
	seed(int(OS.get_environment("DZ_SEED")) if OS.get_environment("DZ_SEED") != "" else 3); g = load("res://main.tscn").instantiate(); root.add_child(g); await process_frame; g.set_process(false); h = g.hawma; R = h.recit; R.set_process(false); g.campagne(true); h.P.gagne(60000, "essai", "essai"); var tot := 0
	for id in OS.get_environment("CH").split(","):
		h._nettoie(); h.M = {}; h.P.d.essence[g.bike.modele] = 4.0; h.lance(id); var t := 0.0; var rates := []; var marge := 99.0; var n := 0; var imm := 0.0; var et := -1; var lp: Vector3 = g.bike.position
		while h.M.has("id") and t < 2400.0:
			var s: String = h.S[0]
			if R.choix.size() > 0 and R.ch_t > 0.6:
				if h.echec: rates.append("%d:%s" % [h.i, R.ch_fr.left(40)]); if rates.size() > 3: break
				var k := 0
				if s == "diag" and h.st.get("phase", "") == "verdict" and not h.echec: k = int(h.S[1].bon)
				if s == "ordre" and not h.echec: k = h.st.R.find(int(h.st.k))
				R.repond(k)
			if R.parle(): R.t = maxf(R.t, R.dur - 1.2)
			if s == "cherche" and g.target == null and not h.st.has("joint"): g.target = {name = "x", pos = h.st.bon.pos, quarter = "", main = false}; g._reroute()
			g.auto = g.target != null and not (s == "cherche" and h.loin(g.target.pos) < 6.0 and absf(g.bike.v) < 1.0)
			if not g.auto: g.bike.in_gas = 0.0; g.bike.in_steer = 0.0; g.bike.in_brake = 1.0
			if s == "defi" and h.st.get("ph", "") == "pret": Defis._resultat(h, h.S[1].seuils[1])
			if s == "course" and h.st.get("phase", "") == "course" and h.st.t > 3.0: h.st.k = 99999
			if s == "photo" and h.photo: h.S[2] = h.S[2].duplicate(); h.S[2].tol = 400.0; h.declenche()
			if s == "atelier": g.bike.deg.repare_tout()
			if h.st.has("reste") and h.st.has("max") and h.i != et and h.loin(g.target.pos if g.target != null else g.bike.position) < 9.0: marge = minf(marge, float(h.st.reste) / float(h.st.max)); et = h.i
			g._process(D); R._process(D); t += D; n += 1; if n % 120 == 0: await process_frame
		g.auto = false; tot += rates.size(); print("COND ", id, " ", "finie" if not h.M.has("id") else "NON FINIE etape %d %s" % [h.i, str(h.S).left(60)], " en ", int(t), " s, echecs ", rates, ", plus petite marge ", int(marge * 100) if marge < 90.0 else "-", " %")
	print("COND total echecs ", tot); quit()
