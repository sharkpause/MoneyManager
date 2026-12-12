import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Categories,
    Assets,
    Obligations,
    Events,
    JournalEntries,
    Budgets,
    LocalSyncMeta,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  factory AppDatabase.openDefault() {
    return AppDatabase(driftDatabase(name: 'money_manager'));
  }

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (migrator, from, to) async {
          if (from < 2) {
            await migrator.createTable(budgets);
          }
        },
        beforeOpen: (details) async {
          // SQLite leaves foreign-key enforcement off by default on each connection.
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  Future<void> exportSnapshot(File targetFile) async {
    if (!targetFile.parent.existsSync()) {
      targetFile.parent.createSync(recursive: true);
    }
    // SQLite VACUUM INTO errors if the destination path already exists.
    if (targetFile.existsSync()) {
      targetFile.deleteSync();
    }
    await customStatement('VACUUM INTO ?', [targetFile.path]);
  }
}
