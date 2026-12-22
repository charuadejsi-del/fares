import 'dart:isolate';

import 'package:flutter/material.dart';

import 'app_state.dart';
import 'expert.dart';
import 'models.dart';
import 'pricing.dart';
import 'production.dart';
import 'sim_view.dart';
import 'theme.dart';
import 'widgets.dart';
import 'yield_screen.dart';

Future<List<CutPlan>> _plans(BoxSpec s, Prices p) => Isolate.run(() => computePlans(s, s.qty, p));

/// Fiche de l'expert : ce qu'il a compris, comment fabriquer, combien il faut.
class ExpertResultScreen extends StatefulWidget {
  final AppState state;
  final ExpertResult result;
  const ExpertResultScreen({super.key, required this.state, required this.result});

  @override
  State<ExpertResultScreen> createState() => _ExpertResultScreenState();
}

class _ExpertResultScreenState extends State<ExpertResultScreen> {
  final _sim = GlobalKey<SimViewState>();
  late final Future<List<CutPlan>> _future;
  bool _open = false;

  BoxSpec get s => widget.result.spec;

  @override
  void initState() {
    super.initState();
    _future = _plans(s.clone(), Prices(Map.of(widget.state.prices.values)));
  }

  Widget _numbered(List<Reason> l) => Column(children: [
        for (var i = 0; i < l.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: Color(0xFF3A271B), shape: BoxShape.circle),
                child: Text('${i + 1}', style: const TextStyle(fontSize: 13, height: 1.1, fontWeight: FontWeight.w700, color: C.copperSoft)),
              ),
              const SizedBox(width: 12),
              Expanded(child: _pair(l[i])),
            ]),
          ),
      ]);

  Widget _pair(Reason r) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(r.what, style: const TextStyle(fontSize: 15.5, height: 1.5, fontWeight: FontWeight.w700)),
        Text(r.why, style: const TextStyle(fontSize: 14, height: 1.6, color: C.muted)),
      ]);

  Widget _needs(List<CutPlan> plans) {
    final l = needsFor(s, plans, widget.state.prices, widget.state.stock);
    const head = TextStyle(fontSize: 13, color: C.muted);
    Widget row(Widget a, Widget b, Widget c) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 5, child: a),
            const SizedBox(width: 8),
            Expanded(flex: 3, child: b),
            const SizedBox(width: 8),
            Expanded(flex: 4, child: c),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      row(const Text('المادة', style: head), const Text('لعلبة', style: head), Text('لـ ${s.qty} علبة', style: head)),
      const Divider(height: 1),
      for (final n in l) ...[
        row(
          Text(n.name, style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(n.perBox),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(n.total, style: const TextStyle(fontWeight: FontWeight.w700, color: C.copperSoft)),
            if (n.missing > 0)
              Text('ينقصك ${fmtNum(n.missing)} ${n.unit}', style: const TextStyle(fontSize: 12.5, color: C.bad)),
          ]),
        ),
        const Divider(height: 1),
      ],
      const SizedBox(height: 10),
      const Text('عدد الأوراق محسوب من مخطط القص. الناقص محسوب من المخزون المسجل في التطبيق. كمية الغراء تقديرية وتعدلها في الإعدادات.',
          style: TextStyle(fontSize: 12.5, height: 1.6, color: C.muted)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final q = computeQuote(s, widget.state.prices);
    final r = widget.result;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: Text(modelAr[s.model]!)),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: Column(children: [
              SizedBox(
                height: MediaQuery.of(context).size.height * 0.3,
                child: Stack(children: [
                  Positioned.fill(child: SimView(key: _sim, spec: s, prices: widget.state.prices)),
                  PositionedDirectional(
                    end: 12,
                    bottom: 12,
                    child: FilledButton.tonal(
                      onPressed: () {
                        setState(() => _open = !_open);
                        _sim.currentState?.setOpen(_open ? 1 : 0);
                      },
                      child: Text(_open ? 'أغلقها' : 'افتحها'),
                    ),
                  ),
                ]),
              ),
              Expanded(
                child: ListView(padding: const EdgeInsets.only(top: 8, bottom: 20), children: [
                  Section(title: 'ماذا فهم الخبير', children: [
                    for (final x in r.reasons) Padding(padding: const EdgeInsets.only(bottom: 14), child: _pair(x)),
                  ]),
                  Section(title: 'كم تحتاج', children: [
                    FutureBuilder<List<CutPlan>>(
                      future: _future,
                      builder: (ctx, snap) => snap.hasError
                          ? Text('تعذر حساب مخطط القص: ${snap.error}', style: const TextStyle(color: C.bad))
                          : snap.hasData
                              ? _needs(snap.data!)
                              : const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator())),
                    ),
                  ]),
                  YieldSummary(state: widget.state, spec: s),
                  Section(title: 'كيف تُصنع', children: [_numbered(makingGuide(s))]),
                  if (r.warnings.isNotEmpty)
                    Section(title: 'انتبه قبل القص', children: [
                      for (final w in r.warnings)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            const Padding(padding: EdgeInsets.only(top: 3), child: Icon(Icons.warning_amber_rounded, size: 20, color: C.copperSoft)),
                            const SizedBox(width: 10),
                            Expanded(child: Text(w, style: const TextStyle(height: 1.6))),
                          ]),
                        ),
                    ]),
                  Section(title: 'السعر', children: [
                    Text('${fmtDA(q.unitPrice)} دج للعلبة',
                        style: const TextStyle(fontSize: 24, height: 1.3, fontWeight: FontWeight.w700, color: C.copperSoft)),
                    const SizedBox(height: 4),
                    Text('المجموع ${fmtDA(q.total)} دج، والتكلفة ${fmtDA(q.unitCost)} دج للعلبة.', style: const TextStyle(height: 1.6, color: C.muted)),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
        bottomNavigationBar: Material(
          color: C.surface,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => SimulatorScreen(spec: s.clone(), prices: widget.state.prices))),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('شاهد التصنيع'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () {
                      final old = widget.state.spec;
                      widget.state.openSpec(s.clone()
                        ..client = old.client
                        ..clientPhone = old.clientPhone);
                      Navigator.of(context).popUntil((x) => x.isFirst);
                    },
                    child: const Text('اعتمد التصميم'),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
