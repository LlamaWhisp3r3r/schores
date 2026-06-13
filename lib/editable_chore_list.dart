// ============================================================
// editable_chore_list.dart
// Reusable widget for editing the master chore list for a
// specific frequency inside the Settings screen.
//
// Features:
//   • Inline text field to add a new chore
//   • Swipe-to-delete or tap the X button on each item
//   • Emits the updated list via [onChanged]
//
// Designed to be drop-in for each of the 6 frequency sections.
// ============================================================

import 'package:flutter/material.dart';
import '/app_theme.dart';

class EditableChoreList extends StatefulWidget {
  /// The current list of chore names for this frequency.
  final List<String> chores;

  /// Called whenever the list is mutated (add or delete).
  final ValueChanged<List<String>> onChanged;

  /// Label shown above the list (e.g. "Daily Chores").
  final String label;

  const EditableChoreList({
    super.key,
    required this.chores,
    required this.onChanged,
    required this.label,
  });

  @override
  State<EditableChoreList> createState() => _EditableChoreListState();
}

class _EditableChoreListState extends State<EditableChoreList> {
  final TextEditingController _addController = TextEditingController();
  late List<String> _items;

  @override
  void initState() {
    super.initState();
    _items = List<String>.from(widget.chores);
  }

  @override
  void didUpdateWidget(EditableChoreList oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Keep local state in sync if parent rebuilds with a different list.
    if (oldWidget.chores != widget.chores) {
      _items = List<String>.from(widget.chores);
    }
  }

  @override
  void dispose() {
    _addController.dispose();
    super.dispose();
  }

  void _addItem() {
    final text = _addController.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _items.add(text);
      _addController.clear();
    });
    widget.onChanged(List<String>.from(_items));
  }

  void _removeItem(int index) {
    setState(() => _items.removeAt(index));
    widget.onChanged(List<String>.from(_items));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ---- Section label ----
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            widget.label,
            style: AppTextStyles.sectionHeader,
          ),
        ),

        // ---- Existing items ----
        if (_items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'No chores yet. Add one below.',
              style: TextStyle(
                color: AppTheme.driftwood.withValues(alpha: 0.7),
                fontSize: 13,
              ),
            ),
          )
        else
          // Use a Column (not ListView) because this widget is inside a
          // SingleChildScrollView in SettingsScreen – nested scrollables
          // need explicit sizing.
          Column(
            children: List.generate(_items.length, (index) {
              final item = _items[index];
              return Dismissible(
                key: ValueKey('$item-$index'),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 16),
                  color: AppTheme.coralRed.withValues(alpha: 0.15),
                  child: const Icon(Icons.delete_outline, color: AppTheme.coralRed),
                ),
                onDismissed: (_) => _removeItem(index),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 0,
                  ),
                  leading: const Icon(
                    Icons.drag_handle,
                    color: AppTheme.driftwood,
                    size: 20,
                  ),
                  title: Text(item, style: const TextStyle(fontSize: 14)),
                  trailing: IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    color: AppTheme.coralRed,
                    onPressed: () => _removeItem(index),
                    tooltip: 'Remove chore',
                  ),
                ),
              );
            }),
          ),

        const SizedBox(height: 8),

        // ---- Add new chore row ----
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _addController,
                decoration: InputDecoration(
                  hintText: 'Add a chore…',
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                onSubmitted: (_) => _addItem(),
                textCapitalization: TextCapitalization.sentences,
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: _addItem,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                minimumSize: const Size(0, 44),
              ),
              child: const Icon(Icons.add, size: 20),
            ),
          ],
        ),
      ],
    );
  }
}
