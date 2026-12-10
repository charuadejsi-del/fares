import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:printing/printing.dart';

import 'app_state.dart';
import 'models.dart';
import 'pdf_quote.dart';
import 'pricing.dart';
import 'production.dart';
import 'sim_view.dart';
import 'widgets.dart';

class DesignScreen extends StatefulWidget {
  final AppState state;
  const DesignScreen({super.key, required this.state});

  @override
  State<DesignScreen> createState() => _DesignScreenState();
}

class _DesignScreenState extends State<DesignScreen> {
  final _sim = GlobalKey<SimViewState>();
  double _open = 0.0;
  bool _busy = false;

  BoxSpec get s => widget.state.spec;

  void _set(VoidCallback f) {
    setState(f);
    _sim.currentState?.refresh();
  }

  Future<Uint8List?> _capture() async => _sim.currentState?.snapshot();

  Future<void> _pickLogo() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (x == null) return;
      final bytes = await x.readAsBytes();
      var codec = await ui.instantiateImageCodec(bytes);
      var img = (await codec.getNextFrame()).image;
      if (img.width > 360 || img.height > 360) {
        final big = img.width >= img.height;
        codec = await ui.instantiateImageCodec(bytes, targetWidth: big ? 360 : null, targetHeight: big ? null : 360);
        img = (await codec.getNextFrame()).image;
      }
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      if (png == null) return;
      _set(() => s.logoImage = base64Encode(png.buffer.asUint8List()));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('تعذر فتح الصورة: $e')));
    }
  }

  void _openSimulator() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SimulatorScreen(spec: s.clone(), prices: widget.state.prices),
    ));
  }

  Future<void> _makePdf({required bool share}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final q = computeQuote(s, widget.state.prices);
      final now = DateTime.now();
      final number = quoteNumber(now);
      final img = await _capture();
      final bytes = await buildQuotePdf(
        spec: s,
        quote: q,
        workshop: widget.state.workshop,
        number: number,
        date: now,
        image: img,
      );
      await widget.state.addHistory(QuoteRecord(
        number: number,
        date: now,
        client: s.client,
        summary: '${modelAr[s.model]} ${fmtNum(s.l)}×${fmtNum(s.w)}×${fmtNum(s.h)} سم',
        qty: q.qty,
        unitPrice: q.unitPrice.roundToDouble(),
        total: q.total,
        spec: s.toMap(),
      ));
      if (share) {
        await Printing.sharePdf(bytes: bytes, filename: '$number.pdf');
      } else {
        await Printing.layoutPdf(onLayout: (_) async => bytes, name: number);
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('تعذر إنشاء الـ devis: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _makeOrder() async {
    final q = computeQuote(s, widget.state.prices);
    var due = DateTime.now().add(const Duration(days: 10));
    var deposit = 0.0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('تحويل إلى طلبية إنتاج'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${s.client.isEmpty ? 'بدون اسم' : s.client} • ${q.qty} قطعة • ${fmtDA(q.total)} دج'),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.event),
              label: Text('التسليم: ${due.day}/${due.month}/${due.year}'),
              onPressed: () async {
                final d = await showDatePicker(
                    context: ctx, initialDate: due, firstDate: DateTime(2024), lastDate: DateTime(2035));
                if (d != null) setD(() => due = d);
              },
            ),
            const SizedBox(height: 10),
            NumField(label: 'العربون', suffix: 'دج', value: 0, onChanged: (v) => deposit = v),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إنشاء الطلبية')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final now = DateTime.now();
    await widget.state.addOrder(Order(
      number: quoteNumber(now).replaceFirst('CRT', 'CMD'),
      created: now,
      due: due,
      spec: s.toMap(),
      qty: q.qty,
      unitPrice: q.unitPrice.roundToDouble(),
      total: q.total,
      deposit: deposit,
    ));
    widget.state.setTab(1);
  }

  void _showCutList() {
    final panels = panelsFor(s);
    final q = computeQuote(s, widget.state.prices);
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Text('قائمة قطع الكرتون (لعلبة واحدة)',
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            Text('سُمك: ${boardOf(s.boardKey).ar}'),
            const Divider(),
            for (final p in panels)
              ListTile(
                dense: true,
                title: Text(p.name),
                subtitle: Text('${p.w.toStringAsFixed(1)} × ${p.h.toStringAsFixed(1)} سم',
                    textDirection: TextDirection.ltr, textAlign: TextAlign.right),
                trailing: Text('× ${p.n}'),
              ),
            const Divider(),
            Text('مساحة الكرتون: ${q.boardM2.toStringAsFixed(3)} م²'),
            Text('مساحة التغليف: ${q.coverM2.toStringAsFixed(3)} م²'),
            if (q.liningM2 > 0) Text('مساحة البطانة: ${q.liningM2.toStringAsFixed(3)} م²'),
            if (q.foamM2 > 0) Text('مساحة الإسفنج: ${q.foamM2.toStringAsFixed(3)} م²'),
            Text('لكل الطلبية (${q.qty} قطعة): '
                '${(q.boardM2 * q.qty).toStringAsFixed(2)} م² كرتون، '
                '${(q.coverM2 * q.qty).toStringAsFixed(2)} م² تغليف (بدون الضياع)'),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = computeQuote(s, widget.state.prices);
    final h = MediaQuery.of(context).size.height;
    final wide = MediaQuery.of(context).size.width >= 900;
    final viewer = Stack(
            children: [
              Positioned.fill(
                child: SimView(key: _sim, spec: s, prices: widget.state.prices),
              ),
              Positioned(
                right: 8,
                bottom: 8,
                child: FilledButton.icon(
                  onPressed: _openSimulator,
                  icon: const Icon(Icons.play_circle_outline),
                  label: const Text('محاكي التصنيع'),
                ),
              ),
            ],
          );
    final openBar = Material(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: Row(
            children: [
              const SizedBox(width: 12),
              const Icon(Icons.inventory_2_outlined, size: 20),
              Expanded(
                child: Slider(
                  value: _open,
                  onChanged: (v) {
                    setState(() => _open = v);
                    _sim.currentState?.setOpen(v);
                  },
                ),
              ),
              Text(_open < 0.05 ? 'مغلقة' : 'مفتوحة'),
              const SizedBox(width: 12),
            ],
          ),
        );
    final form = KeyedSubtree(
            key: ValueKey('${identityHashCode(s)}-${s.model.name}'),
            child: ListView(
              padding: const EdgeInsets.only(top: 6, bottom: 12),
              children: [
                Section(title: 'الموديل', children: [
                  SegmentedButton<BoxModel>(
                    segments: const [
                      ButtonSegment(value: BoxModel.magnetic, label: Text('مغناطيسية'), icon: Icon(Icons.menu_book)),
                      ButtonSegment(value: BoxModel.lidBase, label: Text('قاعدة وغطاء'), icon: Icon(Icons.inbox)),
                      ButtonSegment(value: BoxModel.suitcase, label: Text('حقيبة'), icon: Icon(Icons.luggage)),
                    ],
                    selected: {s.model},
                    showSelectedIcon: false,
                    onSelectionChanged: (v) => _set(() {
                      s.model = v.first;
                      s.applyModelDefaults();
                      _open = 0;
                      _sim.currentState?.setOpen(0);
                    }),
                  ),
                  const SizedBox(height: 6),
                  Text(modelAr[s.model]!, textAlign: TextAlign.center),
                ]),
                Section(title: 'المقاسات الداخلية (سم)', children: [
                  Row(children: [
                    Expanded(
                        child: NumField(
                            label: s.model == BoxModel.suitcase ? 'العرض' : 'الطول',
                            value: s.l,
                            onChanged: (v) => _set(() => s.l = v.clamp(1, 300)))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: NumField(
                            label: s.model == BoxModel.suitcase ? 'العمق' : 'العرض',
                            value: s.w,
                            onChanged: (v) => _set(() => s.w = v.clamp(1, 300)))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: NumField(
                            label: 'الارتفاع', value: s.h, onChanged: (v) => _set(() => s.h = v.clamp(1, 300)))),
                  ]),
                  if (s.model == BoxModel.lidBase) ...[
                    const SizedBox(height: 10),
                    NumField(
                        label: 'ارتفاع الغطاء',
                        suffix: 'سم',
                        value: s.lidH,
                        onChanged: (v) => _set(() => s.lidH = v.clamp(0.5, 300))),
                  ],
                ]),
                Section(title: 'المواد', children: [
                  Pick<String>(
                    label: 'الكرتون الرمادي',
                    value: s.boardKey,
                    items: {for (final b in boards) b.key: b.ar},
                    onChanged: (v) => _set(() => s.boardKey = v),
                  ),
                  const SizedBox(height: 10),
                  Pick<String>(
                    label: 'التغليف الخارجي',
                    value: s.coverKey,
                    items: {for (final c in covers) c.key: c.ar},
                    onChanged: (v) => _set(() => s.coverKey = v),
                  ),
                  const SizedBox(height: 10),
                  ColorRow(label: 'لون التغليف', value: s.coverColor, onChanged: (v) => _set(() => s.coverColor = v)),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('بطانة داخلية'),
                    value: s.lining,
                    onChanged: (v) => _set(() => s.lining = v),
                  ),
                  if (s.lining)
                    ColorRow(label: 'لون البطانة', value: s.liningColor, onChanged: (v) => _set(() => s.liningColor = v)),
                  const SizedBox(height: 10),
                  Pick<CornerMethod>(
                    label: 'تثبيت الزوايا',
                    value: s.cornerMethod,
                    items: cornerAr,
                    onChanged: (v) => _set(() => s.cornerMethod = v),
                  ),
                ]),
                Section(title: 'الإسفنج الداخلي', children: [
                  Pick<FoamCut>(
                    label: 'صعوبة القص',
                    value: s.foamCut,
                    items: foamCutAr,
                    onChanged: (v) => _set(() {
                      s.foamCut = v;
                      if (v != FoamCut.none) {
                        _open = 1;
                        _sim.currentState?.setOpen(1);
                      }
                    }),
                  ),
                  if (s.foamCut != FoamCut.none) ...[
                    const SizedBox(height: 10),
                    NumField(
                        label: 'سُمك الإسفنج',
                        suffix: 'سم',
                        value: s.foamThk,
                        onChanged: (v) => _set(() => s.foamThk = v.clamp(0.5, 20))),
                  ],
                  if (s.foamCut == FoamCut.simple || s.foamCut == FoamCut.medium) ...[
                    const SizedBox(height: 6),
                    Stepper2(label: 'عدد الخانات أفقياً', value: s.slotsX, max: 12, onChanged: (v) => _set(() => s.slotsX = v < 1 ? 1 : v)),
                    Stepper2(label: 'عدد الخانات عمودياً', value: s.slotsY, max: 12, onChanged: (v) => _set(() => s.slotsY = v < 1 ? 1 : v)),
                  ],
                ]),
                Section(title: 'الطباعة والشعار', children: [
                  Pick<Finish>(
                    label: 'نوع الطباعة',
                    value: s.finish,
                    items: finishAr,
                    onChanged: (v) => _set(() => s.finish = v),
                  ),
                  if (s.finish != Finish.none) ...[
                    const SizedBox(height: 10),
                    Pick<FoilWhen>(
                      label: 'متى تتم الطباعة',
                      value: s.foilWhen,
                      items: foilWhenAr,
                      onChanged: (v) => _set(() => s.foilWhen = v),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      initialValue: s.logo,
                      decoration: const InputDecoration(
                          labelText: 'نص الشعار (إذا لم تضع صورة)', isDense: true, border: OutlineInputBorder()),
                      onChanged: (v) => _set(() => s.logo = v),
                    ),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _pickLogo,
                          icon: const Icon(Icons.image_outlined),
                          label: Text(s.logoImage.isEmpty ? 'صورة شعار الزبون' : 'تغيير صورة الشعار'),
                        ),
                      ),
                      if (s.logoImage.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'حذف الصورة',
                          onPressed: () => _set(() => s.logoImage = ''),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ]),
                  ],
                ]),
                Section(title: 'الإكسسوارات (لكل علبة)', children: [
                  Stepper2(label: 'زوج مغناطيس', value: s.magnets, onChanged: (v) => _set(() => s.magnets = v)),
                  Stepper2(label: 'مفصلات', value: s.hinges, onChanged: (v) => _set(() => s.hinges = v)),
                  Stepper2(label: 'عجلات', value: s.wheels, max: 8, onChanged: (v) => _set(() => s.wheels = v)),
                  Stepper2(label: 'أقفال', value: s.clasps, onChanged: (v) => _set(() => s.clasps = v)),
                  Stepper2(label: 'مقبض', value: s.handles, max: 2, onChanged: (v) => _set(() => s.handles = v)),
                ]),
                Section(title: 'الزبون والكمية', children: [
                  TextFormField(
                    initialValue: s.client,
                    decoration: const InputDecoration(labelText: 'اسم الزبون', isDense: true, border: OutlineInputBorder()),
                    onChanged: (v) => s.client = v,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    initialValue: s.clientPhone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'هاتف الزبون', isDense: true, border: OutlineInputBorder()),
                    onChanged: (v) => s.clientPhone = v,
                  ),
                  const SizedBox(height: 10),
                  NumField(
                      label: 'الكمية',
                      integer: true,
                      value: s.qty.toDouble(),
                      onChanged: (v) => _set(() => s.qty = v.round() < 1 ? 1 : v.round())),
                ]),
                Section(title: 'تفصيل التكلفة (لعلبة واحدة)', children: [
                  for (final l in q.lines)
                    Row(children: [
                      Expanded(child: Text(l.label)),
                      Text('${fmtDA(l.perUnit)} دج', textDirection: TextDirection.ltr),
                    ]),
                  const Divider(),
                  Row(children: [
                    const Expanded(child: Text('التكلفة')),
                    Text('${fmtDA(q.unitCost)} دج', textDirection: TextDirection.ltr),
                  ]),
                  Row(children: [
                    Expanded(child: Text('الربح (${fmtNum(widget.state.prices['margin_pct'])}%)')),
                    Text('${fmtDA(q.unitPrice - q.unitCost)} دج', textDirection: TextDirection.ltr),
                  ]),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _showCutList,
                    icon: const Icon(Icons.content_cut),
                    label: const Text('قائمة قطع الكرتون'),
                  ),
                ]),
              ],
            ),
          );
    if (wide) {
      return Row(
        children: [
          Expanded(child: Column(children: [Expanded(child: viewer), openBar])),
          const VerticalDivider(width: 1),
          SizedBox(width: 470, child: Column(children: [Expanded(child: form), _summaryBar(q)])),
        ],
      );
    }
    return Column(
      children: [
        SizedBox(height: h * 0.38, child: viewer),
        openBar,
        Expanded(child: form),
        _summaryBar(q),
      ],
    );
  }

  Widget _summaryBar(Quote q) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      elevation: 8,
      color: cs.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('سعر القطعة: ${fmtDA(q.unitPrice)} دج'),
                    Text('المجموع (${q.qty}): ${fmtDA(q.total)} دج',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  ],
                ),
              ),
              IconButton.outlined(
                tooltip: 'تحويل إلى طلبية',
                onPressed: _busy ? null : _makeOrder,
                icon: const Icon(Icons.add_task),
              ),
              const SizedBox(width: 6),
              IconButton.outlined(
                tooltip: 'طباعة',
                onPressed: _busy ? null : () => _makePdf(share: false),
                icon: const Icon(Icons.print),
              ),
              const SizedBox(width: 6),
              FilledButton.icon(
                onPressed: _busy ? null : () => _makePdf(share: true),
                icon: _busy
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.picture_as_pdf),
                label: const Text('Devis PDF'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
