import 'dart:math' as math;

import '../entities/financial_event.dart';
import '../entities/ledger_data.dart';
import 'report_lens.dart';

class DateRange {
  const DateRange({
    required this.startMilliseconds,
    required this.endMilliseconds,
  }) : assert(startMilliseconds <= endMilliseconds);

  // Half-open [start, next month start) avoids off-by-one gaps at month boundaries.
  factory DateRange.month(int year, int month) {
    final start = DateTime(year, month, 1);
    final end = DateTime(year, month + 1, 1);
    return DateRange(
      startMilliseconds: start.millisecondsSinceEpoch,
      endMilliseconds: end.millisecondsSinceEpoch,
    );
  }

  static List<DateRange> monthlyBuckets(
    int startYear,
    int startMonth,
    int count,
  ) {
    return List.generate(
      count,
      (index) => DateRange.month(startYear, startMonth + index),
      growable: false,
    );
  }

  final int startMilliseconds;
  final int endMilliseconds;

  bool contains(int epochMilliseconds) =>
      epochMilliseconds >= startMilliseconds &&
      epochMilliseconds < endMilliseconds;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is DateRange &&
            runtimeType == other.runtimeType &&
            startMilliseconds == other.startMilliseconds &&
            endMilliseconds == other.endMilliseconds;
  }

  @override
  int get hashCode => Object.hash(startMilliseconds, endMilliseconds);
}

class FlowItem {
  const FlowItem({
    required this.eventID,
    required this.amountRp,
    this.categoryID,
    this.fallbackGroupName,
    required this.attributedAtMilliseconds,
  });

  final String eventID;
  final int amountRp;
  final String? categoryID;
  final String? fallbackGroupName;
  final int attributedAtMilliseconds;
}

abstract final class PeriodResolver {
  static Map<String, int> refundedAmountByTargetEventID(LedgerData ledger) {
    final totalsByTargetEventID = <String, int>{};
    for (final event in ledger.events) {
      if (event.type == EventType.refund && event.relatedEventID != null) {
        final targetEventID = event.relatedEventID!;
        totalsByTargetEventID[targetEventID] =
            (totalsByTargetEventID[targetEventID] ?? 0) + event.amountRp;
      }
    }
    return totalsByTargetEventID;
  }

  static int resolveRefundableOutflowRp(
    FinancialEvent event, {
    required RefundMode refundMode,
    required Map<String, int> refundedByTarget,
  }) {
    if (refundMode == RefundMode.grossIgnoreRefunds) {
      return event.amountRp;
    }
    final refundedRp = refundedByTarget[event.id] ?? 0;
    return math.max(0, event.amountRp - refundedRp);
  }
}
