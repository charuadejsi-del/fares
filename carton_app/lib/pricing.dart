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

List<Panel> panelsFor(BoxSpec s) {
  final t = boardOf(s.boardKey).thickness;
  final l = s.l, w = s.w, h = s.h;
  switch (s.model) {
    case BoxModel.magnetic:
      final lc = l + 2 * t + 0.6, wc = w + 2 * t + 0.6, hc = h + t + 0.3;
      return [
        Panel('قاعدة العلبة', l, w, 1, lined: true),
        Panel('جدار طويل', l, h, 2, lined: true),
        Panel('جدار قصير', w, h, 2, lined: true),
        Panel('الغطاء العلوي', lc, wc, 1, lined: true),
        Panel('الغطاء السفلي', lc, wc, 1),
        Panel('الظهر', lc, hc, 1),
        Panel('اللسان الأمامي (المغناطيس)', lc, hc, 1, lined: true),
      ];
    case BoxModel.lidBase:
      final ll = l + 2 * t + 0.4, wl = w + 2 * t + 0.4, hl = s.lidH;
      return [
        Panel('قاعدة العلبة', l, w, 1, lined: true),
        Panel('جدار طويل', l, h, 2, lined: true),
        Panel('جدار قصير', w, h, 2, lined: true),
        Panel('سطح الغطاء', ll, wl, 1, lined: true),
        Panel('جدار الغطاء الطويل', ll, hl, 2, lined: true),
        Panel('جدار الغطاء القصير', wl, hl, 2, lined: true),
      ];
    case BoxModel.suitcase:
      final d = w / 2;
      return [
        Panel('ظهر النصف', l, h, 2, lined: true),
        Panel('جدار علوي وسفلي', l, d, 4, lined: true),
        Panel('جدار جانبي', h, d, 4, lined: true),
      ];
  }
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
  // Habillage : chaque pièce + 1 cm de rempli sur chaque bord.
  final coverM2 =
      panels.fold<double>(0, (a, x) => a + (x.w + 2) * (x.h + 2) * x.n) / 10000;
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
      s.handles * p['handle'];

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
