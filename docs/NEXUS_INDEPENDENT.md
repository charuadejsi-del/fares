# MY DTF indépendant — modernisation NEXUS

Production: charuadejsi-del/fares, branche dtf-atelier.
Supabase: pxifieuohgthtqkwasug. Ne jamais appliquer ces migrations au projet rgvstogngayhbyvijrbd.
Sites: mydtf-admin-ancien.pages.dev et mydtf-ancien.pages.dev. Le programme Windows embarque le build de cette branche et conserve son canal de mise à jour GitHub fares.
Les tables non DTF / ECO du projet Supabase sont partagées avec d'autres applications: ne pas modifier.
Phase 1: RPC de lecture groupée, sécurité des sessions, interface paie et changement de mot de passe administrateur. Le registre de paie n'est pas encore connecté à une caisse centrale.
Les migrations 035 et 036 ont été testées avec rollback sur cette base. Le module EcoFactory et ses tables sont préservés. Aucun module livreur, casier, magasin, fidélité, transporteur supplémentaire n'est importé.
Étapes suivantes: audit et portage ciblé de qualité de production, reprise, stations/PIN, stock, fournisseurs, trésorerie, comptoir et facturation. Chaque lot nécessite validation des dépendances et régression Eco-Solvent.
Android: vérifier les identifiants applicatifs et la configuration Firebase des deux installations avant nouvelle publication. Ne pas écraser une installation debieb Graphic.

## Phase 2 — qualité et stock
Migrations 037 et 038 appliquées sur la base indépendante. Liaison explicite d'un relevé terminé à une commande active de la même machine et démarrée avant le relevé; évaluation des mètres valides; protection de clôture à partir de la première liaison. Aucun rapprochement automatique des anciennes impressions. La classification de qualité ne modifie pas les déductions physiques existantes. Le rapport de stock agrège les mouvements réels et distingue les coûts connus et les mètres non tarifés. Les tableaux sont accessibles depuis le site admin et Windows; Android reste à adapter. Les tables ECO ne sont pas modifiées.

## Phase 3 — fournisseurs et caisse
Migration 039 : registre indépendant des fournisseurs, achats, dettes et règlements; intégration atomique des achats DTF au stock existant; caisse de réception avec ouverture, entrées, dépenses, rapprochement et clôture. Les paiements fournisseurs en espèces passent automatiquement dans une session de caisse ouverte. Les achats historiques, les paiements des commandes, la paie et Eco-Solvent ne sont pas automatiquement reportés dans cette nouvelle caisse. Aucun solde d'ouverture ou fournisseur n'est inventé. Les requêtes de paiement sont idempotentes. Tests transactionnels annulés après vérification. Interface admin et Windows; applications Android et comptabilité globale restent à adapter.

## Phase 4 — intégration industrielle et financière
Migration 040 : rapprochement de nouveaux relevés dont le nom commence par M/MD suivi du numéro exact, sur la même machine et après le démarrage; aucun historique auto-rattaché. Intégration atomique des nouvelles avances et paies en espèces dans la caisse, règlement partiel des retraits et suivi des dettes, commande manuelle de DTF avec client existant, rapports ECO et surveillance serveur. Le paiement d'une commande livrée par transporteur conserve l'ancien mécanisme. Les documents imprimés sont des relevés internes, pas des factures fiscales. Les relevés non reconnus restent à rapprocher explicitement. Les autres applications du projet ne sont pas modifiées.

## Android indépendant
Identifiants `com.mydtf.independent.client`, `.pro`, `.admin` pour éviter l'écrasement de debieb Graphic. L'ancien projet Firebase MY DTF est distinct, mais l'enregistrement des trois nouveaux identifiants doit être validé dans Firebase avant de certifier les notifications push. Les écrans natifs Nexus de consultation chargent les RPC autorisées et proposent un lien vers les actions complètes du portail authentifié. Le changement de compte par PIN sur poste de confiance n'est pas déployé.

## Fichiers de production
Migration 041 : bucket privé dtf-production-files, versions d'origine, de design, d'incident et de correction sous le même numéro de commande. Les rôles et affectations contrôlent l'accès; les téléchargements utilisent une URL signée à durée courte. Une correction ouverte bloque le démarrage ou la fin de production sans effacer les mètres. Tests de droits et de configuration effectués avec rollback. L'envoi de vrais fichiers reste à valider sur un poste réel.

## Phase 5 — coffres et encaissement
Migration 042: deux coffres non initialisés, transferts atomiques caisse/coffres, dépôts et retraits externes avec motif, protection contre les doubles requêtes et contre les soldes insuffisants. Les paiements fournisseurs et salaires en espèces sont prélevés sur la réception (transférer depuis un coffre au besoin). Commandes manuelles idempotentes. Les encaissements des retraits utilisent une méthode explicite; l'ancienne API de livraison refuse désormais les nouveaux montants de retrait sans cette méthode. Les APK mises à jour prennent en charge l'encaissement des retraits. Les anciens APK doivent être remplacés pour cette fonction.

## Permissions et suivi du personnel
Migration 043 : restrictions individuelles de finance, qualité, fichiers et rapports de stock sur les nouveaux RPC, sans élargir les rôles historiques. Rapport d'attribution selon les intervalles de prise en charge de machine existants; les cas sans preuve ou chevauchant une relève restent non attribués. Le changement de session par PIN seul et le découpage exact d'un passage au milieu de l'impression ne sont pas déployés.

## Phase 6 — relève mesurée et Android natif
Migration 044 : relève administrateur uniquement sur une machine réellement en pause avec une lecture PrintExp récente, cohérente, identifiée et identique au point affiché. Le rapport répartit les mètres physiques lorsque les intervalles, identifiant de passage, collecteur et mesures concordent; sinon la totalité reste non attribuée. Test transactionnel de répartition 15 m / 15 m et refus du client effectué avec rollback. Aucun stock ni historique modifié. Le changement de compte sans mot de passe et la configuration automatique de la station restent distincts et non déployés. Android : opérations natives pour caisse, paiement de dettes, règlements fournisseurs, qualité, coffres et permissions; relecture des droits toutes les 30 secondes. Les autres opérations avancées restent sur le portail. Notifications FCM et matériel à tester sur les appareils réels.
