import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/formatters/rupiah_formatter.dart';
import '../../../core/result/result.dart';
import '../../../domain/entities/budget.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/hierarchical_category_selector.dart';
import '../../core/widgets/keyboard_dismiss.dart';
import '../../core/widgets/motion_widgets.dart';
import 'overview_view_model.dart';

class BudgetFormDialog extends StatefulWidget {
  const BudgetFormDialog({
    super.key,
    required this.viewModel,
    this.existingBudget,
  });

  final OverviewViewModel viewModel;
  final Budget? existingBudget;

  @override
  State<BudgetFormDialog> createState() => BudgetFormDialogState();
}

class BudgetFormDialogState extends State<BudgetFormDialog> {
  String? selectedCategoryID;
  String? autoFilledName;
  String? errorMessage;
  bool isSaving = false;

  late final TextEditingController nameController;
  late final TextEditingController limitController;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingBudget;
    selectedCategoryID = existing?.categoryID;
    nameController = TextEditingController(text: existing?.name ?? '');
    limitController = TextEditingController(
      text: existing != null ? existing.monthlyLimitRp.toString() : '',
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    limitController.dispose();
    super.dispose();
  }

  void handleCategoryChanged(String? categoryID) {
    setState(() {
      selectedCategoryID = categoryID;
      errorMessage = null;
      final currentName = nameController.text.trim();
      final canAutofill =
          currentName.isEmpty || currentName == autoFilledName;
      if (canAutofill) {
        final nextCategoryName = categoryID == null
            ? 'All Spending'
            : widget.viewModel.ledger.categoriesByID[categoryID]?.name;
        if (nextCategoryName != null) {
          nameController.text = nextCategoryName;
          autoFilledName = nextCategoryName;
        }
      }
    });
  }

  void handleLimitChanged(String value) {
    setState(() => errorMessage = null);
  }

  void closeDialog() {
    Navigator.of(context).pop();
  }

  Future<void> submitBudget() async {
    final name = nameController.text.trim();
    if (name.isEmpty) {
      setState(() => errorMessage = 'Budget name cannot be empty.');
      return;
    }

    final monthlyLimitRp = int.tryParse(limitController.text.trim());
    if (monthlyLimitRp == null || monthlyLimitRp <= 0) {
      setState(
        () => errorMessage = 'Monthly allocation must be greater than zero.',
      );
      return;
    }

    setState(() {
      isSaving = true;
      errorMessage = null;
    });

    final existing = widget.existingBudget;
    final nowMilliseconds = widget.viewModel.clockMilliseconds();
    final budget = Budget(
      id: existing?.id ?? widget.viewModel.generateID(),
      name: name,
      categoryID: selectedCategoryID,
      monthlyLimitRp: monthlyLimitRp,
      sortOrder: existing?.sortOrder ?? 0,
      createdAt: existing?.createdAt ?? nowMilliseconds,
      updatedAt: nowMilliseconds,
    );

    final result = await widget.viewModel.saveBudget(budget);
    if (!mounted) return;
    if (result is Err<Budget>) {
      setState(() {
        isSaving = false;
        errorMessage = result.message;
      });
      return;
    }
    Navigator.of(context).pop();
  }

  Widget buildLivePreviewCard(
    BuildContext context, {
    required int spentThisMonthRp,
    required int? parsedLimitRp,
  }) {
    final theme = Theme.of(context);
    final daysLeft = widget.viewModel.daysLeftInMonth;
    final dayWord = daysLeft == 1 ? 'day' : 'days';

    if (parsedLimitRp == null || parsedLimitRp <= 0) {
      return SmoothSurfaceCard(
        elevation: AppElevation.subtle,
        padding: const EdgeInsets.all(12),
        child: Text(
          'Used this month: ${RupiahFormatter.format(spentThisMonthRp)} ($daysLeft $dayWord left)',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    final remainingRp = parsedLimitRp - spentThisMonthRp;
    final dailyAllowanceRp = remainingRp > 0 ? remainingRp ~/ daysLeft : 0;
    final isOverBudget = remainingRp < 0;

    return SmoothSurfaceCard(
      elevation: AppElevation.subtle,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isOverBudget
                ? 'Over budget by ${RupiahFormatter.format(-remainingRp)}'
                : '${RupiahFormatter.format(dailyAllowanceRp)} / day',
            style: theme.textTheme.titleMedium?.copyWith(
              color: isOverBudget
                  ? theme.colorScheme.error
                  : theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            isOverBudget
                ? 'Used ${RupiahFormatter.format(spentThisMonthRp)} • $daysLeft $dayWord left'
                : 'Used ${RupiahFormatter.format(spentThisMonthRp)} • ${RupiahFormatter.format(remainingRp)} left ÷ $daysLeft $dayWord',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existingBudget;
    final isEditing = existing != null;
    final parsedLimitRp = int.tryParse(limitController.text.trim());
    final spentThisMonthRp =
        widget.viewModel.currentMonthSpentForCategory(selectedCategoryID);

    return AlertDialog(
      title: Text(isEditing ? 'Edit Daily Budget' : 'New Daily Budget'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              HierarchicalCategorySelector(
                categories: widget.viewModel.ledger.categories,
                selectedCategoryID: selectedCategoryID,
                labelText: 'Category (Optional)',
                nullLabel: 'All monthly spending',
                onChanged: handleCategoryChanged,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameController,
                onTapOutside: KeyboardDismiss.onTapOutside,
                decoration: const InputDecoration(
                  labelText: 'Name (e.g. Enjoyments)',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: limitController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onTapOutside: KeyboardDismiss.onTapOutside,
                onChanged: handleLimitChanged,
                decoration: InputDecoration(
                  labelText: 'Monthly Allocation (Rp)',
                  helperText: parsedLimitRp != null && parsedLimitRp > 0
                      ? RupiahFormatter.format(parsedLimitRp)
                      : 'Whole Rupiah integer (e.g. 400000)',
                ),
              ),
              const SizedBox(height: 12),
              buildLivePreviewCard(
                context,
                spentThisMonthRp: spentThisMonthRp,
                parsedLimitRp: parsedLimitRp,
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
          onPressed: isSaving ? null : submitBudget,
          child: Text(isSaving ? 'Saving...' : 'Save'),
        ),
      ],
    );
  }
}
