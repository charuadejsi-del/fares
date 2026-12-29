# Dzair Moto

Jeu de livraison à scooter dans un quartier inspiré d'Alger (Godot 4.3, Android).

- `src/` : code du jeu (ville, circulation, moto, interface).
- `shaders/` : façades, route mouillée, mer, pluie, passants.
- `assets/`, `sounds/` : fichiers générés par les scripts de `tools/`.
- `tools/` : scripts Python qui fabriquent modèles 3D, textures et sons à partir des images de `tools/src_images/`.

Régénérer les fichiers : `python3 tools/meshes.py && python3 tools/textures.py && (cd tools && python3 details.py && python3 photos.py && python3 people.py && python3 real.py sky wall curb decals plants crown pinetuft cloth tyre && python3 scooter.py) && python3 tools/cars.py && python3 tools/sounds.py`

Tests : `DZ_SMOKE=1 godot --headless --path .` (le pilote automatique fait des livraisons et doit afficher `SMOKE all ok`).

Version navigateur : `sh web/build.sh build/site` (un paquet de textures pour téléphone, un pour ordinateur). `?virage` dans l'adresse démarre dans le virage de référence.

Publication : chaque envoi sur `jeu-moto` met à jour la version `dzair-moto-test` (APK de test + site). Le lien final `dzair-moto-latest` n'est mis à jour que si le message de commit contient `[final]`.
