import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

class AppState extends ChangeNotifier {
  Prices prices = Prices.defaults();
  Workshop workshop = Workshop();
  List<QuoteRecord> history = [];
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
    notifyListeners();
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
