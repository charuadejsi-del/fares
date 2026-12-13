import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../charts.dart';
import '../data/session.dart';
import '../i18n.dart';
import '../theme.dart';
import '../utils.dart';
import '../widgets.dart';

// =====================================================================================
// Centre de contrôle Warchati (propriétaire de la plateforme).
// Le propriétaire voit uniquement les informations d'abonnement des ateliers clients,
// jamais leurs données internes.
// =====================================================================================

SupabaseClient get _db => Supabase.instance.client;

DateTime? _date(dynamic v) => v == null ? null : DateTime.parse(v as String).toLocal();
double _num(dynamic v) => v == null ? 0 : (v as num).toDouble();

String _abonnementNom(String a) => switch (a) {
      'essai' => 'Essai'.tr,
      'mensuel' => 'Mensuel'.tr,
      'annuel' => 'Annuel'.tr,
      'illimite' => 'Illimité'.tr,
      _ => a,
    };

String _modeNom(String m) => switch (m) {
      'baridimob' => 'BaridiMob',
      'especes' => 'Espèces'.tr,
      'virement' => 'Virement'.tr,
      _ => 'Autre'.tr,
    };

/// Atelier client vu par le propriétaire.
class _At {
  final Map<String, dynamic> m;
  _At(this.m);

  String get id => m['id'] as String;
  String get nom => m['nom'] as String;
  String? get code => m['code'] as String?;
  String? get telephone => (m['telephone'] as String?)?.trim().isEmpty ?? true ? null : m['telephone'] as String;
  String? get whatsapp => (m['whatsapp'] as String?)?.trim().isEmpty ?? true ? null : m['whatsapp'] as String;
  String? get email => m['email'] as String?;
  String? get adresse => m['adresse'] as String?;
  String get abonnement => m['abonnement'] as String;
  DateTime? get fin => m['abonnement_fin'] == null ? null : DateTime.parse(m['abonnement_fin'] as String);
  bool get suspendu => m['suspendu'] as bool;
  DateTime? get archiveLe => _date(m['archive_le']);
  bool get archive => archiveLe != null;
  String? get note => m['note'] as String?;
  int get membres => (m['membres'] as num).toInt();
  int? get maxEmployes => (m['max_employes'] as num?)?.toInt();
  bool get vitrine => m['vitrine'] == true;
  DateTime? get activite => _date(m['derniere_activite']);
  DateTime get creeLe => _date(m['created_at'])!;
  double get encaisse => _num(m['encaisse']);
  int get demandes => (m['demandes_attente'] as num?)?.toInt() ?? 0;

  bool get illimite => abonnement == 'illimite' || fin == null;
  int? get jours => fin?.difference(dayOnly(DateTime.now())).inDays;
  int? get joursInactif => activite == null ? null : DateTime.now().difference(activite!).inDays;

  /// archive · suspendu · expire · bientot · essai · illimite · actif
  String get etat {
    if (archive) return 'archive';
    if (suspendu) return 'suspendu';
    if (!illimite && jours! < 0) return 'expire';
    if (!illimite && jours! <= 7) return 'bientot';
    if (abonnement == 'essai') return 'essai';
    if (illimite) return 'illimite';
    return 'actif';
  }

  bool get actif => !archive && !suspendu && (illimite || jours! >= 0);

  Color get couleur => switch (etat) {
        'archive' => Colors.blueGrey,
        'suspendu' || 'expire' => AppColors.rose,
        'bientot' => AppColors.gold,
        'essai' => AppColors.sky,
        'illimite' => AppColors.violet,
        _ => AppColors.green,
      };

  String get etatTexte => switch (etat) {
        'archive' => 'Archivé'.tr,
        'suspendu' => 'Suspendu'.tr,
        'expire' => 'Expiré depuis {0} j'.trf([-jours!]),
        'bientot' => jours == 0 ? 'Expire aujourd\'hui'.tr : 'Expire dans {0} j'.trf([jours]),
        'illimite' => 'Illimité'.tr,
        _ => 'Expire dans {0} j'.trf([jours]),
      };
}

/// Données partagées par tous les écrans du centre de contrôle.
class _Centre extends ChangeNotifier {
  List<_At> ateliers = [];
  Map<String, dynamic> tableau = {};
  List<Map<String, dynamic>> demandes = [];
  List<Map<String, dynamic>> paiements = [];
  Object? erreur;
  bool charge = false;

  Future<void> charger() async {
    try {
      final r = await Future.wait([
        _db.rpc('proprio_ateliers'),
        _db.rpc('proprio_tableau'),
        _db.rpc('proprio_demandes'),
        _db.rpc('proprio_paiements'),
      ]);
      ateliers = [for (final m in r[0] as List) _At(Map<String, dynamic>.from(m as Map))];
      tableau = Map<String, dynamic>.from(r[1] as Map);
      demandes = List<Map<String, dynamic>>.from(r[2] as List);
      paiements = List<Map<String, dynamic>>.from(r[3] as List);
      erreur = null;
    } catch (e) {
      erreur = e;
    }
    charge = true;
    notifyListeners();
  }

  _At? atelier(String id) {
    for (final a in ateliers) {
      if (a.id == id) return a;
    }
    return null;
  }

  int get demandesAttente => demandes.where((d) => d['statut'] == 'attente').length;
}

final _centre = _Centre();

/// Exécute une action du propriétaire, affiche le résultat et recharge les données.
Future<bool> _agir(BuildContext context, Future<dynamic> Function() f, String ok) async {
  try {
    await f();
    if (context.mounted) showSnack(context, ok);
    await _centre.charger();
    return true;
  } catch (e) {
    if (context.mounted) showSnack(context, errorMessage(e), error: true);
    return false;
  }
}

// ===================================================================================== coque

/// Application du propriétaire de Warchati : séparée de tout atelier.
class ProprietaireShell extends StatefulWidget {
  const ProprietaireShell({super.key});

  @override
  State<ProprietaireShell> createState() => _ProprietaireShellState();
}

class _ProprietaireShellState extends State<ProprietaireShell> {
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _centre.charger();
  }

  Future<void> _motDePasse() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Changer mon mot de passe'.tr),
        content: TextField(controller: c, obscureText: true, decoration: InputDecoration(labelText: 'Nouveau mot de passe (6 caractères minimum)'.tr)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Annuler'.tr)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Enregistrer'.tr)),
        ],
      ),
    );
    if (ok != true || c.text.length < 6) return;
    try {
      await _db.auth.updateUser(UserAttributes(password: c.text));
      if (mounted) showSnack(context, 'Mot de passe modifié'.tr);
    } catch (e) {
      if (mounted) showSnack(context, errorMessage(e), error: true);
    }
  }

  void _aller(int i) => setState(() => _page = i);

  @override
  Widget build(BuildContext context) {
    final pages = [
      _TableauBord(onAller: _aller),
      const _ListeAteliers(),
      const _Paiements(),
      const _Packs(),
      const _Reglages(),
    ];
    final dest = [
      (Icons.space_dashboard_outlined, Icons.space_dashboard_rounded, 'Tableau de bord'.tr),
      (Icons.storefront_outlined, Icons.storefront_rounded, 'Ateliers'.tr),
      (Icons.payments_outlined, Icons.payments_rounded, 'Paiements'.tr),
      (Icons.workspace_premium_outlined, Icons.workspace_premium_rounded, 'Packs'.tr),
      (Icons.settings_outlined, Icons.settings_rounded, 'Réglages'.tr),
    ];
    final large = MediaQuery.sizeOf(context).width >= 900;
    return ListenableBuilder(
      listenable: _centre,
      builder: (context, _) {
        final attente = _centre.demandesAttente;
        Widget icone(IconData i, int index) => index == 2 && attente > 0 ? Badge(label: Text('$attente'), child: Icon(i)) : Icon(i);
        final corps = !_centre.charge
            ? const Center(child: CircularProgressIndicator())
            : _centre.erreur != null && _centre.ateliers.isEmpty
                ? ErrorBanner(errorMessage(_centre.erreur!), onRetry: _centre.charger)
                : IndexedStack(index: _page, children: pages);
        return Scaffold(
          appBar: AppBar(
            title: Row(children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(gradient: AppColors.goldGradient, borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.shield_moon_rounded, size: 18, color: Colors.black87),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('ورشتي · Warchati', style: TextStyle(fontWeight: FontWeight.w800)),
                  Text('Centre de contrôle'.tr, style: context.tt.labelSmall?.copyWith(color: context.pal.muted)),
                ]),
              ),
            ]),
            actions: [
              IconButton(
                tooltip: 'Journal des actions'.tr,
                icon: const Icon(Icons.history_rounded),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const _JournalPage())),
              ),
              IconButton(tooltip: 'Actualiser'.tr, icon: const Icon(Icons.refresh_rounded), onPressed: _centre.charger),
              PopupMenuButton<String>(
                onSelected: (v) async {
                  if (v == 'langue') langue.set(langue.ar ? 'fr' : 'ar');
                  if (v == 'mdp') await _motDePasse();
                  if (v == 'sortir') {
                    session.clear();
                    await _db.auth.signOut();
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'langue', child: ListTile(leading: const Icon(Icons.translate_rounded), title: Text(langue.ar ? 'Français' : 'العربية'))),
                  PopupMenuItem(value: 'mdp', child: ListTile(leading: const Icon(Icons.password_rounded), title: Text('Changer mon mot de passe'.tr))),
                  PopupMenuItem(value: 'sortir', child: ListTile(leading: const Icon(Icons.logout_rounded), title: Text('Se déconnecter'.tr))),
                ],
              ),
            ],
          ),
          body: large
              ? Row(children: [
                  NavigationRail(
                    selectedIndex: _page,
                    onDestinationSelected: _aller,
                    labelType: NavigationRailLabelType.all,
                    destinations: [
                      for (var i = 0; i < dest.length; i++)
                        NavigationRailDestination(icon: icone(dest[i].$1, i), selectedIcon: icone(dest[i].$2, i), label: Text(dest[i].$3)),
                    ],
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(child: corps),
                ])
              : corps,
          bottomNavigationBar: large
              ? null
              : NavigationBar(
                  selectedIndex: _page,
                  onDestinationSelected: _aller,
                  labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
                  destinations: [
                    for (var i = 0; i < dest.length; i++) NavigationDestination(icon: icone(dest[i].$1, i), selectedIcon: icone(dest[i].$2, i), label: dest[i].$3),
                  ],
                ),
        );
      },
    );
  }
}

/// Conteneur de page : largeur maximale lisible sur PC, actualisation par glissement.
class _Page extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsets padding;
  const _Page({required this.children, this.padding = const EdgeInsets.fromLTRB(16, 16, 16, 96)});

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: _centre.charger,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: padding, children: children),
          ),
        ),
      );
}

class _Pastille extends StatelessWidget {
  final String texte;
  final Color couleur;
  final IconData? icone;
  const _Pastille(this.texte, this.couleur, {this.icone});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: couleur.withValues(alpha: .14),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: couleur.withValues(alpha: .35)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icone != null) ...[Icon(icone, size: 13, color: couleur), const SizedBox(width: 4)],
          Text(texte, style: TextStyle(color: couleur, fontWeight: FontWeight.w800, fontSize: 12)),
        ]),
      );
}

// ===================================================================================== tableau de bord

class _TableauBord extends StatelessWidget {
  final void Function(int) onAller;
  const _TableauBord({required this.onAller});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _centre,
        builder: (context, _) {
          final t = _centre.tableau;
          final l = _centre.ateliers;
          final vivants = l.where((a) => !a.archive).toList();
          int nb(String e) => vivants.where((a) => a.etat == e).length;
          final mois = _num(t['mois']);
          final precedent = _num(t['mois_precedent']);
          final evolution = precedent == 0 ? null : ((mois - precedent) / precedent * 100).round();
          final courbe = List<Map<String, dynamic>>.from((t['courbe'] ?? []) as List);
          final bientot = vivants.where((a) => a.etat == 'bientot' || a.etat == 'expire').toList()..sort((a, b) => a.jours!.compareTo(b.jours!));
          final inactifs = vivants.where((a) => a.actif && (a.joursInactif == null || a.joursInactif! >= 14)).toList();
          final attente = _centre.demandesAttente;
          final muted = context.pal.muted;
          return _Page(children: [
            // Revenus
            AppCard(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.gold.withValues(alpha: .22), AppColors.violet.withValues(alpha: .10)],
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.account_balance_wallet_rounded, color: AppColors.gold),
                  const SizedBox(width: 8),
                  Text('Encaissé ce mois'.tr, style: context.tt.titleSmall),
                  const Spacer(),
                  if (evolution != null)
                    _Pastille('${evolution >= 0 ? '+' : ''}$evolution %', evolution >= 0 ? AppColors.green : AppColors.rose,
                        icone: evolution >= 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded),
                ]),
                const SizedBox(height: 8),
                FittedBox(fit: BoxFit.scaleDown, child: Text(fmtDA(mois), style: context.tt.displaySmall?.copyWith(fontWeight: FontWeight.w900))),
                const SizedBox(height: 4),
                Text(
                  [
                    '{0} : {1}'.trf(['Mois précédent'.tr, fmtDA(precedent)]),
                    '{0} : {1}'.trf(['Cette année'.tr, fmtDA(_num(t['annee']))]),
                    '{0} : {1}'.trf(['Total'.tr, fmtDA(_num(t['total']))]),
                  ].join('  ·  '),
                  style: TextStyle(color: muted, fontSize: 12),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            AutoGrid(minItemWidth: 150, children: [
              StatTile(label: 'Ateliers'.tr, value: '${vivants.length}', icon: Icons.storefront_rounded, color: AppColors.gold, sub: '{0} archivé(s)'.trf([l.length - vivants.length])),
              StatTile(label: 'Actifs'.tr, value: '${vivants.where((a) => a.actif).length}', icon: Icons.verified_rounded, color: AppColors.green),
              StatTile(label: 'En essai'.tr, value: '${nb('essai')}', icon: Icons.hourglass_bottom_rounded, color: AppColors.sky),
              StatTile(label: 'Expirent sous 7 j'.tr, value: '${nb('bientot')}', icon: Icons.notifications_active_rounded, color: AppColors.gold),
              StatTile(label: 'Expirés'.tr, value: '${nb('expire')}', icon: Icons.event_busy_rounded, color: AppColors.rose),
              StatTile(label: 'Suspendus'.tr, value: '${nb('suspendu')}', icon: Icons.pause_circle_rounded, color: AppColors.rose),
            ]),
            const SizedBox(height: 16),
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SectionTitle('Encaissements des 12 derniers mois'.tr),
                SimpleBarChart(
                  labels: [for (final c in courbe) '${(c['mois'] as String).substring(5)}/${(c['mois'] as String).substring(2, 4)}'],
                  values: [for (final c in courbe) _num(c['montant'])],
                  color: AppColors.gold,
                  height: 200,
                ),
              ]),
            ),
            const SizedBox(height: 16),
            SectionTitle('À traiter'.tr, subtitle: 'Ce qui demande votre attention'.tr),
            if (attente == 0 && bientot.isEmpty && inactifs.isEmpty) EmptyState('Tout est en ordre.'.tr, icon: Icons.task_alt_rounded),
            if (attente > 0)
              _Alerte(
                icone: Icons.receipt_long_rounded,
                couleur: AppColors.gold,
                titre: '{0} paiement(s) à vérifier'.trf([attente]),
                sous: 'Preuves BaridiMob envoyées par les ateliers'.tr,
                onTap: () => onAller(2),
              ),
            for (final a in bientot)
              _Alerte(
                icone: a.etat == 'expire' ? Icons.event_busy_rounded : Icons.alarm_rounded,
                couleur: a.couleur,
                titre: a.nom,
                sous: '${a.etatTexte} · ${_abonnementNom(a.abonnement)}',
                onTap: () => _ouvrirFiche(context, a.id),
              ),
            for (final a in inactifs)
              _Alerte(
                icone: Icons.bedtime_rounded,
                couleur: Colors.blueGrey,
                titre: a.nom,
                sous: a.activite == null ? 'Aucune activité'.tr : 'Inactif depuis {0} j'.trf([a.joursInactif]),
                onTap: () => _ouvrirFiche(context, a.id),
              ),
          ]);
        },
      );
}

class _Alerte extends StatelessWidget {
  final IconData icone;
  final Color couleur;
  final String titre;
  final String sous;
  final VoidCallback onTap;
  const _Alerte({required this.icone, required this.couleur, required this.titre, required this.sous, required this.onTap});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          onTap: onTap,
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: couleur.withValues(alpha: .15), borderRadius: BorderRadius.circular(10)),
              child: Icon(icone, color: couleur, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(titre, style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(sous, style: TextStyle(color: context.pal.muted, fontSize: 12)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded),
          ]),
        ),
      );
}

// ===================================================================================== liste des ateliers

void _ouvrirFiche(BuildContext context, String id) => Navigator.push(context, MaterialPageRoute(builder: (_) => _FicheAtelier(id)));

class _ListeAteliers extends StatefulWidget {
  const _ListeAteliers();

  @override
  State<_ListeAteliers> createState() => _ListeAteliersState();
}

class _ListeAteliersState extends State<_ListeAteliers> {
  String _q = '';
  String _filtre = 'tous';
  String _tri = 'fin';

  static const _filtres = ['tous', 'actif', 'essai', 'bientot', 'expire', 'suspendu', 'archive'];

  String _filtreNom(String f) => switch (f) {
        'tous' => 'Tous'.tr,
        'actif' => 'Actifs'.tr,
        'essai' => 'En essai'.tr,
        'bientot' => 'Expirent bientôt'.tr,
        'expire' => 'Expirés'.tr,
        'suspendu' => 'Suspendus'.tr,
        _ => 'Archivés'.tr,
      };

  bool _garde(_At a) {
    final q = _q.trim().toLowerCase();
    if (q.isNotEmpty && ![a.nom, a.code, a.telephone, a.email].any((s) => (s ?? '').toLowerCase().contains(q))) return false;
    return switch (_filtre) {
      'tous' => !a.archive,
      'actif' => a.actif,
      'archive' => a.archive,
      _ => a.etat == _filtre,
    };
  }

  int _compare(_At a, _At b) => switch (_tri) {
        'nom' => a.nom.toLowerCase().compareTo(b.nom.toLowerCase()),
        'activite' => (b.activite ?? DateTime(2000)).compareTo(a.activite ?? DateTime(2000)),
        'recent' => b.creeLe.compareTo(a.creeLe),
        'encaisse' => b.encaisse.compareTo(a.encaisse),
        _ => (a.fin ?? DateTime(2999)).compareTo(b.fin ?? DateTime(2999)),
      };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _centre,
        builder: (context, _) {
          final l = _centre.ateliers.where(_garde).toList()..sort(_compare);
          int compte(String f) => _centre.ateliers.where((a) => switch (f) {
                'tous' => !a.archive,
                'actif' => a.actif,
                'archive' => a.archive,
                _ => a.etat == f,
              }).length;
          return _Page(children: [
            Row(children: [
              Expanded(
                child: TextField(
                  onChanged: (v) => setState(() => _q = v),
                  decoration: InputDecoration(prefixIcon: const Icon(Icons.search_rounded), hintText: 'Nom, code, téléphone, e-mail…'.tr, isDense: true),
                ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<String>(
                tooltip: 'Trier'.tr,
                icon: const Icon(Icons.sort_rounded),
                initialValue: _tri,
                onSelected: (v) => setState(() => _tri = v),
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'fin', child: Text('Fin d\'abonnement'.tr)),
                  PopupMenuItem(value: 'activite', child: Text('Dernière activité'.tr)),
                  PopupMenuItem(value: 'recent', child: Text('Inscription récente'.tr)),
                  PopupMenuItem(value: 'encaisse', child: Text('Montant encaissé'.tr)),
                  PopupMenuItem(value: 'nom', child: Text('Nom'.tr)),
                ],
              ),
            ]),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final f in _filtres)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(
                      label: Text('${_filtreNom(f)} (${compte(f)})'),
                      selected: _filtre == f,
                      onSelected: (_) => setState(() => _filtre = f),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 12),
            if (l.isEmpty) EmptyState('Aucun atelier.'.tr, icon: Icons.storefront_outlined),
            AutoGrid(minItemWidth: 340, children: [for (final a in l) _CarteAtelier(a)]),
          ]);
        },
      );
}

class _CarteAtelier extends StatelessWidget {
  final _At a;
  const _CarteAtelier(this.a);

  @override
  Widget build(BuildContext context) {
    final muted = context.pal.muted;
    // Progression de l'abonnement en cours (sur 30 j, 365 j ou la durée d'essai)
    final periode = a.abonnement == 'annuel' ? 365 : (a.abonnement == 'essai' ? 7 : 30);
    final reste = a.illimite ? 1.0 : (a.jours! / periode).clamp(0.0, 1.0);
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: () => _ouvrirFiche(context, a.id),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          NameAvatar(a.nom, size: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(a.nom, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              Text(
                [if (a.code != null) a.code!, _abonnementNom(a.abonnement), if (a.fin != null) fmtDate(a.fin!)].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: muted, fontSize: 12),
              ),
            ]),
          ),
          _Pastille(a.etatTexte, a.couleur),
        ]),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(value: reste, minHeight: 5, color: a.couleur, backgroundColor: context.pal.surface2),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Icon(Icons.groups_rounded, size: 15, color: muted),
          const SizedBox(width: 4),
          Text(a.maxEmployes == null ? '${a.membres}' : '${a.membres}/${a.maxEmployes}', style: TextStyle(color: muted, fontSize: 12)),
          const SizedBox(width: 12),
          Icon(Icons.payments_rounded, size: 15, color: muted),
          const SizedBox(width: 4),
          Text(fmtDA(a.encaisse), style: TextStyle(color: muted, fontSize: 12)),
          const Spacer(),
          if (a.demandes > 0) const _Pastille('BaridiMob', AppColors.gold, icone: Icons.receipt_long_rounded),
          if (a.demandes == 0)
            Text(a.activite == null ? 'Aucune activité'.tr : fmtDate(a.activite!), style: TextStyle(color: muted, fontSize: 12)),
        ]),
      ]),
    );
  }
}

// ===================================================================================== fiche atelier

class _FicheAtelier extends StatefulWidget {
  final String id;
  const _FicheAtelier(this.id);

  @override
  State<_FicheAtelier> createState() => _FicheAtelierState();
}

class _FicheAtelierState extends State<_FicheAtelier> {
  late Future<List<Map<String, dynamic>>> _journal = _chargerJournal();

  Future<List<Map<String, dynamic>>> _chargerJournal() async =>
      List<Map<String, dynamic>>.from(await _db.rpc('proprio_journal', params: {'p_atelier': widget.id}) as List);

  Future<void> _apres(Future<bool> action) async {
    if (await action && mounted) setState(() => _journal = _chargerJournal());
  }

  Future<void> _contact(String type, String valeur) async {
    final chiffres = valeur.replaceAll(RegExp(r'[^0-9+]'), '');
    final wa = chiffres.startsWith('+') ? chiffres.substring(1) : (chiffres.startsWith('0') ? '213${chiffres.substring(1)}' : chiffres);
    final uri = switch (type) {
      'tel' => Uri.parse('tel:$chiffres'),
      'wa' => Uri.parse('https://wa.me/$wa'),
      _ => Uri.parse('mailto:$valeur'),
    };
    var ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok) {
      await Clipboard.setData(ClipboardData(text: valeur));
      if (mounted) showSnack(context, 'Copié : {0}'.trf([valeur]));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _centre,
        builder: (context, _) {
          final a = _centre.atelier(widget.id);
          if (a == null) {
            return Scaffold(appBar: AppBar(), body: EmptyState('Cet atelier n\'existe plus.'.tr, icon: Icons.delete_outline_rounded));
          }
          final muted = context.pal.muted;
          final paiements = _centre.paiements.where((p) => p['atelier_id'] == a.id).toList();
          return Scaffold(
            appBar: AppBar(title: Text(a.nom)),
            body: _Page(children: [
              // En-tête
              AppCard(
                gradient: LinearGradient(colors: [a.couleur.withValues(alpha: .20), a.couleur.withValues(alpha: .04)]),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    NameAvatar(a.nom, size: 52),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(a.nom, style: context.tt.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
                        Text(
                          [if (a.code != null) '{0} : {1}'.trf(['Code'.tr, a.code]), 'Inscrit le {0}'.trf([fmtDate(a.creeLe)])].join(' · '),
                          style: TextStyle(color: muted, fontSize: 12),
                        ),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    _Pastille(a.etatTexte, a.couleur),
                    _Pastille(_abonnementNom(a.abonnement), AppColors.violet),
                    if (a.vitrine) const _Pastille('Vitrine', AppColors.teal),
                    if (a.archive) _Pastille('Archivé le {0}'.trf([fmtDate(a.archiveLe!)]), Colors.blueGrey),
                  ]),
                ]),
              ),
              const SizedBox(height: 12),
              AutoGrid(minItemWidth: 150, children: [
                StatTile(label: 'Fin d\'abonnement'.tr, value: a.fin == null ? '∞' : fmtDate(a.fin!), icon: Icons.event_rounded, color: a.couleur),
                StatTile(
                  label: 'Comptes'.tr,
                  value: a.maxEmployes == null ? '${a.membres}' : '${a.membres} / ${a.maxEmployes}',
                  icon: Icons.groups_rounded,
                  color: AppColors.sky,
                ),
                StatTile(label: 'Encaissé'.tr, value: fmtDA(a.encaisse), icon: Icons.payments_rounded, color: AppColors.gold),
                StatTile(
                  label: 'Dernière activité'.tr,
                  value: a.activite == null ? '—' : fmtDate(a.activite!),
                  icon: Icons.bolt_rounded,
                  color: AppColors.teal,
                ),
              ]),
              const SizedBox(height: 16),
              // Abonnement
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  SectionTitle('Abonnement'.tr, subtitle: 'Avancez, reculez ou fixez la date exacte'.tr),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final (label, jours, mois) in [('-1 mois', 0, -1), ('-7 j', -7, 0), ('+7 j', 7, 0), ('+1 mois', 0, 1), ('+1 an', 0, 12)])
                      ActionChip(
                        avatar: Icon(label.startsWith('-') ? Icons.remove_rounded : Icons.add_rounded, size: 16),
                        label: Text(label.tr),
                        onPressed: a.archive ? null : () => _apres(_decaler(context, a, jours: jours, mois: mois)),
                      ),
                  ]),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    FilledButton.icon(
                      onPressed: a.archive ? null : () => _apres(_modifierAbonnement(context, a)),
                      icon: const Icon(Icons.edit_calendar_rounded),
                      label: Text('Modifier l\'abonnement'.tr),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => _apres(_encaisser(context, a)),
                      icon: const Icon(Icons.add_card_rounded),
                      label: Text('Encaisser un paiement'.tr),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _apres(_maxEmployes(context, a)),
                      icon: const Icon(Icons.groups_rounded),
                      label: Text(a.maxEmployes == null ? 'Employés : illimité'.tr : 'Employés : {0} max'.trf([a.maxEmployes])),
                    ),
                  ]),
                ]),
              ),
              const SizedBox(height: 16),
              // Contact
              if (a.telephone != null || a.whatsapp != null || a.email != null || (a.adresse ?? '').isNotEmpty)
                AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    SectionTitle('Contact'.tr),
                    if (a.telephone != null)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.phone_rounded),
                        title: Text(a.telephone!),
                        trailing: Wrap(children: [
                          IconButton(tooltip: 'Appeler'.tr, icon: const Icon(Icons.call_rounded, color: AppColors.green), onPressed: () => _contact('tel', a.telephone!)),
                          IconButton(tooltip: 'WhatsApp', icon: const Icon(Icons.chat_rounded, color: AppColors.teal), onPressed: () => _contact('wa', a.whatsapp ?? a.telephone!)),
                        ]),
                      ),
                    if (a.whatsapp != null && a.whatsapp != a.telephone)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.chat_rounded),
                        title: Text(a.whatsapp!),
                        trailing: IconButton(icon: const Icon(Icons.open_in_new_rounded), onPressed: () => _contact('wa', a.whatsapp!)),
                      ),
                    if (a.email != null)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.alternate_email_rounded),
                        title: Text(a.email!),
                        trailing: IconButton(icon: const Icon(Icons.mail_rounded), onPressed: () => _contact('mail', a.email!)),
                      ),
                    if ((a.adresse ?? '').isNotEmpty)
                      ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.place_rounded), title: Text(a.adresse!)),
                  ]),
                ),
              if (a.telephone != null || a.whatsapp != null || a.email != null || (a.adresse ?? '').isNotEmpty) const SizedBox(height: 16),
              // Note privée
              AppCard(
                onTap: () => _apres(_modifierNote(context, a)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  SectionTitle('Note privée'.tr, subtitle: 'Visible par vous seul'.tr, trailing: const Icon(Icons.edit_note_rounded)),
                  Text((a.note ?? '').isEmpty ? 'Aucune note. Touchez pour en ajouter une.'.tr : a.note!, style: TextStyle(color: (a.note ?? '').isEmpty ? muted : null)),
                ]),
              ),
              const SizedBox(height: 16),
              // Paiements
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  SectionTitle('Paiements encaissés'.tr, trailing: Text(fmtDA(a.encaisse), style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.gold))),
                  if (paiements.isEmpty) Text('Aucun paiement.'.tr, style: TextStyle(color: muted)),
                  for (final p in paiements) _LignePaiement(p, avecAtelier: false),
                ]),
              ),
              const SizedBox(height: 16),
              // Historique
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  SectionTitle('Historique'.tr, subtitle: 'Toutes vos actions sur cet atelier'.tr),
                  FutureBuilder<List<Map<String, dynamic>>>(
                    future: _journal,
                    builder: (context, snap) {
                      if (snap.hasError) return Text(errorMessage(snap.error!));
                      if (!snap.hasData) return const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()));
                      if (snap.data!.isEmpty) return Text('Aucune action enregistrée.'.tr, style: TextStyle(color: muted));
                      return Column(children: [for (final j in snap.data!) _LigneJournal(j, avecAtelier: false)]);
                    },
                  ),
                ]),
              ),
              const SizedBox(height: 16),
              // Zone sensible
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  SectionTitle('Zone sensible'.tr, subtitle: 'Suspension, archivage et suppression'.tr),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    if (!a.archive)
                      OutlinedButton.icon(
                        onPressed: () => _apres(_suspendre(context, a)),
                        icon: Icon(a.suspendu ? Icons.play_arrow_rounded : Icons.pause_rounded),
                        label: Text(a.suspendu ? 'Réactiver'.tr : 'Suspendre'.tr),
                      ),
                    OutlinedButton.icon(
                      onPressed: () => _apres(_archiver(context, a)),
                      icon: Icon(a.archive ? Icons.unarchive_rounded : Icons.archive_rounded),
                      label: Text(a.archive ? 'Restaurer'.tr : 'Archiver'.tr),
                    ),
                    if (a.archive)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: AppColors.rose, foregroundColor: Colors.white),
                        onPressed: () => _supprimer(context, a),
                        icon: const Icon(Icons.delete_forever_rounded),
                        label: Text('Supprimer définitivement'.tr),
                      ),
                  ]),
                  const SizedBox(height: 8),
                  Text(
                    a.archive
                        ? 'L\'atelier est bloqué. Restaurez-le, ou supprimez-le définitivement avec toutes ses données.'.tr
                        : 'Archiver bloque l\'atelier (lecture seule) et le range. La suppression définitive n\'est possible qu\'après l\'archivage.'.tr,
                    style: TextStyle(color: muted, fontSize: 12),
                  ),
                ]),
              ),
            ]),
          );
        },
      );
}

// ------------------------------------------------------------------------------------- actions atelier

Future<bool> _decaler(BuildContext context, _At a, {int jours = 0, int mois = 0}) {
  final base = a.fin ?? dayOnly(DateTime.now());
  final nouvelle = DateTime(base.year, base.month + mois, base.day + jours);
  final type = a.abonnement == 'illimite' ? 'mensuel' : a.abonnement;
  return _agir(context, () => _db.rpc('proprio_definir_abonnement', params: {'p_atelier': a.id, 'p_abonnement': type, 'p_fin': dateKey(nouvelle)}),
      'Nouvelle fin : {0}'.trf([fmtDate(nouvelle)]));
}

Future<bool> _modifierAbonnement(BuildContext context, _At a) async {
  var type = a.abonnement;
  var fin = a.fin ?? dayOnly(DateTime.now()).add(const Duration(days: 30));
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: Text('Modifier l\'abonnement'.tr),
        content: SizedBox(
          width: 420,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Type'.tr, style: ctx.tt.labelLarge),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final t in ['essai', 'mensuel', 'annuel', 'illimite'])
                ChoiceChip(label: Text(_abonnementNom(t)), selected: type == t, onSelected: (_) => set(() => type = t)),
            ]),
            const SizedBox(height: 16),
            if (type != 'illimite') ...[
              Text('Date de fin'.tr, style: ctx.tt.labelLarge),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_month_rounded),
                label: Text(fmtDateLong(fin)),
                onPressed: () async {
                  final d = await showDatePicker(context: ctx, initialDate: fin, firstDate: DateTime(2020), lastDate: DateTime(2100));
                  if (d != null) set(() => fin = d);
                },
              ),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final (l, j, m) in [('-1 mois', 0, -1), ('-7 j', -7, 0), ('+7 j', 7, 0), ('+1 mois', 0, 1), ('+1 an', 0, 12)])
                  ActionChip(label: Text(l.tr), onPressed: () => set(() => fin = DateTime(fin.year, fin.month + m, fin.day + j))),
              ]),
              const SizedBox(height: 8),
              Text(
                () {
                  final j = fin.difference(dayOnly(DateTime.now())).inDays;
                  return j < 0 ? 'L\'atelier sera expiré (lecture seule).'.tr : 'Encore {0} jour(s) d\'abonnement.'.trf([j]);
                }(),
                style: TextStyle(color: ctx.pal.muted, fontSize: 12),
              ),
            ],
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Annuler'.tr)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Enregistrer'.tr)),
        ],
      ),
    ),
  );
  if (ok != true || !context.mounted) return false;
  return _agir(
    context,
    () => _db.rpc('proprio_definir_abonnement', params: {'p_atelier': a.id, 'p_abonnement': type, 'p_fin': type == 'illimite' ? null : dateKey(fin)}),
    'Abonnement modifié'.tr,
  );
}

Future<bool> _encaisser(BuildContext context, _At a) async {
  final montant = TextEditingController();
  final mois = TextEditingController(text: '1');
  final note = TextEditingController();
  var mode = 'especes';
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: Text('Encaisser un paiement'.tr),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(a.nom, style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              TextField(
                controller: montant,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(labelText: 'Montant (DA)'.tr, prefixIcon: const Icon(Icons.payments_rounded)),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: mois,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(labelText: 'Mois ajoutés à l\'abonnement'.tr, helperText: '0 = paiement sans prolongation'.tr),
              ),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final m in ['especes', 'baridimob', 'virement', 'autre'])
                  ChoiceChip(label: Text(_modeNom(m)), selected: mode == m, onSelected: (_) => set(() => mode = m)),
              ]),
              const SizedBox(height: 10),
              TextField(controller: note, decoration: InputDecoration(labelText: 'Note (facultatif)'.tr)),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Annuler'.tr)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Encaisser'.tr)),
        ],
      ),
    ),
  );
  final m = parseInt(montant.text);
  if (ok != true || m == null || !context.mounted) return false;
  return _agir(
    context,
    () => _db.rpc('proprio_paiement_manuel', params: {
      'p_atelier': a.id,
      'p_montant': m,
      'p_mois': (parseInt(mois.text) ?? 0).clamp(0, 60),
      'p_mode': mode,
      'p_note': note.text,
    }),
    'Paiement enregistré'.tr,
  );
}

Future<bool> _maxEmployes(BuildContext context, _At a) async {
  final c = TextEditingController(text: a.maxEmployes == null ? '' : '${a.maxEmployes}');
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Employés maximum'.tr),
      content: TextField(
        controller: c,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(helperText: 'Vide = illimité'.tr),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Annuler'.tr)),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Enregistrer'.tr)),
      ],
    ),
  );
  if (ok != true || !context.mounted) return false;
  return _agir(context, () => _db.rpc('proprio_max_employes', params: {'p_atelier': a.id, 'p_max': parseInt(c.text)}), 'Enregistré'.tr);
}

Future<bool> _modifierNote(BuildContext context, _At a) async {
  final c = TextEditingController(text: a.note ?? '');
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Note privée'.tr),
      content: SizedBox(width: 420, child: TextField(controller: c, maxLines: 5, minLines: 3, autofocus: true)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Annuler'.tr)),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Enregistrer'.tr)),
      ],
    ),
  );
  if (ok != true || !context.mounted) return false;
  return _agir(context, () => _db.rpc('proprio_note', params: {'p_atelier': a.id, 'p_note': c.text}), 'Enregistré'.tr);
}

Future<bool> _suspendre(BuildContext context, _At a) async {
  if (!a.suspendu &&
      !await confirmDialog(context, 'Suspendre {0} ?'.trf([a.nom]), 'L\'atelier passera en lecture seule jusqu\'à sa réactivation.'.tr, action: 'Suspendre'.tr)) {
    return false;
  }
  if (!context.mounted) return false;
  return _agir(context, () => _db.rpc('proprio_suspendre', params: {'p_atelier': a.id, 'p_suspendu': !a.suspendu}),
      a.suspendu ? 'Atelier réactivé'.tr : 'Atelier suspendu'.tr);
}

Future<bool> _archiver(BuildContext context, _At a) async {
  if (!a.archive &&
      !await confirmDialog(context, 'Archiver {0} ?'.trf([a.nom]),
          'L\'atelier sera bloqué et rangé dans les archives. Ses données sont gardées : vous pourrez le restaurer.'.tr,
          action: 'Archiver'.tr)) {
    return false;
  }
  if (!context.mounted) return false;
  return _agir(context, () => _db.rpc('proprio_archiver', params: {'p_atelier': a.id, 'p_archiver': !a.archive}),
      a.archive ? 'Atelier restauré'.tr : 'Atelier archivé'.tr);
}

Future<void> _supprimer(BuildContext context, _At a) async {
  final c = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded, color: AppColors.rose, size: 40),
        title: Text('Supprimer définitivement ?'.tr),
        content: SizedBox(
          width: 420,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Toutes les données de « {0} » seront effacées : production, stock, ventes, paie, comptes. Cette action est irréversible.'.trf([a.nom])),
            const SizedBox(height: 12),
            Text('Pour confirmer, tapez le nom de l\'atelier :'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            TextField(controller: c, autofocus: true, onChanged: (_) => set(() {}), decoration: InputDecoration(hintText: a.nom)),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Annuler'.tr)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.rose, foregroundColor: Colors.white),
            onPressed: c.text.trim() == a.nom.trim() ? () => Navigator.pop(ctx, true) : null,
            child: Text('Supprimer'.tr),
          ),
        ],
      ),
    ),
  );
  if (ok != true || !context.mounted) return;
  final fait = await _agir(context, () => _db.rpc('proprio_supprimer_atelier', params: {'p_atelier': a.id, 'p_confirmation': c.text}),
      'Atelier supprimé'.tr);
  if (fait && context.mounted) Navigator.pop(context);
}

// ===================================================================================== paiements

class _Paiements extends StatefulWidget {
  const _Paiements();

  @override
  State<_Paiements> createState() => _PaiementsState();
}

class _PaiementsState extends State<_Paiements> {
  int _vue = 0;

  Future<void> _voirPreuve(String path) async {
    try {
      final bytes = await _db.storage.from('preuves').download(path);
      if (!mounted) return;
      await showDialog(
        context: context,
        builder: (ctx) => Dialog(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Flexible(child: InteractiveViewer(child: Image.memory(bytes, fit: BoxFit.contain))),
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Fermer'.tr)),
          ]),
        ),
      );
    } catch (e) {
      if (mounted) showSnack(context, errorMessage(e), error: true);
    }
  }

  Future<void> _valider(Map<String, dynamic> d) async {
    final ok = await confirmDialog(context, 'Activer {0} ?'.trf([d['atelier']]), 'Pack {0} : l\'abonnement sera prolongé de {1} mois.'.trf([d['pack'], d['duree_mois']]),
        action: 'Activer'.tr);
    if (!ok || !mounted) return;
    await _agir(context, () => _db.rpc('proprio_valider_demande', params: {'p_id': d['id']}), 'Paiement validé'.tr);
  }

  Future<void> _refuser(Map<String, dynamic> d) async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Refuser le paiement'.tr),
        content: TextField(controller: c, decoration: InputDecoration(labelText: 'Motif (visible par le client)'.tr, hintText: 'Reçu illisible…'.tr)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Annuler'.tr)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Refuser'.tr)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _agir(context, () => _db.rpc('proprio_refuser_demande', params: {'p_id': d['id'], 'p_motif': c.text}), 'Paiement refusé'.tr);
  }

  Future<void> _paiementManuel() async {
    final l = _centre.ateliers.where((a) => !a.archive).toList()..sort((a, b) => a.nom.toLowerCase().compareTo(b.nom.toLowerCase()));
    final a = await showDialog<_At>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('Pour quel atelier ?'.tr),
        children: [
          for (final a in l)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, a),
              child: Row(children: [NameAvatar(a.nom, size: 30), const SizedBox(width: 10), Expanded(child: Text(a.nom)), _Pastille(a.etatTexte, a.couleur)]),
            ),
        ],
      ),
    );
    if (a != null && mounted) await _encaisser(context, a);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _centre,
        builder: (context, _) {
          final attente = _centre.demandes.where((d) => d['statut'] == 'attente').toList();
          final traitees = _centre.demandes.where((d) => d['statut'] != 'attente').toList();
          final p = _centre.paiements;
          final muted = context.pal.muted;
          return Scaffold(
            backgroundColor: Colors.transparent,
            floatingActionButton: FloatingActionButton.extended(
              onPressed: _paiementManuel,
              icon: const Icon(Icons.add_card_rounded),
              label: Text('Paiement manuel'.tr),
            ),
            body: _Page(children: [
              SegmentedButton<int>(
                segments: [
                  ButtonSegment(value: 0, icon: const Icon(Icons.hourglass_top_rounded), label: Text('À vérifier ({0})'.trf([attente.length]))),
                  ButtonSegment(value: 1, icon: const Icon(Icons.payments_rounded), label: Text('Encaissements'.tr)),
                  ButtonSegment(value: 2, icon: const Icon(Icons.history_rounded), label: Text('Traitées'.tr)),
                ],
                selected: {_vue},
                showSelectedIcon: false,
                onSelectionChanged: (s) => setState(() => _vue = s.first),
              ),
              const SizedBox(height: 14),
              if (_vue == 0) ...[
                if (attente.isEmpty) EmptyState('Aucun paiement à vérifier.'.tr, icon: Icons.task_alt_rounded),
                for (final d in attente) _carteDemande(d, muted, enAttente: true),
              ],
              if (_vue == 1) ...[
                AutoGrid(minItemWidth: 150, children: [
                  StatTile(label: 'Ce mois'.tr, value: fmtDA(_num(_centre.tableau['mois'])), icon: Icons.calendar_today_rounded, color: AppColors.gold),
                  StatTile(label: 'Cette année'.tr, value: fmtDA(_num(_centre.tableau['annee'])), icon: Icons.date_range_rounded, color: AppColors.green),
                  StatTile(label: 'Total'.tr, value: fmtDA(_num(_centre.tableau['total'])), icon: Icons.savings_rounded, color: AppColors.violet),
                ]),
                const SizedBox(height: 12),
                if (p.isEmpty) EmptyState('Aucun paiement encaissé.'.tr, icon: Icons.payments_outlined),
                if (p.isNotEmpty) AppCard(child: Column(children: [for (final x in p) _LignePaiement(x, avecAtelier: true)])),
              ],
              if (_vue == 2) ...[
                if (traitees.isEmpty) EmptyState('Aucune demande traitée.'.tr, icon: Icons.inbox_outlined),
                for (final d in traitees) _carteDemande(d, muted, enAttente: false),
              ],
            ]),
          );
        },
      );

  Widget _carteDemande(Map<String, dynamic> d, Color muted, {required bool enAttente}) {
    final statut = d['statut'] as String;
    final couleur = switch (statut) { 'validee' => AppColors.green, 'refusee' => AppColors.rose, _ => AppColors.gold };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            NameAvatar(d['atelier'] as String, size: 36),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(d['atelier'] as String, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                Text('Pack {0} · {1} mois'.trf([d['pack'], d['duree_mois']]), style: TextStyle(color: muted, fontSize: 12)),
              ]),
            ),
            Text(fmtDA(_num(d['montant'])), style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.gold, fontSize: 16)),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            _Pastille(switch (statut) { 'validee' => 'Validée'.tr, 'refusee' => 'Refusée'.tr, _ => 'En attente'.tr }, couleur),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                [fmtDate(_date(d['created_at'])!), if (d['motif'] != null) d['motif'] as String].join(' · '),
                style: TextStyle(color: muted, fontSize: 12),
              ),
            ),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton.icon(onPressed: () => _voirPreuve(d['preuve_path'] as String), icon: const Icon(Icons.image_rounded), label: Text('Voir la preuve'.tr)),
            if (enAttente) ...[
              FilledButton.icon(onPressed: () => _valider(d), icon: const Icon(Icons.check_rounded), label: Text('Activer'.tr)),
              TextButton.icon(onPressed: () => _refuser(d), icon: const Icon(Icons.close_rounded), label: Text('Refuser'.tr)),
            ],
          ]),
        ]),
      ),
    );
  }
}

class _LignePaiement extends StatelessWidget {
  final Map<String, dynamic> p;
  final bool avecAtelier;
  const _LignePaiement(this.p, {required this.avecAtelier});

  @override
  Widget build(BuildContext context) {
    final mois = (p['duree_mois'] as num).toInt();
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: AppColors.gold.withValues(alpha: .15),
        child: Icon(p['mode'] == 'baridimob' ? Icons.receipt_long_rounded : Icons.payments_rounded, color: AppColors.gold, size: 20),
      ),
      title: Text(avecAtelier ? p['atelier_nom'] as String : _modeNom(p['mode'] as String), style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(
        [
          fmtDate(_date(p['created_at'])!),
          if (avecAtelier) _modeNom(p['mode'] as String),
          if (mois > 0) '+{0} mois'.trf([mois]),
          if (p['note'] != null) p['note'] as String,
        ].join(' · '),
      ),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(fmtDA(_num(p['montant'])), style: const TextStyle(fontWeight: FontWeight.w900)),
        PopupMenuButton<String>(
          onSelected: (_) async {
            final ok = await confirmDialog(context, 'Annuler ce paiement ?'.tr,
                'Il sera retiré des encaissements. La date d\'abonnement ne change pas : ajustez-la si besoin.'.tr,
                action: 'Annuler le paiement'.tr);
            if (ok && context.mounted) await _agir(context, () => _db.rpc('proprio_supprimer_paiement', params: {'p_id': p['id']}), 'Paiement annulé'.tr);
          },
          itemBuilder: (_) => [PopupMenuItem(value: 'x', child: Text('Annuler ce paiement'.tr))],
        ),
      ]),
    );
  }
}

// ===================================================================================== journal

String _actionNom(String a) => switch (a) {
      'abonnement' => 'Abonnement modifié'.tr,
      'paiement' => 'Paiement encaissé'.tr,
      'paiement_annule' => 'Paiement annulé'.tr,
      'paiement_refuse' => 'Paiement refusé'.tr,
      'suspension' => 'Atelier suspendu'.tr,
      'reactivation' => 'Atelier réactivé'.tr,
      'archivage' => 'Atelier archivé'.tr,
      'restauration' => 'Atelier restauré'.tr,
      'suppression' => 'Atelier supprimé'.tr,
      'employes' => 'Employés maximum'.tr,
      _ => a,
    };

(IconData, Color) _actionStyle(String a) => switch (a) {
      'paiement' => (Icons.payments_rounded, AppColors.green),
      'paiement_annule' || 'paiement_refuse' => (Icons.money_off_rounded, AppColors.rose),
      'suspension' => (Icons.pause_circle_rounded, AppColors.rose),
      'reactivation' || 'restauration' => (Icons.play_circle_rounded, AppColors.green),
      'archivage' => (Icons.archive_rounded, Colors.blueGrey),
      'suppression' => (Icons.delete_forever_rounded, AppColors.rose),
      'employes' => (Icons.groups_rounded, AppColors.sky),
      _ => (Icons.edit_calendar_rounded, AppColors.violet),
    };

class _LigneJournal extends StatelessWidget {
  final Map<String, dynamic> j;
  final bool avecAtelier;
  const _LigneJournal(this.j, {required this.avecAtelier});

  @override
  Widget build(BuildContext context) {
    final (icone, couleur) = _actionStyle(j['action'] as String);
    final d = _date(j['created_at'])!;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(backgroundColor: couleur.withValues(alpha: .15), child: Icon(icone, color: couleur, size: 20)),
      title: Text(
        avecAtelier ? '${_actionNom(j['action'] as String)} · ${j['atelier_nom'] ?? '—'}' : _actionNom(j['action'] as String),
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text([
        '${fmtDate(d)} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}',
        if (j['details'] != null) j['details'] as String,
      ].join(' · ')),
      trailing: j['montant'] == null ? null : Text(fmtDA(_num(j['montant'])), style: const TextStyle(fontWeight: FontWeight.w800)),
    );
  }
}

class _JournalPage extends StatefulWidget {
  const _JournalPage();

  @override
  State<_JournalPage> createState() => _JournalPageState();
}

class _JournalPageState extends State<_JournalPage> {
  late Future<List<Map<String, dynamic>>> _f = _charger();

  Future<List<Map<String, dynamic>>> _charger() async => List<Map<String, dynamic>>.from(await _db.rpc('proprio_journal') as List);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Journal des actions'.tr)),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _f,
          builder: (context, snap) {
            if (snap.hasError) return ErrorBanner(errorMessage(snap.error!), onRetry: () => setState(() => _f = _charger()));
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            if (snap.data!.isEmpty) return EmptyState('Aucune action enregistrée.'.tr, icon: Icons.history_rounded);
            return RefreshIndicator(
              onRefresh: () async => setState(() => _f = _charger()),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: ListView(padding: const EdgeInsets.all(16), children: [for (final j in snap.data!) _LigneJournal(j, avecAtelier: true)]),
                ),
              ),
            );
          },
        ),
      );
}

// ===================================================================================== packs

class _Packs extends StatefulWidget {
  const _Packs();

  @override
  State<_Packs> createState() => _PacksState();
}

class _PacksState extends State<_Packs> {
  late Future<List<Map<String, dynamic>>> _f = _charger();

  Future<List<Map<String, dynamic>>> _charger() async => List<Map<String, dynamic>>.from(await _db.from('packs').select().order('ordre').order('prix'));

  void _recharger() => setState(() => _f = _charger());

  Future<void> _editer([Map<String, dynamic>? p]) async {
    final nom = TextEditingController(text: p?['nom'] as String? ?? '');
    final duree = TextEditingController(text: '${p?['duree_mois'] ?? 1}');
    final prix = TextEditingController(text: p == null ? '' : (p['prix'] as num).toStringAsFixed(0));
    final max = TextEditingController(text: p?['max_employes'] == null ? '' : '${p!['max_employes']}');
    final desc = TextEditingController(text: p?['description'] as String? ?? '');
    var actif = (p?['actif'] as bool?) ?? true;
    final ok = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(p == null ? 'Nouveau pack'.tr : 'Modifier le pack'.tr),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(controller: nom, decoration: InputDecoration(labelText: 'Nom du pack'.tr, hintText: 'Mensuel, Annuel, Pro…'.tr)),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: TextField(controller: duree, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], decoration: InputDecoration(labelText: 'Durée (mois)'.tr))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: prix, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], decoration: InputDecoration(labelText: 'Prix (DA)'.tr))),
                ]),
                const SizedBox(height: 8),
                TextField(
                  controller: max,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(labelText: 'Employés maximum'.tr, helperText: 'Vide = illimité'.tr),
                ),
                const SizedBox(height: 8),
                TextField(controller: desc, maxLines: 2, decoration: InputDecoration(labelText: 'Description (facultatif)'.tr)),
                SwitchListTile(contentPadding: EdgeInsets.zero, value: actif, onChanged: (v) => set(() => actif = v), title: Text('Visible par les ateliers'.tr)),
              ]),
            ),
          ),
          actions: [
            if (p != null)
              TextButton(
                style: TextButton.styleFrom(foregroundColor: AppColors.rose),
                onPressed: () => Navigator.pop(ctx, 'supprimer'),
                child: Text('Supprimer'.tr),
              ),
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Annuler'.tr)),
            FilledButton(onPressed: () => Navigator.pop(ctx, 'ok'), child: Text('Enregistrer'.tr)),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (ok == 'supprimer' && p != null) {
      if (!await confirmDialog(context, 'Supprimer le pack {0} ?'.trf([p['nom']]), 'Possible seulement si aucun atelier ne l\'a encore demandé.'.tr)) return;
      try {
        await _db.rpc('proprio_supprimer_pack', params: {'p_id': p['id']});
        if (mounted) showSnack(context, 'Pack supprimé'.tr);
        _recharger();
      } catch (e) {
        if (mounted) showSnack(context, errorMessage(e), error: true);
      }
      return;
    }
    if (ok != 'ok' || nom.text.trim().isEmpty || parseInt(prix.text) == null) return;
    try {
      await _db.rpc('proprio_save_pack', params: {
        'p_id': p?['id'],
        'p_nom': nom.text,
        'p_duree': (parseInt(duree.text) ?? 1).clamp(1, 60),
        'p_prix': parseInt(prix.text),
        'p_max': parseInt(max.text),
        'p_description': desc.text,
        'p_actif': actif,
      });
      _recharger();
    } catch (e) {
      if (mounted) showSnack(context, errorMessage(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: FloatingActionButton.extended(onPressed: () => _editer(), icon: const Icon(Icons.add_rounded), label: Text('Nouveau pack'.tr)),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _f,
          builder: (context, snap) {
            if (snap.hasError) return ErrorBanner(errorMessage(snap.error!), onRetry: _recharger);
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final l = snap.data!;
            if (l.isEmpty) return EmptyState('Aucun pack.\nCréez vos offres : elles apparaîtront chez les ateliers.'.tr, icon: Icons.workspace_premium_outlined);
            final muted = context.pal.muted;
            return RefreshIndicator(
              onRefresh: () async => _recharger(),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
                  child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 96), children: [
                    AutoGrid(minItemWidth: 260, children: [
                      for (final p in l)
                        AppCard(
                          onTap: () => _editer(p),
                          gradient: (p['actif'] as bool)
                              ? LinearGradient(colors: [AppColors.gold.withValues(alpha: .16), AppColors.gold.withValues(alpha: .03)])
                              : null,
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              Icon(Icons.workspace_premium_rounded, color: (p['actif'] as bool) ? AppColors.gold : Colors.grey),
                              const SizedBox(width: 8),
                              Expanded(child: Text(p['nom'] as String, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
                              if (!(p['actif'] as bool)) _Pastille('Masqué'.tr, Colors.grey),
                            ]),
                            const SizedBox(height: 10),
                            Text(fmtDA(_num(p['prix'])), style: context.tt.headlineSmall?.copyWith(fontWeight: FontWeight.w900, color: AppColors.gold)),
                            Text(
                              [
                                '{0} mois'.trf([p['duree_mois']]),
                                p['max_employes'] == null ? 'Employés illimités'.tr : '{0} employé(s) au maximum'.trf([p['max_employes']]),
                              ].join(' · '),
                              style: TextStyle(color: muted),
                            ),
                            if ((p['description'] as String?)?.isNotEmpty ?? false) ...[
                              const SizedBox(height: 6),
                              Text(p['description'] as String, style: TextStyle(color: muted, fontSize: 12)),
                            ],
                          ]),
                        ),
                    ]),
                  ]),
                ),
              ),
            );
          },
        ),
      );
}

// ===================================================================================== réglages

class _Reglages extends StatefulWidget {
  const _Reglages();

  @override
  State<_Reglages> createState() => _ReglagesState();
}

class _ReglagesState extends State<_Reglages> {
  final _rip = TextEditingController();
  final _tit = TextEditingController();
  final _jours = TextEditingController();
  bool _charge = false;

  @override
  void initState() {
    super.initState();
    _db.from('plateforme_reglages').select().eq('id', 1).maybeSingle().then((r) {
      if (!mounted) return;
      setState(() {
        _rip.text = (r?['rip'] ?? '') as String;
        _tit.text = (r?['titulaire'] ?? '') as String;
        _jours.text = '${r?['jours_essai'] ?? 7}';
        _charge = true;
      });
    });
  }

  @override
  void dispose() {
    for (final c in [_rip, _tit, _jours]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _enregistrer() async {
    try {
      await _db.rpc('proprio_reglages', params: {'p_rip': _rip.text, 'p_titulaire': _tit.text, 'p_jours': (parseInt(_jours.text) ?? 7).clamp(0, 90)});
      if (mounted) showSnack(context, 'Enregistré'.tr);
    } catch (e) {
      if (mounted) showSnack(context, errorMessage(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) => !_charge
      ? const Center(child: CircularProgressIndicator())
      : _Page(children: [
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SectionTitle('Paiement BaridiMob'.tr, subtitle: 'Affiché aux ateliers quand ils choisissent un pack'.tr),
              TextField(controller: _rip, decoration: InputDecoration(labelText: 'RIP'.tr, prefixIcon: const Icon(Icons.account_balance_rounded))),
              const SizedBox(height: 10),
              TextField(controller: _tit, decoration: InputDecoration(labelText: 'Nom du titulaire'.tr, prefixIcon: const Icon(Icons.person_rounded))),
              const SizedBox(height: 18),
              SectionTitle('Essai gratuit'.tr, subtitle: 'Pour chaque nouvel atelier inscrit'.tr),
              TextField(
                controller: _jours,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(labelText: 'Jours d\'essai'.tr, prefixIcon: const Icon(Icons.timer_rounded)),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(onPressed: _enregistrer, icon: const Icon(Icons.save_rounded), label: Text('Enregistrer'.tr)),
            ]),
          ),
          const SizedBox(height: 16),
          AppCard(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const _JournalPage())),
            child: Row(children: [
              const Icon(Icons.history_rounded, color: AppColors.violet),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Journal des actions'.tr, style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text('Toutes vos modifications d\'abonnement, paiements et suppressions'.tr, style: TextStyle(color: context.pal.muted, fontSize: 12)),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded),
            ]),
          ),
          const SizedBox(height: 12),
          Text('Vous voyez seulement les informations d\'abonnement : jamais les données internes des ateliers.'.tr,
              style: TextStyle(fontSize: 12, color: context.pal.muted)),
        ]);
}
