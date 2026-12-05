import 'package:flutter/material.dart';

import 'sync_cards.dart';
import 'sync_view_model.dart';

class SyncCompactView extends StatelessWidget {
  const SyncCompactView({
    super.key,
    required this.viewModel,
  });

  final SyncViewModel viewModel;

  Widget buildContent(BuildContext context, Widget? child) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SyncStatusBanner(viewModel: viewModel),
        LocalSnapshotSyncCard(viewModel: viewModel),
        const SizedBox(height: 12),
        GoogleDriveSyncCard(viewModel: viewModel),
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
