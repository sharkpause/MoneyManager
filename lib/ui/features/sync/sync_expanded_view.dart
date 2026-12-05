import 'package:flutter/material.dart';

import 'sync_cards.dart';
import 'sync_view_model.dart';

class SyncExpandedView extends StatelessWidget {
  const SyncExpandedView({
    super.key,
    required this.viewModel,
  });

  final SyncViewModel viewModel;

  Widget buildContent(BuildContext context, Widget? child) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SyncStatusBanner(viewModel: viewModel),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: LocalSnapshotSyncCard(viewModel: viewModel),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: GoogleDriveSyncCard(viewModel: viewModel),
                  ),
                ],
              ),
            ],
          ),
        ),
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
