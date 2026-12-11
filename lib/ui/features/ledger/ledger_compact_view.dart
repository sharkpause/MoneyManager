import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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

  Future<void> handleEventLongPressed(
    BuildContext context,
    FinancialEvent event,
  ) async {
    HapticFeedback.mediumImpact();
    await openEventDetailSheet(context, event);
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
        EventsListPane(
          key: const ValueKey('ledger-compact-events'),
          viewModel: viewModel,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          onEventTapped: (event) => openEventDetailSheet(context, event),
          onEventLongPressed: (event) => handleEventLongPressed(context, event),
        ),
        wrapCompactPage(
          AssetsManagementPane(viewModel: viewModel),
          const ValueKey('ledger-compact-assets'),
        ),
        wrapCompactPage(
          ObligationsManagementPane(viewModel: viewModel),
          const ValueKey('ledger-compact-obligations'),
        ),
        CategoriesManagementPane(
          key: const ValueKey('ledger-compact-categories'),
          viewModel: viewModel,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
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
