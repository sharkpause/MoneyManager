import 'dart:io';

import 'package:drift/drift.dart';

import '../../core/result/result.dart';
import '../database/app_database.dart';

class MergeSummary {
  const MergeSummary({
    required this.categoriesMerged,
    required this.assetsMerged,
    required this.obligationsMerged,
    required this.eventsMerged,
    required this.journalEntriesMerged,
    this.budgetsMerged = 0,
  });

  final int categoriesMerged;
  final int assetsMerged;
  final int obligationsMerged;
  final int eventsMerged;
  final int journalEntriesMerged;
  final int budgetsMerged;

  int get totalRowsApplied =>
      categoriesMerged +
      assetsMerged +
      obligationsMerged +
      eventsMerged +
      journalEntriesMerged +
      budgetsMerged;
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

  static const categoryColumns = [
    'id',
    'name',
    'parent_id',
    'icon',
    'color',
    'sort_order',
    'is_archived',
    'created_at',
    'updated_at',
    'deleted_at',
  ];

  static const assetColumns = [
    'id',
    'name',
    'type',
    'category_id',
    'initial_balance_rp',
    'sort_order',
    'is_archived',
    'created_at',
    'updated_at',
    'deleted_at',
  ];

  static const obligationColumns = [
    'id',
    'name',
    'direction',
    'counterparty',
    'category_id',
    'initial_amount_rp',
    'is_closed',
    'created_at',
    'updated_at',
    'deleted_at',
  ];

  static const eventColumns = [
    'id',
    'type',
    'amount_rp',
    'occurred_at',
    'title',
    'from_asset_id',
    'to_asset_id',
    'obligation_id',
    'category_id',
    'related_event_id',
    'created_at',
    'updated_at',
    'deleted_at',
  ];

  static const journalEntryColumns = [
    'id',
    'content',
    'occurred_at',
    'event_id',
    'asset_id',
    'obligation_id',
    'created_at',
    'updated_at',
    'deleted_at',
  ];

  static const budgetColumns = [
    'id',
    'name',
    'category_id',
    'monthly_limit_rp',
    'sort_order',
    'created_at',
    'updated_at',
    'deleted_at',
  ];

  Future<Result<MergeSummary>> mergeFromFile(File incomingFile) async {
    if (!incomingFile.existsSync()) {
      return Err('Incoming database file does not exist: ${incomingFile.path}');
    }

    var isAttached = false;
    try {
      await database.customStatement(
        'ATTACH DATABASE ? AS incoming',
        [incomingFile.path],
      );
      isAttached = true;

      final tableRows = await database
          .customSelect(
            "SELECT name FROM incoming.sqlite_master WHERE type = 'table'",
          )
          .get();
      final existingTables = {
        for (final row in tableRows) row.read<String>('name'),
      };
      for (final requiredTable in requiredTables) {
        if (!existingTables.contains(requiredTable)) {
          return Err(
            'Incoming database is missing required table "$requiredTable".',
          );
        }
      }

      late MergeSummary summary;
      await database.transaction(() async {
        // Defer FK verification to commit so self-references can merge in any row order.
        await database.customStatement('PRAGMA defer_foreign_keys = ON');
        final categoriesMerged = await mergeTable(
          tableName: 'categories',
          columns: categoryColumns,
          targetTable: database.categories,
        );
        final assetsMerged = await mergeTable(
          tableName: 'assets',
          columns: assetColumns,
          targetTable: database.assets,
        );
        final obligationsMerged = await mergeTable(
          tableName: 'obligations',
          columns: obligationColumns,
          targetTable: database.obligations,
        );
        final eventsMerged = await mergeTable(
          tableName: 'events',
          columns: eventColumns,
          targetTable: database.events,
        );
        final journalEntriesMerged = await mergeTable(
          tableName: 'journal_entries',
          columns: journalEntryColumns,
          targetTable: database.journalEntries,
        );
        // Optional so schema v1 .db snapshots still merge cleanly.
        final budgetsMerged = existingTables.contains('budgets')
            ? await mergeTable(
                tableName: 'budgets',
                columns: budgetColumns,
                targetTable: database.budgets,
              )
            : 0;

        summary = MergeSummary(
          categoriesMerged: categoriesMerged,
          assetsMerged: assetsMerged,
          obligationsMerged: obligationsMerged,
          eventsMerged: eventsMerged,
          journalEntriesMerged: journalEntriesMerged,
          budgetsMerged: budgetsMerged,
        );
      });

      return Ok(summary);
    } catch (error) {
      return Err('Failed to merge incoming database.', error);
    } finally {
      if (isAttached) {
        try {
          await database.customStatement('DETACH DATABASE incoming');
        } catch (error) {
          // Best-effort cleanup if connection closed during failure.
        }
      }
    }
  }

  Future<int> mergeTable({
    required String tableName,
    required List<String> columns,
    required TableInfo<Table, dynamic> targetTable,
  }) {
    final columnList = columns.join(', ');
    final updateAssignments = columns
        .where((column) => column != 'id')
        .map((column) => '$column = excluded.$column')
        .join(', ');

    // WHERE true disambiguates ON CONFLICT from SELECT parsing in SQLite.
    return database.customUpdate(
      'INSERT INTO $tableName ($columnList) '
      'SELECT $columnList FROM incoming.$tableName WHERE true '
      'ON CONFLICT(id) DO UPDATE SET $updateAssignments '
      'WHERE excluded.updated_at > $tableName.updated_at',
      updates: {targetTable},
    );
  }
}
