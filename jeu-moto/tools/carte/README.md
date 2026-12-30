# Fabrication de la carte

Ces scripts transforment le fichier `Alger_Libre.html` (plan, relief et monuments) en données du jeu dans `carte/`.
Les chemins de travail sont ceux de la machine de développement : les adapter avant de les relancer.

1. `b1.py`, `b2.py` : masques des îlots et graphe des rues.
2. `b3.py` : réseau complet (rocade, avenues, rues, montée du Maqam, ponts).
3. `b4.py` : relief pour la conduite et pour l'image, murs et talus de la montée.
4. `b5.py`, `b6.py` : trottoirs, façades, arbres, lampadaires, marquages, voitures garées, conteneurs, par tuile de 160 m.
5. `mon.py`, `fac.py` : Grande Poste, Djamaâ El Djazaïr et textures de façades.
6. `pack.py` : écrit `ville.bin`, `reseau.bin`, `loin.bin`, `plan.png` et `sol.png`.

`tout.sh` relance les étapes 2 à 6 (environ une minute).
