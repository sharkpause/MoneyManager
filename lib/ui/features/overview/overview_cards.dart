import 'package:flutter/material.dart';

import '../../../core/formatters/rupiah_formatter.dart';
import '../../core/theme/app_theme.dart';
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
