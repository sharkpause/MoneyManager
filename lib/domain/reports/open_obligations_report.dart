import '../entities/financial_event.dart';
import '../entities/ledger_data.dart';
import '../entities/obligation.dart';

class ObligationSummary {
  const ObligationSummary({
    required this.obligation,
    required this.totalCreatedRp,
    required this.totalSettledRp,
    required this.remainingRp,
    required this.events,
  });

  final Obligation obligation;
  final int totalCreatedRp;
  final int totalSettledRp;
  final int remainingRp;
  final List<FinancialEvent> events;
}

class OpenObligationsReport {
  const OpenObligationsReport({
    required this.owedToMe,
    required this.owedByMe,
    required this.totalOwedToMeRp,
    required this.totalOwedByMeRp,
  });

  final List<ObligationSummary> owedToMe;
  final List<ObligationSummary> owedByMe;
  final int totalOwedToMeRp;
  final int totalOwedByMeRp;
}

abstract final class OpenObligationsReportBuilder {
  static OpenObligationsReport build(
    LedgerData ledger, {
    int? atMilliseconds,
    bool includeClosed = false,
  }) {
    final eventsByObligationID = <String, List<FinancialEvent>>{};
    for (final event in ledger.events) {
      if (atMilliseconds != null && event.occurredAt > atMilliseconds) {
        continue;
      }
      final obligationID = event.obligationID;
      if (obligationID == null) continue;
      eventsByObligationID.putIfAbsent(obligationID, () => []).add(event);
    }

    final owedToMe = <ObligationSummary>[];
    final owedByMe = <ObligationSummary>[];
    var totalOwedToMeRp = 0;
    var totalOwedByMeRp = 0;

    for (final obligation in ledger.obligations) {
      final linkedEvents =
          eventsByObligationID[obligation.id] ?? const <FinancialEvent>[];
      var createdRp = obligation.initialAmountRp;
      var settledRp = 0;

      for (final event in linkedEvents) {
        switch (obligation.direction) {
          case ObligationDirection.owedByMe:
            if (event.type == EventType.debtCreation) {
              createdRp += event.amountRp;
            } else if (event.type == EventType.debtPayment) {
              settledRp += event.amountRp;
            }
          case ObligationDirection.owedToMe:
            if (event.type == EventType.temporaryExpense) {
              createdRp += event.amountRp;
            } else if (event.type == EventType.reimbursement ||
                event.type == EventType.badDebt) {
              settledRp += event.amountRp;
            }
        }
      }

      final remainingRp = createdRp - settledRp;
      if (!includeClosed && (obligation.isClosed || remainingRp <= 0)) {
        continue;
      }

      final sortedEvents = List<FinancialEvent>.of(linkedEvents)
        ..sort((firstEvent, secondEvent) =>
            secondEvent.occurredAt.compareTo(firstEvent.occurredAt));

      final summary = ObligationSummary(
        obligation: obligation,
        totalCreatedRp: createdRp,
        totalSettledRp: settledRp,
        remainingRp: remainingRp,
        events: List.unmodifiable(sortedEvents),
      );

      switch (obligation.direction) {
        case ObligationDirection.owedToMe:
          owedToMe.add(summary);
          totalOwedToMeRp += remainingRp;
        case ObligationDirection.owedByMe:
          owedByMe.add(summary);
          totalOwedByMeRp += remainingRp;
      }
    }

    return OpenObligationsReport(
      owedToMe: List.unmodifiable(owedToMe),
      owedByMe: List.unmodifiable(owedByMe),
      totalOwedToMeRp: totalOwedToMeRp,
      totalOwedByMeRp: totalOwedByMeRp,
    );
  }
}
