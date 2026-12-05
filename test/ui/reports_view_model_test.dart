import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/di/app_dependencies.dart';
import 'package:money_manager/domain/entities/asset.dart';
import 'package:money_manager/domain/entities/category.dart';
import 'package:money_manager/domain/entities/financial_event.dart';
import 'package:money_manager/domain/entities/obligation.dart';
import 'package:money_manager/domain/reports/report_lens.dart';
import 'package:money_manager/ui/features/reports/reports_view_model.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  test('ReportsViewModel navigates months, drills categories, and toggles lenses',
      () async {
    final dependencies = AppDependencies.inMemory();
    addTearDown(dependencies.dispose);

    final novemberDate = DateTime(2026, 11, 15, 12);
    final octoberDate = DateTime(2026, 10, 10, 12);
    final timestamp = novemberDate.millisecondsSinceEpoch;

    await dependencies.ledgerRepository.saveCategory(
      Category(
        id: 'cat-food',
        name: 'Food',
        createdAt: timestamp,
        updatedAt: timestamp,
      ),
    );
    await dependencies.ledgerRepository.saveCategory(
      Category(
        id: 'cat-coffee',
        name: 'Coffee',
        parentID: 'cat-food',
        createdAt: timestamp,
        updatedAt: timestamp,
      ),
    );
    await dependencies.ledgerRepository.saveCategory(
      Category(
        id: 'cat-salary',
        name: 'Salary',
        createdAt: timestamp,
        updatedAt: timestamp,
      ),
    );
    await dependencies.ledgerRepository.saveAsset(
      Asset(
        id: 'acc-bca',
        name: 'BCA',
        type: AssetType.account,
        initialBalanceRp: 3000000,
        createdAt: timestamp,
        updatedAt: timestamp,
      ),
    );
    await dependencies.ledgerRepository.saveObligation(
      Obligation(
        id: 'ob-friend',
        name: 'Friend Split',
        direction: ObligationDirection.owedToMe,
        createdAt: timestamp,
        updatedAt: timestamp,
      ),
    );

    await dependencies.ledgerRepository.saveEvent(
      FinancialEvent(
        id: 'inc-nov',
        type: EventType.income,
        amountRp: 2000000,
        occurredAt: novemberDate.millisecondsSinceEpoch,
        toAssetID: 'acc-bca',
        categoryID: 'cat-salary',
        createdAt: timestamp,
        updatedAt: timestamp,
      ),
    );
    await dependencies.ledgerRepository.saveEvent(
      FinancialEvent(
        id: 'exp-coffee',
        type: EventType.expense,
        amountRp: 100000,
        occurredAt: novemberDate.millisecondsSinceEpoch,
        fromAssetID: 'acc-bca',
        categoryID: 'cat-coffee',
        createdAt: timestamp,
        updatedAt: timestamp,
      ),
    );
    await dependencies.ledgerRepository.saveEvent(
      FinancialEvent(
        id: 'exp-food-direct',
        type: EventType.expense,
        amountRp: 200000,
        occurredAt: novemberDate.millisecondsSinceEpoch,
        fromAssetID: 'acc-bca',
        categoryID: 'cat-food',
        createdAt: timestamp,
        updatedAt: timestamp,
      ),
    );
    await dependencies.ledgerRepository.saveEvent(
      FinancialEvent(
        id: 'temp-nov',
        type: EventType.temporaryExpense,
        amountRp: 50000,
        occurredAt: novemberDate.millisecondsSinceEpoch,
        fromAssetID: 'acc-bca',
        obligationID: 'ob-friend',
        createdAt: timestamp,
        updatedAt: timestamp,
      ),
    );
    await dependencies.ledgerRepository.saveEvent(
      FinancialEvent(
        id: 'exp-oct',
        type: EventType.expense,
        amountRp: 400000,
        occurredAt: octoberDate.millisecondsSinceEpoch,
        fromAssetID: 'acc-bca',
        categoryID: 'cat-food',
        createdAt: timestamp,
        updatedAt: timestamp,
      ),
    );

    final viewModel = ReportsViewModel(
      ledgerRepository: dependencies.ledgerRepository,
      nowProvider: () => novemberDate,
    );
    addTearDown(viewModel.dispose);

    await pumpEventQueue();
    expect(viewModel.selectedMonthLabel, 'November 2026');
    expect(viewModel.periodReport.totalInflowsRp, 2000000);
    expect(viewModel.periodReport.totalOutflowsRp, 300000);
    expect(viewModel.activeSlices.first.name, 'Food');
    expect(viewModel.activeSlices.first.amountRp, 300000);

    viewModel.drillIntoSlice(viewModel.activeSlices.first);
    expect(viewModel.activeDrillPath, ['cat-food']);
    expect(
      viewModel.activeSlices.map((slice) => slice.name).toList(),
      ['Generic', 'Coffee'],
    );
    expect(viewModel.activeDrillEvents.length, 2);

    viewModel.navigateDrillDepth(0);
    expect(viewModel.activeDrillPath, isEmpty);

    viewModel.setIncludeTemporaryExpenses(true);
    expect(viewModel.periodReport.totalOutflowsRp, 350000);
    viewModel.setDebtMode(DebtMode.discretionaryOnly);
    expect(viewModel.lens.debtMode, DebtMode.discretionaryOnly);

    viewModel.setTrendMonthCount(12);
    viewModel.setTrendFilterCategory('cat-food');
    expect(viewModel.trendReport.points.length, 12);
    expect(viewModel.trendReport.points.last.categoryAmountRp, 300000);

    viewModel.previousMonth();
    expect(viewModel.selectedMonthLabel, 'October 2026');
    expect(viewModel.periodReport.totalOutflowsRp, 400000);
  });
}
