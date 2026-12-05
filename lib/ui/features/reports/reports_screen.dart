import 'package:flutter/material.dart';

import '../../../core/constants/layout_breakpoints.dart';
import '../../../domain/repositories/ledger_repository.dart';
import 'reports_compact_view.dart';
import 'reports_expanded_view.dart';
import 'reports_view_model.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({
    super.key,
    required this.ledgerRepository,
  });

  final LedgerRepository ledgerRepository;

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

  Widget buildResponsiveBody(BuildContext context, BoxConstraints constraints) {
    if (constraints.maxWidth >= LayoutBreakpoints.expandedWidth) {
      return ReportsExpandedView(viewModel: viewModel);
    }
    return ReportsCompactView(viewModel: viewModel);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reports')),
      body: LayoutBuilder(builder: buildResponsiveBody),
    );
  }
}
