# Suivi réalisme

**Version de départ :** 0.11-test, commit `c204f28`, branche `jeu-moto`.
**Version en cours :** 0.71-test (PC ; site et APK restent en 0.48) (voir plus bas). Étape décrite ici : 0.14-test, campagne « ولد الحومة » (Godot 4.7.2, Forward+ sous Windows). Version précédente : 0.13-test, commit `b310b64`.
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

### Version 0.13

| Lot | Contenu | Fichiers principaux |
|---|---|---|
| Véhicules | 8 voitures, 4 motos, autocars Coaster et Scania, tracteur et remorque articulée, logos d'origine, vernis et reflets | `src/veh.gd`, `src/life.gd`, `src/bike.gd`, `src/reflets.gd`, `shaders/veh_*.gdshader` |
| Garage | Film d'entrée (à passer), choix des motos et couleurs, départ | `src/hangar.gd`, `src/hud.gd` |
| Chute | Roulé, relevage et marche d'après captures de mouvement, pieds posés | `src/releve.gd`, `src/rider.gd`, `models/rider/chute.bin` |
| Police | Tolérance de 6 km/h, poursuite au-delà de 15, motif affiché, contrôle imposé quand la patrouille reste collée | `src/garde.gd` |
| Caméra | Distance lissée, passe au-dessus des véhicules proches | `src/main.gd` |
| Pluie | Gouttes, impacts, gerbes et embruns des roues, gouttes sur les carrosseries, orage | `src/pluie.gd`, `shaders/goutte.gdshader`, `shaders/impact.gdshader` |
| Rues | Balcons, ferronneries, stores, enseignes, linge, jardinières, perrons, terrasses et soubassements en relief (PC, Alger) | `src/facades.gd`, `shaders/balcon.gdshader`, `shaders/ferron.gdshader`, `shaders/store.gdshader` |
| Installateur | `DzairMoto-Setup.exe` (Inno Setup, sans droits administrateur, non signé) | `tools/setup/dzair-moto.iss` |
| Circulation (0.14) | Les voitures n'apparaissaient que dans la rue du joueur : une condition avalait le choix de la rue. Corrigé, et la voie du front de mer, fermée aux deux bouts, est moins chargée | `src/life.gd` |
| Constantine | En pause : cachée et absente des téléchargements, sources conservées | `src/carte.gd` (`PAUSE`), `export_presets.cfg` |

## Campagne « ولد الحومة » — Alger-Centre (0.14)

**Secteur jouable :** `src/centre.gd`, un seul polygone (`PERIM`, x −3865 à −2690, z −2600 à −1235, environ 1,1 × 1,35 km) lu par le GPS, le trafic, les missions, les radars, les ateliers et la carte. 847 tronçons ouverts, 66 rues fermées par un chantier ou des barrières visibles, annoncées avant le dernier carrefour. Constantine et le choix de ville : désactivés, sources conservées.
**Repères confirmés sur la carte :** Grande Poste, place Émir Abdelkader, jardin de l'Horloge, Didouche Mourad, place Audin, L'Agha, Tafourah, front de mer.
**À vérifier :** la carte est stylisée. Les tracés de Larbi Ben M'Hidi, Khemisti, Pasteur, Ali Boumendjel, El Khettabi et Krim Belkacem suivent la forme générale ; les 40 commerces et immeubles ajoutés sont fictifs ; station, supérette et cour fermée ont été déplacées sur le quai de Tafourah.

### Contenu

| Bloc | Prévu | Codé | Joué par le robot | Bloqué ou manquant |
|---|---|---|---|---|
| Missions principales | 40 | 40 (5 chapitres, 3 fins, générique) | 40, deux séries de choix | voix ; pas encore jouées par un humain |
| Missions secondaires | 60 | 60 (10 par famille) | 60 | voix |
| Missions humoristiques | 30 | 30 | 30 | voix |
| Défis à médailles | 30 | 30 (slalom, équilibre, stationnement, freinage, côte, autonomie, tour) | 30, résultat simulé | seuils or, argent, bronze à régler en jeu |
| Événements spontanés | 50 | 50 | 50, retour à la normale vérifié | |
| Personnages récurrents | 20 | 20 (routine, avis, souvenirs) | présence et appels | voix |
| Applications du téléphone | 17 | 17 | 17, 125 actions | |

« Joué par le robot » : chaque étape est lancée, le trajet est vérifié dans le secteur, la partie est sauvée et rechargée à chaque point de reprise, le paiement est contrôlé. La moto est posée au but : le robot ne prouve ni la difficulté, ni le plaisir de conduite. Seules les missions 01 à 03 ont été conduites de bout en bout par le pilote automatique.

### Règles

- **Sauvegarde :** `user://hawma.json`, écriture d'un bloc et copie `hawma.bak.json`. La mission est notée faite dans la même écriture que l'argent : recharger ne paie pas deux fois. L'ancienne partie est copiée dans `dzair_avant_centre.cfg` et reste celle du mode libre (motos, dégâts, teintes).
- **Fin :** la plus haute des trois notes (quartier, entreprise, conduite). À égalité, la dernière grande décision tranche, puis quartier, entreprise, conduite.
- **Argent :** prix de jeu. TMAX d'occasion 180 000 DZD, CUXi 28 000, litre 48 (consommation multipliée par 9). Amendes fictives, quatre barèmes dans Paramètres.
- **Sans argent :** le voisin apporte 1,5 litre gratuitement, la dépanneuse passe toujours, les livraisons restent ouvertes.

### Ressources manquantes

Voix en darija (sous-titres arabes et français seulement), geste du plein d'essence, second modèle de casque, `VMS_Jeu.glb` (non fourni). Quatorze modèles d'habitants servent vingt personnages : douze ont des vêtements recolorés (`tools/pc/agents/teintes.py`).

### Essais de la campagne

`godot --headless --path . --script res://tools/essais/<nom>.gd`

| Essai | Résultat |
|---|---|
| `parcours` : nouvelle partie, CUXi, deux missions et pizza sous la pluie conduites par le pilote automatique, contrôle au barrage, chute à droite, réparation d'une pièce, panne sèche, sauvegarde et reprise | 12 contrôles réussis |
| `campagne` (`CH=p`, `s`, `r` ou `d`, `OPT=0` ou `1`) : chaque mission, trajet dans le secteur, sauvegarde et reprise à chaque étape, paiement unique | 160 sur 160 |
| `DZ_CAMP=3` : chaque point de reprise des 160 missions est raté puis recommencé | 1 323 reprises, 0 erreur ; aussi joué dans la version compilée Windows |
| `DZ_CAMP=2 DZ_SEED=n` : joueur imprévisible (touches, téléphone, police, pause, garage) | 900 s par graine, 0 arrêt |
| `papiers` : échange de la main à la main sur les six motos, amende, papiers retenus, guichet | tout juste, mains à 4–6 cm |
| `services` : commerces, garage, assurance, amendes | 13 sur 13 |
| `conduite` : missions chronométrées conduites dans la circulation | délais tenus, marge minimale 24 % |
| `moto` : CUXi 95 km/h, freinage 60-0 13,8 m (avant 14,9), rayon à 60 km/h 24 m (avant 32) | mesuré |
| `fins` : à chaque choix, la réponse qui favorise la fin visée | trois fins accessibles |
| `evenements` : cinquante événements, réponse, puis voitures, rues, lumière et habitants remis en place | 50 sur 50 |
| `DZ_STAT=3 DZ_LIEU=ville DZ_DUREE=600` : dix minutes de circulation autour de la Grande Poste, 116 véhicules | moyenne 31 km/h ; 11 km/h avant correction. 29 arrêts de plus de 25 s, une paire encore imbriquée |
| `telephone` : 17 applications, chaque bouton | 0 problème |
| `DZ_SMOKE=1`, `DZ_STAT=4, 5, 6, 7, 9, 10` | réussis |
| Fluidité sur i3 13e génération et GTX 1650 SUPER | **non mesurée**, pas de carte graphique ici |

## Version 0.71 : la marche et la course du joueur (PC)

Demande : « و المشي تاعي » (trop faible).

| Mesure (sans écran) | Avant | Maintenant |
|---|---|---|
| Marche | 1,50 m/s | 1,80 m/s, puis petit trot à 2,75 m/s s'il continue tout droit |
| Course (Maj, ou gaz à la manette) | 3,45 m/s | 5,10 m/s |
| Arrivée à 1,5 m/s | 1,03 s | 0,67 s |
| Quart de tour en marchant | 0,42 s | 0,30 s |
| Arrêt depuis la marche | 1,03 s et 0,77 m | 0,42 s et 0,33 m |
| Arrêt depuis la course | 1,12 s et 1,66 m (à 3,45 m/s) | 0,68 s et 1,28 m (à 5,10 m/s) |
| Descendre de la moto et ôter le casque | 4,6 s | 3,4 s |

Aussi : foulée de sprint allongée (cuisses et bras), buste plus penché, caméra qui recule et suit plus vite en courant ; Ctrl garde la marche ; il reste au pas près d'une personne ou de son véhicule ; au trot, il bouscule un passant de l'épaule, en course il le renverse.

Circulation : sur les avenues à deux files, coupées tous les 50 m environ, une voiture bloquée derrière quelqu'un de lent change maintenant de file (avant, il fallait 34 m libres devant elle, ce qui n'arrivait presque jamais). Joueur à 16 km/h sur trois trajets : 109 s de voitures collées derrière lui, contre 189 s avant.

Fichiers : `src/balade.gd`, `src/marcheur.gd`, `src/life.gd`. Contrôlé ici : mesures ci-dessus et planche d'images de la course et du trot. Non fait : essai à la manette et sur le PC de l'utilisateur.

## Version 0.70 : la conduite des autres, et personne au milieu de la route (PC)

Demande : « سياقة ناس ليلعبو ف مهمة ضعيفة جدا و سياقة ناس بلا مهمة ف حر ثاني ضعيفة جدا », puis « بلاكة في نص طريق و مينداك عبد ذيما نلقاه في نص طريق بدون سبب ».

| Lot | Contenu | Fichiers |
|---|---|---|
| Motards des missions | Conduite réécrite : lecture des virages à venir, freinage avant l'entrée, choix de la ligne entre les voitures, contre-braquage, inclinaison selon la force subie, rapports et son du moteur, coins arrondis, contact avec le joueur | `src/motard.gd`, `src/action.gd` |
| Motards de la ville | Quatre motards hors mission (deux en qualité basse), chacun son tempérament ; trajets réels, feux, barrages, salut au klaxon à côté du joueur | `src/motos.gd`, `src/main.gd` |
| Voitures | Tempérament par conducteur (reprise, virages, distance, files) ; allures relevées ; vue plus longue à grande vitesse ; le joueur lent est doublé quand la voie d'en face est libre ; un coup de klaxon du joueur fait se ranger la voiture devant ; les voitures voient les motards | `src/life.gd` |
| Panneaux | Panneaux de barrage et radars au bord du trottoir, jamais dans un carrefour (deux panneaux sans place retirés) | `src/garde.gd`, `src/carte.gd` |
| Piétons | Plus personne sur les terre-pleins et les îlots ; traversée sans arrêt et plus vive ; personne ne s'engage si le joueur arrive ; un habitant laissé sur la chaussée rejoint le trottoir | `src/life.gd`, `src/hawma.gd` |

Mesuré ici, sans écran (trois minutes de ville, quatre motards) : 34 à 44 km/h de moyenne, pointe à 99, à moins de 25 cm de la bordure 0 à 4 % du temps, aucun contact avec une voiture sur la dernière mesure (0 à 0,7 % sur la précédente). Vitesse moyenne des voitures presque inchangée en centre-ville (21 km/h dans les petites rues) : les pâtés de maisons y sont courts. Non fait : essai sur le PC de l'utilisateur.

## Version 0.69 : la carte en relief (PC)

Demande : « زيد طور خريطة الي حاجة عالمية » et « الايقونة للتحت منقدرش نشوف واش كاين تحتها ».

| Lot | Contenu | Fichiers |
|---|---|---|
| Ville en volume | Les 90 201 bâtiments, le relief, les 16 883 arbres, la mer et les monuments (Grande Poste, Maqam, grande mosquée), dans un monde à part, caméra inclinée | `src/plan3d.gd`, `carte/plan3d.bin`, `carte/plan_sols.png`, `tools/pc/plan3d.py` |
| Jour et nuit | La carte suit l'heure du jeu : ombres le jour, fenêtres et avenues éclairées la nuit | `src/plan3d.gd` |
| Repères | Un dessin et une couleur par genre de lieu (36 icônes) à la place des points bleus ; les repères s'écartent au lieu de se couvrir ; nom et genre sous la souris | `src/reperes.gd`, `src/plan_vue.gd`, `assets/ui/p_*.svg` |
| Noms | Rues le long de leur tracé, quartiers, mer ; échelle | `src/plan_vue.gd` |
| Itinéraire | Ruban posé sur la rue, qui avance vers l'arrivée | `src/plan3d.gd` |
| Commandes | Molette : zoom sous la souris ; clic droit tenu, ou stick droit à la manette : tourner et incliner ; boussole : retour au nord ; glissé avec élan | `src/plan_vue.gd`, `src/hud.gd`, `src/manette.gd` |
| Filtres | « ماكلة » et « حوانت » en plus | `src/hud.gd` |

Téléphone et site : carte d'avant, les nouvelles données ne sont pas dans leurs téléchargements.
Contrôlé ici : ouverture, zoom, rotation, glissé, choix d'un lieu, retour au nord, fermeture, sans erreur de script ; images de jour, de près et de nuit. Non mesuré : images par seconde de la carte sur la GTX 1650 SUPER.

## Version 0.68 : le garage dans la ville (PC)

Demande : « حاب كي نحب طونوبيل نروح من خريطة باش نبدلها ، نروح حتي نلحق و يتفتح القراج ».

| Lot | Contenu | Fichiers |
|---|---|---|
| Bâtiment | Garage 03 sur le front de mer, près de la Grande Poste : bardage noir, lames de bois, enseigne, porte à lames qui s'ouvre quand le joueur arrive, intérieur visible par la porte | `src/repaire.gd`, `assets/garage_porte.jpg` |
| Carte | Repère du garage sur la grande carte et la mini-carte ; un appui dessus donne la route | `src/hud.gd` |
| Entrée | On entre en roulant, on change de véhicule ou on le prépare, puis « اخرج للمدينة » : sortie par la même porte, la partie continue | `src/main.gd`, `src/hangar.gd` |
| Campagne | Seuls les véhicules achetés sont proposés ; pas d'entrée pendant une mission ni avec la police derrière | `src/main.gd`, `src/repaire.gd` |
| Abords | Palmiers, bancs et buissons retirés à cet endroit | `src/city.gd` |
| Motos des autres | Chacune a sa propre immatriculation | `src/motard.gd` |

Contrôlé ici : vues de la rue, entrée par la porte, menu du garage, sortie devant la porte avec la campagne toujours active, sans erreur de script. Non fait : essai sur le PC de l'utilisateur.

## Version 0.67 : missions reliées et nouvelles façons de jouer (PC)

Demande : « لا يوجد تناسق في مهام و الامور مخربطة », puis « ركزلي علي مهمات مش كتيبة برك ركز ايضا علي طريقة لعب », puis la fiche de la carte qui cachait le plan.

| Lot | Contenu | Fichiers |
|---|---|---|
| Fil de l'histoire | Les 40 missions principales portent un rappel au départ (`lien` : ce qui s'est passé, pourquoi on y va) et une phrase de fin (`suite` : ce que l'on a appris, la suite) | `src/contenu/ch1..ch5.gd`, `src/recit.gd` |
| Mission 2 | Le contrat du pain se discute dans le café, avant la filature ; la mission finit sur Si Kader, plus d'appel après | `ch1.gd` |
| Rouler avec quelqu'un | `roule` : Amine ou Mourad roule à côté du joueur et raconte en chemin (missions 1, 5, 25, 40) | `src/action.gd`, `src/motard.gd` |
| Tournées | `tournee` : plusieurs adresses numérotées, ordre libre, klaxon devant la porte, le client sort (2, 7, 10, 14) | `src/action.gd` |
| Attaque | `attaque` : deux motos du Tigre veulent arracher la marchandise ; serrer, freiner ou distancer (6, 17, 24, 29) | `src/action.gd` |
| Poursuite | `rattrape` : Hichem (12) et Zaki (37) fuient à moto ; rester dans leur roue jusqu'à ce qu'ils s'arrêtent | `src/action.gd` |
| À pied | `decharge` : porter des cartons (1, 16, 18, 34) ; filature à pied de Zaki (4) | `src/action.gd` |
| Équilibre | `pile` : pizzas (3) et gâteau (11) empilés, qui tombent si l'on freine ou tourne trop sec | `src/action.gd` |
| Mécanique | La bougie se monte geste par geste (6) | `ch1.gd` |
| Repères | Dans la rue et sur la carte : l'histoire et deux histoires du quartier au plus ; le reste est dans le téléphone | `src/marques.gd`, `src/hud.gd` |
| Vitesse | Limites : 140 sur les grandes voies, 80 en ville, 60 dans les petites rues ; panneaux des radars changés ; amende de 200 à 2 500 selon le dépassement | `src/garde.gd` |
| Police | Jusqu'à 40 km/h de trop : amende seule, sans poursuite. Au-delà : patrouille, amende payée une fois (double seulement après une fuite). Dès qu'elle est payée, à l'agent ou dans le téléphone, la poursuite est close | `src/garde.gd`, `src/papiers.gd`, `src/telephone.gd` |
| Papiers | La feuille repose sur les doigts de l'agent et du pilote, calculée d'après les os de la main : elle ne traverse plus les doigts | `src/papiers.gd` |
| Carte | La fiche du lieu se réduit à une ligne pendant qu'on déplace la carte, et le bord de la ville sort de sous les boutons | `src/hud.gd` |

Contrôlé ici : syntaxe, lieux, personnages et sauts des missions ; chaque nouvelle épreuve menée au bout sans image, sans erreur de script. Non fait : partie jouée à la main, réglage de la difficulté au ressenti (l'utilisateur teste).
Une mission commencée avant cette version reprend à son début.

## Version 0.66 : nouveau garage et préparation des véhicules (PC)

- **Salle refaite** (`tools/pc/garage.py`, `src/studio.gd`, `shaders/garage.gdshader`) : atelier moderne modélisé, nid d'abeilles de diodes au plafond, mur de bois et enseigne lumineuse, mur de jantes, outils et casques, estrade des six motos, voiture sur pont à ciseaux, baie vitrée sur la ville au crépuscule, sol poli avec cercle de lumière. La lumière et ses rebonds sont calculés d'avance (Cycles) en deux familles de lampes que l'allumage dose.
- **Préparation, voitures** (`src/perso.gd`) : 6 formes de jantes modélisées avec disques et étriers, 10 couleurs de jantes, 5 couleurs d'étriers, 11 couleurs de caisse en plus, 4 finitions, 4 niveaux de vitres fumées, 4 échappements, 2 hauteurs de caisse.
- **Préparation, motos** : couleur des jantes, peinture et finition mate, 4 échappements, bulle fumée.
- **Son** (`src/moteur_son.gd`) : l'échappement change le volume, les graves, le grain et les pétarades au lâcher de gaz ; deux coups de gaz au garage quand on le choisit.
- **Menu** : bouton « عدّل », familles en haut, vignettes en bas, la caméra va à la pièce. Souris, clavier (flèches, Entrée) et manette (croix, X). Tout est gardé d'une partie à l'autre et sur la route.
- **Téléphone et site** : inchangés, ils gardent l'ancien garage (fichiers exclus de leurs paquets).
- **Vérifié** : syntaxe, images du garage et du menu pour huit véhicules. **Non vérifié** : images par seconde sur la machine du joueur, sons à l'oreille, parcours complet en jeu.

## Version 0.65 : boutons de la manette au choix, plus de trait vert (PC)

- **Page « إعدادات المانيطة »** (pause et garage) : 17 actions, chacune avec son bouton et sa touche de clavier. Un appui sur la ligne, puis le nouveau bouton ; si ce bouton servait déjà, les deux actions échangent. Gâchettes comprises. Choix gardé d'une partie à l'autre, retour à l'origine en un appui (`src/commandes.gd`, `src/manette.gd`, `src/hud.gd`).
- **Nouveaux boutons d'origine** : Triangle descend et remonte partout, la croix haut ouvre le téléphone, X fait le plein et parle.
- **À l'écran** : quand la manette sert, les messages citent ses boutons (« اضغط X باش تعمّر ») au lieu des lettres du clavier ; la première touche du clavier remet les lettres.
- **Trait vert** : retiré de la route. L'itinéraire reste sur la mini-carte avec l'indication du prochain virage ; un interrupteur de la même page le remet.
- **Vérifié** : syntaxe, image de la page. **Non vérifié** : vraie manette en jeu (essai fait par l'auteur du jeu).

## Version 0.64 : plein d'essence pendant une commande (PC)

- **Cause** : avec une commande en cours, le jeu prenait le pompiste pour le client. Il lançait la remise du colis pendant le plein, le téléphone affichait « طلبية » et la scène ne se terminait plus.
- **Correction** : le pompiste n'est plus un client ; la commande et son temps attendent la fin du plein, en balade libre comme dans la campagne (`src/main.gd`, `src/hawma.gd`).
- **Vérifié** : syntaxe. **Non vérifié** : le plein en jeu (essai fait par l'auteur du jeu).

## Version 0.63 : scénario révisé, chapitre 5 et trois fins (PC)

- **p33 à p37** : location avec dépôt de garantie ; gros matériel livré en camionnette ; intimidation abandonnée, mot signé « H » ; expert à 1 100 DZD par jour comme les charges réelles de l'atelier ; devis accepté avant les travaux, pièces payées une fois, facture encaissée après remise.
- **Témoins** : leur nombre vient de la confiance gagnée auprès des habitants ; il n'est jamais fixé d'avance. Yacine décide lui-même de témoigner.
- **p38** : somme due annoncée (9 000 DZD), seul le manque réel est à trouver : courses, avances de clients rendues en travail, ou plan de la banque qui peut être refusé.
- **p39** : course, collecte et exposition séparées ; dons dans une caisse à part ; pas de poursuite ; l'interpellation dépend du rendez-vous tenu et du dossier.
- **p40 et fins** : « بعد عدة أشهر » ; trois notes entre 0 et 1 (décisions et réalisations), le dernier choix tranche les égalités si ses réalisations suffisent ; répliques de fin selon ce qui a vraiment eu lieu, nombre réel d'employés et de clients.
- **Vérifié** : syntaxe, lieux, personnages et informations citées dans les 1 545 étapes. **Non exécuté** : la liste de validation du script (trois parties complètes, parcours avec refus et échecs, soldes), laissée à l'essai de l'auteur du jeu à sa demande.

## Version 0.62 : scénario révisé, chapitre 4 (PC)

- **Diagnostics** : tous les contrôles sont permis, un par un ; la réponse des freins de la R15 dépend de la durite vue à l'inspection.
- **R15** : achat au prix négocié exact, transport par dépanneuse, immobile jusqu'au contrôle de Mourad ; remontage assisté à la place du questionnaire ; déclarée prête après l'essai.
- **p29** : plus de fouille de voiture. Hichem remet le carnet rouge devant Samir, ou l'a déposé au policier si le joueur ne lui fait pas confiance ; copie facultative ; l'endroit où se trouve l'original est enregistré.
- **Argent** : versement de 4 000 DZD avec reçu, contrat VIP payé d'avance contre 12 ou 6 livraisons, achat de la TMAX avec solde et manque affichés, reprise de la R15 à 62 000 DZD après confirmation, ou retour plus tard.
- **Vérifié** : syntaxe, lieux et personnages de toutes les étapes. **Non vérifié** : le chapitre joué du début à la fin.

## Version 0.61 : scénario révisé, chapitre 3 (PC)

- **Preuves** : chaque pièce a son identifiant et n'est comptée qu'une fois (les deux moitiés du papier de 1963, pages du carnet, photo du front de mer, mallette) ; la découverte est enregistrée avant la poursuite qui la suit.
- **p18** : la filature à pied sous les arcades est remplacée par une observation depuis la moto.
- **p19** : Hichem déverrouille lui-même son téléphone et propose les six photos ; le joueur prend une copie ou lui demande de les envoyer au policier.
- **p21** : Samir transporte le groupe électrogène en voiture, la moto porte le câble ; trois façons d'aider Khalti Zohra, chacune avec son résultat ; le courant ne revient qu'au matin.
- **p23** : Yacine, la jambe cassée, est pris en charge par les secours ; il ne monte plus à moto et décide lui-même de son témoignage.
- **p24** : si le joueur choisit le contrat, la relation avec Amine reste réparable ; délai ramené à trois mois dans la banque du téléphone.
- **Vérifié** : syntaxe, lieux et personnages de toutes les étapes. **Non vérifié** : le chapitre joué du début à la fin.

## Version 0.60 : scénario révisé, chapitre 2 (PC)

- **Contrat d'Adel** : payé à la course (+8 %) ou régulier (fixe de 400 DZD le lendemain d'une livraison) ; en p16, +15 % sur les courses suivantes seulement si l'essai réussit, sinon nouvelle négociation après dix livraisons ; avance de 4 000 DZD inscrite comme dette, retenue à 20 % par course.
- **p09 à p16** : bilan des trois colis selon leur état réel ; cortège facultatif et sans klaxon imposé ; gâteau abîmé négocié avec Célia ; entretien d'Amine réussi ou raté ; visite chez Khalti Zohra racontée si le joueur arrive trop tard ; livraison p13 aller-retour expliquée dès le départ et réponses au policier selon ce que le joueur sait ; versement de 2 000 DZD inscrit au registre une seule fois ; course contre Reda avec suite après victoire ou défaite, ou remise à plus tard.
- **Vérifié** : syntaxe, lieux et personnages de toutes les étapes. **Non vérifié** : le chapitre joué du début à la fin.

## Version 0.59 : scénario révisé, règles générales et chapitre 1 (PC)

- **Conséquences** : une étape importante manquée (écoute, filature, semer, livraison en retard) ne joue plus la scène de réussite. Le joueur reprend au dernier point sûr ou continue avec la conséquence prévue ; ce qui n'a pas été accompli réduit la paie et l'expérience, une livraison hors délai ne donne pas de pourboire.
- **Informations** : plaque, nom de Si Kader, dette et indices ne sont connus que si le joueur les a vraiment obtenus ; répliques, réponses et phrase de fin de mission en dépendent. Les anciennes parties gardent ce qu'elles savaient.
- **Argent** : une réponse payante affiche le solde et reste refusée si la somme manque ; une solution existe toujours. Un versement ou un emprunt n'est enregistré qu'une fois, même après rechargement. Banque du téléphone : dette de la famille envers Si Kader (800 000 DA), mois restants, prêt du père et de Mourad à rendre.
- **Chapitre 1 (p01 à p08)** : répliques du script en place ; filatures à pied de p04 et p07 remplacées par une observation depuis la moto ; p05 avec Mourad et le père selon le choix ; bougie copie qui use le moteur 1,6 fois plus vite jusqu'à la révision ; p08 : le père révèle toujours la dette, petites courses s'il manque l'argent de la révision, appel de Si Kader en cas de retard.
- **Pain de Hakim** : proposé une fois par matin dans les livraisons, selon la réponse de p02, jamais obligatoire.
- **Vérifié** : syntaxe, lieux et personnages de toutes les étapes. **Non vérifié** : le chapitre joué du début à la fin (essai fait par l'auteur du jeu).

## Version 0.58 : intérieurs, casque, film d'ouverture (PC)

- **Intérieur des voitures** : Clio, Symbol et 208 reçoivent une vraie planche de bord, reprise de véhicules fournis par l'auteur du jeu (Clio RS 200, Logan, 3008) ; la Golf 2 a une planche refaite ; volants avec l'emblème d'origine, compteurs et écran GPS posés à leur place, mains et manches refaites. Outils : `tools/pc/greffe.py`, `planches.py`, `volants.py`, `mains.py`.
- **Casque** : en descendant de la moto, le pilote enlève son casque et le pose sur la selle ; il le remet avant de repartir. Le contrôle de police, où il reste assis, ne change pas.
- **Film d'ouverture** (32 s, une touche ou un bouton le passe) : Alger, la TMAX, la Golf R de nuit, le message de l'auteur au milieu, puis le titre en lettres d'or « DZTICIEN ». Musique et lettrage produits par `tools/pc/musique.py` et `tools/pc/titre.py`. Fichiers : `src/generique.gd`, `shaders/titre_or.gdshader`.
- **Vérifié** : syntaxe de tous les scripts modifiés et import des ressources ; images des intérieurs en rendu PC. **Non vérifié** : le film et le geste du casque en jeu (essai fait par l'auteur du jeu), la musique à l'oreille, la fluidité sur la GTX 1650 SUPER.
- **Défaut connu** : le phare de la 208 n'éclaire pas la porte du garage ; cause non trouvée.

## Version 0.57 : corrections demandées après essai (PC)

- **Manette** : ses boutons n'avaient jamais été branchés au jeu depuis la 0.15 ; seuls les sticks et les gâchettes marchaient. Triangle, croix, rond, carré, croix directionnelle, Options, Share, L3 et R3 répondent maintenant.
- **Messages d'action** : la touche du clavier est toujours écrite, avec le bouton de la manette à côté quand elle est branchée (F / triangle, E / X).
- **Descendre quand il n'y a pas de place** (arbre, mur, voiture contre la moto) : le véhicule se pousse un peu ; si c'est impossible, la mission continue sans descendre.
- **Rétroviseurs qui devenaient gris** : la glace de la portière ne suivait pas les ressorts de la caisse et passait derrière son boîtier. Corrigé ; image une fois et demie plus fine.
- **Lunette arrière des six voitures** : bord noir cuit dans le verre, fils du dégivrage, reflets visibles de dos comme de côté ; les trous sous l'essuie-glace de la Golf R ne se voient plus. Outil : `tools/pc/vitres.py`.
- **Monter un trottoir en voiture** : le pneu roule sur l'arête de la bordure, chaque roue a son propre débattement dans l'aile, ressorts et amortisseurs visibles derrière la jante. Mesuré sur 9 montées : le pneu entre au plus de 17 mm dans la pierre (jusqu'à 160 mm avant).
- **Pieds du conducteur** : posés sur le plancher, ils ne dépassent plus sous la voiture.
- **Panneau bleu des ronds-points** : il est solide, il ne traverse plus l'habitacle.
- **Virages** : volant et guidon plus vifs, aide qui ralentit quand on braque à fond, caméra tournée vers l'intérieur. Mesuré, gaz à fond à 50 km/h, distance pour tourner à 90 degrés : Golf R 40,6 m avant, 12,3 m après ; TMAX 25,1 m avant, 13,2 m après. Rien ne change au-dessus de 97 km/h ni en dérive.
- **Vérifié** : par script (manette simulée, descente, trottoirs, virages) et sur des images du rendu PC. **Non vérifié** : une vraie manette, la sensation au volant.

## Version 0.56 : chapitre 5 et les trois fins (PC)

- **Missions 33 à 40 réécrites** : l'atelier s'ouvre sous les yeux de Si Kader, nuit de l'essence, Hichem à l'atelier ou témoin, les familles du carnet qui parlent, dernière filature, journée moto devant les 43 familles, face-à-face au café Raïs (le carnet lu à voix haute, le dossier du juge, ou une dernière course), fuite du Tigre jusqu'à Tafourah.
- **Trois fins complètes** (`src/contenu/fin.gd`) : pilier du quartier, entrepreneur, champion. Chacun revient dire ce que les choix du joueur ont changé pour lui (chute de Si Kader, carnet rouge, Hichem, Yacine, Célia, Reda) : 4 à 9 répliques selon la partie, puis un dernier appel.
- **Vérifié** : les huit missions déroulées par script jusqu'à la fin, la 34 avec ses deux réponses, la 39 et la 40 avec leurs trois réponses ; les textes des trois fins construits pour neuf combinaisons de choix, aucune erreur.
- **Non vérifié** : la difficulté au clavier.

## Version 0.55 : chapitre 4 de l'histoire (PC)

- **Missions 25 à 32 réécrites** : durite de frein coupée, la Passat noire, le carnet rouge repris à la bande, le deuxième mois, la TMAX, et que faire du carnet.
- **Écouter sans se montrer** : quand le joueur est déjà sur place, les deux personnes parlent plus loin sur le trottoir (19 à 25 m), et il a 8 secondes pour s'écarter avant d'éveiller les soupçons.
- **Vérifié** : les huit missions déroulées par script jusqu'à la fin, la 32 avec ses deux réponses ; aucune erreur. Défi de maniabilité et fuite en voiture passés automatiquement par le script.
- **Non vérifié** : la difficulté de la fuite et de la filature au clavier.

## Version 0.54 : chapitre 3 de l'histoire (PC)

- **Missions 17 à 24 réécrites** avec la bande du Tigre et Si Kader : papier de 1963 en deux moitiés, téléphone de Hichem et photos du carnet rouge, chantier sans permis, attaque de nuit de la boutique de Khalti Zohra, photo du directeur avec Si Kader, Yacine blessé, l'ami ou le contrat.
- Filature, écoute, fouille et fuite réparties dans les missions ; chaque choix est gardé pour les chapitres suivants.
- **Vérifié** : les huit missions déroulées par script jusqu'à la fin, avec une réponse par question, et la 24 avec ses deux réponses ; aucune erreur. Les étapes photo, sonnerie et détour de rue barrée, inchangées, ont été sautées par le script.
- **Non vérifié** : la difficulté de la filature et le rythme au clavier.

## Version 0.53 : erreurs physiques (PC)

Recherche faite par script, avec mesures, sur la moto, la voiture et le piéton.

- **Caméra qui sautait près des murs** : la distance au mur était cherchée par paliers de 6 % et appliquée d'un coup. Elle est maintenant exacte, la caméra voit venir l'angle du mur de chaque côté et suit un ressort amorti. Accélération maximale mesurée en conduite automatique : 1 802 m/s² avant, 653 m/s² après (choc contre un poteau) ; sur quatre parcours sur six, le maximum reste sous 220 m/s².
- **Moto qui traversait un mur** quand l'image ralentit : lancée contre un immeuble de 30 à 170 km/h, elle passait de l'autre côté 4 fois sur 18 à 30 images par seconde, 10 fois sur 18 à 12 images par seconde. Après correction : 0 sur 72. Même protection pour la voiture.
- **Potelets et arbres plantés au milieu de la rue** : 8 potelets et 2 arbres relevés sur les 1 269 tuiles d'Alger, dont une rangée qui barrait une rue entière. Retirés (dessin et obstacle).
- **Contrôlé et sain** : à l'arrêt, aucune vibration (5 véhicules, 4 lieux) ; à pied, 4 minutes de marche et de course au hasard sans entrer dans un mur ni une voiture, un seul passant frôlé à 9 cm pendant 0,3 s.
- **Non vérifié** : la sensation au clavier et à la manette.

## Version 0.52 : voitures et immeubles (PC)

- **Peinture** : couleur plus profonde, reflets du vernis plus nets, habitacle éclairé le jour (lumière renvoyée par les vitres) et discret la nuit.
- **Ombre des voitures de trafic** : l'ancienne silhouette simplifiée laissait passer le soleil sous la voiture. Ombre calculée sur une coque fermée, tendue sur les sections de chaque carrosserie (536 à 1 976 triangles selon le véhicule).
- **Phares et feux la nuit** : les halos étaient posés au bout du pare-chocs, 20 à 40 cm devant la lampe. Chaque halo est maintenant à l'endroit réel de l'optique, calculé sur la carrosserie.
- **Immeubles** : climatiseurs sur équerres et antennes paraboliques sur les façades, comme à Alger.
- **Blocage possible au démarrage ou après une mise à jour** : le moteur pouvait s'arrêter quand tous ses fils de travail attendaient le même shader pendant sa compilation. Trouvé ici avec un débogueur (2 fils : blocage trois fois sur trois ; 8 fils : aucun). Le jeu réserve maintenant 16 fils sur PC.
- **Vérifié** : images du vrai rendu PC (Vulkan logiciel). **Non vérifié** : les FPS sur la GTX 1650 SUPER.

## Version 0.51 : marche et corps du joueur (PC)

- **Saut** (Espace, ou R1 à la manette) : flexion, impulsion, jambes repliées en l'air, élan gardé, genoux qui amortissent à l'arrivée. Mesuré : environ 0,35 à 0,45 m de haut.
- **Renversé par une voiture** : si une voiture n'a pas pu s'arrêter, le joueur devient un corps physique (même moteur que les passants), glisse, reste au sol, puis se relève (capture de mouvement). Mesuré : projeté à 2,4 m pour une voiture à 22 km/h, 5,7 m à 43 km/h. Au pas, elle le bouscule seulement.
- **Corps vivant** : respiration, essoufflement après une course, regard qui se promène, genoux qui plient selon la chute.
- **Vérifié** : par script, saut et trois chocs, sans erreur, pieds au sol à l'arrivée. **Non vérifié** : la sensation au clavier.
- **Casque** : à pied, le joueur enlève son casque et le pose sur la selle ; il le remet pour repartir.
- **Nuit, suite** : lumière des boutiques et des portes le long de toutes les rues (chaussée, trottoirs, bas des façades), marquage au sol éclairé. Contrôlée sur des images du vrai rendu PC (Vulkan logiciel) : rue sans lampadaire et grande place, à 22 h 30.
- **Passants** : de près, chacun tourne la tête (vers le joueur qui passe ou klaxonne, vers son ami, autour de lui) ; lumière qui entre dans la peau, grain du tissu, cheveux brillants. Mêmes réglages pour les habitants des missions.
- **Rue** : enrobé plus sombre avec nappes de ton et fissures réparées, vieux chewing-gums sur les trottoirs, arbres pliés par des rafales de vent (`shaders/vent.gdshaderinc`), plus fort sous la pluie.
- **Caméras de voiture** : touche C, deux vues de plus, capot et roue.

## Version 0.50 : lumière du jour et de la nuit (PC)

- **Jour** : exposition ramenée de 1,22 à 1,00, lumière du ciel de 1,25 à 1,04, soleil un peu plus fort : les façades claires ne brûlent plus et les ombres se lisent. Saturation 1,20 → 1,12. De temps en temps un nuage passe devant le soleil : la lumière baisse, les ombres s'adoucissent. Les nuages avancent lentement.
- **Nuit** : carte de lumière des lampadaires (`src/lueurs.gd`, `shaders/lueurs.gdshaderinc`, `shaders/lueur_carte.gdshader`) : tous les lampadaires à 250 m à la ronde éclairent chaussée, trottoirs et bas des façades, au lieu des 28 plus proches. Les lampes réelles passent à 32, portée 17 → 23 m, force 5,5 → 7,5. Lumière des vitrines sur les trottoirs, lueur de la ville à l'horizon, lune 0,30 → 0,40, exposition 1,5 → 1,66.
- **Phares** : moto portée 60 → 85 m, force 20 → 30.
- Une coupure de courant éteint aussi la carte de lumière.

## Version 0.49 : chapitre 2 (PC)

- **Missions 09 à 16 réécrites** autour de la bande : le dossier livré à l'hôtel était celui du quartier (09), la voiture noire appartient à une société immobilière (10), le cortège de mariage (11), le frère d'Amine travaille pour le Tigre (12), un policier prêt à écouter (13), la troisième pizza est un piège (14), Reda parle du carnet rouge (15), la vitrine cassée et la photo du grand-père (16).
- **Nouvelle étape `cortege`** (`src/intrigue.gd`) : quatre voitures roulent ensemble en klaxonnant, la moto reste avec elles, le pourboire suit la joie du cortège.
- **Décisions suivies** : `adel_sait`, `anis_enquete`, `celia_libre`, `hichem`, `hichem_doute`, `police`, `mois1`, `reda_allie`, `cap2`.
- **Vérifié** : déroulé par script sans image, missions 12 à 15 jusqu'au bilan, 09, 10, 11 et 16 jusqu'à leur dernière question. **Non vérifié** : la conduite réelle derrière le cortège.
- **Fabrication** : PC seulement à partir de cette version ; fichiers temporaires gardés un jour (dépôt privé).

## Version 0.48 : la bande, chapitre 1

- **Nouvelle histoire, mêmes missions.** Les huit missions du chapitre 1 gardent leur numéro, leur ordre et leurs lieux. Le fil : le père a emprunté 800 000 dinars à Si Kader quand la mère était à l'hôpital, le magasin sert de garantie, et la bande tourne déjà autour de la maison. Trois nouveaux personnages (Si Kader, le Tigre, Zaki) avec leurs propres vêtements (`tools/pc/agents/teintes.py`).
- **Cinq nouvelles étapes** (`src/intrigue.gd`) : filer une voiture ou une personne sans se faire voir (`file`), semer la voiture noire (`semer`), chercher des indices à pied (`fouille`), écouter de loin (`ecoute`), entendre quelqu'un au téléphone (`entend`).
- **Décisions suivies** : `a_entendu`, `plaque`, `sait_dette`, `cache_pere`, `enveloppe`, `secret_yacine`, `franc_pere`, `face_kader`. Elles serviront aux chapitres 2 à 5 et à la fin.
- **Sauvegardes** : une mission en cours dont le contenu a changé reprend à son début (`cours.nb`) ; les missions déjà finies restent finies.
- **Vérifié** : les huit missions déroulées par script sans image jusqu'au bout (épreuves de conduite passées d'office), sans erreur de script. **Non vérifié** : la difficulté de la filature et de la fuite au volant, sur un vrai téléphone et un vrai PC.
- **Fabrication** : l'étape « Photos du jeu sur Windows » est sautée quand le message contient `[vite]`, car le dépôt est devenu privé et ses minutes sont comptées.

## Version 0.47 : tout se joue au téléphone (site et APK)

- **Boutons du moment** : au téléphone, les actions jusque-là réservées au clavier ont leur bouton, qui n'apparaît que quand il sert : descendre, aller voir la personne, rester en selle, remonter, commencer la mission, parler, faire le plein, service du lieu, photo, indice.
- **Marcher au doigt** : manche à gauche (il se pose sous le pouce), « اجري » à droite, caméra en glissant sur l'écran. Même marche captée que sur PC.
- **De vrais personnages** dans les missions du téléphone : ils étaient remplacés par un repère au sol. Ils parlent, donnent et prennent le colis de la main à la main. Les uniformes détaillés restent au PC.
- En voiture, pas d'animation de porte au téléphone : il se retrouve debout à côté.
- Les messages « N: », « E: », « B: » disparaissent au téléphone, remplacés par les boutons.

Contrôle par script, en rendu du téléphone : mission p01 jusqu'au défi, mission p02 complète, livraisons libres en moto et en voiture, sans erreur ; images de l'écran. Aucun essai sur un vrai téléphone.

## Version 0.46 : plus de claquements en voiture, missions à pied par le joueur (PC)

- **Claquements et secousses en voiture** : corrigé. Une côte régulière comptait comme un choc de suspension, toutes les demi-secondes. Seules les vraies irrégularités travaillent maintenant la suspension, qui ne reste plus écrasée en montée. Mesure sur 220 rues à 60 km/h : 159 claquements avant, 6 après ; suspension en butée 6,9 % du temps avant, 0 % après.
- **Missions et livraisons à pied** : à l'arrêt près de la personne, le joueur choisit. F (Triangle) : il descend et marche lui-même jusqu'à elle ; le plan de cinéma ne dure que le temps de la discussion. E (Croix) : il reste en selle et la remise se fait comme sur téléphone. Une flèche et une phrase indiquent où aller ; le colis se prend et se range dans la caisse de la moto. Remonter sans avoir parlé relance le choix.
- On peut aussi arriver à pied : en marche libre, s'approcher de la personne suffit. Les livraisons du mode libre marchent aussi en voiture.
- L'écran ne s'efface plus quand on marche pendant la campagne. La caméra ne part plus vers la mer pendant la descente de la moto.

Contrôle par script : deux livraisons libres en moto, une en voiture, trois en service, missions p01 et p02 jouées à pied (p03 jusqu'à la recherche), annulation comprise, sans erreur. Images de l'invitation, de la descente et de la marche. Rien n'a été joué au clavier.

## Version 0.45 : la même marche dans les missions (PC)

- Le pilote va voir un client, prend le colis et revient à sa moto avec les mouvements captés de la 0.44 : départ, demi-tour sur place s'il le faut, pas posés sur le sol, course s'il est loin. Le retour à pied vers la voiture ou la moto en marche libre les utilise aussi.
- Le démarrage ne dépasse plus l'allure demandée : plus d'à-coup sur les petites distances.

Contrôle : trois remises jouées par un script, descente, marche, échange, coffre et remontée sans erreur ; images de la première.

## Version 0.44 : marcher pour de vrai (PC)

- **Mouvements captés sur une vraie personne** (`src/marcheur.gd`, `models/rider/marche.bin`, Microsoft Rocketbox, licence MIT, préparés par `tools/pc/agents/marche.gd`) : repos qui respire, départ, marche, trot, course, arrêt sur le bon pied, demi-tours à 60, 90 et 180 degrés. Le jeu choisit l'image d'arrêt ou de reprise qui ressemble le plus à la pose du moment, et les changements s'enchaînent sans saut.
- **Les pieds** : l'avance vient de la capture et le pied qui porte reste à sa place. Chaque pied se pose sur le vrai sol, se lève avant la bordure et suit la pente.
- **Le poids** : accélération, freinage et virage ont une inertie. Il se penche dans les virages, ralentit en montée, encaisse un obstacle au lieu de patiner. En courant, il bouscule un passant, qui perd l'équilibre et se rattrape.
- **La caméra marche avec lui** : derrière l'épaule, elle suit ses virages dès que la souris se repose, recule et s'ouvre quand il court, porte un peu de son pas, change d'épaule près de la voiture et ne traverse ni mur ni voiture.
- Bruits de pas, plus clairs sur sol mouillé. À pied, le compteur de vitesse disparaît et les touches utiles s'affichent.

Mesures (sans carte graphique) : glissement moyen du pied d'appui 0,04 m/s, coût 0,4 à 0,6 ms par image sur cette machine. Images vues de côté et par la caméra du jeu. Le ressenti au clavier n'a pas été essayé.

## Version 0.43 : les voitures au téléphone et sur le site

- **Quatre voitures au garage** du téléphone, de l'APK et du site : Clio 5, Peugeot 208, Golf 2 et Symbol. Golf R et RS5 restent au PC (modèles trop lourds). Choix « سيارات / موتوات » comme sur PC, couleurs comprises.
- **Modèles moyens (`*_1`)** ajoutés aux paquets du téléphone : +1,1 Mo pour le site, moins de 2 Mo pour l'APK. La circulation garde ses modèles légers.
- **Commandes tactiles** : le bouton « ويلي » devient « فران » (frein à main) en voiture et n'accélère plus tout seul. Caméra intérieure remplacée par une vue du capot : l'habitacle détaillé est réservé au PC.
- **Le site et l'APK rattrapent le PC** : ils étaient restés à la 0.31. Conduite, drift, moteur, 100 000 DA au départ, circulation, police et barrages sont ceux des versions 0.32 à 0.42, sauf ce qui demande les modèles du PC (habitacle, miroirs, marche à pied, gestes de montée).
- **Véhicules noirs au téléphone et sur le site** : corrigé (`tools/lite.py`). La réduction des textures effaçait les couleurs là où l'alpha vaut zéro, or l'alpha des véhicules indique la peinture. 45 textures étaient touchées depuis la 0.19 : police, gendarmerie, ambulance, taxis, bus, Golf 4, Logan, plaques. Le PC n'était pas concerné.
- **Barrages (PC aussi)** : une vraie file attend à chaque barrage quand le joueur arrive. Elle se pose pare-chocs contre pare-chocs tant qu'il est loin, l'agent prend plus de temps quand il y a peu de monde, et les rues voisines y envoient leurs voitures. L'ambulance remonte la file au pas puis passe entre les véhicules du barrage, sans les traverser. File moyenne mesurée à l'arrivée du joueur sur les trois barrages à une voie par sens : de 0,1, 0,4 et 1,2 voitures à 1,8, 1,8 et 4,6.

Contrôle : paquet du téléphone lancé en rendu compatible, garage des quatre voitures en images, 150 s de conduite automatique en Clio 5 sans erreur de script. Aucun essai sur un vrai téléphone.

## Version 0.42 : sortir de la voiture et marcher

- **Touche F** (Triangle à la manette ; en campagne, appui sur le stick droit) : à l'arrêt, il sort de la voiture ou descend de la moto et marche librement. F près du véhicule pour remonter. Le compteur d'images passe sur F3.
- **La porte s'ouvre vraiment** sur les six voitures (`tools/pc/porte.py`, `models/hp_*.glb`) : découpée sur le joint réel, pleine, avec sa vitre et son rétroviseur. Il la pousse, sort un pied puis l'autre, passe la tête sous le toit, se redresse et la referme. Même geste à l'envers pour monter.
- **À pied** (`balade.gd`) : marche, course avec Maj (gâchette droite), caméra libre à la souris, murs, poteaux, voitures et personnes solides. La circulation le voit et s'arrête. On s'éloigne jusqu'à 140 m du véhicule : au-delà, la ville n'est pas chargée.
- Les missions attendent qu'il remonte.

Contrôle : syntaxe et images de la sortie de voiture sur les six modèles ; la marche libre elle-même n'a pas été jouée.

## Version 0.41 : rétroviseurs et poussière

- **Trois vrais rétroviseurs** vus de la place du conducteur, dans les six voitures (`miroirs.gd`, `shaders/miroir.gdshader`, `tools/pc/retro.py`) : la glace d'origine de chaque modèle, le rayon de l'œil s'y reflète et va chercher sa couleur dans une seule caméra arrière, calculée une image sur deux. Les glaces extérieures sont bombées. Éteints hors de l'habitacle ; réglage « مرايات السيارة » dans la pause. Coût en images par seconde non mesuré sur la GTX 1650 SUPER.
- **Poussière** : elle se dépose en roulant, plus vite hors du bitume, sur les bas de caisse, derrière les roues, le hayon et les vitres ; les balais gardent leur zone propre, la pluie en emporte une partie, l'atelier lave (60 دج). Gardée dans la sauvegarde, par voiture.

Contrôle : syntaxe, compilation des shaders et une image de la Clio 5 (face et habitacle).

## Version 0.40 : police, barrages et physique des gens

Retour du joueur : « ركزلي علي دقة و فيزيك تاع الناس ».

- **La police ne percute plus le joueur** : elle comptait ses distances sur la longueur d'une moto (1 m), même quand le joueur est en voiture (2,1 m du centre au pare-chocs) ; elle freinait donc après être entrée dans l'arrière. Elle calcule maintenant sa place exacte, de face ou en travers, garde plus de distance quand on roule vite et s'arrête à environ deux mètres. Pendant le contrôle, la seconde patrouille attend sans manœuvrer. Un contact avec une voiture de police ne peut plus causer de dégâts.
- **Dépasser un véhicule arrêté** (joueur garé, patrouille en contrôle, agent à pied) : la voiture s'arrête assez loin, regarde si quelqu'un arrive en face ou par derrière, déboîte de la largeur nécessaire puis se rabat. Le « mode fantôme » qui traversait le joueur après six secondes n'existe plus sur ce cas.
- **Barrages** : il y a toujours une petite file (2 à 6 voitures selon l'heure), renouvelée hors de vue. Derrière le joueur arrêté au barrage, on fait la queue. Les voitures ne roulent plus dans la file fermée, à travers les cônes et les véhicules en chicane.
- **Bousculé, il se rattrape** (`titube.gd`) : touché à moins de 14 km/h, il ne glisse plus d'un bloc. Le corps part dans le sens de la poussée, penche, les bras s'écartent et les pieds courent après lui par de vrais pas. S'il est poussé trop vite, il tombe.
- **Renversé** : le véhicule le prend aux jambes et le buste bascule vers lui. Avec une voiture, il roule sur le capot au lieu de la traverser. En tombant, les mains cherchent le sol et la nuque retient la tête.
- **Vitesse après le choc** : calculée avec les masses (une voiture ralentit à peine, une moto nettement plus). Avant, 38 % de perte pour tout le monde.
- **Habitants des missions** : même physique. Ils titubent ou tombent, se relèvent, disent ce qu'ils pensent et retournent à leur place avec leur colis.
- **Marche** : tout le monde penche un peu en accélérant, en freinant et en tournant, y compris le pilote à pied.

Contrôle : syntaxe seulement, à la demande du joueur (il teste lui-même).

## Version 0.39 : le véhicule va droit, la scène n'est plus dérangée, on descend vraiment de la moto

Retour du joueur : « مينداك سيارة ولا موطو دور قلايلا وحدها », « كي نكون في مهمة مينداك طومبيا تخرج تدرونجيني », « هبطة تاع موطو و طلعة ريقلها ».

- **Elle ne tourne plus toute seule (PC)** : trois causes trouvées à la lecture du code. L'aide qui remettait le véhicule dans l'axe de la rue quand on lâchait le guidon est retirée (à un carrefour, elle choisissait parfois une autre rue). Après un choc, la direction ne tire d'un côté que si elle est très abîmée, et trois fois moins. Zone morte du stick de la manette : 10 % → 17 %.
- **Scènes de mission** : pendant qu'on parle, qu'on marche vers quelqu'un ou qu'on échange un colis, aucune voiture ne force le passage ; elles s'arrêtent plus loin et ne klaxonnent pas.
- **Sortie de rue** : une voiture qui va couper la route du joueur estime qui arrive le premier et le laisse passer, sauf si elle a le temps de dégager.
- **Descendre et monter** : geste refait. Il pousse la béquille du pied gauche, la moto penche, il se lève, le poids passe sur la jambe d'appui, l'autre se plie et passe derrière au ras de la selle, puis il finit debout à 67 cm de la moto (avant : 1,30 m, il était projeté sur le côté), déjà tourné vers l'endroit où il va. La caisse remonte quand il se lève et s'enfonce quand il s'assoit. Même geste pour la fouille de la BRI et après une chute.

Contrôle : syntaxe seulement, à la demande du joueur (il teste lui-même). Le nouveau geste n'a pas été revu en image.

## Version 0.38 : pluie, nuit et échappement (PC)

- Essuie-glaces sur les six voitures : deux balais suivent le galbe du pare-brise (mesuré par `tools/pc/essuie.py`, rangé dans `carte/heros.json`), leur rythme suit la pluie, et les gouttes disparaissent derrière eux puis reviennent.
- Au volant, les gouttes de visière du casque ne s'affichent plus à l'écran.
- Nuit : la lueur du compteur éclaire les mains et le volant ; la 208 n'avait aucun phare allumé, corrigé.
- Échappement : vapeur légère au ralenti, plus nette à l'accélération et par temps humide.
- Pas encore fait : poussière et saleté qui s'accumulent en roulant.

## Version 0.37 : intérieur des voitures (PC)

- `src/tableau.gd` : compteur vivant dans les six voitures (vitesse, régime, rapport, essence, clignotants, frein à main, phares, alerte moteur et carburant, limite de vitesse, heure, distance). Numérique sur RS5, Golf R, 208 et Clio 5 ; à aiguilles sur Symbol et Golf 2.
- Écran GPS : plan du jeu, itinéraire, quartier, heure et distance. Sur RS5 et Golf R dans l'écran d'origine, tablette ajoutée sur 208, Clio 5 et Symbol.
- Deux petites images 2D, redessinées 30 fois par seconde au plus, seulement quand la caméra est à la place du conducteur.
- Symbol : volant complet à la place du cercle et du moyeu fixe. Matières : le ciel ne se reflète plus sous le toit.
- Pas encore fait : rétroviseurs qui montrent les voitures derrière (ils reflètent la rue). Une vraie image arrière demande de dessiner la ville une deuxième fois ; coût non mesuré.

## Version 0.36 : extérieur des voitures (PC)

- Nouvel essai d'image : la voiture seule est photographiée ici avec le vrai rendu Forward+ (pilote logiciel), ciel, soleil et sonde du jeu. Il a montré des défauts que le rendu léger cachait.
- RS5 : les quatre pneus et les disques étaient effacés par une transparence mal lue. Corrigé (`genre` roue dans `shaders/auto_tx.gdshader`).
- Symbol : ancienne plaque du modèle retirée, optiques et jantes refaites, phares qui s'allument la nuit.
- Vitres : Symbol, Golf R et Golf 2 avaient des morceaux d'une deuxième feuille de verre, visibles comme des triangles. Une seule feuille est gardée, normales adoucies, dessin des deux côtés.
- Feux arrière rouge profond, reflets de la rue deux fois plus fins (sondes en 512).

## Version 0.35 : tenue de route et sensation de poids (PC)

- Mesure avant : coup de volant à 130 km/h, lacet 5 à 8 fois trop fort au départ puis 16 à 24° de dérive. Mesure après : 1,25 fois et 4 à 5°, sur les six voitures. Adhérence latérale réelle de 1,0 g (Golf 2, Symbol) à 1,25 g (RS5).
- `src/auto.gd` : effort latéral retardé d'environ 30 cm (déformation du pneu), pneu surchargé un peu moins efficace, correcteur de trajectoire plus présent à haute vitesse, braquage plus lent quand la vitesse monte, retour du volant plus vif. Accélérations et distances de freinage inchangées (0 à 100 km/h de 4,4 à 10,2 s).
- Turbo : la poussée arrive en une fraction de seconde sur Clio, 208, Golf R et RS5. Golf R et RS5 bougent davantage sur leurs ressorts.
- Conducteur : la tête part au freinage et en virage, le cou amortit les bosses, le regard va dans le virage. Caméra extérieure : léger retard latéral.
- Manette : réponse plus fine autour du centre en voiture.
- Dérapage au frein à main de la 0.33 conservé (remesuré).

## Version 0.34 : mains sur le volant, voiture plus solide, argent de départ (PC)

- Vue du conducteur : les bras avaient disparu, car la tête était cachée avec le cou, et les bras sont attachés au cou dans ce squelette. Seule la tête est cachée maintenant.
- Volant : il tourne jusqu'à un tour complet et plus selon le braquage (`braq * 9`), contre 86° avant. Les mains tiennent la jante et se relaient : l'une pousse, l'autre tire, chacune lâche et reprend en 0,22 s (`_jante` dans `src/auto.gd`).
- Casse : la voiture utilisait les seuils de la moto. Elle a les siens (`Auto.SEUIL`) ; le moteur ne commence à souffrir que d'un choc frontal d'environ 72 km/h.
- Balade libre : 100 000 DA au départ (essence, atelier, peinture, dépannage, amendes). Le record ne compte que l'argent gagné.
- Essai automatique : avec `[vite]` dans le message de commit, le long essai de reprise des missions (17 min) est sauté ; l'essai court et l'installateur restent.
- Vu en photo d'essai sur les six voitures ; le rendu réel Forward+ n'est pas vérifié ici.

## Version 0.33 : personnages à leur place, dérapage plus doux (PC)

- Personnages confondus dans les missions : deux habitants attendus au même lieu (بابا et يمّا, أمين et حكيم…) recevaient exactement le même point du trottoir. Chacun réserve maintenant sa place (`Pnj.tous`, `Hawma.libre_a`, `debout`) ; celui qui marche contourne les autres ; les passants évitent les habitants et le pilote à pied ; le pilote et la caméra passent à côté des gens.
- Mesure sur dix rendez-vous de la campagne, avant puis après : 4 superpositions à 0,00 m, puis aucune (1,35 m au plus près), aucune étape bloquée. Les autres rendez-vous ne sont pas mesurés un par un.
- Frein à main en voiture (`src/auto.gd`) : une ligne imposait la rotation du volant à toute vitesse (jusqu'à 150 °/s). Retirée ; l'arrière glisse progressivement, l'angle suit le volant et s'arrête vers 20 à 26° (15 à 18° sous la pluie), la voiture se redresse en moins d'une seconde.
- Optiques de la Symbol et de la 208 : réflecteurs éclaircis dans `tools/pc/heros.py`, effet non confirmé sur un vrai écran.

## Version 0.32 : conduire une voiture (PC)

- `src/auto.gd` : six voitures au garage (RS5, Golf R, 208, Clio 5, Symbol, Golf 2). La voiture prend la place de la moto dans l'objet `Bike` : radars, police, barrages, carte et atelier la suivent sans code en double. Physique à deux essieux (dérive des pneus, transfert de charge, cercle d'adhérence, correcteur de trajectoire), calculée quatre fois par image ; frein à main, marche arrière automatique, caisse sur ressorts, quatre roues posées sur le sol.
- Chocs : la voiture est une boîte (murs, poteaux, glissières, autres voitures). Elle ne tombe pas ; la tôle se froisse par zone et les pièces se réparent à l'atelier.
- `tools/pc/heros.py` : modèles haute définition du joueur, refaits depuis les fichiers d'origine. 240 000 à 330 000 triangles par voiture (30 000 pour la Golf 2, dont le modèle d'origine est léger) contre 60 000 dans la circulation. Sigles, optiques, disques, habitacle, cadrans, volant qui tourne, pneus gravés. Matières : `shaders/auto_*.gdshader` (peinture à paillettes, cuir, tissu, feux stop, clignotants et phares qui s'allument vraiment, vitre du conducteur qui descend).
- La vue « casque » devient la place du conducteur.
- Police et barrage : l'agent vient à la portière, la vitre descend, les papiers et les billets passent par la fenêtre. `src/plein_auto.gd` : plein en voiture, trappe à l'arrière droit, le conducteur reste assis.
- Garage : choix « موتوات | سيارات ». La campagne reste à moto.
- Plaques d'immatriculation : elles étaient invisibles sur toutes les voitures de la ville (transparence mal lue dans `src/veh.gd`), corrigé.
- Mesures (moteur sans affichage) : 0 à 100 km/h de 4,4 s (RS5) à 10,2 s (Symbol) ; 100 à 0 en 37 à 40 m ; 48 chocs contre des murs de 29 à 90 km/h, aucun mur traversé ; contrôle de police 3 sur 3, barrage 1 sur 1, pleins 10 sur 10 ; livraisons en conduite automatique sans blocage.
- Essai de police du test complet : un échec isolé sur Windows avec 140 véhicules (0.31), non reproduit en 22 essais ici ; le test refait maintenant un second passage avant de conclure, et l'écrit dans le journal.
- Pas encore fait : descendre de voiture (les livraisons se valident à la portière), voitures sur téléphone et site, prendre une voiture garée dans la rue.

## Version 0.31 : plus de voitures et heures de pointe

- `src/life.gd` : 140 véhicules au plus sur ordinateur (116 avant), 64 sur téléphone et site (54), 36 sur appareil moyen (30), 24 en mode léger (20).
- `src/temps.gd` : trois heures de pointe à 100 %, vers 8 h, midi et 16 h 30. Entre elles, 85 % (119 véhicules sur ordinateur, soit un peu plus que l'ancien maximum). La nuit reste calme.
- Mesuré sur ordinateur avec 140 véhicules pendant 60 s à quatre endroits : pas de blocage général, vitesse moyenne en ville 26,9 km/h (28,7 avec 116). Les voitures qui se touchent à un carrefour sont un peu plus fréquentes (0,75 paire à un instant, 0,42 avant).
- Non mesuré : 64 véhicules sur téléphone, images par seconde sur les appareils réels.

## Version 0.30 : heure et météo automatiques aussi sur le téléphone et le site

| Sujet | Changement | Fichiers |
|---|---|---|
| Heure | Le téléphone et le site ont la même horloge que le PC : une journée en 48 minutes, soleil, ombres, ciel, brume, lampadaires et affluence suivent sans saut. L'heure s'affiche sous la mini-carte. Les boutons jour, coucher, nuit et pluie disparaissent du garage et de la pause | `src/temps_leger.gd`, `shaders/sky_leger.gdshader`, `src/hud.gd` |
| Météo | Averses et éclaircies arrivent seules, comme sur le PC | `src/main.gd`, `src/meteo.gd` |
| Coût | Le ciel se fond par des réglages globaux ; son éclairage n'est refait que lorsque la lumière a vraiment changé (17 fois sur une journée simulée de 48 minutes), par petites étapes | `src/temps_leger.gd` |
| Carte de mission | La flèche du prochain virage affichait un drapeau d'arrivée juste après le départ | `src/main.gd` |

Essais (rendu compatible, sans carte graphique) : huit moments de la journée photographiés ; une journée simulée avec météo : plus grand écart en 0,1 s de 0,004 pour le soleil, 0,009 pour l'ambiance, 0,020 pour le passage à la nuit ; partie automatique complète en mode téléphone ; boutons de la pause et de la carte vérifiés sur sept formats en mode téléphone ; refaire l'éclairage du ciel ne se distingue pas dans la durée des images du rendu logiciel. Non vérifié : vrai téléphone, fluidité réelle au changement de lumière. Connu : au premier passage à la nuit, un écran de préparation s'affiche une fois par partie.

## Version 0.29 : ville contrôlée en entier, pilote plus vivant (PC, site, APK)

Toute la carte a été relevée à un mètre près (rues, trottoirs, immeubles, arbres, mobilier) pour chercher les vides et les trottoirs de trop.

| Sujet | Changement | Fichiers |
|---|---|---|
| Trottoirs de trop | 414 morceaux retirés (environ 54 000 m²) : petites avancées rondes aux carrefours, îlots perdus sur la chaussée, 49 morceaux posés au-dessus de l'eau dans le port. Ils venaient de la 0.26 | `tools/carte/saillies.py`, `carte/ville.bin`, `carte/sol.png` |
| Bordures peintes au milieu d'un trottoir | 11,4 km de bordure rouge et blanche entre deux trottoirs collés sont maintenant dessinés en dalles | `tools/carte/joints.py`, `shaders/trot_b.gdshader`, `shaders/trot.gdshaderinc` |
| Zones vides | 214 zones d'enrobé sans rue (environ 293 000 m²) : esplanade plantée de palmiers au sud de Djamaâ El Djazaïr, jardins et arbres ailleurs et au bord de la carte | `tools/carte/verdure.py` |
| Places | Parterres fleuris, arbres et bancs sur les places dallées qui étaient nues au milieu | `tools/carte/verdure.py` |
| Port | Quais en béton vides : piles de conteneurs avec collision et mâts d'éclairage | `tools/carte/verdure.py` |
| Pilote | Le corps a son propre poids : il plonge au freinage, recule à la reprise, suit le virage avec un temps de retard, rebondit sur les bosses. Genou ouvert du côté du virage sur les sportives, regard vers la sortie, coup d'œil au rétroviseur, regarde autour de lui à l'arrêt | `src/bike.gd`, `src/rider.gd` |

Essais (sans carte graphique) : ville reconstruite et revue d'en haut en 30 endroits ; pompes et panneaux d'atelier remesurés, tous sur un trottoir (un panneau d'atelier tombait au milieu d'un carrefour, déplacé de 15 m) ; partie automatique complète. Non vérifié : vrai iPhone, vrai Android, rendu et fluidité sur la GTX 1650 SUPER. Limite : aux bords de la carte, les arbres cachent la fin de la ville mais ne la ferment pas.

## Version 0.28 : nouvelle interface en verre (PC, site, APK), pneus et délestage (PC)

Maquettes validées par l'auteur du jeu le 1er janvier : pause, carte, conduite sur ordinateur, conduite sur téléphone.

| Sujet | Changement | Fichiers |
|---|---|---|
| Verre | Une seule couche de panneaux : fond flou, bord qui dévie l'image comme une lentille, liseré clair, ombre. Sur ordinateur, et à l'arrêt sur téléphone (pause, carte). En conduite sur téléphone et sur le site : même dessin sans lecture de l'écran, pour ne pas coûter d'images | `src/verre.gd`, `shaders/panneau*.gdshader`, `shaders/panneau.gdshaderinc` |
| Pause | Deux panneaux : à droite reprendre, carte, remorqueuse, menu (et abandon de la mission) ; à gauche qualité, images par seconde, gouttes sur la visière, chaque choix a son bouton | `src/hud.gd`, `src/main.gd` |
| Carte | Plan sombre, filtres (tout, missions, ateliers, essence), zoom, retour à sa position. Un appui sur un lieu ouvre sa fiche avec la distance et la durée, le bouton trace ou arrête l'itinéraire | `src/hud.gd`, `carte/plan_nuit.png`, `tools/carte/nuit.py` |
| Conduite | Mini-carte, quartier et heure, pannes, carte de mission avec prochain virage, argent et niveau, compteur avec limite et essence, raccourcis clavier, commandes tactiles | `src/hud.gd`, `assets/ui/` |
| Missions, livraisons, dialogues | Même style : objectif, temps restant, choix, appels, bilan, titre de mission, pompe, atelier, garage, poursuite. Sur téléphone, les dialogues passent en haut, loin des commandes | `src/recit.gd`, `src/plein.gd`, `src/telephone.gd` |
| Itinéraire | Ruban au sol et tracé des cartes en vert citron | `shaders/route.gdshader` |
| Pneus (PC) | Freinage appuyé et glissade marquent l'enrobé, fument et crissent, pour la moto, les voitures et les patrouilles ; rien sous la pluie | `src/gomme.gd`, `shaders/gomme.gdshader` |
| Moto (PC) | Freinage à fond : l'arrière se déleste ; pleine reprise : l'avant s'allège | `src/bike.gd` |
| Patrouilles (PC) | Freinage plus long sur chaussée mouillée, dérive plus nette en virage | `src/volant.gd`, `src/life.gd` |

Essais (sans carte graphique) : sept formats d'écran de 4:3 à 21:9, en mode libre et en campagne, sur téléphone et sur ordinateur : aucun bouton coupé, aucun chevauchement, chaque centre de bouton répond au bon bouton ; parcours complet pause, réglages, carte, itinéraire, retour ; site construit et ouvert dans Chrome au format téléphone : garage et conduite affichés sans erreur de shader, 9 des 16 formats du contrôle de garage passés avant la limite de temps, tous bons ; partie automatique complète sur ordinateur. Mesures : arrêt depuis 79 km/h sur le sec en 23 à 33 m selon la moto, arrière délesté jusqu'à 8,9° (S1000RR), avant allégé jusqu'à 7,7° ; cône heurté à 65 km/h projeté à 23 m ; poursuites, trois graines : jamais dans un mur, 0,1 % des images en contact avec une voiture. Non vérifié : vrai iPhone, vrai Android, rendu et fluidité sur la GTX 1650 SUPER.

## Version 0.27 (PC seulement) : pompe à essence, heure et météo automatiques, soleil sans éclats

| Sujet | Changement | Fichiers |
|---|---|---|
| Pompe | Le plein restait bloqué sur « Plein en cours ». Cause : l'écran figé pendant le plein arrêtait aussi le calcul du carburant. Corrigé (déjà dans la 0.26.1) | `src/hawma.gd` |
| Pompiste | Il vient, prend le pistolet, le porte jusqu'au réservoir, dévisse le bouchon, sert, raccroche, encaisse et rend la main. Tuyau souple, compteur de la pompe qui tourne, paiement de la main à la main. E : arrêter avant la fin ; Espace : plus vite. Valable en campagne et en mode libre | `src/plein.gd`, `src/pompe.gd`, `src/pnj.gd` |
| Pompes et panneaux d'atelier | Plusieurs étaient posés sur la chaussée : replacés sur le trottoir d'après la bordure réellement construite | `src/atelier.gd`, `tools/carte/bords.gd` |
| Heure | L'horloge du jeu avance seule (une journée dure 48 minutes), le ciel et la lumière suivent sans saut. Les boutons jour et nuit disparaissent du garage et de la pause | `src/temps.gd`, `shaders/sky_temps.gdshader` |
| Météo | En mode libre, le temps change seul, par montées et descentes lentes. En campagne, il suit la météo du téléphone. Le bouton pluie disparaît | `src/meteo.gd` |
| Voitures (première passe) | Caisse sur ses ressorts : elle plonge au freinage, s'incline en virage ; patrouille qui dérive un peu ; cônes de chantier qui se renversent. Suite en 0.28 | `src/life.gd`, `src/cones.gd`, `shaders/veh.gdshaderinc` |
| Soleil | Plus de reflet ponctuel du soleil sur les carrosseries et la route, disque et halo adoucis | `src/temps.gd`, `shaders/sky_temps.gdshader` |

Essais (sans carte graphique) : 18 pleins sur 18 menés au bout en campagne, durée médiane 33 s ; 47 sur 48 en mode libre avant le dernier réglage de position, le refus venait d'une voiture garée contre la pompe ; deux heures de météo simulées, plus grand écart en 0,1 s : 0,0057 ; une journée complète simulée sans saut ; partie automatique complète. Non vérifié : rendu et fluidité sur la GTX 1650 SUPER.

## Version 0.26.1 : garage et boutons du menu sur tous les téléphones (site et APK)

Demande : « des fois le garage sa affiche pas … et les buton de jouer aussi … sera dapete pour chaque telephon meme la apk ».

Deux causes reproduites sur le site publié (0.22), dans Chrome en téléphone simulé :

| Cause | Correction | Fichiers |
|---|---|---|
| Page quittée pendant le chargement, ou téléphone lent : l'écran de chargement s'effaçait seul après 45 s, le jeu n'était pas prêt (ciel vide, ni garage ni boutons, pendant environ 40 s dans l'essai) | Le voile ne s'efface que lorsque le garage et ses boutons sont affichés. Après une minute d'attente réelle, un bouton « mode léger » est proposé. Une préparation interrompue ne bloque plus l'entrée du garage | `web/shell.html`, `src/boot.gd`, `src/main.gd` (`affiche`) |
| Téléphone tenu debout (rotation bloquée, lien ouvert dans Messenger, Instagram…) : un message couvrait le garage et les boutons sans fin | L'image est tournée d'un quart de tour, les touches aussi. Le plein écran horizontal est demandé à nouveau si le premier toucher est refusé | `web/shell.html`, `web/build.sh` |

Aussi : tout l'affichage se range hors de l'encoche et de la barre du bas (site et APK), la taille des boutons suit l'écran, le nom de la moto ne touche plus la liste des motos, le garage apparaît déjà éclairé, et les boutons restent affichés quand on change de moto (`src/hud.gd`, `src/hangar.gd`).

Essais (Chrome, téléphone simulé, rendu logiciel) : 16 tailles d'écran de 320x454 à 1024x768, dont 4 debout et 5 avec encoche : 0 bouton coupé, 0 chevauchement, le toucher choisit la bonne moto 16 fois sur 16 ; départ en balade libre depuis un téléphone debout. Page quittée 70 s pendant le chargement : voile resté en place, puis garage et boutons. Charge en ville sur téléphone comparée à 0.22 (médianes) : triangles +7 %, appels de dessin +2 %, mémoire graphique +2 %. Corrigé en même temps, présent depuis 0.22 au moins : le plein d'essence ne finissait jamais (la moto retenue arrêtait aussi le remplissage) ; essai sur 9 pompes, plein terminé, payé et moto libérée 9 fois sur 9.
Non vérifié : vrai iPhone, vrai Android, et l'APK n'a pas été lancé (même code d'affichage que le site ; la lecture de l'encoche par Android n'est pas essayée).

## Version 0.26 (PC seulement) : giratoires, front de mer, places, voitures hors des trottoirs

Outils : `tools/carte/export.gd` (lit la carte d'origine), `retouches.py` (calcule), `ecrire.py` (reporte dans `ville.bin`, `reseau.bin`, `voies.bin`, `sol.png`, `plan.png`). Ils repartent toujours des fichiers du commit `183dbb3`, jamais du résultat précédent.

- **22 giratoires à sens unique**, dont 8 au centre : front de mer, place de l'Émir Abdelkader, rue Didouche et alentours. Îlot bordé et planté, passages piétons, « cédez le passage », panneaux (`src/places.gd`). Les voitures cèdent à l'anneau (`src/life.gd`). Un carrefour n'est retenu que si l'anneau tient sans toucher un trottoir et si ses rues ne se touchent pas.
- **Contresens dans un giratoire** : avertissement, puis poursuite si une patrouille est à moins de 70 m.
- **Front de mer** : la voie rapide finissait en impasse devant la mer, elle rejoint maintenant un giratoire. 76 640 m² où l'on voyait la mer sous la chaussée sont comblés. 4,8 km de garde-corps au bord de l'eau. 362 parterres et groupes de bancs sur la promenade.
- **Places** : 677 surfaces d'enrobe vides (environ 179 000 m²) deviennent trottoirs, placettes ou jardins. L'esplanade de la Grande Poste est fermée aux voitures (bornes).
- **Voitures hors des trottoirs** : rues recentrées et chaussée repeinte là où une file passait sur un trottoir ou une pelouse ; l'accès du port traverse la promenade par une vraie ouverture bordée.
- **Chute** : la moto couchée et le pilote restent hors des voitures, les voitures s'arrêtent tant qu'il est à terre, et il contourne les voitures pour rejoindre la moto (`src/releve.gd`).
- **Essais** (sans affichage) :
  - Sur une version intermédiaire de la carte, cinq giratoires suivis 60 s chacun, joueur immobile au milieu. Part du temps passé sur un trottoir par les voitures : 0 à 1 %.
  - Circulation comparée à l'ancienne carte aux mêmes endroits (65 m autour) : front de mer 8,1 km/h contre 4,3 ; (−3606, −1765) 11,6 contre 2,8 ; (−3591, −1054) 5,7 contre 5,8 à 80 m de là ; (−3474, −1478) 4,7 contre 8,7. Des files d'attente restent, comme avant.
  - 12 chutes provoquées vers des voitures, 8 effectives (code final, carte intermédiaire) : moto jamais dans une voiture ; pilote debout, 0,16 m au plus (un membre) ; une fois un membre du corps au sol est entré de 0,62 m.
  - Missions p03, p10, p13, s31 rejouées sans blocage, p05 rejouée seule.
- Non vérifié : rendu réel et fluidité sur la GTX 1650 SUPER. Restent vides : les terre-pleins du port à l'est (x > 2900).

## Version 0.25.1 (PC seulement) : la moto repart toujours

- **Moto bloquée après être remonté en mission** : défaut de la 0.25. Le verrou posé pendant la marche (`hawma.fige`) n'était jamais levé. Il ne dépend plus que de la présence du pilote à pied. Essai : gaz ouverts après chaque remontée dans p03, p04, p07 : 6 départs bloqués sur 6 avant, 0 sur 6 après ; puis 13 départs sans blocage dans p05, p06, p08, p10, p13, p28, r02, s02, s10, s31.
- **Moto collée à un mur, une voiture garée ou une barrière** (arrêt au bord après un barrage ou une poursuite) : la vitesse était remise à zéro à chaque contact. Elle glisse maintenant le long de l'obstacle. Essai sur 516 départs collés : 34 bloqués avant, 0 après.
- **Filet de sécurité** (`hawma._deverrouille`) : gaz ouverts plus de 1,2 s alors que rien à l'écran n'explique l'arrêt, la moto est libérée.
- **Pilote couché dans la moto après une chute** : remis en selle avant la fin du relevage, il gardait sa pose au sol (`bike.reset_to`). Reproduit (écart de 1,8 m avec la pose de conduite), corrigé (0,01 m).
- **Départ après contrôle**, sans affichage : 11 contrôles aux barrages (dont 6 fouilles) et 5 arrêts après poursuite, la moto repart à chaque fois. Les barrages ont été essayés avant la correction du verrou de mission, qui ne les touche pas.
- Non vérifié : rendu réel sur la GTX 1650 SUPER.

## Version 0.25 (PC seulement) : les missions se jouent à pied

- **Le pilote descend de la moto** (`src/visite.gd`) dans la campagne, les livraisons libres (J) et le mode libre : béquille, marche jusqu'à la personne en contournant moto et voitures, poignée de main, discussion face à face, retour, remise en selle. Espace accélère les trajets à pied.
- **Le colis est un vrai objet** (`src/colis.gd`) : sept formes selon la commande (pizza, pain, médicaments, dossier, boîte à gâteau, grosse pièce, carton). Il sort de la caisse, couvercle ouvert, passe de main en main et reste chez la personne ; l'argent va dans la poche.
- **Une personne à chaque retrait et à chaque livraison**, aussi en mode libre, toujours sur un vrai trottoir (`_hors_chaussee`). Elle reste dans la rue après le départ et rentre à pied.
- **Caméra** : un plan par réplique (à deux, par-dessus l'épaule, gros plan, large, mains), choisi du côté dégagé.
- **Habitants de mission solides** : la moto bute contre eux et ils font un pas de côté (`main._bouscule`). Les voitures s'arrêtent pour le pilote à pied et pour un passant à terre (`life.gens`).
- **À-coup supprimé** : en descendant ou en remontant (chute, fouille, visite), le corps sautait d'environ 1,4 m pendant une image. Plus grand déplacement du pied mesuré en une image : 0,17 m.
- **Essai** (sans affichage, réponses au hasard, moto placée à l'arrivée au lieu de conduire, défis, courses et étapes de conduite sautés) :
  - Les 130 missions et histoires ont été jouées une fois sur une version intermédiaire du code, pas sur la version finale. Aucune erreur de script. Quatre ont bloqué : p13, s31, s35 et s40.
  - p13 : vrai défaut (le pilote restait à pied avant l'étape « contrôle »), corrigé. s31, s35, s40 : l'essai posait la moto trop loin de la supérette et de la station ; la personne y attendait aussi au mauvais endroit, corrigé.
  - Sur le code final, rejouées sans blocage : p03, p04, p13, s31, s35, s40. Sur un code presque final : p07, p10, p28, p38, r02, r05, p35. Dans p38, une visite sur deux n'a pas trouvé de chemin à pied et a gardé l'ancien échange près de la moto.
  - Cinq livraisons du mode libre et quatre de la campagne jouées avant les derniers réglages.
  - Non vérifié : rendu réel et fluidité sur la GTX 1650 SUPER, sensations de jeu.

## Version 0.24 (PC seulement) : téléphone refait, passants physiques

- **Téléphone** (`src/telephone.gd`, `src/tel_main.gd`) : écran redessiné, ouverture animée des applications, et le pilote sort vraiment le téléphone de sa poche. La rue continue de vivre pendant qu'il le regarde. Nombres et « دج » à l'endroit.
- **Passants** (`src/renverse.gd`, `shaders/habit.gdshader`, `src/life.gd`) : un passant heurté au-dessus de 16 km/h tombe avec un vrai corps physique, reste au sol, se relève (capture de mouvement), répond et regagne le trottoir, avec les mêmes vêtements. Les plus proches s'écartent en courant, les autres s'arrêtent et regardent. S'arrêter suffit ; fuir à plus de 38 m lance la police.
- **Visages** (`src/agent.gd`) : paupières, mâchoire quand un habitant parle.
- **Police** (`src/volant.gd`) : la 0.23 remettait les voitures derrière le joueur même à 500 m, on ne pouvait plus les semer (le test automatique l'a refusée et elle n'a jamais été publiée). Au-delà de 150 m, elles sont maintenant vraiment semées, et une remise en piste est espacée de 12 s.

## Version 0.23 (PC seulement) : chute physique, police, secours, barrages BRI

Un commit dont le message contient `[pc]` construit et publie la version Windows seule ; le site et l'APK gardent leur version.

- **Chute** (`src/pantin.gd`, `src/releve.gd`) : corps à seize articulations, longueurs et butées, pesanteur, frottement, murs et voitures. Il part de la pose et de la vitesse du choc. À 110 km/h le corps s'arrête à 7 m (15 m de vol calculés avant). La moto se cabre, pivote, glisse. Il se relève depuis la position exacte où il est tombé.
- **Seuils** : choc au-dessus de 100 km/h, 80 km/h en CUXi. Accident filmé au ralenti depuis le bord de la route, éclats de verre et de plastique.
- **Police** (`src/volant.gd`) : la voiture a un empattement, un braquage limité, une adhérence ; elle choisit le côté libre, freine avant les virages, fait demi-tour, coupe au plus court. Mesure sur trois poursuites de 60 s : voiture de police à l'intérieur d'une autre voiture 1,9 à 19,5 % du temps avant, 0 à 3,5 % après.
- **Ambulance** : les voitures mettent le clignotant, serrent à droite, s'arrêtent en douceur et repartent après un temps propre à chacune. À l'arrêt, elles ne glissent plus de côté. Au feu rouge, l'ambulance ralentit avant de passer.
- **Barrage** : une voiture entre le joueur et la ligne passe d'abord. Avant, l'agent attendait le joueur et la voiture attendait l'agent : la file restait bloquée.
- **BRI** : un barrage volant apparaît dans une des 406 places possibles du centre, loin du joueur et de préférence sur sa route, puis change de rue. Papiers, puis fouille (`src/fouille.gd`) : descente de la moto, bras levés, palpation, ouverture de la caisse, remontée.
- **Nombres** : 12 500 دج s'affichait 500 12. Les nombres sont isolés de gauche à droite dans tous les textes.
- **Non vérifié** : rendu sur la GTX 1650 SUPER, images par seconde, ressenti en conduite.

## Version 0.22 : plus d'arrêts d'image en conduisant (téléphone et site)

- **Signalé** : sur l'application et le site, l'image se fige un moment en roulant puis repart.
- **Cause mesurée** : le rendu léger compile un programme par matière et par lumière présente, au moment où l'objet apparaît. Conduite automatique avec le paquet Android (150 relevés de route, puis pluie et heures) : 143 programmes compilés en route, dont 42 au départ, 20 dans une seule rue et 48 à l'arrivée de la pluie, qui allumait le phare.
- **Correction** (`src/prechauffe.gd`) : chaque matière du jeu, visible ou cachée, est dessinée une fois en petit derrière la barre de chargement. La première nuit se prépare sous un voile court avec sa barre.
- **Lumières** hors PC : plus de lampe réelle pour le flash du radar, l'éclair, les gyrophares, la station et le monument ; flash et éclair restent visibles à l'écran. Le phare ne s'allume plus sous la pluie de jour.
- **Après** : 2 programmes en route sur le même parcours, avec chute et poursuite, plus la nuit sous son voile ; 5 au départ de la campagne ; 3 avec le paquet ordinateur du site. WebKit : nombre de programmes constant pendant 70 s de conduite.
- **Scripts** : 14 000 images sans dessin, médiane 4,2 ms, maximum 12 ms sur la machine d'essai : pas d'autre arrêt trouvé de ce côté.
- **Contrepartie** : chargement plus long, environ 10 s de plus en rendu logiciel dans WebKit ; durée réelle sur téléphone non mesurée. **Non vérifié** : vrai Android, vrai iPhone.

## Version 0.21 : garage sur téléphone et sur le site

- **Garage** (`src/hangar.gd`) ouvert au site sur téléphone et à l'APK ; il était réservé au PC et au site sur ordinateur. Moto au centre, rotation au doigt, choix du modèle et de la couleur, sortie par le volet. Trois motos au mur au lieu de toutes, aucune en mode léger, pas d'ombres portées.
- **Boutons du garage** agrandis de 34 % au doigt (`Hud.ech`), couleurs sous la fiche de la moto, outils de zoom réservés à la souris.
- **Démarrage** : la 3D reste coupée (`disable_3d`) tant que la ville se construit, pour que la mer vue du point zéro ne puisse plus apparaître. Cette vue a été signalée sur téléphone ; elle correspond à la 0.19, qui n'avait pas d'écran de chargement, mais la version installée n'est pas confirmée.
- **Essais** : paquet Android lancé tel quel, image par image (chargement puis garage) ; parcours au doigt simulé garage, sortie, conduite à 50 km/h, retour au garage, campagne, sans erreur. WebKit : 100 Mo de mémoire graphique au garage et 101 en ville (97 avant). Site ordinateur essayé dans Chrome.
- **Non vérifié** : vrai Android, vrai iPhone, images par seconde, temps de chargement réel. Le garage fait passer les programmes de rendu de l'ordre de 75 à 162 à l'ouverture : effet sur le temps de chargement à mesurer sur appareil.

## Version 0.20 : barre de chargement sur téléphone et site

Demande : écran gris au lancement de l'application, attente sans rien voir après « العب » sur le site.

| Lot | Contenu | Fichiers |
|---|---|---|
| Application | L'image du jeu s'affiche dès l'ouverture, puis l'écran de chargement du PC (pourcentage, étape en cours, conseils adaptés au tactile). La carte est lue sur une autre tâche pour que la barre bouge | `src/boot.gd`, `assets/splash.png`, `project.godot` |
| Construction | La ville et la circulation rendent la main entre leurs étapes, chacune avance la barre | `src/city.gd`, `src/life.gd`, `src/main.gd` |
| Site | Une seule barre : téléchargement jusqu'à 55 %, construction ensuite, puis le menu. Plus de bouton à presser : le son et le plein écran arrivent au premier toucher. La barre est animée par la carte graphique, elle bouge même quand le jeu calcule | `web/shell.html`, `web/build.sh` |
| Icône Android | Fond sombre au lieu du fond par défaut | `assets/icone_*.png`, `export_presets.cfg` |
| Livraison | Site et APK construits ensemble en quelques minutes. Clé de test gardée d'une construction à l'autre : à partir de cette version, une mise à jour s'installe par-dessus l'ancienne | `.github/workflows/dzair-moto-site.yml`, `dzair-moto.yml` |

Essais : chargement complet filmé sur le paquet du téléphone (rendu compatible), dans Chrome et dans WebKitGTK ; panne graphique simulée. Non vérifié : durée réelle et aspect sur un vrai Android et un vrai iPhone.

## Version 0.19 : téléphone et site allégés

Demande : « خفف نسخة الهاتف و الموقع », site lent à démarrer, écran noir avec le son sur iPhone. Le programme PC garde ses modèles, ses textures et ses réglages.

| Mesure (ici, rendu logiciel) | 0.18 | 0.19 |
|---|---|---|
| Téléchargement, téléphone | 87 Mo | 55 Mo |
| Téléchargement, site sur ordinateur | 158 Mo | 69 Mo |
| Mémoire graphique, téléphone, en ville (WebKit) | 220 Mo | 97 Mo |
| Triangles par image, téléphone, devant la Grande Poste | 1,71 million | 0,57 à 0,68 million |
| Appels de dessin, téléphone | 842 | 470 à 570 |
| Programmes graphiques compilés avant le menu | 272 à 276 | 74 à 76 |
| Scripts par image (natif, réglages du site) | 8,0 ms | 4,7 ms (téléphone 3,1 ms) |

| Lot | Contenu | Fichiers |
|---|---|---|
| Écran noir iPhone | WebKit fige l'image quand une texture de rendu est allouée en mémoire modifiable (ticket Godot 126426). La page la réalloue en stockage fixe. Correspond aux symptômes décrits, **à confirmer sur un vrai iPhone** | `web/shell.html` |
| Mémoire graphique iPhone | Le 1er janvier à 01:18, la version 0.18 corrigée a affiché sur un vrai iPhone le message « mémoire pleine » : la carte graphique a lâché. Carte des sols et plan réduits, textes géants écrits depuis une seule taille, véhicules légers seulement, tampons de l'interface divisés par quatre, moins de quartier chargé | `tools/lite.py`, `src/gfx.gd` (`police`, `ecrit`), `src/life.gd`, `project.godot` |
| Diagnostic | En cas de panne, le message affiche la version du système, la durée, la mémoire graphique, les programmes et l'état du jeu | `web/shell.html` |
| Démarrage | Quatre programmes « tout allumé » compilés d'avance par matière et jamais utilisés : remplacés par un programme vide. Film du garage non joué sur le site | `web/shell.html`, `src/main.gd` |
| Densité d'écran | Un million de points au plus sur téléphone, deux sur ordinateur, puis ajustement selon la qualité et la fluidité mesurée | `web/shell.html`, `src/main.gd` |
| Mémoire graphique pleine | Message et reprise en mode léger au lieu d'un écran noir | `web/shell.html`, `src/gfx.gd` |
| Modèles fantômes | Un groupe à zéro exemplaire était quand même dessiné une fois en rendu compatible : 290 000 triangles par image. Il est maintenant masqué | `src/gfx.gd` (`compte`, `suit`) |
| Modèles | Sommets doubles et données inutiles retirés, carrosseries intactes ; passants réduits de moitié ; station en un seul objet ; carte arrondie au centimètre | `tools/allege.gd`, `tools/lite.py` |
| CUXi sur téléphone | Le modèle manquait alors que l'histoire commence avec elle. CUXi, VMAX, R3 et R15 ajoutées ; un modèle absent est remplacé par le TMAX au lieu d'une panne | `export_presets.cfg`, `src/bike.gd` |
| APK | Version optimisée au lieu de la version de mise au point, 64 bits seulement : les téléphones 32 bits ne peuvent plus l'installer | `export_presets.cfg`, CI |

Circulation du site : 54 véhicules et 24 modèles sur ordinateur, 30 sur téléphone (avant : 88 et 46).

Essais : WebKitGTK et Chrome (ville, conduite, rotation d'écran, perte du contexte graphique), histoire lancée avec la CUXi sur le paquet du téléphone, `DZ_STAT` 4, 6, 7, 9 sans erreur ; `DZ_SMOKE` complet par la construction automatique.
Connu : `DZ_STAT=10` signale « contrôle complet après l'accident = false » (la voiture de police ne trouve pas de place et finit le contrôle à la voix). Même résultat avec le code 0.18 : à reprendre.
Non vérifié : iPhone et Android réels, images par seconde réelles.

Adresse du site : `?mesure` écrit les mesures dans la console, `?jouer` lance le mode libre, `?jouer&seul` le pilote automatique, `?leger` le mode léger.

## Version 0.18

- **Image** : niveau « haute » calculé à 92 % de la résolution au lieu de 82 %, ombres jusqu'à 145 m, décor détaillé plus loin ; l'allègement automatique reste actif si la carte graphique ne suit pas.
- **Carte** : fond assombri, noms des quartiers sur étiquette, pompe dessinée à côté de son atelier.
- **Pompes de quartier** : vraies façades de distributeurs. **Messages** : une phrase longue reste entière à l'écran.
- **iPhone** : le site s'arrêtait sur « The I/O read operation failed ». Safari perdait le paquet gardé dans un gros Blob ; il est maintenant lu en flux, décompressé directement en mémoire, avec reprise si le réseau coupe. Mémoire au démarrage : 183 Mo au lieu de 315 (mesure Chrome). Essayé dans WebKitGTK, pas encore sur un vrai iPhone.
- Vérifié pour la 0.17 en ligne : le site démarre et se joue dans Chrome (rendu logiciel), 1323 reprises et 410 étapes passées sans blocage.

## Version 0.17

- **Ville entière ouverte** : plus de périmètre (`Centre.ferme` le remet). 718 km de rues, 166 adresses toutes reliées par le GPS, 36 radars, 5 barrages, 12 ateliers, 9 points d'essence. Les adresses des missions n'ont pas bougé.
- **Jeu libre** : aucune mission imposée. Repères « ! » dans la rue, sur la mini-carte et la carte (touche N) ; service de livraison continu (touche J) dont les trajets s'allongent avec l'expérience. Carte à zoom et déplacement.
- **Difficulté par chapitre** (`src/dosage.gd`) : aucun chronomètre ni marchandise détruite au chapitre 1, large au 2, normale au 3, entière aux 4 et 5. Après deux échecs au même endroit, l'étape peut être passée.
- **Échecs sans fin corrigés** : après une chute ou un passager fâché, la reprise échouait aussitôt ; compteur de chutes et confort repartent maintenant.
- **Chaussée** (`src/chaussee.gd`) : ralentisseurs, nids-de-poule, gravier, plaques, rustines. Le même relief sert à la moto, aux voitures et au décor.
- **Voitures** : masse par modèle, frein dosé, chocs entre voitures, ralentissement aux dos d'âne, arrêt devant un piéton.
- **Passants** : pas accordé à la vitesse réelle, pauses, duos, traversée aux passages, écart devant la moto, vêtements variés.
- Mesures : campagne 40/40 sans problème, joueur au hasard 500 s sans erreur, circulation 33,6 km/h (31,4 avant les freins). Images de la 0.17 et fluidité sur le PC du joueur : **non vérifiées**.

## Version 0.16

- **Mise en scène** (`src/cine.gd`), pour toutes les missions : l'habitant vient jusqu'à la moto en contournant les voitures garées, la caméra alterne plan à deux, visage et contrechamp, bandes cinéma, titre du chapitre au départ.
- **Colis de la main à la main** : l'habitant le tend, le pilote le range dans le coffre ; à l'arrivée il le sort, le remet et reçoit son argent.
- **Chapitre 1 enrichi** : appels pendant le trajet, une cliente qui change d'adresse en route (mission 7). Les chapitres 2 à 5 attendent l'avis du joueur.
- **Arrivée** : s'arrêter sur la chaussée devant un lieu suffit toujours. Onze lieux sur 69 étaient trop en retrait, dont la boulangerie de la mission 2.
- **Voitures** : suspension à ressort (plongée 2,6°, roulis 2,8°, rebond), reprise progressive, caisse secouée par un choc. Trafic inchangé : 31 km/h de moyenne.

## Version 0.15

- **Fermeture brutale corrigée.** Recommencer une épreuve (slalom de la première mission) perdait les repères de la piste ; la version compilée lisait alors un tableau absent et se fermait (0xc0000005, `Array::is_empty`). La piste est refaite à chaque essai.
- **Papiers.** Un seul objet passe de la poche du pilote à sa main, à celle de l'agent, puis revient (`src/papiers.gd`). Sans argent, il reste chez l'agent ; on le reprend en payant à un barrage ou au guichet de la fourrière (touche B).
- **Conduite.** Guidon plus vif, virage plus serré, freins plus forts avec antiblocage, remise dans l'axe quand on lâche le guidon, CUXi à 95 km/h.
- **Sons.** `tools/moteurs.py` : moteur simulé par moto (allumage, échappement, six rapports), klaxons, plaquettes, papier. Écoute humaine à faire.
- **Manette** (`src/manette.gd`) : PS4, PS5, Xbox. Non essayée sur une vraie manette.
- **Première leçon.** Trajectoire peinte au sol, pénalité au lieu d'un échec, retour automatique au départ.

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

Essai par l'auteur du jeu des versions 0.58 à 0.63 : film d'ouverture, geste du casque, intérieurs, puis les cinq chapitres. Ensuite, sur sa demande : liste de validation du script, reprise du travail PC sur le téléphone et le site, APK finale après son accord.
