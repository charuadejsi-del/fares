# Refait toutes les donnees de Constantine (carte/cst/) a partir de l'archive des sources et du modele constantine.glb.
cd "$(dirname "$0")" && python3 c2a.py && python3 c1.py && python3 c2.py && python3 c4.py && python3 c5.py && python3 c3.py
