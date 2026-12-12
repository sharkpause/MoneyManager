import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/di/app_dependencies.dart';
import 'package:money_manager/core/result/result.dart';
import 'package:money_manager/domain/entities/asset.dart';
import 'package:money_manager/domain/entities/category.dart';
import 'package:money_manager/domain/entities/financial_event.dart';
import 'package:money_manager/domain/entities/obligation.dart';
import 'package:money_manager/domain/reports/period_flow_report.dart';
import 'package:money_manager/domain/reports/period_resolver.dart';
import 'package:money_manager/ui/features/ledger/ledger_view_model.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  test('LedgerViewModel manages categories, assets, obligations, events, refunds, and notes',
      () async {
    final dependencies = AppDependencies.inMemory();
    addTearDown(dependencies.dispose);

    var currentTick = 1000;
    final viewModel = LedgerViewModel(
      ledgerRepository: dependencies.ledgerRepository,
      clockMilliseconds: () => currentTick++,
    );
    addTearDown(viewModel.dispose);

    await pumpEventQueue();
    expect(viewModel.isLoading, isFalse);

    const foodCategory = Category(
      id: 'cat-food',
      name: 'Food',
      createdAt: 100,
      updatedAt: 100,
    );
    const coffeeCategory = Category(
      id: 'cat-coffee',
      name: 'Coffee',
      parentID: 'cat-food',
      createdAt: 100,
      updatedAt: 100,
    );
    const bcaAccount = Asset(
      id: 'acc-bca',
      name: 'BCA',
      type: AssetType.account,
      initialBalanceRp: 2000000,
      createdAt: 100,
      updatedAt: 100,
    );
    const phoneDebt = Obligation(
      id: 'ob-phone',
      name: 'Phone Installment',
      direction: ObligationDirection.owedByMe,
      createdAt: 100,
      updatedAt: 100,
    );

    expect(await viewModel.saveCategory(foodCategory), isA<Ok<Category>>());
    expect(await viewModel.saveCategory(coffeeCategory), isA<Ok<Category>>());
    expect(await viewModel.saveAsset(bcaAccount), isA<Ok<Asset>>());
    expect(await viewModel.saveObligation(phoneDebt), isA<Ok<Obligation>>());
    await pumpEventQueue();

    expect(viewModel.categoryPathLabel('cat-coffee'), 'Food → Coffee');

    const coffeeExpense = FinancialEvent(
      id: 'evt-coffee',
      type: EventType.expense,
      amountRp: 60000,
      occurredAt: 5000,
      title: 'Latte',
      fromAssetID: 'acc-bca',
      categoryID: 'cat-coffee',
      createdAt: 100,
      updatedAt: 100,
    );
    expect(
      await viewModel.saveEvent(
        coffeeExpense,
        initialJournalContent: 'Paid with promo',
      ),
      isA<Ok<FinancialEvent>>(),
    );
    await pumpEventQueue();

    expect(viewModel.entriesForEvent('evt-coffee').length, 1);
    expect(viewModel.remainingRefundableRp('evt-coffee'), 60000);

    const partialRefund = FinancialEvent(
      id: 'evt-refund',
      type: EventType.refund,
      amountRp: 20000,
      occurredAt: 6000,
      title: 'Partial Refund',
      toAssetID: 'acc-bca',
      relatedEventID: 'evt-coffee',
      createdAt: 100,
      updatedAt: 100,
    );
    expect(await viewModel.saveEvent(partialRefund), isA<Ok<FinancialEvent>>());
    await pumpEventQueue();
    expect(viewModel.remainingRefundableRp('evt-coffee'), 40000);

    const positiveAdjustment = FinancialEvent(
      id: 'evt-adj',
      type: EventType.adjustment,
      amountRp: 10000,
      occurredAt: 7000,
      toAssetID: 'acc-bca',
      createdAt: 100,
      updatedAt: 100,
    );
    expect(
      await viewModel.saveEvent(positiveAdjustment),
      isA<Ok<FinancialEvent>>(),
    );
    await pumpEventQueue();
    expect(viewModel.snapshot.assetBalancesRp['acc-bca'], 1970000);

    viewModel.updateSearchQuery('latte');
    expect(viewModel.filteredEvents.length, 1);
    expect(viewModel.filteredEvents.first.id, 'evt-coffee');

    viewModel.updateSearchQuery('');
    viewModel.selectEventTypeFilter(EventType.refund);
    expect(viewModel.filteredEvents.length, 1);
    expect(viewModel.filteredEvents.first.id, 'evt-refund');

    viewModel.selectEventTypeFilter(null);
    expect(await viewModel.deleteEvent('evt-adj'), isA<Ok<void>>());
    await pumpEventQueue();
    expect(viewModel.snapshot.assetBalancesRp['acc-bca'], 1960000);
  });

  test('deleteCategory promotes subcategories while preserving historical event reports',
      () async {
    final dependencies = AppDependencies.inMemory();
    addTearDown(dependencies.dispose);

    var currentTick = 2000;
    final viewModel = LedgerViewModel(
      ledgerRepository: dependencies.ledgerRepository,
      clockMilliseconds: () => currentTick++,
    );
    addTearDown(viewModel.dispose);
    await pumpEventQueue();

    const account = Asset(
      id: 'acc-main',
      name: 'BCA',
      type: AssetType.account,
      initialBalanceRp: 500000,
      createdAt: 100,
      updatedAt: 100,
    );
    const parentCategory = Category(
      id: 'cat-food',
      name: 'Food',
      createdAt: 100,
      updatedAt: 100,
    );
    const childCategory = Category(
      id: 'cat-coffee',
      name: 'Coffee',
      parentID: 'cat-food',
      createdAt: 100,
      updatedAt: 100,
    );
    const parentExpense = FinancialEvent(
      id: 'evt-lunch',
      type: EventType.expense,
      amountRp: 50000,
      occurredAt: 1704110400000,
      title: 'Lunch',
      fromAssetID: 'acc-main',
      categoryID: 'cat-food',
      createdAt: 100,
      updatedAt: 100,
    );
    const childExpense = FinancialEvent(
      id: 'evt-latte',
      type: EventType.expense,
      amountRp: 35000,
      occurredAt: 1704196800000,
      title: 'Latte',
      fromAssetID: 'acc-main',
      categoryID: 'cat-coffee',
      createdAt: 100,
      updatedAt: 100,
    );

    await viewModel.saveAsset(account);
    await viewModel.saveCategory(parentCategory);
    await viewModel.saveCategory(childCategory);
    await viewModel.saveEvent(parentExpense);
    await viewModel.saveEvent(childExpense);
    await pumpEventQueue();

    final impact = viewModel.inspectCategoryDeleteImpact('cat-food');
    expect(impact.directSubcategoryCount, 1);
    expect(impact.totalDescendantCount, 1);
    expect(impact.directEventCount, 1);
    expect(impact.subtreeEventCount, 2);

    expect(
      await viewModel.deleteCategory('cat-food', deleteSubcategories: false),
      isA<Ok<void>>(),
    );
    await pumpEventQueue();

    expect(viewModel.ledger.categoriesByID.containsKey('cat-food'), isFalse);
    expect(viewModel.ledger.deletedCategories.map((item) => item.id), ['cat-food']);
    expect(viewModel.ledger.categoriesByID['cat-coffee']?.parentID, isNull);
    expect(viewModel.categoryPathLabel('cat-food'), 'Food');
    expect(viewModel.categoryPathLabel('cat-coffee'), 'Coffee');

    final report = PeriodFlowReportBuilder.build(
      viewModel.ledger,
      DateRange.month(2024, 1),
    );
    expect(report.totalOutflowsRp, 85000);
    expect(report.outflowSlices.length, 2);
    expect(
      report.outflowSlices.map((slice) => slice.name).toSet(),
      {'Food', 'Coffee'},
    );
  });

  test('deleteCategory cascade deletes subtree while keeping report drill hierarchy',
      () async {
    final dependencies = AppDependencies.inMemory();
    addTearDown(dependencies.dispose);

    var currentTick = 3000;
    final viewModel = LedgerViewModel(
      ledgerRepository: dependencies.ledgerRepository,
      clockMilliseconds: () => currentTick++,
    );
    addTearDown(viewModel.dispose);
    await pumpEventQueue();

    const account = Asset(
      id: 'acc-main',
      name: 'BCA',
      type: AssetType.account,
      initialBalanceRp: 500000,
      createdAt: 100,
      updatedAt: 100,
    );
    const parentCategory = Category(
      id: 'cat-food',
      name: 'Food',
      createdAt: 100,
      updatedAt: 100,
    );
    const childCategory = Category(
      id: 'cat-coffee',
      name: 'Coffee',
      parentID: 'cat-food',
      createdAt: 100,
      updatedAt: 100,
    );
    const childExpense = FinancialEvent(
      id: 'evt-latte',
      type: EventType.expense,
      amountRp: 35000,
      occurredAt: 1704196800000,
      title: 'Latte',
      fromAssetID: 'acc-main',
      categoryID: 'cat-coffee',
      createdAt: 100,
      updatedAt: 100,
    );

    await viewModel.saveAsset(account);
    await viewModel.saveCategory(parentCategory);
    await viewModel.saveCategory(childCategory);
    await viewModel.saveEvent(childExpense);
    await pumpEventQueue();

    expect(
      await viewModel.deleteCategory('cat-food', deleteSubcategories: true),
      isA<Ok<void>>(),
    );
    await pumpEventQueue();

    expect(viewModel.ledger.categories, isEmpty);
    expect(
      viewModel.ledger.deletedCategories.map((item) => item.id).toSet(),
      {'cat-food', 'cat-coffee'},
    );
    expect(viewModel.categoryPathLabel('cat-coffee'), 'Food → Coffee');

    final monthRange = DateRange.month(2024, 1);
    final rootReport = PeriodFlowReportBuilder.build(
      viewModel.ledger,
      monthRange,
    );
    expect(rootReport.totalOutflowsRp, 35000);
    expect(rootReport.outflowSlices.single.name, 'Food');
    expect(rootReport.outflowSlices.single.hasChildren, isTrue);

    final drilledReport = PeriodFlowReportBuilder.build(
      viewModel.ledger,
      monthRange,
      drillOutflowCategoryID: 'cat-food',
    );
    expect(drilledReport.outflowSlices.single.name, 'Coffee');
    expect(drilledReport.outflowSlices.single.amountRp, 35000);
  });

  test('saveAssetWithBalanceUpdate emits appreciation/depreciation/adjustment events or applies direct correction',
      () async {
    final dependencies = AppDependencies.inMemory();
    addTearDown(dependencies.dispose);

    var currentTick = 4000;
    final viewModel = LedgerViewModel(
      ledgerRepository: dependencies.ledgerRepository,
      clockMilliseconds: () => currentTick++,
    );
    addTearDown(viewModel.dispose);
    await pumpEventQueue();

    const stocksAsset = Asset(
      id: 'inv-stocks',
      name: 'Stocks',
      type: AssetType.investment,
      initialBalanceRp: 20000000,
      createdAt: 100,
      updatedAt: 100,
    );
    const cashAsset = Asset(
      id: 'acc-cash',
      name: 'Cash',
      type: AssetType.account,
      initialBalanceRp: 500000,
      createdAt: 100,
      updatedAt: 100,
    );

    expect(await viewModel.saveAsset(stocksAsset), isA<Ok<Asset>>());
    expect(await viewModel.saveAsset(cashAsset), isA<Ok<Asset>>());
    await pumpEventQueue();

    // 1. Investment 20M -> 19M emits asset_depreciation (1M) without mutating initialBalanceRp.
    expect(
      await viewModel.saveAssetWithBalanceUpdate(
        existingAsset: stocksAsset,
        updatedAsset: stocksAsset.copyWith(updatedAt: 200),
        targetBalanceRp: 19000000,
        updateMode: AssetBalanceUpdateMode.valuationEvent,
      ),
      isA<Ok<Asset>>(),
    );
    await pumpEventQueue();

    expect(viewModel.snapshot.assetBalancesRp['inv-stocks'], 19000000);
    expect(viewModel.ledger.assetsByID['inv-stocks']!.initialBalanceRp, 20000000);
    expect(viewModel.ledger.events.length, 1);
    expect(viewModel.ledger.events.single.type, EventType.assetDepreciation);
    expect(viewModel.ledger.events.single.amountRp, 1000000);
    expect(viewModel.ledger.events.single.fromAssetID, 'inv-stocks');
    expect(viewModel.ledger.events.single.toAssetID, isNull);

    // 2. Investment 19M -> 22M emits asset_appreciation (3M).
    final updatedStocks = viewModel.ledger.assetsByID['inv-stocks']!;
    expect(
      await viewModel.saveAssetWithBalanceUpdate(
        existingAsset: updatedStocks,
        updatedAsset: updatedStocks.copyWith(updatedAt: 300),
        targetBalanceRp: 22000000,
        updateMode: AssetBalanceUpdateMode.valuationEvent,
      ),
      isA<Ok<Asset>>(),
    );
    await pumpEventQueue();

    expect(viewModel.snapshot.assetBalancesRp['inv-stocks'], 22000000);
    expect(viewModel.ledger.events.length, 2);
    expect(
      viewModel.ledger.events.first.type,
      EventType.assetAppreciation,
    );
    expect(viewModel.ledger.events.first.amountRp, 3000000);
    expect(viewModel.ledger.events.first.toAssetID, 'inv-stocks');

    // 3. Unchanged balance with rename emits no new event.
    final currentStocks = viewModel.ledger.assetsByID['inv-stocks']!;
    expect(
      await viewModel.saveAssetWithBalanceUpdate(
        existingAsset: currentStocks,
        updatedAsset: currentStocks.copyWith(name: 'US & ID Stocks', updatedAt: 400),
        targetBalanceRp: 22000000,
        updateMode: AssetBalanceUpdateMode.valuationEvent,
      ),
      isA<Ok<Asset>>(),
    );
    await pumpEventQueue();
    expect(viewModel.ledger.assetsByID['inv-stocks']!.name, 'US & ID Stocks');
    expect(viewModel.ledger.events.length, 2);

    // 4. Account balance edit with adjustmentEvent emits adjustment event.
    expect(
      await viewModel.saveAssetWithBalanceUpdate(
        existingAsset: cashAsset,
        updatedAsset: cashAsset.copyWith(updatedAt: 500),
        targetBalanceRp: 450000,
        updateMode: AssetBalanceUpdateMode.adjustmentEvent,
      ),
      isA<Ok<Asset>>(),
    );
    await pumpEventQueue();
    expect(viewModel.snapshot.assetBalancesRp['acc-cash'], 450000);
    expect(viewModel.ledger.events.length, 3);
    expect(viewModel.ledger.events.first.type, EventType.adjustment);
    expect(viewModel.ledger.events.first.amountRp, 50000);
    expect(viewModel.ledger.events.first.fromAssetID, 'acc-cash');

    // 5. Direct correction updates initialBalanceRp without emitting any new event.
    final currentCash = viewModel.ledger.assetsByID['acc-cash']!;
    expect(
      await viewModel.saveAssetWithBalanceUpdate(
        existingAsset: currentCash,
        updatedAsset: currentCash.copyWith(updatedAt: 600),
        targetBalanceRp: 600000,
        updateMode: AssetBalanceUpdateMode.directCorrection,
      ),
      isA<Ok<Asset>>(),
    );
    await pumpEventQueue();
    expect(viewModel.snapshot.assetBalancesRp['acc-cash'], 600000);
    expect(viewModel.ledger.assetsByID['acc-cash']!.initialBalanceRp, 650000);
    expect(viewModel.ledger.events.length, 3);
  });

  test('saveReimbursementWithTip splits overpayment into reimbursement and income atomically',
      () async {
    final dependencies = AppDependencies.inMemory();
    addTearDown(dependencies.dispose);

    var currentTick = 4000;
    final viewModel = LedgerViewModel(
      ledgerRepository: dependencies.ledgerRepository,
      clockMilliseconds: () => currentTick++,
    );
    addTearDown(viewModel.dispose);
    await pumpEventQueue();

    const cashAsset = Asset(
      id: 'acc-cash',
      name: 'Cash',
      type: AssetType.account,
      initialBalanceRp: 500000,
      createdAt: 100,
      updatedAt: 100,
    );
    const bcaAsset = Asset(
      id: 'acc-bca',
      name: 'BCA',
      type: AssetType.account,
      initialBalanceRp: 1000000,
      createdAt: 100,
      updatedAt: 100,
    );
    const dinnerReceivable = Obligation(
      id: 'ob-dinner',
      name: 'Friend Dinner Split',
      direction: ObligationDirection.owedToMe,
      createdAt: 100,
      updatedAt: 100,
    );
    const tipCategory = Category(
      id: 'cat-tip',
      name: 'Bonus & Tips',
      createdAt: 100,
      updatedAt: 100,
    );
    const temporaryAdvance = FinancialEvent(
      id: 'evt-advance',
      type: EventType.temporaryExpense,
      amountRp: 50000,
      occurredAt: 5000,
      title: 'Covered dinner',
      fromAssetID: 'acc-cash',
      obligationID: 'ob-dinner',
      createdAt: 100,
      updatedAt: 100,
    );

    await viewModel.saveAsset(cashAsset);
    await viewModel.saveAsset(bcaAsset);
    await viewModel.saveObligation(dinnerReceivable);
    await viewModel.saveCategory(tipCategory);
    await viewModel.saveEvent(temporaryAdvance);
    await pumpEventQueue();

    expect(viewModel.remainingObligationRp('ob-dinner'), 50000);
    expect(viewModel.snapshot.currentNetWorthRp, 1500000);

    // Rejecting missing tip category must leave database untouched (no partial reimbursement).
    const invalidDraft = FinancialEvent(
      id: 'evt-reimburse-fail',
      type: EventType.reimbursement,
      amountRp: 55000,
      occurredAt: 6000,
      title: 'Dinner payback',
      toAssetID: 'acc-bca',
      obligationID: 'ob-dinner',
      createdAt: 200,
      updatedAt: 200,
    );
    expect(
      await viewModel.saveReimbursementWithTip(
        reimbursementDraft: invalidDraft,
        tipCategoryID: null,
      ),
      isA<Err<FinancialEvent>>(),
    );
    await pumpEventQueue();
    expect(viewModel.ledger.events.length, 1);
    expect(viewModel.remainingObligationRp('ob-dinner'), 50000);

    // Overpayment splits cleanly into 50k reimbursement + 5k income to BCA.
    const validOverpaymentDraft = FinancialEvent(
      id: 'evt-reimburse-ok',
      type: EventType.reimbursement,
      amountRp: 55000,
      occurredAt: 7000,
      title: 'Dinner payback',
      toAssetID: 'acc-bca',
      obligationID: 'ob-dinner',
      createdAt: 300,
      updatedAt: 300,
    );
    expect(
      await viewModel.saveReimbursementWithTip(
        reimbursementDraft: validOverpaymentDraft,
        tipCategoryID: 'cat-tip',
        initialJournalContent: 'Paid via transfer with tip',
      ),
      isA<Ok<FinancialEvent>>(),
    );
    await pumpEventQueue();

    expect(viewModel.snapshot.assetBalancesRp['acc-cash'], 450000);
    expect(viewModel.snapshot.assetBalancesRp['acc-bca'], 1055000);
    expect(viewModel.remainingObligationRp('ob-dinner'), 0);
    expect(viewModel.snapshot.currentNetWorthRp, 1505000);
    expect(viewModel.ledger.events.length, 3);

    final reimbursementEvent = viewModel.ledger.eventsByID['evt-reimburse-ok']!;
    expect(reimbursementEvent.type, EventType.reimbursement);
    expect(reimbursementEvent.amountRp, 50000);
    expect(reimbursementEvent.toAssetID, 'acc-bca');
    expect(reimbursementEvent.obligationID, 'ob-dinner');
    expect(viewModel.entriesForEvent('evt-reimburse-ok').length, 1);

    final tipEvents = viewModel.ledger.events
        .where((event) => event.type == EventType.income)
        .toList();
    expect(tipEvents.length, 1);
    expect(tipEvents.single.amountRp, 5000);
    expect(tipEvents.single.title, 'Dinner payback (Tip)');
    expect(tipEvents.single.categoryID, 'cat-tip');
    expect(tipEvents.single.toAssetID, 'acc-bca');
    expect(tipEvents.single.obligationID, isNull);

    // Partial or exact reimbursement emits only one reimbursement event and no income event.
    const secondReceivable = Obligation(
      id: 'ob-taxi',
      name: 'Taxi Split',
      direction: ObligationDirection.owedToMe,
      createdAt: 400,
      updatedAt: 400,
    );
    const taxiAdvance = FinancialEvent(
      id: 'evt-taxi-advance',
      type: EventType.temporaryExpense,
      amountRp: 40000,
      occurredAt: 8000,
      fromAssetID: 'acc-cash',
      obligationID: 'ob-taxi',
      createdAt: 400,
      updatedAt: 400,
    );
    await viewModel.saveObligation(secondReceivable);
    await viewModel.saveEvent(taxiAdvance);
    await pumpEventQueue();

    const partialReimbursement = FinancialEvent(
      id: 'evt-taxi-partial',
      type: EventType.reimbursement,
      amountRp: 25000,
      occurredAt: 9000,
      toAssetID: 'acc-bca',
      obligationID: 'ob-taxi',
      createdAt: 500,
      updatedAt: 500,
    );
    expect(
      await viewModel.saveReimbursementWithTip(
        reimbursementDraft: partialReimbursement,
        tipCategoryID: 'cat-tip',
      ),
      isA<Ok<FinancialEvent>>(),
    );
    await pumpEventQueue();

    expect(viewModel.remainingObligationRp('ob-taxi'), 15000);
    expect(viewModel.ledger.events.where((event) => event.type == EventType.income).length, 1);
    expect(viewModel.ledger.eventsByID['evt-taxi-partial']?.amountRp, 25000);
  });
}
