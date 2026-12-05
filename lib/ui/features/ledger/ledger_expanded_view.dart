import 'package:flutter/material.dart';

import '../../../domain/entities/financial_event.dart';
import '../../core/widgets/draggable_tab_section.dart';
import '../../core/widgets/motion_widgets.dart';
import 'ledger_sections.dart';
import 'ledger_view_model.dart';

class LedgerExpandedView extends StatelessWidget {
  const LedgerExpandedView({
    super.key,
    required this.viewModel,
  });

  final LedgerViewModel viewModel;

  void handleTabIndexChanged(int index) {
    viewModel.selectSection(LedgerSection.values[index]);
  }

  void handleEventSelected(FinancialEvent event) {
    viewModel.selectEvent(event.id);
  }

  Widget buildEventsMasterDetail() {
    final selectedEvent = viewModel.selectedEvent;
    return Row(
      key: const ValueKey('ledger-expanded-events'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 3,
          child: SingleChildScrollView(
            child: EventsListPane(
              viewModel: viewModel,
              onEventTapped: handleEventSelected,
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          flex: 2,
          child: SmoothSectionSwitcher(
            child: selectedEvent != null
                ? SingleChildScrollView(
                    key: ValueKey('detail-${selectedEvent.id}'),
                    child: EventDetailPane(
                      viewModel: viewModel,
                      event: selectedEvent,
                    ),
                  )
                : const Card(
                    key: ValueKey('detail-empty'),
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(
                        child: Text(
                          'Select an event to inspect details & journal notes.',
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget buildConstrainedSection(Widget child, Key key) {
    return SingleChildScrollView(
      key: key,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: child,
        ),
      ),
    );
  }

  Widget buildContent(BuildContext context, Widget? child) {
    if (viewModel.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (viewModel.errorMessage != null) {
      return Center(child: Text('Error: ${viewModel.errorMessage}'));
    }

    return Padding(
      padding: const EdgeInsets.all(20),
      child: DraggableTabSection(
        tabs: const ['Events', 'Assets', 'Obligations', 'Categories'],
        tabBarMaxWidth: 520,
        headerSpacing: 16,
        selectedIndex: viewModel.activeSection.index,
        onIndexChanged: handleTabIndexChanged,
        pages: [
          buildEventsMasterDetail(),
          buildConstrainedSection(
            AssetsManagementPane(viewModel: viewModel),
            const ValueKey('ledger-expanded-assets'),
          ),
          buildConstrainedSection(
            ObligationsManagementPane(viewModel: viewModel),
            const ValueKey('ledger-expanded-obligations'),
          ),
          buildConstrainedSection(
            CategoriesManagementPane(viewModel: viewModel),
            const ValueKey('ledger-expanded-categories'),
          ),
        ],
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
