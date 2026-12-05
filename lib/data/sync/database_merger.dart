import 'dart:io';

import 'package:drift/drift.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

import '../../core/result/result.dart';
import '../database/app_database.dart';

class MergeSummary {
  const MergeSummary({
    required this.categoriesMerged,
    required this.assetsMerged,
    required this.obligationsMerged,
    required this.eventsMerged,
    required this.journalEntriesMerged,
  });

  final int categoriesMerged;
  final int assetsMerged;
  final int obligationsMerged;
  final int eventsMerged;
  final int journalEntriesMerged;

  int get totalRowsApplied =>
      categoriesMerged +
      assetsMerged +
      obligationsMerged +
      eventsMerged +
      journalEntriesMerged;
}

class DatabaseMerger {
  DatabaseMerger(this.database);

  final AppDatabase database;

  // Device-local sync state and iOS OAuth tokens live in local_sync_meta, so it is intentionally excluded.
  static const requiredTables = [
    'categories',
    'assets',
    'obligations',
    'events',
    'journal_entries',
  ];

  Future<Result<MergeSummary>> mergeFromFile(File incomingFile) async {
    if (!incomingFile.existsSync()) {
      return Err('Incoming database file does not exist: ${incomingFile.path}');
    }

    late final sqlite.Database incomingDatabase;
    try {
      incomingDatabase = sqlite.sqlite3.open(
        incomingFile.path,
        mode: sqlite.OpenMode.readOnly,
      );
    } catch (error) {
      return Err('Unable to open incoming SQLite file.', error);
    }

    try {
      final tableCheck = incomingDatabase.select(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      final existingTables = {
        for (final row in tableCheck) row['name'] as String,
      };
      for (final requiredTable in requiredTables) {
        if (!existingTables.contains(requiredTable)) {
          return Err(
            'Incoming database is missing required table "$requiredTable".',
          );
        }
      }

      // Topological sort ensures self-referencing parents insert before children while FKs are enabled.
      final incomingCategories = sortTopologicallyByParent(
        incomingDatabase.select('SELECT * FROM categories'),
        parentKey: 'parent_id',
      );
      final incomingAssets = incomingDatabase.select('SELECT * FROM assets');
      final incomingObligations =
          incomingDatabase.select('SELECT * FROM obligations');
      final incomingEvents = sortTopologicallyByParent(
        incomingDatabase.select('SELECT * FROM events'),
        parentKey: 'related_event_id',
      );
      final incomingJournalEntries =
          incomingDatabase.select('SELECT * FROM journal_entries');

      late MergeSummary summary;
      await database.transaction(() async {
        final categoriesMergedCount =
            await mergeCategories(incomingCategories);
        final assetsMergedCount = await mergeAssets(incomingAssets);
        final obligationsMergedCount =
            await mergeObligations(incomingObligations);
        final eventsMergedCount = await mergeEvents(incomingEvents);
        final journalEntriesMergedCount =
            await mergeJournalEntries(incomingJournalEntries);

        summary = MergeSummary(
          categoriesMerged: categoriesMergedCount,
          assetsMerged: assetsMergedCount,
          obligationsMerged: obligationsMergedCount,
          eventsMerged: eventsMergedCount,
          journalEntriesMerged: journalEntriesMergedCount,
        );
      });

      return Ok(summary);
    } catch (error) {
      return Err('Failed to merge incoming database.', error);
    } finally {
      incomingDatabase.close();
    }
  }

  Future<int> mergeCategories(List<Map<String, Object?>> rows) async {
    final existingUpdatedAtByID = {
      for (final row in await database.select(database.categories).get())
        row.id: row.updatedAt,
    };
    var mergedCount = 0;
    for (final row in rows) {
      final id = row['id'] as String;
      final incomingUpdatedAt = row['updated_at'] as int;
      final localUpdatedAt = existingUpdatedAtByID[id];
      if (localUpdatedAt != null && incomingUpdatedAt <= localUpdatedAt) {
        continue;
      }
      await database.into(database.categories).insertOnConflictUpdate(
            CategoriesCompanion(
              id: Value(id),
              name: Value(row['name'] as String),
              parentID: Value(row['parent_id'] as String?),
              icon: Value(row['icon'] as String?),
              color: Value(row['color'] as int?),
              sortOrder: Value(row['sort_order'] as int),
              isArchived: Value(parseBoolean(row['is_archived'])),
              createdAt: Value(row['created_at'] as int),
              updatedAt: Value(incomingUpdatedAt),
              deletedAt: Value(row['deleted_at'] as int?),
            ),
          );
      mergedCount++;
    }
    return mergedCount;
  }

  Future<int> mergeAssets(sqlite.ResultSet rows) async {
    final existingUpdatedAtByID = {
      for (final row in await database.select(database.assets).get())
        row.id: row.updatedAt,
    };
    var mergedCount = 0;
    for (final row in rows) {
      final id = row['id'] as String;
      final incomingUpdatedAt = row['updated_at'] as int;
      final localUpdatedAt = existingUpdatedAtByID[id];
      if (localUpdatedAt != null && incomingUpdatedAt <= localUpdatedAt) {
        continue;
      }
      await database.into(database.assets).insertOnConflictUpdate(
            AssetsCompanion(
              id: Value(id),
              name: Value(row['name'] as String),
              type: Value(row['type'] as String),
              categoryID: Value(row['category_id'] as String?),
              initialBalanceRp: Value(row['initial_balance_rp'] as int),
              sortOrder: Value(row['sort_order'] as int),
              isArchived: Value(parseBoolean(row['is_archived'])),
              createdAt: Value(row['created_at'] as int),
              updatedAt: Value(incomingUpdatedAt),
              deletedAt: Value(row['deleted_at'] as int?),
            ),
          );
      mergedCount++;
    }
    return mergedCount;
  }

  Future<int> mergeObligations(sqlite.ResultSet rows) async {
    final existingUpdatedAtByID = {
      for (final row in await database.select(database.obligations).get())
        row.id: row.updatedAt,
    };
    var mergedCount = 0;
    for (final row in rows) {
      final id = row['id'] as String;
      final incomingUpdatedAt = row['updated_at'] as int;
      final localUpdatedAt = existingUpdatedAtByID[id];
      if (localUpdatedAt != null && incomingUpdatedAt <= localUpdatedAt) {
        continue;
      }
      await database.into(database.obligations).insertOnConflictUpdate(
            ObligationsCompanion(
              id: Value(id),
              name: Value(row['name'] as String),
              direction: Value(row['direction'] as String),
              counterparty: Value(row['counterparty'] as String?),
              categoryID: Value(row['category_id'] as String?),
              initialAmountRp: Value(row['initial_amount_rp'] as int),
              isClosed: Value(parseBoolean(row['is_closed'])),
              createdAt: Value(row['created_at'] as int),
              updatedAt: Value(incomingUpdatedAt),
              deletedAt: Value(row['deleted_at'] as int?),
            ),
          );
      mergedCount++;
    }
    return mergedCount;
  }

  Future<int> mergeEvents(List<Map<String, Object?>> rows) async {
    final existingUpdatedAtByID = {
      for (final row in await database.select(database.events).get())
        row.id: row.updatedAt,
    };
    var mergedCount = 0;
    for (final row in rows) {
      final id = row['id'] as String;
      final incomingUpdatedAt = row['updated_at'] as int;
      final localUpdatedAt = existingUpdatedAtByID[id];
      if (localUpdatedAt != null && incomingUpdatedAt <= localUpdatedAt) {
        continue;
      }
      await database.into(database.events).insertOnConflictUpdate(
            EventsCompanion(
              id: Value(id),
              type: Value(row['type'] as String),
              amountRp: Value(row['amount_rp'] as int),
              occurredAt: Value(row['occurred_at'] as int),
              title: Value(row['title'] as String?),
              fromAssetID: Value(row['from_asset_id'] as String?),
              toAssetID: Value(row['to_asset_id'] as String?),
              obligationID: Value(row['obligation_id'] as String?),
              categoryID: Value(row['category_id'] as String?),
              relatedEventID: Value(row['related_event_id'] as String?),
              createdAt: Value(row['created_at'] as int),
              updatedAt: Value(incomingUpdatedAt),
              deletedAt: Value(row['deleted_at'] as int?),
            ),
          );
      mergedCount++;
    }
    return mergedCount;
  }

  Future<int> mergeJournalEntries(sqlite.ResultSet rows) async {
    final existingUpdatedAtByID = {
      for (final row in await database.select(database.journalEntries).get())
        row.id: row.updatedAt,
    };
    var mergedCount = 0;
    for (final row in rows) {
      final id = row['id'] as String;
      final incomingUpdatedAt = row['updated_at'] as int;
      final localUpdatedAt = existingUpdatedAtByID[id];
      if (localUpdatedAt != null && incomingUpdatedAt <= localUpdatedAt) {
        continue;
      }
      await database.into(database.journalEntries).insertOnConflictUpdate(
            JournalEntriesCompanion(
              id: Value(id),
              content: Value(row['content'] as String),
              occurredAt: Value(row['occurred_at'] as int),
              eventID: Value(row['event_id'] as String?),
              assetID: Value(row['asset_id'] as String?),
              obligationID: Value(row['obligation_id'] as String?),
              createdAt: Value(row['created_at'] as int),
              updatedAt: Value(incomingUpdatedAt),
              deletedAt: Value(row['deleted_at'] as int?),
            ),
          );
      mergedCount++;
    }
    return mergedCount;
  }

  static List<Map<String, Object?>> sortTopologicallyByParent(
    sqlite.ResultSet rows, {
    required String parentKey,
  }) {
    final rowsByID = <String, Map<String, Object?>>{};
    final sortedRows = <Map<String, Object?>>[];
    final placedIDs = <String>{};

    for (final rawRow in rows) {
      final copiedRow = Map<String, Object?>.of(rawRow);
      rowsByID[copiedRow['id'] as String] = copiedRow;
    }

    final remainingRows = rowsByID.values.toList();
    while (remainingRows.isNotEmpty) {
      var madeProgress = false;
      final nextRemainingRows = <Map<String, Object?>>[];
      for (final row in remainingRows) {
        final parentID = row[parentKey] as String?;
        if (parentID == null ||
            placedIDs.contains(parentID) ||
            !rowsByID.containsKey(parentID)) {
          sortedRows.add(row);
          placedIDs.add(row['id'] as String);
          madeProgress = true;
        } else {
          nextRemainingRows.add(row);
        }
      }
      if (!madeProgress) {
        // Fallback preserves remaining rows so transaction failure surfaces cleanly if a cycle exists.
        sortedRows.addAll(nextRemainingRows);
        break;
      }
      remainingRows
        ..clear()
        ..addAll(nextRemainingRows);
    }

    return sortedRows;
  }

  static bool parseBoolean(Object? value) {
    if (value is bool) return value;
    if (value is int) return value != 0;
    return false;
  }
}
