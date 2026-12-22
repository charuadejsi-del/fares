import 'dart:math' as math;
import 'dart:typed_data';

import 'package:carton_3d/expert.dart';
import 'package:carton_3d/models.dart';
import 'package:carton_3d/pricing.dart';
import 'package:carton_3d/production.dart';
import 'package:flutter_test/flutter_test.dart';

/// Projection en perspective des 7 coins d'une boîte vue de trois quarts.
List<math.Point<double>> project(double l, double w, double h, {double az = 0.7, double el = 0.6}) {
  final c = [math.cos(el) * math.cos(az), math.cos(el) * math.sin(az), math.sin(el)];
  final dist = 3 * [l, w, h].reduce(math.max);
  final right = [-math.sin(az), math.cos(az), 0.0];
  final up = [-math.sin(el) * math.cos(az), -math.sin(el) * math.sin(az), math.cos(el)];
  double dot(List<double> a, List<double> b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  const cube = [
    [0, 0, 0], [1, 0, 0], [0, 1, 0], [0, 0, 1], [1, 1, 0], [1, 0, 1], [0, 1, 1],
  ];
  return [
    for (final k in cube)
      () {
        final q = [l / 2 - k[0] * l, w / 2 - k[1] * w, h / 2 - k[2] * h];
        final z = dist - dot(q, c);
        return math.Point(1.1 * dot(q, right) / z, -1.1 * dot(q, up) / z);
      }(),
  ];
}

void main() {
  test('les proportions sont retrouvées sur une photo en perspective', () {
    for (final d in [
      [30.0, 20.0, 10.0],
      [12.0, 9.0, 8.0],
      [15.0, 15.0, 22.0],
    ]) {
      final p = boxProportions(project(d[0], d[1], d[2]))!;
      final m = d.reduce(math.max);
      for (var i = 0; i < 3; i++) {
        expect(p[i], closeTo(d[i] / m, 0.01));
      }
    }
  });

  test('une mesure fausse est signalée avec la bonne valeur', () {
    final p = boxProportions(project(30, 20, 10))!;
    expect(checkProportions(p, [30, 20, 10]).ok, isTrue);
    final r = checkProportions(p, [30, 20, 16]);
    expect(r.ok, isFalse);
    expect(r.bad, 2);
    expect(r.suggested, closeTo(10, 0.3));
  });

  test('la couleur de la boîte est lue, pas celle du fond', () {
    const n = 60;
    final px = Uint8List(n * n * 4);
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        final box = x > 14 && x < 46 && y > 16 && y < 44;
        final i = (y * n + x) * 4;
        px[i] = box ? 200 : 240;
        px[i + 1] = box ? 40 : 240;
        px[i + 2] = box ? 30 : 235;
        px[i + 3] = 255;
      }
    }
    expect(dominantColors(px, n, n).first, 0xFFC8281E);
  });

  test('chaque système donne une fiche complète et réalisable', () {
    final p = Prices.defaults();
    for (final m in BoxModel.values) {
      final i = ExpertInput()
        ..model = m
        ..l = 24
        ..w = 18
        ..h = 10
        ..qty = 20
        ..foam = FoamCut.simple
        ..finish = Finish.goldFoil;
      final r = analyzeBox(i, p);
      expect(r.reasons.length, greaterThan(3), reason: m.name);
      expect(r.spec.l, lessThan(24));
      expect(r.spec.h, lessThan(10));
      for (final t in traysFor(r.spec)) {
        expect(t.h, greaterThan(0), reason: '${m.name} ${t.name}');
      }
      final needs = needsFor(r.spec, computePlans(r.spec, 20, p), p, {});
      expect(needs.any((n) => n.name.contains('كرتون') && n.missing > 0), isTrue);
      expect(makingGuide(r.spec).length, greaterThan(6));
    }
  });

  test('extérieur → intérieur : on retombe sur la mesure de départ', () {
    final s = BoxSpec.defaults(BoxModel.shoulder);
    final t = boardOf(s.boardKey).thickness;
    final tr = traysFor(s);
    final outH = tr[0].h + t + tr[2].h + t;
    final n = innerFromOuter(s.model, tr[0].l + 2 * t, tr[0].w + 2 * t, outH, t, slip(s));
    expect(n.l, closeTo(s.l, 0.06));
    expect(n.w, closeTo(s.w, 0.06));
    expect(n.h, closeTo(s.h, 0.06));
  });

  test('coffret aimanté : le couvercle repose sur la boîte (pas de vide)', () {
    final s = BoxSpec.defaults(BoxModel.magnetic);
    final t = boardOf(s.boardKey).thickness;
    final c = caseDims(s);
    final vide = (c.hc + c.g - 2 * t) - (s.h + t); // entre les plaques − hauteur de la boîte
    expect(vide, inInclusiveRange(0.2, 0.45));
  });

  test('boîte à tiroir : le tiroir entre dans le fourreau', () {
    final s = BoxSpec.defaults(BoxModel.drawer);
    final t = boardOf(s.boardKey).thickness;
    final tr = traysFor(s);
    expect(tr[1].l - (tr[0].l + 2 * t), greaterThanOrEqualTo(0.3));
    expect(tr[1].w - (tr[0].h + t), greaterThanOrEqualTo(0.2));
    expect(tr[1].h, greaterThanOrEqualTo(tr[0].w + 2 * t));
  });
}
