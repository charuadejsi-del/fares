extends SceneTree
# les trois fins restent accessibles : pour chacune, on prend a chaque choix la reponse qui la favorise, dans la campagne seule
func _init() -> void:
	var mal := 0
	for but in ["quart", "ent", "cond"]:
		var P := Partie.new(); var A: Dictionary = P.d.axe
		for id in Contenu.liste("p"):
			var m := Contenu.mission(id); _plus(A, m.get("gain", {})); _pas(P, m.E, but)
		var f := P.fin_calculee(); print("FIN visee ", but, " -> ", f, "  ", A, "  derniere decision ", P.d.choix.get("derniere", "")); if f != but: mal += 1
	quit(mal)
func _plus(A: Dictionary, e: Dictionary) -> void: for a in e.get("axe", {}): A[a] = float(A[a]) + float(e.axe[a])
func _pas(P: Partie, E: Array, but: String) -> void:
	for s in E:
		if s[0] == "effet": _plus(P.d.axe, s[1]); for k in s[1].get("choix", {}): P.d.choix[k] = s[1].choix[k]
		elif s[0] == "finance": _plus(P.d.axe, {axe = {quart = 2}} if but == "quart" else {axe = {ent = 1}})
		elif s[0] == "si": _pas(P, s[3] if str(P.d.choix.get(s[1], P.d.stats.get(s[1], ""))) == str(s[2]) else s[4] if s.size() > 4 else [], but)
		elif s[0] == "choix":
			var b: Array = s[4][0]; var bv := -99.0
			for c in s[4]:
				var x: Dictionary = c[2].get("axe", {}) if c.size() > 2 else {}; var v := 0.0; for a in x: v += float(x[a]) * (1.0 if a == but else -0.6)
				if v > bv: bv = v; b = c
			if b.size() > 2: _plus(P.d.axe, b[2]); for k in b[2].get("choix", {}): P.d.choix[k] = b[2].choix[k]
			if b.size() > 2: for k in b[2].get("v", {}): P.d.stats[k] = b[2].v[k]
