import 'package:flutter/material.dart';

import '../../../core/constants/layout_breakpoints.dart';
import '../../../data/export/report_export_service.dart';
import '../../../domain/repositories/ledger_repository.dart';
import 'report_export_dialog.dart';
import 'reports_compact_view.dart';
import 'reports_expanded_view.dart';
import 'reports_view_model.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({
    super.key,
    required this.ledgerRepository,
    this.reportExportService = const ReportExportService(),
  });

  final LedgerRepository ledgerRepository;
  final ReportExportService reportExportService;

  @override
  State<ReportsScreen> createState() => ReportsScreenState();
}

class ReportsScreenState extends State<ReportsScreen> {
  late ReportsViewModel viewModel;

  @override
  void initState() {
    super.initState();
    viewModel = ReportsViewModel(ledgerRepository: widget.ledgerRepository);
  }

  @override
  void didUpdateWidget(covariant ReportsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ledgerRepository != widget.ledgerRepository) {
      viewModel.dispose();
      viewModel = ReportsViewModel(ledgerRepository: widget.ledgerRepository);
    }
  }

  @override
  void dispose() {
    viewModel.dispose();
    super.dispose();
  }

  Future<void> openExportDialog() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => ReportExportDialog(
        viewModel: viewModel,
        exportService: widget.reportExportService,
      ),
    );
  }

  Widget buildExportActionButton(BuildContext context, Widget? child) {
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: FilledButton.tonalIcon(
        onPressed: viewModel.isLoading ? null : openExportDialog,
        icon: const Icon(Icons.ios_share_outlined, size: 18),
        label: const Text('Export'),
      ),
    );
  }

  Widget buildResponsiveBody(BuildContext context, BoxConstraints constraints) {
    if (constraints.maxWidth >= LayoutBreakpoints.expandedWidth) {
      return ReportsExpandedView(viewModel: viewModel);
    }
    return ReportsCompactView(viewModel: viewModel);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports'),
        actions: [
          ListenableBuilder(
            listenable: viewModel,
            builder: buildExportActionButton,
          ),
        ],
      ),
      body: LayoutBuilder(builder: buildResponsiveBody),
    );
  }
}
