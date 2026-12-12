import 'package:flutter/material.dart';

import '../../core/widgets/motion_widgets.dart';
import 'overview_cards.dart';
import 'overview_view_model.dart';

class OverviewCompactView extends StatelessWidget {
  const OverviewCompactView({
    super.key,
    required this.viewModel,
  });

  final OverviewViewModel viewModel;

  Widget buildContent(BuildContext context, Widget? child) {
    final Widget stateChild;
    if (viewModel.isLoading) {
      stateChild = const Center(
        key: ValueKey('overview-loading'),
        child: CircularProgressIndicator(),
      );
    } else if (viewModel.errorMessage != null) {
      stateChild = Center(
        key: const ValueKey('overview-error'),
        child: Text('Error: ${viewModel.errorMessage}'),
      );
    } else {
      stateChild = ListView(
        key: const ValueKey('overview-compact-content'),
        padding: const EdgeInsets.all(16),
        children: [
          NetWorthSummaryCard(viewModel: viewModel),
          const SizedBox(height: 12),
          DailyBudgetsCard(viewModel: viewModel),
          const SizedBox(height: 12),
          MonthlyCashFlowCard(viewModel: viewModel),
          const SizedBox(height: 12),
          AssetsSummaryCard(viewModel: viewModel),
          const SizedBox(height: 12),
          ObligationsAndRecentCard(viewModel: viewModel),
        ],
      );
    }
    return SmoothSectionSwitcher(child: stateChild);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: buildContent,
    );
  }
}
