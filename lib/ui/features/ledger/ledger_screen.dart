import 'package:flutter/material.dart';

import '../../../core/constants/layout_breakpoints.dart';
import '../../../domain/repositories/ledger_repository.dart';
import 'entity_form_dialogs.dart';
import 'event_form_dialog.dart';
import 'ledger_compact_view.dart';
import 'ledger_expanded_view.dart';
import 'ledger_view_model.dart';

class LedgerScreen extends StatefulWidget {
  const LedgerScreen({
    super.key,
    required this.ledgerRepository,
  });

  final LedgerRepository ledgerRepository;

  @override
  State<LedgerScreen> createState() => LedgerScreenState();
}

class LedgerScreenState extends State<LedgerScreen> {
  late LedgerViewModel viewModel;

  @override
  void initState() {
    super.initState();
    viewModel = LedgerViewModel(ledgerRepository: widget.ledgerRepository);
  }

  @override
  void didUpdateWidget(covariant LedgerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ledgerRepository != widget.ledgerRepository) {
      viewModel.dispose();
      viewModel = LedgerViewModel(ledgerRepository: widget.ledgerRepository);
    }
  }

  @override
  void dispose() {
    viewModel.dispose();
    super.dispose();
  }

  Future<void> openCreateDialogForActiveSection() async {
    final Widget dialog = switch (viewModel.activeSection) {
      LedgerSection.events => EventFormDialog(viewModel: viewModel),
      LedgerSection.assets => AssetFormDialog(viewModel: viewModel),
      LedgerSection.obligations => ObligationFormDialog(viewModel: viewModel),
      LedgerSection.categories => CategoryFormDialog(viewModel: viewModel),
    };

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => dialog,
    );
  }

  Widget buildAddActionButton(BuildContext context, Widget? child) {
    final buttonLabel = switch (viewModel.activeSection) {
      LedgerSection.events => 'Event',
      LedgerSection.assets => 'Asset',
      LedgerSection.obligations => 'Obligation',
      LedgerSection.categories => 'Category',
    };
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: FilledButton.icon(
        onPressed: openCreateDialogForActiveSection,
        icon: const Icon(Icons.add, size: 18),
        label: Text(buttonLabel),
      ),
    );
  }

  Widget buildResponsiveBody(BuildContext context, BoxConstraints constraints) {
    if (constraints.maxWidth >= LayoutBreakpoints.expandedWidth) {
      return LedgerExpandedView(viewModel: viewModel);
    }
    return LedgerCompactView(viewModel: viewModel);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ledger'),
        actions: [
          ListenableBuilder(
            listenable: viewModel,
            builder: buildAddActionButton,
          ),
        ],
      ),
      body: LayoutBuilder(builder: buildResponsiveBody),
    );
  }
}
