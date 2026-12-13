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
