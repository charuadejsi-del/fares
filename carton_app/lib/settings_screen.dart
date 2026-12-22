import 'package:flutter/material.dart';

import 'app_state.dart';
import 'theme.dart';
import 'models.dart';
import 'widgets.dart';

class SettingsScreen extends StatefulWidget {
  final AppState state;
  const SettingsScreen({super.key, required this.state});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late Map<String, double> _p = Map.of(widget.state.prices.values);
  late final _name = TextEditingController(text: widget.state.workshop.name);
  late final _phone = TextEditingController(text: widget.state.workshop.phone);
  late final _addr = TextEditingController(text: widget.state.workshop.address);
  int _gen = 0;
  late Prices _seen = widget.state.prices;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _addr.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await widget.state.savePrices(Prices(Map.of(_p)));
    await widget.state.saveWorkshop(Workshop(name: _name.text.trim(), phone: _phone.text.trim(), address: _addr.text.trim()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ الإعدادات')));
  }

  Future<void> _reset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('إرجاع الأسعار الافتراضية؟'),
        content: const Text('ستُستبدل كل الأسعار التي عدّلتها بالأسعار الافتراضية.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('إرجاع')),
        ],
      ),
    );
    if (ok == true) {
      setState(() {
        _p = Map.of(Prices.defaults().values);
        _gen++;
      });
      await _save();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Un autre écran a changé les formats : on repart des valeurs à jour.
    if (!identical(_seen, widget.state.prices)) {
      _seen = widget.state.prices;
      _p = Map.of(_seen.values);
      _gen++;
    }
    final sections = <String>[];
    for (final f in priceFields) {
      if (!sections.contains(f.section)) sections.add(f.section);
    }
    return KeyedSubtree(
      key: ValueKey(_gen),
      child: ListView(
        padding: const EdgeInsets.only(bottom: 90),
        children: [
          Section(title: 'معلومات الورشة (تظهر في الـ devis)', children: [
            TextField(controller: _name, decoration: const InputDecoration(labelText: 'اسم الورشة', isDense: true)),
            const SizedBox(height: 10),
            TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'الهاتف', isDense: true)),
            const SizedBox(height: 10),
            TextField(controller: _addr, decoration: const InputDecoration(labelText: 'العنوان', isDense: true)),
          ]),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text('الأسعار أدناه افتراضية وتقريبية، عدّلها حسب أسعارك الحقيقية.',
                style: TextStyle(color: C.muted)),
          ),
          for (final sec in sections)
            Section(title: sec, children: [
              for (final f in priceFields.where((e) => e.section == sec))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: NumField(
                    label: f.label,
                    suffix: f.unit,
                    value: _p[f.key] ?? f.def,
                    onChanged: (v) => _p[f.key] = v,
                  ),
                ),
            ]),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Expanded(
                child: FilledButton.icon(onPressed: _save, icon: const Icon(Icons.save), label: const Text('حفظ')),
              ),
              const SizedBox(width: 10),
              OutlinedButton(onPressed: _reset, child: const Text('الأسعار الافتراضية')),
            ]),
          ),
        ],
      ),
    );
  }
}
