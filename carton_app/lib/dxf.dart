import 'nesting.dart';

/// Export DXF R12 (millimètres) d'une feuille pour la découpe laser.
/// Calque COUPE : contours et découpes des pièces. Calque FEUILLE : bord de la feuille
/// (repère seulement — à masquer dans le logiciel laser).
String sheetToDxf(SheetLayout s) {
  final b = StringBuffer();
  void g(int code, Object v) => b
    ..write(code)
    ..write('\n')
    ..write(v)
    ..write('\n');
  String mm(double cm) => (cm * 10).toStringAsFixed(2);
  final hmm = s.h;

  void poly(List<List<double>> pts, String layer) {
    g(0, 'POLYLINE');
    g(8, layer);
    g(66, 1);
    g(70, 1);
    g(10, '0.0');
    g(20, '0.0');
    g(30, '0.0');
    for (final p in pts) {
      g(0, 'VERTEX');
      g(8, layer);
      g(10, mm(p[0]));
      g(20, mm(hmm - p[1])); // repère DXF : Y vers le haut
      g(30, '0.0');
    }
    g(0, 'SEQEND');
    g(8, layer);
  }

  void rect(double x, double y, double w, double h, String layer) {
    // Repère DXF : Y vers le haut.
    final y0 = hmm - y - h, y1 = hmm - y;
    g(0, 'POLYLINE');
    g(8, layer);
    g(66, 1);
    g(70, 1);
    g(10, '0.0');
    g(20, '0.0');
    g(30, '0.0');
    for (final p in [
      [x, y0],
      [x + w, y0],
      [x + w, y1],
      [x, y1],
    ]) {
      g(0, 'VERTEX');
      g(8, layer);
      g(10, mm(p[0]));
      g(20, mm(p[1]));
      g(30, '0.0');
    }
    g(0, 'SEQEND');
    g(8, layer);
  }

  g(0, 'SECTION');
  g(2, 'HEADER');
  g(9, r'$ACADVER');
  g(1, 'AC1009');
  g(9, r'$INSUNITS');
  g(70, 4);
  g(0, 'ENDSEC');
  g(0, 'SECTION');
  g(2, 'TABLES');
  g(0, 'TABLE');
  g(2, 'LAYER');
  g(70, 2);
  for (final l in [('COUPE', 1), ('FEUILLE', 8)]) {
    g(0, 'LAYER');
    g(2, l.$1);
    g(70, 0);
    g(62, l.$2);
    g(6, 'CONTINUOUS');
  }
  g(0, 'ENDTAB');
  g(0, 'ENDSEC');
  g(0, 'SECTION');
  g(2, 'ENTITIES');
  rect(0, 0, s.w, s.h, 'FEUILLE');
  for (final p in s.placed) {
    poly(p.outline, 'COUPE');
    for (final o in p.holes) {
      rect(o[0], o[1], o[2], o[3], 'COUPE');
    }
  }
  g(0, 'ENDSEC');
  g(0, 'EOF');
  return b.toString();
}
