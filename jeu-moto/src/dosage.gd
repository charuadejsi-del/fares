class_name Dosage
## Difficulte progressive : legere au premier chapitre, entiere aux deux derniers. Rang 0 a 4.
const TEMPS := [0.0, 1.8, 1.35, 1.12, 1.0]          # 0 : aucun chronometre
const CHOC := [0.35, 0.60, 0.85, 1.0, 1.0]          # part des chocs qui abime la marchandise ou inquiete le passager
const CHUTES := [99, 2, 1, 0, 0]                    # chutes tolerees en plus du contrat
const TROP := [1e9, 14.0, 8.0, 5.0, 5.0]            # secondes au-dessus de la vitesse demandee
const PERDU := [[140.0, 20.0], [115.0, 15.0], [90.0, 11.0], [75.0, 9.0], [75.0, 9.0]]      # poursuite : distance et duree avant de perdre l'autre
const RIVAL := [0.80, 0.88, 0.95, 1.0, 1.0]
const SEUIL := [2.5, 1.7, 1.3, 1.0, 1.0]            # limite du bronze dans les epreuves de la campagne
static func rang(M: Dictionary, P: Partie) -> int:
	if M.is_empty(): return 0
	match Contenu.genre(M.id):
		"p": return clampi(Contenu.liste("p").find(M.id) / 8, 0, 4)
		"d": return 3      # les defis sont des records : ils ne changent pas
	var n := 0; for k in P.d.fait: if str(k).begins_with("p"): n += 1
	return clampi(int(M.get("diff", 1)) - 1 + (1 if n >= 20 else 0), 0, 4)
