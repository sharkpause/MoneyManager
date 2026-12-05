import 'package:flutter/material.dart';

import '../../../core/formatters/rupiah_formatter.dart';
import '../../../domain/entities/asset.dart';
import '../../../domain/entities/category.dart';
import '../../../domain/entities/financial_event.dart';
import '../../../domain/entities/journal_entry.dart';
import '../../../domain/entities/obligation.dart';
import '../../../domain/reports/open_obligations_report.dart';
import '../../core/widgets/event_presentation.dart';
import '../../core/widgets/motion_widgets.dart';
import 'entity_form_dialogs.dart';
import 'event_form_dialog.dart';
import 'ledger_view_model.dart';

class EventsListPane extends StatelessWidget {
  const EventsListPane({
    super.key,
    required this.viewModel,
    required this.onEventTapped,
  });

  final LedgerViewModel viewModel;
  final void Function(FinancialEvent event) onEventTapped;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Search events, categories, accounts...',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: viewModel.updateSearchQuery,
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 180,
                  child: DropdownButtonFormField<EventType?>(
                    initialValue: viewModel.filterEventType,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Type'),
                    items: [
                      const DropdownMenuItem<EventType?>(
                        value: null,
                        child: Text('All types'),
                      ),
                      for (final eventType in EventType.values)
                        DropdownMenuItem<EventType?>(
                          value: eventType,
                          child: Text(
                            EventPresentation.label(eventType),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: viewModel.selectEventTypeFilter,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (viewModel.filteredEvents.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Text('No events match the current filter.'),
              ),
            ),
          )
        else
          for (final event in viewModel.filteredEvents)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: EventListCard(
                event: event,
                selected: viewModel.selectedEventID == event.id,
                subtitle: buildEventSubtitle(event),
                onTap: () => onEventTapped(event),
              ),
            ),
      ],
    );
  }

  String buildEventSubtitle(FinancialEvent event) {
    final parts = <String>[
      EventPresentation.label(event.type),
      EventPresentation.formatShortDate(event.occurredAt),
    ];
    if (event.categoryID != null) {
      parts.add(viewModel.categoryPathLabel(event.categoryID));
    }
    if (event.fromAssetID != null && event.toAssetID != null) {
      parts.add(
        '${viewModel.assetName(event.fromAssetID)} → ${viewModel.assetName(event.toAssetID)}',
      );
    } else if (event.fromAssetID != null) {
      parts.add(viewModel.assetName(event.fromAssetID));
    } else if (event.toAssetID != null) {
      parts.add(viewModel.assetName(event.toAssetID));
    }
    return parts.join(' • ');
  }
}

class EventListCard extends StatelessWidget {
  const EventListCard({
    super.key,
    required this.event,
    required this.selected,
    required this.subtitle,
    required this.onTap,
  });

  final FinancialEvent event;
  final bool selected;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: SmoothSurfaceCard(
        highlighted: selected,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(
              EventPresentation.icon(event.type),
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.title ?? EventPresentation.label(event.type),
                    style: theme.textTheme.titleSmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              RupiahFormatter.format(event.amountRp),
              style: theme.textTheme.titleSmall,
            ),
          ],
        ),
      ),
    );
  }
}

class EventDetailPane extends StatelessWidget {
  const EventDetailPane({
    super.key,
    required this.viewModel,
    required this.event,
    this.onDeleted,
  });

  final LedgerViewModel viewModel;
  final FinancialEvent event;
  final VoidCallback? onDeleted;

  Future<void> openEditDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => EventFormDialog(
        viewModel: viewModel,
        existingEvent: event,
      ),
    );
  }

  Future<void> confirmDelete(BuildContext context) async {
    await viewModel.deleteEvent(event.id);
    onDeleted?.call();
  }

  Future<void> openAddNoteDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => JournalEntryDialog(
        viewModel: viewModel,
        eventID: event.id,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final notes = viewModel.entriesForEvent(event.id);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(
                  EventPresentation.icon(event.type),
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    event.title ?? EventPresentation.label(event.type),
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Edit event',
                  onPressed: () => openEditDialog(context),
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: 'Delete event',
                  onPressed: () => confirmDelete(context),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              RupiahFormatter.format(event.amountRp),
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            DetailLine(
              label: 'Meaning',
              value: EventPresentation.label(event.type),
            ),
            DetailLine(
              label: 'Date',
              value: EventPresentation.formatShortDate(event.occurredAt),
            ),
            if (event.fromAssetID != null)
              DetailLine(
                label: 'From Asset',
                value: viewModel.assetName(event.fromAssetID),
              ),
            if (event.toAssetID != null)
              DetailLine(
                label: 'To Asset',
                value: viewModel.assetName(event.toAssetID),
              ),
            if (event.obligationID != null)
              DetailLine(
                label: 'Obligation',
                value: viewModel.obligationName(event.obligationID),
              ),
            if (event.categoryID != null)
              DetailLine(
                label: 'Category',
                value: viewModel.categoryPathLabel(event.categoryID),
              ),
            if (event.relatedEventID != null)
              DetailLine(
                label: 'Linked Event',
                value: viewModel.ledger.eventsByID[event.relatedEventID!]
                        ?.title ??
                    event.relatedEventID!,
              ),
            const Divider(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Journal Notes', style: theme.textTheme.titleMedium),
                TextButton.icon(
                  onPressed: () => openAddNoteDialog(context),
                  icon: const Icon(Icons.note_add_outlined, size: 18),
                  label: const Text('Add Note'),
                ),
              ],
            ),
            if (notes.isEmpty)
              Text(
                'No journal notes attached.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            else
              for (final note in notes)
                JournalNoteTile(
                  note: note,
                  onDelete: () => viewModel.deleteJournalEntry(note.id),
                ),
          ],
        ),
      ),
    );
  }
}

class AssetsManagementPane extends StatelessWidget {
  const AssetsManagementPane({
    super.key,
    required this.viewModel,
  });

  final LedgerViewModel viewModel;

  Future<void> openAssetDialog(BuildContext context, [Asset? asset]) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AssetFormDialog(
        viewModel: viewModel,
        existingAsset: asset,
      ),
    );
  }

  Future<void> openAssetNoteDialog(BuildContext context, Asset asset) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => JournalEntryDialog(
        viewModel: viewModel,
        assetID: asset.id,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final assets = viewModel.ledger.assets;
    if (assets.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Center(
            child: Text('No accounts or investments yet. Add one to begin.'),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final asset in assets)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          asset.type == AssetType.account
                              ? Icons.account_balance_wallet_outlined
                              : Icons.candlestick_chart_outlined,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                asset.name,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                [
                                  asset.type == AssetType.account
                                      ? 'Account'
                                      : 'Investment',
                                  if (asset.categoryID != null)
                                    viewModel.categoryPathLabel(asset.categoryID),
                                  if (asset.isArchived) 'Archived',
                                ].join(' • '),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          RupiahFormatter.format(
                            viewModel.snapshot.assetBalancesRp[asset.id] ?? 0,
                          ),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        TextButton.icon(
                          onPressed: () => openAssetNoteDialog(context, asset),
                          icon: const Icon(Icons.note_add_outlined, size: 16),
                          label: const Text('Note'),
                        ),
                        TextButton.icon(
                          onPressed: () => openAssetDialog(context, asset),
                          icon: const Icon(Icons.edit_outlined, size: 16),
                          label: const Text('Edit'),
                        ),
                        TextButton.icon(
                          onPressed: () => viewModel.toggleArchiveAsset(asset),
                          icon: Icon(
                            asset.isArchived
                                ? Icons.unarchive_outlined
                                : Icons.archive_outlined,
                            size: 16,
                          ),
                          label: Text(asset.isArchived ? 'Unarchive' : 'Archive'),
                        ),
                      ],
                    ),
                    for (final note in viewModel.entriesForAsset(asset.id))
                      JournalNoteTile(
                        note: note,
                        onDelete: () => viewModel.deleteJournalEntry(note.id),
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class ObligationsManagementPane extends StatelessWidget {
  const ObligationsManagementPane({
    super.key,
    required this.viewModel,
  });

  final LedgerViewModel viewModel;

  Future<void> openObligationDialog(
    BuildContext context, [
    Obligation? obligation,
  ]) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => ObligationFormDialog(
        viewModel: viewModel,
        existingObligation: obligation,
      ),
    );
  }

  Future<void> openQuickSettlementEvent(
    BuildContext context, {
    required EventType type,
    required ObligationSummary summary,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => EventFormDialog(
        viewModel: viewModel,
        initialType: type,
        initialObligationID: summary.obligation.id,
        initialAmountRp: summary.remainingRp > 0 ? summary.remainingRp : null,
      ),
    );
  }

  Future<void> openObligationNoteDialog(
    BuildContext context,
    Obligation obligation,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => JournalEntryDialog(
        viewModel: viewModel,
        obligationID: obligation.id,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allSummaries = [
      ...viewModel.obligationsReport.owedToMe,
      ...viewModel.obligationsReport.owedByMe,
    ];

    if (allSummaries.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Center(
            child: Text('No obligations tracked yet.'),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final summary in allSummaries)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                summary.obligation.name,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                [
                                  summary.obligation.direction ==
                                          ObligationDirection.owedToMe
                                      ? 'Owed To Me'
                                      : 'Owed By Me',
                                  if (summary.obligation.counterparty != null)
                                    summary.obligation.counterparty!,
                                  if (summary.obligation.isClosed) 'Closed',
                                ].join(' • '),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              RupiahFormatter.format(summary.remainingRp),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              'of ${RupiahFormatter.format(summary.totalCreatedRp)}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                        IconButton(
                          tooltip: 'Edit obligation',
                          onPressed: () => openObligationDialog(
                            context,
                            summary.obligation,
                          ),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (summary.obligation.direction ==
                            ObligationDirection.owedToMe) ...[
                          OutlinedButton.icon(
                            onPressed: () => openQuickSettlementEvent(
                              context,
                              type: EventType.reimbursement,
                              summary: summary,
                            ),
                            icon: const Icon(Icons.handshake_outlined, size: 16),
                            label: const Text('Reimburse'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => openQuickSettlementEvent(
                              context,
                              type: EventType.badDebt,
                              summary: summary,
                            ),
                            icon: const Icon(Icons.money_off_outlined, size: 16),
                            label: const Text('Bad Debt'),
                          ),
                        ] else ...[
                          OutlinedButton.icon(
                            onPressed: () => openQuickSettlementEvent(
                              context,
                              type: EventType.debtPayment,
                              summary: summary,
                            ),
                            icon: const Icon(Icons.payments_outlined, size: 16),
                            label: const Text('Pay Installment'),
                          ),
                        ],
                        TextButton.icon(
                          onPressed: () => openObligationNoteDialog(
                            context,
                            summary.obligation,
                          ),
                          icon: const Icon(Icons.note_add_outlined, size: 16),
                          label: const Text('Note'),
                        ),
                        TextButton(
                          onPressed: () => viewModel
                              .toggleCloseObligation(summary.obligation),
                          child: Text(
                            summary.obligation.isClosed ? 'Reopen' : 'Close',
                          ),
                        ),
                      ],
                    ),
                    for (final note
                        in viewModel.entriesForObligation(summary.obligation.id))
                      JournalNoteTile(
                        note: note,
                        onDelete: () => viewModel.deleteJournalEntry(note.id),
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class CategoriesManagementPane extends StatelessWidget {
  const CategoriesManagementPane({
    super.key,
    required this.viewModel,
  });

  final LedgerViewModel viewModel;

  Future<void> openCategoryDialog(
    BuildContext context, {
    Category? existing,
    String? initialParentID,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => CategoryFormDialog(
        viewModel: viewModel,
        existingCategory: existing,
        initialParentID: initialParentID,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tree = viewModel.flattenedCategoryTree;
    if (tree.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Center(
            child: Text('No categories yet. Create categories like Food or Salary.'),
          ),
        ),
      );
    }

    return Card(
      child: Column(
        children: [
          for (final entry in tree)
            ListTile(
              contentPadding: EdgeInsets.only(
                left: 16.0 + entry.depth * 22.0,
                right: 8,
              ),
              leading: CircleAvatar(
                radius: 10,
                backgroundColor: entry.category.color != null
                    ? Color(entry.category.color!)
                    : Theme.of(context).colorScheme.primaryContainer,
              ),
              title: Text(entry.category.name),
              subtitle: entry.category.isArchived
                  ? const Text('Archived')
                  : null,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Add subcategory',
                    onPressed: () => openCategoryDialog(
                      context,
                      initialParentID: entry.category.id,
                    ),
                    icon: const Icon(Icons.subdirectory_arrow_right),
                  ),
                  IconButton(
                    tooltip: 'Edit category',
                    onPressed: () => openCategoryDialog(
                      context,
                      existing: entry.category,
                    ),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    tooltip: entry.category.isArchived ? 'Unarchive' : 'Archive',
                    onPressed: () =>
                        viewModel.toggleArchiveCategory(entry.category),
                    icon: Icon(
                      entry.category.isArchived
                          ? Icons.unarchive_outlined
                          : Icons.archive_outlined,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class DetailLine extends StatelessWidget {
  const DetailLine({
    super.key,
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}

class JournalNoteTile extends StatelessWidget {
  const JournalNoteTile({
    super.key,
    required this.note,
    required this.onDelete,
  });

  final JournalEntry note;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(note.content),
                  const SizedBox(height: 2),
                  Text(
                    EventPresentation.formatShortDate(note.occurredAt),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Delete note',
              onPressed: onDelete,
              icon: const Icon(Icons.close, size: 16),
            ),
          ],
        ),
      ),
    );
  }
}
