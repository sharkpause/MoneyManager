import '../entities/financial_event.dart';
import '../entities/ledger_data.dart';
import 'category_rollup.dart';
import 'period_resolver.dart';
import 'report_lens.dart';

class PeriodFlowReport {
  const PeriodFlowReport({
    required this.range,
    required this.lens,
    required this.totalInflowsRp,
    required this.totalOutflowsRp,
    required this.netFlowRp,
    required this.spendToIncomePercent,
    required this.temporaryExpenseNoteRp,
    required this.grossOutflowsBeforeRefundsRp,
    required this.outflowSlices,
    required this.inflowSlices,
    required this.outflowItems,
    required this.inflowItems,
  });

  final DateRange range;
  final ReportLens lens;
  final int totalInflowsRp;
  final int totalOutflowsRp;
  final int netFlowRp;
  final double? spendToIncomePercent;
  final int temporaryExpenseNoteRp;
  final int grossOutflowsBeforeRefundsRp;
  final List<CategorySlice> outflowSlices;
  final List<CategorySlice> inflowSlices;
  final List<FlowItem> outflowItems;
  final List<FlowItem> inflowItems;
}

abstract final class PeriodFlowReportBuilder {
  static PeriodFlowReport build(
    LedgerData ledger,
    DateRange range, {
    ReportLens lens = const ReportLens(),
    String? drillOutflowCategoryID,
    String? drillInflowCategoryID,
  }) {
    final refundedByTarget = PeriodResolver.refundedAmountByTargetEventID(ledger);
    final outflowItems = <FlowItem>[];
    final inflowItems = <FlowItem>[];
    var temporaryExpenseNoteRp = 0;
    var grossOutflowsBeforeRefundsRp = 0;

    for (final event in ledger.events) {
      if (!range.contains(event.occurredAt)) continue;

      switch (event.type) {
        case EventType.expense:
        case EventType.badDebt:
          grossOutflowsBeforeRefundsRp += event.amountRp;
          final resolvedAmountRp = PeriodResolver.resolveRefundableOutflowRp(
            event,
            refundMode: lens.refundMode,
            refundedByTarget: refundedByTarget,
          );
          if (resolvedAmountRp > 0) {
            outflowItems.add(
              FlowItem(
                eventID: event.id,
                amountRp: resolvedAmountRp,
                categoryID: event.categoryID,
                fallbackGroupName: 'Other',
                attributedAtMilliseconds: event.occurredAt,
              ),
            );
          }

        case EventType.debtPayment:
          if (lens.debtMode == DebtMode.paidInstallments) {
            grossOutflowsBeforeRefundsRp += event.amountRp;
            outflowItems.add(
              FlowItem(
                eventID: event.id,
                amountRp: event.amountRp,
                categoryID: event.categoryID,
                fallbackGroupName: 'Other',
                attributedAtMilliseconds: event.occurredAt,
              ),
            );
          }

        case EventType.debtCreation:
          if (lens.debtMode == DebtMode.committedDebtCreation) {
            grossOutflowsBeforeRefundsRp += event.amountRp;
            outflowItems.add(
              FlowItem(
                eventID: event.id,
                amountRp: event.amountRp,
                categoryID: event.categoryID,
                fallbackGroupName: 'Committed Debt',
                attributedAtMilliseconds: event.occurredAt,
              ),
            );
          }

        case EventType.temporaryExpense:
          temporaryExpenseNoteRp += event.amountRp;
          if (lens.includeTemporaryExpenses) {
            grossOutflowsBeforeRefundsRp += event.amountRp;
            outflowItems.add(
              FlowItem(
                eventID: event.id,
                amountRp: event.amountRp,
                categoryID: event.categoryID,
                fallbackGroupName: 'Temporary Expenses',
                attributedAtMilliseconds: event.occurredAt,
              ),
            );
          }

        case EventType.investmentPurchase:
          if (lens.includeInvestmentConversions) {
            grossOutflowsBeforeRefundsRp += event.amountRp;
            outflowItems.add(
              FlowItem(
                eventID: event.id,
                amountRp: event.amountRp,
                categoryID: event.categoryID,
                fallbackGroupName: 'Investments',
                attributedAtMilliseconds: event.occurredAt,
              ),
            );
          }

        case EventType.assetDepreciation:
          if (lens.includeAssetValuationChanges) {
            grossOutflowsBeforeRefundsRp += event.amountRp;
            outflowItems.add(
              FlowItem(
                eventID: event.id,
                amountRp: event.amountRp,
                categoryID: event.categoryID,
                fallbackGroupName: 'Asset Depreciation',
                attributedAtMilliseconds: event.occurredAt,
              ),
            );
          }

        case EventType.income:
          inflowItems.add(
            FlowItem(
              eventID: event.id,
              amountRp: event.amountRp,
              categoryID: event.categoryID,
              fallbackGroupName: 'Other',
              attributedAtMilliseconds: event.occurredAt,
            ),
          );

        case EventType.investmentSale:
          if (lens.includeInvestmentConversions) {
            inflowItems.add(
              FlowItem(
                eventID: event.id,
                amountRp: event.amountRp,
                categoryID: event.categoryID,
                fallbackGroupName: 'Investments',
                attributedAtMilliseconds: event.occurredAt,
              ),
            );
          }

        case EventType.assetAppreciation:
          if (lens.includeAssetValuationChanges) {
            inflowItems.add(
              FlowItem(
                eventID: event.id,
                amountRp: event.amountRp,
                categoryID: event.categoryID,
                fallbackGroupName: 'Asset Appreciation',
                attributedAtMilliseconds: event.occurredAt,
              ),
            );
          }

        case EventType.transfer:
        case EventType.reimbursement:
        case EventType.refund:
        case EventType.adjustment:
          break;
      }
    }

    final totalInflowsRp =
        inflowItems.fold<int>(0, (sum, item) => sum + item.amountRp);
    final totalOutflowsRp =
        outflowItems.fold<int>(0, (sum, item) => sum + item.amountRp);
    final netFlowRp = totalInflowsRp - totalOutflowsRp;
    final spendToIncomePercent =
        totalInflowsRp > 0 ? (totalOutflowsRp * 100.0) / totalInflowsRp : null;

    final outflowSlices = CategoryRollupEngine.rollup(
      items: outflowItems,
      categoriesByID: ledger.allCategoriesByID,
      drillCategoryID: drillOutflowCategoryID,
    );
    final inflowSlices = CategoryRollupEngine.rollup(
      items: inflowItems,
      categoriesByID: ledger.allCategoriesByID,
      drillCategoryID: drillInflowCategoryID,
    );

    return PeriodFlowReport(
      range: range,
      lens: lens,
      totalInflowsRp: totalInflowsRp,
      totalOutflowsRp: totalOutflowsRp,
      netFlowRp: netFlowRp,
      spendToIncomePercent: spendToIncomePercent,
      temporaryExpenseNoteRp: temporaryExpenseNoteRp,
      grossOutflowsBeforeRefundsRp: grossOutflowsBeforeRefundsRp,
      outflowSlices: outflowSlices,
      inflowSlices: inflowSlices,
      outflowItems: List.unmodifiable(outflowItems),
      inflowItems: List.unmodifiable(inflowItems),
    );
  }
}
