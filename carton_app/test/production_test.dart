import 'package:carton_3d/dxf.dart';
import 'package:carton_3d/models.dart';
import 'package:carton_3d/nesting.dart';
import 'package:carton_3d/production.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('aucune pièce ne se chevauche ni ne sort de la feuille', () {
    final pieces = [for (var i = 0; i < 60; i++) Piece('p', 12.0 + (i % 5) * 3, 8.0 + (i % 3) * 4)];
    final r = nest(pieces, 100, 50, gap: 0.3, margin: 0.5);
    expect(r.oversize, isEmpty);
    expect(r.sheets.fold<int>(0, (a, s) => a + s.placed.length), 60);
    for (final s in r.sheets) {
      for (final p in s.placed) {
        expect(p.x >= 0.5 - 1e-6 && p.y >= 0.5 - 1e-6, isTrue);
        expect(p.x + p.w <= 99.5 + 1e-6 && p.y + p.h <= 49.5 + 1e-6, isTrue);
      }
      for (var i = 0; i < s.placed.length; i++) {
        for (var j = i + 1; j < s.placed.length; j++) {
          final a = s.placed[i], b = s.placed[j];
          final overlap = a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h;
          expect(overlap, isFalse);
        }
      }
    }
  });

  test('pièce trop grande signalée', () {
    final r = nest([const Piece('x', 120, 60)], 100, 50);
    expect(r.oversize.length, 1);
    expect(r.sheetCount, 0);
  });

  test('plan de découpe complet pour les trois modèles', () {
    for (final m in BoxModel.values) {
      final s = BoxSpec.defaults(m)..foamCut = FoamCut.simple;
      final plans = computePlans(s, 20, Prices.defaults());
      expect(plans, isNotEmpty);
      for (final pl in plans) {
        expect(pl.result.sheetCount, greaterThan(0), reason: '${m.name} ${pl.job.title}');
        expect(sheetToDxf(pl.result.sheets.first), contains('POLYLINE'));
      }
      final needs = stockNeeds(s, 20, plans);
      expect(needs[s.boardKey], greaterThan(0));
    }
  });

  test('commande : progression et statut', () {
    final s = BoxSpec.defaults(BoxModel.magnetic);
    final o = Order(number: 'CMD-1', created: DateTime.now(), spec: s.toMap(), qty: 10, unitPrice: 100, total: 1000);
    expect(o.status, 'جديدة');
    for (final st in o.stages) {
      o.done[st.name] = 10;
    }
    expect(o.delivered, isTrue);
    expect(o.progress, 1.0);
    expect(Order.fromMap(o.toMap()).delivered, isTrue);
  });
}
