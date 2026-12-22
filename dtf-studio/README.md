# DTF Studio

Prépare une image pour l’impression DTF : agrandissement ×4 par IA, retrait du fond, nettoyage des contours et export en PNG transparent 300 DPI. Tout se passe dans le navigateur : les images ne sont envoyées nulle part.

## Utiliser
1. Ouvrir, déposer ou coller une image. Le fond est détecté : damier, noir, uni ou couleur.
2. Vérifier sur plusieurs couleurs de textile, en zoomant sur les bords.
3. Corriger si besoin : **Zone** retire un reste de fond d’un clic (ou rebouche un trou), **Effacer** et **Restaurer** sont des pinceaux.
4. Indiquer la largeur en cm et télécharger.

Limites : le fond doit être à peu près uniforme (pas de photo prise dans une pièce ou un paysage). Sur fond blanc, les blancs enfermés dans le dessin sont conservés : utiliser **Zone** pour les retirer.

## Mettre en ligne (Netlify)
Créer un **nouveau** site, distinct de la vitrine, à partir de ce dépôt avec *Base directory* = `dtf-studio`. Aucune compilation. Le navigateur propose ensuite d’installer le logiciel ; il s’ouvre hors ligne après la deuxième visite avec une image traitée.

## Lancer sur un ordinateur
Avec Python 3 : `python serve.py`, puis ouvrir http://localhost:8080. Double-cliquer sur `index.html` ne fonctionne pas.

## Code
- `engine.js` : détourage (fonctions pures) · `worker.js` : IA et enchaînement · `app.js` : interface
- Tests : `node --test tests/*.mjs`
- `models/` : Real-ESRGAN `realesr-general-x4v3` converti en ONNX (BSD-3) · `vendor/` : onnxruntime-web 1.31.1 (MIT)
