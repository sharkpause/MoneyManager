import 'package:flutter/material.dart';

import '../../../core/formatters/rupiah_formatter.dart';
import '../../../domain/entities/budget.dart';
import '../../../domain/reports/budget_calculator.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/motion_widgets.dart';
import 'budget_form_dialog.dart';
import 'overview_view_model.dart';

class NetWorthSummaryCard extends StatelessWidget {
  const NetWorthSummaryCard({
    super.key,
    required this.viewModel,
  });

  final OverviewViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: AppElevation.hero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Current Net Worth', style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              RupiahFormatter.format(viewModel.currentNetWorthRp),
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: 12),
            AmountRow(
              label: 'Projected Net Worth',
              amountRp: viewModel.projectedNetWorthRp,
            ),
          ],
        ),
      ),
    );
  }
}

class DailyBudgetsCard extends StatelessWidget {
  const DailyBudgetsCard({
    super.key,
    required this.viewModel,
  });

  final OverviewViewModel viewModel;

  Future<void> openBudgetDialog(
    BuildContext context, [
    Budget? existingBudget,
  ]) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => BudgetFormDialog(
        viewModel: viewModel,
        existingBudget: existingBudget,
      ),
    );
  }

  Future<void> confirmDeleteBudget(
    BuildContext context,
    DailyBudgetStatus status,
  ) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        return AlertDialog(
          title: Text('Delete "${status.displayName}"?'),
          content: const Text(
            'Removes this monthly budget calculator from Overview without affecting any events or reports.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: theme.colorScheme.error,
                foregroundColor: theme.colorScheme.onError,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
    if (shouldDelete == true) {
      await viewModel.deleteBudget(status.budget.id);
    }
  }

  Color progressColorForStatus(
    BuildContext context,
    DailyBudgetStatus status,
  ) {
    final theme = Theme.of(context);
    if (status.isOverBudget) {
      return theme.colorScheme.error;
    }
    if (status.usedFraction >= 0.8) {
      return const Color(0xFFD97706);
    }
    return theme.colorScheme.primary;
  }

  Widget buildBudgetTile(BuildContext context, DailyBudgetStatus status) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final progressColor = progressColorForStatus(context, status);
    final showScopeSubtitle = status.scopeLabel != status.displayName;
    final headlineText = status.isOverBudget
        ? 'Over by ${RupiahFormatter.format(status.overBudgetRp)}'
        : '${RupiahFormatter.format(status.dailyAllowanceRp)} / day';

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: SmoothSurfaceCard(
        elevation: AppElevation.subtle,
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        status.displayName,
                        style: theme.textTheme.titleSmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (showScopeSubtitle)
                        Text(
                          status.scopeLabel,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  headlineText,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: status.isOverBudget
                        ? colorScheme.error
                        : colorScheme.primary,
                  ),
                ),
                IconButton(
                  tooltip: 'Edit budget',
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.all(4),
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 28,
                  ),
                  onPressed: () => openBudgetDialog(context, status.budget),
                  icon: const Icon(Icons.edit_outlined, size: 17),
                ),
                IconButton(
                  tooltip: 'Delete budget',
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.all(4),
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 28,
                  ),
                  onPressed: () => confirmDeleteBudget(context, status),
                  icon: Icon(
                    Icons.delete_outline,
                    size: 17,
                    color: colorScheme.error,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: status.usedFraction,
                minHeight: 6,
                backgroundColor:
                    colorScheme.surfaceContainerHighest.withValues(alpha: 0.7),
                valueColor: AlwaysStoppedAnimation<Color>(progressColor),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    'Used ${RupiahFormatter.format(status.spentThisMonthRp)} / ${RupiahFormatter.format(status.monthlyLimitRp)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  status.isOverBudget
                      ? 'Rp 0 / day'
                      : '${RupiahFormatter.format(status.remainingRp)} left',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: status.isOverBudget
                        ? colorScheme.error
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dayWord = viewModel.daysLeftInMonth == 1 ? 'day' : 'days';

    return Card(
      elevation: AppElevation.prominent,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Daily Budgets', style: theme.textTheme.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        '${viewModel.daysLeftInMonth} $dayWord left this month',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: () => openBudgetDialog(context),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Budget'),
                ),
              ],
            ),
            if (viewModel.dailyBudgets.isEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Set a monthly allocation to track how much you can spend per day.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ] else
              for (final status in viewModel.dailyBudgets)
                buildBudgetTile(context, status),
          ],
        ),
      ),
    );
  }
}

class MonthlyCashFlowCard extends StatelessWidget {
  const MonthlyCashFlowCard({
    super.key,
    required this.viewModel,
  });

  final OverviewViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spendToIncomePercent = viewModel.monthlySpendToIncomePercent;
    final spendToIncomeLabel = spendToIncomePercent == null
        ? '—'
        : '${spendToIncomePercent.toStringAsFixed(1)}%';

    return Card(
      elevation: AppElevation.prominent,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('This Month', style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            AmountRow(
              label: 'Income',
              amountRp: viewModel.monthlyIncomeRp,
            ),
            const SizedBox(height: 6),
            AmountRow(
              label: 'Spending',
              amountRp: viewModel.monthlySpendingRp,
            ),
            const SizedBox(height: 6),
            LabelValueRow(
              label: 'Spend-to-Income',
              value: spendToIncomeLabel,
            ),
          ],
        ),
      ),
    );
  }
}

class AssetsSummaryCard extends StatelessWidget {
  const AssetsSummaryCard({
    super.key,
    required this.viewModel,
  });

  final OverviewViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasActiveAssets =
        viewModel.accounts.isNotEmpty || viewModel.investments.isNotEmpty;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Assets', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            if (!hasActiveAssets)
              const Text('No active accounts or investments yet.')
            else ...[
              for (final accountEntry in viewModel.accounts)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: AmountRow(
                    label: accountEntry.asset.name,
                    amountRp: accountEntry.balanceRp,
                  ),
                ),
              for (final investmentEntry in viewModel.investments)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: AmountRow(
                    label: '${investmentEntry.asset.name} (Investment)',
                    amountRp: investmentEntry.balanceRp,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class ObligationsAndRecentCard extends StatelessWidget {
  const ObligationsAndRecentCard({
    super.key,
    required this.viewModel,
  });

  final OverviewViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Open Obligations', style: theme.textTheme.titleMedium),
                const SizedBox(height: 10),
                AmountRow(
                  label: 'Owed To Me',
                  amountRp: viewModel.totalOwedToMeRp,
                ),
                const SizedBox(height: 6),
                AmountRow(
                  label: 'Owed By Me',
                  amountRp: viewModel.totalOwedByMeRp,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          elevation: AppElevation.subtle,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Recent Activity', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                if (viewModel.recentEvents.isEmpty)
                  const Text('No events recorded yet.')
                else
                  for (final event in viewModel.recentEvents)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: AmountRow(
                        label: event.title ?? event.type.databaseValue,
                        amountRp: event.amountRp,
                      ),
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class AmountRow extends StatelessWidget {
  const AmountRow({
    super.key,
    required this.label,
    required this.amountRp,
  });

  final String label;
  final int amountRp;

  @override
  Widget build(BuildContext context) {
    return LabelValueRow(
      label: label,
      value: RupiahFormatter.format(amountRp),
    );
  }
}

class LabelValueRow extends StatelessWidget {
  const LabelValueRow({
    super.key,
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
        const SizedBox(width: 12),
        Text(
          value,
          style: Theme.of(context).textTheme.titleSmall,
        ),
      ],
    );
  }
}
