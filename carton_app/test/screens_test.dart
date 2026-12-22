// Parcourt les écrans sur une taille de téléphone et enregistre une image de chacun
// (build/shots). Échoue si un écran déborde ou lève une erreur.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:carton_3d/app_state.dart';
import 'package:carton_3d/expert.dart';
import 'package:carton_3d/expert_result.dart';
import 'package:carton_3d/expert_screen.dart';
import 'package:carton_3d/main.dart';
import 'package:carton_3d/models.dart';
import 'package:carton_3d/pricing.dart';
import 'package:carton_3d/production.dart';
import 'package:carton_3d/theme.dart';
import 'package:carton_3d/yield_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _root = GlobalKey();

Future<void> _fonts() async {
  final f = FontLoader('Plex');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    f.addFont(File('assets/fonts/IBMPlexSansArabic-$w.ttf').readAsBytes().then((b) => ByteData.sublistView(b)));
  }
  await f.load();
  final root = Platform.environment['FLUTTER_ROOT'];
  final icons = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) {
    await (FontLoader('MaterialIcons')..addFont(icons.readAsBytes().then((b) => ByteData.sublistView(b)))).load();
  }
}

Future<void> _shot(WidgetTester t, String name) async {
  await t.pump(const Duration(milliseconds: 400));
  await t.runAsync(() async {
    final b = _root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 1.5);
    final d = await img.toByteData(format: ui.ImageByteFormat.png);
    final f = File('build/shots/$name.png')..createSync(recursive: true);
    f.writeAsBytesSync(d!.buffer.asUint8List());
  });
}

Widget _wrap(Widget child) => RepaintBoundary(
      key: _root,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        home: child,
      ),
    );

void main() {
  setUpAll(_fonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  void phone(WidgetTester t) {
    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  testWidgets('onglets principaux', (t) async {
    phone(t);
    final st = AppState()..stock = {'board_2': 40, 'cover_paper': 0};
    final s = BoxSpec.defaults(BoxModel.shoulder)..client = 'محل الياسمين';
    final q = computeQuote(s, st.prices);
    st.orders.add(Order(number: 'CMD-1', created: DateTime.now(), due: DateTime.now().add(const Duration(days: 4)),
        spec: s.toMap(), qty: 100, unitPrice: q.unitPrice, total: q.total, done: {'cutBoard': 100, 'cutCover': 60}));
    st.history.add(QuoteRecord(number: 'CRT-1', date: DateTime.now(), client: 'محل الياسمين', summary: 'علبة برقبة داخلية 14×14×9 سم',
        qty: 100, unitPrice: q.unitPrice, total: q.total, spec: s.toMap()));
    await t.pumpWidget(RepaintBoundary(key: _root, child: CartonApp(state: st)));
    for (var i = 0; i < 5; i++) {
      st.setTab(i);
      await _shot(t, 'tab$i');
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('expert : du début à la fiche', (t) async {
    phone(t);
    final st = AppState();
    await t.pumpWidget(_wrap(ExpertScreen(state: st)));
    await _shot(t, 'expert0');
    await t.tap(find.text('أكمل بدون صور'));
    await _shot(t, 'expert1');
    await t.tap(find.text('التالي')); // mesures vides : on reste sur la page
    await t.pump();
    expect(find.text('اكتب القياسات'), findsOneWidget);
    final f = find.byType(TextField);
    await t.enterText(f.at(0), '30');
    await t.enterText(f.at(1), '25');
    await t.enterText(f.at(2), '12');
    await t.pump(const Duration(seconds: 5));
    await t.tap(find.text('التالي'));
    await _shot(t, 'expert2');
    await t.tap(find.text('درج يُسحب'));
    for (var i = 3; i < 7; i++) {
      await t.tap(find.text('التالي'));
      await _shot(t, 'expert$i');
    }
    await t.tap(find.text('ذهبي لامع'));
    await t.pump();
    expect(find.text('حلّل العلبة'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('cage de mesure sur une photo', (t) async {
    phone(t);
    final bytes = File('test/data/box.jpg').readAsBytesSync();
    final photo = (await t.runAsync(() => BoxPhoto.load(bytes)))!;
    expect(photo.aspect, closeTo(640 / 480, 0.02));
    // boîte orange : la couleur lue doit être orange
    final c = Color(dominantColors(photo.rgba, photo.w, photo.h).first);
    expect(c.r > c.g && c.g > c.b, isTrue);
    var pts = const [Offset(.5, .45), Offset(.8, .35), Offset(.2, .35), Offset(.5, .8), Offset(.5, .25), Offset(.8, .65), Offset(.2, .65)];
    await t.pumpWidget(_wrap(Scaffold(
      body: Center(
        child: AspectRatio(
          aspectRatio: photo.aspect,
          child: StatefulBuilder(
              builder: (c, set) => CornerCage(bytes: bytes, points: pts, onChanged: (v) => set(() => pts = v))),
        ),
      ),
    )));
    await t.runAsync(() => precacheImage(MemoryImage(bytes), _root.currentContext!));
    final box = t.getRect(find.byType(CornerCage));
    await t.dragFrom(box.topLeft + Offset(box.width * .8, box.height * .35), const Offset(-30, 10));
    await _shot(t, 'cage');
    expect(pts[1].dx, lessThan(.8));
    expect(t.takeException(), isNull);
  });

  testWidgets('rendement par feuille', (t) async {
    phone(t);
    await t.pumpWidget(_wrap(YieldScreen(state: AppState(), spec: BoxSpec.defaults(BoxModel.magnetic))));
    for (var i = 0; i < 40 && find.byType(SegmentedButton<bool>).evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
      await t.pump();
    }
    await _shot(t, 'yield0');
    for (var i = 1; i < 6; i++) {
      await t.drag(find.byType(ListView).first, const Offset(0, -560));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 700)));
      await _shot(t, 'yield$i');
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('fiche de l\'expert', (t) async {
    phone(t);
    final st = AppState();
    final r = analyzeBox(
        ExpertInput()
          ..model = BoxModel.drawer
          ..l = 30
          ..w = 25
          ..h = 12
          ..qty = 50
          ..finish = Finish.goldFoil
          ..coverColor = 0xFF0F5132,
        st.prices);
    await t.pumpWidget(_wrap(ExpertResultScreen(state: st, result: r)));
    await t.runAsync(() => Future<void>.delayed(const Duration(seconds: 2)));
    await _shot(t, 'result0');
    for (var i = 1; i < 5; i++) {
      await t.drag(find.byType(ListView).first, const Offset(0, -420));
      await _shot(t, 'result$i');
    }
    expect(t.takeException(), isNull);
  });
}
