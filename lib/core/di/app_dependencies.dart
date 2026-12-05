import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';

import '../../data/database/app_database.dart';
import '../../data/repositories/drift_ledger_repository.dart';
import '../../data/sync/database_file_service.dart';
import '../../data/sync/database_merger.dart';
import '../../data/sync/google_drive_sync_service.dart';
import '../../data/sync/oauth_token_store.dart';
import '../../domain/repositories/ledger_repository.dart';
import '../config/oauth_config.dart';

class AppDependencies {
  AppDependencies({
    required this.database,
    required this.ledgerRepository,
    required this.databaseMerger,
    required this.databaseFileService,
    required this.oauthTokenStore,
    required this.oauthConfigResolver,
    required this.googleDriveSyncService,
  });

  factory AppDependencies.production() {
    final database = AppDatabase.openDefault();
    return AppDependencies.fromDatabase(database, useLocalMetaTokenStore: false);
  }

  factory AppDependencies.inMemory() {
    final database = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        // Prevents Drift's deferred stream cleanup timer from failing widget tests under FakeAsync.
        closeStreamsSynchronously: true,
      ),
    );
    return AppDependencies.fromDatabase(database, useLocalMetaTokenStore: true);
  }

  factory AppDependencies.fromDatabase(
    AppDatabase database, {
    required bool useLocalMetaTokenStore,
  }) {
    final ledgerRepository = DriftLedgerRepository(database);
    final databaseMerger = DatabaseMerger(database);
    final databaseFileService = FileSelectorDatabaseFileService(database);
    final oauthTokenStore = useLocalMetaTokenStore
        ? LocalMetaOAuthTokenStore(ledgerRepository)
        : PlatformOAuthTokenStore(ledgerRepository);
    final oauthConfigResolver = OAuthConfigResolver(ledgerRepository);
    final googleDriveSyncService = GoogleDriveSyncService(
      database: database,
      databaseMerger: databaseMerger,
      ledgerRepository: ledgerRepository,
      tokenStore: oauthTokenStore,
      configResolver: oauthConfigResolver,
    );

    return AppDependencies(
      database: database,
      ledgerRepository: ledgerRepository,
      databaseMerger: databaseMerger,
      databaseFileService: databaseFileService,
      oauthTokenStore: oauthTokenStore,
      oauthConfigResolver: oauthConfigResolver,
      googleDriveSyncService: googleDriveSyncService,
    );
  }

  final AppDatabase database;
  final LedgerRepository ledgerRepository;
  final DatabaseMerger databaseMerger;
  final DatabaseFileService databaseFileService;
  final OAuthTokenStore oauthTokenStore;
  final OAuthConfigResolver oauthConfigResolver;
  final GoogleDriveSyncService googleDriveSyncService;

  Future<void> dispose() => database.close();
}
