import 'models.dart';
import 'nesting.dart';
import 'pricing.dart';

/// Étapes de fabrication, de la découpe à la livraison.
enum Stage { cutBoard, cutCover, printing, cutFoam, assemble, wrap, foam, accessories, qc, delivery }

const Map<Stage, String> stageAr = {
  Stage.cutBoard: 'قص الكرتون (ليزر)',
  Stage.cutCover: 'قص ورق التغليف والبطانة',
  Stage.printing: 'الطباعة على الورق',
  Stage.cutFoam: 'قص الإسفنج (ليزر)',
  Stage.assemble: 'تجميع ولصق الكرتون',
  Stage.wrap: 'التغليف',
  Stage.foam: 'وضع الإسفنج',
  Stage.accessories: 'تركيب الإكسسوارات',
  Stage.qc: 'المراقبة',
  Stage.delivery: 'التسليم',
};

bool hasAccessories(BoxSpec s) => s.magnets + s.hinges + s.wheels + s.clasps + s.handles + s.ribbon > 0;

List<Stage> stagesFor(BoxSpec s) => [
      Stage.cutBoard,
      Stage.cutCover,
      if (s.finish != Finish.none && s.foilWhen == FoilWhen.before) Stage.printing,
      if (s.foamCut != FoamCut.none) Stage.cutFoam,
      Stage.assemble,
      Stage.wrap,
      if (s.finish != Finish.none && s.foilWhen == FoilWhen.after) Stage.printing,
      if (s.foamCut != FoamCut.none) Stage.foam,
      if (hasAccessories(s)) Stage.accessories,
      Stage.qc,
      Stage.delivery,
    ];

/// Une matière à découper au laser.
class CutJob {
  final String title;
  final String stockKey;
  final double sheetW, sheetH;
  final List<Piece> perBox;
  final int qty;
  const CutJob(this.title, this.stockKey, this.sheetW, this.sheetH, this.perBox, this.qty);
  int get pieceCount => perBox.length * qty;
}

List<CutJob> cutJobs(BoxSpec s, int qty, Prices p) {
  final panels = panelsFor(s);
  final bw = p['sheet_board_w'], bh = p['sheet_board_h'];
  final cw = p['sheet_cover_w'], ch = p['sheet_cover_h'];
  final fw = p['sheet_foam_w'], fh = p['sheet_foam_h'];

  final board = <Piece>[
    for (final x in panels)
      for (var i = 0; i < x.n; i++) Piece(x.name, x.w, x.h),
  ];
  final cover = <Piece>[
    for (final pt in patternsFor(s)) Piece(pt.name, pt.w, pt.h, outline: pt.outline, parts: pt.parts),
  ];
  final lining = <Piece>[
    if (s.lining)
      for (final x in panels.where((e) => e.lined))
        for (var i = 0; i < x.n; i++) Piece(x.name, x.w - 0.2, x.h - 0.2),
  ];

  final jobs = <CutJob>[
    CutJob('الكرتون الرمادي', s.boardKey, bw, bh, board, qty),
    CutJob('ورق التغليف', s.coverKey, cw, ch, cover, qty),
    if (lining.isNotEmpty) CutJob('البطانة', 'lining_paper', cw, ch, lining, qty),
  ];

  if (s.foamCut != FoamCut.none) {
    final a = s.l - 0.2, b = (s.model == BoxModel.suitcase ? s.h : s.w) - 0.2;
    final holes = <List<double>>[];
    if (s.foamCut == FoamCut.simple || s.foamCut == FoamCut.medium) {
      final nx = s.slotsX.clamp(1, 12), ny = s.slotsY.clamp(1, 12);
      const m = 0.08, g = 0.05;
      final cwf = (1 - 2 * m - g * (nx - 1)) / nx, chf = (1 - 2 * m - g * (ny - 1)) / ny;
      for (var i = 0; i < nx; i++) {
        for (var j = 0; j < ny; j++) {
          holes.add([(m + i * (cwf + g)) * a, (m + j * (chf + g)) * b, cwf * a, chf * b]);
        }
      }
    }
    jobs.add(CutJob('الإسفنج', 'foam_m2', fw, fh,
        [Piece('إسفنج', a, b, holes: holes)], qty));
  }
  return jobs;
}

/// Tissu ou papier qui a un sens : ses pièces ne sont pas tournées.
bool hasGrain(String stockKey, Prices p) => p['grain_$stockKey'] > 0;

class CutPlan {
  final CutJob job;
  final NestResult result;
  CutPlan(this.job, this.result);
}

List<CutPlan> computePlans(BoxSpec s, int qty, Prices p) => [
      for (final j in cutJobs(s, qty, p))
        CutPlan(j, nestOrder(j.perBox, j.qty, j.sheetW, j.sheetH,
            gap: p['laser_gap'], margin: p['sheet_margin'], rotate: !hasGrain(j.stockKey, p))),
    ];

/// Articles du stock : clé → (libellé, unité).
const Map<String, (String, String)> stockItems = {
  'board_2': ('كرتون رمادي 2 مم', 'ورقة'),
  'board_2_5': ('كرتون رمادي 2.5 مم', 'ورقة'),
  'board_3': ('كرتون رمادي 3 مم', 'ورقة'),
  'cover_paper': ('ورق ملون مطفي', 'ورقة'),
  'cover_texture': ('ورق محبب', 'ورقة'),
  'cover_velvet': ('قماش مخملي', 'ورقة'),
  'cover_leather': ('جلد صناعي', 'ورقة'),
  'lining_paper': ('ورق البطانة', 'ورقة'),
  'foam_m2': ('إسفنج', 'ورقة'),
  'magnet_pair': ('مغناطيس', 'زوج'),
  'hinge': ('مفصلات', 'قطعة'),
  'wheel': ('عجلات', 'قطعة'),
  'clasp': ('أقفال', 'قطعة'),
  'handle': ('مقابض', 'قطعة'),
  'ribbon': ('شريط السحب', 'قطعة'),
};

/// Besoins en stock d'une commande (feuilles d'après le plan de découpe).
Map<String, double> stockNeeds(BoxSpec s, int qty, List<CutPlan> plans) {
  final n = <String, double>{};
  for (final pl in plans) {
    n[pl.job.stockKey] = (n[pl.job.stockKey] ?? 0) + pl.result.sheetCount;
  }
  void add(String k, int per) {
    if (per > 0) n[k] = (n[k] ?? 0) + per * qty.toDouble();
  }

  add('magnet_pair', s.magnets);
  add('hinge', s.hinges);
  add('wheel', s.wheels);
  add('clasp', s.clasps);
  add('handle', s.handles);
  add('ribbon', s.ribbon);
  return n;
}

/// Commande en production.
class Order {
  final String number;
  final DateTime created;
  DateTime? due;
  final Map<String, dynamic> spec;
  final int qty;
  final double unitPrice;
  final double total;
  double deposit;
  final Map<String, int> done; // Stage.name → pièces terminées
  final Map<String, String> workers; // Stage.name → ouvrier
  bool stockDeducted;
  String notes;

  Order({
    required this.number,
    required this.created,
    required this.spec,
    required this.qty,
    required this.unitPrice,
    required this.total,
    this.due,
    this.deposit = 0,
    Map<String, int>? done,
    Map<String, String>? workers,
    this.stockDeducted = false,
    this.notes = '',
  })  : done = done ?? {},
        workers = workers ?? {};

  BoxSpec get box => BoxSpec.fromMap(spec);
  List<Stage> get stages => stagesFor(box);
  int doneOf(Stage st) => (done[st.name] ?? 0).clamp(0, qty);

  bool get delivered => doneOf(Stage.delivery) >= qty;
  bool get started => stockDeducted || done.values.any((v) => v > 0);
  bool get late {
    final d = due;
    if (d == null || delivered) return false;
    final today = DateTime.now();
    return DateTime(d.year, d.month, d.day).isBefore(DateTime(today.year, today.month, today.day));
  }

  double get progress {
    final st = stages;
    if (st.isEmpty || qty == 0) return 0;
    return st.fold<int>(0, (a, x) => a + doneOf(x)) / (st.length * qty);
  }

  /// Première étape non terminée.
  Stage? get current {
    for (final st in stages) {
      if (doneOf(st) < qty) return st;
    }
    return null;
  }

  String get status => delivered
      ? 'مسلّمة'
      : late
          ? 'متأخرة'
          : started
              ? 'قيد الإنتاج'
              : 'جديدة';

  Map<String, dynamic> toMap() => {
        'number': number,
        'created': created.toIso8601String(),
        'due': due?.toIso8601String(),
        'spec': spec,
        'qty': qty,
        'unitPrice': unitPrice,
        'total': total,
        'deposit': deposit,
        'done': done,
        'workers': workers,
        'stockDeducted': stockDeducted,
        'notes': notes,
      };

  factory Order.fromMap(Map<String, dynamic> m) => Order(
        number: (m['number'] ?? '') as String,
        created: DateTime.tryParse((m['created'] ?? '') as String) ?? DateTime.now(),
        due: m['due'] == null ? null : DateTime.tryParse(m['due'] as String),
        spec: (m['spec'] as Map?)?.cast<String, dynamic>() ?? {},
        qty: (m['qty'] as num?)?.toInt() ?? 1,
        unitPrice: (m['unitPrice'] as num?)?.toDouble() ?? 0,
        total: (m['total'] as num?)?.toDouble() ?? 0,
        deposit: (m['deposit'] as num?)?.toDouble() ?? 0,
        done: ((m['done'] as Map?) ?? {}).map((k, v) => MapEntry(k as String, (v as num).toInt())),
        workers: ((m['workers'] as Map?) ?? {}).map((k, v) => MapEntry(k as String, v as String)),
        stockDeducted: m['stockDeducted'] == true,
        notes: (m['notes'] ?? '') as String,
      );
}
