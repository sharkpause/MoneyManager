import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/formatters/rupiah_formatter.dart';
import '../../../core/result/result.dart';
import '../../../domain/entities/asset.dart';
import '../../../domain/entities/financial_event.dart';
import '../../../domain/entities/obligation.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/event_presentation.dart';
import '../../core/widgets/hierarchical_category_selector.dart';
import '../../core/widgets/keyboard_dismiss.dart';
import '../../core/widgets/motion_widgets.dart';
import 'ledger_view_model.dart';

class EventFormDialog extends StatefulWidget {
  const EventFormDialog({
    super.key,
    required this.viewModel,
    this.existingEvent,
    this.initialType,
    this.initialObligationID,
    this.initialAmountRp,
  });

  final LedgerViewModel viewModel;
  final FinancialEvent? existingEvent;
  final EventType? initialType;
  final String? initialObligationID;
  final int? initialAmountRp;

  @override
  State<EventFormDialog> createState() => EventFormDialogState();
}

class EventFormDialogState extends State<EventFormDialog> {
  late EventType selectedType;
  late DateTime selectedDate;
  late bool adjustmentIsIncrease;
  String? fromAssetID;
  String? toAssetID;
  String? obligationID;
  String? categoryID;
  String? tipCategoryID;
  String? relatedEventID;
  String? errorMessage;
  bool isSaving = false;

  late final TextEditingController amountController;
  late final TextEditingController titleController;
  late final TextEditingController journalController;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingEvent;
    selectedType = existing?.type ?? widget.initialType ?? EventType.expense;
    selectedDate = existing != null
        ? DateTime.fromMillisecondsSinceEpoch(existing.occurredAt)
        : DateTime.now();
    adjustmentIsIncrease = existing != null ? existing.toAssetID != null : true;
    fromAssetID = existing?.fromAssetID;
    toAssetID = existing?.toAssetID;
    obligationID = existing?.obligationID ?? widget.initialObligationID;
    categoryID = existing?.categoryID;
    relatedEventID = existing?.relatedEventID;

    final initialAmount = existing?.amountRp ?? widget.initialAmountRp;
    amountController = TextEditingController(
      text: initialAmount != null ? initialAmount.toString() : '',
    );
    titleController = TextEditingController(text: existing?.title ?? '');
    journalController = TextEditingController();
  }

  @override
  void dispose() {
    amountController.dispose();
    titleController.dispose();
    journalController.dispose();
    super.dispose();
  }

  bool get needsFromAsset => switch (selectedType) {
    EventType.expense ||
    EventType.transfer ||
    EventType.investmentPurchase ||
    EventType.investmentSale ||
    EventType.temporaryExpense ||
    EventType.debtPayment ||
    EventType.assetDepreciation => true,
    EventType.adjustment => !adjustmentIsIncrease,
    _ => false,
  };

  bool get needsToAsset => switch (selectedType) {
    EventType.income ||
    EventType.transfer ||
    EventType.investmentPurchase ||
    EventType.investmentSale ||
    EventType.reimbursement ||
    EventType.refund ||
    EventType.assetAppreciation => true,
    EventType.adjustment => adjustmentIsIncrease,
    _ => false,
  };

  AssetType? get expectedFromAssetType => switch (selectedType) {
    EventType.investmentSale || EventType.assetDepreciation => AssetType.investment,
    EventType.adjustment => null,
    _ => AssetType.account,
  };

  AssetType? get expectedToAssetType => switch (selectedType) {
    EventType.investmentPurchase || EventType.assetAppreciation => AssetType.investment,
    EventType.adjustment => null,
    _ => AssetType.account,
  };

  ObligationDirection? get expectedObligationDirection => switch (selectedType) {
    EventType.temporaryExpense ||
    EventType.reimbursement ||
    EventType.badDebt => ObligationDirection.owedToMe,
    EventType.debtCreation || EventType.debtPayment => ObligationDirection.owedByMe,
    _ => null,
  };

  bool get supportsCategory =>
      selectedType != EventType.adjustment && selectedType != EventType.transfer;

  bool get requiresCategory => switch (selectedType) {
    EventType.income || EventType.expense || EventType.badDebt || EventType.debtPayment => true,
    _ => false,
  };

  bool get needsRelatedEvent => selectedType == EventType.refund;

  List<Asset> filteredAssets(AssetType? expectedType) {
    return widget.viewModel.ledger.assets
        .where((asset) {
          if (asset.isArchived) return false;
          if (expectedType == null) return true;
          return asset.type == expectedType;
        })
        .toList(growable: false);
  }

  List<Obligation> filteredObligations(ObligationDirection? direction) {
    if (direction == null) return const [];
    return widget.viewModel.ledger.obligations
        .where((obligation) => !obligation.isClosed && obligation.direction == direction)
        .toList(growable: false);
  }

  List<FinancialEvent> refundableEvents() {
    final excludingID = widget.existingEvent?.id;
    return widget.viewModel.ledger.events
        .where((event) {
          if (event.type != EventType.expense && event.type != EventType.badDebt) {
            return false;
          }
          return widget.viewModel.remainingRefundableRp(event.id, excludingEventID: excludingID) >
              0;
        })
        .toList(growable: false);
  }

  void handleTypeChanged(EventType? nextType) {
    if (nextType == null || nextType == selectedType) return;
    setState(() {
      selectedType = nextType;
      errorMessage = null;
      if (!needsFromAsset) fromAssetID = null;
      if (!needsToAsset) toAssetID = null;
      if (expectedObligationDirection == null) obligationID = null;
      if (nextType != EventType.reimbursement) tipCategoryID = null;
      if (!needsRelatedEvent) relatedEventID = null;
    });
  }

  void handleAdjustmentDirectionChanged(Set<bool> selection) {
    if (selection.isEmpty) return;
    final nextIsIncrease = selection.first;
    setState(() {
      adjustmentIsIncrease = nextIsIncrease;
      if (nextIsIncrease) {
        toAssetID ??= fromAssetID;
        fromAssetID = null;
      } else {
        fromAssetID ??= toAssetID;
        toAssetID = null;
      }
    });
  }

  void handleFromAssetChanged(String? value) {
    setState(() => fromAssetID = value);
  }

  void handleToAssetChanged(String? value) {
    setState(() => toAssetID = value);
  }

  void handleObligationChanged(String? value) {
    setState(() => obligationID = value);
  }

  void handleCategoryChanged(String? value) {
    setState(() => categoryID = value);
  }

  void handleTipCategoryChanged(String? value) {
    setState(() {
      tipCategoryID = value;
      errorMessage = null;
    });
  }

  void handleRelatedEventChanged(String? value) {
    setState(() => relatedEventID = value);
  }

  void handleAmountChanged(String value) {
    setState(() => errorMessage = null);
  }

  Future<void> pickOccurredDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() {
      selectedDate = DateTime(
        picked.year,
        picked.month,
        picked.day,
        selectedDate.hour,
        selectedDate.minute,
      );
    });
  }

  void closeDialog() {
    Navigator.of(context).pop();
  }

  Future<void> submitEvent() async {
    final parsedAmount = int.tryParse(amountController.text.trim());
    if (parsedAmount == null || parsedAmount <= 0) {
      setState(() => errorMessage = 'Enter a whole Rupiah amount above 0.');
      return;
    }

    setState(() {
      isSaving = true;
      errorMessage = null;
    });

    final nowMilliseconds = widget.viewModel.clockMilliseconds();
    final existing = widget.existingEvent;
    final trimmedTitle = titleController.text.trim();

    final event = FinancialEvent(
      id: existing?.id ?? widget.viewModel.generateID(),
      type: selectedType,
      amountRp: parsedAmount,
      occurredAt: selectedDate.millisecondsSinceEpoch,
      title: trimmedTitle.isEmpty ? null : trimmedTitle,
      fromAssetID: needsFromAsset ? fromAssetID : null,
      toAssetID: needsToAsset ? toAssetID : null,
      obligationID: expectedObligationDirection != null ? obligationID : null,
      categoryID: supportsCategory ? categoryID : null,
      relatedEventID: needsRelatedEvent ? relatedEventID : null,
      createdAt: existing?.createdAt ?? nowMilliseconds,
      updatedAt: nowMilliseconds,
    );

    final existingObligationID = obligationID;
    final remainingObligationRp = existingObligationID == null
        ? 0
        : widget.viewModel.remainingObligationRp(existingObligationID);
    final shouldSplitTip = existing == null &&
        selectedType == EventType.reimbursement &&
        existingObligationID != null &&
        remainingObligationRp > 0 &&
        parsedAmount > remainingObligationRp;

    final result = shouldSplitTip
        ? await widget.viewModel.saveReimbursementWithTip(
            reimbursementDraft: event,
            tipCategoryID: tipCategoryID,
            initialJournalContent: journalController.text,
          )
        : await widget.viewModel.saveEvent(
            event,
            initialJournalContent: existing == null ? journalController.text : null,
          );

    if (!mounted) return;

    if (result is Err<FinancialEvent>) {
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
    final isEditing = widget.existingEvent != null;
    final parsedPreviewAmount = int.tryParse(amountController.text.trim());
    final amountHelperText = parsedPreviewAmount != null && parsedPreviewAmount > 0
        ? RupiahFormatter.format(parsedPreviewAmount)
        : 'Whole Rupiah integer (e.g. 50000)';

    final fromOptions = filteredAssets(expectedFromAssetType);
    final safeFromAssetID = fromOptions.any((asset) => asset.id == fromAssetID)
        ? fromAssetID
        : null;

    final toOptions = filteredAssets(expectedToAssetType);
    final safeToAssetID = toOptions.any((asset) => asset.id == toAssetID) ? toAssetID : null;

    final obligationOptions = filteredObligations(expectedObligationDirection);
    final safeObligationID = obligationOptions.any((item) => item.id == obligationID)
        ? obligationID
        : null;

    final remainingReceivableRp = !isEditing &&
            selectedType == EventType.reimbursement &&
            safeObligationID != null
        ? widget.viewModel.remainingObligationRp(safeObligationID)
        : 0;
    final tipAmountRp = remainingReceivableRp > 0 &&
            parsedPreviewAmount != null &&
            parsedPreviewAmount > remainingReceivableRp
        ? parsedPreviewAmount - remainingReceivableRp
        : 0;
    final shouldSplitTip = tipAmountRp > 0;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final refundTargets = refundableEvents();
    final safeRelatedEventID = refundTargets.any((event) => event.id == relatedEventID)
        ? relatedEventID
        : null;

    final formattedDate =
        '${selectedDate.year}-${selectedDate.month.toString().padLeft(2, '0')}-${selectedDate.day.toString().padLeft(2, '0')}';

    return AlertDialog(
      title: Text(isEditing ? 'Edit Event' : 'Record Event'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<EventType>(
                initialValue: selectedType,
                isExpanded: true,
                menuMaxHeight: AppTheme.dropdownMenuMaxHeight,
                decoration: const InputDecoration(labelText: 'Event Type'),
                items: [
                  for (final eventType in EventType.values)
                    DropdownMenuItem(
                      value: eventType,
                      child: Text(
                        EventPresentation.label(eventType),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: handleTypeChanged,
              ),
              const SizedBox(height: 12),
              SmoothExpandable(
                visible: selectedType == EventType.adjustment,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(
                        value: true,
                        label: Text('Increase (+)'),
                        icon: Icon(Icons.add),
                      ),
                      ButtonSegment(
                        value: false,
                        label: Text('Decrease (-)'),
                        icon: Icon(Icons.remove),
                      ),
                    ],
                    selected: {adjustmentIsIncrease},
                    onSelectionChanged: handleAdjustmentDirectionChanged,
                  ),
                ),
              ),
              TextField(
                controller: amountController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(labelText: 'Amount (Rp)', helperText: amountHelperText),
                onTapOutside: KeyboardDismiss.onTapOutside,
                onChanged: handleAmountChanged,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleController,
                onTapOutside: KeyboardDismiss.onTapOutside,
                decoration: const InputDecoration(labelText: 'Title (Optional)'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: pickOccurredDate,
                icon: const Icon(Icons.calendar_today_outlined, size: 18),
                label: Text(formattedDate),
              ),
              SmoothExpandable(
                visible: needsFromAsset,
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: DropdownButtonFormField<String>(
                    initialValue: safeFromAssetID,
                    isExpanded: true,
                    menuMaxHeight: AppTheme.dropdownMenuMaxHeight,
                    decoration: InputDecoration(
                      labelText: expectedFromAssetType == AssetType.investment
                          ? 'From Investment'
                          : 'From Asset',
                    ),
                    items: [
                      for (final asset in fromOptions)
                        DropdownMenuItem(
                          value: asset.id,
                          child: Text(asset.name, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: handleFromAssetChanged,
                  ),
                ),
              ),
              SmoothExpandable(
                visible: needsToAsset,
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: DropdownButtonFormField<String>(
                    initialValue: safeToAssetID,
                    isExpanded: true,
                    menuMaxHeight: AppTheme.dropdownMenuMaxHeight,
                    decoration: InputDecoration(
                      labelText: expectedToAssetType == AssetType.investment
                          ? 'To Investment'
                          : 'To Asset',
                    ),
                    items: [
                      for (final asset in toOptions)
                        DropdownMenuItem(
                          value: asset.id,
                          child: Text(asset.name, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: handleToAssetChanged,
                  ),
                ),
              ),
              SmoothExpandable(
                visible: expectedObligationDirection != null,
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: DropdownButtonFormField<String>(
                    initialValue: safeObligationID,
                    isExpanded: true,
                    menuMaxHeight: AppTheme.dropdownMenuMaxHeight,
                    decoration: InputDecoration(
                      labelText: expectedObligationDirection == ObligationDirection.owedToMe
                          ? 'Receivable (Owed To Me)'
                          : 'Debt (Owed By Me)',
                    ),
                    items: [
                      for (final obligation in obligationOptions)
                        DropdownMenuItem(
                          value: obligation.id,
                          child: Text(
                            '${obligation.name} (${RupiahFormatter.format(widget.viewModel.remainingObligationRp(obligation.id))} left)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: handleObligationChanged,
                  ),
                ),
              ),
              SmoothExpandable(
                visible: shouldSplitTip,
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.call_split_outlined,
                              size: 18,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Automatic tip split',
                              style: textTheme.titleSmall,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Reimbursement: ${RupiahFormatter.format(remainingReceivableRp)} (settles receivable)',
                          style: textTheme.bodySmall,
                        ),
                        Text(
                          'Tip (Income): ${RupiahFormatter.format(tipAmountRp)} → same To Asset',
                          style: textTheme.bodySmall,
                        ),
                        const SizedBox(height: 10),
                        HierarchicalCategorySelector(
                          categories: widget.viewModel.ledger.categories,
                          selectedCategoryID: tipCategoryID,
                          labelText: 'Tip Income Category *',
                          allowNull: false,
                          nullLabel: 'Select tip category',
                          onChanged: handleTipCategoryChanged,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SmoothExpandable(
                visible: needsRelatedEvent,
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: DropdownButtonFormField<String>(
                    initialValue: safeRelatedEventID,
                    isExpanded: true,
                    menuMaxHeight: AppTheme.dropdownMenuMaxHeight,
                    decoration: const InputDecoration(labelText: 'Refunded Original Event'),
                    items: [
                      for (final event in refundTargets)
                        DropdownMenuItem(
                          value: event.id,
                          child: Text(
                            '${event.title ?? EventPresentation.label(event.type)} (${RupiahFormatter.format(widget.viewModel.remainingRefundableRp(event.id, excludingEventID: widget.existingEvent?.id))} left)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: handleRelatedEventChanged,
                  ),
                ),
              ),
              SmoothExpandable(
                visible: supportsCategory,
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: HierarchicalCategorySelector(
                    categories: widget.viewModel.ledger.categories,
                    selectedCategoryID: categoryID,
                    labelText: requiresCategory
                        ? 'Category *'
                        : 'Category (Optional)',
                    allowNull: !requiresCategory,
                    nullLabel: 'No category',
                    onChanged: handleCategoryChanged,
                  ),
                ),
              ),
              if (!isEditing) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: journalController,
                  maxLines: 2,
                  onTapOutside: KeyboardDismiss.onTapOutside,
                  decoration: const InputDecoration(labelText: 'Journal Note (Optional)'),
                ),
              ],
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
        TextButton(onPressed: isSaving ? null : closeDialog, child: const Text('Cancel')),
        FilledButton(
          onPressed: isSaving ? null : submitEvent,
          child: Text(isSaving ? 'Saving...' : 'Save'),
        ),
      ],
    );
  }
}
