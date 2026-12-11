import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/draggable_tab_section.dart';
import 'report_charts.dart';
import 'report_sections.dart';
import 'reports_view_model.dart';

class ReportsCompactView extends StatelessWidget {
  const ReportsCompactView({
    super.key,
    required this.viewModel,
  });

  final ReportsViewModel viewModel;

  void handleTabIndexChanged(int index) {
    viewModel.selectSection(ReportSection.values[index]);
  }

  Widget buildMonthlyOverview() {
    return Column(
      key: const ValueKey('reports-compact-monthly'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PeriodSelectorHeader(viewModel: viewModel),
        ReportLensPanel(viewModel: viewModel),
        const SizedBox(height: 12),
        PeriodSummaryStrip(viewModel: viewModel),
        const SizedBox(height: 12),
        Card(
          elevation: AppElevation.prominent,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: InteractiveCategoryPieChart(
              slices: viewModel.activeSlices,
              touchedIndex: viewModel.touchedPieIndex,
              onTouchedIndexChanged: viewModel.setTouchedPieIndex,
              onSliceTapped: viewModel.drillIntoSlice,
              emptyMessage: 'No events recorded for ${viewModel.selectedMonthLabel}.',
            ),
          ),
        ),
        const SizedBox(height: 12),
        CategoryDrillBreakdownCard(viewModel: viewModel),
      ],
    );
  }

  Widget wrapCompactPage(Widget child, Key key) {
    return SingleChildScrollView(
      key: key,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: child,
    );
  }

  Widget buildContent(BuildContext context, Widget? child) {
    if (viewModel.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (viewModel.errorMessage != null) {
      return Center(child: Text('Error: ${viewModel.errorMessage}'));
    }

    return DraggableTabSection(
      tabs: const ['Monthly', 'Trends', 'Net Worth'],
      tabBarPadding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      selectedIndex: viewModel.activeSection.index,
      onIndexChanged: handleTabIndexChanged,
      pages: [
        wrapCompactPage(
          buildMonthlyOverview(),
          const ValueKey('reports-compact-monthly-scroll'),
        ),
        wrapCompactPage(
          TrendsReportSection(viewModel: viewModel),
          const ValueKey('reports-compact-trends'),
        ),
        wrapCompactPage(
          NetWorthAndObligationsSection(viewModel: viewModel),
          const ValueKey('reports-compact-networth'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: buildContent,
    );
  }
}
