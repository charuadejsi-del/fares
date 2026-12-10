import 'dart:math' as math;

/// Placement de rectangles sur des feuilles (algorithme MaxRects,
/// meilleur ajustement du petit côté, rotation 90° autorisée).

class Piece {
  final String label;
  final double w, h; // cm
  final List<List<double>> holes; // découpes internes [x, y, w, h] (repère pièce)
  final List<List<double>> outline; // contour non rectangulaire [x, y] (repère pièce), vide = rectangle
  const Piece(this.label, this.w, this.h, {this.holes = const [], this.outline = const []});
}

class Placed {
  final Piece piece;
  final double x, y; // coin haut-gauche sur la feuille (cm)
  final bool rotated;
  const Placed(this.piece, this.x, this.y, this.rotated);
  double get w => rotated ? piece.h : piece.w;
  double get h => rotated ? piece.w : piece.h;

  /// Contour dans le repère de la feuille (rectangle si la pièce n'a pas de contour).
  List<List<double>> get outline => piece.outline.isEmpty
      ? [[x, y], [x + w, y], [x + w, y + h], [x, y + h]]
      : [for (final o in piece.outline) rotated ? [x + o[1], y + o[0]] : [x + o[0], y + o[1]]];

  /// Découpes internes dans le repère de la feuille.
  List<List<double>> get holes => [
        for (final o in piece.holes)
          rotated ? [x + o[1], y + o[0], o[3], o[2]] : [x + o[0], y + o[1], o[2], o[3]],
      ];
}

class _R {
  double x, y, w, h;
  _R(this.x, this.y, this.w, this.h);
  bool contains(_R o) => o.x >= x - 1e-9 && o.y >= y - 1e-9 && o.x + o.w <= x + w + 1e-9 && o.y + o.h <= y + h + 1e-9;
  bool intersects(_R o) => o.x < x + w && o.x + o.w > x && o.y < y + h && o.y + o.h > y;
}

class SheetLayout {
  final double w, h;
  final List<Placed> placed = [];
  final List<_R> _free;
  SheetLayout(this.w, this.h, double margin, double gap)
      : _free = [_R(margin, margin, w - 2 * margin + gap, h - 2 * margin + gap)];

  double get usedArea => placed.fold(0.0, (a, p) => a + p.piece.w * p.piece.h);
  double get efficiency => usedArea / (w * h);

  String get signature {
    final parts = placed
        .map((p) => '${p.piece.label}@${p.x.toStringAsFixed(1)},${p.y.toStringAsFixed(1)}${p.rotated ? 'r' : ''}')
        .toList()
      ..sort();
    return parts.join('|');
  }

  /// Essaie de placer la pièce ; renvoie false si elle ne tient pas.
  bool tryPlace(Piece pc, double gap) {
    final pw = pc.w + gap, ph = pc.h + gap;
    _R? best;
    var rot = false;
    var bestShort = double.infinity, bestLong = double.infinity;
    for (final f in _free) {
      for (final r in [false, true]) {
        final ww = r ? ph : pw, hh = r ? pw : ph;
        if (ww <= f.w + 1e-9 && hh <= f.h + 1e-9) {
          final s = math.min(f.w - ww, f.h - hh), l = math.max(f.w - ww, f.h - hh);
          if (s < bestShort || (s == bestShort && l < bestLong)) {
            bestShort = s;
            bestLong = l;
            best = f;
            rot = r;
          }
        }
      }
    }
    if (best == null) return false;
    final used = _R(best.x, best.y, rot ? ph : pw, rot ? pw : ph);
    placed.add(Placed(pc, best.x, best.y, rot));
    _split(used);
    return true;
  }

  void _split(_R u) {
    final out = <_R>[];
    for (final f in _free) {
      if (!f.intersects(u)) {
        out.add(f);
        continue;
      }
      if (u.x > f.x) out.add(_R(f.x, f.y, u.x - f.x, f.h));
      if (u.x + u.w < f.x + f.w) out.add(_R(u.x + u.w, f.y, f.x + f.w - u.x - u.w, f.h));
      if (u.y > f.y) out.add(_R(f.x, f.y, f.w, u.y - f.y));
      if (u.y + u.h < f.y + f.h) out.add(_R(f.x, u.y + u.h, f.w, f.y + f.h - u.y - u.h));
    }
    // Retirer les rectangles contenus dans d'autres.
    final keep = <_R>[];
    for (var i = 0; i < out.length; i++) {
      var inside = false;
      for (var j = 0; j < out.length && !inside; j++) {
        if (i != j && out[j].contains(out[i]) && !(out[i].contains(out[j]) && i < j)) inside = true;
      }
      if (!inside && out[i].w > 0.05 && out[i].h > 0.05) keep.add(out[i]);
    }
    _free
      ..clear()
      ..addAll(keep);
  }
}

class LayoutGroup {
  final SheetLayout layout;
  int count;
  LayoutGroup(this.layout, this.count);
}

class NestResult {
  final double sheetW, sheetH;
  final List<SheetLayout> sheets;
  final List<Piece> oversize;
  NestResult(this.sheetW, this.sheetH, this.sheets, this.oversize);

  int get sheetCount => sheets.length;
  double get efficiency =>
      sheets.isEmpty ? 0 : sheets.fold(0.0, (a, s) => a + s.usedArea) / (sheets.length * sheetW * sheetH);

  /// Feuilles identiques regroupées (une seule à dessiner, avec « × N »).
  List<LayoutGroup> get groups {
    final map = <String, LayoutGroup>{};
    for (final s in sheets) {
      final g = map[s.signature];
      if (g == null) {
        map[s.signature] = LayoutGroup(s, 1);
      } else {
        g.count++;
      }
    }
    return map.values.toList();
  }
}

NestResult nest(List<Piece> pieces, double sheetW, double sheetH, {double gap = 0.3, double margin = 0.5}) {
  final usableW = sheetW - 2 * margin, usableH = sheetH - 2 * margin;
  final oversize = <Piece>[];
  final ok = <Piece>[];
  for (final p in pieces) {
    final fits = (p.w <= usableW && p.h <= usableH) || (p.h <= usableW && p.w <= usableH);
    (fits ? ok : oversize).add(p);
  }
  ok.sort((a, b) {
    final c = math.max(b.w, b.h).compareTo(math.max(a.w, a.h));
    return c != 0 ? c : (b.w * b.h).compareTo(a.w * a.h);
  });
  final sheets = <SheetLayout>[];
  for (final p in ok) {
    var placed = false;
    final start = math.max(0, sheets.length - 3);
    for (var i = start; i < sheets.length && !placed; i++) {
      placed = sheets[i].tryPlace(p, gap);
    }
    if (!placed) {
      final s = SheetLayout(sheetW, sheetH, margin, gap);
      s.tryPlace(p, gap);
      sheets.add(s);
    }
  }
  return NestResult(sheetW, sheetH, sheets, oversize);
}
