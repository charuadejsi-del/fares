import 'dart:math' as math;

/// Placement de rectangles sur des feuilles (algorithme MaxRects,
/// meilleur ajustement du petit côté, rotation 90° autorisée).

class Piece {
  final String label;
  final double w, h; // cm
  final List<List<double>> holes; // découpes internes [x, y, w, h] (repère pièce)
  final List<List<double>> outline; // contour non rectangulaire [x, y] (repère pièce), vide = rectangle
  /// Rectangles [x, y, w, h] dont l'union est la pièce (croix d'habillage…) ; vide = rectangle plein.
  final List<List<double>> parts;
  const Piece(this.label, this.w, this.h, {this.holes = const [], this.outline = const [], this.parts = const []});

  /// Surface réelle de la pièce.
  double get area {
    if (outline.isEmpty) return w * h;
    var a = 0.0;
    for (var i = 0; i < outline.length; i++) {
      final p = outline[i], q = outline[(i + 1) % outline.length];
      a += p[0] * q[1] - q[0] * p[1];
    }
    return a.abs() / 2;
  }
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

  /// Rectangles occupés dans le repère de la feuille.
  List<List<double>> get parts => piece.parts.isEmpty
      ? [[x, y, w, h]]
      : [for (final o in piece.parts) rotated ? [x + o[1], y + o[0], o[3], o[2]] : [x + o[0], y + o[1], o[2], o[3]]];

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

  double get usedArea => placed.fold(0.0, (a, p) => a + p.piece.area);
  double get efficiency => usedArea / (w * h);

  String get signature {
    final parts = placed
        .map((p) => '${p.piece.label}@${p.x.toStringAsFixed(1)},${p.y.toStringAsFixed(1)}${p.rotated ? 'r' : ''}')
        .toList()
      ..sort();
    return parts.join('|');
  }

  /// Essaie de placer la pièce ; renvoie false si elle ne tient pas.
  bool tryPlace(Piece pc, double gap, {bool rotate = true}) {
    final pw = pc.w + gap, ph = pc.h + gap;
    _R? best;
    var rot = false;
    var bestShort = double.infinity, bestLong = double.infinity;
    for (final f in _free) {
      for (final r in rotate ? const [false, true] : const [false]) {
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

NestResult nest(List<Piece> pieces, double sheetW, double sheetH,
    {double gap = 0.3, double margin = 0.5, bool rotate = true, bool sort = true}) {
  final usableW = sheetW - 2 * margin, usableH = sheetH - 2 * margin;
  final oversize = <Piece>[];
  final ok = <Piece>[];
  for (final p in pieces) {
    final fits = (p.w <= usableW && p.h <= usableH) || (rotate && p.h <= usableW && p.w <= usableH);
    (fits ? ok : oversize).add(p);
  }
  if (sort) ok.sort((a, b) {
    final c = math.max(b.w, b.h).compareTo(math.max(a.w, a.h));
    return c != 0 ? c : (b.w * b.h).compareTo(a.w * a.h);
  });
  final sheets = <SheetLayout>[];
  for (final p in ok) {
    var placed = false;
    final start = math.max(0, sheets.length - 3);
    for (var i = start; i < sheets.length && !placed; i++) {
      placed = sheets[i].tryPlace(p, gap, rotate: rotate);
    }
    if (!placed) {
      final s = SheetLayout(sheetW, sheetH, margin, gap);
      s.tryPlace(p, gap, rotate: rotate);
      sheets.add(s);
    }
  }
  return NestResult(sheetW, sheetH, sheets, oversize);
}

// ---------------------------------------------------------------- pièces en croix

/// Placement qui tient compte de la forme : les pièces entrent dans les creux
/// des croix d'habillage. « En bas à gauche » avec positions de contact.
NestResult nestShapes(List<Piece> pieces, double sheetW, double sheetH,
    {double gap = 0.3, double margin = 0.5, bool rotate = true, bool sort = true}) {
  final x1 = sheetW - margin, y1 = sheetH - margin;
  final oversize = <Piece>[], ok = <Piece>[];
  for (final p in pieces) {
    final a = p.w <= x1 - margin + 1e-9 && p.h <= y1 - margin + 1e-9;
    final b = rotate && p.h <= x1 - margin + 1e-9 && p.w <= y1 - margin + 1e-9;
    (a || b ? ok : oversize).add(p);
  }
  if (sort) ok.sort((a, b) {
    final c = b.area.compareTo(a.area);
    return c != 0 ? c : a.label.compareTo(b.label);
  });
  final sheets = <SheetLayout>[];
  final taken = <List<List<double>>>[]; // rectangles occupés, par feuille

  Placed? find(Piece p, List<List<double>> occ) {
    Placed? best;
    var bestScore = double.infinity;
    for (final r in rotate && p.w != p.h ? const [false, true] : const [false]) {
      final w = r ? p.h : p.w, h = r ? p.w : p.h;
      if (w > x1 - margin + 1e-9 || h > y1 - margin + 1e-9) continue;
      final parts = Placed(p, 0, 0, r).parts;
      final xs = <double>{margin}, ys = <double>{margin};
      for (final o in occ) {
        for (final q in parts) {
          final x = o[0] + o[2] + gap - q[0], y = o[1] + o[3] + gap - q[1];
          if (x >= margin - 1e-9 && x + w <= x1 + 1e-9) xs.add((x * 1000).ceil() / 1000);
          if (y >= margin - 1e-9 && y + h <= y1 + 1e-9) ys.add((y * 1000).ceil() / 1000);
        }
      }
      final lx = xs.toList()..sort(), ly = ys.toList()..sort();
      for (final x in lx) {
        if ((x + w) * 1000 + margin >= bestScore) break;
        for (final y in ly) {
          final score = (x + w) * 1000 + y;
          if (score >= bestScore) break;
          if (x + w > x1 + 1e-6 || y + h > y1 + 1e-6) continue;
          var free = true;
          for (var i = 0; i < occ.length && free; i++) {
            final o = occ[i];
            for (final q in parts) {
              final qx = x + q[0], qy = y + q[1];
              if (qx < o[0] + o[2] + gap - 1e-6 &&
                  qx + q[2] + gap > o[0] + 1e-6 &&
                  qy < o[1] + o[3] + gap - 1e-6 &&
                  qy + q[3] + gap > o[1] + 1e-6) {
                free = false;
                break;
              }
            }
          }
          if (free) {
            bestScore = score;
            best = Placed(p, x, y, r);
            break;
          }
        }
      }
    }
    return best;
  }

  for (final p in ok) {
    Placed? at;
    var k = math.max(0, sheets.length - 3);
    for (; k < sheets.length; k++) {
      at = find(p, taken[k]);
      if (at != null) break;
    }
    if (at == null) {
      sheets.add(SheetLayout(sheetW, sheetH, margin, gap));
      taken.add([]);
      at = find(p, taken[k])!;
    }
    sheets[k].placed.add(at);
    taken[k].addAll(at.parts);
  }
  return NestResult(sheetW, sheetH, sheets, oversize);
}

/// Ordre « gros d'abord » légèrement brouillé (déterministe pour une graine donnée).
List<Piece> shuffledBySize(List<Piece> l, int seed) {
  final rnd = math.Random(seed);
  final noise = 0.15 + 0.12 * (seed % 5);
  final k = {for (final p in l.toSet()) p: 0.0};
  k.updateAll((p, _) => (seed.isEven ? math.max(p.w, p.h) * 20 : p.area) * (1 + (rnd.nextDouble() - 0.5) * 2 * noise));
  final idx = [for (var i = 0; i < l.length; i++) (k[l[i]]! * (seed % 3 == 0 ? 1 : 1 + (rnd.nextDouble() - 0.5) * noise), i)]
    ..sort((a, b) => b.$1 != a.$1 ? b.$1.compareTo(a.$1) : a.$2.compareTo(b.$2));
  return [for (final e in idx) l[e.$2]];
}

/// Meilleur des deux placements pour [qty] fois le jeu de pièces d'une boîte.
NestResult nestBoxes(List<Piece> perBox, int qty, double sheetW, double sheetH,
    {double gap = 0.3, double margin = 0.5, bool rotate = true}) {
  List<Piece> rep(int n) => [for (var i = 0; i < n; i++) ...perBox];
  var a = nest(rep(qty), sheetW, sheetH, gap: gap, margin: margin, rotate: rotate);
  // Plusieurs ordres de pose : on garde celui qui prend le moins de feuilles.
  for (var k = 0; k < (qty * perBox.length > 1500 ? 2 : 8) && a.sheetCount > 1; k++) {
    final r = nest(shuffledBySize(rep(qty), k), sheetW, sheetH, gap: gap, margin: margin, rotate: rotate, sort: false);
    if (r.sheetCount < a.sheetCount) a = r;
  }
  final shaped = perBox.where((p) => p.parts.isNotEmpty).length;
  if (shaped == 0) return a;
  // Par lots : au-delà, on répète le même placement (calcul rapide, plans identiques).
  final lot = math.max(1, 36 ~/ perBox.length);
  NestResult run(int n) => nestShapes(rep(n), sheetW, sheetH, gap: gap, margin: margin, rotate: rotate);
  final NestResult b;
  if (qty <= lot) {
    b = run(qty);
  } else {
    // Le lot le plus économe en feuilles par boîte.
    var size = lot;
    var one = run(lot);
    for (var n = lot - 1; n >= math.max(1, lot ~/ 2); n--) {
      final r = run(n);
      if (r.sheetCount * size < one.sheetCount * n) {
        size = n;
        one = r;
      }
    }
    final rest = qty % size;
    final last = rest == 0 ? null : run(rest);
    b = NestResult(sheetW, sheetH, [
      for (var i = 0; i < qty ~/ size; i++) ...one.sheets,
      if (last != null) ...last.sheets,
    ], [
      for (var i = 0; i < qty ~/ size; i++) ...one.oversize,
      if (last != null) ...last.oversize,
    ]);
  }
  return b.sheetCount < a.sheetCount ? b : a;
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
  // On cherche une boîte de plus avec d'autres ordres de pose.
  final shaped = perBox.any((q) => q.parts.isNotEmpty);
  while (sheets == 1 && lo < cap) {
    final n = lo + 1;
    final all = [for (var i = 0; i < n; i++) ...perBox];
    final tries = (4000 ~/ all.length).clamp(6, 120);
    NestResult? ok;
    for (var k = 0; k < tries && ok == null; k++) {
      final o = shuffledBySize(all, k);
      var r = nest(o, w, h, gap: gap, margin: margin, rotate: rotate, sort: false);
      if (r.sheetCount > 1 && shaped) {
        r = nestShapes(o, w, h, gap: gap, margin: margin, rotate: rotate, sort: false);
      }
      if (r.oversize.isEmpty && r.sheetCount == 1) ok = r;
    }
    if (ok == null) break;
    lo = n;
    best = ok;
  }
  return (n: lo, best: best);
}

/// Plan d'une commande : placement global, ou meilleure feuille répétée si elle en prend moins.
NestResult nestOrder(List<Piece> perBox, int qty, double sheetW, double sheetH,
    {double gap = 0.3, double margin = 0.5, bool rotate = true}) {
  final a = nestBoxes(perBox, qty, sheetW, sheetH, gap: gap, margin: margin, rotate: rotate);
  if (a.oversize.isNotEmpty || a.sheetCount <= 1) return a;
  final m = maxBoxes(perBox, sheetW, sheetH, gap: gap, margin: margin, rotate: rotate);
  if (m.best == null || (qty / m.n).ceil() >= a.sheetCount) return a;
  final rest = qty % m.n;
  return NestResult(sheetW, sheetH, [
    for (var i = 0; i < qty ~/ m.n; i++) ...m.best!.sheets,
    if (rest > 0) ...nestBoxes(perBox, rest, sheetW, sheetH, gap: gap, margin: margin, rotate: rotate).sheets,
  ], const []);
}
