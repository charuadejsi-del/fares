import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'production.dart';

class AppState extends ChangeNotifier {
  Prices prices = Prices.defaults();
  Workshop workshop = Workshop();
  List<QuoteRecord> history = [];
  List<Order> orders = [];
  Map<String, double> stock = {};
  BoxSpec spec = BoxSpec.defaults(BoxModel.magnetic);
  int tab = 0;

  Future<void> load() async {
    final sp = await SharedPreferences.getInstance();
    final p = sp.getString('prices');
    if (p != null) prices = Prices.fromJson(p);
    final w = sp.getString('workshop');
    if (w != null) workshop = Workshop.fromJson(w);
    final h = sp.getString('history');
    if (h != null) {
      try {
        history = (jsonDecode(h) as List)
            .map((e) => QuoteRecord.fromMap((e as Map).cast<String, dynamic>()))
            .toList();
      } catch (_) {}
    }
    final o = sp.getString('orders');
    if (o != null) {
      try {
        orders = (jsonDecode(o) as List)
            .map((e) => Order.fromMap((e as Map).cast<String, dynamic>()))
            .toList();
      } catch (_) {}
    }
    final st = sp.getString('stock');
    if (st != null) {
      try {
        stock = (jsonDecode(st) as Map).map((k, v) => MapEntry(k as String, (v as num).toDouble()));
      } catch (_) {}
    }
    notifyListeners();
  }

  Future<void> saveOrders() async {
    notifyListeners();
    final sp = await SharedPreferences.getInstance();
    await sp.setString('orders', jsonEncode(orders.map((e) => e.toMap()).toList()));
  }

  Future<void> addOrder(Order o) async {
    orders.insert(0, o);
    await saveOrders();
  }

  Future<void> removeOrder(Order o) async {
    orders.remove(o);
    await saveOrders();
  }

  Future<void> saveStock() async {
    notifyListeners();
    final sp = await SharedPreferences.getInstance();
    await sp.setString('stock', jsonEncode(stock));
  }

  Future<void> setStock(String key, double v) async {
    stock[key] = v;
    await saveStock();
  }

  /// Retire du stock les besoins de la commande.
  Future<void> deductStock(Order o, Map<String, double> needs) async {
    needs.forEach((k, v) => stock[k] = (stock[k] ?? 0) - v);
    o.stockDeducted = true;
    await saveStock();
    await saveOrders();
  }

  Future<void> savePrices(Prices p) async {
    prices = p;
    notifyListeners();
    final sp = await SharedPreferences.getInstance();
    await sp.setString('prices', p.toJson());
  }

  Future<void> saveWorkshop(Workshop w) async {
    workshop = w;
    notifyListeners();
    final sp = await SharedPreferences.getInstance();
    await sp.setString('workshop', w.toJson());
  }

  Future<void> _saveHistory() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString('history', jsonEncode(history.map((e) => e.toMap()).toList()));
  }

  Future<void> addHistory(QuoteRecord r) async {
    history.insert(0, r);
    if (history.length > 300) history = history.sublist(0, 300);
    notifyListeners();
    await _saveHistory();
  }

  Future<void> removeHistory(QuoteRecord r) async {
    history.remove(r);
    notifyListeners();
    await _saveHistory();
  }

  void openSpec(BoxSpec s) {
    spec = s;
    tab = 0;
    notifyListeners();
  }

  void setTab(int i) {
    tab = i;
    notifyListeners();
  }
}
