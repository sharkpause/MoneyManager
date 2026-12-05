import 'package:flutter/material.dart';

import 'overview_cards.dart';
import 'overview_view_model.dart';

class OverviewExpandedView extends StatelessWidget {
  const OverviewExpandedView({
    super.key,
    required this.viewModel,
  });

  final OverviewViewModel viewModel;

  Widget buildContent(BuildContext context, Widget? child) {
    if (viewModel.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (viewModel.errorMessage != null) {
      return Center(child: Text('Error: ${viewModel.errorMessage}'));
    }

    return SingleChildScrollView(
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
            child: ObligationsAndRecentCard(viewModel: viewModel),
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
