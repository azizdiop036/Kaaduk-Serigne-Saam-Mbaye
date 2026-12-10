import 'package:flutter/material.dart';

import '../core/theme.dart';

class CategoryChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const CategoryChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentOf(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        // Light mode: a soft, see-through gold (same as the bottom bar's
        // selected pill) instead of solid gold.
        selectedColor: dark ? accent : accent.withValues(alpha: 0.25),
        side: BorderSide(
            color: selected ? accent : accent.withValues(alpha: 0.35)),
        labelStyle: TextStyle(
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? AppTheme.primary : null,
        ),
        onSelected: (_) => onTap(),
      ),
    );
  }
}
