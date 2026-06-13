// ============================================================
// settings_screen.dart
// Full settings page for the Shores app.
//
// All 12 settings items are here:
//   1.  People (names + count)
//   2.  Timezone
//   3.  Enable Reminders
//   4.  Reminder Notification Time
//   5.  Enable Background Running
//   6.  Daily Chore List
//   7.  Weekly Chore List
//   8.  Monthly Chore List
//   9.  Quarterly Chore List
//   10. Bi-Yearly Chore List
//   11. Yearly Chore List
//   12. Cancel / Save buttons
//
// The screen works on a LOCAL COPY of AppSettings so changes
// don't propagate until Save is tapped.  Cancel discards all edits.
// ============================================================

import 'package:flutter/material.dart';
import '/chore_models.dart';
import '/app_state.dart';
import '/app_theme.dart';
import '/timezone_list.dart';
import '/editable_chore_list.dart';

class SettingsScreen extends StatefulWidget {
  final AppState appState;

  const SettingsScreen({super.key, required this.appState});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  // Local working copy – only committed on Save.
  late AppSettings _draft;

  // Controller for the "add a person" text field.
  final TextEditingController _addPersonController = TextEditingController();

  // Tracks whether an async save is in progress.
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    // Deep-copy from the live settings so edits are isolated.
    _draft = widget.appState.settings.copyWith();
  }

  @override
  void dispose() {
    _addPersonController.dispose();
    super.dispose();
  }

  // ------------------------------------
  // Save / Cancel
  // ------------------------------------

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.appState.saveSettings(_draft);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save settings: $e'),
            backgroundColor: AppTheme.coralRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _cancel() => Navigator.of(context).pop();

  // ------------------------------------
  // People helpers
  // ------------------------------------

  void _addPerson() {
    final name = _addPersonController.text.trim();
    if (name.isEmpty) return;
    setState(() {
      _draft = _draft.copyWith(people: [..._draft.people, name]);
      _addPersonController.clear();
    });
  }

  void _removePerson(int index) {
    // Always keep at least one person.
    if (_draft.people.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('At least one person is required.')),
      );
      return;
    }
    final updated = List<String>.from(_draft.people)..removeAt(index);
    setState(() => _draft = _draft.copyWith(people: updated));
  }

  void _editPersonName(int index, String newName) {
    if (newName.trim().isEmpty) return;
    final updated = List<String>.from(_draft.people)..[index] = newName.trim();
    setState(() => _draft = _draft.copyWith(people: updated));
  }

  // ------------------------------------
  // Time picker helper
  // ------------------------------------

  Future<void> _pickReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: _draft.reminderHour,
        minute: _draft.reminderMinute,
      ),
      helpText: 'Reminder time',
      builder: (context, child) {
        // Wrap in MediaQuery to respect system text scale.
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: false),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _draft = _draft.copyWith(
          reminderHour: picked.hour,
          reminderMinute: picked.minute,
        );
      });
    }
  }

  // ------------------------------------
  // Build
  // ------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        // Hide the default back button – user must use Cancel or Save.
        automaticallyImplyLeading: false,
        actions: [
          TextButton(
            onPressed: _saving ? null : _cancel,
            child: const Text(
              'Cancel',
              style: TextStyle(color: Colors.white, fontSize: 15),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _saving
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.oceanBlue),
            )
          : Column(
              children: [
                // ---- Scrollable settings content ----
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(
                      left: 16,
                      right: 16,
                      top: 16,
                      bottom: 24,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ── 1. People ─────────────────────────────
                        _sectionHeader('1. People'),
                        _peopleSection(),
                        _divider(),

                        // ── 2. Timezone ───────────────────────────
                        _sectionHeader('2. Timezone'),
                        _timezoneDropdown(),
                        _divider(),

                        // ── 3. Enable Reminders ───────────────────
                        _sectionHeader('3. Reminders'),
                        _switchRow(
                          label: 'Enable reminder notifications',
                          value: _draft.enableReminders,
                          onChanged: (v) => setState(
                            () => _draft = _draft.copyWith(enableReminders: v),
                          ),
                        ),
                        _divider(),

                        // ── 4. Reminder Time ──────────────────────
                        _sectionHeader('4. Reminder Notification Time'),
                        _reminderTimeTile(),
                        _divider(),

                        // ── 5. Background Running ─────────────────
                        _sectionHeader('5. Background Running'),
                        _switchRow(
                          label: 'Enable background running',
                          subtitle:
                              'Allows chores to be auto-generated even when '
                              'the app is closed.',
                          value: _draft.enableBackgroundRunning,
                          onChanged: (v) => setState(
                            () => _draft =
                                _draft.copyWith(enableBackgroundRunning: v),
                          ),
                        ),
                        _divider(),

                        // ── 6–11. Chore Lists ─────────────────────
                        ...ChoreFrequency.values.map(
                          (freq) => _choreListSection(freq),
                        ),

                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                ),

                // ── 12. Cancel / Save ─────────────────────────────
                _bottomButtons(),
              ],
            ),
    );
  }

  // ------------------------------------
  // Section widgets
  // ------------------------------------

  /// Bold section label.
  Widget _sectionHeader(String text) => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 8),
        child: Text(text, style: AppTextStyles.sectionHeader),
      );

  /// Thin divider between sections.
  Widget _divider() => const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Divider(height: 1),
      );

  // ---- 1. People Section ----

  Widget _peopleSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Existing people list
        ..._draft.people.asMap().entries.map(
              (entry) => _personTile(entry.key, entry.value),
            ),

        const SizedBox(height: 8),

        // Add person row
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _addPersonController,
                decoration: const InputDecoration(
                  hintText: 'Add a person…',
                  isDense: true,
                ),
                textCapitalization: TextCapitalization.words,
                onSubmitted: (_) => _addPerson(),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: _addPerson,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                minimumSize: const Size(0, 44),
              ),
              child: const Icon(Icons.person_add_outlined, size: 20),
            ),
          ],
        ),

        const SizedBox(height: 6),
        Text(
          '${_draft.people.length} person${_draft.people.length == 1 ? '' : 's'} '
          '– chores will be split equally.',
          style: TextStyle(
            fontSize: 12,
            color: AppTheme.driftwood.withOpacity(0.8),
          ),
        ),
      ],
    );
  }

  /// A single person row with inline rename and delete.
  Widget _personTile(int index, String name) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: AppTheme.oceanBlue.withOpacity(0.12),
        radius: 18,
        child: Text(
          name.isNotEmpty ? name[0].toUpperCase() : '?',
          style: const TextStyle(
            color: AppTheme.oceanBlue,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      title: GestureDetector(
        // Tap the name to rename inline.
        onTap: () => _showRenameDialog(index, name),
        child: Text(
          name,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
        ),
      ),
      subtitle: Text(
        'Tap name to rename',
        style: TextStyle(
          fontSize: 11,
          color: AppTheme.driftwood.withOpacity(0.6),
        ),
      ),
      trailing: IconButton(
        icon: const Icon(Icons.close, size: 18, color: AppTheme.coralRed),
        onPressed: () => _removePerson(index),
        tooltip: 'Remove person',
      ),
    );
  }

  /// Dialog to rename a person.
  void _showRenameDialog(int index, String currentName) {
    final controller = TextEditingController(text: currentName);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename Person'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Name'),
          onSubmitted: (v) {
            _editPersonName(index, v);
            Navigator.of(ctx).pop();
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              _editPersonName(index, controller.text);
              Navigator.of(ctx).pop();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  // ---- 2. Timezone ----

  Widget _timezoneDropdown() {
    return DropdownButtonFormField<String>(
      value: kCommonTimezones.contains(_draft.timezone)
          ? _draft.timezone
          : 'UTC',
      decoration: const InputDecoration(
        labelText: 'Timezone',
        prefixIcon: Icon(Icons.schedule_outlined),
      ),
      isExpanded: true,
      items: kCommonTimezones
          .map(
            (tz) => DropdownMenuItem(
              value: tz,
              child: Text(tz, style: const TextStyle(fontSize: 14)),
            ),
          )
          .toList(),
      onChanged: (tz) {
        if (tz != null) setState(() => _draft = _draft.copyWith(timezone: tz));
      },
    );
  }

  // ---- 3 & 5. Switch rows ----

  Widget _switchRow({
    required String label,
    String? subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile.adaptive(
      contentPadding: EdgeInsets.zero,
      title: Text(label, style: AppTextStyles.settingsLabel),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.driftwood.withOpacity(0.8),
              ),
            )
          : null,
      value: value,
      activeColor: AppTheme.seafoam,
      onChanged: onChanged,
    );
  }

  // ---- 4. Reminder Time ----

  Widget _reminderTimeTile() {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.access_time_outlined, color: AppTheme.oceanBlue),
      title: const Text('Notification time', style: AppTextStyles.settingsLabel),
      subtitle: Text(
        'Chore notifications will be sent at this time each day.',
        style: TextStyle(
          fontSize: 12,
          color: AppTheme.driftwood.withOpacity(0.8),
        ),
      ),
      trailing: GestureDetector(
        onTap: _draft.enableReminders ? _pickReminderTime : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: _draft.enableReminders
                ? AppTheme.oceanBlue.withOpacity(0.1)
                : Colors.grey.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: _draft.enableReminders
                  ? AppTheme.oceanBlue.withOpacity(0.4)
                  : Colors.grey.withOpacity(0.3),
            ),
          ),
          child: Text(
            _draft.reminderTimeLabel,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: _draft.enableReminders
                  ? AppTheme.oceanBlue
                  : Colors.grey,
            ),
          ),
        ),
      ),
      onTap: _draft.enableReminders ? _pickReminderTime : null,
    );
  }

  // ---- 6–11. Per-frequency chore list sections ----

  /// Renders an EditableChoreList for [frequency] wrapped in a collapsible
  /// ExpansionTile so the settings screen doesn't get overwhelming.
  Widget _choreListSection(ChoreFrequency frequency) {
    final index = ChoreFrequency.values.indexOf(frequency) + 6;
    final currentList = _draft.choresForFrequency(frequency);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section header with frequency index
        _sectionHeader('$index. ${frequency.label} Chore List'),

        // Collapsible list editor
        Theme(
          // Remove default ExpansionTile dividers for cleaner look
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: 8),
            title: Text(
              '${currentList.length} chore${currentList.length == 1 ? '' : 's'} configured',
              style: const TextStyle(
                fontSize: 14,
                color: AppTheme.driftwood,
              ),
            ),
            leading: const Icon(
              Icons.checklist_outlined,
              color: AppTheme.oceanBlue,
              size: 22,
            ),
            children: [
              EditableChoreList(
                label: '${frequency.label} Chores',
                chores: currentList,
                onChanged: (updated) {
                  setState(() {
                    switch (frequency) {
                      case ChoreFrequency.daily:
                        _draft = _draft.copyWith(dailyChores: updated);
                        break;
                      case ChoreFrequency.weekly:
                        _draft = _draft.copyWith(weeklyChores: updated);
                        break;
                      case ChoreFrequency.monthly:
                        _draft = _draft.copyWith(monthlyChores: updated);
                        break;
                      case ChoreFrequency.quarterly:
                        _draft = _draft.copyWith(quarterlyChores: updated);
                        break;
                      case ChoreFrequency.biYearly:
                        _draft = _draft.copyWith(biYearlyChores: updated);
                        break;
                      case ChoreFrequency.yearly:
                        _draft = _draft.copyWith(yearlyChores: updated);
                        break;
                    }
                  });
                },
              ),
            ],
          ),
        ),

        _divider(),
      ],
    );
  }

  // ---- 12. Bottom Save / Cancel buttons ----

  Widget _bottomButtons() {
    return Container(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 12,
        // Respect the system navigation bar on Android gesture nav phones.
        bottom: MediaQuery.of(context).padding.bottom + 12,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          // ---- Cancel ----
          Expanded(
            child: OutlinedButton(
              onPressed: _saving ? null : _cancel,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.driftwood,
                side: const BorderSide(color: AppTheme.driftwood),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'Cancel',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
          ),

          const SizedBox(width: 12),

          // ---- Save ----
          Expanded(
            child: ElevatedButton(
              onPressed: _saving ? null : _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.oceanBlue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Save',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
