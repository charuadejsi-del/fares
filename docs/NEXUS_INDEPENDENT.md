# MY DTF indépendant — modernisation NEXUS

Production: charuadejsi-del/fares, branche dtf-atelier.
Supabase: pxifieuohgthtqkwasug. Ne jamais appliquer ces migrations au projet rgvstogngayhbyvijrbd.
Sites: mydtf-admin-ancien.pages.dev et mydtf-ancien.pages.dev. Le programme Windows embarque le build de cette branche et conserve son canal de mise à jour GitHub fares.
Les tables non DTF / ECO du projet Supabase sont partagées avec d'autres applications: ne pas modifier.
Phase 1: RPC de lecture groupée, sécurité des sessions, interface paie et changement de mot de passe administrateur. Le registre de paie n'est pas encore connecté à une caisse centrale.
Les migrations 035 et 036 ont été testées avec rollback sur cette base. Le module EcoFactory et ses tables sont préservés. Aucun module livreur, casier, magasin, fidélité, transporteur supplémentaire n'est importé.
Étapes suivantes: audit et portage ciblé de qualité de production, reprise, stations/PIN, stock, fournisseurs, trésorerie, comptoir et facturation. Chaque lot nécessite validation des dépendances et régression Eco-Solvent.
Android: vérifier les identifiants applicatifs et la configuration Firebase des deux installations avant nouvelle publication. Ne pas écraser une installation debieb Graphic.
