import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'app_state.dart';
import 'box_art.dart';
import 'expert.dart';
import 'expert_result.dart';
import 'models.dart';
import 'theme.dart';
import 'widgets.dart';

/// Une photo et sa version réduite (pour lire les couleurs).
class BoxPhoto {
  final Uint8List bytes;
  final double aspect;
  final Uint8List rgba;
  final int w, h;
  BoxPhoto(this.bytes, this.aspect, this.rgba, this.w, this.h);

  static Future<BoxPhoto> load(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: 200);
    final img = (await codec.getNextFrame()).image;
    final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    final p = BoxPhoto(bytes, img.width / img.height, data!.buffer.asUint8List(), img.width, img.height);
    img.dispose();
    codec.dispose();
    return p;
  }

  /// Couleur moyenne autour d'un point (0…1).
  int colorAt(double u, double v) {
    final cx = (u * w).round().clamp(1, w - 2), cy = (v * h).round().clamp(1, h - 2);
    var r = 0, g = 0, b = 0;
    for (var y = cy - 1; y <= cy + 1; y++) {
      for (var x = cx - 1; x <= cx + 1; x++) {
        final i = (y * w + x) * 4;
        r += rgba[i];
        g += rgba[i + 1];
        b += rgba[i + 2];
      }
    }
    return 0xFF000000 | (r ~/ 9) << 16 | (g ~/ 9) << 8 | (b ~/ 9);
  }
}

const List<(String, String, String)> photoSlots = [
  ('closed', 'مغلقة', 'من زاوية تظهر 3 أوجه'),
  ('open', 'مفتوحة', 'يظهر كيف تُفتح'),
  ('front', 'من الأمام', 'الواجهة كاملة'),
  ('side', 'من الجانب', 'الجهة القصيرة'),
  ('top', 'من الأعلى', 'الغطاء والشعار'),
  ('inside', 'من الداخل', 'البطانة والإسفنج'),
];

enum _Page { photos, measures, corners, model, details, product, surface, logo }

class ExpertScreen extends StatefulWidget {
  final AppState state;
  const ExpertScreen({super.key, required this.state});

  @override
  State<ExpertScreen> createState() => _ExpertScreenState();
}

class _ExpertScreenState extends State<ExpertScreen> {
  final Map<String, BoxPhoto> _photos = {};
  final ExpertInput _in = ExpertInput();
  bool _coverTouched = false, _liningTouched = false, _busy = false;
  int _i = 0;
  late final TextEditingController _logo = TextEditingController(text: '');
  List<Offset> _corners = const [
    Offset(.50, .42), Offset(.84, .32), Offset(.16, .32), Offset(.50, .82),
    Offset(.50, .24), Offset(.84, .68), Offset(.16, .68),
  ];
  bool _cornersMoved = false;

  List<_Page> get _pages => [
        for (final p in _Page.values)
          if (p != _Page.corners || _cornerPhoto != null) p,
      ];
  _Page get _page => _pages[_i.clamp(0, _pages.length - 1)];
  BoxPhoto? get _cornerPhoto => _photos['closed'];
  BoxPhoto? get _outside => _photos['closed'] ?? _photos['front'] ?? _photos['top'] ?? _photos['side'];
  BoxPhoto? get _inside => _photos['inside'] ?? _photos['open'];

  @override
  void dispose() {
    _logo.dispose();
    super.dispose();
  }

  Future<void> _pick(String slot) async {
    if (_busy) return;
    var src = ImageSource.gallery;
    if (!Platform.isWindows) {
      final r = await showModalBottomSheet<ImageSource>(
        context: context,
        showDragHandle: true,
        builder: (c) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined, color: C.copperSoft),
              title: const Text('صوّر الآن'),
              onTap: () => Navigator.pop(c, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: C.copperSoft),
              title: const Text('اختر من المعرض'),
              onTap: () => Navigator.pop(c, ImageSource.gallery),
            ),
            const SizedBox(height: 8),
          ]),
        ),
      );
      if (r == null) return;
      src = r;
    }
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final x = await ImagePicker().pickImage(source: src, maxWidth: 1600, maxHeight: 1600, imageQuality: 88);
      if (x == null) return;
      final p = await BoxPhoto.load(await x.readAsBytes());
      _photos[slot] = p;
      _readColors();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('تعذر فتح الصورة: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _readColors() {
    final o = _outside, n = _inside;
    if (o != null && !_coverTouched) {
      final c = dominantColors(o.rgba, o.w, o.h);
      if (c.isNotEmpty) _in.coverColor = c.first;
    }
    if (n != null && !_liningTouched) {
      final c = dominantColors(n.rgba, n.w, n.h, ignoreBorder: false);
      if (c.isNotEmpty) _in.liningColor = c.first;
    }
  }

  String? _problem() => switch (_page) {
        _Page.measures when _in.l <= 0 || _in.w <= 0 || _in.h <= 0 => 'اكتب الطول والعرض والارتفاع لنكمل.',
        _Page.model when _in.model == null => 'اختر كيف تُفتح العلبة لنكمل.',
        _ => null,
      };

  void _next() {
    FocusScope.of(context).unfocus();
    final p = _problem();
    if (p != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(p)));
      return;
    }
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    if (_i < _pages.length - 1) {
      setState(() => _i++);
      return;
    }
    _in.logo = _logo.text;
    final r = analyzeBox(_in, widget.state.prices);
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ExpertResultScreen(state: widget.state, result: r),
    ));
  }

  void _back() {
    if (_i == 0) {
      Navigator.of(context).pop();
    } else {
      setState(() => _i--);
    }
  }

  static const _titles = {
    _Page.photos: 'صوّر العلبة من كل الزوايا',
    _Page.measures: 'اكتب القياسات',
    _Page.corners: 'طابق الإطار مع العلبة',
    _Page.model: 'كيف تُفتح العلبة؟',
    _Page.details: 'تفاصيل الإغلاق',
    _Page.product: 'ماذا سيوضع داخلها؟',
    _Page.surface: 'التغليف والألوان',
    _Page.logo: 'هل عليها شعار؟',
  };

  @override
  Widget build(BuildContext context) {
    final pages = _pages;
    final last = _i == pages.length - 1;
    return PopScope(
      canPop: _i == 0,
      onPopInvokedWithResult: (did, _) {
        if (!did) _back();
      },
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('خبير العلب'),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(4),
              child: LinearProgressIndicator(value: (_i + 1) / pages.length, minHeight: 4),
            ),
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                  child: Text(_titles[_page]!, style: const TextStyle(fontSize: 24, height: 1.35, fontWeight: FontWeight.w700)),
                ),
                Expanded(child: _body()),
              ]),
            ),
          ),
          bottomNavigationBar: Material(
            color: C.surface,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Row(children: [
                  OutlinedButton(onPressed: _back, child: const Text('رجوع')),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _busy ? null : _next,
                      child: Text(last
                          ? 'حلّل العلبة'
                          : _page == _Page.photos && _photos.isEmpty
                              ? 'أكمل بدون صور'
                              : 'التالي'),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body() => switch (_page) {
        _Page.photos => _photosPage(),
        _Page.corners => _cornersPage(),
        _Page.measures => _list(_measures()),
        _Page.model => _list([_strip(), ..._model()]),
        _Page.details => _list([_strip(), ..._details()]),
        _Page.product => _list([_strip(), ..._product()]),
        _Page.surface => _list(_surface()),
        _Page.logo => _list([_strip(), ..._logoPage()]),
      };

  Widget _list(List<Widget> c) =>
      ListView(key: ValueKey(_page), padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: c);

  Widget _note(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
        child: Text(t, style: const TextStyle(fontSize: 14, height: 1.6, color: C.muted)),
      );

  Widget _grid(List<Widget> tiles, {double min = 150}) => LayoutBuilder(builder: (ctx, b) {
        final n = math.max(2, (b.maxWidth / (min + 10)).floor());
        final w = (b.maxWidth - 10 * (n - 1)) / n;
        return Wrap(spacing: 10, runSpacing: 10, children: [for (final t in tiles) SizedBox(width: w, child: t)]);
      });

  /// Rappel des photos pendant les questions.
  Widget _strip() {
    if (_photos.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: SizedBox(
        height: 76,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final p in _photos.values)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: InkWell(
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (c) => Dialog(
                    clipBehavior: Clip.antiAlias,
                    child: InteractiveViewer(maxScale: 6, child: Image.memory(p.bytes, semanticLabel: 'صورة العلبة')),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(p.bytes, width: 92, height: 76, cacheWidth: 280, fit: BoxFit.cover, semanticLabel: 'صورة العلبة'),
                ),
              ),
            ),
        ]),
      ),
    );
  }

  // ---------------------------------------------------------------- pages
  Widget _photosPage() => _list([
        _note('كلما زادت الصور كانت الألوان والنسب أدق. كل شيء يبقى في هاتفك.'),
        _grid([
          for (final (key, name, hint) in photoSlots)
            Material(
              color: C.surface,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => _pick(key),
                child: SizedBox(
                  height: 148,
                  child: Stack(fit: StackFit.expand, children: [
                    if (_photos[key] != null)
                      Image.memory(_photos[key]!.bytes, fit: BoxFit.cover, cacheWidth: 500, semanticLabel: name)
                    else
                      const Align(alignment: Alignment(0, -.35), child: Icon(Icons.add_a_photo_outlined, size: 30, color: C.copperSoft)),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        width: double.infinity,
                        color: _photos[key] != null ? C.ink.withValues(alpha: .78) : null,
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text(hint, style: const TextStyle(fontSize: 12.5, color: C.muted)),
                        ]),
                      ),
                    ),
                    if (_photos[key] != null)
                      Align(
                        alignment: AlignmentDirectional.topEnd,
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: IconButton.filledTonal(
                            tooltip: 'حذف الصورة',
                            onPressed: () => setState(() => _photos.remove(key)),
                            icon: const Icon(Icons.close, size: 20),
                          ),
                        ),
                      ),
                  ]),
                ),
              ),
            ),
        ]),
        if (_busy) const Padding(padding: EdgeInsets.only(top: 20), child: Center(child: CircularProgressIndicator())),
      ]);

  List<Widget> _measures() => [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, label: Text('قست من الخارج')),
            ButtonSegment(value: false, label: Text('قست من الداخل')),
          ],
          selected: {_in.outer},
          showSelectedIcon: false,
          onSelectionChanged: (v) => setState(() => _in.outer = v.first),
        ),
        const SizedBox(height: 16),
        for (final (label, val, put) in [
          ('الطول (الضلع الأطول)', _in.l, (double v) => _in.l = v),
          ('العرض', _in.w, (double v) => _in.w = v),
          ('الارتفاع والعلبة مغلقة', _in.h, (double v) => _in.h = v),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: NumField(label: label, suffix: 'سم', value: val, blankZero: true, onChanged: (v) => put(v.clamp(0, 300).toDouble())),
          ),
        const SizedBox(height: 4),
        NumField(
          label: 'كم علبة تريد؟',
          integer: true,
          value: _in.qty.toDouble(),
          onChanged: (v) => _in.qty = math.max(1, v.round()),
        ),
        const SizedBox(height: 14),
        _note('القياس من المسطرة هو الذي يُعتمد في القص. الصورة تُستعمل للتأكد منه فقط.'),
      ];

  Widget _cornersPage() {
    final p = _cornerPhoto!;
    final cm = [_in.l, _in.w, _in.h];
    String msg = 'اسحب النقاط حتى ينطبق الإطار على حواف العلبة. البرتقالي للطول، الأزرق للعرض، والأخضر للارتفاع.';
    var color = C.muted;
    if (_cornersMoved) {
      final pr = boxProportions([for (final o in _corners) math.Point((o.dx - .5) * p.aspect, o.dy - .5)]);
      if (pr == null) {
        msg = 'النقاط لا تشكل علبة بعد. تأكد أن كل نقطة على زاويتها.';
        color = C.copperSoft;
      } else {
        final r = checkProportions(pr, cm);
        const names = ['الطول', 'العرض', 'الارتفاع'];
        if (r.ok) {
          msg = 'القياسات مطابقة لنسب الصورة.';
          color = C.ok;
        } else {
          msg = '${names[r.bad]} المكتوب ${fmtNum(cm[r.bad])} سم، لكنه يظهر في الصورة حوالي ${fmtNum(r.suggested)} سم. أعد القياس أو صحح النقاط.';
          color = C.bad;
        }
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
        child: Text(msg, style: TextStyle(fontSize: 14.5, height: 1.6, color: color, fontWeight: _cornersMoved ? FontWeight.w600 : null)),
      ),
      Expanded(
        child: Center(
          child: AspectRatio(
            aspectRatio: p.aspect,
            child: CornerCage(
              bytes: p.bytes,
              points: _corners,
              onChanged: (v) => setState(() {
                _corners = v;
                _cornersMoved = true;
              }),
            ),
          ),
        ),
      ),
      const SizedBox(height: 10),
    ]);
  }

  List<Widget> _model() => [
        _grid([
          for (final (m, title, sub) in const [
            (BoxModel.magnetic, 'مثل الكتاب', 'غطاء متصل بالظهر، ولسان أمامي'),
            (BoxModel.lidBase, 'غطاء يُرفع', 'الغطاء أكبر وينزل فوق القاعدة'),
            (BoxModel.drawer, 'درج يُسحب', 'علبة تنزلق داخل غلاف'),
            (BoxModel.shoulder, 'غطاء على رقبة', 'القاعدة والغطاء بنفس المقاس'),
            (BoxModel.suitcase, 'حقيبة', 'نصفان بمفصلات'),
          ])
            ChoiceTile(
              selected: _in.model == m,
              title: title,
              subtitle: sub,
              art: BoxArt(modelArt[m]!),
              onTap: () => setState(() {
                if (_in.model == m) return;
                _in
                  ..model = m
                  ..clasps = m == BoxModel.suitcase ? 2 : 0;
              }),
            ),
        ]),
        const SizedBox(height: 10),
        TextButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (c) => AlertDialog(
              title: const Text('نوع غير موجود بعد'),
              content: const Text('الخبير يعرف هذه الأنظمة الخمسة فقط، ولن يعطيك قصاً غير مؤكد لعلبة أخرى (دائرية، سداسية، بأدراج متعددة…). '
                  'إذا كانت علبتك قريبة من واحد منها، اختره ثم عدّل المقاسات في شاشة التصميم.'),
              actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('فهمت'))],
            ),
          ),
          child: const Text('علبتي لا تشبه أياً منها'),
        ),
      ];

  Widget _two(String a, String sa, String b, String sb, bool v, ValueChanged<bool> f) => _grid([
        ChoiceTile(selected: v, title: a, subtitle: sa, onTap: () => setState(() => f(true))),
        ChoiceTile(selected: !v, title: b, subtitle: sb, onTap: () => setState(() => f(false))),
      ]);

  Widget _steps(List<(String, int, int, ValueChanged<int>)> l) => Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Column(children: [
            for (final (n, v, mx, f) in l) Stepper2(label: n, value: v, max: mx, onChanged: (x) => setState(() => f(x))),
          ]),
        ),
      );

  List<Widget> _details() => switch (_in.model ?? BoxModel.lidBase) {
        BoxModel.magnetic => [
            _note('قرّب اللسان من الواجهة: إذا انجذب وحده ففيه مغناطيس مخفي.'),
            _two('فيها مغناطيس', 'اللسان ينجذب وحده', 'بدون مغناطيس', 'تُغلق بشريط أو بلا شيء', _in.magnet, (v) => _in.magnet = v),
          ],
        BoxModel.lidBase => [
            _two('غطاء جزئي', 'تظهر القاعدة من الأسفل', 'غطاء كامل', 'ينزل حتى الأسفل', _in.partialLid, (v) => _in.partialLid = v),
            const SizedBox(height: 14),
            _steps([('أقفال على الجوانب', _in.clasps, 4, (v) => _in.clasps = v)]),
          ],
        BoxModel.drawer => [
            _two('بشريط سحب', 'حلقة قماش في الواجهة', 'بدون شريط', 'تُدفع من الخلف أو بفتحة إصبع', _in.ribbon, (v) => _in.ribbon = v),
          ],
        BoxModel.shoulder => [
            _note('الخبير يحسب ارتفاع الرقبة والغطاء من ارتفاع العلبة. لا شيء تختاره هنا، ويمكنك تعديل ارتفاع الغطاء لاحقاً.'),
            const BoxArt(Art.shoulder, height: 170),
          ],
        BoxModel.suitcase => [
            _steps([
              ('مفصلات', _in.hinges, 6, (v) => _in.hinges = v),
              ('أقفال', _in.clasps, 6, (v) => _in.clasps = v),
              ('عجلات', _in.wheels, 8, (v) => _in.wheels = v),
              ('مقابض', _in.handles, 2, (v) => _in.handles = v),
            ]),
          ],
      };

  List<Widget> _product() => [
        _note('الوزن يحدد سمك الكرتون.'),
        for (final w in ProductWeight.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ChoiceTile(selected: _in.weight == w, title: weightAr[w]!, onTap: () => setState(() => _in.weight = w)),
          ),
        const SizedBox(height: 14),
        const Text('الإسفنج في الداخل', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        _grid([
          for (final (f, a, t) in const [
            (FoamCut.none, Art.foamNone, 'بدون إسفنج'),
            (FoamCut.simple, Art.foamSlots, 'خانات مستقيمة'),
            (FoamCut.medium, Art.foamRound, 'خانات كثيرة'),
            (FoamCut.complex, Art.foamShape, 'على شكل المنتج'),
          ])
            ChoiceTile(
              selected: _in.foam == f,
              title: t,
              art: BoxArt(a, height: 66),
              onTap: () => setState(() {
                _in.foam = f;
                if (f == FoamCut.medium && _in.slotsX * _in.slotsY < 4) {
                  _in
                    ..slotsX = 3
                    ..slotsY = 2;
                }
              }),
            ),
        ]),
        if (_in.foam == FoamCut.simple || _in.foam == FoamCut.medium) ...[
          const SizedBox(height: 12),
          _steps([
            ('خانات في الطول', _in.slotsX, 12, (v) => _in.slotsX = math.max(1, v)),
            ('خانات في العرض', _in.slotsY, 12, (v) => _in.slotsY = math.max(1, v)),
          ]),
        ],
      ];

  List<Widget> _surface() => [
        _grid([
          for (final c in covers)
            ChoiceTile(
              selected: _in.coverKey == c.key,
              title: c.ar,
              subtitle: const {
                'cover_paper': 'ناعم عند اللمس',
                'cover_texture': 'فيه خطوط أو حبوب',
                'cover_velvet': 'وبر ناعم مثل القماش',
                'cover_leather': 'يشبه الجلد ويلمع قليلاً',
              }[c.key],
              onTap: () => setState(() => _in.coverKey = c.key),
            ),
        ]),
        const SizedBox(height: 18),
        _colorBlock('لون التغليف', _outside, _in.coverColor, true, (v) {
          _coverTouched = true;
          _in.coverColor = v;
        }),
        const SizedBox(height: 10),
        SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          title: const Text('مبطنة من الداخل', style: TextStyle(fontWeight: FontWeight.w700)),
          value: _in.lining,
          onChanged: (v) => setState(() => _in.lining = v),
        ),
        if (_in.lining)
          _colorBlock('لون البطانة', _inside, _in.liningColor, false, (v) {
            _liningTouched = true;
            _in.liningColor = v;
          }),
      ];

  Widget _colorBlock(String title, BoxPhoto? p, int value, bool border, ValueChanged<int> f) {
    final found = p == null ? const <int>[] : dominantColors(p.rgba, p.w, p.h, ignoreBorder: border);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: Color(value), shape: BoxShape.circle, border: Border.all(color: C.line, width: 2)),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
          ]),
          if (p != null) ...[
            const SizedBox(height: 10),
            const Text('اضغط على اللون في الصورة لأخذه بالضبط', style: TextStyle(fontSize: 13, color: C.muted)),
            const SizedBox(height: 8),
            Center(
              child: SizedBox(
                height: 190,
                child: AspectRatio(
                  aspectRatio: p.aspect,
                  child: LayoutBuilder(
                    builder: (ctx, b) => GestureDetector(
                      onTapDown: (d) => setState(
                          () => f(p.colorAt(d.localPosition.dx / b.maxWidth, d.localPosition.dy / b.maxHeight))),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(p.bytes, fit: BoxFit.fill, cacheWidth: 700, semanticLabel: 'صورة لاختيار اللون'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          ColorRow(
            label: found.isEmpty ? 'اختر اللون' : 'من الصورة، أو من ألوان الورشة',
            value: value,
            extra: found,
            onChanged: (v) => setState(() => f(v)),
          ),
        ]),
      ),
    );
  }

  List<Widget> _logoPage() => [
        for (final (f, t, s) in const [
          (Finish.none, 'بدون شعار', 'العلبة سادة'),
          (Finish.goldFoil, 'ذهبي لامع', 'طباعة بقالب ساخن'),
          (Finish.silverFoil, 'فضي لامع', 'طباعة بقالب ساخن'),
          (Finish.whitePrint, 'حبر أبيض', 'سيريغرافي'),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ChoiceTile(selected: _in.finish == f, title: t, subtitle: s, onTap: () => setState(() => _in.finish = f)),
          ),
        if (_in.finish != Finish.none) ...[
          const SizedBox(height: 8),
          TextField(controller: _logo, decoration: const InputDecoration(labelText: 'نص الشعار (الصورة تضيفها لاحقاً في التصميم)')),
        ],
      ];
}

/// Cage à déformer sur la photo : 7 coins, 9 arêtes.
class CornerCage extends StatefulWidget {
  final Uint8List bytes;
  final List<Offset> points; // 0…1
  final ValueChanged<List<Offset>> onChanged;
  const CornerCage({super.key, required this.bytes, required this.points, required this.onChanged});

  @override
  State<CornerCage> createState() => _CornerCageState();
}

class _CornerCageState extends State<CornerCage> {
  int? _drag;
  Offset _grab = Offset.zero;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (ctx, b) {
      final size = b.biggest;
      Offset px(Offset o) => Offset(o.dx * size.width, o.dy * size.height);
      final d = _drag;
      Widget? lens;
      if (d != null) {
        const r = 56.0;
        final p = px(widget.points[d]);
        final c = Offset(p.dx.clamp(r, math.max(r, size.width - r)), p.dy > 2 * r + 40 ? p.dy - r - 40 : p.dy + r + 40);
        lens = Positioned(
          left: c.dx - r,
          top: c.dy - r,
          child: RawMagnifier(
            size: const Size(2 * r, 2 * r),
            magnificationScale: 2,
            focalPointOffset: p - c,
            decoration: const MagnifierDecoration(shape: CircleBorder(side: BorderSide(color: C.text, width: 2))),
          ),
        );
      }
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanDown: (e) {
          var best = -1;
          var bd = 60.0;
          for (var i = 0; i < 7; i++) {
            final k = (px(widget.points[i]) - e.localPosition).distance;
            if (k < bd) {
              bd = k;
              best = i;
            }
          }
          if (best >= 0) {
            setState(() {
              _drag = best;
              _grab = px(widget.points[best]) - e.localPosition;
            });
          }
        },
        onPanUpdate: (e) {
          final i = _drag;
          if (i == null) return;
          final p = e.localPosition + _grab;
          final next = [...widget.points];
          next[i] = Offset((p.dx / size.width).clamp(0.0, 1.0), (p.dy / size.height).clamp(0.0, 1.0));
          widget.onChanged(next);
        },
        onPanEnd: (_) => setState(() => _drag = null),
        onPanCancel: () => setState(() => _drag = null),
        child: Stack(fit: StackFit.expand, children: [
          Image.memory(widget.bytes, fit: BoxFit.fill, semanticLabel: 'صورة العلبة مع إطار القياس'),
          CustomPaint(painter: _CagePainter([for (final o in widget.points) px(o)], d)),
          if (lens != null) lens,
        ]),
      );
    });
  }
}

class _CagePainter extends CustomPainter {
  final List<Offset> p;
  final int? active;
  _CagePainter(this.p, this.active);

  static const _edges = [
    (0, 1, 0), (2, 4, 0), (3, 5, 0), // longueur
    (0, 2, 1), (1, 4, 1), (3, 6, 1), // largeur
    (0, 3, 2), (1, 5, 2), (2, 6, 2), // hauteur
  ];
  static const _col = [C.copper, C.info, C.ok];

  @override
  void paint(Canvas canvas, Size size) {
    for (final (a, b, k) in _edges) {
      canvas.drawLine(p[a], p[b], Paint()..strokeWidth = 5..color = C.ink.withValues(alpha: .55));
      canvas.drawLine(p[a], p[b], Paint()..strokeWidth = 2.5..color = _col[k]);
    }
    for (var i = 0; i < p.length; i++) {
      final r = i == active ? 5.0 : 10.0;
      canvas.drawCircle(p[i], r + 2, Paint()..color = C.ink);
      canvas.drawCircle(p[i], r, Paint()..color = i == 0 ? C.copper : C.text);
    }
  }

  @override
  bool shouldRepaint(covariant _CagePainter old) => true;
}
