import 'package:flutter/material.dart';

import 'app_state.dart';
import 'models.dart';

class HistoryScreen extends StatelessWidget {
  final AppState state;
  const HistoryScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final h = state.history;
    if (h.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('لا يوجد devis بعد.\nكل devis تنشئه يُحفظ هنا تلقائياً.', textAlign: TextAlign.center),
        ),
      );
    }
    String two(int v) => v.toString().padLeft(2, '0');
    return ListView.separated(
      itemCount: h.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (ctx, i) {
        final r = h[i];
        return ListTile(
          title: Text(r.client.isEmpty ? 'بدون اسم' : r.client),
          subtitle: Text('${r.summary}\n${r.number} • ${two(r.date.day)}/${two(r.date.month)}/${r.date.year} • ${r.qty} قطعة'),
          isThreeLine: true,
          trailing: Text('${fmtDA(r.total)} دج', style: const TextStyle(fontWeight: FontWeight.bold)),
          onTap: () => state.openSpec(BoxSpec.fromMap(r.spec)),
          onLongPress: () async {
            final ok = await showDialog<bool>(
              context: ctx,
              builder: (c) => AlertDialog(
                title: const Text('حذف هذا الـ devis من السجل؟'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
                  FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('حذف')),
                ],
              ),
            );
            if (ok == true) await state.removeHistory(r);
          },
        );
      },
    );
  }
}
