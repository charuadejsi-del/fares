import 'dart:math' as math;

import 'models.dart';
import 'nesting.dart';
import 'pricing.dart';
import 'production.dart';

/// « كم علبة تخرج من الورقة » : rendement par matière, d'après le placement réel.

/// Format acheté : feuille, ou rouleau débité en longueurs.
class SheetFormat {
  final double w, h; // cm (rouleau : largeur × longueur débitée)
  final bool roll;
  final bool rotate; // faux si le tissu a un sens
  const SheetFormat(this.w, this.h, {this.roll = false, this.rotate = true});
  double get m2 => w * h / 10000;
}

class Yield {
  final String title, key;
  final SheetFormat format;
  final int boxes; // boîtes complètes dans une feuille
  final int five; // boîtes complètes dans 5 feuilles (pièces mélangées)
  final int perM2; // boîtes complètes dans un carré de 100 × 100 cm
  final double boxArea; // cm² réels par boîte
  final SheetLayout? layout;
  final double cost; // matière par boîte, chutes comprises (DA) ; 0 si rien ne tient
  final Piece? tooBig;
  const Yield({
    required this.title,
    required this.key,
    required this.format,
    required this.boxes,
    required this.five,
    required this.perM2,
    required this.boxArea,
    required this.layout,
    required this.cost,
    this.tooBig,
  });

  /// Boîtes par feuille en moyenne sur 5 feuilles.
  double get average => math.max(boxes.toDouble(), five / 5);

  /// Part de la matière perdue (0…1).
  double get waste => average == 0 ? 1 : (1 - average * boxArea / (format.w * format.h)).clamp(0.0, 1.0);

  /// Feuilles (ou longueurs de rouleau) pour [qty] boîtes, au rendement moyen.
  int sheetsFor(int qty) => average == 0 ? 0 : (qty / average).ceil();
}

/// Nombre maximal de boîtes complètes dans [sheets] feuilles.
({int n, NestResult? best}) maxBoxes(List<Piece> perBox, double w, double h,
    {int sheets = 1, double gap = 0.3, double margin = 0.5, bool rotate = true}) {
  final area = perBox.fold<double>(0, (a, p) => a + p.area);
  if (area <= 0) return (n: 0, best: null);
  final cap = math.min(400, (w * h * sheets / area).floor());
  NestResult? fit(int n) {
    final r = nestBoxes(perBox, n, w, h, gap: gap, margin: margin, rotate: rotate);
    return r.oversize.isEmpty && r.sheetCount <= sheets ? r : null;
  }

  var lo = 0, hi = cap + 1;
  NestResult? best;
  while (hi - lo > 1) {
    final mid = lo == 0 && hi > 8 ? hi ~/ 2 : (lo + hi) ~/ 2;
    final r = fit(mid);
    if (r != null) {
      lo = mid;
      best = r;
    } else {
      hi = mid;
    }
  }
  // Le placement n'est pas parfaitement monotone : on tente encore un peu plus.
  for (var n = lo + 2; n <= math.min(cap, lo + 2); n++) {
    final r = fit(n);
    if (r != null) {
      lo = n;
      best = r;
    }
  }
  return (n: lo, best: best);
}

Yield yieldOf(CutJob j, SheetFormat f, Prices p, {bool quick = false}) {
  final gap = p['laser_gap'], mg = p['sheet_margin'];
  final one = maxBoxes(j.perBox, f.w, f.h, gap: gap, margin: mg, rotate: f.rotate);
  final m2 = quick || (f.w == 100 && f.h == 100)
      ? one.n
      : maxBoxes(j.perBox, 100, 100, gap: gap, margin: mg, rotate: f.rotate).n;
  final five = quick || one.n >= 8
      ? one.n * 5
      : math.max(one.n * 5, maxBoxes(j.perBox, f.w, f.h, sheets: 5, gap: gap, margin: mg, rotate: f.rotate).n);
  final area = j.perBox.fold<double>(0, (a, x) => a + x.area);
  Piece? big;
  final uw = f.w - 2 * mg, uh = f.h - 2 * mg;
  for (final x in j.perBox) {
    if (!((x.w <= uw && x.h <= uh) || (f.rotate && x.h <= uw && x.w <= uh))) {
      big = x;
      break;
    }
  }
  final avg = math.max(one.n.toDouble(), five / 5);
  return Yield(
    title: j.title,
    key: j.stockKey,
    format: f,
    boxes: one.n,
    five: five,
    perM2: m2,
    boxArea: area,
    layout: one.best?.sheets.first,
    cost: avg == 0 ? 0 : f.m2 * p[j.stockKey] / avg,
    tooBig: big,
  );
}

/// Rendement de chaque matière, au format des réglages sauf indication contraire.
List<Yield> yieldsFor(BoxSpec s, Prices p, {Map<String, SheetFormat> formats = const {}}) => [
      for (final j in cutJobs(s, 1, p)) yieldOf(j, formats[j.stockKey] ?? SheetFormat(j.sheetW, j.sheetH), p),
    ];

class SavingTip {
  final String dim;
  final double from, to;
  final int before, after;
  final String material;
  const SavingTip(this.dim, this.from, this.to, this.before, this.after, this.material);
}

/// Petite réduction d'une seule mesure (1 cm au plus) qui sort une boîte de plus par feuille.
List<SavingTip> savingTips(BoxSpec s, Prices p, List<Yield> base, {Map<String, SheetFormat> formats = const {}}) {
  final out = <SavingTip>[];
  for (final y in base) {
    if (y.boxes == 0 || y.boxes > 30 || y.key == 'foam_m2' || y.key == 'lining_paper') continue;
    SavingTip? best;
    for (final (i, name) in const [(0, 'الطول'), (1, 'العرض'), (2, 'الارتفاع')]) {
      final v = [s.l, s.w, s.h][i];
      if (v < 4) continue;
      for (final d in const [0.2, 0.4, 0.6, 0.8, 1.0]) {
        if (best != null && d >= best.from - best.to - 1e-9) break;
        final c = s.clone();
        if (i == 0) c.l = v - d;
        if (i == 1) c.w = v - d;
        if (i == 2) c.h = v - d;
        final j = cutJobs(c, 1, p).firstWhere((e) => e.stockKey == y.key);
        final n = yieldOf(j, formats[y.key] ?? y.format, p, quick: true).boxes;
        if (n > y.boxes) {
          best = SavingTip(name, v, v - d, y.boxes, n, y.title);
          break;
        }
      }
    }
    if (best != null) out.add(best);
  }
  return out;
}

/// Part de chutes réelle de toute la boîte, pondérée par le prix, à comparer au réglage.
double realWastePct(List<Yield> ys, Prices p) {
  var net = 0.0, gross = 0.0;
  for (final y in ys) {
    if (y.average == 0) continue;
    net += y.boxArea / 10000 * p[y.key];
    gross += y.cost;
  }
  return net == 0 ? 0 : (gross / net - 1) * 100;
}
