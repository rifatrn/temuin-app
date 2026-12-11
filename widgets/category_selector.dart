import 'package:flutter/material.dart';

import '../constants/enums.dart';
import '../theme/app_colors.dart';

class CategorySelector extends StatelessWidget {
  const CategorySelector({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final ItemCategory? selected;
  final ValueChanged<ItemCategory> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: ItemCategory.values.map((c) {
        final isSelected = c == selected;
        return ChoiceChip(
          avatar: Icon(
            c.icon,
            size: 18,
            color: isSelected ? Colors.white : AppColors.amalfiTile,
          ),
          label: Text(c.label),
          selected: isSelected,
          showCheckmark: false,
          selectedColor: AppColors.amalfiTile,
          backgroundColor: AppColors.glassFill,
          side: BorderSide(
            color: isSelected ? AppColors.amalfiTile : AppColors.glassBorder,
          ),
          labelStyle: TextStyle(
            color: isSelected ? Colors.white : AppColors.ink,
            fontWeight: FontWeight.w600,
          ),
          onSelected: (_) => onChanged(c),
        );
      }).toList(),
    );
  }
}
