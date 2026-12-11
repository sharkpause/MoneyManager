import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/formatters/rupiah_formatter.dart';
import '../../../domain/reports/category_rollup.dart';
import '../../../domain/reports/report_lens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/event_presentation.dart';
import '../../core/widgets/hierarchical_category_selector.dart';
import '../../core/widgets/motion_widgets.dart';
import 'report_charts.dart';
import 'reports_view_model.dart';

class PeriodSelectorHeader extends StatelessWidget {
  const PeriodSelectorHeader({
    super.key,
    required this.viewModel,
  });

  final ReportsViewModel viewModel;

  void handleFlowTabChanged(Set<FlowTab> selection) {
    if (selection.isEmpty) return;
    viewModel.selectFlowTab(selection.first);
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: AppElevation.subtle,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Previous month',
                  onPressed: viewModel.previousMonth,
                  icon: const Icon(Icons.chevron_left),
                ),
                Flexible(
                  child: Text(
                    viewModel.selectedMonthLabel,
                    style: Theme.of(context).textTheme.titleMedium,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  tooltip: 'Next month',
                  onPressed: viewModel.nextMonth,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                SegmentedButton<FlowTab>(
                  segments: const [
                    ButtonSegment(
                      value: FlowTab.outflows,
                      label: Text('Outflows'),
                    ),
                    ButtonSegment(
                      value: FlowTab.inflows,
                      label: Text('Inflows'),
                    ),
                  ],
                  selected: {viewModel.activeFlowTab},
                  onSelectionChanged: handleFlowTabChanged,
                ),
                IconButton(
                  tooltip: 'Customize report lenses',
                  onPressed: viewModel.toggleLensControls,
                  icon: Icon(
                    viewModel.showLensControls
                        ? Icons.tune
                        : Icons.tune_outlined,
                    color: viewModel.showLensControls
                        ? Theme.of(context).colorScheme.primary
                        : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class PeriodSummaryStrip extends StatelessWidget {
  const PeriodSummaryStrip({
    super.key,
    required this.viewModel,
  });

  final ReportsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final report = viewModel.periodReport;
    final ratio = report.spendToIncomePercent;
    final ratioText = ratio == null ? '—' : '${ratio.toStringAsFixed(1)}%';

    return Card(
      elevation: AppElevation.hero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 24,
              runSpacing: 12,
              children: [
                SummaryMetricTile(
                  label: 'Inflows',
                  value: RupiahFormatter.format(report.totalInflowsRp),
                ),
                SummaryMetricTile(
                  label: 'Outflows',
                  value: RupiahFormatter.format(report.totalOutflowsRp),
                ),
                SummaryMetricTile(
                  label: 'Net Flow',
                  value: RupiahFormatter.format(report.netFlowRp),
                ),
                SummaryMetricTile(
                  label: 'Spend / Income',
                  value: ratioText,
                ),
              ],
            ),
            if (report.temporaryExpenseNoteRp > 0 ||
                report.grossOutflowsBeforeRefundsRp !=
                    report.totalOutflowsRp) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (report.temporaryExpenseNoteRp > 0)
                    Chip(
                      label: Text(
                        'Fronted Temporary: ${RupiahFormatter.format(report.temporaryExpenseNoteRp)}',
                      ),
                    ),
                  if (report.grossOutflowsBeforeRefundsRp !=
                      report.totalOutflowsRp)
                    Chip(
                      label: Text(
                        'Gross pre-refund: ${RupiahFormatter.format(report.grossOutflowsBeforeRefundsRp)}',
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class SummaryMetricTile extends StatelessWidget {
  const SummaryMetricTile({
    super.key,
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(value, style: theme.textTheme.titleMedium),
      ],
    );
  }
}

class ReportLensPanel extends StatelessWidget {
  const ReportLensPanel({
    super.key,
    required this.viewModel,
  });

  final ReportsViewModel viewModel;

  void handleRefundModeChanged(bool grossEnabled) {
    viewModel.setRefundMode(
      grossEnabled ? RefundMode.grossIgnoreRefunds : RefundMode.netOffset,
    );
  }

  void handleDebtModeChanged(Set<DebtMode> selection) {
    if (selection.isEmpty) return;
    viewModel.setDebtMode(selection.first);
  }

  @override
  Widget build(BuildContext context) {
    final lens = viewModel.lens;
    return SmoothExpandable(
      visible: viewModel.showLensControls,
      child: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Card(
          elevation: AppElevation.subtle,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Report Lenses',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show Gross Spending (Ignore Refunds)'),
                  value: lens.refundMode == RefundMode.grossIgnoreRefunds,
                  onChanged: handleRefundModeChanged,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Include Temporary Expenses'),
                  value: lens.includeTemporaryExpenses,
                  onChanged: viewModel.setIncludeTemporaryExpenses,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Include Investment Purchases & Sales'),
                  value: lens.includeInvestmentConversions,
                  onChanged: viewModel.setIncludeInvestmentConversions,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Include Asset Appreciation & Depreciation'),
                  value: lens.includeAssetValuationChanges,
                  onChanged: viewModel.setIncludeAssetValuationChanges,
                ),
                const SizedBox(height: 8),
                Text(
                  'Debt Mode',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: 6),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SegmentedButton<DebtMode>(
                    segments: const [
                      ButtonSegment(
                        value: DebtMode.paidInstallments,
                        label: Text('Paid Installments'),
                      ),
                      ButtonSegment(
                        value: DebtMode.discretionaryOnly,
                        label: Text('Discretionary'),
                      ),
                      ButtonSegment(
                        value: DebtMode.committedDebtCreation,
                        label: Text('Committed Debt'),
                      ),
                    ],
                    selected: {lens.debtMode},
                    onSelectionChanged: handleDebtModeChanged,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CategoryDrillBreakdownCard extends StatelessWidget {
  const CategoryDrillBreakdownCard({
    super.key,
    required this.viewModel,
  });

  final ReportsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final slices = viewModel.activeSlices;
    final drillPath = viewModel.activeDrillPath;
    final events = viewModel.activeDrillEvents;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ActionChip(
                  label: const Text('All'),
                  onPressed: drillPath.isEmpty
                      ? null
                      : () => viewModel.navigateDrillDepth(0),
                ),
                for (var index = 0; index < drillPath.length; index++) ...[
                  const Icon(Icons.chevron_right, size: 16),
                  ActionChip(
                    label: Text(viewModel.categoryName(drillPath[index])),
                    onPressed: index == drillPath.length - 1
                        ? null
                        : () => viewModel.navigateDrillDepth(index + 1),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            if (slices.isEmpty)
              const Text('No category breakdown in this scope.')
            else
              for (var index = 0; index < slices.length; index++)
                SliceBreakdownTile(
                  slice: slices[index],
                  color: AppTheme.chartPalette[index % AppTheme.chartPalette.length],
                  onTap: slices[index].hasChildren && !slices[index].isGeneric
                      ? () => viewModel.drillIntoSlice(slices[index])
                      : null,
                ),
            const Divider(height: 24),
            Text(
              'Matching Events (${events.length})',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            if (events.isEmpty)
              const Text('No matching events.')
            else
              for (final event in events.take(25))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${event.title ?? EventPresentation.label(event.type)} • ${EventPresentation.formatShortDate(event.occurredAt)}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        RupiahFormatter.format(event.amountRp),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class SliceBreakdownTile extends StatelessWidget {
  const SliceBreakdownTile({
    super.key,
    required this.slice,
    required this.color,
    this.onTap,
  });

  final CategorySlice slice;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      leading: CircleAvatar(radius: 8, backgroundColor: color),
      title: Row(
        children: [
          Flexible(child: Text(slice.name, overflow: TextOverflow.ellipsis)),
          if (slice.isGeneric) ...[
            const SizedBox(width: 6),
            const Chip(
              label: Text('Direct'),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ],
      ),
      subtitle: Text('${slice.sharePercent.toStringAsFixed(1)}%'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            RupiahFormatter.format(slice.amountRp),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          if (onTap != null) const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}

class TrendsReportSection extends StatelessWidget {
  const TrendsReportSection({
    super.key,
    required this.viewModel,
  });

  final ReportsViewModel viewModel;

  void handleMonthCountChanged(Set<int> selection) {
    if (selection.isEmpty) return;
    viewModel.setTrendMonthCount(selection.first);
  }

  @override
  Widget build(BuildContext context) {
    final categories = viewModel.activeCategories;
    final safeCategoryID = categories.any(
      (category) => category.id == viewModel.trendFilterCategoryID,
    )
        ? viewModel.trendFilterCategoryID
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          elevation: AppElevation.subtle,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Wrap(
              spacing: 12,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 6, label: Text('6 Months')),
                    ButtonSegment(value: 12, label: Text('12 Months')),
                  ],
                  selected: {viewModel.trendMonthCount},
                  onSelectionChanged: handleMonthCountChanged,
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: 240,
                    maxWidth: 320,
                  ),
                  child: HierarchicalCategorySelector(
                    categories: categories,
                    selectedCategoryID: safeCategoryID,
                    labelText: 'Track Category (Optional)',
                    nullLabel: 'All categories',
                    onChanged: viewModel.setTrendFilterCategory,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          elevation: AppElevation.prominent,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Monthly Inflows vs. Outflows',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                MonthlyCashFlowBarChart(points: viewModel.trendReport.points),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          elevation: AppElevation.prominent,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Monthly Net Flow (Inflows − Outflows)',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                MonthlyNetFlowBarChart(points: viewModel.trendReport.points),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          elevation: AppElevation.prominent,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Net Worth Trajectory (Current vs. Projected)',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                NetWorthLineChart(points: viewModel.trendReport.points),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class NetWorthAndObligationsSection extends StatelessWidget {
  const NetWorthAndObligationsSection({
    super.key,
    required this.viewModel,
  });

  final ReportsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final snapshot = viewModel.snapshot;
    final obligations = viewModel.obligationsReport;
    final hasAssetMix =
        snapshot.totalAccountsRp > 0 || snapshot.totalInvestmentsRp > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          elevation: AppElevation.hero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 24,
              runSpacing: 12,
              children: [
                SummaryMetricTile(
                  label: 'Current Net Worth',
                  value: RupiahFormatter.format(snapshot.currentNetWorthRp),
                ),
                SummaryMetricTile(
                  label: 'Projected Net Worth',
                  value: RupiahFormatter.format(snapshot.projectedNetWorthRp),
                ),
                SummaryMetricTile(
                  label: 'Cash Accounts',
                  value: RupiahFormatter.format(snapshot.totalAccountsRp),
                ),
                SummaryMetricTile(
                  label: 'Investments',
                  value: RupiahFormatter.format(snapshot.totalInvestmentsRp),
                ),
                SummaryMetricTile(
                  label: 'Owed To Me',
                  value: RupiahFormatter.format(snapshot.totalOwedToMeRp),
                ),
                SummaryMetricTile(
                  label: 'Owed By Me',
                  value: RupiahFormatter.format(snapshot.totalOwedByMeRp),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          elevation: AppElevation.prominent,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Asset Allocation',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                if (!hasAssetMix)
                  const Text('No positive account or investment balances yet.')
                else
                  SizedBox(
                    height: 200,
                    child: PieChart(
                      PieChartData(
                        sectionsSpace: 2,
                        centerSpaceRadius: 40,
                        sections: [
                          if (snapshot.totalAccountsRp > 0)
                            PieChartSectionData(
                              color: AppTheme.chartPalette[0],
                              value: snapshot.totalAccountsRp.toDouble(),
                              title: 'Cash',
                              radius: 52,
                              titleStyle: const TextStyle(color: Colors.white),
                            ),
                          if (snapshot.totalInvestmentsRp > 0)
                            PieChartSectionData(
                              color: AppTheme.chartPalette[1],
                              value: snapshot.totalInvestmentsRp.toDouble(),
                              title: 'Investments',
                              radius: 52,
                              titleStyle: const TextStyle(color: Colors.white),
                            ),
                        ],
                      ),
                      duration: AppMotion.standardDuration,
                      curve: AppMotion.curve,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Open Obligations',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                if (obligations.owedToMe.isEmpty &&
                    obligations.owedByMe.isEmpty)
                  const Text('All obligations are settled.')
                else ...[
                  for (final summary in obligations.owedToMe)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(summary.obligation.name),
                      subtitle: const Text('Owed To Me'),
                      trailing: Text(
                        RupiahFormatter.format(summary.remainingRp),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                  for (final summary in obligations.owedByMe)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(summary.obligation.name),
                      subtitle: const Text('Owed By Me'),
                      trailing: Text(
                        RupiahFormatter.format(summary.remainingRp),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
