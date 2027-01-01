# Dzair Moto

Jeu de livraison à moto dans Alger, de la Grande Poste à Djamaâ El Djazaïr (Godot 4.7 ; Windows haute qualité, navigateur, Android).

- `src/` : code du jeu (ville, circulation, moto, interface).
- `carte/` : la ville entière (31 lieux, 8 052 carrefours, 12 688 rues, 4 800 îlots). `ville.bin` contient 1 267 tuiles de 160 m chargées autour du joueur, `reseau.bin` le relief, les rues et les adresses, `loin.bin` la ville vue de loin. Le tout est fabriqué par `tools/carte/` (voir son README).
- `shaders/` : façades, route mouillée, mer, pluie, passants.
- `models/` : modèles réels préparés (véhicules, motos, personnages, arbres, station, Maqam), voir `CREDITS.txt`.
- `assets/`, `sounds/` : fichiers générés par les scripts de `tools/`.
- `tools/` : scripts Python qui fabriquent modèles 3D, textures et sons à partir des images de `tools/src_images/`.

Régénérer les fichiers : `python3 tools/meshes.py && python3 tools/textures.py && (cd tools && python3 details.py && python3 photos.py && python3 people.py && python3 real.py sky wall curb decals plants crown pinetuft cloth tyre && python3 scooter.py) && python3 tools/cars.py && python3 tools/sounds.py`

Modèles réels : scripts Blender/Python dans `tools/pc/` (`dump.py` extrait, `veh.py` retire l'invisible et redresse les roues, `lod.py` fabrique 3 niveaux de détail, `vtex.py` textures et plaques, `moto0.py`/`moto.py` motos, `shoe.py` chaussures, `kyo.py` téléphone, `arme.py` armes des agents, `peds2.py` + `mkpeds.gd` passants et agents animés, `seats.py` + `mkdrv.gd` conducteurs, `trees.py` arbres). `tools/carte/voirie.py` calcule voies, feux, radars, barrages et places de stationnement.

Version 0.25.1-test, campagne « ولد الحومة » ouverte à toute la ville (`src/hawma.gd`, `src/centre.gd`, `src/contenu/`) : essais automatiques `DZ_SMOKE=1` (partie complète), `DZ_STAT=3` (circulation), `4` (radars, barrages), `5` (dégâts), `6` (contrôle de police), `7` (pluie), `8` (scènes reproductibles), `9` (chute et relevage). Panneau de mise au point dans le jeu : F3 (voir `SUIVI_REALISME.md`).

Deux rendus : `Gfx.PC` (Forward+ sous Windows : lumière indirecte, reflets, occlusion, relief des façades, lampadaires réels) et rendu compatible (site, téléphone). `python3 tools/lite.py <dossier>` crée la copie allégée utilisée pour le site et l'APK. Après son import, `godot --headless --path <dossier> --script tools/allege.gd` retire le poids inutile des modèles.

Tests : `DZ_SMOKE=1 godot --headless --path .` (le pilote automatique fait des livraisons et doit afficher `SMOKE all ok`).

Version navigateur : `sh web/build.sh build/site` (un paquet de textures pour téléphone, un pour ordinateur). `?virage` dans l'adresse démarre dans le virage de référence.

Publication : chaque envoi sur `jeu-moto` teste le jeu (Linux puis vrai Windows) et met à jour la version `dzair-moto-test` (programme PC, site, APK de test). Le lien final `dzair-moto-latest` n'est mis à jour que si le message de commit contient `[final]`.


## Constantine (deuxième ville, en pause)

En pause depuis la 0.13 : `Carte.PAUSE` la cache du menu et les exports l'excluent. Les sources restent dans le dépôt.

Le dossier `carte/cst/` contient Constantine : rues réelles (sens uniques, ponts, limitations), relief, immeubles posés sur les emprises réelles, monuments et ponts.
Il est fabriqué par `tools/cst/tout.sh` à partir de l'archive des sources (données Overture Maps / OpenStreetMap, relief, emprises) et du modèle `constantine.glb` fournis par l'auteur du jeu :
`c2a.py` relève les tabliers des ponts et l'emprise des monuments, `c1.py` construit le graphe des rues, `c2.py` calcule les profils en long et aplanit le relief sous les chaussées, `c4.py` extrait monuments et ponts, `c3.py` écrit les fichiers du jeu.
Le choix de la ville se fait dans le menu ; `DZ_VILLE=1` force Constantine pour les essais (`DZ_VILLE=1 DZ_SMOKE=1`).
