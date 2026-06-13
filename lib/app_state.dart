// ============================================================
// app_state.dart
// Central ChangeNotifier that drives the entire UI.
//
// Responsibilities:
//   • Hold the currently-selected ChoreFrequency (dropdown selection)
//   • Hold the loaded list of AssignedChore for display
//   • Hold the current AppSettings
//   • Expose actions: changeFrequency, refreshChores, toggleChore, saveSettings
//
// Widgets rebuild by listening to this notifier via
// AnimatedBuilder / ListenableBuilder (no extra state package needed).
// ============================================================

import 'package:flutter/foundation.dart';
import '/chore_models.dart';
import 'database_service.dart';
import 'chore_service.dart';
import 'notification_service.dart';
import 'background_service.dart';

class AppState extends ChangeNotifier {
  // ---- State fields ----
  ChoreFrequency _selectedFrequency = ChoreFrequency.daily;
  List<AssignedChore> _chores = [];
  AppSettings _settings = AppSettings();
  bool _isLoading = false;
  String? _error;

  // ---- Services ----
  final _db = DatabaseService.instance;
  final _choreService = ChoreService.instance;
  final _notificationService = NotificationService.instance;
  final _backgroundService = BackgroundService.instance;

  // ---- Public getters ----
  ChoreFrequency get selectedFrequency => _selectedFrequency;
  List<AssignedChore> get chores => List.unmodifiable(_chores);
  AppSettings get settings => _settings;
  bool get isLoading => _isLoading;
  String? get error => _error;

  // ------------------------------------
  // Initialisation
  // ------------------------------------

  /// Called once from main.dart after services are initialised.
  /// Loads settings, generates due chores, and loads the default view.
  Future<void> init({ChoreFrequency? startFrequency}) async {
    _setLoading(true);
    try {
      // Load persisted settings
      _settings = await _db.loadSettings();

      // Generate chores for any frequency due today (idempotent)
      await _choreService.generateAllDueChores(_settings);

      // If launched from a notification, open that frequency's list
      final targetFrequency =
          startFrequency ?? ChoreFrequency.daily;
      _selectedFrequency = targetFrequency;

      // Load the chore list for the selected frequency
      await _loadChores();
    } catch (e) {
      _error = 'Failed to initialise: $e';
    } finally {
      _setLoading(false);
    }
  }

  // ------------------------------------
  // Frequency Selection
  // ------------------------------------

  /// Called when user picks a frequency from the dropdown.
  ///
  /// Bug 6 fix: removed the early-exit guard that skipped reloading when the
  /// frequency was already selected. That guard prevented the list from
  /// refreshing after a pull-to-refresh or settings save, causing the UI to
  /// show stale (or empty) data until the user manually pulled down again.
  Future<void> changeFrequency(ChoreFrequency frequency) async {
    _selectedFrequency = frequency;
    notifyListeners(); // Update dropdown label immediately
    await _loadChores();
  }

  // ------------------------------------
  // Chore Loading
  // ------------------------------------

  Future<void> _loadChores() async {
    _setLoading(true);
    try {
      _chores = await _choreService.loadCurrentChores(_selectedFrequency);
      _error = null;
    } catch (e) {
      _error = 'Failed to load chores: $e';
    } finally {
      _setLoading(false);
    }
  }

  /// Public refresh – pull latest chores from DB and regenerate if needed.
  Future<void> refreshChores() async {
    _setLoading(true);
    try {
      await _choreService.generateChoresIfNeeded(_selectedFrequency, _settings);
      _chores = await _choreService.loadCurrentChores(_selectedFrequency);
      _error = null;
    } catch (e) {
      _error = 'Failed to refresh chores: $e';
    } finally {
      _setLoading(false);
    }
  }

  // ------------------------------------
  // Chore Completion Toggle
  // ------------------------------------

  /// Toggle a chore's completion state and refresh the list.
  Future<void> toggleChore(AssignedChore chore) async {
    try {
      await _choreService.toggleChoreCompletion(chore);
      // Update in-memory list to avoid a full DB round-trip
      final index = _chores.indexWhere((c) => c.id == chore.id);
      if (index != -1) {
        _chores[index] = chore.copyWith(isCompleted: !chore.isCompleted);
        notifyListeners();
      }
    } catch (e) {
      _error = 'Failed to update chore: $e';
      notifyListeners();
    }
  }

  // ------------------------------------
  // Settings Persistence
  // ------------------------------------

  /// Save new settings to SQLite, reschedule notifications, and refresh.
  Future<void> saveSettings(AppSettings newSettings) async {
    _setLoading(true);
    try {
      await _db.saveSettings(newSettings);
      _settings = newSettings;

      // Reschedule notifications with new time/timezone/enabled state
      await _notificationService.rescheduleAll(
        enabled: newSettings.enableReminders,
        hour: newSettings.reminderHour,
        minute: newSettings.reminderMinute,
        timezoneId: newSettings.timezone,
      );

      // Register or cancel background task based on new setting
      if (newSettings.enableBackgroundRunning) {
        await _backgroundService.registerDailyTask();
      } else {
        await _backgroundService.cancelDailyTask();
      }

      // Reload chores in case the people list changed (re-assign)
      await refreshChores();
      _error = null;
    } catch (e) {
      _error = 'Failed to save settings: $e';
    } finally {
      _setLoading(false);
    }
  }

  // ------------------------------------
  // Deep-link from Notification Tap
  // ------------------------------------

  /// Navigate to a specific frequency's list (called when a notification is tapped).
  Future<void> navigateToFrequency(ChoreFrequency frequency) async {

    await changeFrequency(frequency);
  }

  // ------------------------------------
  // Helpers
  // ------------------------------------

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  /// Convenience: completion stats for the current list.
  int get completedCount => _chores.where((c) => c.isCompleted).length;
  int get totalCount => _chores.length;
}