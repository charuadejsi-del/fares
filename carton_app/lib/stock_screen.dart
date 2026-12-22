import 'package:flutter/material.dart';

import 'app_state.dart';
import 'theme.dart';
import 'models.dart';
import 'production.dart';

class StockScreen extends StatelessWidget {
  final AppState state;
  const StockScreen({super.key, required this.state});

  Future<void> _edit(BuildContext context, String key, String label) async {
    final c = TextEditingController(text: fmtNum(state.stock[key] ?? 0));
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(label),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
          decoration: const InputDecoration(labelText: 'الكمية الموجودة'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('حفظ')),
        ],
      ),
    );
    final n = double.tryParse((v ?? '').replaceAll(',', '.'));
    if (n != null) await state.setStock(key, n);
  }

  @override
  Widget build(BuildContext context) {
    final entries = stockItems.entries.toList();
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text('اضغط على أي مادة لإدخال الكمية. عند «بدء الإنتاج» تُخصم المواد تلقائياً حسب مخطط القص.',
              style: TextStyle(color: C.muted)),
        ),
        for (final e in entries)
          Builder(builder: (context) {
            final q = state.stock[e.key] ?? 0;
            final low = q <= 0;
            return ListTile(
              title: Text(e.value.$1),
              subtitle: Text(e.value.$2 == 'ورقة' ? 'بالأوراق' : 'بال${e.value.$2}', style: const TextStyle(color: C.muted)),
              onTap: () => _edit(context, e.key, e.value.$1),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  onPressed: () => state.setStock(e.key, q - 1),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                SizedBox(
                  width: 64,
                  child: Text('${fmtNum(q)} ${e.value.$2}',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontWeight: FontWeight.bold, color: low ? C.bad : null)),
                ),
                IconButton(
                  onPressed: () => state.setStock(e.key, q + 1),
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ]),
            );
          }),
      ],
    );
  }
}
