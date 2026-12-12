import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/result/result.dart';
import 'package:money_manager/data/database/app_database.dart';
import 'package:money_manager/data/repositories/drift_ledger_repository.dart';
import 'package:money_manager/data/sync/database_merger.dart';
import 'package:money_manager/domain/entities/asset.dart';
import 'package:money_manager/domain/entities/budget.dart';
import 'package:money_manager/domain/entities/category.dart';
import 'package:money_manager/domain/entities/financial_event.dart';
import 'package:money_manager/domain/entities/journal_entry.dart';
import 'package:money_manager/domain/entities/ledger_data.dart';
import 'package:money_manager/domain/entities/obligation.dart';
import 'package:path/path.dart' as path;

void main() {
  late AppDatabase database;
  late DriftLedgerRepository repository;

  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    repository = DriftLedgerRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('CRUD, soft-delete, local_sync_meta, and watchLedgerData reactivity',
      () async {
    final emissions = <LedgerData>[];
    final subscription = repository.watchLedgerData().listen(emissions.add);
    await pumpEventQueue();

    expect(emissions.length, 1);
    expect(emissions.first.events, isEmpty);

    const foodCategory = Category(
      id: 'cat-food',
      name: 'Food',
      createdAt: 10,
      updatedAt: 10,
    );
    const bcaAccount = Asset(
      id: 'acc-bca',
      name: 'BCA',
      type: AssetType.account,
      initialBalanceRp: 1000000,
      createdAt: 10,
      updatedAt: 10,
    );
    const friendObligation = Obligation(
      id: 'ob-1',
      name: 'Friend Split',
      direction: ObligationDirection.owedToMe,
      createdAt: 10,
      updatedAt: 10,
    );

    expect(
      await repository.saveCategory(foodCategory),
      isA<Ok<Category>>(),
    );
    expect(await repository.saveAsset(bcaAccount), isA<Ok<Asset>>());
    expect(
      await repository.saveObligation(friendObligation),
      isA<Ok<Obligation>>(),
    );

    const lunchEvent = FinancialEvent(
      id: 'evt-1',
      type: EventType.expense,
      amountRp: 50000,
      occurredAt: 100,
      title: 'Lunch',
      fromAssetID: 'acc-bca',
      categoryID: 'cat-food',
      createdAt: 10,
      updatedAt: 10,
    );
    expect(
      await repository.saveEvent(lunchEvent),
      isA<Ok<FinancialEvent>>(),
    );

    const journalNote = JournalEntry(
      id: 'note-1',
      content: 'Used loyalty coins too.',
      occurredAt: 100,
      eventID: 'evt-1',
      createdAt: 10,
      updatedAt: 10,
    );
    expect(
      await repository.saveJournalEntry(journalNote),
      isA<Ok<JournalEntry>>(),
    );

    const enjoymentBudget = Budget(
      id: 'bgt-enjoy',
      name: 'Enjoyments',
      categoryID: 'cat-food',
      monthlyLimitRp: 400000,
      createdAt: 10,
      updatedAt: 10,
    );
    expect(await repository.saveBudget(enjoymentBudget), isA<Ok<Budget>>());

    await pumpEventQueue();
    expect(emissions.last.categories.length, 1);
    expect(emissions.last.assets.length, 1);
    expect(emissions.last.obligations.length, 1);
    expect(emissions.last.events.length, 1);
    expect(emissions.last.journalEntries.length, 1);
    expect(emissions.last.budgets.length, 1);

    expect(
      await repository.softDeleteBudget(
        enjoymentBudget.id,
        deletedAtMilliseconds: 150,
      ),
      isA<Ok<void>>(),
    );
    await pumpEventQueue();
    expect(emissions.last.budgets, isEmpty);

    expect(
      await repository.softDeleteEvent(
        lunchEvent.id,
        deletedAtMilliseconds: 200,
      ),
      isA<Ok<void>>(),
    );
    await pumpEventQueue();
    expect(emissions.last.events, isEmpty);

    await repository.setLocalMeta('device_id', 'linux-main');
    expect(await repository.getLocalMeta('device_id'), 'linux-main');
    await repository.deleteLocalMeta('device_id');
    expect(await repository.getLocalMeta('device_id'), isNull);

    await subscription.cancel();
  });

  test('VACUUM INTO snapshot export and FK-ordered UUID LWW merge', () async {
    final tempDirectory = await Directory.systemTemp.createTemp('mm_merge_test_');
    addTearDown(() async {
      if (tempDirectory.existsSync()) {
        await tempDirectory.delete(recursive: true);
      }
    });

    final phoneDatabase = AppDatabase(NativeDatabase.memory());
    final phoneRepository = DriftLedgerRepository(phoneDatabase);
    addTearDown(() async => phoneDatabase.close());

    const rootCategory = Category(
      id: 'cat-root',
      name: 'Food',
      createdAt: 10,
      updatedAt: 10,
    );
    const childCategory = Category(
      id: 'cat-child',
      name: 'Coffee',
      parentID: 'cat-root',
      createdAt: 10,
      updatedAt: 50,
    );
    const cashAccount = Asset(
      id: 'acc-cash',
      name: 'Cash',
      type: AssetType.account,
      initialBalanceRp: 500000,
      createdAt: 10,
      updatedAt: 10,
    );
    const expenseEvent = FinancialEvent(
      id: 'evt-exp',
      type: EventType.expense,
      amountRp: 100000,
      occurredAt: 100,
      title: 'Original Expense',
      fromAssetID: 'acc-cash',
      categoryID: 'cat-child',
      createdAt: 10,
      updatedAt: 10,
    );
    const refundEvent = FinancialEvent(
      id: 'evt-ref',
      type: EventType.refund,
      amountRp: 100000,
      occurredAt: 200,
      title: 'Refund',
      toAssetID: 'acc-cash',
      relatedEventID: 'evt-exp',
      createdAt: 20,
      updatedAt: 20,
    );
    const deletedPhoneEvent = FinancialEvent(
      id: 'evt-del',
      type: EventType.expense,
      amountRp: 30000,
      occurredAt: 150,
      title: 'Mistake',
      fromAssetID: 'acc-cash',
      categoryID: 'cat-root',
      createdAt: 10,
      updatedAt: 10,
    );

    await phoneRepository.saveCategory(rootCategory);
    await phoneRepository.saveCategory(childCategory);
    await phoneRepository.saveAsset(cashAccount);
    await phoneRepository.saveEvent(expenseEvent);
    await phoneRepository.saveEvent(refundEvent);
    await phoneRepository.saveEvent(deletedPhoneEvent);
    await phoneRepository.softDeleteEvent(
      deletedPhoneEvent.id,
      deletedAtMilliseconds: 90,
    );
    const phoneBudget = Budget(
      id: 'bgt-coffee',
      name: 'Coffee',
      categoryID: 'cat-child',
      monthlyLimitRp: 350000,
      createdAt: 10,
      updatedAt: 80,
    );
    await phoneRepository.saveBudget(phoneBudget);
    await phoneRepository.setLocalMeta('device_id', 'phone-pixel');

    final snapshotFile = File(
      path.join(tempDirectory.path, 'phone_snapshot.db'),
    );
    await snapshotFile.writeAsString('stale');
    await phoneDatabase.exportSnapshot(snapshotFile);

    await repository.saveCategory(rootCategory);
    await repository.saveCategory(
      childCategory.copyWith(name: 'Old Coffee Name', updatedAt: 15),
    );
    await repository.saveAsset(cashAccount);
    await repository.saveEvent(
      expenseEvent.copyWith(title: () => 'Desktop Newer Title', updatedAt: 999),
    );
    await repository.saveEvent(deletedPhoneEvent);
    await repository.saveBudget(
      phoneBudget.copyWith(monthlyLimitRp: 250000, updatedAt: 20),
    );
    await repository.setLocalMeta('device_id', 'desktop-linux');

    final merger = DatabaseMerger(database);
    final mergeResult = await merger.mergeFromFile(snapshotFile);
    expect(mergeResult, isA<Ok<MergeSummary>>());
    final summary = (mergeResult as Ok<MergeSummary>).value;
    expect(summary.totalRowsApplied, greaterThan(0));
    expect(summary.budgetsMerged, 1);

    final mergedLedger = await repository.getLedgerData();
    expect(mergedLedger.categoriesByID['cat-child']!.name, 'Coffee');
    expect(mergedLedger.budgets.single.monthlyLimitRp, 350000);
    expect(
      mergedLedger.eventsByID['evt-exp']!.title,
      'Desktop Newer Title',
    );
    expect(mergedLedger.eventsByID.containsKey('evt-ref'), isTrue);
    expect(mergedLedger.eventsByID.containsKey('evt-del'), isFalse);
    expect(await repository.getLocalMeta('device_id'), 'desktop-linux');
  });

  test(
      'AppDatabase.resolveConfiguredDatabasePath supports files, directories, and tilde expansion',
      () {
    expect(
      AppDatabase.resolveConfiguredDatabasePath(environment: const {}),
      isNull,
    );
    expect(
      AppDatabase.resolveConfiguredDatabasePath(
        environment: const {'MONEY_MANAGER_DB_PATH': '   '},
      ),
      isNull,
    );
    expect(
      AppDatabase.resolveConfiguredDatabasePath(
        environment: const {
          'HOME': '/home/tester',
          'MONEY_MANAGER_DB_PATH': '~/Finance/MoneyManager',
        },
      ),
      '/home/tester/Finance/MoneyManager/money_manager.sqlite',
    );
    expect(
      AppDatabase.resolveConfiguredDatabasePath(
        environment: const {
          'HOME': '/home/tester',
          'MONEY_MANAGER_DB_PATH': '~/Finance/ledger.db',
        },
      ),
      '/home/tester/Finance/ledger.db',
    );
    expect(
      AppDatabase.resolveConfiguredDatabasePath(
        environment: const {
          'HOME': '/home/tester',
          'MONEY_MANAGER_DB_PATH': '/var/data/personal.sqlite',
        },
      ),
      '/var/data/personal.sqlite',
    );
  });
}
