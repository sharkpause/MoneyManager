import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/domain/entities/asset.dart';
import 'package:money_manager/domain/entities/budget.dart';
import 'package:money_manager/domain/entities/category.dart';
import 'package:money_manager/domain/entities/financial_event.dart';
import 'package:money_manager/domain/entities/ledger_data.dart';
import 'package:money_manager/domain/entities/obligation.dart';
import 'package:money_manager/domain/reports/budget_calculator.dart';

void main() {
  test('calculates exact daily allowance using (allocation - spent) ~/ (daysInMonth - today + 1)', () {
    final dec5 = DateTime(2026, 12, 5, 14).millisecondsSinceEpoch;
    final dec12 = DateTime(2026, 12, 12, 13, 45);
    final ledger = LedgerData(
      categories: const [
        Category(
          id: 'cat-enjoy',
          name: 'Enjoyments',
          createdAt: 1,
          updatedAt: 1,
        ),
      ],
      assets: const [
        Asset(
          id: 'acc-cash',
          name: 'Cash',
          type: AssetType.account,
          initialBalanceRp: 1000000,
          createdAt: 1,
          updatedAt: 1,
        ),
      ],
      obligations: const [],
      events: [
        FinancialEvent(
          id: 'evt-enjoy',
          type: EventType.expense,
          amountRp: 105900,
          occurredAt: dec5,
          fromAssetID: 'acc-cash',
          categoryID: 'cat-enjoy',
          createdAt: 1,
          updatedAt: 1,
        ),
      ],
      journalEntries: const [],
      budgets: const [
        Budget(
          id: 'bgt-enjoy',
          name: 'Enjoyments',
          categoryID: 'cat-enjoy',
          monthlyLimitRp: 400000,
          createdAt: 1,
          updatedAt: 1,
        ),
      ],
    );

    final statuses = BudgetCalculator.calculate(ledger, now: dec12);
    expect(statuses.length, 1);
    final enjoymentStatus = statuses.single;
    expect(enjoymentStatus.daysInMonth, 31);
    expect(enjoymentStatus.daysLeftIncludingToday, 20);
    expect(enjoymentStatus.spentThisMonthRp, 105900);
    expect(enjoymentStatus.remainingRp, 294100);
    expect(enjoymentStatus.dailyAllowanceRp, 14705);
    expect(enjoymentStatus.isOverBudget, isFalse);
  });

  test('rolls up subcategories, respects refunds, excludes temporary expenses, and handles over-budget & leap Feb', () {
    final feb28 = DateTime(2024, 2, 28, 12);
    final feb2Timestamp = DateTime(2024, 2, 2, 10).millisecondsSinceEpoch;
    final feb10Timestamp = DateTime(2024, 2, 10, 10).millisecondsSinceEpoch;
    final janTimestamp = DateTime(2024, 1, 20, 10).millisecondsSinceEpoch;

    final ledger = LedgerData(
      categories: const [
        Category(
          id: 'cat-enjoy',
          name: 'Enjoyments',
          createdAt: 1,
          updatedAt: 1,
        ),
        Category(
          id: 'cat-games',
          name: 'Games',
          parentID: 'cat-enjoy',
          createdAt: 1,
          updatedAt: 1,
        ),
        Category(
          id: 'cat-movies',
          name: 'Movies',
          parentID: 'cat-enjoy',
          createdAt: 1,
          updatedAt: 1,
        ),
        Category(
          id: 'cat-food',
          name: 'Food',
          createdAt: 1,
          updatedAt: 1,
        ),
      ],
      assets: const [
        Asset(
          id: 'acc-cash',
          name: 'Cash',
          type: AssetType.account,
          initialBalanceRp: 2000000,
          createdAt: 1,
          updatedAt: 1,
        ),
      ],
      obligations: const [
        Obligation(
          id: 'ob-friend',
          name: 'Friend Split',
          direction: ObligationDirection.owedToMe,
          createdAt: 1,
          updatedAt: 1,
        ),
      ],
      events: [
        // Prior month expense must be ignored for February budget.
        FinancialEvent(
          id: 'evt-jan',
          type: EventType.expense,
          amountRp: 999999,
          occurredAt: janTimestamp,
          fromAssetID: 'acc-cash',
          categoryID: 'cat-enjoy',
          createdAt: 1,
          updatedAt: 1,
        ),
        // Subcategory spending under Enjoyments -> Games (150k gross - 50k refund = 100k net).
        FinancialEvent(
          id: 'evt-game',
          type: EventType.expense,
          amountRp: 150000,
          occurredAt: feb2Timestamp,
          fromAssetID: 'acc-cash',
          categoryID: 'cat-games',
          createdAt: 1,
          updatedAt: 1,
        ),
        FinancialEvent(
          id: 'evt-game-refund',
          type: EventType.refund,
          amountRp: 50000,
          occurredAt: feb10Timestamp,
          toAssetID: 'acc-cash',
          relatedEventID: 'evt-game',
          createdAt: 1,
          updatedAt: 1,
        ),
        // Subcategory spending under Enjoyments -> Movies (60k).
        FinancialEvent(
          id: 'evt-movie',
          type: EventType.expense,
          amountRp: 60000,
          occurredAt: feb10Timestamp,
          fromAssetID: 'acc-cash',
          categoryID: 'cat-movies',
          createdAt: 1,
          updatedAt: 1,
        ),
        // Fronted temporary expense tagged with Enjoyments must NOT consume personal enjoyment budget.
        FinancialEvent(
          id: 'evt-temp',
          type: EventType.temporaryExpense,
          amountRp: 200000,
          occurredAt: feb10Timestamp,
          fromAssetID: 'acc-cash',
          obligationID: 'ob-friend',
          categoryID: 'cat-enjoy',
          createdAt: 1,
          updatedAt: 1,
        ),
        // Separate category exceeding allocation.
        FinancialEvent(
          id: 'evt-food',
          type: EventType.expense,
          amountRp: 350000,
          occurredAt: feb10Timestamp,
          fromAssetID: 'acc-cash',
          categoryID: 'cat-food',
          createdAt: 1,
          updatedAt: 1,
        ),
      ],
      journalEntries: const [],
      budgets: const [
        Budget(
          id: 'bgt-enjoy',
          name: 'Fun Money',
          categoryID: 'cat-enjoy',
          monthlyLimitRp: 200000,
          createdAt: 1,
          updatedAt: 1,
        ),
        Budget(
          id: 'bgt-food',
          name: 'Food',
          categoryID: 'cat-food',
          monthlyLimitRp: 300000,
          createdAt: 1,
          updatedAt: 1,
        ),
        Budget(
          id: 'bgt-all',
          name: 'Overall',
          categoryID: null,
          monthlyLimitRp: 1000000,
          createdAt: 1,
          updatedAt: 1,
        ),
      ],
    );

    final statuses = BudgetCalculator.calculate(ledger, now: feb28);
    expect(statuses.length, 3);

    // Leap-year February 2024 has 29 days; Feb 28 leaves 2 days (28th & 29th).
    final enjoyStatus = statuses[0];
    expect(enjoyStatus.daysInMonth, 29);
    expect(enjoyStatus.daysLeftIncludingToday, 2);
    expect(enjoyStatus.spentThisMonthRp, 160000);
    expect(enjoyStatus.remainingRp, 40000);
    expect(enjoyStatus.dailyAllowanceRp, 20000);

    // Over-budget category clamps dailyAllowanceRp to 0 and reports overBudgetRp.
    final foodStatus = statuses[1];
    expect(foodStatus.spentThisMonthRp, 350000);
    expect(foodStatus.remainingRp, -50000);
    expect(foodStatus.isOverBudget, isTrue);
    expect(foodStatus.overBudgetRp, 50000);
    expect(foodStatus.dailyAllowanceRp, 0);

    // Uncategorized overall budget equals total outflows (160k + 350k = 510k).
    final overallStatus = statuses[2];
    expect(overallStatus.scopeLabel, 'All Monthly Spending');
    expect(overallStatus.spentThisMonthRp, 510000);
    expect(overallStatus.remainingRp, 490000);
    expect(overallStatus.dailyAllowanceRp, 245000);
  });
}
