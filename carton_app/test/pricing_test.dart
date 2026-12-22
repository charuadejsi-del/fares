import 'package:carton_3d/models.dart';
import 'package:carton_3d/pricing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('chaque modèle donne un prix positif et cohérent', () {
    for (final m in BoxModel.values) {
      final s = BoxSpec.defaults(m);
      final q = computeQuote(s, Prices.defaults());
      expect(q.unitCost, greaterThan(0));
      expect(q.unitPrice, greaterThan(q.unitCost));
      expect(q.total, q.unitPrice.roundToDouble() * s.qty);
      expect(panelsFor(s), isNotEmpty);
    }
  });

  test('la mousse complexe coûte plus cher que la simple', () {
    final a = BoxSpec.defaults(BoxModel.magnetic)..foamCut = FoamCut.simple;
    final b = a.clone()..foamCut = FoamCut.complex;
    final p = Prices.defaults();
    expect(computeQuote(b, p).unitCost, greaterThan(computeQuote(a, p).unitCost));
  });

  test('le devis enregistré se recharge à l\'identique', () {
    final s = BoxSpec.defaults(BoxModel.suitcase)..client = 'Test';
    expect(BoxSpec.fromMap(s.toMap()).toMap(), s.toMap());
  });

  test('patrons d\'habillage : surface positive, contour fermé', () {
    for (final m in BoxModel.values) {
      final s = BoxSpec.defaults(m);
      for (final p in patternsFor(s)) {
        expect(p.areaCm2, greaterThan(0));
        expect(p.areaCm2, lessThanOrEqualTo(p.w * p.h + 1e-6));
        for (final pt in p.outline) {
          expect(pt[0] >= -1e-6 && pt[0] <= p.w + 1e-6 && pt[1] >= -1e-6 && pt[1] <= p.h + 1e-6, isTrue);
        }
      }
    }
  });

  test('format des montants', () {
    expect(fmtDA(1234567), '1\u00A0234\u00A0567');
    expect(fmtDA(950), '950');
  });
}
