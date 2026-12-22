import 'dart:math' as math;
import 'dart:typed_data';

import 'models.dart';
import 'pricing.dart';
import 'production.dart';

/// « خبير العلب » : règles de métier, sans réseau ni API.
/// Photos → couleurs et proportions ; mesures + réponses → fiche complète.

enum ProductWeight { light, medium, heavy }

const Map<ProductWeight, String> weightAr = {
  ProductWeight.light: 'خفيف (أقل من نصف كيلو)',
  ProductWeight.medium: 'متوسط (نصف كيلو إلى 2 كيلو)',
  ProductWeight.heavy: 'ثقيل (أكثر من 2 كيلو)',
};

class ExpertInput {
  BoxModel? model;
  double l = 0, w = 0, h = 0;
  bool outer = true; // mesures prises de l'extérieur
  int qty = 100;
  ProductWeight weight = ProductWeight.light;
  bool magnet = true;
  bool partialLid = true;
  bool ribbon = true;
  int hinges = 2, clasps = 2, wheels = 0, handles = 1;
  FoamCut foam = FoamCut.none;
  int slotsX = 2, slotsY = 1;
  String coverKey = 'cover_paper';
  int coverColor = 0xFF111111;
  bool lining = true;
  int liningColor = 0xFFF5F5F0;
  Finish finish = Finish.none;
  String logo = '';
}

class Reason {
  final String what;
  final String why;
  const Reason(this.what, this.why);
}

class ExpertResult {
  final BoxSpec spec;
  final List<Reason> reasons;
  final List<String> warnings;
  const ExpertResult(this.spec, this.reasons, this.warnings);
}

/// Épaisseur de carton d'après la plus grande face et le poids du produit.
String boardFor(double maxSide, ProductWeight w) {
  var level = maxSide <= 20 ? 0 : maxSide <= 35 ? 1 : 2;
  if (w == ProductWeight.medium && level < 1 && maxSide > 12) level = 1;
  if (w == ProductWeight.heavy) level = maxSide <= 12 ? 1 : 2;
  return const ['board_2', 'board_2_5', 'board_3'][level];
}

/// Mesures intérieures à partir de l'extérieur de la boîte fermée.
({double l, double w, double h}) innerFromOuter(BoxModel m, double l, double w, double h, double t, double slip) {
  final (dl, dw, dh) = switch (m) {
    BoxModel.magnetic => (2 * t + 0.6, 4 * t + 0.35, 3 * t + 0.35),
    BoxModel.lidBase => (4 * t + slip - 0.1, 4 * t + slip - 0.1, 2 * t),
    BoxModel.suitcase => (2 * t, 2 * t, 2 * t),
    BoxModel.drawer => (4 * t + slip, 3 * t + 0.1, 3 * t + slip - 0.1),
    BoxModel.shoulder => (4 * t + slip - 0.1, 4 * t + slip - 0.1, 3 * t + 0.1),
  };
  double r(double v) => math.max(1, (v * 10).roundToDouble() / 10);
  return (l: r(l - dl), w: r(w - dw), h: r(h - dh));
}

double _half(double v) => (v * 2).roundToDouble() / 2;

ExpertResult analyzeBox(ExpertInput i, Prices p) {
  final m = i.model ?? BoxModel.lidBase;
  final why = <Reason>[];
  final warn = <String>[];
  final s = BoxSpec(model: m, l: i.l, w: i.w, h: i.h, lidH: 3, qty: i.qty);

  // Habillage
  s
    ..coverKey = i.coverKey
    ..coverColor = i.coverColor
    ..lining = i.lining
    ..liningColor = i.liningColor;

  // Carton
  final side = [i.l, i.w, i.h].reduce(math.max);
  s.boardKey = boardFor(side, i.weight);
  final b = boardOf(s.boardKey);
  why.add(Reason(b.ar, 'أكبر ضلع ${fmtNum(side)} سم والمنتج ${weightAr[i.weight]!.split(' ').first}: هذا السمك يمنع الانحناء بدون وزن زائد.'));

  // Mesures
  if (i.outer) {
    final n = innerFromOuter(m, i.l, i.w, i.h, b.thickness, slip(s));
    s
      ..l = n.l
      ..w = n.w
      ..h = n.h;
    why.add(Reason('المقاس الداخلي ${fmtNum(s.l)}×${fmtNum(s.w)}×${fmtNum(s.h)} سم',
        'قست من الخارج، فأنقصت سمك الكرتون وفراغات التركيب. تأكد أن المنتج يدخل في هذا المقاس.'));
  }

  // Fonctionnement propre au modèle
  switch (m) {
    case BoxModel.magnetic:
      s.magnets = !i.magnet ? 0 : s.l <= 15 ? 1 : s.l <= 30 ? 2 : 3;
      final c = caseDims(s);
      why.add(Reason('غلاف خارجي من 4 ألواح: قاعدة، ظهر، غطاء، لسان',
          'العلبة تفتح مثل الكتاب، فالغلاف قطعة ورق واحدة، وبين الألواح ${fmtNum(c.g * 10)} مم ليثني الورق دون أن يتمزق.'));
      if (i.magnet) {
        why.add(Reason('${s.magnets} زوج مغناطيس', 'حسب طول الغطاء (${fmtNum(s.l)} سم): واحد حتى 15 سم، اثنان حتى 30، ثلاثة فوق ذلك. تأكد من اتجاه القطبين قبل اللصق.'));
      }
    case BoxModel.lidBase:
      s.lidH = i.partialLid ? _half((s.h * 0.4).clamp(1.5, math.max(1.5, s.h)).toDouble()) : s.h;
      s.clasps = i.clasps;
      why.add(Reason('غطاء أكبر من القاعدة بـ ${fmtNum((slip(s) - 0.1) * 10)} مم',
          'هذا مكان الورق المطوي على الجهتين. أقل منه يعلق الغطاء، وأكثر منه يتحرك.'));
      why.add(Reason('ارتفاع الغطاء ${fmtNum(s.lidH)} سم', i.partialLid ? 'غطاء جزئي: حوالي 40% من الارتفاع يكفي ليمسك جيداً ويسهل فتحه.' : 'غطاء كامل يغطي القاعدة حتى الأسفل.'));
    case BoxModel.drawer:
      s.ribbon = i.ribbon ? 1 : 0;
      why.add(Reason('غلاف منزلق بفراغ ${fmtNum(slip(s) * 10)} مم في العرض', 'الدرج مغلف بالورق من الجهتين، وهذا الفراغ يتركه ينزلق دون أن يسقط وحده.'));
      why.add(const Reason('الغلاف علبة عميقة مغلقة من الخلف', 'نصنعه واقفاً على ظهره مثل أي علبة، ثم نضعه على جنبه وندخل الدرج.'));
    case BoxModel.shoulder:
      s.lidH = _half((s.h * 0.45).clamp(1.5, math.max(1.5, s.h - 1)).toDouble());
      final tr = traysFor(s);
      final t = b.thickness;
      why.add(Reason('رقبة داخلية تبرز ${fmtNum((tr[1].h + t - tr[0].h) * 10)} مم', 'القاعدة والغطاء بنفس المقاس، والرقبة تمسك الغطاء فتلتقي الحافتان تماماً.'));
    case BoxModel.suitcase:
      s
        ..hinges = i.hinges
        ..clasps = i.clasps
        ..wheels = i.wheels
        ..handles = i.handles;
      why.add(const Reason('نصفان متساويان', 'العمق مقسوم على اثنين: كل نصف علبة مفتوحة، والمفصلات تجمعهما على الجانب.'));
  }

  // Angles
  if (i.qty >= 300) {
    s.cornerMethod = CornerMethod.machine;
    why.add(Reason('الزوايا بالآلة', '${i.qty} علبة: الآلة أسرع وتعطي زوايا متساوية.'));
  } else if (i.weight == ProductWeight.light && side <= 12) {
    s.cornerMethod = CornerMethod.glue;
    why.add(const Reason('الزوايا بالغراء', 'علبة صغيرة ومنتج خفيف: الغراء يكفي.'));
  } else {
    s.cornerMethod = CornerMethod.tape;
    why.add(const Reason('الزوايا بالشريط اللاصق', 'يقوي الزاوية ويمنع انفتاحها تحت الورق.'));
  }

  // Mousse
  s.foamCut = i.foam;
  if (i.foam != FoamCut.none) {
    s
      ..foamThk = _half((s.h * 0.35).clamp(1.0, 5.0).toDouble())
      ..slotsX = i.slotsX
      ..slotsY = i.slotsY;
    why.add(Reason('إسفنج ${fmtNum(s.foamThk)} سم', 'حوالي ثلث الارتفاع: يمسك المنتج ويترك فراغاً تحت الغطاء.'));
  }

  // Marquage
  s
    ..finish = i.finish
    ..logo = i.logo.trim().isEmpty ? 'LOGO' : i.logo.trim();
  if (i.finish != Finish.none) {
    final fabric = i.coverKey == 'cover_velvet' || i.coverKey == 'cover_leather';
    s.foilWhen = fabric ? FoilWhen.after : FoilWhen.before;
    why.add(Reason('الشعار ${foilWhenAr[s.foilWhen]}',
        fabric ? 'القماش والجلد يتحركان أثناء الشد، فالطباعة بعد التغليف تضمن أن الشعار في الوسط.' : 'الورقة مسطحة والضغط متساوٍ، فالنتيجة أنظف.'));
    if (i.coverKey == 'cover_velvet' || i.coverKey == 'cover_texture') {
      warn.add('الطباعة على ${coverOf(i.coverKey).ar}: جرّب الحرارة والضغط على قصاصة أولاً.');
    }
  }

  // Contrôles
  final bw = p['sheet_board_w'], bh = p['sheet_board_h'], mg = 2 * p['sheet_margin'];
  final cw = p['sheet_cover_w'], ch = p['sheet_cover_h'];
  bool fits(double a, double c, double sw, double sh) =>
      (a <= sw - mg && c <= sh - mg) || (c <= sw - mg && a <= sh - mg);
  for (final x in panelsFor(s)) {
    if (!fits(x.w, x.h, bw, bh)) {
      warn.add('«${x.name}» (${fmtNum(x.w)}×${fmtNum(x.h)} سم) أكبر من ورقة الكرتون. استعمل ورقة أكبر أو غيّر مقاسها في الإعدادات.');
      break;
    }
  }
  for (final x in patternsFor(s)) {
    if (!fits(x.w, x.h, cw, ch)) {
      warn.add('«${x.name}» (${fmtNum(x.w)}×${fmtNum(x.h)} سم) أكبر من ورقة التغليف. تحتاج ورقة أكبر أو تغليفاً من قطعتين.');
      break;
    }
  }
  if (m == BoxModel.drawer) {
    final pt = patternsFor(s).last;
    warn.add('ورق الغلاف محسوب قطعة واحدة (${fmtNum(pt.w)}×${fmtNum(pt.h)} سم). إذا غلّفته بشريط حول الجوانب وقطعة منفصلة للخلف، تستهلك أوراقاً أقل من العدد المكتوب.');
  }
  if (m == BoxModel.drawer && i.coverKey == 'cover_velvet') {
    warn.add('المخمل يحتك داخل الغلاف. الأفضل: مخمل للغلاف وورق للدرج، أو اصنع نموذجاً أولاً.');
  }
  if (m == BoxModel.magnetic && i.weight == ProductWeight.heavy) {
    warn.add('منتج ثقيل: لا يُحمل من الغطاء. ألصق القاعدة على الغلاف بكامل مساحتها.');
  }
  if (s.h < 2) warn.add('الارتفاع الداخلي ${fmtNum(s.h)} سم صغير جداً: ثني الورق 1.5 سم للداخل سيصل إلى القاع.');
  if (i.qty > 1) warn.add('اصنع علبة واحدة كاملة وجرّبها قبل قص ${i.qty} علبة.');
  return ExpertResult(s, why, warn);
}

// ------------------------------------------------------------------ besoins

class Need {
  final String name;
  final String perBox;
  final String total;
  final double missing; // 0 = suffisant ou non suivi en stock
  final String unit;
  const Need(this.name, this.perBox, this.total, {this.missing = 0, this.unit = ''});
}

String _m2(double v) => '${v < 0.1 ? v.toStringAsFixed(3) : v.toStringAsFixed(2)} م²';

List<Need> needsFor(BoxSpec s, List<CutPlan> plans, Prices p, Map<String, double> stock) {
  final q = computeQuote(s, p);
  final need = stockNeeds(s, s.qty, plans);
  final area = <String, double>{
    s.boardKey: q.boardM2,
    s.coverKey: q.coverM2,
    'lining_paper': q.liningM2,
    'foam_m2': q.foamM2,
  };
  final per = <String, int>{
    'magnet_pair': s.magnets,
    'hinge': s.hinges,
    'wheel': s.wheels,
    'clasp': s.clasps,
    'handle': s.handles,
    'ribbon': s.ribbon,
  };
  final out = <Need>[];
  need.forEach((k, v) {
    final it = stockItems[k];
    final unit = it?.$2 ?? '';
    final have = math.max(0.0, stock[k] ?? 0);
    out.add(Need(it?.$1 ?? k, area[k] != null ? _m2(area[k]!) : '${per[k] ?? 0} $unit', '${fmtNum(v)} $unit',
        missing: math.max(0, v - have), unit: unit));
  });
  final glue = (q.coverM2 + q.liningM2) * p['glue_gsm'];
  out.add(Need('الغراء', '${glue.round()} غ', '${(glue * s.qty / 1000).toStringAsFixed(1)} كغ'));
  if (s.cornerMethod != CornerMethod.glue) {
    final t = boardOf(s.boardKey).thickness;
    final tape = traysFor(s).fold<double>(0, (a, x) => a + 4 * (x.h + t)) / 100;
    out.add(Need('شريط الزوايا', '${tape.toStringAsFixed(2)} م', '${(tape * s.qty).toStringAsFixed(0)} م'));
  }
  return out;
}

// ------------------------------------------------------------------ méthode

List<Reason> makingGuide(BoxSpec s) {
  final t = boardOf(s.boardKey).thickness;
  final trays = traysFor(s);
  final names = trays.length > 1 ? trays.map((e) => e.name).join('، ') : 'العلبة';
  final c = caseDims(s);
  final foil = Reason('اطبع الشعار', '${finishAr[s.finish]}، ${foilWhenAr[s.foilWhen]}.');
  final pieces = panelsFor(s).map((x) => '${x.name} ${fmtNum(x.w)}×${fmtNum(x.h)}${x.n > 1 ? ' (× ${x.n})' : ''}').join('، ');
  return [
    Reason('قص الكرتون بالليزر', '$pieces سم.'),
    Reason('قص ورق التغليف${s.lining ? ' والبطانة' : ''}', 'باترون من قطعة واحدة لكل جزء، مع حافة ثني ${fmtNum(kTurn)} سم.'),
    if (s.finish != Finish.none && s.foilWhen == FoilWhen.before) foil,
    if (s.foamCut != FoamCut.none) Reason('قص الإسفنج', '${fmtNum(s.foamThk)} سم، ${foamCutAr[s.foamCut]}.'),
    Reason('ركّب الهيكل', 'لكل جزء ($names): ألصق الجدارين الطويلين على حافة القاعدة، ثم القصيرين بينهما.'),
    Reason('ثبّت الزوايا', '${cornerAr[s.cornerMethod]}، الزوايا الأربع لكل جزء.'),
    const Reason('غلّف بالورق', 'غراء خفيف ومتساوٍ، الهيكل في الوسط، ارفع الجانبين الطويلين، اطوِ الأجنحة على الزوايا، ثم القصيرين، ثم أدخل الحافة.'),
    if (s.lining) const Reason('ألصق البطانة', 'القاع أولاً ثم الجدران. البطانة أصغر بـ 2 مم.'),
    ...switch (s.model) {
      BoxModel.magnetic => [
          Reason('جهّز الغلاف الخارجي', 'رتّب الألواح الأربعة على ورقة واحدة بمسافة ${fmtNum(c.g * 10)} مم بينها${s.magnets > 0 ? '، وضع المغناطيس داخل اللسان ومقابله في جدار العلبة' : ''}.'),
          const Reason('ألصق العلبة داخل الغلاف', 'على لوح القاعدة، ملاصقة للظهر، ثم أغلق الغطاء واتركها تحت ثقل حتى يجف الغراء.'),
        ],
      BoxModel.lidBase => [
          if (s.clasps > 0) Reason('ركّب الأقفال', '${s.clasps} على جوانب القاعدة.'),
          const Reason('جرّب الغطاء', 'يجب أن ينزل ببطء وحده.'),
        ],
      BoxModel.drawer => [
          if (s.ribbon > 0) const Reason('ركّب شريط السحب', 'في شق وسط الواجهة، وطرفاه ملصقان من الداخل قبل البطانة.'),
          const Reason('أدخل الدرج في الغلاف', 'جرّب الانزلاق قبل أن يجف الغراء تماماً.'),
        ],
      BoxModel.shoulder => [
          Reason('ألصق الرقبة داخل القاعدة', 'تبرز ${fmtNum((trays[1].h + t - trays[0].h) * 10)} مم فوق الحافة، متساوية من كل جهة.'),
          const Reason('ضع الغطاء', 'بدون غراء. حافته تلتقي مع حافة القاعدة.'),
        ],
      BoxModel.suitcase => [
          const Reason('اجمع النصفين', 'ضعهما متقابلين واضبط الحواف.'),
          if (hasAccessories(s)) const Reason('ركّب الإكسسوارات', 'المفصلات أولاً، ثم الأقفال والمقبض والعجلات.'),
        ],
    },
    if (s.finish != Finish.none && s.foilWhen == FoilWhen.after) foil,
    if (s.foamCut != FoamCut.none) const Reason('أدخل الإسفنج', 'في القاع، بدون غراء إذا كان المقاس دقيقاً.'),
    const Reason('راقب', 'الزوايا مغطاة، لا فقاعات، الإغلاق سليم، والمنتج يدخل بسهولة.'),
  ];
}

// ------------------------------------------------------------------ photo : proportions

/// Proportions (longueur, largeur, hauteur) d'une boîte à partir de 7 coins
/// marqués sur une photo où l'on voit trois faces. Coordonnées relatives au
/// centre de l'image. Ordre : A (coin commun aux 3 faces), A+L, A+W, A+H,
/// A+L+W, A+L+H, A+W+H. null si les points ne forment pas une boîte.
List<double>? boxProportions(List<math.Point<double>> pts) {
  if (pts.length != 7) return null;
  const cube = [
    [0.0, 0.0, 0.0], [1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0],
    [1.0, 1.0, 0.0], [1.0, 0.0, 1.0], [0.0, 1.0, 1.0],
  ];
  final scale = pts.map((q) => math.max(q.x.abs(), q.y.abs())).reduce(math.max);
  if (scale <= 0) return null;
  // Projection 3×4 (DLT), dernier coefficient fixé à 1.
  final ata = List.generate(11, (_) => List.filled(12, 0.0));
  void eq(List<double> a, double b) {
    for (var r = 0; r < 11; r++) {
      for (var c = 0; c < 11; c++) {
        ata[r][c] += a[r] * a[c];
      }
      ata[r][11] += a[r] * b;
    }
  }

  for (var i = 0; i < 7; i++) {
    final x = cube[i], u = pts[i].x / scale, v = pts[i].y / scale;
    eq([x[0], x[1], x[2], 1, 0, 0, 0, 0, -u * x[0], -u * x[1], -u * x[2]], u);
    eq([0, 0, 0, 0, x[0], x[1], x[2], 1, -v * x[0], -v * x[1], -v * x[2]], v);
  }
  final m = _solve(ata);
  if (m == null) return null;
  double d(int i, int j) => m[i] * m[j] + m[4 + i] * m[4 + j];
  final d01 = d(0, 1), d02 = d(0, 2), d12 = d(1, 2);
  if (d01 * d02 * d12 >= 0) return null; // axes non perpendiculaires
  final z = [-d01 * d02 / d12, -d01 * d12 / d02, -d02 * d12 / d01];
  final out = [for (var i = 0; i < 3; i++) math.sqrt(d(i, i) + z[i])];
  final mx = out.reduce(math.max), mn = out.reduce(math.min);
  if (!mx.isFinite || mn <= 0 || mx / mn > 40) return null;
  return [for (final v in out) v / mx];
}

List<double>? _solve(List<List<double>> a) {
  final n = a.length;
  for (var c = 0; c < n; c++) {
    var piv = c;
    for (var r = c + 1; r < n; r++) {
      if (a[r][c].abs() > a[piv][c].abs()) piv = r;
    }
    if (a[piv][c].abs() < 1e-12) return null;
    final tmp = a[c];
    a[c] = a[piv];
    a[piv] = tmp;
    for (var r = 0; r < n; r++) {
      if (r == c) continue;
      final f = a[r][c] / a[c][c];
      for (var k = c; k <= n; k++) {
        a[r][k] -= f * a[c][k];
      }
    }
  }
  return [for (var i = 0; i < n; i++) a[i][n] / a[i][i]];
}

class ProportionCheck {
  final bool ok;
  final int bad; // 0 longueur, 1 largeur, 2 hauteur
  final double suggested;
  const ProportionCheck(this.ok, this.bad, this.suggested);
}

/// Compare les mesures saisies aux proportions lues sur la photo.
ProportionCheck checkProportions(List<double> photo, List<double> cm, {double tol = 0.15}) {
  final k = [for (var i = 0; i < 3; i++) cm[i] / photo[i]];
  final med = ([...k]..sort())[1];
  var bad = 0;
  for (var i = 1; i < 3; i++) {
    if ((math.log(k[i] / med)).abs() > (math.log(k[bad] / med)).abs()) bad = i;
  }
  final off = (k[bad] / med - 1).abs();
  return ProportionCheck(off <= tol, bad, photo[bad] * med);
}

// ------------------------------------------------------------------ photo : couleurs

/// Couleurs dominantes au centre d'une image RGBA, fond (bords) écarté.
List<int> dominantColors(Uint8List px, int w, int h, {int max = 4, bool ignoreBorder = true}) {
  final sum = <int, List<int>>{};
  final border = <int, List<int>>{};
  final bx = math.max(1, w ~/ 14), by = math.max(1, h ~/ 14);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      final r = px[i], g = px[i + 1], b = px[i + 2];
      final key = (r >> 5) << 6 | (g >> 5) << 3 | (b >> 5);
      final edge = x < bx || y < by || x >= w - bx || y >= h - by;
      final inside = x > w * 0.2 && x < w * 0.8 && y > h * 0.2 && y < h * 0.8;
      if (!edge && !inside) continue;
      final m = (edge ? border : sum).putIfAbsent(key, () => [0, 0, 0, 0]);
      m[0] += r;
      m[1] += g;
      m[2] += b;
      m[3]++;
    }
  }
  List<(int, int, int, int)> groups(Map<int, List<int>> src) {
    final l = [for (final v in src.values) (v[0] ~/ v[3], v[1] ~/ v[3], v[2] ~/ v[3], v[3])]
      ..sort((a, b) => b.$4.compareTo(a.$4));
    final out = <(int, int, int, int)>[];
    for (final e in l) {
      final k = out.indexWhere((o) => _dist(o, e) < 42);
      if (k < 0) {
        out.add(e);
      } else {
        final o = out[k];
        out[k] = (o.$1, o.$2, o.$3, o.$4 + e.$4);
      }
    }
    return out..sort((a, b) => b.$4.compareTo(a.$4));
  }

  final all = groups(sum);
  if (all.isEmpty) return [];
  final bg = groups(border);
  var keep = all;
  if (ignoreBorder && bg.isNotEmpty) {
    keep = [...all.where((e) => _dist(e, bg.first) >= 55), ...all.where((e) => _dist(e, bg.first) < 55)];
  }
  return [for (final e in keep.take(max)) 0xFF000000 | e.$1 << 16 | e.$2 << 8 | e.$3];
}

double _dist((int, int, int, int) a, (int, int, int, int) b) {
  final r = a.$1 - b.$1, g = a.$2 - b.$2, c = a.$3 - b.$3;
  return math.sqrt((r * r + g * g + c * c).toDouble());
}
