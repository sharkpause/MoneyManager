import 'package:drift/drift.dart';
import 'package:rxdart/rxdart.dart';

import '../../core/result/result.dart';
import '../../domain/entities/asset.dart';
import '../../domain/entities/budget.dart';
import '../../domain/entities/category.dart';
import '../../domain/entities/financial_event.dart';
import '../../domain/entities/journal_entry.dart';
import '../../domain/entities/ledger_data.dart';
import '../../domain/entities/obligation.dart';
import '../../domain/repositories/ledger_repository.dart';
import '../../domain/validators/category_validator.dart';
import '../../domain/validators/event_validator.dart';
import '../database/app_database.dart';

class DriftLedgerRepository implements LedgerRepository {
  DriftLedgerRepository(this.database);

  final AppDatabase database;
  Stream<LedgerData>? sharedLedgerStream;

  @override
  Future<LedgerData> getLedgerData() async {
    final results = await Future.wait([
      (database.select(database.categories)
            ..orderBy([
              (table) => OrderingTerm.asc(table.sortOrder),
              (table) => OrderingTerm.asc(table.name),
            ]))
          .get(),
      (database.select(database.assets)
            ..where((table) => table.deletedAt.isNull())
            ..orderBy([
              (table) => OrderingTerm.asc(table.sortOrder),
              (table) => OrderingTerm.asc(table.name),
            ]))
          .get(),
      (database.select(database.obligations)
            ..where((table) => table.deletedAt.isNull())
            ..orderBy([(table) => OrderingTerm.asc(table.createdAt)]))
          .get(),
      (database.select(database.events)
            ..where((table) => table.deletedAt.isNull())
            ..orderBy([
              (table) => OrderingTerm.desc(table.occurredAt),
              (table) => OrderingTerm.desc(table.createdAt),
            ]))
          .get(),
      (database.select(database.journalEntries)
            ..where((table) => table.deletedAt.isNull())
            ..orderBy([(table) => OrderingTerm.desc(table.occurredAt)]))
          .get(),
      (database.select(database.budgets)
            ..where((table) => table.deletedAt.isNull())
            ..orderBy([
              (table) => OrderingTerm.asc(table.sortOrder),
              (table) => OrderingTerm.asc(table.name),
            ]))
          .get(),
    ]);

    final allCategoryRows = results[0] as List<CategoryRow>;
    final activeCategories = <Category>[];
    final deletedCategories = <Category>[];
    for (final row in allCategoryRows) {
      final mapped = mapCategoryRow(row);
      if (row.deletedAt == null) {
        activeCategories.add(mapped);
      } else {
        deletedCategories.add(mapped);
      }
    }

    return LedgerData(
      categories: activeCategories,
      deletedCategories: deletedCategories,
      assets: (results[1] as List<AssetRow>).map(mapAssetRow).toList(),
      obligations:
          (results[2] as List<ObligationRow>).map(mapObligationRow).toList(),
      events: (results[3] as List<EventRow>).map(mapEventRow).toList(),
      journalEntries: (results[4] as List<JournalEntryRow>)
          .map(mapJournalEntryRow)
          .toList(),
      budgets: (results[5] as List<BudgetRow>).map(mapBudgetRow).toList(),
    );
  }

  @override
  Stream<LedgerData> watchLedgerData() {
    return sharedLedgerStream ??= database
        .customSelect(
          'SELECT 1',
          readsFrom: {
            database.categories,
            database.assets,
            database.obligations,
            database.events,
            database.journalEntries,
            database.budgets,
          },
        )
        .watch()
        .switchMap((rows) => Stream.fromFuture(getLedgerData()))
        .doOnCancel(clearSharedLedgerStream)
        .shareReplay(maxSize: 1);
  }

  void clearSharedLedgerStream() {
    sharedLedgerStream = null;
  }

  @override
  Future<Result<Category>> saveCategory(Category category) async {
    final ledger = await getLedgerData();
    final validation = CategoryValidator.validate(category, ledger);
    if (validation is Err<void>) {
      return Err(validation.message, validation.cause);
    }

    try {
      await database.into(database.categories).insertOnConflictUpdate(
            CategoriesCompanion(
              id: Value(category.id),
              name: Value(category.name.trim()),
              parentID: Value(category.parentID),
              icon: Value(category.icon),
              color: Value(category.color),
              sortOrder: Value(category.sortOrder),
              isArchived: Value(category.isArchived),
              createdAt: Value(category.createdAt),
              updatedAt: Value(category.updatedAt),
              deletedAt: Value(category.deletedAt),
            ),
          );
      return Ok(category.copyWith(name: category.name.trim()));
    } catch (error) {
      return Err('Failed to save category.', error);
    }
  }

  @override
  Future<Result<void>> softDeleteCategory(
    String id, {
    bool deleteSubcategories = false,
    int? deletedAtMilliseconds,
  }) async {
    try {
      return await database.transaction(() async {
        final targetRow = await (database.select(database.categories)
              ..where(
                (table) => table.id.equals(id) & table.deletedAt.isNull(),
              ))
            .getSingleOrNull();
        if (targetRow == null) {
          return const Err('Category was not found.');
        }

        final timestamp =
            deletedAtMilliseconds ?? DateTime.now().millisecondsSinceEpoch;

        if (deleteSubcategories) {
          final activeRows = await (database.select(database.categories)
                ..where((table) => table.deletedAt.isNull()))
              .get();
          final childrenByParent = <String, List<String>>{};
          for (final row in activeRows) {
            final parentID = row.parentID;
            if (parentID != null) {
              childrenByParent.putIfAbsent(parentID, () => []).add(row.id);
            }
          }

          final categoryIDsToDelete = <String>{id};
          final traversalQueue = <String>[id];
          while (traversalQueue.isNotEmpty) {
            final currentID = traversalQueue.removeLast();
            final childIDs = childrenByParent[currentID];
            if (childIDs == null) continue;
            for (final childID in childIDs) {
              if (categoryIDsToDelete.add(childID)) {
                traversalQueue.add(childID);
              }
            }
          }

          // Preserve parentID on descendants so historical report rollups keep their hierarchy.
          await (database.update(database.categories)
                ..where((table) => table.id.isIn(categoryIDsToDelete)))
              .write(
            CategoriesCompanion(
              deletedAt: Value(timestamp),
              updatedAt: Value(timestamp),
            ),
          );
        } else {
          await (database.update(database.categories)
                ..where(
                  (table) =>
                      table.parentID.equals(id) & table.deletedAt.isNull(),
                ))
              .write(
            CategoriesCompanion(
              parentID: Value(targetRow.parentID),
              updatedAt: Value(timestamp),
            ),
          );
          await (database.update(database.categories)
                ..where((table) => table.id.equals(id)))
              .write(
            CategoriesCompanion(
              deletedAt: Value(timestamp),
              updatedAt: Value(timestamp),
            ),
          );
        }

        return const Ok(null);
      });
    } catch (error) {
      return Err('Failed to delete category.', error);
    }
  }

  @override
  Future<Result<Asset>> saveAsset(Asset asset) async {
    if (asset.name.trim().isEmpty) {
      return const Err('Asset name cannot be empty.');
    }
    try {
      await database.into(database.assets).insertOnConflictUpdate(
            AssetsCompanion(
              id: Value(asset.id),
              name: Value(asset.name.trim()),
              type: Value(asset.type.databaseValue),
              categoryID: Value(asset.categoryID),
              initialBalanceRp: Value(asset.initialBalanceRp),
              sortOrder: Value(asset.sortOrder),
              isArchived: Value(asset.isArchived),
              createdAt: Value(asset.createdAt),
              updatedAt: Value(asset.updatedAt),
              deletedAt: Value(asset.deletedAt),
            ),
          );
      return Ok(asset.copyWith(name: asset.name.trim()));
    } catch (error) {
      return Err('Failed to save asset.', error);
    }
  }

  @override
  Future<Result<Obligation>> saveObligation(Obligation obligation) async {
    if (obligation.name.trim().isEmpty) {
      return const Err('Obligation name cannot be empty.');
    }
    try {
      await database.into(database.obligations).insertOnConflictUpdate(
            ObligationsCompanion(
              id: Value(obligation.id),
              name: Value(obligation.name.trim()),
              direction: Value(obligation.direction.databaseValue),
              counterparty: Value(obligation.counterparty),
              categoryID: Value(obligation.categoryID),
              initialAmountRp: Value(obligation.initialAmountRp),
              isClosed: Value(obligation.isClosed),
              createdAt: Value(obligation.createdAt),
              updatedAt: Value(obligation.updatedAt),
              deletedAt: Value(obligation.deletedAt),
            ),
          );
      return Ok(obligation.copyWith(name: obligation.name.trim()));
    } catch (error) {
      return Err('Failed to save obligation.', error);
    }
  }

  @override
  Future<Result<FinancialEvent>> saveEvent(FinancialEvent event) async {
    final ledger = await getLedgerData();
    final validation = EventValidator.validate(event, ledger);
    if (validation is Err<void>) {
      return Err(validation.message, validation.cause);
    }

    try {
      await database.into(database.events).insertOnConflictUpdate(
            EventsCompanion(
              id: Value(event.id),
              type: Value(event.type.databaseValue),
              amountRp: Value(event.amountRp),
              occurredAt: Value(event.occurredAt),
              title: Value(event.title),
              fromAssetID: Value(event.fromAssetID),
              toAssetID: Value(event.toAssetID),
              obligationID: Value(event.obligationID),
              categoryID: Value(event.categoryID),
              relatedEventID: Value(event.relatedEventID),
              createdAt: Value(event.createdAt),
              updatedAt: Value(event.updatedAt),
              deletedAt: Value(event.deletedAt),
            ),
          );
      return Ok(event);
    } catch (error) {
      return Err('Failed to save event.', error);
    }
  }

  @override
  Future<Result<void>> softDeleteEvent(
    String id, {
    int? deletedAtMilliseconds,
  }) async {
    return softDeleteRow(
      table: database.events,
      matchID: (table) => table.id.equals(id),
      buildCompanion: (timestampMilliseconds) => EventsCompanion(
        deletedAt: Value(timestampMilliseconds),
        updatedAt: Value(timestampMilliseconds),
      ),
      deletedAtMilliseconds: deletedAtMilliseconds,
      entityName: 'event',
    );
  }

  @override
  Future<Result<JournalEntry>> saveJournalEntry(JournalEntry entry) async {
    if (entry.content.trim().isEmpty) {
      return const Err('Journal entry content cannot be empty.');
    }
    try {
      await database.into(database.journalEntries).insertOnConflictUpdate(
            JournalEntriesCompanion(
              id: Value(entry.id),
              content: Value(entry.content),
              occurredAt: Value(entry.occurredAt),
              eventID: Value(entry.eventID),
              assetID: Value(entry.assetID),
              obligationID: Value(entry.obligationID),
              createdAt: Value(entry.createdAt),
              updatedAt: Value(entry.updatedAt),
              deletedAt: Value(entry.deletedAt),
            ),
          );
      return Ok(entry);
    } catch (error) {
      return Err('Failed to save journal entry.', error);
    }
  }

  @override
  Future<Result<void>> softDeleteJournalEntry(
    String id, {
    int? deletedAtMilliseconds,
  }) async {
    return softDeleteRow(
      table: database.journalEntries,
      matchID: (table) => table.id.equals(id),
      buildCompanion: (timestampMilliseconds) => JournalEntriesCompanion(
        deletedAt: Value(timestampMilliseconds),
        updatedAt: Value(timestampMilliseconds),
      ),
      deletedAtMilliseconds: deletedAtMilliseconds,
      entityName: 'journal entry',
    );
  }

  @override
  Future<Result<Budget>> saveBudget(Budget budget) async {
    final trimmedName = budget.name.trim();
    if (trimmedName.isEmpty) {
      return const Err('Budget name cannot be empty.');
    }
    if (budget.monthlyLimitRp <= 0) {
      return const Err('Monthly allocation must be strictly greater than zero.');
    }
    final categoryID = budget.categoryID;
    if (categoryID != null) {
      final ledger = await getLedgerData();
      if (!ledger.categoriesByID.containsKey(categoryID)) {
        return Err('Category "$categoryID" does not exist.');
      }
    }

    try {
      await database.into(database.budgets).insertOnConflictUpdate(
            BudgetsCompanion(
              id: Value(budget.id),
              name: Value(trimmedName),
              categoryID: Value(categoryID),
              monthlyLimitRp: Value(budget.monthlyLimitRp),
              sortOrder: Value(budget.sortOrder),
              createdAt: Value(budget.createdAt),
              updatedAt: Value(budget.updatedAt),
              deletedAt: Value(budget.deletedAt),
            ),
          );
      return Ok(budget.copyWith(name: trimmedName));
    } catch (error) {
      return Err('Failed to save budget.', error);
    }
  }

  @override
  Future<Result<void>> softDeleteBudget(
    String id, {
    int? deletedAtMilliseconds,
  }) async {
    return softDeleteRow(
      table: database.budgets,
      matchID: (table) => table.id.equals(id),
      buildCompanion: (timestampMilliseconds) => BudgetsCompanion(
        deletedAt: Value(timestampMilliseconds),
        updatedAt: Value(timestampMilliseconds),
      ),
      deletedAtMilliseconds: deletedAtMilliseconds,
      entityName: 'budget',
    );
  }

  @override
  Future<String?> getLocalMeta(String key) async {
    final row = await (database.select(database.localSyncMeta)
          ..where((table) => table.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }

  @override
  Future<void> setLocalMeta(String key, String value) async {
    await database.into(database.localSyncMeta).insertOnConflictUpdate(
          LocalSyncMetaCompanion(
            key: Value(key),
            value: Value(value),
          ),
        );
  }

  @override
  Future<void> deleteLocalMeta(String key) async {
    await (database.delete(database.localSyncMeta)
          ..where((table) => table.key.equals(key)))
        .go();
  }

  Future<Result<void>> softDeleteRow<T extends Table, D>({
    required TableInfo<T, D> table,
    required Expression<bool> Function(T) matchID,
    required Insertable<D> Function(int timestampMilliseconds) buildCompanion,
    required int? deletedAtMilliseconds,
    required String entityName,
  }) async {
    final timestampMilliseconds =
        deletedAtMilliseconds ?? DateTime.now().millisecondsSinceEpoch;
    try {
      await (database.update(table)..where(matchID))
          .write(buildCompanion(timestampMilliseconds));
      return const Ok(null);
    } catch (error) {
      return Err('Failed to delete $entityName.', error);
    }
  }

  static Category mapCategoryRow(CategoryRow row) => Category(
        id: row.id,
        name: row.name,
        parentID: row.parentID,
        icon: row.icon,
        color: row.color,
        sortOrder: row.sortOrder,
        isArchived: row.isArchived,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        deletedAt: row.deletedAt,
      );

  static Asset mapAssetRow(AssetRow row) => Asset(
        id: row.id,
        name: row.name,
        type: AssetType.fromDatabaseValue(row.type),
        categoryID: row.categoryID,
        initialBalanceRp: row.initialBalanceRp,
        sortOrder: row.sortOrder,
        isArchived: row.isArchived,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        deletedAt: row.deletedAt,
      );

  static Obligation mapObligationRow(ObligationRow row) => Obligation(
        id: row.id,
        name: row.name,
        direction: ObligationDirection.fromDatabaseValue(row.direction),
        counterparty: row.counterparty,
        categoryID: row.categoryID,
        initialAmountRp: row.initialAmountRp,
        isClosed: row.isClosed,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        deletedAt: row.deletedAt,
      );

  static FinancialEvent mapEventRow(EventRow row) => FinancialEvent(
        id: row.id,
        type: EventType.fromDatabaseValue(row.type),
        amountRp: row.amountRp,
        occurredAt: row.occurredAt,
        title: row.title,
        fromAssetID: row.fromAssetID,
        toAssetID: row.toAssetID,
        obligationID: row.obligationID,
        categoryID: row.categoryID,
        relatedEventID: row.relatedEventID,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        deletedAt: row.deletedAt,
      );

  static JournalEntry mapJournalEntryRow(JournalEntryRow row) => JournalEntry(
        id: row.id,
        content: row.content,
        occurredAt: row.occurredAt,
        eventID: row.eventID,
        assetID: row.assetID,
        obligationID: row.obligationID,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        deletedAt: row.deletedAt,
      );

  static Budget mapBudgetRow(BudgetRow row) => Budget(
        id: row.id,
        name: row.name,
        categoryID: row.categoryID,
        monthlyLimitRp: row.monthlyLimitRp,
        sortOrder: row.sortOrder,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        deletedAt: row.deletedAt,
      );
}
