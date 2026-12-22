import 'package:carton_3d/models.dart';
import 'package:carton_3d/nesting.dart';
import 'package:carton_3d/pricing.dart';
import 'package:carton_3d/production.dart';
import 'package:carton_3d/yield.dart';
import 'package:flutter_test/flutter_test.dart';

void check(NestResult r, double gap, double margin) {
  for (final s in r.sheets) {
    for (var i = 0; i < s.placed.length; i++) {
      final a = s.placed[i];
      expect(a.x >= margin - 1e-6 && a.y >= margin - 1e-6, isTrue);
      expect(a.x + a.w <= s.w - margin + 1e-6 && a.y + a.h <= s.h - margin + 1e-6, isTrue);
      for (var j = i + 1; j < s.placed.length; j++) {
        for (final p in a.parts) {
          for (final q in s.placed[j].parts) {
            final apart = p[0] + p[2] + gap <= q[0] + 1e-5 || q[0] + q[2] + gap <= p[0] + 1e-5 ||
                p[1] + p[3] + gap <= q[1] + 1e-5 || q[1] + q[3] + gap <= p[1] + 1e-5;
            expect(apart, isTrue, reason: '${a.piece.label} / ${s.placed[j].piece.label}');
          }
        }
      }
    }
  }
}

void main() {
  final p = Prices.defaults();

  test('les rectangles d\'une croix couvrent exactement son contour', () {
    for (final m in BoxModel.values) {
      for (final pt in patternsFor(BoxSpec.defaults(m)).where((e) => e.parts.isNotEmpty)) {
        const st = 0.05;
        var n = 0;
        for (var x = st / 2; x < pt.w; x += st) {
          for (var y = st / 2; y < pt.h; y += st) {
            if (pt.parts.any((r) => x > r[0] && x < r[0] + r[2] && y > r[1] && y < r[1] + r[3])) n++;
          }
        }
        expect(n * st * st / pt.areaCm2, closeTo(1, 0.02), reason: '${m.name} ${pt.name}');
      }
    }
  });

  test('nombre de boîtes : tient dans la feuille, sans chevauchement, complet', () {
    for (final m in BoxModel.values) {
      final s = BoxSpec.defaults(m);
      for (final j in cutJobs(s, 1, p)) {
        final r = maxBoxes(j.perBox, j.sheetW, j.sheetH);
        final area = j.perBox.fold<double>(0, (a, x) => a + x.area);
        expect(r.n * area, lessThanOrEqualTo(j.sheetW * j.sheetH));
        // ignore: avoid_print
        print('RENDEMENT ${m.name} ${j.stockKey} ${j.sheetW}x${j.sheetH} : ${r.n} (aire ${(j.sheetW * j.sheetH / area).toStringAsFixed(1)})');
        if (r.best == null) continue;
        check(r.best!, 0.3, 0.5);
        expect(r.best!.sheets.single.placed.length, r.n * j.perBox.length);
      }
    }
  });

  test('commande : toutes les pièces sont là et jamais plus de feuilles qu\'avant', () {
    for (final m in BoxModel.values) {
      final s = BoxSpec.defaults(m);
      final sw = Stopwatch()..start();
      for (final j in cutJobs(s, 100, p)) {
        final r = nestOrder(j.perBox, 100, j.sheetW, j.sheetH);
        final one = maxBoxes(j.perBox, j.sheetW, j.sheetH).n;
        if (one > 0) expect(r.sheetCount, lessThanOrEqualTo((100 / one).ceil()));
        final old = nest([for (var i = 0; i < 100; i++) ...j.perBox], j.sheetW, j.sheetH);
        check(r, 0.3, 0.5);
        expect(r.sheets.fold<int>(0, (a, e) => a + e.placed.length) + r.oversize.length, 100 * j.perBox.length);
        expect(r.sheetCount, lessThanOrEqualTo(old.sheetCount));
        // ignore: avoid_print
        print('COMMANDE ${m.name} ${j.stockKey} : ${old.sheetCount} -> ${r.sheetCount} feuilles');
      }
      // ignore: avoid_print
      print('TEMPS ${m.name} ${sw.elapsedMilliseconds} ms');
    }
  });

  test('sens du tissu : aucune pièce tournée dans le plan de coupe', () {
    final q = Prices.defaults()..values['grain_cover_velvet'] = 1;
    final s = BoxSpec.defaults(BoxModel.magnetic);
    final pl = computePlans(s, 20, q).firstWhere((e) => e.job.stockKey == 'cover_velvet');
    expect(pl.result.sheets.expand((e) => e.placed).any((e) => e.rotated), isFalse);
    expect(yieldsFor(s, q).firstWhere((e) => e.key == 'cover_velvet').format.rotate, isFalse);
  });

  test('cas simple vérifiable à la main', () {
    // carré de 10 cm, feuille de 41,5 : (41,5 − 1 + 0,3) / 10,3 = 3,96 → 3 × 3
    expect(maxBoxes(const [Piece('c', 10, 10)], 41.5, 41.5).n, 9);
    expect(maxBoxes(const [Piece('c', 10, 10)], 41.9, 41.9).n, 16);
    // sens du tissu : 30 × 10 dans 25 × 40 n'entre qu'en tournant
    expect(maxBoxes(const [Piece('c', 30, 10)], 25, 40).n, greaterThan(0));
    expect(maxBoxes(const [Piece('c', 30, 10)], 25, 40, rotate: false).n, 0);
  });

  test('conseil d\'économie : la réduction donne vraiment plus de boîtes', () {
    for (final m in BoxModel.values) {
      final s = BoxSpec.defaults(m);
      final sw = Stopwatch()..start();
      final y = yieldsFor(s, p);
      final t1 = sw.elapsedMilliseconds;
      // ignore: avoid_print
      print('MOYENNE ${m.name} ${[for (final e in y) '${e.key}:${e.boxes}/${e.five}/${e.perM2}'].join(' ')}');
      for (final t in savingTips(s, p, y)) {
        expect(t.after, greaterThan(t.before));
        expect(t.from - t.to, lessThanOrEqualTo(1.001));
        // ignore: avoid_print
        print('CONSEIL ${m.name} ${t.material} ${t.dim} ${t.from}->${t.to} : ${t.before}->${t.after}');
      }
      // ignore: avoid_print
      print('CALCUL ${m.name} $t1 ms puis ${sw.elapsedMilliseconds} ms ; chutes ${realWastePct(y, p).round()}%');
    }
  });
}
