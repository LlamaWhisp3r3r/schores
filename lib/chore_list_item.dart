// ============================================================
// chore_list_item.dart
// A single row in the chore list.
//
// Layout:  [ Checkbox ] [ Chore Name (flex) ] [ Person Name ]
//
// • Checkbox on the far left toggles completion
// • Chore name fills available horizontal space (handles long names)
// • Person name right-aligned, muted colour
// • Completed chores show strikethrough on the name
// ============================================================

import 'package:flutter/material.dart';
import '/chore_models.dart';
import '/app_theme.dart';

class ChoreListItem extends StatelessWidget {
  final AssignedChore chore;
  final ValueChanged<AssignedChore> onToggle;

  const ChoreListItem({
    super.key,
    required this.chore,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isCompleted = chore.isCompleted;

    return Card(
      // Card handles elevation and rounded corners via AppTheme.light.cardTheme
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => onToggle(chore),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          child: Row(
            children: [
              // ---- Checkbox ----
              Checkbox(
                value: isCompleted,
                onChanged: (_) => onToggle(chore),
                // Theme fills in colours via AppTheme checkboxTheme
              ),

              const SizedBox(width: 8),

              // ---- Chore Name ----
              Expanded(
                child: Text(
                  chore.name,
                  style: isCompleted
                      ? AppTextStyles.choresCompleted.copyWith(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                        )
                      : AppTextStyles.choreTitle.copyWith(
                          color: theme.colorScheme.onSurface,
                        ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),

              const SizedBox(width: 12),

              // ---- Assigned Person ----
              Text(
                chore.assignedTo,
                style: AppTextStyles.assignedTo.copyWith(
                  color: isCompleted
                      ? theme.colorScheme.onSurface.withValues(alpha: 0.3)
                      : AppTheme.driftwood,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
