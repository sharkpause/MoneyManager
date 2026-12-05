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
import 'package:money_manager/domain/reports/trend_report.dart';

void main() {
  const defaultTimestamp = 1;
  final novemberRange = DateRange.month(2026, 11);
  final october15 = DateTime(2026, 10, 15).millisecondsSinceEpoch;
  final november10 = DateTime(2026, 11, 10).millisecondsSinceEpoch;

  const foodCategory = Category(
    id: 'food',
    name: 'Food',
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );
  const coffeeCategory = Category(
    id: 'coffee',
    name: 'Coffee',
    parentID: 'food',
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );
  const espressoCategory = Category(
    id: 'espresso',
    name: 'Espresso',
    parentID: 'coffee',
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );
  const groceriesCategory = Category(
    id: 'groceries',
    name: 'Groceries',
    parentID: 'food',
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );
  const salaryCategory = Category(
    id: 'salary',
    name: 'Salary',
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );
  const transportCategory = Category(
    id: 'transport',
    name: 'Transport',
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );

  const bcaAccount = Asset(
    id: 'bca',
    name: 'BCA',
    type: AssetType.account,
    initialBalanceRp: 2000000,
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );
  const bbcaInvestment = Asset(
    id: 'bbca',
    name: 'BBCA',
    type: AssetType.investment,
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );

  group('Category rollup & drill-down', () {
    test('rolls up 3-level hierarchy and isolates direct parent events as Generic slice',
        () {
      final ledger = LedgerData(
        categories: const [
          foodCategory,
          coffeeCategory,
          espressoCategory,
          groceriesCategory,
          salaryCategory,
          transportCategory,
        ],
        assets: const [bcaAccount],
        obligations: const [],
        events: [
          FinancialEvent(
            id: 'espresso-expense',
            type: EventType.expense,
            amountRp: 200000,
            occurredAt: november10,
            fromAssetID: bcaAccount.id,
            categoryID: espressoCategory.id,
            createdAt: defaultTimestamp,
            updatedAt: defaultTimestamp,
          ),
          FinancialEvent(
            id: 'groceries-expense',
            type: EventType.expense,
            amountRp: 500000,
            occurredAt: november10,
            fromAssetID: bcaAccount.id,
            categoryID: groceriesCategory.id,
            createdAt: defaultTimestamp,
            updatedAt: defaultTimestamp,
          ),
          FinancialEvent(
            id: 'direct-food-expense',
            type: EventType.expense,
            amountRp: 300000,
            occurredAt: november10,
            fromAssetID: bcaAccount.id,
            categoryID: foodCategory.id,
            createdAt: defaultTimestamp,
            updatedAt: defaultTimestamp,
          ),
          FinancialEvent(
            id: 'transport-expense',
            type: EventType.expense,
            amountRp: 250000,
            occurredAt: november10,
            fromAssetID: bcaAccount.id,
            categoryID: transportCategory.id,
            createdAt: defaultTimestamp,
            updatedAt: defaultTimestamp,
          ),
        ],
        journalEntries: const [],
      );

      final rootReport = PeriodFlowReportBuilder.build(ledger, novemberRange);
      expect(rootReport.totalOutflowsRp, 1250000);
      expect(rootReport.outflowSlices.length, 2);
      expect(rootReport.outflowSlices[0].name, 'Food');
      expect(rootReport.outflowSlices[0].amountRp, 1000000);
      expect(rootReport.outflowSlices[0].hasChildren, isTrue);
      expect(rootReport.outflowSlices[1].name, 'Transport');
      expect(rootReport.outflowSlices[1].hasChildren, isFalse);

      final foodDrillReport = PeriodFlowReportBuilder.build(
        ledger,
        novemberRange,
        drillOutflowCategoryID: foodCategory.id,
      );
      expect(foodDrillReport.totalOutflowsRp, 1250000);
      expect(
        foodDrillReport.outflowSlices.map((slice) => slice.name).toList(),
        ['Groceries', 'Generic', 'Coffee'],
      );
      expect(
        foodDrillReport.outflowSlices.map((slice) => slice.amountRp).toList(),
        [500000, 300000, 200000],
      );
      expect(foodDrillReport.outflowSlices[1].isGeneric, isTrue);
      expect(foodDrillReport.outflowSlices[2].hasChildren, isTrue);

      final leafDrillReport = PeriodFlowReportBuilder.build(
        ledger,
        novemberRange,
        drillOutflowCategoryID: transportCategory.id,
      );
      expect(leafDrillReport.outflowSlices.length, 1);
      expect(leafDrillReport.outflowSlices[0].name, 'Transport');
      expect(leafDrillReport.outflowSlices[0].isGeneric, isFalse);
      expect(leafDrillReport.outflowSlices[0].amountRp, 250000);
    });
  });

  group('Spend-to-Income % and ReportLens toggles', () {
    test('handles zero income, >100% spend, and all lens switches', () {
      const creditCardDebt = Obligation(
        id: 'debt',
        name: 'CC',
        direction: ObligationDirection.owedByMe,
        createdAt: defaultTimestamp,
        updatedAt: defaultTimestamp,
      );
      const friendReceivable = Obligation(
        id: 'loan',
        name: 'Friend',
        direction: ObligationDirection.owedToMe,
        createdAt: defaultTimestamp,
        updatedAt: defaultTimestamp,
      );

      final ledger = LedgerData(
        categories: const [foodCategory, salaryCategory, transportCategory],
        assets: const [bcaAccount, bbcaInvestment],
        obligations: const [creditCardDebt, friendReceivable],
        events: [
          FinancialEvent(
            id: 'food-expense',
            type: EventType.expense,
            amountRp: 600000,
            occurredAt: november10,
            fromAssetID: bcaAccount.id,
            categoryID: foodCategory.id,
            createdAt: defaultTimestamp,
            updatedAt: defaultTimestamp,
          ),
          FinancialEvent(
            id: 'debt-payment',
            type: EventType.debtPayment,
            amountRp: 200000,
            occurredAt: november10,
            fromAssetID: bcaAccount.id,
            obligationID: creditCardDebt.id,
            categoryID: transportCategory.id,
            createdAt: defaultTimestamp,
            updatedAt: defaultTimestamp,
          ),
          FinancialEvent(
            id: 'debt-creation',
            type: EventType.debtCreation,
            amountRp: 1000000,
            occurredAt: november10,
            obligationID: creditCardDebt.id,
            createdAt: defaultTimestamp,
            updatedAt: defaultTimestamp,
          ),
          FinancialEvent(
            id: 'temp-expense',
            type: EventType.temporaryExpense,
            amountRp: 150000,
            occurredAt: november10,
            fromAssetID: bcaAccount.id,
            obligationID: friendReceivable.id,
            createdAt: defaultTimestamp,
            updatedAt: defaultTimestamp,
          ),
          FinancialEvent(
            id: 'investment-buy',
            type: EventType.investmentPurchase,
            amountRp: 400000,
            occurredAt: november10,
            fromAssetID: bcaAccount.id,
            toAssetID: bbcaInvestment.id,
            createdAt: defaultTimestamp,
            updatedAt: defaultTimestamp,
          ),
          FinancialEvent(
            id: 'investment-appreciation',
            type: EventType.assetAppreciation,
            amountRp: 50000,
            occurredAt: november10,
            toAssetID: bbcaInvestment.id,
            createdAt: defaultTimestamp,
            updatedAt: defaultTimestamp,
          ),
        ],
        journalEntries: const [],
      );

      final defaultReport = PeriodFlowReportBuilder.build(ledger, novemberRange);
      expect(defaultReport.totalOutflowsRp, 800000);
      expect(defaultReport.spendToIncomePercent, isNull);

      final discretionaryReport = PeriodFlowReportBuilder.build(
        ledger,
        novemberRange,
        lens: const ReportLens(debtMode: DebtMode.discretionaryOnly),
      );
      expect(discretionaryReport.totalOutflowsRp, 600000);

      final committedReport = PeriodFlowReportBuilder.build(
        ledger,
        novemberRange,
        lens: const ReportLens(debtMode: DebtMode.committedDebtCreation),
      );
      expect(committedReport.totalOutflowsRp, 1600000);

      final ledgerWithIncome = LedgerData(
        categories: ledger.categories,
        assets: ledger.assets,
        obligations: ledger.obligations,
        events: [
          ...ledger.events,
          FinancialEvent(
            id: 'salary-income',
            type: EventType.income,
            amountRp: 500000,
            occurredAt: november10,
            toAssetID: bcaAccount.id,
            categoryID: salaryCategory.id,
            createdAt: defaultTimestamp,
            updatedAt: defaultTimestamp,
          ),
        ],
        journalEntries: const [],
      );
      final allIncludedReport = PeriodFlowReportBuilder.build(
        ledgerWithIncome,
        novemberRange,
        lens: const ReportLens(
          includeTemporaryExpenses: true,
          includeInvestmentConversions: true,
          includeAssetValuationChanges: true,
        ),
      );
      expect(allIncludedReport.totalOutflowsRp, 1350000);
      expect(allIncludedReport.totalInflowsRp, 550000);
      expect(allIncludedReport.spendToIncomePercent!, greaterThan(200.0));
    });
  });

  group('TrendReport and OpenObligationsReport', () {
    test('TrendReport computes multi-month buckets, category filter, and net worth trajectory',
        () {
      const laptopDebt = Obligation(
        id: 'debt',
        name: 'Laptop',
        direction: ObligationDirection.owedByMe,
        createdAt: defaultTimestamp,
        updatedAt: defaultTimestamp,
      );
      final ledger = LedgerData(
        categories: const [foodCategory, coffeeCategory, salaryCategory],
        assets: const [bcaAccount],
        obligations: const [laptopDebt],
        events: [
          FinancialEvent(
            id: 'october-income',
            type: EventType.income,
            amountRp: 1000000,
            occurredAt: october15,
            toAssetID: bcaAccount.id,
            categoryID: salaryCategory.id,
            createdAt: defaultTimestamp,
            updatedAt: defaultTimestamp,
          ),
          FinancialEvent(
            id: 'october-coffee',
            type: EventType.expense,
            amountRp: 100000,
            occurredAt: october15,
            fromAssetID: bcaAccount.id,
            categoryID: coffeeCategory.id,
            createdAt: defaultTimestamp,
            updatedAt: defaultTimestamp,
          ),
          FinancialEvent(
            id: 'october-debt',
            type: EventType.debtCreation,
            amountRp: 600000,
            occurredAt: october15,
            obligationID: laptopDebt.id,
            createdAt: defaultTimestamp,
            updatedAt: defaultTimestamp,
          ),
          FinancialEvent(
            id: 'november-debt-payment',
            type: EventType.debtPayment,
            amountRp: 200000,
            occurredAt: november10,
            fromAssetID: bcaAccount.id,
            obligationID: laptopDebt.id,
            categoryID: foodCategory.id,
            createdAt: defaultTimestamp,
            updatedAt: defaultTimestamp,
          ),
        ],
        journalEntries: const [],
      );

      final buckets = DateRange.monthlyBuckets(2026, 10, 2);
      final trendReport = TrendReportBuilder.build(
        ledger,
        buckets,
        filterCategoryID: foodCategory.id,
      );

      expect(trendReport.points.length, 2);
      expect(trendReport.points[0].inflowsRp, 1000000);
      expect(trendReport.points[0].outflowsRp, 100000);
      expect(trendReport.points[0].categoryAmountRp, 100000);
      expect(trendReport.points[0].currentNetWorthRp, 2900000);
      expect(trendReport.points[0].projectedNetWorthRp, 2300000);

      expect(trendReport.points[1].inflowsRp, 0);
      expect(trendReport.points[1].outflowsRp, 200000);
      expect(trendReport.points[1].categoryAmountRp, 200000);
      expect(trendReport.points[1].currentNetWorthRp, 2700000);
      expect(trendReport.points[1].projectedNetWorthRp, 2300000);

      final openObligations = OpenObligationsReportBuilder.build(ledger);
      expect(openObligations.owedByMe.length, 1);
      expect(openObligations.owedByMe[0].remainingRp, 400000);
      expect(openObligations.totalOwedByMeRp, 400000);

      final octoberEndObligations = OpenObligationsReportBuilder.build(
        ledger,
        atMilliseconds: DateRange.month(2026, 10).endMilliseconds - 1,
      );
      expect(octoberEndObligations.totalOwedByMeRp, 600000);
    });
  });
}
