import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/draggable_tab_section.dart';
import 'report_charts.dart';
import 'report_sections.dart';
import 'reports_view_model.dart';

class ReportsExpandedView extends StatelessWidget {
  const ReportsExpandedView({
    super.key,
    required this.viewModel,
  });

  final ReportsViewModel viewModel;

  void handleTabIndexChanged(int index) {
    viewModel.selectSection(ReportSection.values[index]);
  }

  Widget buildMonthlyOverview() {
    return Row(
      key: const ValueKey('reports-expanded-monthly'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 5,
          child: SingleChildScrollView(
            child: Column(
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
                      emptyMessage:
                          'No events recorded for ${viewModel.selectedMonthLabel}.',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          flex: 6,
          child: SingleChildScrollView(
            child: CategoryDrillBreakdownCard(viewModel: viewModel),
          ),
        ),
      ],
    );
  }

  Widget buildConstrainedSection(Widget child, Key key) {
    return SingleChildScrollView(
      key: key,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980),
          child: child,
        ),
      ),
    );
  }

  Widget buildContent(BuildContext context, Widget? child) {
    if (viewModel.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (viewModel.errorMessage != null) {
      return Center(child: Text('Error: ${viewModel.errorMessage}'));
    }

    return Padding(
      padding: const EdgeInsets.all(20),
      child: DraggableTabSection(
        tabs: const ['Monthly', 'Trends', 'Net Worth'],
        tabBarMaxWidth: 420,
        headerSpacing: 16,
        selectedIndex: viewModel.activeSection.index,
        onIndexChanged: handleTabIndexChanged,
        pages: [
          buildMonthlyOverview(),
          buildConstrainedSection(
            TrendsReportSection(viewModel: viewModel),
            const ValueKey('reports-expanded-trends'),
          ),
          buildConstrainedSection(
            NetWorthAndObligationsSection(viewModel: viewModel),
            const ValueKey('reports-expanded-networth'),
          ),
        ],
      ),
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
