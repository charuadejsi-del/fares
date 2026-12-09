import 'package:carton_3d/box3d.dart';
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

  test('la scène 3D se construit ouverte et fermée', () {
    for (final m in BoxModel.values) {
      final s = BoxSpec.defaults(m)..foamCut = FoamCut.simple;
      expect(buildScene(s, 0), isNotEmpty);
      expect(buildScene(s, 1), isNotEmpty);
    }
  });

  test('format des montants', () {
    expect(fmtDA(1234567), '1 234 567');
    expect(fmtDA(950), '950');
  });
}
