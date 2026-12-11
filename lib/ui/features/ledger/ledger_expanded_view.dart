import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/entities/financial_event.dart';
import '../../core/theme/app_theme.dart';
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

  void handleEventLongPressed(FinancialEvent event) {
    HapticFeedback.selectionClick();
    handleEventSelected(event);
  }

  Widget buildEventsMasterDetail() {
    final selectedEvent = viewModel.selectedEvent;
    return Row(
      key: const ValueKey('ledger-expanded-events'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 3,
          child: EventsListPane(
            viewModel: viewModel,
            padding: const EdgeInsets.only(bottom: 16),
            onEventTapped: handleEventSelected,
            onEventLongPressed: handleEventLongPressed,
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
                    elevation: AppElevation.subtle,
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
          CategoriesManagementPane(
            key: const ValueKey('ledger-expanded-categories'),
            viewModel: viewModel,
            padding: const EdgeInsets.only(bottom: 16),
            maxWidth: 880,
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
