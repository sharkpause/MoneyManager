import 'package:flutter/material.dart';

import 'overview_cards.dart';
import 'overview_view_model.dart';

class OverviewCompactView extends StatelessWidget {
  const OverviewCompactView({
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

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        NetWorthSummaryCard(viewModel: viewModel),
        const SizedBox(height: 12),
        MonthlyCashFlowCard(viewModel: viewModel),
        const SizedBox(height: 12),
        AssetsSummaryCard(viewModel: viewModel),
        const SizedBox(height: 12),
        ObligationsAndRecentCard(viewModel: viewModel),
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
