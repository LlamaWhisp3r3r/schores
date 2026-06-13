// ============================================================
// progress_header.dart
// A compact progress banner shown at the top of the chore list.
// Displays completed / total and a linear progress bar.
// ============================================================

import 'package:flutter/material.dart';
import '/app_theme.dart';

class ProgressHeader extends StatelessWidget {
  final int completed;
  final int total;
  final String frequencyLabel;

  const ProgressHeader({
    super.key,
    required this.completed,
    required this.total,
    required this.frequencyLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = total == 0 ? 0.0 : completed / total;
    final allDone = total > 0 && completed == total;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: allDone
            ? AppTheme.seafoam.withValues(alpha: 0.15)
            : theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: allDone
              ? AppTheme.seafoam.withValues(alpha: 0.5)
              : theme.colorScheme.outline.withValues(alpha: 0.15),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                allDone
                    ? '🎉 All $frequencyLabel chores done!'
                    : '$frequencyLabel Chores',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: allDone ? AppTheme.seafoam : AppTheme.deepSea,
                ),
              ),
              Text(
                '$completed / $total',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: allDone ? AppTheme.seafoam : AppTheme.driftwood,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: AppTheme.driftwood.withValues(alpha: 0.15),
              valueColor: AlwaysStoppedAnimation<Color>(
                allDone ? AppTheme.seafoam : AppTheme.oceanBlue,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
