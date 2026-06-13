// ============================================================
// background_service.dart
// Background task orchestration via the workmanager package.
//
// Registers a periodic background task that:
//   1. Loads settings from SQLite
//   2. Generates chores for any frequency due today
//   3. Fires the appropriate notification (highest-priority frequency)
//
// The task runs once per day. Workmanager handles the OS-level
// scheduling on both Android (WorkManager) and iOS (BGTaskScheduler).
// ============================================================

import 'package:workmanager/workmanager.dart';
import '/chore_models.dart';
import 'database_service.dart';
import 'chore_service.dart';
import 'notification_service.dart';

// ------------------------------------
// Task name constants
// ------------------------------------
// Stable identifiers for registered tasks – changing these
// would deregister existing tasks without cancelling them.
const String kDailyChoreTask = 'shores_daily_chore_task';
const String kDailyChoreTaskTag = 'shores_daily';

// ------------------------------------
// Top-level callback (required by workmanager)
// ------------------------------------
// Must be a top-level function so the background isolate can call it.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    if (taskName == kDailyChoreTask) {
      await _runDailyChoreTask();
    }
    return Future.value(true);
  });
}

/// Core logic for the background chore-generation task.
/// Runs in a separate isolate so must re-initialise all services.
Future<void> _runDailyChoreTask() async {
  // Re-initialise notification plugin in background isolate.
  await NotificationService.instance.init();

  // Load settings from SQLite (safe in background isolate – sqflite handles this).
  final settings = await DatabaseService.instance.loadSettings();

  if (!settings.enableReminders) return; // User disabled notifications

  // Generate chores for every frequency due today.
  final generated = await ChoreService.instance.generateAllDueChores(settings);

  if (generated.isEmpty) {
    // Daily chores are always due – ensure they're generated even if already exist.
    final daily = await ChoreService.instance.loadCurrentChores(ChoreFrequency.daily);
    if (daily.isNotEmpty) {
      generated[ChoreFrequency.daily] = daily;
    }
  }

  // Determine which single notification to fire (highest priority).
  final topFrequency = ChoreService.instance.highestPriorityFrequency(
    generated.keys,
  );

  if (topFrequency == null) return;

  // Send the notification immediately (we're already at the scheduled time
  // because workmanager fired us at the right moment).
  await NotificationService.instance.showImmediateNotification(
    frequency: topFrequency,
    title: '🌊 ${topFrequency.label} Trash Duty',
    body:
        'Your ${topFrequency.label.toLowerCase()} chores have been assigned. Tap to see them!',
  );
}

// ------------------------------------
// BackgroundService
// ------------------------------------

class BackgroundService {
  BackgroundService._();
  static final BackgroundService instance = BackgroundService._();

  /// Initialise workmanager.  Call once from main().
  Future<void> init() async {
    await Workmanager().initialize(
      callbackDispatcher
    );
  }

  /// Register (or replace) the periodic daily background task.
  /// [frequency] is approximately how often the OS runs the task.
  /// We use 24 hours – the OS may vary this slightly for battery efficiency.
  Future<void> registerDailyTask() async {
    await Workmanager().registerPeriodicTask(
      kDailyChoreTask,       // unique task name
      kDailyChoreTask,       // task name passed to callbackDispatcher
      tag: kDailyChoreTaskTag,
      frequency: const Duration(hours: 24),
      // Allow some flexibility so the OS can batch-run background tasks
      // efficiently alongside other apps' tasks.
      flexInterval: const Duration(hours: 1),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.replace,
      backoffPolicy: BackoffPolicy.linear,
      backoffPolicyDelay: const Duration(minutes: 15),
      constraints: Constraints(
        // Run even on low battery (user expects this)
        requiresBatteryNotLow: false
      ),
    );
  }

  /// Cancel the daily background task (e.g. when background running disabled).
  Future<void> cancelDailyTask() async {
    await Workmanager().cancelByUniqueName(kDailyChoreTask);
  }

  /// Cancel all registered tasks.
  Future<void> cancelAll() async {
    await Workmanager().cancelAll();
  }
}
