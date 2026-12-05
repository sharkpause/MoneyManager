import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/di/app_dependencies.dart';
import 'package:money_manager/core/result/result.dart';
import 'package:money_manager/domain/entities/asset.dart';
import 'package:money_manager/domain/entities/category.dart';
import 'package:money_manager/domain/entities/financial_event.dart';
import 'package:money_manager/domain/entities/obligation.dart';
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

    expect(viewModel.flattenedCategoryTree.length, 2);
    expect(viewModel.flattenedCategoryTree[1].depth, 1);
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
}
