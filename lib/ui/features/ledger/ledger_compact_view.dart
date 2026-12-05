import 'package:flutter/material.dart';

import '../../../domain/entities/financial_event.dart';
import '../../core/widgets/draggable_tab_section.dart';
import 'ledger_sections.dart';
import 'ledger_view_model.dart';

class LedgerCompactView extends StatelessWidget {
  const LedgerCompactView({
    super.key,
    required this.viewModel,
  });

  final LedgerViewModel viewModel;

  void handleTabIndexChanged(int index) {
    viewModel.selectSection(LedgerSection.values[index]);
  }

  Future<void> openEventDetailSheet(
    BuildContext context,
    FinancialEvent event,
  ) async {
    viewModel.selectEvent(event.id);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return ListenableBuilder(
          listenable: viewModel,
          builder: (innerContext, child) {
            final currentEvent = viewModel.ledger.eventsByID[event.id];
            if (currentEvent == null) {
              return const SizedBox.shrink();
            }
            return Padding(
              padding: const EdgeInsets.all(16),
              child: SingleChildScrollView(
                child: EventDetailPane(
                  viewModel: viewModel,
                  event: currentEvent,
                  onDeleted: () => Navigator.of(sheetContext).pop(),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget wrapCompactPage(Widget child, Key key) {
    return SingleChildScrollView(
      key: key,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: child,
    );
  }

  Widget buildContent(BuildContext context, Widget? child) {
    if (viewModel.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (viewModel.errorMessage != null) {
      return Center(child: Text('Error: ${viewModel.errorMessage}'));
    }

    return DraggableTabSection(
      tabs: const ['Events', 'Assets', 'Obligations', 'Categories'],
      tabBarPadding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      selectedIndex: viewModel.activeSection.index,
      onIndexChanged: handleTabIndexChanged,
      pages: [
        wrapCompactPage(
          EventsListPane(
            viewModel: viewModel,
            onEventTapped: (event) => openEventDetailSheet(context, event),
          ),
          const ValueKey('ledger-compact-events'),
        ),
        wrapCompactPage(
          AssetsManagementPane(viewModel: viewModel),
          const ValueKey('ledger-compact-assets'),
        ),
        wrapCompactPage(
          ObligationsManagementPane(viewModel: viewModel),
          const ValueKey('ledger-compact-obligations'),
        ),
        wrapCompactPage(
          CategoriesManagementPane(viewModel: viewModel),
          const ValueKey('ledger-compact-categories'),
        ),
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
