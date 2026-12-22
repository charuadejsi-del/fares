import 'models.dart';

/// Une pièce de carton gris à découper (cm).
class Panel {
  final String name;
  final double w;
  final double h;
  final int n;
  final bool lined; // face intérieure recouverte par la doublure
  const Panel(this.name, this.w, this.h, this.n, {this.lined = false});
  double get areaCm2 => w * h * n;
}

const double kTurn = 1.5; // rempli de l'habillage
const double kTab = 1.5; // rabat d'angle

/// Une boîte ouverte (fond + 4 murs), mesures intérieures.
class Tray {
  final String name;
  final double l, w, h;
  final bool lined; // reçoit la doublure intérieure
  const Tray(this.name, this.l, this.w, this.h, {this.lined = true});
}

/// Jeu total entre une boîte et celle qui coulisse dessus (papier compris).
/// Les tissus et le simili sont plus épais que le papier.
double slip(BoxSpec s) => (s.coverKey == 'cover_velvet' || s.coverKey == 'cover_leather') ? 0.6 : 0.4;

List<Tray> traysFor(BoxSpec s) {
  final t = boardOf(s.boardKey).thickness;
  switch (s.model) {
    case BoxModel.magnetic:
      return [Tray('العلبة', s.l, s.w, s.h)];
    case BoxModel.lidBase:
      final hl = s.lidH.clamp(0.5, s.h + 0.3).toDouble();
      return [Tray('القاعدة', s.l, s.w, s.h), Tray('الغطاء', s.l + 2 * t + slip(s) - 0.1, s.w + 2 * t + slip(s) - 0.1, hl)];
    case BoxModel.suitcase:
      return [Tray('النصف الخلفي', s.l, s.h, s.w / 2), Tray('النصف الأمامي', s.l, s.h, s.w / 2)];
    case BoxModel.drawer:
      // Le fourreau est une boîte profonde montée sur son dos : sa « hauteur » est la profondeur.
      return [
        Tray('الدرج', s.l, s.w, s.h),
        Tray('الغلاف المنزلق', s.l + 2 * t + slip(s), s.h + t + slip(s) - 0.1, s.w + 2 * t + 0.1, lined: false),
      ];
    case BoxModel.shoulder:
      // Fond et couvercle de même taille ; la gorge dépasse et guide le couvercle.
      final lp = s.l + 2 * t + slip(s) - 0.1, wp = s.w + 2 * t + slip(s) - 0.1;
      final hl = s.lidH.clamp(1.0, s.h < 3 ? 1.0 : s.h - 1).toDouble();
      final hb = s.h + t - hl + 0.1;
      final out = (hl - 0.4) < 2 ? (hl - 0.4) : 2.0; // partie visible de la gorge
      return [
        Tray('القاعدة', lp, wp, hb, lined: false),
        Tray('الرقبة الداخلية', s.l, s.w, hb - t + out),
        Tray('الغطاء', lp, wp, hl),
      ];
  }
}

/// Dimensions du boîtier extérieur du coffret aimanté.
/// Le dos + ses deux charnières doivent faire juste la hauteur de la boîte
/// (tray + base + couvercle + 2 mm), sinon le couvercle reste en l'air.
({double lc, double wc, double hc, double g}) caseDims(BoxSpec s) {
  final t = boardOf(s.boardKey).thickness;
  final g = 2 * t + 0.15;
  return (lc: s.l + 2 * t + 0.6, wc: s.w + 2 * t + 0.2, hc: s.h + 3 * t + 0.35 - g, g: g);
}

List<Panel> panelsFor(BoxSpec s) {
  final t = boardOf(s.boardKey).thickness;
  final trays = traysFor(s);
  final multi = trays.length > 1;
  final out = <Panel>[
    for (final tr in trays) ...[
      Panel(multi ? '${tr.name}: القاعدة' : 'القاعدة', tr.l, tr.w, 1, lined: tr.lined),
      Panel(multi ? '${tr.name}: جدار طويل' : 'جدار طويل', tr.l + 2 * t, tr.h + t, 2, lined: tr.lined),
      Panel(multi ? '${tr.name}: جدار قصير' : 'جدار قصير', tr.w, tr.h + t, 2, lined: tr.lined),
    ],
  ];
  if (s.model == BoxModel.magnetic) {
    final c = caseDims(s);
    out.addAll([
      Panel('قاعدة الغلاف', c.lc, c.wc, 1),
      Panel('الظهر', c.lc, c.hc, 1),
      Panel('الغطاء العلوي', c.lc, c.wc, 1, lined: true),
      Panel('اللسان المغناطيسي', c.lc, c.hc, 1),
    ]);
  }
  return out;
}

/// Patron d'habillage découpé au laser (contour, origine en haut à gauche).
class Pattern {
  final String name;
  final double w, h;
  final List<List<double>> outline;
  final List<List<double>> parts; // rectangles dont l'union est le patron
  const Pattern(this.name, this.w, this.h, this.outline, {this.parts = const []});
  double get areaCm2 {
    var a = 0.0;
    for (var i = 0; i < outline.length; i++) {
      final p = outline[i], q = outline[(i + 1) % outline.length];
      a += p[0] * q[1] - q[0] * p[1];
    }
    return a.abs() / 2;
  }
}

Pattern crossPattern(String name, Tray tr, double t) {
  final lo = tr.l + 2 * t, wo = tr.w + 2 * t, ho = tr.h + t;
  final a = lo / 2, b = wo / 2, h = ho, r = kTurn, tb = kTab;
  final pts = [
    [a, b + h + r], [-a, b + h + r], [-a, b + h], [-a - tb, b + h], [-a - tb, b],
    [-a - h - r, b], [-a - h - r, -b], [-a - tb, -b], [-a - tb, -b - h], [-a, -b - h],
    [-a, -b - h - r], [a, -b - h - r], [a, -b - h], [a + tb, -b - h], [a + tb, -b],
    [a + h + r, -b], [a + h + r, b], [a + tb, b], [a + tb, b + h], [a, b + h],
  ];
  final ox = a + h + r, oy = b + h + r;
  return Pattern(name, 2 * ox, 2 * oy, [for (final p in pts) [p[0] + ox, p[1] + oy]], parts: [
    [ox - a, 0, lo, 2 * oy],
    [0, oy - b, 2 * ox, wo],
    [ox - a - tb, r, lo + 2 * tb, 2 * (b + h)],
  ]);
}

Pattern casePattern(BoxSpec s) {
  final c = caseDims(s);
  final w = c.lc + 2 * kTurn, h = 2 * c.wc + 3 * c.g + 2 * c.hc + 2 * kTurn, k = kTurn;
  return Pattern('غلاف خارجي', w, h, [
    [k, 0], [w - k, 0], [w, k], [w, h - k], [w - k, h], [k, h], [0, h - k], [0, k],
  ]);
}

List<Pattern> patternsFor(BoxSpec s) {
  final t = boardOf(s.boardKey).thickness;
  return [
    for (final tr in traysFor(s)) crossPattern('تغليف ${tr.name}', tr, t),
    if (s.model == BoxModel.magnetic) casePattern(s),
  ];
}

class QuoteLine {
  final String label;
  final double perUnit;
  const QuoteLine(this.label, this.perUnit);
}

class Quote {
  final List<QuoteLine> lines;
  final double boardM2;
  final double coverM2;
  final double liningM2;
  final double foamM2;
  final double unitCost;
  final double unitPrice;
  final double total;
  final int qty;
  const Quote({
    required this.lines,
    required this.boardM2,
    required this.coverM2,
    required this.liningM2,
    required this.foamM2,
    required this.unitCost,
    required this.unitPrice,
    required this.total,
    required this.qty,
  });
}

Quote computeQuote(BoxSpec s, Prices p) {
  final panels = panelsFor(s);
  final waste = 1 + p['waste_pct'] / 100;
  final qty = s.qty < 1 ? 1 : s.qty;

  final boardM2 = panels.fold<double>(0, (a, x) => a + x.areaCm2) / 10000;
  // Habillage : surface réelle des patrons découpés au laser.
  final coverM2 = patternsFor(s).fold<double>(0, (a, x) => a + x.areaCm2) / 10000;
  final liningM2 = s.lining
      ? panels.where((x) => x.lined).fold<double>(0, (a, x) => a + x.areaCm2) / 10000
      : 0.0;

  final board = boardM2 * waste * p[s.boardKey];
  final cover = coverM2 * waste * p[s.coverKey];
  final lining = liningM2 * waste * p['lining_paper'];
  final glue = (board + cover + lining) * p['glue_pct'] / 100;

  double foamM2 = 0, foam = 0, cut = 0;
  if (s.foamCut != FoamCut.none) {
    foamM2 = (s.model == BoxModel.suitcase ? s.l * s.h : s.l * s.w) / 10000;
    foam = foamM2 * waste * p['foam_m2'] * (s.foamThk / 2);
    cut = switch (s.foamCut) {
      FoamCut.simple => p['cut_simple'],
      FoamCut.medium => p['cut_medium'],
      FoamCut.complex => p['cut_complex'],
      FoamCut.none => 0.0,
    };
  }

  final printing = switch (s.finish) {
    Finish.none => 0.0,
    Finish.goldFoil || Finish.silverFoil => p['foil_piece'] + p['foil_setup'] / qty,
    Finish.whitePrint => p['print_piece'] + p['print_setup'] / qty,
  };

  final acc = s.magnets * p['magnet_pair'] +
      s.hinges * p['hinge'] +
      s.wheels * p['wheel'] +
      s.clasps * p['clasp'] +
      s.handles * p['handle'] +
      s.ribbon * p['ribbon'];

  final labor = p['labor_${s.model.name}'];

  final lines = <QuoteLine>[
    QuoteLine('الكرتون الرمادي', board),
    QuoteLine('ورق/قماش التغليف', cover),
    if (lining > 0) QuoteLine('البطانة الداخلية', lining),
    QuoteLine('الغراء والمواد الصغيرة', glue),
    if (foam > 0) QuoteLine('الإسفنج', foam),
    if (cut > 0) QuoteLine('قص الإسفنج', cut),
    if (printing > 0) QuoteLine('الطباعة (مع حصة القالب)', printing),
    if (acc > 0) QuoteLine('الإكسسوارات', acc),
    QuoteLine('اليد العاملة', labor),
  ];

  final unitCost = lines.fold<double>(0, (a, x) => a + x.perUnit);
  final unitPrice = unitCost * (1 + p['margin_pct'] / 100);
  return Quote(
    lines: lines,
    boardM2: boardM2,
    coverM2: coverM2,
    liningM2: liningM2,
    foamM2: foamM2,
    unitCost: unitCost,
    unitPrice: unitPrice,
    total: unitPrice.roundToDouble() * qty,
    qty: qty,
  );
}
