import 'package:flutter/material.dart';

import '../../core/widgets/motion_widgets.dart';
import 'overview_cards.dart';
import 'overview_view_model.dart';

class OverviewExpandedView extends StatelessWidget {
  const OverviewExpandedView({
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
      stateChild = SingleChildScrollView(
        key: const ValueKey('overview-expanded-content'),
        padding: const EdgeInsets.all(24),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  NetWorthSummaryCard(viewModel: viewModel),
                  const SizedBox(height: 16),
                  MonthlyCashFlowCard(viewModel: viewModel),
                  const SizedBox(height: 16),
                  AssetsSummaryCard(viewModel: viewModel),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DailyBudgetsCard(viewModel: viewModel),
                  const SizedBox(height: 16),
                  ObligationsAndRecentCard(viewModel: viewModel),
                ],
              ),
            ),
          ],
        ),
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
