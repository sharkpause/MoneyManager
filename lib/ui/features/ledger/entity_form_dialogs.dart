import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/formatters/rupiah_formatter.dart';
import '../../../core/result/result.dart';
import '../../../domain/entities/asset.dart';
import '../../../domain/entities/category.dart';
import '../../../domain/entities/journal_entry.dart';
import '../../../domain/entities/obligation.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/hierarchical_category_selector.dart';
import '../../core/widgets/keyboard_dismiss.dart';
import '../../core/widgets/motion_widgets.dart';
import 'ledger_view_model.dart';

class AssetFormDialog extends StatefulWidget {
  const AssetFormDialog({
    super.key,
    required this.viewModel,
    this.existingAsset,
  });

  final LedgerViewModel viewModel;
  final Asset? existingAsset;

  @override
  State<AssetFormDialog> createState() => AssetFormDialogState();
}

class AssetFormDialogState extends State<AssetFormDialog> {
  late AssetType selectedType;
  late final int startingBalanceRp;
  late AssetBalanceUpdateMode balanceUpdateMode;
  String? selectedCategoryID;
  String? errorMessage;
  bool isSaving = false;

  late final TextEditingController nameController;
  late final TextEditingController balanceController;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingAsset;
    selectedType = existing?.type ?? AssetType.account;
    selectedCategoryID = existing?.categoryID;
    startingBalanceRp = existing == null
        ? 0
        : (widget.viewModel.snapshot.assetBalancesRp[existing.id] ??
            existing.initialBalanceRp);
    balanceUpdateMode = selectedType == AssetType.investment
        ? AssetBalanceUpdateMode.valuationEvent
        : AssetBalanceUpdateMode.adjustmentEvent;
    nameController = TextEditingController(text: existing?.name ?? '');
    balanceController = TextEditingController(
      text: startingBalanceRp.toString(),
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    balanceController.dispose();
    super.dispose();
  }

  void handleAssetTypeChanged(Set<AssetType> selection) {
    if (selection.isEmpty) return;
    final nextType = selection.first;
    setState(() {
      selectedType = nextType;
      if (nextType == AssetType.account &&
          balanceUpdateMode == AssetBalanceUpdateMode.valuationEvent) {
        balanceUpdateMode = AssetBalanceUpdateMode.adjustmentEvent;
      } else if (nextType == AssetType.investment &&
          balanceUpdateMode != AssetBalanceUpdateMode.directCorrection) {
        balanceUpdateMode = AssetBalanceUpdateMode.valuationEvent;
      }
    });
  }

  void handleCategoryChanged(String? value) {
    setState(() => selectedCategoryID = value);
  }

  void handleBalanceChanged(String value) {
    setState(() => errorMessage = null);
  }

  void selectValuationEventMode() {
    setState(() => balanceUpdateMode = AssetBalanceUpdateMode.valuationEvent);
  }

  void selectAdjustmentEventMode() {
    setState(() => balanceUpdateMode = AssetBalanceUpdateMode.adjustmentEvent);
  }

  void selectDirectCorrectionMode() {
    setState(() => balanceUpdateMode = AssetBalanceUpdateMode.directCorrection);
  }

  void closeDialog() {
    Navigator.of(context).pop();
  }

  Future<void> submitAsset() async {
    final name = nameController.text.trim();
    if (name.isEmpty) {
      setState(() => errorMessage = 'Asset name cannot be empty.');
      return;
    }

    final parsedBalance = int.tryParse(balanceController.text.trim());
    if (parsedBalance == null) {
      setState(() => errorMessage = 'Enter a valid whole Rupiah amount.');
      return;
    }

    final nowMilliseconds = widget.viewModel.clockMilliseconds();
    final existing = widget.existingAsset;

    setState(() {
      isSaving = true;
      errorMessage = null;
    });

    final asset = Asset(
      id: existing?.id ?? widget.viewModel.generateID(),
      name: name,
      type: selectedType,
      categoryID: selectedCategoryID,
      initialBalanceRp: existing?.initialBalanceRp ?? parsedBalance,
      sortOrder: existing?.sortOrder ?? 0,
      isArchived: existing?.isArchived ?? false,
      createdAt: existing?.createdAt ?? nowMilliseconds,
      updatedAt: nowMilliseconds,
    );

    final result = existing == null
        ? await widget.viewModel.saveAsset(asset)
        : await widget.viewModel.saveAssetWithBalanceUpdate(
            existingAsset: existing,
            updatedAsset: asset,
            targetBalanceRp: parsedBalance,
            updateMode: balanceUpdateMode,
          );
    if (!mounted) return;
    if (result is Err<Asset>) {
      setState(() {
        isSaving = false;
        errorMessage = result.message;
      });
      return;
    }
    Navigator.of(context).pop();
  }

  Widget buildBalanceModeOption({
    required BuildContext context,
    required AssetBalanceUpdateMode mode,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final isSelected = balanceUpdateMode == mode;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SmoothSurfaceCard(
        highlighted: isSelected,
        elevation: AppElevation.subtle,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        onTap: isSaving ? null : onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
              size: 20,
              color: isSelected
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existingAsset;
    final isEditing = existing != null;
    final parsedBalance = int.tryParse(balanceController.text.trim());
    final deltaRp =
        isEditing && parsedBalance != null ? parsedBalance - startingBalanceRp : 0;
    final formattedPreview = parsedBalance != null
        ? RupiahFormatter.format(parsedBalance)
        : 'Whole Rupiah integer (e.g. 19000000)';
    final deltaText = deltaRp > 0
        ? '+${RupiahFormatter.format(deltaRp)}'
        : RupiahFormatter.format(deltaRp);
    final helperText = isEditing && parsedBalance != null && deltaRp != 0
        ? '$formattedPreview • Change: $deltaText'
        : formattedPreview;
    final absoluteDeltaLabel = RupiahFormatter.format(deltaRp.abs());

    return AlertDialog(
      title: Text(isEditing ? 'Edit Asset' : 'New Asset'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<AssetType>(
                segments: const [
                  ButtonSegment(
                    value: AssetType.account,
                    label: Text('Account'),
                  ),
                  ButtonSegment(
                    value: AssetType.investment,
                    label: Text('Investment'),
                  ),
                ],
                selected: {selectedType},
                onSelectionChanged: handleAssetTypeChanged,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameController,
                onTapOutside: KeyboardDismiss.onTapOutside,
                decoration: const InputDecoration(
                  labelText: 'Name (e.g. BCA, Cash, BBCA)',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: balanceController,
                keyboardType: const TextInputType.numberWithOptions(signed: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^-?\d*')),
                ],
                onTapOutside: KeyboardDismiss.onTapOutside,
                onChanged: handleBalanceChanged,
                decoration: InputDecoration(
                  labelText:
                      isEditing ? 'Current Balance (Rp)' : 'Initial Balance (Rp)',
                  helperText: helperText,
                ),
              ),
              if (isEditing)
                SmoothExpandable(
                  visible: deltaRp != 0,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'How should this change be saved?',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 8),
                        if (selectedType == AssetType.investment)
                          buildBalanceModeOption(
                            context: context,
                            mode: AssetBalanceUpdateMode.valuationEvent,
                            title: deltaRp > 0
                                ? 'Asset Appreciation event'
                                : 'Asset Depreciation event',
                            subtitle:
                                'Logs $absoluteDeltaLabel as unrealized market ${deltaRp > 0 ? 'gain' : 'loss'} without affecting spending or income.',
                            onTap: selectValuationEventMode,
                          ),
                        buildBalanceModeOption(
                          context: context,
                          mode: AssetBalanceUpdateMode.adjustmentEvent,
                          title: 'Adjustment event',
                          subtitle:
                              'Logs $absoluteDeltaLabel as a balance reconciliation event without affecting spending or income.',
                          onTap: selectAdjustmentEventMode,
                        ),
                        buildBalanceModeOption(
                          context: context,
                          mode: AssetBalanceUpdateMode.directCorrection,
                          title: 'Direct correction (no event)',
                          subtitle:
                              'Updates the opening balance directly without creating a ledger event.',
                          onTap: selectDirectCorrectionMode,
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              HierarchicalCategorySelector(
                categories: widget.viewModel.ledger.categories,
                selectedCategoryID: selectedCategoryID,
                labelText: 'Category (Optional)',
                nullLabel: 'None',
                onChanged: handleCategoryChanged,
              ),
              SmoothExpandable(
                visible: errorMessage != null,
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    errorMessage ?? '',
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: isSaving ? null : closeDialog,
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: isSaving ? null : submitAsset,
          child: Text(isSaving ? 'Saving...' : 'Save'),
        ),
      ],
    );
  }
}

class ObligationFormDialog extends StatefulWidget {
  const ObligationFormDialog({
    super.key,
    required this.viewModel,
    this.existingObligation,
  });

  final LedgerViewModel viewModel;
  final Obligation? existingObligation;

  @override
  State<ObligationFormDialog> createState() => ObligationFormDialogState();
}

class ObligationFormDialogState extends State<ObligationFormDialog> {
  late ObligationDirection selectedDirection;
  String? selectedCategoryID;
  String? errorMessage;
  bool isSaving = false;

  late final TextEditingController nameController;
  late final TextEditingController counterpartyController;
  late final TextEditingController initialAmountController;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingObligation;
    selectedDirection = existing?.direction ?? ObligationDirection.owedToMe;
    selectedCategoryID = existing?.categoryID;
    nameController = TextEditingController(text: existing?.name ?? '');
    counterpartyController =
        TextEditingController(text: existing?.counterparty ?? '');
    initialAmountController = TextEditingController(
      text: (existing?.initialAmountRp ?? 0).toString(),
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    counterpartyController.dispose();
    initialAmountController.dispose();
    super.dispose();
  }

  void handleDirectionChanged(Set<ObligationDirection> selection) {
    if (selection.isEmpty) return;
    setState(() => selectedDirection = selection.first);
  }

  void handleCategoryChanged(String? value) {
    setState(() => selectedCategoryID = value);
  }

  void closeDialog() {
    Navigator.of(context).pop();
  }

  Future<void> submitObligation() async {
    final name = nameController.text.trim();
    if (name.isEmpty) {
      setState(() => errorMessage = 'Obligation name cannot be empty.');
      return;
    }

    final initialAmount =
        int.tryParse(initialAmountController.text.trim()) ?? 0;
    final counterpartyText = counterpartyController.text.trim();
    final nowMilliseconds = widget.viewModel.clockMilliseconds();
    final existing = widget.existingObligation;

    setState(() {
      isSaving = true;
      errorMessage = null;
    });

    final obligation = Obligation(
      id: existing?.id ?? widget.viewModel.generateID(),
      name: name,
      direction: selectedDirection,
      counterparty: counterpartyText.isEmpty ? null : counterpartyText,
      categoryID: selectedCategoryID,
      initialAmountRp: initialAmount,
      isClosed: existing?.isClosed ?? false,
      createdAt: existing?.createdAt ?? nowMilliseconds,
      updatedAt: nowMilliseconds,
    );

    final result = await widget.viewModel.saveObligation(obligation);
    if (!mounted) return;
    if (result is Err<Obligation>) {
      setState(() {
        isSaving = false;
        errorMessage = result.message;
      });
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.existingObligation == null ? 'New Obligation' : 'Edit Obligation',
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<ObligationDirection>(
                segments: const [
                  ButtonSegment(
                    value: ObligationDirection.owedToMe,
                    label: Text('Owed To Me'),
                  ),
                  ButtonSegment(
                    value: ObligationDirection.owedByMe,
                    label: Text('Owed By Me'),
                  ),
                ],
                selected: {selectedDirection},
                onSelectionChanged: handleDirectionChanged,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameController,
                onTapOutside: KeyboardDismiss.onTapOutside,
                decoration: const InputDecoration(
                  labelText: 'Name (e.g. Friend Split, Phone Installment)',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: counterpartyController,
                onTapOutside: KeyboardDismiss.onTapOutside,
                decoration: const InputDecoration(
                  labelText: 'Counterparty (Optional)',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: initialAmountController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onTapOutside: KeyboardDismiss.onTapOutside,
                decoration: const InputDecoration(
                  labelText: 'Initial Balance (Rp)',
                ),
              ),
              const SizedBox(height: 12),
              HierarchicalCategorySelector(
                categories: widget.viewModel.ledger.categories,
                selectedCategoryID: selectedCategoryID,
                labelText: 'Category (Optional)',
                nullLabel: 'None',
                onChanged: handleCategoryChanged,
              ),
              SmoothExpandable(
                visible: errorMessage != null,
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    errorMessage ?? '',
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: isSaving ? null : closeDialog,
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: isSaving ? null : submitObligation,
          child: Text(isSaving ? 'Saving...' : 'Save'),
        ),
      ],
    );
  }
}

class CategoryFormDialog extends StatefulWidget {
  const CategoryFormDialog({
    super.key,
    required this.viewModel,
    this.existingCategory,
    this.initialParentID,
  });

  final LedgerViewModel viewModel;
  final Category? existingCategory;
  final String? initialParentID;

  @override
  State<CategoryFormDialog> createState() => CategoryFormDialogState();
}

class CategoryFormDialogState extends State<CategoryFormDialog> {
  String? selectedParentID;
  int? selectedColorValue;
  String? errorMessage;
  bool isSaving = false;

  late final TextEditingController nameController;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingCategory;
    selectedParentID = existing?.parentID ?? widget.initialParentID;
    selectedColorValue = existing?.color;
    nameController = TextEditingController(text: existing?.name ?? '');
  }

  @override
  void dispose() {
    nameController.dispose();
    super.dispose();
  }

  void handleParentChanged(String? value) {
    setState(() => selectedParentID = value);
  }

  void selectColor(int? colorValue) {
    setState(() => selectedColorValue = colorValue);
  }

  void closeDialog() {
    Navigator.of(context).pop();
  }

  Future<void> submitCategory() async {
    final name = nameController.text.trim();
    if (name.isEmpty) {
      setState(() => errorMessage = 'Category name cannot be empty.');
      return;
    }

    final nowMilliseconds = widget.viewModel.clockMilliseconds();
    final existing = widget.existingCategory;

    setState(() {
      isSaving = true;
      errorMessage = null;
    });

    final category = Category(
      id: existing?.id ?? widget.viewModel.generateID(),
      name: name,
      parentID: selectedParentID,
      icon: existing?.icon,
      color: selectedColorValue,
      sortOrder: existing?.sortOrder ?? 0,
      isArchived: existing?.isArchived ?? false,
      createdAt: existing?.createdAt ?? nowMilliseconds,
      updatedAt: nowMilliseconds,
    );

    final result = await widget.viewModel.saveCategory(category);
    if (!mounted) return;
    if (result is Err<Category>) {
      setState(() {
        isSaving = false;
        errorMessage = result.message;
      });
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final existingID = widget.existingCategory?.id;

    return AlertDialog(
      title: Text(
        widget.existingCategory == null ? 'New Category' : 'Edit Category',
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: nameController,
                onTapOutside: KeyboardDismiss.onTapOutside,
                decoration: const InputDecoration(
                  labelText: 'Category Name (e.g. Food, Coffee)',
                ),
              ),
              const SizedBox(height: 12),
              HierarchicalCategorySelector(
                categories: widget.viewModel.ledger.categories,
                selectedCategoryID: selectedParentID,
                labelText: 'Parent Category (Optional)',
                nullLabel: 'Top-level category',
                excludedCategoryID: existingID,
                onChanged: handleParentChanged,
              ),
              const SizedBox(height: 14),
              Text(
                'Color Accent',
                style: Theme.of(context).textTheme.labelMedium,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final color in AppTheme.chartPalette)
                    CategoryColorSwatch(
                      color: color,
                      selected: selectedColorValue == color.toARGB32(),
                      onTap: () => selectColor(color.toARGB32()),
                    ),
                ],
              ),
              SmoothExpandable(
                visible: errorMessage != null,
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    errorMessage ?? '',
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: isSaving ? null : closeDialog,
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: isSaving ? null : submitCategory,
          child: Text(isSaving ? 'Saving...' : 'Save'),
        ),
      ],
    );
  }
}

class CategoryColorSwatch extends StatelessWidget {
  const CategoryColorSwatch({
    super.key,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final borderColor = Theme.of(context).colorScheme.onSurface;
    return AnimatedContainer(
      duration: AppMotion.shortDuration,
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? borderColor : Colors.transparent,
          width: 2,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
        ),
      ),
    );
  }
}

class DeleteCategoryDialog extends StatefulWidget {
  const DeleteCategoryDialog({
    super.key,
    required this.viewModel,
    required this.category,
  });

  final LedgerViewModel viewModel;
  final Category category;

  @override
  State<DeleteCategoryDialog> createState() => DeleteCategoryDialogState();
}

class DeleteCategoryDialogState extends State<DeleteCategoryDialog> {
  bool deleteSubcategories = false;
  bool isDeleting = false;
  String? errorMessage;

  void selectPromoteOption() {
    setState(() => deleteSubcategories = false);
  }

  void selectDeleteSubcategoriesOption() {
    setState(() => deleteSubcategories = true);
  }

  void closeDialog() {
    Navigator.of(context).pop();
  }

  Future<void> confirmDeleteCategory() async {
    setState(() {
      isDeleting = true;
      errorMessage = null;
    });

    final result = await widget.viewModel.deleteCategory(
      widget.category.id,
      deleteSubcategories: deleteSubcategories,
    );

    if (!mounted) return;
    if (result is Err<void>) {
      setState(() {
        isDeleting = false;
        errorMessage = result.message;
      });
      return;
    }
    Navigator.of(context).pop();
  }

  Widget buildOptionTile({
    required BuildContext context,
    required String title,
    required String subtitle,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return SmoothSurfaceCard(
      highlighted: selected,
      elevation: AppElevation.subtle,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      onTap: isDeleting ? null : onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            selected ? Icons.radio_button_checked : Icons.radio_button_off,
            size: 20,
            color: selected
                ? theme.colorScheme.primary
                : theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final impact = widget.viewModel.inspectCategoryDeleteImpact(
      widget.category.id,
    );
    final affectedEventCount = deleteSubcategories
        ? impact.subtreeEventCount
        : impact.directEventCount;
    final parentDestination = impact.parentCategoryName != null
        ? '"${impact.parentCategoryName}"'
        : 'top level';

    return AlertDialog(
      title: Text('Delete "${widget.category.name}"?'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Deleting "${widget.category.name}" removes it from category lists and pickers. Existing events remain untouched and continue appearing in reports as-is.',
                style: theme.textTheme.bodyMedium,
              ),
              if (affectedEventCount > 0) ...[
                const SizedBox(height: 10),
                Text(
                  '$affectedEventCount ${affectedEventCount == 1 ? 'event' : 'events'} in history will keep this category label in reports.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (impact.totalDescendantCount > 0) ...[
                const SizedBox(height: 14),
                Text(
                  'Subcategories (${impact.totalDescendantCount})',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                buildOptionTile(
                  context: context,
                  title: 'Promote subcategories up one level',
                  subtitle:
                      'Move ${impact.directSubcategoryCount} direct ${impact.directSubcategoryCount == 1 ? 'subcategory' : 'subcategories'} to $parentDestination.',
                  selected: !deleteSubcategories,
                  onTap: selectPromoteOption,
                ),
                const SizedBox(height: 8),
                buildOptionTile(
                  context: context,
                  title: 'Delete subcategories as well',
                  subtitle:
                      'Delete all ${impact.totalDescendantCount} descendant ${impact.totalDescendantCount == 1 ? 'subcategory' : 'subcategories'} while keeping historical events in reports.',
                  selected: deleteSubcategories,
                  onTap: selectDeleteSubcategoriesOption,
                ),
              ],
              SmoothExpandable(
                visible: errorMessage != null,
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    errorMessage ?? '',
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: isDeleting ? null : closeDialog,
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: theme.colorScheme.error,
            foregroundColor: theme.colorScheme.onError,
          ),
          onPressed: isDeleting ? null : confirmDeleteCategory,
          child: Text(isDeleting ? 'Deleting...' : 'Delete'),
        ),
      ],
    );
  }
}

class JournalEntryDialog extends StatefulWidget {
  const JournalEntryDialog({
    super.key,
    required this.viewModel,
    this.eventID,
    this.assetID,
    this.obligationID,
  });

  final LedgerViewModel viewModel;
  final String? eventID;
  final String? assetID;
  final String? obligationID;

  @override
  State<JournalEntryDialog> createState() => JournalEntryDialogState();
}

class JournalEntryDialogState extends State<JournalEntryDialog> {
  final TextEditingController contentController = TextEditingController();
  String? errorMessage;
  bool isSaving = false;

  @override
  void dispose() {
    contentController.dispose();
    super.dispose();
  }

  void closeDialog() {
    Navigator.of(context).pop();
  }

  Future<void> submitJournalEntry() async {
    final content = contentController.text.trim();
    if (content.isEmpty) {
      setState(() => errorMessage = 'Journal note cannot be empty.');
      return;
    }

    setState(() {
      isSaving = true;
      errorMessage = null;
    });

    final result = await widget.viewModel.addJournalEntry(
      content: content,
      eventID: widget.eventID,
      assetID: widget.assetID,
      obligationID: widget.obligationID,
    );

    if (!mounted) return;
    if (result is Err<JournalEntry>) {
      setState(() {
        isSaving = false;
        errorMessage = result.message;
      });
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Journal Note'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: contentController,
              maxLines: 4,
              onTapOutside: KeyboardDismiss.onTapOutside,
              decoration: const InputDecoration(
                labelText: 'Note',
                hintText: 'Context, trade-in credit, investment thesis...',
              ),
            ),
            SmoothExpandable(
              visible: errorMessage != null,
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  errorMessage ?? '',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: isSaving ? null : closeDialog,
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: isSaving ? null : submitJournalEntry,
          child: Text(isSaving ? 'Saving...' : 'Save'),
        ),
      ],
    );
  }
}
