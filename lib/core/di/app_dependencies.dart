import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';

import '../../data/database/app_database.dart';
import '../../data/repositories/drift_ledger_repository.dart';
import '../../data/sync/database_merger.dart';
import '../../domain/repositories/ledger_repository.dart';

class AppDependencies {
  AppDependencies({
    required this.database,
    required this.ledgerRepository,
    required this.databaseMerger,
  });

  factory AppDependencies.production() {
    final database = AppDatabase.openDefault();
    return AppDependencies.fromDatabase(database);
  }

  factory AppDependencies.inMemory() {
    final database = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        // Prevents Drift's deferred stream cleanup timer from failing widget tests under FakeAsync.
        closeStreamsSynchronously: true,
      ),
    );
    return AppDependencies.fromDatabase(database);
  }

  factory AppDependencies.fromDatabase(AppDatabase database) {
    return AppDependencies(
      database: database,
      ledgerRepository: DriftLedgerRepository(database),
      databaseMerger: DatabaseMerger(database),
    );
  }

  final AppDatabase database;
  final LedgerRepository ledgerRepository;
  final DatabaseMerger databaseMerger;

  Future<void> dispose() => database.close();
}
