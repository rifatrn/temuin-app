import 'package:flutter/material.dart';

import '../../core/constants/enums.dart';
import '../../core/theme/app_colors.dart';

class PreferenceChips extends StatelessWidget {
  const PreferenceChips({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final UserPreference selected;
  final ValueChanged<UserPreference> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: UserPreference.values.map((p) {
        final isSelected = p == selected;
        return ChoiceChip(
          label: Text(p.label),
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
          onSelected: (_) => onChanged(p),
        );
      }).toList(),
    );
  }
}
