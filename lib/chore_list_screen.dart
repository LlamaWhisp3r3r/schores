// ============================================================
// chore_list_screen.dart
// The main screen of the app showing the chore list.
//
// Layout:
//   AppBar
//     leading:  FrequencyDropdown (switches the displayed list)
//     title:    App name "Shores"
//     actions:  Settings icon → SettingsScreen
//   Body:
//     ProgressHeader (completed/total bar)
//     ListView of ChoreListItem widgets
//     Empty-state if no chores yet
// ============================================================

import 'package:flutter/material.dart';
import '/app_state.dart';
import '/chore_list_item.dart';
import '/frequency_dropdown.dart';
import '/progress_header.dart';
import '/app_theme.dart';
import '/settings_screen.dart';

class ChoreListScreen extends StatelessWidget {
  final AppState appState;

  const ChoreListScreen({super.key, required this.appState});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appState,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            // ---- Frequency Dropdown (top left) ----
            leading: FrequencyDropdown(
              selected: appState.selectedFrequency,
              onChanged: (freq) => appState.changeFrequency(freq),
            ),
            // Expand the leading widget to fit the dropdown label
            leadingWidth: 160,

            // ---- App Title ----
            title: const Text('🌊 Shores'),

            // ---- Settings Icon (top right) ----
            actions: [
              IconButton(
                icon: const Icon(Icons.settings_outlined),
                tooltip: 'Settings',
                onPressed: () => _openSettings(context),
              ),
              const SizedBox(width: 4),
            ],
          ),

          // ---- Refresh via pull-to-refresh ----
          body: RefreshIndicator(
            color: AppTheme.oceanBlue,
            onRefresh: () => appState.refreshChores(),
            child: _buildBody(context),
          ),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context) {
    // ---- Loading ----
    if (appState.isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.oceanBlue),
      );
    }

    // ---- Error ----
    if (appState.error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: AppTheme.coralRed, size: 48),
              const SizedBox(height: 16),
              Text(
                appState.error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppTheme.driftwood),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: appState.refreshChores,
                child: const Text('Try Again'),
              ),
            ],
          ),
        ),
      );
    }

    final chores = appState.chores;

    // ---- Empty State ----
    if (chores.isEmpty) {
      return ListView(
        // Wrapping in ListView allows pull-to-refresh even on empty
        children: [
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.6,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('🏖️', style: TextStyle(fontSize: 64)),
                const SizedBox(height: 16),
                Text(
                  'No ${appState.selectedFrequency.label.toLowerCase()} chores yet.',
                  style: const TextStyle(
                    fontSize: 16,
                    color: AppTheme.driftwood,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Add chores in Settings or pull down to refresh.',
                  style: TextStyle(fontSize: 13, color: AppTheme.driftwood),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      );
    }

    // ---- Chore List ----
    return CustomScrollView(
      slivers: [
        // Progress header as a non-scrolling pinned sliver
        SliverToBoxAdapter(
          child: ProgressHeader(
            completed: appState.completedCount,
            total: appState.totalCount,
            frequencyLabel: appState.selectedFrequency.label,
          ),
        ),

        // List of chore items
        SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final chore = chores[index];
              return ChoreListItem(
                chore: chore,
                onToggle: (c) => appState.toggleChore(c),
              );
            },
            childCount: chores.length,
          ),
        ),

        // Bottom padding so the last item isn't hidden behind FAB / nav bar
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }

  void _openSettings(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SettingsScreen(appState: appState),
      ),
    );
  }
}
