// ============================================================
// chore_service.dart
// Business logic for chore generation and period calculation.
//
// Key responsibilities:
//   • Determine the canonical "period start" date for each frequency
//   • Randomly assign chores from the master list to people, balanced equally
//   • Decide whether generation is needed for today
//   • Coordinate with DatabaseService to persist results
// ============================================================

import 'dart:math';
import '/chore_models.dart';
import 'database_service.dart';

class ChoreService {
  // Private singleton
  ChoreService._();
  static final ChoreService instance = ChoreService._();

  final _db = DatabaseService.instance;
  final _rng = Random();

  // ------------------------------------
  // Period Start Calculation
  // ------------------------------------

  /// Returns the canonical start date for the current period of [frequency].
  /// This is the date used to key the assigned_chores table.
  ///
  /// • Daily   → today (midnight)
  /// • Weekly  → most recent Sunday (start of ISO week in practice = Sunday)
  /// • Monthly → 1st of current month
  /// • Quarterly → 1st of current quarter (Jan, Apr, Jul, Oct)
  /// • Bi-Yearly → 1st of current half (Jan or Jul)
  /// • Yearly  → 1st January of current year
  DateTime periodStartFor(ChoreFrequency frequency, [DateTime? reference]) {
    final now = reference ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day); // strip time

    switch (frequency) {
      case ChoreFrequency.daily:
        return today;

      case ChoreFrequency.weekly:
        // Sunday = weekday 7 in Dart (Monday = 1).
        final daysFromSunday = today.weekday % 7; // 0 on Sunday
        return today.subtract(Duration(days: daysFromSunday));

      case ChoreFrequency.monthly:
        return DateTime(now.year, now.month, 1);

      case ChoreFrequency.quarterly:
        // Q1: Jan-Mar, Q2: Apr-Jun, Q3: Jul-Sep, Q4: Oct-Dec
        final quarterStartMonth = ((now.month - 1) ~/ 3) * 3 + 1;
        return DateTime(now.year, quarterStartMonth, 1);

      case ChoreFrequency.biYearly:
        // H1: Jan-Jun, H2: Jul-Dec
        final halfStartMonth = now.month <= 6 ? 1 : 7;
        return DateTime(now.year, halfStartMonth, 1);

      case ChoreFrequency.yearly:
        return DateTime(now.year, 1, 1);
    }
  }

  /// Returns true if today is a generation day for [frequency].
  /// Used by the scheduler to skip unnecessary checks.
  bool isGenerationDay(ChoreFrequency frequency, [DateTime? reference]) {
    final now = reference ?? DateTime.now();
    switch (frequency) {
      case ChoreFrequency.daily:
        return true; // Every day
      case ChoreFrequency.weekly:
        return now.weekday == DateTime.sunday;
      case ChoreFrequency.monthly:
        return now.day == 1;
      case ChoreFrequency.quarterly:
        return now.day == 1 && [1, 4, 7, 10].contains(now.month);
      case ChoreFrequency.biYearly:
        return now.day == 1 && [1, 7].contains(now.month);
      case ChoreFrequency.yearly:
        return now.day == 1 && now.month == 1;
    }
  }

  // ------------------------------------
  // Chore Generation
  // ------------------------------------

  /// Generates and persists chores for [frequency] if they don't already exist
  /// for the current period.  Returns the generated list (or existing list).
  ///
  /// [forceRegenerate] – if true, deletes existing assignments and recreates.
  Future<List<AssignedChore>> generateChoresIfNeeded(
    ChoreFrequency frequency,
    AppSettings settings, {
    bool forceRegenerate = false,
  }) async {
    final periodStart = periodStartFor(frequency);

    if (forceRegenerate) {
      await _db.deleteChoresForPeriod(frequency, periodStart);
    }

    final alreadyExists = await _db.choresExistForPeriod(frequency, periodStart);
    if (alreadyExists) {
      // Return existing assignments without regenerating
      return _db.getChoresForPeriod(frequency, periodStart);
    }

    // Pull the master chore list for this frequency from settings.
    final masterList = List<String>.from(settings.choresForFrequency(frequency));

    if (masterList.isEmpty || settings.people.isEmpty) {
      return [];
    }

    // Shuffle master list for random ordering.
    masterList.shuffle(_rng);

    // Assign chores equally across people using round-robin.
    // This guarantees balanced distribution (within ±1 chore per person)
    // while still being random because the list is already shuffled.
    final people = List<String>.from(settings.people);
    final assignments = <AssignedChore>[];

    for (var i = 0; i < masterList.length; i++) {
      final person = people[i % people.length];
      assignments.add(AssignedChore(
        name: masterList[i],
        frequency: frequency,
        assignedTo: person,
        periodStart: periodStart,
      ));
    }

    // Persist to database.
    await _db.insertAssignedChores(assignments);

    return assignments;
  }

  /// Convenience: run generation for ALL frequencies that are due today.
  /// Returns a map of frequency → generated chores for each due frequency.
  /// Called by the background worker and on app startup.
  Future<Map<ChoreFrequency, List<AssignedChore>>> generateAllDueChores(
    AppSettings settings,
  ) async {
    final results = <ChoreFrequency, List<AssignedChore>>{};

    for (final frequency in ChoreFrequency.values) {
      if (isGenerationDay(frequency)) {
        final chores = await generateChoresIfNeeded(frequency, settings);
        if (chores.isNotEmpty) {
          results[frequency] = chores;
        }
      }
    }

    return results;
  }

  /// Load the current period's chores for display (does NOT regenerate).
  Future<List<AssignedChore>> loadCurrentChores(
    ChoreFrequency frequency,
  ) async {
    final periodStart = periodStartFor(frequency);
    return _db.getChoresForPeriod(frequency, periodStart);
  }

  /// Toggle completion status on a chore and persist.
  Future<void> toggleChoreCompletion(AssignedChore chore) async {
    if (chore.id == null) return;
    await _db.updateChoreCompletion(chore.id!, !chore.isCompleted);
  }

  // ------------------------------------
  // Priority Notification Logic
  // ------------------------------------

  /// Given a set of frequencies that fired today, return only the highest-
  /// priority one (the one whose notification should actually be sent).
  /// This implements the "longer period = higher priority" rule.
  ChoreFrequency? highestPriorityFrequency(
    Iterable<ChoreFrequency> dueFrequencies,
  ) {
    if (dueFrequencies.isEmpty) return null;
    return dueFrequencies.reduce(
      (a, b) => a.priority > b.priority ? a : b,
    );
  }
}
