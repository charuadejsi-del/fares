import 'package:flutter/material.dart';

import 'models.dart';
import 'theme.dart';

/// Champ numérique simple (accepte la virgule).
class NumField extends StatefulWidget {
  final String label;
  final double value;
  final ValueChanged<double> onChanged;
  final String? suffix;
  final bool integer;
  final bool blankZero; // champ vide tant que rien n'est saisi
  const NumField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.suffix,
    this.integer = false,
    this.blankZero = false,
  });

  @override
  State<NumField> createState() => _NumFieldState();
}

class _NumFieldState extends State<NumField> {
  late final TextEditingController _c =
      TextEditingController(text: widget.blankZero && widget.value == 0 ? '' : widget.integer ? widget.value.round().toString() : fmtNum(widget.value));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _c,
      keyboardType: TextInputType.numberWithOptions(decimal: !widget.integer),
      textDirection: TextDirection.ltr,
      decoration: InputDecoration(
        labelText: widget.label,
        suffixText: widget.suffix == null ? null : ' ${widget.suffix}',
        isDense: true,
      ),
      onChanged: (t) {
        final v = double.tryParse(t.replaceAll(',', '.').trim());
        if (v != null && v >= 0) widget.onChanged(v);
      },
    );
  }
}

/// Compteur − / + pour les accessoires.
class Stepper2 extends StatelessWidget {
  final String label;
  final int value;
  final ValueChanged<int> onChanged;
  final int max;
  const Stepper2({super.key, required this.label, required this.value, required this.onChanged, this.max = 20});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(label)),
        IconButton(
          onPressed: value > 0 ? () => onChanged(value - 1) : null,
          icon: const Icon(Icons.remove_circle_outline),
        ),
        SizedBox(width: 28, child: Text('$value', textAlign: TextAlign.center)),
        IconButton(
          onPressed: value < max ? () => onChanged(value + 1) : null,
          icon: const Icon(Icons.add_circle_outline),
        ),
      ],
    );
  }
}

class Section extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const Section({super.key, required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Carte à choisir (dessin + texte).
class ChoiceTile extends StatelessWidget {
  final bool selected;
  final VoidCallback onTap;
  final String title;
  final String? subtitle;
  final Widget? art;
  const ChoiceTile({super.key, required this.selected, required this.onTap, required this.title, this.subtitle, this.art});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? const Color(0xFF3A271B) : C.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: selected ? C.copper : Colors.transparent, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (art != null) ...[art!, const SizedBox(height: 10)],
              Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: selected ? C.copperSoft : C.text)),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(subtitle!, style: const TextStyle(fontSize: 13, height: 1.5, color: C.muted)),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Liste déroulante avec libellé.
class Pick<T> extends StatelessWidget {
  final String label;
  final T value;
  final Map<T, String> items;
  final ValueChanged<T> onChanged;
  const Pick({super.key, required this.label, required this.value, required this.items, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: InputDecoration(labelText: label, isDense: true),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          isDense: true,
          items: [
            for (final e in items.entries) DropdownMenuItem<T>(value: e.key, child: Text(e.value)),
          ],
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }
}

const List<int> palette = [
  0xFF111111, 0xFF2B2B2B, 0xFFF5F5F0, 0xFFE8541E, 0xFFC62828, 0xFF8E1B3A,
  0xFF1B3A6B, 0xFF0F5132, 0xFF5D4037, 0xFFD4AF37, 0xFFB0BEC5, 0xFFF8BBD0,
];

class ColorRow extends StatelessWidget {
  final String label;
  final int value;
  final ValueChanged<int> onChanged;
  final List<int> extra; // couleurs lues sur la photo
  const ColorRow({super.key, required this.label, required this.value, required this.onChanged, this.extra = const []});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: C.muted)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in {if (!palette.contains(value) && !extra.contains(value)) value, ...extra, ...palette})
              GestureDetector(
                onTap: () => onChanged(c),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Color(c),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: c == value ? C.copper : C.line,
                      width: c == value ? 4 : 1,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
