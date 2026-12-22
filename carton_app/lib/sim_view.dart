import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_windows/webview_windows.dart' as win;

import 'models.dart';
import 'pricing.dart';
import 'production.dart';

/// Données envoyées au moteur 3D (assets/sim/sim.js).
Map<String, dynamic> simPayload(BoxSpec s, Prices p, {Map<String, int>? counts}) => {
      ...s.toMap(),
      't': boardOf(s.boardKey).thickness,
      'trays': [for (final t in traysFor(s)) {'l': t.l, 'w': t.w, 'h': t.h}],
      'cs': _cs(s),
      'sheets': {
        'board': [p['sheet_board_w'], p['sheet_board_h']],
        'cover': [p['sheet_cover_w'], p['sheet_cover_h']],
        'foam': [p['sheet_foam_w'], p['sheet_foam_h']],
      },
      'counts': counts,
    };

Map<String, double> _cs(BoxSpec s) {
  final c = caseDims(s);
  return {'lc': c.lc, 'wc': c.wc, 'hc': c.hc, 'g': c.g};
}

/// Nombre de feuilles par matière pour toute la commande (d'après le plan de découpe).
Map<String, int> sheetCounts(List<CutPlan> plans) {
  final m = <String, int>{};
  for (final pl in plans) {
    final k = pl.job.stockKey;
    final key = k.startsWith('board')
        ? 'board'
        : k.startsWith('cover')
            ? 'cover'
            : k == 'lining_paper'
                ? 'lining'
                : 'foam';
    m[key] = (m[key] ?? 0) + pl.result.sheetCount;
  }
  return m;
}

Future<Map<String, int>> _countsAsync(BoxSpec s, int qty, Prices p) =>
    Isolate.run(() => sheetCounts(computePlans(s, qty, p)));

/// Vue 3D. mode « final » : la boîte finie (ouverture pilotée par Flutter) ;
/// mode « sim » : simulateur de fabrication pas à pas.
class SimView extends StatefulWidget {
  final BoxSpec spec;
  final Prices prices;
  final String mode;
  final String start;
  final Map<String, int>? counts;
  const SimView({
    super.key,
    required this.spec,
    required this.prices,
    this.mode = 'final',
    this.start = '',
    this.counts,
  });

  @override
  State<SimView> createState() => SimViewState();
}

class SimViewState extends State<SimView> {
  static final bool _isWin = Platform.isWindows;
  static final bool _test = Platform.environment.containsKey('FLUTTER_TEST'); // pas de WebView en test
  WebViewController? _c; // Android
  win.WebviewController? _w; // Windows (WebView2)
  bool _ready = false;
  bool _winReady = false;
  String? _error;
  Timer? _debounce;
  double _open = 0;
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    if (_test) return;
    if (_isWin) {
      _initWindows();
    } else {
      _c = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(const Color(0xFF17191D))
        ..setNavigationDelegate(NavigationDelegate(onPageFinished: (_) => _init()))
        ..loadFlutterAsset('assets/sim/index.html');
    }
  }

  Future<void> _initWindows() async {
    final c = win.WebviewController();
    _w = c;
    try {
      await c.initialize();
      await c.setBackgroundColor(const Color(0xFF17191D));
      await c.setPopupWindowPolicy(win.WebviewPopupWindowPolicy.deny);
      _sub = c.loadingState.listen((st) {
        if (st == win.LoadingState.navigationCompleted) _init();
      });
      final exeDir = File(Platform.resolvedExecutable).parent.path;
      final page = File('$exeDir${Platform.pathSeparator}data${Platform.pathSeparator}flutter_assets'
          '${Platform.pathSeparator}assets${Platform.pathSeparator}sim${Platform.pathSeparator}index.html');
      await c.loadUrl(Uri.file(page.path).toString());
      if (mounted) setState(() => _winReady = true);
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'تعذر تشغيل عارض الـ 3D (WebView2). ثبّت Microsoft Edge WebView2 Runtime ثم أعد فتح التطبيق.\n$e');
      }
    }
  }

  @override
  void didUpdateWidget(covariant SimView old) {
    super.didUpdateWidget(old);
    if (!identical(old.spec, widget.spec)) refresh();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _sub?.cancel();
    _w?.dispose();
    super.dispose();
  }

  Future<void> _run(String js) async {
    if (_isWin) {
      await _w?.executeScript(js);
    } else {
      await _c?.runJavaScript(js);
    }
  }

  String _json() => jsonEncode(jsonEncode(simPayload(widget.spec, widget.prices, counts: widget.counts)));

  Future<void> _init() async {
    if (_ready) return;
    _ready = true;
    try {
      await _run("app.init(${_json()}, '${widget.mode}', '${widget.start}')");
      if (_open > 0) await _run('app.setOpen($_open)');
    } catch (e) {
      debugPrint('SimView init: $e');
    }
  }

  /// À appeler après une modification de la boîte (regroupé toutes les 250 ms).
  void refresh() {
    if (!_ready) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      _run('app.setSpec(${_json()})').catchError((_) {});
    });
  }

  void setOpen(double v) {
    _open = v;
    if (_ready) _run('app.setOpen(${v.toStringAsFixed(3)})').catchError((_) {});
  }

  /// Image PNG de la vue 3D (pour le devis).
  Future<Uint8List?> snapshot() async {
    if (!_ready) return null;
    try {
      final Object? r = _isWin
          ? await _w!.executeScript('app.snapshot()')
          : await _c!.runJavaScriptReturningResult('app.snapshot()');
      var s = r.toString();
      if (s.startsWith('"')) s = jsonDecode(s) as String;
      final i = s.indexOf(',');
      if (i < 0) return null;
      return base64Decode(s.substring(i + 1));
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_test) return const ColoredBox(color: Color(0xFF2A2E34));
    if (_error != null) {
      return Center(child: Padding(padding: const EdgeInsets.all(16), child: Text(_error!, textAlign: TextAlign.center)));
    }
    if (_isWin) {
      if (!_winReady || _w == null) return const Center(child: CircularProgressIndicator());
      return win.Webview(_w!);
    }
    return WebViewWidget(
      controller: _c!,
      gestureRecognizers: {Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer())},
    );
  }
}

/// Écran plein du simulateur de fabrication.
class SimulatorScreen extends StatefulWidget {
  final BoxSpec spec;
  final Prices prices;
  final String start;
  final int? qty;
  const SimulatorScreen({super.key, required this.spec, required this.prices, this.start = '', this.qty});

  @override
  State<SimulatorScreen> createState() => _SimulatorScreenState();
}

class _SimulatorScreenState extends State<SimulatorScreen> {
  Map<String, int>? _counts;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    final s = widget.spec.clone();
    final p = Prices(Map.of(widget.prices.values));
    _countsAsync(s, widget.qty ?? s.qty, p).then((c) {
      if (mounted) setState(() { _counts = c; _loaded = true; });
    }).catchError((_) {
      if (mounted) setState(() => _loaded = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.spec.clone();
    if (widget.qty != null) s.qty = widget.qty!;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: Text('تصنيع ${modelAr[s.model]}')),
        body: !_loaded
            ? const Center(child: CircularProgressIndicator())
            : SafeArea(
                top: false,
                child: SimView(spec: s, prices: widget.prices, mode: 'sim', start: widget.start, counts: _counts),
              ),
      ),
    );
  }
}

/// Étape du simulateur correspondant à chaque étape de production.
const Map<Stage, String> stageSim = {
  Stage.cutBoard: 'cutBoard',
  Stage.cutCover: 'cutCover',
  Stage.printing: 'foilBefore,foilAfter',
  Stage.cutFoam: 'cutFoam',
  Stage.assemble: 'base',
  Stage.wrap: 'glue',
  Stage.foam: 'foamIn',
  Stage.accessories: 'acc,stand,caseBuild',
  Stage.qc: 'qc',
  Stage.delivery: 'final',
};
