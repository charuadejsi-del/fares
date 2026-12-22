import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/material.dart';

import 'app_state.dart';
import 'models.dart';
import 'orders_screen.dart' show SheetPainter;
import 'production.dart' show hasGrain;
import 'theme.dart';
import 'widgets.dart';
import 'yield.dart';

typedef YieldData = ({List<Yield> yields, double waste});

Future<YieldData> _calc(BoxSpec s, Prices p, Map<String, SheetFormat> f, {int qty = 0}) => Isolate.run(() {
      final y = yieldsFor(s, p, formats: f, qty: qty);
      return (yields: y, waste: realWastePct(y, p));
    });

Future<List<SavingTip>> _tips(BoxSpec s, Prices p, List<Yield> y, Map<String, SheetFormat> f) =>
    Isolate.run(() => savingTips(s, p, y, formats: f));

String _boxes(int n) => n == 1 ? 'علبة واحدة' : n == 2 ? 'علبتان' : n >= 3 && n <= 10 ? '$n علب' : '$n علبة';
String _size(SheetFormat f) => '${fmtNum(f.w)}×${fmtNum(f.h)} سم';

/// Résumé (écran de conception, fiche de l'expert) : une ligne par matière.
class YieldSummary extends StatefulWidget {
  final AppState state;
  final BoxSpec spec;
  const YieldSummary({super.key, required this.state, required this.spec});

  @override
  State<YieldSummary> createState() => _YieldSummaryState();
}

class _YieldSummaryState extends State<YieldSummary> {
  String _sig = '';
  Timer? _wait;
  YieldData? _data;
  String? _error;
  int _run = 0;

  String _signature() {
    final s = widget.spec;
    return jsonEncode([s.model.name, s.l, s.w, s.h, s.lidH, s.boardKey, s.coverKey, s.lining, s.foamCut.name, widget.state.prices.values]);
  }

  void _refresh() {
    final sig = _signature();
    if (sig == _sig) return;
    _sig = sig;
    _wait?.cancel();
    _wait = Timer(Duration(milliseconds: _data == null ? 50 : 500), () async {
      final id = ++_run;
      try {
        final d = await _calc(widget.spec.clone(), Prices(Map.of(widget.state.prices.values)), const {});
        if (mounted && id == _run) setState(() { _data = d; _error = null; });
      } catch (e) {
        if (mounted && id == _run) setState(() => _error = '$e');
      }
    });
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _refresh();
    final d = _data;
    return Section(title: 'كم علبة تخرج من الورقة؟', children: [
      if (_error != null)
        Text('تعذر الحساب: $_error', style: const TextStyle(color: C.bad))
      else if (d == null)
        const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()))
      else
        for (final y in d.yields)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(y.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text('ورقة ${_size(y.format)}، و${y.perM2 == 0 ? 'لا تكفي 1 م² لعلبة' : 'في 1 م²: ${_boxes(y.perM2)}'}',
                      style: const TextStyle(fontSize: 13, height: 1.5, color: C.muted)),
                ]),
              ),
              const SizedBox(width: 10),
              Text(y.boxes == 0 ? (y.five > 0 ? '${y.five} في 5 أوراق' : 'لا تكفي') : _boxes(y.boxes),
                  style: TextStyle(fontSize: y.boxes == 0 ? 14 : 18, fontWeight: FontWeight.w700, color: y.five == 0 ? C.bad : C.copperSoft)),
            ]),
          ),
      const SizedBox(height: 4),
      OutlinedButton(
        onPressed: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => YieldScreen(state: widget.state, spec: widget.spec.clone()))),
        child: const Text('الرسم، اللفّة، وكيف أوفّر'),
      ),
    ]);
  }
}

class _Choice {
  bool roll = false, rotate = true;
  double w, h, rollW, cut;
  _Choice(this.w, this.h, this.rollW, this.cut);
  SheetFormat get format => roll ? SheetFormat(rollW, cut, roll: true, rotate: rotate) : SheetFormat(w, h, rotate: rotate);
}

/// Détail : placement dessiné, feuille ou rouleau, économies possibles.
class YieldScreen extends StatefulWidget {
  final AppState state;
  final BoxSpec spec;
  const YieldScreen({super.key, required this.state, required this.spec});

  @override
  State<YieldScreen> createState() => _YieldScreenState();
}

class _YieldScreenState extends State<YieldScreen> {
  final Map<String, _Choice> _choice = {};
  YieldData? _data;
  List<SavingTip>? _saving;
  String? _error;
  bool _busy = true;
  Timer? _wait;
  int _run = 0;

  BoxSpec get s => widget.spec;
  Prices get p => widget.state.prices;

  static String _group(String key) => key.startsWith('board') ? 'board' : key == 'foam_m2' ? 'foam' : 'cover';

  @override
  void initState() {
    super.initState();
    for (final key in [s.boardKey, s.coverKey, 'lining_paper', 'foam_m2']) {
      final g = _group(key);
      _choice[key] = _Choice(p['sheet_${g}_w'], p['sheet_${g}_h'], p['roll_w'], p['roll_cut'])..rotate = !hasGrain(key, p);
    }
    _go();
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  void _change(VoidCallback f) {
    setState(() {
      f();
      _busy = true;
    });
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 500), _go);
  }

  Future<void> _go() async {
    final id = ++_run;
    final f = {for (final e in _choice.entries) e.key: e.value.format};
    final pr = Prices(Map.of(p.values)), sp = s.clone();
    try {
      final d = await _calc(sp, pr, f, qty: sp.qty);
      if (!mounted || id != _run) return;
      setState(() {
        _data = d;
        _busy = false;
        _saving = null;
        _error = null;
      });
      final t = await _tips(sp, pr, d.yields, f);
      if (mounted && id == _run) setState(() => _saving = t);
    } catch (e) {
      if (mounted && id == _run) setState(() { _error = '$e'; _busy = false; });
    }
  }

  Future<void> _adopt(Yield y) async {
    final g = _group(y.key), m = ScaffoldMessenger.of(context);
    final v = Map.of(p.values)
      ..['sheet_${g}_w'] = y.format.w
      ..['sheet_${g}_h'] = y.format.h;
    if (y.format.roll) {
      v['roll_w'] = y.format.w;
      v['roll_cut'] = y.format.h;
    }
    await widget.state.savePrices(Prices(v));
    m.showSnackBar(SnackBar(content: Text('مخططات القص ستُحسب على ${_size(y.format)}')));
    if (mounted) setState(() {});
  }

  Widget _stat(String a, String b, {Color color = C.text}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(a, style: const TextStyle(color: C.muted))),
          const SizedBox(width: 10),
          Text(b, style: TextStyle(fontWeight: FontWeight.w700, color: color)),
        ]),
      );

  Widget _card(Yield y) {
    final c = _choice[y.key]!, f = y.format;
    final unit = f.roll ? 'قطعة' : 'ورقة';
    final n = y.order;
    final g = _group(y.key);
    final same = p['sheet_${g}_w'] == f.w && p['sheet_${g}_h'] == f.h;
    return Section(title: y.title, children: [
      SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: false, label: Text('أوراق بالمقاس')),
          ButtonSegment(value: true, label: Text('لفّة')),
        ],
        selected: {c.roll},
        showSelectedIcon: false,
        onSelectionChanged: (v) => _change(() => c.roll = v.first),
      ),
      const SizedBox(height: 12),
      Row(key: ValueKey('${y.key}${c.roll}'), children: [
        Expanded(
          child: NumField(
            label: c.roll ? 'عرض اللفّة' : 'طول الورقة',
            suffix: 'سم',
            value: c.roll ? c.rollW : c.w,
            onChanged: (v) {
              if (v >= 5 && v <= 1000) _change(() => c.roll ? c.rollW = v : c.w = v);
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: NumField(
            label: c.roll ? 'طول القطعة منها' : 'عرض الورقة',
            suffix: 'سم',
            value: c.roll ? c.cut : c.h,
            onChanged: (v) {
              if (v >= 5 && v <= 1000) _change(() => c.roll ? c.cut = v : c.h = v);
            },
          ),
        ),
      ]),
      if (g == 'cover')
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('القماش له اتجاه (لا تدوّر القطع)'),
          subtitle: y.key == 'cover_velvet'
              ? const Text('المخمل يتغير لونه إذا دارت القطعة. فعّله إذا لاحظت ذلك.', style: TextStyle(color: C.muted))
              : null,
          value: !c.rotate,
          onChanged: (v) {
            _change(() => c.rotate = !v);
            widget.state.savePrices(Prices(Map.of(p.values)..['grain_${y.key}'] = v ? 1 : 0));
          },
        ),
      const SizedBox(height: 10),
      if (y.five == 0)
        Text(
          y.tooBig == null
              ? 'هذا المقاس لا يكفي لعلبة كاملة حتى في 5 أوراق.'
              : '«${y.tooBig!.label}» (${fmtNum(y.tooBig!.w)}×${fmtNum(y.tooBig!.h)} سم) أكبر من هذا المقاس. تحتاج $unit أكبر.',
          style: const TextStyle(height: 1.6, color: C.bad),
        )
      else ...[
        Text(y.boxes == 0 ? '${_boxes(y.five)} من كل 5' : '${_boxes(y.boxes)} في كل $unit',
            style: const TextStyle(fontSize: 24, height: 1.4, fontWeight: FontWeight.w700, color: C.copperSoft)),
        const SizedBox(height: 6),
        if (y.boxes > 0 && y.five > y.boxes * 5) _stat('إذا قصصت 5 معاً وخلطت القطع', _boxes(y.five)),
        _stat('في 1 متر مربع (100×100)', y.perM2 == 0 ? 'لا تكفي' : _boxes(y.perM2)),
        if (f.roll) _stat('في المتر الطولي من اللفّة', 'حوالي ${fmtNum(y.average * 100 / f.h)}'),
        _stat('الضائع', '${(y.waste * 100).round()}%', color: y.waste > 0.35 ? C.bad : C.text),
        _stat('تكلفة المادة للعلبة', '${fmtDA(y.cost)} دج'),
        _stat('لطلبية ${s.qty} علبة', f.roll ? '${(n * f.h / 100).toStringAsFixed(1)} م من اللفّة' : '$n ورقة'),
      ],
      if (y.layout != null) ...[
        const SizedBox(height: 12),
        AspectRatio(
          aspectRatio: f.w / f.h,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: InteractiveViewer(maxScale: 8, child: CustomPaint(size: Size.infinite, painter: SheetPainter(y.layout!))),
          ),
        ),
      ],
      if (!same && y.five > 0) ...[
        const SizedBox(height: 12),
        OutlinedButton(onPressed: _busy ? null : () => _adopt(y), child: const Text('استعمل هذا المقاس في مخططات القص')),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final set = p['waste_pct'];
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('كم علبة تخرج؟'),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(4),
            child: _busy ? const LinearProgressIndicator(minHeight: 4) : const SizedBox(height: 4),
          ),
        ),
        body: _error != null
            ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Text('تعذر الحساب: $_error', style: const TextStyle(color: C.bad))))
            : d == null
                ? const Center(child: Text('أرتّب القطع على الورقة…', style: TextStyle(color: C.muted)))
                : Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: ListView(padding: const EdgeInsets.only(top: 6, bottom: 28), children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                          child: Text('${modelAr[s.model]} ${fmtNum(s.l)}×${fmtNum(s.w)}×${fmtNum(s.h)} سم من الداخل',
                              style: const TextStyle(color: C.muted)),
                        ),
                        for (final y in d.yields) _card(y),
                        Section(title: 'كيف توفّر', children: [
                          if (_saving == null)
                            const LinearProgressIndicator()
                          else if (_saving!.isEmpty)
                            const Text('لا يوجد تصغير بسيط (حتى 1 سم) يعطيك علبة إضافية. جرّب مقاس ورقة آخر من الأعلى.', style: TextStyle(height: 1.6))
                          else
                            for (final t in _saving!)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Text(
                                  'لو جعلت ${t.dim} ${fmtNum(t.to)} سم بدل ${fmtNum(t.from)}، تخرج ${_boxes(t.after)} بدل ${t.before} من كل ورقة ${t.material}.',
                                  style: const TextStyle(height: 1.6),
                                ),
                              ),
                        ]),
                        if (d.waste > set + 5)
                          Section(title: 'انتبه للسعر', children: [
                            Text(
                              'الضياع الحقيقي يزيد المادة ${d.waste.round()}%، والسعر عندك محسوب على ${fmtNum(set)}% فقط. '
                              'إذا كنت لا تستعمل البقايا في طلبيات أخرى، ارفع «نسبة الضياع في المواد» في الإعدادات.',
                              style: const TextStyle(height: 1.6),
                            ),
                          ]),
                      ]),
                    ),
                  ),
      ),
    );
  }
}
