import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/domain/entities/asset.dart';
import 'package:money_manager/domain/entities/category.dart';
import 'package:money_manager/domain/entities/financial_event.dart';
import 'package:money_manager/domain/entities/ledger_data.dart';
import 'package:money_manager/domain/entities/obligation.dart';
import 'package:money_manager/domain/reports/open_obligations_report.dart';
import 'package:money_manager/domain/reports/period_flow_report.dart';
import 'package:money_manager/domain/reports/period_resolver.dart';
import 'package:money_manager/domain/reports/report_lens.dart';
import 'package:money_manager/domain/reports/snapshot_projector.dart';

void main() {
  const defaultTimestamp = 1;
  final novemberRange = DateRange.month(2026, 11);
  final octoberRange = DateRange.month(2026, 10);
  final october28 = DateTime(2026, 10, 28, 12).millisecondsSinceEpoch;
  final november3 = DateTime(2026, 11, 3, 12).millisecondsSinceEpoch;
  final november10 = DateTime(2026, 11, 10, 12).millisecondsSinceEpoch;
  final november15 = DateTime(2026, 11, 15, 12).millisecondsSinceEpoch;

  const salaryCategory = Category(
    id: 'cat-salary',
    name: 'Salary',
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );
  const foodCategory = Category(
    id: 'cat-food',
    name: 'Food',
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );
  const feesCategory = Category(
    id: 'cat-fees',
    name: 'Fees',
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );
  const electronicsCategory = Category(
    id: 'cat-elec',
    name: 'Electronics',
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );
  const dividendCategory = Category(
    id: 'cat-div',
    name: 'Dividend',
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );
  const giftCategory = Category(
    id: 'cat-gift',
    name: 'Gift',
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );
  const installmentCategory = Category(
    id: 'cat-inst',
    name: 'Installments',
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );
  const badDebtCategory = Category(
    id: 'cat-bad',
    name: 'Bad Debt',
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );
  const otherCategory = Category(
    id: 'cat-other',
    name: 'Other',
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );

  final allCategories = [
    salaryCategory,
    foodCategory,
    feesCategory,
    electronicsCategory,
    dividendCategory,
    giftCategory,
    installmentCategory,
    badDebtCategory,
    otherCategory,
  ];

  const cashAccount = Asset(
    id: 'acc-cash',
    name: 'Cash',
    type: AssetType.account,
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );
  const bcaAccount = Asset(
    id: 'acc-bca',
    name: 'BCA',
    type: AssetType.account,
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );
  const jagoAccount = Asset(
    id: 'acc-jago',
    name: 'Jago',
    type: AssetType.account,
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );
  const gopayAccount = Asset(
    id: 'acc-gopay',
    name: 'GoPay',
    type: AssetType.account,
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );
  const bbcaInvestment = Asset(
    id: 'inv-bbca',
    name: 'BBCA',
    type: AssetType.investment,
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );

  FinancialEvent buildEvent({
    required String id,
    required EventType type,
    required int amountRp,
    int? occurredAt,
    String? fromAssetID,
    String? toAssetID,
    String? obligationID,
    String? categoryID,
    String? relatedEventID,
  }) {
    return FinancialEvent(
      id: id,
      type: type,
      amountRp: amountRp,
      occurredAt: occurredAt ?? november10,
      fromAssetID: fromAssetID,
      toAssetID: toAssetID,
      obligationID: obligationID,
      categoryID: categoryID,
      relatedEventID: relatedEventID,
      createdAt: defaultTimestamp,
      updatedAt: defaultTimestamp,
    );
  }

  group('Docs/Scenarios.md acceptance specs', () {
    test('Salary increases cash, income, and net worth without affecting spending',
        () {
      final ledger = LedgerData(
        categories: allCategories,
        assets: const [cashAccount],
        obligations: const [],
        events: [
          buildEvent(
            id: 'salary-event',
            type: EventType.income,
            amountRp: 5000000,
            toAssetID: cashAccount.id,
            categoryID: salaryCategory.id,
          ),
        ],
        journalEntries: const [],
      );

      final snapshot = SnapshotProjector.project(ledger);
      final report = PeriodFlowReportBuilder.build(ledger, novemberRange);

      expect(snapshot.assetBalancesRp[cashAccount.id], 5000000);
      expect(snapshot.currentNetWorthRp, 5000000);
      expect(report.totalInflowsRp, 5000000);
      expect(report.totalOutflowsRp, 0);
    });

    test('Food Purchase decreases cash & net worth and increases spending', () {
      final ledger = LedgerData(
        categories: allCategories,
        assets: [cashAccount.copyWith(initialBalanceRp: 200000)],
        obligations: const [],
        events: [
          buildEvent(
            id: 'lunch-event',
            type: EventType.expense,
            amountRp: 50000,
            fromAssetID: cashAccount.id,
            categoryID: foodCategory.id,
          ),
        ],
        journalEntries: const [],
      );

      final snapshot = SnapshotProjector.project(ledger);
      final report = PeriodFlowReportBuilder.build(ledger, novemberRange);

      expect(snapshot.assetBalancesRp[cashAccount.id], 150000);
      expect(snapshot.currentNetWorthRp, 150000);
      expect(report.totalOutflowsRp, 50000);
      expect(report.totalInflowsRp, 0);
    });

    test('Bank Transfer moves funds neutrally without affecting income, spending, or net worth',
        () {
      final ledger = LedgerData(
        categories: allCategories,
        assets: [
          bcaAccount.copyWith(initialBalanceRp: 3000000),
          jagoAccount.copyWith(initialBalanceRp: 500000),
        ],
        obligations: const [],
        events: [
          buildEvent(
            id: 'transfer-event',
            type: EventType.transfer,
            amountRp: 1000000,
            fromAssetID: bcaAccount.id,
            toAssetID: jagoAccount.id,
          ),
        ],
        journalEntries: const [],
      );

      final snapshot = SnapshotProjector.project(ledger);
      final report = PeriodFlowReportBuilder.build(ledger, novemberRange);

      expect(snapshot.assetBalancesRp[bcaAccount.id], 2000000);
      expect(snapshot.assetBalancesRp[jagoAccount.id], 1500000);
      expect(snapshot.currentNetWorthRp, 3500000);
      expect(report.totalInflowsRp, 0);
      expect(report.totalOutflowsRp, 0);
    });

    test('Investment Purchase and Investment Sale at recorded value are neutral conversions',
        () {
      final ledger = LedgerData(
        categories: allCategories,
        assets: [cashAccount.copyWith(initialBalanceRp: 1000000), bbcaInvestment],
        obligations: const [],
        events: [
          buildEvent(
            id: 'purchase-event',
            type: EventType.investmentPurchase,
            amountRp: 1000000,
            fromAssetID: cashAccount.id,
            toAssetID: bbcaInvestment.id,
          ),
          buildEvent(
            id: 'sale-event',
            type: EventType.investmentSale,
            amountRp: 500000,
            fromAssetID: bbcaInvestment.id,
            toAssetID: cashAccount.id,
          ),
        ],
        journalEntries: const [],
      );

      final snapshot = SnapshotProjector.project(ledger);
      final report = PeriodFlowReportBuilder.build(ledger, novemberRange);

      expect(snapshot.assetBalancesRp[cashAccount.id], 500000);
      expect(snapshot.assetBalancesRp[bbcaInvestment.id], 500000);
      expect(snapshot.currentNetWorthRp, 1000000);
      expect(report.totalInflowsRp, 0);
      expect(report.totalOutflowsRp, 0);
    });

    test('Selling appreciated stock with fees reconciles appreciation, neutral sale, and fee expense',
        () {
      final ledger = LedgerData(
        categories: allCategories,
        assets: [cashAccount.copyWith(initialBalanceRp: 1000000), bbcaInvestment],
        obligations: const [],
        events: [
          buildEvent(
            id: 'buy-stock',
            type: EventType.investmentPurchase,
            amountRp: 1000000,
            occurredAt: october28,
            fromAssetID: cashAccount.id,
            toAssetID: bbcaInvestment.id,
          ),
          buildEvent(
            id: 'stock-appreciation',
            type: EventType.assetAppreciation,
            amountRp: 250000,
            occurredAt: november10,
            toAssetID: bbcaInvestment.id,
          ),
          buildEvent(
            id: 'sell-stock',
            type: EventType.investmentSale,
            amountRp: 1250000,
            occurredAt: november10,
            fromAssetID: bbcaInvestment.id,
            toAssetID: cashAccount.id,
          ),
          buildEvent(
            id: 'broker-fee',
            type: EventType.expense,
            amountRp: 3000,
            occurredAt: november10,
            fromAssetID: cashAccount.id,
            categoryID: feesCategory.id,
          ),
        ],
        journalEntries: const [],
      );

      final snapshot = SnapshotProjector.project(ledger);
      final report = PeriodFlowReportBuilder.build(ledger, novemberRange);

      expect(snapshot.assetBalancesRp[bbcaInvestment.id], 0);
      expect(snapshot.assetBalancesRp[cashAccount.id], 1247000);
      expect(snapshot.currentNetWorthRp, 1247000);
      expect(report.totalInflowsRp, 0);
      expect(report.totalOutflowsRp, 3000);
    });

    test('Selling stock at a loss reduces net worth via depreciation, never spending',
        () {
      final ledger = LedgerData(
        categories: allCategories,
        assets: [cashAccount, bbcaInvestment.copyWith(initialBalanceRp: 1000000)],
        obligations: const [],
        events: [
          buildEvent(
            id: 'stock-depreciation',
            type: EventType.assetDepreciation,
            amountRp: 200000,
            fromAssetID: bbcaInvestment.id,
          ),
          buildEvent(
            id: 'sell-stock-loss',
            type: EventType.investmentSale,
            amountRp: 800000,
            fromAssetID: bbcaInvestment.id,
            toAssetID: cashAccount.id,
          ),
        ],
        journalEntries: const [],
      );

      final snapshot = SnapshotProjector.project(ledger);
      final report = PeriodFlowReportBuilder.build(ledger, novemberRange);

      expect(snapshot.assetBalancesRp[bbcaInvestment.id], 0);
      expect(snapshot.assetBalancesRp[cashAccount.id], 800000);
      expect(snapshot.currentNetWorthRp, 800000);
      expect(report.totalOutflowsRp, 0);
      expect(report.totalInflowsRp, 0);
    });

    test('Temporary expense, partial/full reimbursement, bad debt, and late bad-debt recovery',
        () {
      const friendLoan = Obligation(
        id: 'ob-friend',
        name: 'Group Meal Split',
        direction: ObligationDirection.owedToMe,
        counterparty: 'Budi',
        createdAt: defaultTimestamp,
        updatedAt: defaultTimestamp,
      );

      final baseEvents = [
        buildEvent(
          id: 'my-share',
          type: EventType.expense,
          amountRp: 120000,
          fromAssetID: cashAccount.id,
          categoryID: foodCategory.id,
        ),
        buildEvent(
          id: 'friend-share',
          type: EventType.temporaryExpense,
          amountRp: 80000,
          fromAssetID: cashAccount.id,
          obligationID: friendLoan.id,
        ),
      ];

      final afterSplit = LedgerData(
        categories: allCategories,
        assets: [cashAccount.copyWith(initialBalanceRp: 500000)],
        obligations: const [friendLoan],
        events: baseEvents,
        journalEntries: const [],
      );

      final splitSnapshot = SnapshotProjector.project(afterSplit);
      final splitReport = PeriodFlowReportBuilder.build(afterSplit, novemberRange);
      expect(splitSnapshot.assetBalancesRp[cashAccount.id], 300000);
      expect(splitSnapshot.totalOwedToMeRp, 80000);
      expect(splitSnapshot.currentNetWorthRp, 380000);
      expect(splitReport.totalOutflowsRp, 120000);
      expect(splitReport.temporaryExpenseNoteRp, 80000);

      final afterPartialReimbursement = LedgerData(
        categories: allCategories,
        assets: [cashAccount.copyWith(initialBalanceRp: 500000)],
        obligations: const [friendLoan],
        events: [
          ...baseEvents,
          buildEvent(
            id: 'partial-reimbursement',
            type: EventType.reimbursement,
            amountRp: 30000,
            toAssetID: cashAccount.id,
            obligationID: friendLoan.id,
          ),
        ],
        journalEntries: const [],
      );

      final partialSnapshot =
          SnapshotProjector.project(afterPartialReimbursement);
      final partialReport =
          PeriodFlowReportBuilder.build(afterPartialReimbursement, novemberRange);
      expect(partialSnapshot.assetBalancesRp[cashAccount.id], 330000);
      expect(partialSnapshot.totalOwedToMeRp, 50000);
      expect(partialSnapshot.currentNetWorthRp, 380000);
      expect(partialReport.totalInflowsRp, 0);
      expect(partialReport.totalOutflowsRp, 120000);

      final afterBadDebt = LedgerData(
        categories: allCategories,
        assets: [cashAccount.copyWith(initialBalanceRp: 500000)],
        obligations: const [friendLoan],
        events: [
          ...afterPartialReimbursement.events,
          buildEvent(
            id: 'bad-debt-writeoff',
            type: EventType.badDebt,
            amountRp: 50000,
            obligationID: friendLoan.id,
            categoryID: badDebtCategory.id,
          ),
        ],
        journalEntries: const [],
      );

      final badDebtSnapshot = SnapshotProjector.project(afterBadDebt);
      final badDebtReport =
          PeriodFlowReportBuilder.build(afterBadDebt, novemberRange);
      expect(badDebtSnapshot.totalOwedToMeRp, 0);
      expect(badDebtSnapshot.currentNetWorthRp, 330000);
      expect(badDebtReport.totalOutflowsRp, 170000);

      final afterLateRecovery = LedgerData(
        categories: allCategories,
        assets: [cashAccount.copyWith(initialBalanceRp: 500000)],
        obligations: const [friendLoan],
        events: [
          ...afterBadDebt.events,
          buildEvent(
            id: 'late-recovery-refund',
            type: EventType.refund,
            amountRp: 50000,
            occurredAt: november15,
            toAssetID: cashAccount.id,
            relatedEventID: 'bad-debt-writeoff',
          ),
        ],
        journalEntries: const [],
      );

      final lateSnapshot = SnapshotProjector.project(afterLateRecovery);
      final lateReport =
          PeriodFlowReportBuilder.build(afterLateRecovery, novemberRange);
      expect(lateSnapshot.assetBalancesRp[cashAccount.id], 380000);
      expect(lateSnapshot.currentNetWorthRp, 380000);
      expect(lateReport.totalOutflowsRp, 120000);
      expect(lateReport.totalInflowsRp, 0);
    });

    test('Cross-month refund offsets original expense month without making refund month negative',
        () {
      final ledger = LedgerData(
        categories: allCategories,
        assets: [cashAccount.copyWith(initialBalanceRp: 1000000)],
        obligations: const [],
        events: [
          buildEvent(
            id: 'october-purchase',
            type: EventType.expense,
            amountRp: 500000,
            occurredAt: october28,
            fromAssetID: cashAccount.id,
            categoryID: electronicsCategory.id,
          ),
          buildEvent(
            id: 'november-refund',
            type: EventType.refund,
            amountRp: 500000,
            occurredAt: november3,
            toAssetID: cashAccount.id,
            relatedEventID: 'october-purchase',
          ),
        ],
        journalEntries: const [],
      );

      final octoberNetReport = PeriodFlowReportBuilder.build(ledger, octoberRange);
      final novemberNetReport =
          PeriodFlowReportBuilder.build(ledger, novemberRange);
      final octoberGrossReport = PeriodFlowReportBuilder.build(
        ledger,
        octoberRange,
        lens: const ReportLens(refundMode: RefundMode.grossIgnoreRefunds),
      );
      final octoberEndSnapshot = SnapshotProjector.project(
        ledger,
        atMilliseconds: octoberRange.endMilliseconds - 1,
      );
      final novemberSnapshot = SnapshotProjector.project(ledger);

      expect(octoberNetReport.totalOutflowsRp, 0);
      expect(octoberNetReport.grossOutflowsBeforeRefundsRp, 500000);
      expect(octoberNetReport.outflowSlices, isEmpty);
      expect(novemberNetReport.totalOutflowsRp, 0);
      expect(novemberNetReport.totalInflowsRp, 0);
      expect(octoberGrossReport.totalOutflowsRp, 500000);
      expect(octoberEndSnapshot.assetBalancesRp[cashAccount.id], 500000);
      expect(novemberSnapshot.assetBalancesRp[cashAccount.id], 1000000);
    });

    test('Cashback coins, trade-in credit, and selling old phone for real cash follow cash-value boundary',
        () {
      final ledger = LedgerData(
        categories: allCategories,
        assets: [
          gopayAccount.copyWith(initialBalanceRp: 500000),
          bcaAccount.copyWith(initialBalanceRp: 10000000),
        ],
        obligations: const [],
        events: [
          buildEvent(
            id: 'dinner-gopay',
            type: EventType.expense,
            amountRp: 200000,
            fromAssetID: gopayAccount.id,
            categoryID: foodCategory.id,
          ),
          buildEvent(
            id: 'coffee-gopay',
            type: EventType.expense,
            amountRp: 25000,
            fromAssetID: gopayAccount.id,
            categoryID: foodCategory.id,
          ),
          buildEvent(
            id: 'tradein-phone',
            type: EventType.expense,
            amountRp: 7500000,
            fromAssetID: bcaAccount.id,
            categoryID: electronicsCategory.id,
          ),
          buildEvent(
            id: 'sell-old-phone',
            type: EventType.income,
            amountRp: 2500000,
            toAssetID: bcaAccount.id,
            categoryID: otherCategory.id,
          ),
        ],
        journalEntries: const [],
      );

      final snapshot = SnapshotProjector.project(ledger);
      final report = PeriodFlowReportBuilder.build(ledger, novemberRange);

      expect(snapshot.assetBalancesRp[gopayAccount.id], 275000);
      expect(snapshot.assetBalancesRp[bcaAccount.id], 5000000);
      expect(report.totalOutflowsRp, 7725000);
      expect(report.totalInflowsRp, 2500000);
    });

    test('Credit card / installment purchase + interest + repayment splits current vs projected net worth',
        () {
      const phoneInstallment = Obligation(
        id: 'ob-phone',
        name: 'Phone Installment',
        direction: ObligationDirection.owedByMe,
        createdAt: defaultTimestamp,
        updatedAt: defaultTimestamp,
      );

      final afterDebtCreation = LedgerData(
        categories: allCategories,
        assets: [bcaAccount.copyWith(initialBalanceRp: 5000000)],
        obligations: const [phoneInstallment],
        events: [
          buildEvent(
            id: 'debt-creation',
            type: EventType.debtCreation,
            amountRp: 3000000,
            obligationID: phoneInstallment.id,
          ),
        ],
        journalEntries: const [],
      );

      var snapshot = SnapshotProjector.project(afterDebtCreation);
      var report = PeriodFlowReportBuilder.build(afterDebtCreation, novemberRange);
      expect(snapshot.currentNetWorthRp, 5000000);
      expect(snapshot.projectedNetWorthRp, 2000000);
      expect(report.totalOutflowsRp, 0);

      final afterInterestAccrual = LedgerData(
        categories: allCategories,
        assets: [bcaAccount.copyWith(initialBalanceRp: 5000000)],
        obligations: const [phoneInstallment],
        events: [
          ...afterDebtCreation.events,
          buildEvent(
            id: 'interest-accrual',
            type: EventType.debtCreation,
            amountRp: 50000,
            obligationID: phoneInstallment.id,
          ),
        ],
        journalEntries: const [],
      );

      snapshot = SnapshotProjector.project(afterInterestAccrual);
      report =
          PeriodFlowReportBuilder.build(afterInterestAccrual, novemberRange);
      expect(snapshot.totalOwedByMeRp, 3050000);
      expect(snapshot.currentNetWorthRp, 5000000);
      expect(snapshot.projectedNetWorthRp, 1950000);
      expect(report.totalOutflowsRp, 0);

      final afterInstallmentPayment = LedgerData(
        categories: allCategories,
        assets: [bcaAccount.copyWith(initialBalanceRp: 5000000)],
        obligations: const [phoneInstallment],
        events: [
          ...afterInterestAccrual.events,
          buildEvent(
            id: 'installment-payment',
            type: EventType.debtPayment,
            amountRp: 1000000,
            fromAssetID: bcaAccount.id,
            obligationID: phoneInstallment.id,
            categoryID: installmentCategory.id,
          ),
        ],
        journalEntries: const [],
      );

      snapshot = SnapshotProjector.project(afterInstallmentPayment);
      report =
          PeriodFlowReportBuilder.build(afterInstallmentPayment, novemberRange);
      final obligationsReport =
          OpenObligationsReportBuilder.build(afterInstallmentPayment);

      expect(snapshot.assetBalancesRp[bcaAccount.id], 4000000);
      expect(snapshot.totalOwedByMeRp, 2050000);
      expect(snapshot.currentNetWorthRp, 4000000);
      expect(snapshot.projectedNetWorthRp, 1950000);
      expect(report.totalOutflowsRp, 1000000);
      expect(obligationsReport.totalOwedByMeRp, 2050000);
    });

    test('Dividend, Gift, Stock Appreciation, and Cash Adjustments (+/-)', () {
      final ledger = LedgerData(
        categories: allCategories,
        assets: [
          cashAccount.copyWith(initialBalanceRp: 100000),
          bbcaInvestment.copyWith(initialBalanceRp: 1000000),
        ],
        obligations: const [],
        events: [
          buildEvent(
            id: 'dividend-income',
            type: EventType.income,
            amountRp: 100000,
            toAssetID: cashAccount.id,
            categoryID: dividendCategory.id,
          ),
          buildEvent(
            id: 'gift-income',
            type: EventType.income,
            amountRp: 250000,
            toAssetID: cashAccount.id,
            categoryID: giftCategory.id,
          ),
          buildEvent(
            id: 'stock-appreciation',
            type: EventType.assetAppreciation,
            amountRp: 300000,
            toAssetID: bbcaInvestment.id,
          ),
          buildEvent(
            id: 'adjustment-gain',
            type: EventType.adjustment,
            amountRp: 50000,
            toAssetID: cashAccount.id,
          ),
          buildEvent(
            id: 'adjustment-loss',
            type: EventType.adjustment,
            amountRp: 20000,
            fromAssetID: cashAccount.id,
          ),
        ],
        journalEntries: const [],
      );

      final snapshot = SnapshotProjector.project(ledger);
      final report = PeriodFlowReportBuilder.build(ledger, novemberRange);

      expect(snapshot.assetBalancesRp[cashAccount.id], 480000);
      expect(snapshot.assetBalancesRp[bbcaInvestment.id], 1300000);
      expect(snapshot.currentNetWorthRp, 1780000);
      expect(report.totalInflowsRp, 350000);
      expect(report.totalOutflowsRp, 0);
    });
  });
}
