import 'package:flutter/material.dart';

import '../models/pantry_items.dart';
import 'ingredient_tile.dart' show formatShortDate;

/// What the user chose in the ingredient dialog.
class IngredientEdit {
  final String name;
  final String? imagePath;
  final bool inFridge;
  final DateTime? expirationDate;

  /// True when the user pressed Delete instead of Save.
  final bool isDelete;

  const IngredientEdit({
    required this.name,
    required this.imagePath,
    required this.inFridge,
    required this.expirationDate,
    this.isDelete = false,
  });

  const IngredientEdit.deleteRequest()
      : name = '',
        imagePath = null,
        inFridge = false,
        expirationDate = null,
        isDelete = true;
}

/// Opens the add/edit dialog. Pass [existing] to edit an ingredient; leave it
/// null to add a new one. [takenNames] (lower-cased) are rejected as
/// duplicates. Returns null if the user cancels.
Future<IngredientEdit?> showIngredientEditor(
  BuildContext context, {
  PantryItem? existing,
  bool startInFridge = true,
  required Set<String> takenNames,
}) {
  return showDialog<IngredientEdit>(
    context: context,
    builder: (context) => IngredientEditorDialog(
      existing: existing,
      startInFridge: startInFridge,
      takenNames: takenNames,
    ),
  );
}

class IngredientEditorDialog extends StatefulWidget {
  final PantryItem? existing;
  final bool startInFridge;
  final Set<String> takenNames;

  const IngredientEditorDialog({
    super.key,
    this.existing,
    this.startInFridge = true,
    required this.takenNames,
  });

  @override
  State<IngredientEditorDialog> createState() => _IngredientEditorDialogState();
}

class _IngredientEditorDialogState extends State<IngredientEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late IngredientCategory _category;
  late bool _inFridge;
  DateTime? _expirationDate;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final item = widget.existing;
    _nameController = TextEditingController(text: item?.name ?? '');
    _category = IngredientCategory.forImage(item?.imagePath);
    _inFridge = item?.inFridge ?? widget.startInFridge;
    _expirationDate = item?.expirationDate;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  String? _validateName(String? value) {
    final name = (value ?? '').trim();
    if (name.isEmpty) {
      return 'Give the ingredient a name';
    }
    final unchanged =
        _isEditing && name.toLowerCase() == widget.existing!.name.toLowerCase();
    if (!unchanged && widget.takenNames.contains(name.toLowerCase())) {
      return 'You already have "$name"';
    }
    return null;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // Allow past dates so an already-expired item can be recorded.
    final firstDate = DateTime(today.year - 1);
    final lastDate = DateTime(today.year + 5);
    var initial = _expirationDate ?? today.add(const Duration(days: 7));
    if (initial.isBefore(firstDate) || initial.isAfter(lastDate)) {
      initial = today;
    }
    final picked = await showDatePicker(
      context: context,
      helpText: 'Expiration date',
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (picked != null) {
      setState(() => _expirationDate = picked);
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    Navigator.of(context).pop(
      IngredientEdit(
        name: _nameController.text.trim(),
        imagePath: _category.imagePath,
        inFridge: _inFridge,
        // The date only matters for food you actually have.
        expirationDate: _inFridge ? _expirationDate : null,
      ),
    );
  }

  Future<void> _confirmDelete() async {
    final name = widget.existing!.name;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete $name?'),
        content: const Text('It will be removed from both lists.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      Navigator.of(context).pop(const IngredientEdit.deleteRequest());
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: Text(_isEditing ? 'Edit ingredient' : 'Add an ingredient'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                key: const ValueKey('ingredient-name-field'),
                controller: _nameController,
                autofocus: !_isEditing,
                textCapitalization: TextCapitalization.words,
                maxLength: 30,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  hintText: 'e.g. Oat milk',
                  border: OutlineInputBorder(),
                ),
                validator: _validateName,
                onFieldSubmitted: (_) => _save(),
              ),
              const SizedBox(height: 8),

              Text('Picture', style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final category in IngredientCategory.all)
                    ChoiceChip(
                      label: Text(category.label),
                      selected: _category == category,
                      onSelected: (_) => setState(() => _category = category),
                    ),
                ],
              ),
              const SizedBox(height: 16),

              Text('Where is it?', style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: true,
                    label: Text('Fridge'),
                    icon: Icon(Icons.kitchen_outlined),
                  ),
                  ButtonSegment(
                    value: false,
                    label: Text('Need to buy'),
                    icon: Icon(Icons.shopping_basket_outlined),
                  ),
                ],
                selected: {_inFridge},
                onSelectionChanged: (selection) =>
                    setState(() => _inFridge = selection.first),
              ),

              if (_inFridge) ...[
                const SizedBox(height: 16),
                Text(
                  'Expiration date (optional)',
                  style: theme.textTheme.labelLarge,
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const ValueKey('expiration-button'),
                        icon: const Icon(Icons.event_outlined),
                        label: Text(
                          _expirationDate == null
                              ? 'Add a date'
                              : formatShortDate(_expirationDate!),
                        ),
                        onPressed: _pickDate,
                      ),
                    ),
                    if (_expirationDate != null)
                      IconButton(
                        tooltip: 'Remove date',
                        icon: const Icon(Icons.close),
                        onPressed: () =>
                            setState(() => _expirationDate = null),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        if (_isEditing)
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.red.shade700),
            onPressed: _confirmDelete,
            child: const Text('Delete'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(_isEditing ? 'Save' : 'Add'),
        ),
      ],
    );
  }
}
