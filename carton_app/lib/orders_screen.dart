import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'app_state.dart';
import 'theme.dart';
import 'dxf.dart';
import 'models.dart';
import 'nesting.dart';
import 'production.dart';
import 'sim_view.dart';
import 'widgets.dart';

Future<List<CutPlan>> _plansAsync(BoxSpec s, int q, Prices p) =>
    Isolate.run(() => computePlans(s, q, p));

String fmtDate(DateTime? d) {
  if (d == null) return '-';
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year}';
}

Color statusColor(Order o) => o.delivered
    ? C.ok
    : o.late
        ? C.bad
        : o.started
            ? C.copperSoft
            : C.muted;

class OrdersScreen extends StatefulWidget {
  final AppState state;
  const OrdersScreen({super.key, required this.state});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  int _filter = 0; // 0 جارية، 1 الكل، 2 مسلّمة

  @override
  Widget build(BuildContext context) {
    final all = widget.state.orders;
    final active = all.where((o) => !o.delivered).toList();
    final late = active.where((o) => o.late).length;
    final now = DateTime.now();
    final week = active.where((o) => o.due != null && o.due!.difference(now).inDays <= 7 && !o.late).length;
    final list = switch (_filter) {
      0 => active,
      2 => all.where((o) => o.delivered).toList(),
      _ => all,
    };
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Row(children: [
            _stat('جارية', active.length, C.copperSoft),
            _stat('متأخرة', late, C.bad),
            _stat('هذا الأسبوع', week, C.info),
            _stat('مسلّمة', all.length - active.length, C.ok),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('الجارية')),
              ButtonSegment(value: 1, label: Text('الكل')),
              ButtonSegment(value: 2, label: Text('المسلّمة')),
            ],
            selected: {_filter},
            showSelectedIcon: false,
            onSelectionChanged: (v) => setState(() => _filter = v.first),
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('لا توجد طلبيات.\nمن شاشة التصميم اضغط زر «طلبية» لتحويل العلبة إلى طلبية إنتاج.',
                        textAlign: TextAlign.center),
                  ),
                )
              : ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (ctx, i) {
                    final o = list[i];
                    final b = o.box;
                    final cur = o.current;
                    return Card(
                      margin: const EdgeInsets.fromLTRB(16, 5, 16, 5),
                      child: InkWell(
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => OrderDetailScreen(state: widget.state, order: o))),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Expanded(
                                  child: Text(b.client.isEmpty ? o.number : b.client,
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                ),
                                Chip(
                                  label: Text(o.status, style: const TextStyle(fontWeight: FontWeight.w700, color: C.ink, fontSize: 12)),
                                  backgroundColor: statusColor(o),
                                  side: BorderSide.none,
                                  visualDensity: VisualDensity.compact,
                                ),
                              ]),
                              Text('${modelAr[b.model]} • ${fmtNum(b.l)}×${fmtNum(b.w)}×${fmtNum(b.h)} سم • ${o.qty} قطعة'),
                              Text('التسليم: ${fmtDate(o.due)}   •   ${cur == null ? 'منتهية' : 'المرحلة: ${stageAr[cur]}'}'),
                              const SizedBox(height: 8),
                              LinearProgressIndicator(value: o.progress, minHeight: 6, color: statusColor(o)),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _stat(String label, int n, Color c) => Expanded(
        child: Card(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          color: c.withValues(alpha: 0.12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(children: [
              Text('$n', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: c)),
              Text(label, style: const TextStyle(fontSize: 11)),
            ]),
          ),
        ),
      );
}

class OrderDetailScreen extends StatefulWidget {
  final AppState state;
  final Order order;
  const OrderDetailScreen({super.key, required this.state, required this.order});

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  late final Future<List<CutPlan>> _plans;

  Order get o => widget.order;

  @override
  void initState() {
    super.initState();
    final spec = o.box;
    final qty = o.qty;
    final prices = Prices(Map.of(widget.state.prices.values));
    _plans = _plansAsync(spec, qty, prices);
  }

  Future<void> _save() => widget.state.saveOrders();

  Future<void> _setDone(Stage st, int v) async {
    o.done[st.name] = v.clamp(0, o.qty);
    await _save();
  }

  Future<String?> _ask(String title, String initial, {TextInputType? type}) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, keyboardType: type, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('حفظ')),
        ],
      ),
    );
  }

  Future<void> _startProduction() async {
    final plans = await _plans;
    if (!mounted) return;
    final needs = stockNeeds(o.box, o.qty, plans);
    final stock = widget.state.stock;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('بدء الإنتاج'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('سيُخصم من المخزون:'),
              const SizedBox(height: 8),
              for (final e in needs.entries)
                Builder(builder: (_) {
                  final have = stock[e.key] ?? 0;
                  final item = stockItems[e.key];
                  final short = have < e.value;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Text(
                      '${item?.$1 ?? e.key}: ${fmtNum(e.value)} ${item?.$2 ?? ''} (عندك ${fmtNum(have)})${short ? ' ⚠️ ناقص ${fmtNum(e.value - have)}' : ''}',
                      style: TextStyle(color: short ? C.bad : null),
                    ),
                  );
                }),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('خصم وبدء')),
        ],
      ),
    );
    if (ok == true) await widget.state.deductStock(o, needs);
  }

  String _slug(CutPlan pl) => switch (pl.job.stockKey) {
        final k when k.startsWith('board') => 'carton',
        final k when k.startsWith('cover') => 'habillage',
        'lining_paper' => 'doublure',
        _ => 'mousse',
      };

  void _zoomSheet(CutPlan pl, LayoutGroup g, int i) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(title: Text('${pl.job.title} — المخطط ${i + 1} (× ${g.count})')),
          body: Column(children: [
            Expanded(
              child: InteractiveViewer(
                maxScale: 10,
                boundaryMargin: const EdgeInsets.all(80),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: AspectRatio(
                      aspectRatio: pl.job.sheetW / pl.job.sheetH,
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: CustomPaint(painter: SheetPainter(g.layout, detailed: true)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text('ورقة ${fmtNum(pl.job.sheetW)}×${fmtNum(pl.job.sheetH)} سم • ${g.layout.placed.length} قطعة • '
                  'استغلال ${(g.layout.efficiency * 100).round()}% • كبّر بإصبعين أو بعجلة الفأرة'),
            ),
          ]),
        ),
      ),
    ));
  }

  Future<void> _exportDxf(CutPlan pl) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (Platform.isWindows) {
        final folder = await getDirectoryPath(confirmButtonText: 'حفظ ملفات DXF هنا');
        if (folder == null) return;
        final groups = pl.result.groups;
        for (var i = 0; i < groups.length; i++) {
          final g = groups[i];
          await File('$folder${Platform.pathSeparator}${o.number}-${_slug(pl)}-plan${i + 1}-x${g.count}.dxf')
              .writeAsString(sheetToDxf(g.layout));
        }
        messenger.showSnackBar(SnackBar(content: Text('تم حفظ ${groups.length} ملف DXF في: $folder')));
        return;
      }
      final dir = Directory('${(await getTemporaryDirectory()).path}/dxf');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      final slug = _slug(pl);
      final files = <XFile>[];
      final groups = pl.result.groups;
      for (var i = 0; i < groups.length; i++) {
        final g = groups[i];
        final f = File('${dir.path}/${o.number}-$slug-plan${i + 1}-x${g.count}.dxf');
        await f.writeAsString(sheetToDxf(g.layout));
        files.add(XFile(f.path, mimeType: 'application/dxf'));
      }
      await SharePlus.instance.share(ShareParams(
        files: files,
        text: '${o.number} — ${pl.job.title}: ${pl.result.sheetCount} ورقة '
            '${fmtNum(pl.job.sheetW)}×${fmtNum(pl.job.sheetH)} سم. '
            'في كل ملف: x العدد = كم ورقة تقص بنفس المخطط.',
      ));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('تعذر التصدير: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) => DefaultTabController(
        length: 3,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            appBar: AppBar(
              title: Text(o.box.client.isEmpty ? o.number : o.box.client),
              bottom: const TabBar(tabs: [
                Tab(text: 'المراحل'),
                Tab(text: 'مخطط القص'),
                Tab(text: 'المعلومات'),
              ]),
            ),
            body: TabBarView(children: [_stagesTab(), _cutTab(), _infoTab()]),
          ),
        ),
      ),
    );
  }

  Widget _stagesTab() {
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text('التقدم: ${(o.progress * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.bold))),
              Chip(
                label: Text(o.status, style: const TextStyle(fontWeight: FontWeight.w700, color: C.ink)),
                backgroundColor: statusColor(o),
              ),
            ]),
            LinearProgressIndicator(value: o.progress, minHeight: 8, color: statusColor(o)),
            const SizedBox(height: 6),
            Text('التسليم: ${fmtDate(o.due)} • الكمية: ${o.qty}'),
            if (!o.stockDeducted) ...[
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _startProduction,
                icon: const Icon(Icons.play_arrow),
                label: const Text('بدء الإنتاج (خصم المواد من المخزون)'),
              ),
            ],
          ]),
        ),
        for (final st in o.stages) _stageCard(st),
      ],
    );
  }

  Widget _stageCard(Stage st) {
    final d = o.doneOf(st);
    final full = d >= o.qty;
    final worker = o.workers[st.name] ?? '';
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 5, 16, 5),
      color: full ? C.ok.withValues(alpha: 0.08) : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(full ? Icons.check_circle : Icons.radio_button_unchecked, color: full ? C.ok : C.muted),
            const SizedBox(width: 8),
            Expanded(child: Text(stageAr[st]!, style: const TextStyle(fontWeight: FontWeight.bold))),
            IconButton(
              tooltip: 'شاهد طريقة العمل',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.play_circle_outline, color: C.copperSoft),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => SimulatorScreen(
                    spec: o.box, prices: widget.state.prices, start: stageSim[st] ?? '', qty: o.qty),
              )),
            ),
            InkWell(
              onTap: () async {
                final v = await _ask('عدد القطع المنجزة', '$d', type: TextInputType.number);
                final n = int.tryParse(v ?? '');
                if (n != null) await _setDone(st, n);
              },
              child: Text('$d / ${o.qty}', style: const TextStyle(fontSize: 16, decoration: TextDecoration.underline)),
            ),
          ]),
          const SizedBox(height: 6),
          LinearProgressIndicator(value: o.qty == 0 ? 0 : d / o.qty),
          Row(children: [
            TextButton.icon(
              onPressed: () async {
                final v = await _ask('العامل المسؤول', worker);
                if (v != null) {
                  o.workers[st.name] = v.trim();
                  await _save();
                }
              },
              icon: const Icon(Icons.person_outline, size: 18),
              label: Text(worker.isEmpty ? 'العامل' : worker),
            ),
            const Spacer(),
            if (!full) ...[
              TextButton(onPressed: () => _setDone(st, d + 1), child: const Text('+1')),
              TextButton(onPressed: () => _setDone(st, d + 10), child: const Text('+10')),
              TextButton(onPressed: () => _setDone(st, o.qty), child: const Text('الكل')),
            ] else
              TextButton(onPressed: () => _setDone(st, 0), child: const Text('إعادة')),
          ]),
        ]),
      ),
    );
  }

  Widget _cutTab() {
    return FutureBuilder<List<CutPlan>>(
      future: _plans,
      builder: (ctx, snap) {
        if (snap.hasError) return Center(child: Text('خطأ في حساب مخطط القص: ${snap.error}'));
        if (!snap.hasData) {
          return const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('جاري ترتيب القطع على الأوراق…'),
          ]));
        }
        return ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [for (final pl in snap.data!) _planCard(pl)],
        );
      },
    );
  }

  Widget _planCard(CutPlan pl) {
    final r = pl.result;
    final groups = r.groups;
    return Section(title: pl.job.title, children: [
      Text('${r.sheetCount} ورقة ${fmtNum(pl.job.sheetW)}×${fmtNum(pl.job.sheetH)} سم • '
          '${pl.job.pieceCount} قطعة • استغلال ${(r.efficiency * 100).round()}%'),
      if (r.oversize.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            '⚠️ ${r.oversize.length} قطعة أكبر من الورقة (${r.oversize.first.label} '
            '${fmtNum(r.oversize.first.w)}×${fmtNum(r.oversize.first.h)} سم). كبّر مقاس الورقة في الإعدادات.',
            style: const TextStyle(color: C.bad),
          ),
        ),
      const SizedBox(height: 8),
      for (var i = 0; i < groups.length && i < 6; i++) ...[
        Text('المخطط ${i + 1} — تقص ${groups[i].count} ورقة بهذا الشكل',
            style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        GestureDetector(
          onTap: () => _zoomSheet(pl, groups[i], i),
          child: AspectRatio(
            aspectRatio: pl.job.sheetW / pl.job.sheetH,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: CustomPaint(painter: SheetPainter(groups[i].layout)),
            ),
          ),
        ),
        const Text('اضغط على المخطط لتكبيره', style: TextStyle(fontSize: 11, color: C.muted)),
        const SizedBox(height: 10),
      ],
      if (groups.length > 6) Text('+ ${groups.length - 6} مخططات أخرى (موجودة في ملفات DXF)'),
      if (r.sheetCount > 0)
        FilledButton.tonalIcon(
          onPressed: () => _exportDxf(pl),
          icon: const Icon(Icons.share),
          label: Text(Platform.isWindows ? 'حفظ ملفات DXF للّيزر' : 'تصدير DXF للّيزر'),
        ),
    ]);
  }

  Widget _infoTab() {
    final b = o.box;
    final rest = o.total - o.deposit;
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Section(title: 'الطلبية ${o.number}', children: [
          Text('الزبون: ${b.client.isEmpty ? '-' : b.client}  ${b.clientPhone}'),
          Text('${modelAr[b.model]} • ${fmtNum(b.l)}×${fmtNum(b.w)}×${fmtNum(b.h)} سم'),
          Text('${boardOf(b.boardKey).ar} • ${coverOf(b.coverKey).ar}'),
          Text('تاريخ الطلبية: ${fmtDate(o.created)}'),
        ]),
        Section(title: 'المال', children: [
          Text('سعر القطعة: ${fmtDA(o.unitPrice)} دج × ${o.qty}'),
          Text('المجموع: ${fmtDA(o.total)} دج', style: const TextStyle(fontWeight: FontWeight.bold)),
          Text('العربون: ${fmtDA(o.deposit)} دج'),
          Text('الباقي: ${fmtDA(rest)} دج', style: TextStyle(color: rest > 0 ? C.bad : C.ok)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: [
            OutlinedButton(
              onPressed: () async {
                final v = await _ask('العربون (دج)', fmtNum(o.deposit), type: TextInputType.number);
                final n = double.tryParse((v ?? '').replaceAll(',', '.'));
                if (n != null) {
                  o.deposit = n;
                  await _save();
                }
              },
              child: const Text('تعديل العربون'),
            ),
            OutlinedButton(
              onPressed: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: o.due ?? DateTime.now(),
                  firstDate: DateTime(2024),
                  lastDate: DateTime(2035),
                );
                if (d != null) {
                  o.due = d;
                  await _save();
                }
              },
              child: const Text('تاريخ التسليم'),
            ),
          ]),
        ]),
        Section(title: 'ملاحظات', children: [
          Text(o.notes.isEmpty ? '-' : o.notes),
          TextButton(
            onPressed: () async {
              final v = await _ask('ملاحظات', o.notes);
              if (v != null) {
                o.notes = v;
                await _save();
              }
            },
            child: const Text('تعديل'),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.all(12),
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: C.bad),
            onPressed: () async {
              final nav = Navigator.of(context);
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('حذف الطلبية؟'),
                  content: const Text('لا يمكن التراجع. المواد المخصومة لا تُرجع للمخزون تلقائياً.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
                    FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('حذف')),
                  ],
                ),
              );
              if (ok == true) {
                await widget.state.removeOrder(o);
                nav.pop();
              }
            },
            icon: const Icon(Icons.delete_outline),
            label: const Text('حذف الطلبية'),
          ),
        ),
      ],
    );
  }
}

/// Dessin d'une feuille avec ses pièces.
class SheetPainter extends CustomPainter {
  final SheetLayout s;
  final bool detailed;
  SheetPainter(this.s, {this.detailed = false});

  static const _colors = [
    Color(0xFFF2A877), Color(0xFFE9DCC9), Color(0xFF9FC3B4), Color(0xFFB9C6DA),
    Color(0xFFD9B26F), Color(0xFFC79A84), Color(0xFFCBD0D6), Color(0xFFE2BFA6),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / s.w;
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF3B414A));
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = C.muted);
    final labels = <String>[];
    for (final p in s.placed) {
      if (!labels.contains(p.piece.label)) labels.add(p.piece.label);
      final c = _colors[labels.indexOf(p.piece.label) % _colors.length];
      final r = Rect.fromLTWH(p.x * k, p.y * k, p.w * k, p.h * k);
      final path = Path()..addPolygon([for (final o in p.outline) Offset(o[0] * k, o[1] * k)], true);
      canvas.drawPath(path, Paint()..color = c);
      canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8
            ..color = C.ink);
      for (final h in p.holes) {
        canvas.drawRect(Rect.fromLTWH(h[0] * k, h[1] * k, h[2] * k, h[3] * k),
            Paint()..color = const Color(0xFF555555));
      }
      final fs = detailed ? (r.shortestSide * 0.16).clamp(6.0, 16.0) : 9.0;
      // Nom + mesures, sinon mesures seules, sinon rien : le texte ne sort jamais de la pièce.
      for (final full in const [true, false]) {
        final tp = TextPainter(
          text: TextSpan(children: [
            if (full)
              TextSpan(text: '${p.piece.label}\n', style: TextStyle(fontSize: fs * 0.9, fontWeight: FontWeight.w600)),
            TextSpan(text: '${fmtNum(p.piece.w)}×${fmtNum(p.piece.h)}', style: TextStyle(fontSize: fs)),
          ], style: const TextStyle(fontFamily: 'Plex', height: 1.25, color: Colors.black87)),
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
        )..layout(maxWidth: math.max(1, r.width - 3));
        final lines = tp.computeLineMetrics().length;
        if (tp.height <= r.height - 2 && lines <= (full ? 3 : 1)) {
          tp.paint(canvas, r.center - Offset(tp.width / 2, tp.height / 2));
          break;
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant SheetPainter old) => old.s != s;
}
