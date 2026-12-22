import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'models.dart';
import 'theme.dart';

/// Petits dessins des systèmes d'ouverture et des calages.
enum Art { magnetic, lidBase, drawer, shoulder, suitcase, foamNone, foamSlots, foamRound, foamShape }

const Map<BoxModel, Art> modelArt = {
  BoxModel.magnetic: Art.magnetic,
  BoxModel.lidBase: Art.lidBase,
  BoxModel.drawer: Art.drawer,
  BoxModel.shoulder: Art.shoulder,
  BoxModel.suitcase: Art.suitcase,
};

class BoxArt extends StatelessWidget {
  final Art art;
  final double height;
  const BoxArt(this.art, {super.key, this.height = 84});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: Directionality(textDirection: TextDirection.ltr, child: CustomPaint(painter: _ArtPainter(art))),
        ),
      );
}

typedef _P = (double, double, double);

class _ArtPainter extends CustomPainter {
  final Art art;
  _ArtPainter(this.art);

  static const _top = Color(0xFFF0935A), _left = Color(0xFFB55A28), _right = Color(0xFFD26E33);
  static const _in = Color(0xFFEBDDCB), _inDark = Color(0xFFC9B8A2);

  late Canvas _c;
  late Offset _o;
  late double _k;

  Offset _iso(_P p) => _o + Offset((p.$1 - p.$2) * 0.866, (p.$1 + p.$2) * 0.5 - p.$3) * _k;

  void _face(List<_P> pts, Color color) {
    final path = Path()..addPolygon([for (final p in pts) _iso(p)], true);
    _c.drawPath(path, Paint()..color = color);
    _c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 1
          ..color = C.ink.withValues(alpha: 0.55));
  }

  /// Boîte pleine ou ouverte (x vers la droite-bas, y vers la gauche-bas).
  void _box(double x, double y, double z, double l, double w, double h, {bool open = false}) {
    final x1 = x + l, y1 = y + w, z1 = z + h;
    if (open) {
      _face([(x, y, z), (x1, y, z), (x1, y1, z), (x, y1, z)], _in);
      _face([(x, y, z), (x1, y, z), (x1, y, z1), (x, y, z1)], _inDark);
      _face([(x, y, z), (x, y1, z), (x, y1, z1), (x, y, z1)], _in);
    } else {
      _face([(x, y, z1), (x1, y, z1), (x1, y1, z1), (x, y1, z1)], _top);
    }
    _face([(x, y1, z), (x1, y1, z), (x1, y1, z1), (x, y1, z1)], _left);
    _face([(x1, y, z), (x1, y1, z), (x1, y1, z1), (x1, y, z1)], _right);
  }

  @override
  void paint(Canvas canvas, Size size) {
    _c = canvas;
    _k = math.min(size.height / 3.3, size.width / 4.2);
    _o = Offset(size.width / 2, size.height * 0.56);
    switch (art) {
      case Art.magnetic:
        _k *= .86;
        _o += Offset(0, size.height * .13);
        // couvercle ouvert vers l'arrière, puis la boîte
        _face([(-1, -.8, .55), (1, -.8, .55), (1, -1.35, 1.75), (-1, -1.35, 1.75)], _in);
        _face([(-1, -1.35, 1.75), (1, -1.35, 1.75), (1, -.95, 1.95), (-1, -.95, 1.95)], _top);
        _box(-1, -.8, -.45, 2, 1.6, 1, open: true);
      case Art.lidBase:
        _box(-1, -.8, -.75, 2, 1.6, .9, open: true);
        _box(-1.06, -.86, .75, 2.12, 1.72, .5);
      case Art.drawer:
        _box(-.9, -1.5, -.4, 1.8, 1.7, .8);
        _box(-.8, .2, -.4, 1.6, 1.0, .7, open: true);
        _c.drawCircle(_iso((0, 1.2, -.05)), _k * .1, Paint()..color = _in);
      case Art.shoulder:
        _box(-1, -.8, -.85, 2, 1.6, .7);
        _box(-.88, -.68, -.15, 1.76, 1.36, .35, open: true);
        _box(-1, -.8, .95, 2, 1.6, .5);
      case Art.suitcase:
        _box(-1.1, -.35, -.75, 2.2, .7, 1.7);
        final p = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _k * .1
          ..color = _in;
        final a = _iso((-.35, 0, .95)), b = _iso((.35, 0, .95)), up = Offset(0, -_k * .3);
        _c.drawPath(Path()..addPolygon([a, a + up, b + up, b], false), p);
        final j = Paint()
          ..strokeWidth = 1.4
          ..color = C.ink;
        _c.drawLine(_iso((-1.1, 0, .95)), _iso((1.1, 0, .95)), j);
        _c.drawLine(_iso((1.1, 0, .95)), _iso((1.1, 0, -.75)), j);
      case Art.foamNone || Art.foamSlots || Art.foamRound || Art.foamShape:
        _foam(size);
    }
  }

  void _foam(Size size) {
    final h = size.height * .82, w = math.min(h * 1.35, size.width * .9);
    final r = Rect.fromCenter(center: size.center(Offset.zero), width: w, height: h);
    _c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(6)), Paint()..color = _right);
    final f = r.deflate(5);
    _c.drawRect(f, Paint()..color = art == Art.foamNone ? _in : const Color(0xFF4A5059));
    final hole = Paint()..color = C.ink;
    if (art == Art.foamSlots) {
      final cw = f.width / 2;
      for (var i = 0; i < 2; i++) {
        _c.drawRect(Rect.fromLTWH(f.left + cw * i + 6, f.top + 8, cw - 12, f.height - 16), hole);
      }
    } else if (art == Art.foamRound) {
      for (var i = 0; i < 6; i++) {
        _c.drawCircle(Offset(f.left + f.width * (i % 3 + .5) / 3, f.top + f.height * (i ~/ 3 + .5) / 2),
            f.height * .17, hole);
      }
    } else if (art == Art.foamShape) {
      _c.drawOval(Rect.fromCenter(center: f.center + Offset(0, f.height * .12), width: f.width * .4, height: f.height * .56), hole);
      _c.drawRect(Rect.fromCenter(center: f.center - Offset(0, f.height * .28), width: f.width * .14, height: f.height * .24), hole);
    }
  }

  @override
  bool shouldRepaint(covariant _ArtPainter old) => old.art != art;
}
