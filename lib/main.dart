// ============================================================
// main.dart
// Entry point for the Shores app.
//
// Startup sequence:
//   1. Ensure Flutter bindings are initialised
//   2. Initialise NotificationService (must happen before runApp)
//   3. Initialise BackgroundService (registers workmanager dispatcher)
//   4. Check shared_preferences for first-run flags
//   5. Create AppState and call init() (loads DB, generates due chores)
//   6. Run the app, passing AppState down the tree
//
// First-run prompts (notification + background permissions) are shown
// AFTER the first frame renders so the UI is visible when the dialog
// appears – this feels more polished than blocking on a cold splash.
// ============================================================

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'chore_models.dart';
import '/notification_service.dart';
import '/background_service.dart';
import '/app_state.dart';
import '/chore_list_screen.dart';
import '/app_theme.dart';

// ---- Keys for first-run tracking ----
const String _kAskedNotifications = 'shores_asked_notifications';
const String _kAskedBackground = 'shores_asked_background';

Future<void> main() async {
  // Required before any async calls in main().
  WidgetsFlutterBinding.ensureInitialized();

  // ---- Initialise core services ----
  await NotificationService.instance.init();
  await BackgroundService.instance.init();

  // ---- Check for notification cold-launch deep link ----
  // If the user tapped a notification to open the app from a closed state,
  // we capture the target frequency here and pass it to AppState.init().
  final initialFrequency =
      await NotificationService.instance.getInitialNotificationFrequency();

  // ---- Bootstrap AppState ----
  final appState = AppState();
  await appState.init(startFrequency: initialFrequency);

  runApp(ShoresApp(appState: appState));
}

// ============================================================
// ShoresApp
// Root MaterialApp. Passes AppState through the widget tree.
// ============================================================
class ShoresApp extends StatefulWidget {
  final AppState appState;

  const ShoresApp({super.key, required this.appState});

  @override
  State<ShoresApp> createState() => _ShoresAppState();
}

class _ShoresAppState extends State<ShoresApp> {
  // Navigator key so NotificationService can push routes from outside the tree.
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();

    // ---- Wire up notification tap callback ----
    // When the user taps a notification while the app is running (foreground
    // or background-resumed), navigate to the relevant chore list.
    NotificationService.instance.onNotificationTap = (ChoreFrequency frequency) {
      widget.appState.navigateToFrequency(frequency);
    };

    // ---- First-run permission prompts ----
    // Defer until after the first frame so the UI renders before any dialogs.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _handleFirstRunPermissions();
    });

    // ---- Register background task (if enabled in settings) ----
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (widget.appState.settings.enableBackgroundRunning) {
        await BackgroundService.instance.registerDailyTask();
      }
    });
  }

  /// Show permission dialogs on first launch, then persist that we've asked.
  Future<void> _handleFirstRunPermissions() async {
    final prefs = await SharedPreferences.getInstance();

    // ---- Notification permission ----
    final askedNotifications = prefs.getBool(_kAskedNotifications) ?? false;
    if (!askedNotifications) {
      await prefs.setBool(_kAskedNotifications, true);

      // Show our own explanation dialog before the system prompt.
      final userWantsNotifications = await _showPermissionExplanationDialog(
        title: 'Stay on top of your chores',
        message:
            'Shores can send you a daily reminder when your chore list is ready. '
            'Would you like to enable notifications?',
        confirmLabel: 'Enable',
      );

      if (userWantsNotifications == true) {
        await NotificationService.instance.requestPermission();

        // Schedule notifications with the default (or saved) settings.
        final s = widget.appState.settings;
        await NotificationService.instance.rescheduleAll(
          enabled: s.enableReminders,
          hour: s.reminderHour,
          minute: s.reminderMinute,
          timezoneId: s.timezone,
        );
      }
    }

    // ---- Background running permission / awareness ----
    final askedBackground = prefs.getBool(_kAskedBackground) ?? false;
    if (!askedBackground) {
      await prefs.setBool(_kAskedBackground, true);

      await _showPermissionExplanationDialog(
        title: 'Auto-generate chores in the background',
        message:
            'Shores works best when it can run in the background to '
            'automatically assign new chores each day, week, or month '
            '— even when the app is closed.\n\n'
            'You can change this in Settings at any time.',
        confirmLabel: 'Got it',
        showCancel: false,
      );
    }
  }

  /// Generic explanation dialog shown before system permission prompts.
  /// Returns true if user tapped confirm, false/null otherwise.
  Future<bool?> _showPermissionExplanationDialog({
    required String title,
    required String message,
    required String confirmLabel,
    bool showCancel = true,
  }) {
    final ctx = _navigatorKey.currentContext;
    if (ctx == null) return Future.value(false);

    return showDialog<bool>(
      context: ctx,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        content: Text(message, style: const TextStyle(height: 1.5)),
        actions: [
          if (showCancel)
            TextButton(
              onPressed: () => Navigator.of(_).pop(false),
              child: const Text('Not now'),
            ),
          ElevatedButton(
            onPressed: () => Navigator.of(_).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'Shores',
      debugShowCheckedModeBanner: false,

      // Light / dark themes defined in AppTheme.
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system, // Follows device system theme

      // ---- Root screen ----
      home: ChoreListScreen(appState: widget.appState),
    );
  }
}
