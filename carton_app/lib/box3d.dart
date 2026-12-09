import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'models.dart';

/// Petit moteur 3D maison (sans dépendance) : faces planes, tri par
/// profondeur, ombrage simple, logo et calage dessinés sur les faces.

class V3 {
  final double x, y, z;
  const V3(this.x, this.y, this.z);
  V3 operator +(V3 o) => V3(x + o.x, y + o.y, z + o.z);
  V3 operator -(V3 o) => V3(x - o.x, y - o.y, z - o.z);
  V3 operator *(double s) => V3(x * s, y * s, z * s);
  V3 cross(V3 o) => V3(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);
  double dot(V3 o) => x * o.x + y * o.y + z * o.z;
  double get len => math.sqrt(dot(this));
}

enum DecalShape { rect, bottle }

/// Motif dessiné sur une face (coordonnées 0..1, origine en haut à gauche).
class Decal {
  final double u0, v0, u1, v1;
  final Color color;
  final DecalShape shape;
  const Decal(this.u0, this.v0, this.u1, this.v1, this.color,
      [this.shape = DecalShape.rect]);
}

class Face3 {
  /// Coins : haut-gauche, haut-droit, bas-droit, bas-gauche (vus de l'extérieur).
  final List<V3> p;
  final Color outer;
  final Color inner;
  final String? label;
  final Color labelColor;
  final List<Decal> decals;

  Face3(this.p, this.outer, this.inner,
      {this.label, this.labelColor = Colors.white, this.decals = const []});

  /// o = coin bas-gauche ; right × up = normale extérieure.
  factory Face3.of(V3 o, V3 right, V3 up, Color outer, Color inner,
          {String? label, Color labelColor = Colors.white, List<Decal> decals = const []}) =>
      Face3([o + up, o + right + up, o + right, o], outer, inner,
          label: label, labelColor: labelColor, decals: decals);

  Face3 map(V3 Function(V3) f) => Face3(p.map(f).toList(), outer, inner,
      label: label, labelColor: labelColor, decals: decals);
}

V3 rotX(V3 p, V3 c, double a) {
  final dy = p.y - c.y, dz = p.z - c.z;
  final ca = math.cos(a), sa = math.sin(a);
  return V3(p.x, c.y + dy * ca + dz * sa, c.z - dy * sa + dz * ca);
}

V3 rotY(V3 p, V3 c, double a) {
  final dx = p.x - c.x, dz = p.z - c.z;
  final ca = math.cos(a), sa = math.sin(a);
  return V3(c.x + dx * ca + dz * sa, p.y, c.z - dx * sa + dz * ca);
}

/// Pavé [a, b] ; chaque face peut être omise (boîte ouverte).
List<Face3> boxFaces(V3 a, V3 b, Color outer, Color inner,
    {bool top = true,
    bool bottom = true,
    bool front = true,
    bool back = true,
    bool left = true,
    bool right = true,
    String? topLabel,
    String? frontLabel,
    Color labelColor = Colors.white}) {
  final dx = b.x - a.x, dy = b.y - a.y, dz = b.z - a.z;
  final f = <Face3>[];
  if (bottom) {
    f.add(Face3.of(V3(a.x, a.y, a.z), V3(dx, 0, 0), V3(0, 0, dz), outer, inner));
  }
  if (top) {
    f.add(Face3.of(V3(a.x, b.y, b.z), V3(dx, 0, 0), V3(0, 0, -dz), outer, inner,
        label: topLabel, labelColor: labelColor));
  }
  if (front) {
    f.add(Face3.of(V3(a.x, a.y, b.z), V3(dx, 0, 0), V3(0, dy, 0), outer, inner,
        label: frontLabel, labelColor: labelColor));
  }
  if (back) {
    f.add(Face3.of(V3(b.x, a.y, a.z), V3(-dx, 0, 0), V3(0, dy, 0), outer, inner));
  }
  if (right) {
    f.add(Face3.of(V3(b.x, a.y, b.z), V3(0, 0, -dz), V3(0, dy, 0), outer, inner));
  }
  if (left) {
    f.add(Face3.of(V3(a.x, a.y, a.z), V3(0, 0, dz), V3(0, dy, 0), outer, inner));
  }
  return f;
}

Color foilColor(Finish f) => switch (f) {
      Finish.goldFoil => const Color(0xFFD4AF37),
      Finish.silverFoil => const Color(0xFFC9CCD1),
      Finish.whitePrint => const Color(0xFFF5F5F5),
      Finish.none => Colors.transparent,
    };

const _foamColor = Color(0xFF3A3A3A);
const _foamHole = Color(0xFF1B1B1B);
const _plastic = Color(0xFF9EA3A8);
const _rubber = Color(0xFF202020);

List<Decal> foamDecals(BoxSpec s) {
  switch (s.foamCut) {
    case FoamCut.none:
      return const [];
    case FoamCut.complex:
      return const [Decal(0.28, 0.12, 0.72, 0.88, _foamHole, DecalShape.bottle)];
    case FoamCut.simple:
    case FoamCut.medium:
      final nx = s.slotsX.clamp(1, 12), ny = s.slotsY.clamp(1, 12);
      const m = 0.08, g = 0.05;
      final cw = (1 - 2 * m - g * (nx - 1)) / nx;
      final ch = (1 - 2 * m - g * (ny - 1)) / ny;
      return [
        for (var i = 0; i < nx; i++)
          for (var j = 0; j < ny; j++)
            Decal(m + i * (cw + g), m + j * (ch + g), m + i * (cw + g) + cw,
                m + j * (ch + g) + ch, _foamHole),
      ];
  }
}

/// Construit la scène de la boîte ; open = 0 (fermée) … 1 (ouverte).
List<Face3> buildScene(BoxSpec s, double open) {
  final cover = Color(s.coverColor);
  final lining = s.lining ? Color(s.liningColor) : const Color(0xFF8C8C8C);
  final logo = s.finish == Finish.none || s.logo.trim().isEmpty ? null : s.logo.trim();
  final lc = foilColor(s.finish);
  final l = s.l, w = s.w, h = s.h;
  final faces = <Face3>[];

  Face3 foamTop(double y, double x0, double x1, double z0, double z1) =>
      Face3.of(V3(x0, y, z1), V3(x1 - x0, 0, 0), V3(0, 0, -(z1 - z0)),
          _foamColor, _foamColor, decals: foamDecals(s));

  switch (s.model) {
    case BoxModel.magnetic:
      final x0 = -l / 2, x1 = l / 2, z0 = -w / 2, z1 = w / 2;
      faces.addAll(boxFaces(V3(x0, 0, z0), V3(x1, h, z1), cover, lining, top: false));
      if (s.foamCut != FoamCut.none) {
        faces.add(foamTop(math.min(s.foamThk, h * 0.9), x0, x1, z0, z1));
      }
      const e = 0.35;
      final cx0 = x0 - e, lcw = l + 2 * e, zb = z0 - e, wc = w + 2 * e, ht = h + e;
      faces.add(Face3.of(V3(x1 + e, 0, zb), V3(-lcw, 0, 0), V3(0, ht, 0), cover, cover));
      final hinge = V3(0, ht, zb);
      final phi = open * 1.85;
      final lid = <Face3>[
        Face3.of(V3(cx0, ht, zb + wc), V3(lcw, 0, 0), V3(0, 0, -wc), cover, lining,
            label: logo, labelColor: lc),
        Face3.of(V3(cx0, 0, zb + wc), V3(lcw, 0, 0), V3(0, ht, 0), cover, lining),
      ];
      faces.addAll(lid.map((f) => f.map((p) => rotX(p, hinge, phi))));
    case BoxModel.lidBase:
      final x0 = -l / 2, x1 = l / 2, z0 = -w / 2, z1 = w / 2;
      faces.addAll(boxFaces(V3(x0, 0, z0), V3(x1, h, z1), cover, lining, top: false));
      if (s.foamCut != FoamCut.none) {
        faces.add(foamTop(math.min(s.foamThk, h * 0.9), x0, x1, z0, z1));
      }
      if (s.clasps > 0) {
        for (final sx in [-1.0, 1.0]) {
          final xw = sx * (l / 2);
          faces.addAll(boxFaces(V3(sx < 0 ? xw - 1.2 : xw, h * 0.55, -1.5),
              V3(sx < 0 ? xw : xw + 1.2, h * 0.95, 1.5), _plastic, _plastic));
        }
      }
      const g = 0.3;
      final hl = s.lidH.clamp(0.5, h + 0.3);
      final lift = open * (h * 0.9 + hl);
      final tilt = open * 0.35;
      final pivot = V3(0, h + g, z1 + g);
      final lidFaces = boxFaces(
          V3(x0 - g, h + g - hl, z0 - g), V3(x1 + g, h + g, z1 + g), cover, lining,
          bottom: false, topLabel: logo, labelColor: lc);
      faces.addAll(lidFaces.map((f) => f.map((p) {
            final r = rotX(p, pivot, tilt);
            return V3(r.x, r.y + lift, r.z);
          })));
    case BoxModel.suitcase:
      final x0 = -l / 2, x1 = l / 2, z0 = -w / 2, z1 = w / 2;
      // Moitié arrière (ouverte vers l'avant).
      faces.addAll(boxFaces(V3(x0, 0, z0), V3(x1, h, 0), cover, lining, front: false));
      if (s.foamCut != FoamCut.none) {
        final zf = z0 + math.min(s.foamThk, w * 0.45);
        faces.add(Face3.of(V3(x0, 0, zf), V3(l, 0, 0), V3(0, h, 0), _foamColor,
            _foamColor, decals: foamDecals(s)));
      }
      final back = <Face3>[];
      final front = <Face3>[
        ...boxFaces(V3(x0, 0, 0), V3(x1, h, z1), cover, lining,
            back: false, frontLabel: logo, labelColor: lc),
      ];
      // Roues : deux par moitié.
      for (var i = 0; i < s.wheels.clamp(0, 8); i++) {
        final onFront = i.isOdd;
        final xx = (i ~/ 2).isEven ? x0 + 1 : x1 - 4;
        final za = onFront ? z1 - 3.5 : z0 + 0.5;
        (onFront ? front : back)
            .addAll(boxFaces(V3(xx, -2.5, za), V3(xx + 3, 0, za + 3), _rubber, _rubber));
      }
      // Charnières côté gauche, fermoirs côté droit.
      for (var i = 0; i < s.hinges.clamp(0, 6); i++) {
        final y = h * (0.15 + 0.7 * (s.hinges == 1 ? 0.5 : i / (s.hinges - 1)));
        back.addAll(boxFaces(V3(x0 - 0.4, y - 2, -3), V3(x0, y + 2, 3), _plastic, _plastic));
      }
      for (var i = 0; i < s.clasps.clamp(0, 6); i++) {
        final y = h * (0.3 + 0.4 * (s.clasps == 1 ? 0.5 : i / (s.clasps - 1)));
        front.addAll(boxFaces(V3(x1, y - 1.5, 0), V3(x1 + 1.2, y + 1.5, 3), _plastic, _plastic));
      }
      for (var i = 0; i < s.handles.clamp(0, 2); i++) {
        back.addAll(boxFaces(V3(-l * 0.18, h, z0 + w * 0.15), V3(l * 0.18, h + 3, z0 + w * 0.35),
            _rubber, _rubber));
      }
      faces.addAll(back);
      final hinge = V3(x0, 0, 0);
      final theta = -open * 1.75;
      faces.addAll(front.map((f) => f.map((p) => rotY(p, hinge, theta))));
  }

  // Centrer verticalement.
  final dy = -h / 2;
  return faces.map((f) => f.map((p) => V3(p.x, p.y + dy, p.z))).toList();
}

double sceneExtent(BoxSpec s) => math.max(s.l, math.max(s.w, s.h)) * 1.9;

class _Item {
  final Face3 face;
  final List<V3> vp;
  final double depth;
  _Item(this.face, this.vp, this.depth);
}

class BoxPainter extends CustomPainter {
  final List<Face3> faces;
  final double yaw, pitch, zoom, extent;
  BoxPainter(this.faces, this.yaw, this.pitch, this.zoom, this.extent);

  @override
  void paint(Canvas canvas, Size size) {
    final sc = math.min(size.width, size.height) / extent * zoom;
    final cx = size.width / 2, cy = size.height / 2;
    final d = extent * 2.4;
    final cyw = math.cos(yaw), syw = math.sin(yaw);
    final cp = math.cos(pitch), sp = math.sin(pitch);

    V3 view(V3 v) {
      final x1 = v.x * cyw + v.z * syw;
      final z1 = -v.x * syw + v.z * cyw;
      return V3(x1, v.y * cp - z1 * sp, v.y * sp + z1 * cp);
    }

    Offset proj(V3 v) {
      final f = d / math.max(d - v.z, 1e-3);
      return Offset(cx + v.x * sc * f, cy - v.y * sc * f);
    }

    final items = <_Item>[];
    for (final f in faces) {
      final vp = f.p.map(view).toList();
      final depth = vp.fold<double>(0, (a, v) => a + v.z) / vp.length;
      items.add(_Item(f, vp, depth));
    }
    items.sort((a, b) => a.depth.compareTo(b.depth));

    const lraw = V3(0.35, 0.75, 0.55);
    final light = lraw * (1 / lraw.len);
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = Colors.black.withValues(alpha: 0.22);

    for (final it in items) {
      final vp = it.vp;
      var n = (vp[1] - vp[0]).cross(vp[0] - vp[3]);
      if (n.len < 1e-9) continue;
      n = n * (1 / n.len);
      final c = (vp[0] + vp[1] + vp[2] + vp[3]) * 0.25;
      final facing = n.dot(V3(0, 0, d) - c) > 0;
      final nn = facing ? n : n * -1;
      final k = 0.52 + 0.48 * math.max(0.0, nn.dot(light));
      final base = facing ? it.face.outer : it.face.inner;
      final pts = vp.map(proj).toList();
      final path = Path()..addPolygon(pts, true);
      canvas.drawPath(path, Paint()..color = _shade(base, k));
      canvas.drawPath(path, edge);

      if (facing && (it.face.decals.isNotEmpty || it.face.label != null)) {
        _drawOnFace(canvas, it.face, pts, k);
      }
    }
  }

  void _drawOnFace(Canvas canvas, Face3 f, List<Offset> q, double k) {
    final lw = (f.p[1] - f.p[0]).len, lh = (f.p[0] - f.p[3]).len;
    if (lw <= 0 || lh <= 0) return;
    final m = _homography(q);
    if (m == null) return;
    m.multiply(Matrix4.diagonal3Values(1 / lw, 1 / lh, 1));
    canvas.save();
    canvas.transform(m.storage);
    for (final dc in f.decals) {
      final r = Rect.fromLTRB(dc.u0 * lw, dc.v0 * lh, dc.u1 * lw, dc.v1 * lh);
      final p = Paint()..color = _shade(dc.color, k);
      if (dc.shape == DecalShape.rect) {
        canvas.drawRRect(
            RRect.fromRectAndRadius(r, Radius.circular(math.min(r.width, r.height) * 0.18)), p);
      } else {
        // Silhouette de flacon : corps arrondi + col + bouchon.
        final body = Rect.fromLTRB(r.left, r.top + r.height * 0.32, r.right, r.bottom);
        final neck = Rect.fromLTRB(r.left + r.width * 0.36, r.top + r.height * 0.12,
            r.right - r.width * 0.36, r.top + r.height * 0.4);
        final cap = Rect.fromLTRB(r.left + r.width * 0.26, r.top,
            r.right - r.width * 0.26, r.top + r.height * 0.14);
        canvas.drawRRect(RRect.fromRectAndRadius(body, Radius.circular(body.width * 0.35)), p);
        canvas.drawRect(neck, p);
        canvas.drawRRect(RRect.fromRectAndRadius(cap, Radius.circular(cap.height * 0.3)), p);
      }
    }
    final label = f.label;
    if (label != null) {
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
              color: f.labelColor, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.5),
        ),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
      )..layout();
      final scale = math.min(lw * 0.7 / tp.width, lh * 0.22 / tp.height);
      canvas.translate(lw / 2, lh / 2);
      canvas.scale(scale);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    }
    canvas.restore();
  }

  /// Homographie carré unité → quadrilatère (TL, TR, BR, BL).
  Matrix4? _homography(List<Offset> q) {
    final x0 = q[0].dx, y0 = q[0].dy, x1 = q[1].dx, y1 = q[1].dy;
    final x2 = q[2].dx, y2 = q[2].dy, x3 = q[3].dx, y3 = q[3].dy;
    final dx1 = x1 - x2, dx2 = x3 - x2, dx3 = x0 - x1 + x2 - x3;
    final dy1 = y1 - y2, dy2 = y3 - y2, dy3 = y0 - y1 + y2 - y3;
    double a, b, c, dd, e, f, g, h;
    if (dx3.abs() < 1e-9 && dy3.abs() < 1e-9) {
      a = x1 - x0; b = x2 - x1; c = x0;
      dd = y1 - y0; e = y2 - y1; f = y0;
      g = 0; h = 0;
    } else {
      final det = dx1 * dy2 - dx2 * dy1;
      if (det.abs() < 1e-12) return null;
      g = (dx3 * dy2 - dx2 * dy3) / det;
      h = (dx1 * dy3 - dx3 * dy1) / det;
      a = x1 - x0 + g * x1; b = x3 - x0 + h * x3; c = x0;
      dd = y1 - y0 + g * y1; e = y3 - y0 + h * y3; f = y0;
    }
    return Matrix4(a, dd, 0, g, b, e, 0, h, 0, 0, 1, 0, c, f, 0, 1);
  }

  static Color _shade(Color c, double k) {
    int ch(double v) => (v * 255 * k).round().clamp(0, 255);
    return Color.fromARGB((c.a * 255).round(), ch(c.r), ch(c.g), ch(c.b));
  }

  @override
  bool shouldRepaint(covariant BoxPainter old) => true;
}

/// Vue 3D : 1 doigt pour tourner, 2 doigts pour zoomer.
class Box3DView extends StatefulWidget {
  final BoxSpec spec;
  final double open;
  const Box3DView({super.key, required this.spec, required this.open});

  @override
  State<Box3DView> createState() => _Box3DViewState();
}

class _Box3DViewState extends State<Box3DView> {
  double yaw = -0.65, pitch = 0.5, zoom = 1.0, _z0 = 1.0;

  @override
  Widget build(BuildContext context) {
    final faces = buildScene(widget.spec, widget.open);
    return GestureDetector(
      onScaleStart: (_) => _z0 = zoom,
      onScaleUpdate: (d) => setState(() {
        if (d.pointerCount == 1) {
          yaw += d.focalPointDelta.dx * 0.01;
          pitch = (pitch + d.focalPointDelta.dy * 0.01).clamp(-0.3, 1.45);
        } else {
          zoom = (_z0 * d.scale).clamp(0.4, 3.0);
        }
      }),
      onDoubleTap: () => setState(() {
        yaw = -0.65;
        pitch = 0.5;
        zoom = 1.0;
      }),
      child: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            colors: [Color(0xFFF4F1EC), Color(0xFFCFCAC2)],
            radius: 1.1,
          ),
        ),
        child: CustomPaint(
          painter: BoxPainter(faces, yaw, pitch, zoom, sceneExtent(widget.spec)),
          size: Size.infinite,
        ),
      ),
    );
  }
}
