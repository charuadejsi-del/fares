# DTF Studio

Prépare une image pour l’impression DTF à partir d’une simple phrase : « enlève le fond, touche pas aux lunettes noires, 4K ». Le résultat est un PNG transparent 300 DPI. Tout se passe dans le navigateur : les images ne sont envoyées nulle part.

## Utiliser
1. Ouvrir, déposer ou coller une image.
2. Écrire la demande en français, arabe, darija ou anglais, puis **Lancer**. Les fautes de frappe courantes sont comprises.
3. Continuer la conversation : « enlève aussi le texte », « remets le chapeau », « annule ».
4. Vérifier sur plusieurs couleurs de textile, corriger au pinceau si besoin, indiquer la largeur et télécharger.

| Pour… | Écrire par exemple |
|---|---|
| retirer le fond sans toucher à un objet | supprime le fond mais garde les lunettes noires |
| retirer un objet | enlève le logo en bas, efface les chaussures rouges |
| ne garder qu’une chose | garde seulement le chien · خلي غير السيارة الحمراء |
| agrandir sans détourer | 4K sans toucher au fond |
| obtenir un rendu autocollant | automatique ; pour changer : contour blanc · sans relief · sans finition |
| préparer pour un textile | fond transparent pour t-shirt noir 28 cm |

Sur textile noir, les grands aplats noirs sont retirés : ce fichier ne convient qu’à un textile noir.

**Finition pro** : contour noir régulier, cadres photo redressés avec un filet blanc, lettres en relief. Elle est appliquée d’office à chaque nouvelle image dont le fond est retiré ; écrire « sans finition », « sans relief » ou « contour blanc » pour changer. Les photos, les visages et les textes ne sont pas redessinés.

**Couleurs vives** : tons moyens éclaircis et couleurs renforcées, noirs, gris et peaux ménagés (« garde les couleurs d’origine » pour l’éviter). Courbe et épaisseur du contour (1,25 mm) mesurées sur neuf visuels finis.

**Signature et contours d’origine** : une signature au trait clair remplie de noir devient blanche (« signature d’origine » pour la garder telle quelle ; il faut l’IA complète). « Enlève le contour blanc » ou « enlève le contour noir » retire celui qui entoure les écritures en couleur dans l’image ; une étiquette ou une bande posée derrière un texte n’est pas touchée.

## Matériel
- **IA complète** : ordinateur avec Chrome ou Edge et une carte graphique d’au moins 4 Go (2 Go de mémoire vidéo utilisés). Premier usage : 380 Mo à télécharger, une seule fois. Sans carte graphique, elle fonctionne aussi, mais il faut compter plusieurs minutes par image.
- **IA légère** : choisie d’office si la carte graphique n’est pas accessible. Elle retire le fond, sans viser un objet précis. Rien n’est chargé sur téléphone.

## Limites
- Retirer un objet laisse un trou transparent : ce qui était caché derrière n’est pas inventé.
- Le vocabulaire couvre environ 330 notions (`WORDS` dans `intent.js`). Un mot inconnu est signalé, jamais ignoré.
- La mise en page n’est pas recomposée : pas de lettres penchées, d’élément déplacé ni de photo inventée.
- Une ombre ou un reflet peut rester collé à un objet ; les textes déformés de l’image d’origine ne sont pas corrigés.

## En ligne
https://fares-dtf-studio.netlify.app (projet Netlify `fares-dtf-studio`, distinct de la vitrine). Le navigateur propose de l’installer ; il s’ouvre hors ligne après la deuxième visite avec une image traitée.

Le site a été déployé à la main : un envoi sur GitHub ne le met pas à jour. Pour l’automatiser, relier ce dépôt au projet Netlify avec *Base directory* = `dtf-studio`, sans commande de compilation.

## Lancer sur un ordinateur
Avec Python 3 : `python serve.py`, puis ouvrir http://localhost:8080. Double-cliquer sur `index.html` ne fonctionne pas.

## Code
- `intent.js` : comprend la phrase (règles et lexique, sans IA, donc prévisible) · `messages.js` : réponses
- `sam.js` : SAM 3 dans le navigateur · `scene.js` : objets reconnus → ce qu’on garde, ce qu’on efface
- `frames.js` : cadres photo · `letters.js` : lettres en couleur unie · `finish.js` : contour, filet, relief · `ink.js` : signature en blanc, contours d’origine des écritures · `colour.js` : couleurs vives · `checker.js` : damier et liseré blanc
- `engine.js` : détourage et finition des bords · `worker.js` : enchaînement · `app.js` : interface
- Tests : `node --test tests/*.mjs`

### Ajouter un mot
Un synonyme : l’ajouter à la bonne ligne de `WORDS`. Une nouvelle notion demande aussi de recalculer `models/sam3-words.*` : `python tools/prepare_sam3.py`.

### Modèles
- **SAM 3** (Meta, licence SAM : `models/LICENSE-SAM3.txt`). Poids téléchargés depuis `ai-babai/sam3-text-onnx` sur Hugging Face, version figée et empreinte SHA-256 vérifiée. `models/sam3-vision-graph.onnx` refait le même calcul en petites tranches : 1,9 Go de mémoire vidéo au lieu de plus de 4, résultat identique. `models/sam3-words.*` évite de télécharger la partie texte (393 Mo).
- **IS-Net** `isnet-general-use`, réduit en 8 bits (Apache-2.0) : sujet des vraies photos, et IA légère.
- **Real-ESRGAN** `realesr-general-x4v3` en ONNX (BSD-3) : agrandissement.
- `vendor/` : onnxruntime-web 1.31.1 (MIT).
