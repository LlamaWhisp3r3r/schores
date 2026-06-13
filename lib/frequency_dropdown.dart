// ============================================================
// frequency_dropdown.dart
// Dropdown in the AppBar top-left that lets the user switch
// between the six chore frequency lists.
//
// Implemented as a PopupMenuButton to fit cleanly in the AppBar
// leading position without needing a DropdownButton widget
// (which doesn't theme well inside AppBars on all platforms).
// ============================================================

import 'package:flutter/material.dart';
import '/chore_models.dart';
import '/app_theme.dart';

class FrequencyDropdown extends StatelessWidget {
  final ChoreFrequency selected;
  final ValueChanged<ChoreFrequency> onChanged;

  const FrequencyDropdown({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<ChoreFrequency>(
      // Show selected label + chevron in the AppBar
      onSelected: onChanged,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      color: AppTheme.waveWhite,
      elevation: 6,
      itemBuilder: (_) => ChoreFrequency.values
          .map(
            (f) => PopupMenuItem<ChoreFrequency>(
              value: f,
              child: Row(
                children: [
                  // Tick next to the currently active frequency
                  Icon(
                    f == selected ? Icons.check_circle : Icons.circle_outlined,
                    color: f == selected
                        ? AppTheme.seafoam
                        : AppTheme.driftwood.withValues(alpha: 0.4),
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    f.label,
                    style: TextStyle(
                      color: AppTheme.deepSea,
                      fontWeight: f == selected
                          ? FontWeight.w700
                          : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
      // Show selected label + chevron in the AppBar
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              selected.label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.arrow_drop_down, color: Colors.white, size: 20),
          ],
        ),
      ),
    );
  }
}
