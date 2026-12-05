import 'package:flutter/material.dart';

import '../../../core/constants/layout_breakpoints.dart';
import '../../../domain/repositories/ledger_repository.dart';
import 'overview_compact_view.dart';
import 'overview_expanded_view.dart';
import 'overview_view_model.dart';

class OverviewScreen extends StatefulWidget {
  const OverviewScreen({
    super.key,
    required this.ledgerRepository,
  });

  final LedgerRepository ledgerRepository;

  @override
  State<OverviewScreen> createState() => OverviewScreenState();
}

class OverviewScreenState extends State<OverviewScreen> {
  late OverviewViewModel viewModel;

  @override
  void initState() {
    super.initState();
    viewModel = OverviewViewModel(ledgerRepository: widget.ledgerRepository);
  }

  @override
  void didUpdateWidget(covariant OverviewScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ledgerRepository != widget.ledgerRepository) {
      viewModel.dispose();
      viewModel = OverviewViewModel(ledgerRepository: widget.ledgerRepository);
    }
  }

  @override
  void dispose() {
    viewModel.dispose();
    super.dispose();
  }

  Widget buildResponsiveOverview(
    BuildContext context,
    BoxConstraints constraints,
  ) {
    if (constraints.maxWidth >= LayoutBreakpoints.expandedWidth) {
      return OverviewExpandedView(viewModel: viewModel);
    }
    return OverviewCompactView(viewModel: viewModel);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Money Manager')),
      body: LayoutBuilder(builder: buildResponsiveOverview),
    );
  }
}
