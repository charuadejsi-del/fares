# DTF Studio

Prépare une image pour l’impression DTF : agrandissement ×4 par IA, retrait du fond, nettoyage des contours et export en PNG transparent 300 DPI. Tout se passe dans le navigateur : les images ne sont envoyées nulle part.

## Utiliser
1. Ouvrir, déposer ou coller une image. Le fond est détecté : damier, noir, uni, couleur ou décor réel.
2. Choisir le textile. Sur **Noir**, les grands aplats noirs sont retirés (le tissu les remplace) : ce fichier ne convient qu’à un textile noir.
3. **À vérifier** : les zones ambiguës sont colorées ; répondre « Dessin » ou « Fond ». Par défaut elles sont presque toujours gardées.
4. Vérifier sur plusieurs couleurs de textile, en zoomant sur les bords.
5. Corriger si besoin : **Zone** retire un reste de fond d’un clic (ou rebouche un trou), **Effacer** et **Restaurer** sont des pinceaux.
6. Indiquer la largeur en cm et télécharger.

Limites : un objet blanc posé sur un fond blanc sans contour peut être entamé (utiliser **Restaurer**) ; les textes déformés de l’image d’origine ne sont pas corrigés. La reconnaissance des objets demande environ 1,5 Go de mémoire : elle est désactivée d’office sur téléphone.

## En ligne
https://fares-dtf-studio.netlify.app (projet Netlify `fares-dtf-studio`, distinct de la vitrine). Le navigateur propose de l’installer ; il s’ouvre hors ligne après la deuxième visite avec une image traitée.

Le site a été déployé à la main : un envoi sur GitHub ne le met pas à jour. Pour l’automatiser, relier ce dépôt au projet Netlify avec *Base directory* = `dtf-studio`, sans commande de compilation.

## Lancer sur un ordinateur
Avec Python 3 : `python serve.py`, puis ouvrir http://localhost:8080. Double-cliquer sur `index.html` ne fonctionne pas.

## Code
- `engine.js` : détourage (fonctions pures). `segment` décide zone par zone, `buildMask` applique les décisions, `refine` nettoie les bords · `worker.js` : IA et enchaînement · `app.js` : interface
- Tests : `node --test tests/*.mjs`
- `models/` : Real-ESRGAN `realesr-general-x4v3` converti en ONNX (BSD-3) et IS-Net `isnet-general-use` aux poids réduits en 8 bits (Apache-2.0). IS-Net n’est qu’un second avis : il est ignoré quand sa réponse est floue, ce qui arrive sur les planches chargées · `vendor/` : onnxruntime-web 1.31.1 (MIT)
