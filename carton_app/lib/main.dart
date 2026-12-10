import 'package:flutter/material.dart';

import 'app_state.dart';
import 'design_screen.dart';
import 'history_screen.dart';
import 'orders_screen.dart';
import 'settings_screen.dart';
import 'stock_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState();
  await state.load();
  runApp(CartonApp(state: state));
}

class CartonApp extends StatelessWidget {
  final AppState state;
  const CartonApp({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Carton 3D',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFFB8860B),
        useMaterial3: true,
      ),
      builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: ListenableBuilder(
        listenable: state,
        builder: (context, _) => HomePage(state: state),
      ),
    );
  }
}

class HomePage extends StatelessWidget {
  final AppState state;
  const HomePage({super.key, required this.state});

  static const _titles = ['محاكي العلب 3D', 'الطلبيات والإنتاج', 'المخزون', 'سجل الـ devis', 'الأسعار والإعدادات'];

  @override
  Widget build(BuildContext context) {
    final pages = [
      DesignScreen(state: state),
      OrdersScreen(state: state),
      StockScreen(state: state),
      HistoryScreen(state: state),
      SettingsScreen(state: state),
    ];
    const dest = [
      (Icons.view_in_ar, 'التصميم'),
      (Icons.precision_manufacturing, 'الإنتاج'),
      (Icons.inventory, 'المخزون'),
      (Icons.history, 'السجل'),
      (Icons.settings, 'الإعدادات'),
    ];
    final body = IndexedStack(index: state.tab, children: pages);
    if (MediaQuery.of(context).size.width >= 900) {
      return Scaffold(
        appBar: AppBar(title: Text('Carton 3D — ${_titles[state.tab]}')),
        body: Row(children: [
          NavigationRail(
            selectedIndex: state.tab,
            onDestinationSelected: state.setTab,
            labelType: NavigationRailLabelType.all,
            destinations: [
              for (final d in dest) NavigationRailDestination(icon: Icon(d.$1), label: Text(d.$2)),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: body),
        ]),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(_titles[state.tab])),
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: state.tab,
        onDestinationSelected: state.setTab,
        destinations: [
          for (final d in dest) NavigationDestination(icon: Icon(d.$1), label: d.$2),
        ],
      ),
    );
  }
}
