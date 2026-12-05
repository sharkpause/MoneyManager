import 'package:flutter/material.dart';

import '../../../core/config/oauth_config.dart';
import '../../../core/constants/layout_breakpoints.dart';
import '../../../data/sync/database_file_service.dart';
import '../../../data/sync/database_merger.dart';
import '../../../data/sync/google_drive_sync_service.dart';
import 'sync_compact_view.dart';
import 'sync_expanded_view.dart';
import 'sync_view_model.dart';

class SyncScreen extends StatefulWidget {
  const SyncScreen({
    super.key,
    required this.databaseFileService,
    required this.databaseMerger,
    required this.googleDriveSyncService,
    required this.oauthConfigResolver,
  });

  final DatabaseFileService databaseFileService;
  final DatabaseMerger databaseMerger;
  final GoogleDriveSyncService googleDriveSyncService;
  final OAuthConfigResolver oauthConfigResolver;

  @override
  State<SyncScreen> createState() => SyncScreenState();
}

class SyncScreenState extends State<SyncScreen> {
  late SyncViewModel viewModel;

  @override
  void initState() {
    super.initState();
    viewModel = buildViewModel();
  }

  SyncViewModel buildViewModel() {
    return SyncViewModel(
      databaseFileService: widget.databaseFileService,
      databaseMerger: widget.databaseMerger,
      googleDriveSyncService: widget.googleDriveSyncService,
      oauthConfigResolver: widget.oauthConfigResolver,
    );
  }

  @override
  void didUpdateWidget(covariant SyncScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.databaseFileService != widget.databaseFileService ||
        oldWidget.databaseMerger != widget.databaseMerger ||
        oldWidget.googleDriveSyncService != widget.googleDriveSyncService ||
        oldWidget.oauthConfigResolver != widget.oauthConfigResolver) {
      viewModel.dispose();
      viewModel = buildViewModel();
    }
  }

  @override
  void dispose() {
    viewModel.dispose();
    super.dispose();
  }

  Widget buildResponsiveBody(BuildContext context, BoxConstraints constraints) {
    if (constraints.maxWidth >= LayoutBreakpoints.expandedWidth) {
      return SyncExpandedView(viewModel: viewModel);
    }
    return SyncCompactView(viewModel: viewModel);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sync & Backup')),
      body: LayoutBuilder(builder: buildResponsiveBody),
    );
  }
}
