# Suivi réalisme

**Version de départ :** 0.11-test, commit `c204f28`, branche `jeu-moto`.
**Version en cours :** 0.12-test (Godot 4.7.2, Forward+ sous Windows).
**Revenir en arrière :** `git checkout c204f28 -- jeu-moto`. Les sauvegardes 0.11 se chargent dans la 0.12, et l'inverse reste possible (les clés nouvelles sont ignorées).

## Intégré

| Lot | Contenu | Fichiers principaux |
|---|---|---|
| 1 Circulation | Giratoires (capacité, priorité, sortie), étages des ponts, carrefours voisins, rabattement alterné aux barrages, demi-tours, clignotants, feux stop, roues braquées | `src/life.gd`, `src/carte.gd`, `shaders/phare.gdshader` |
| 2 Accidents | Marques locales, pièces détachables, effets de conduite, 4 ateliers par ville, réparation partielle, peinture, remorque, dégâts légers des voitures | `src/degats.gd`, `src/atelier.gd`, `shaders/degats.gdshaderinc` |
| 2 Chute | Glissade, relevage par le pilote, moto redressée, remise en selle sur place | `src/releve.gd`, `src/rider.gd`, `src/bike.gd` |
| 3 Pluie | Humidité, flaques, séchage, abri réel des ponts et tunnels, reflets des sources mobiles, visière, adhérence | `src/meteo.gd`, `shaders/eau.gdshaderinc`, `sol`, `trot_*`, `rain`, `visiere` |
| 4 Police | Contrôle en 12 étapes par le même agent, interruptions, feu rouge distingué d'un arrêt, porte bloquée, barrage habité, agent à pied qui rejoint sa voiture, sous-titres en darija, éclairage de nuit | `src/patrouille.gd`, `src/agent.gd`, `src/garde.gd` |
| Outils | Panneau F3, scènes reproductibles F4/F5, pluie F6, sortie F7. Actif seulement si la version contient « test » | `src/dev.gd` |

## Essais

`DZ_VILLE=0` Alger, `DZ_VILLE=1` Constantine : `DZ_VILLE=1 DZ_STAT=6 godot --headless --path .`

| ID | Statut | Preuve |
|---|---|---|
| T01 | Test logique uniquement | `DZ_STAT=3`, blocage aux barrages : 14 véhicules avant, 0 ou 1 après |
| T02 | Partiel | `DZ_STAT=3`, 15 scènes de 75 s, 116 véhicules : 4 paires encore imbriquées plus de 1,5 s |
| T03 | Test logique uniquement | `DZ_STAT=3`, scènes ponts, mauvais étage ≤ 0,03 véhicule |
| T04 | Partiel | apparitions interdites dans le champ de vision ; non filmé |
| D01 à D05 | Test logique, captures fixes | `DZ_STAT=5`, 28 contrôles par ville |
| M01 | Partiel | deux motos fournies : TMAX et S1000RR ; VMAX et CUXi absentes |
| M02 | Test logique, captures fixes | `DZ_STAT=9` |
| M03, R01, R03 | Test logique, captures fixes | `DZ_STAT=7` |
| R02 | Partiel | captures fixes ; le mouvement reste à voir en jeu |
| R04 | Partiel | sources analytiques, indépendantes du champ de la caméra ; non filmé |
| P01 à P07 | Test logique, captures fixes de P01 et P04 | `DZ_STAT=6`, 20 contrôles par ville |
| Intégration nuit, pluie, poursuite, choc, contrôle | Test logique uniquement | `DZ_STAT=10` |
| V01 | Non exécuté | témoins et secours : lot 6 |
| V02 | Test logique uniquement | `DZ_SMOKE=1`, livraisons automatiques dans les deux villes |
| F01 | Non exécuté | demande la GTX 1650 SUPER ; panneau F3, page performance |
| F02 | Test logique uniquement | `DZ_STAT=6`, nombre de nœuds constant sur 5 cycles |
| F03 | Non exécuté | dépend de la compilation Windows de la CI |

## Limites connues

- Partie automatique d'Alger, graine 2 : un échec sur trois essais (1 livraison en 1 500 s), cause non trouvée.
- Pas de carte graphique dans l'environnement de travail : fluidité et mouvement des reflets à confirmer sur le PC cible.
- Constantine : pas de voitures garées ni de piétons ; façades reprises d'Alger ; Sidi M'Cid abaissé d'environ 6 m.
- Le site et l'APK utilisent le rendu allégé : contrôle de police sans descente de l'agent.
- Marques réelles sur les véhicules et uniformes : droits à vérifier avant une diffusion publique.

## Prochaine action

Lot 6 : témoins et intervention unique des secours (V01), piétons et voitures garées à Constantine, façades d'après les photos fournies, sons.
