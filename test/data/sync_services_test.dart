import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/di/app_dependencies.dart';
import 'package:money_manager/core/result/result.dart';
import 'package:money_manager/data/sync/database_file_service.dart';
import 'package:money_manager/data/sync/google_drive_sync_service.dart';
import 'package:money_manager/data/sync/oauth_token_store.dart';
import 'package:money_manager/domain/entities/asset.dart';
import 'package:money_manager/domain/entities/category.dart';
import 'package:money_manager/domain/entities/financial_event.dart';
import 'package:money_manager/ui/features/sync/sync_view_model.dart';
import 'package:path/path.dart' as path;

class FakeDriveRemoteStorage implements GoogleDriveRemoteStorage {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  Uint8List? storedBytes;
  int uploadCount = 0;

  @override
  Future<Uint8List?> downloadSyncSnapshot() async => storedBytes;

  @override
  Future<void> uploadSyncSnapshot(Uint8List bytes) async {
    storedBytes = Uint8List.fromList(bytes);
    uploadCount++;
  }

  @override
  Future<void> close() async {}
}

class FakeDatabaseFileService implements DatabaseFileService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  String? nextExportPath;
  File? nextPickedFile;

  @override
  Future<Result<String?>> exportSnapshotToUserChosenLocation() async =>
      Ok(nextExportPath);

  @override
  Future<Result<File?>> pickDatabaseFileForMerge() async =>
      Ok(nextPickedFile);
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  test('LocalMetaOAuthTokenStore and OAuthConfigResolver persist credentials locally',
      () async {
    final dependencies = AppDependencies.inMemory();
    addTearDown(dependencies.dispose);

    final tokenStore = OAuthTokenStore(
      dependencies.ledgerRepository,
      useLocalMetaOnly: true,
    );
    expect(await tokenStore.readRefreshToken(), isNull);
    await tokenStore.writeRefreshToken('refresh-token-123');
    expect(await tokenStore.readRefreshToken(), 'refresh-token-123');
    await tokenStore.deleteRefreshToken();
    expect(await tokenStore.readRefreshToken(), isNull);

    await dependencies.oauthConfigResolver.saveCredentials(
      clientID: 'client-id-abc',
      clientSecret: 'client-secret-xyz',
    );
    final resolved = await dependencies.oauthConfigResolver.resolve();
    expect(resolved.isConfigured, isTrue);
    expect(resolved.clientID, 'client-id-abc');
    expect(resolved.clientSecret, 'client-secret-xyz');
  });

  test('GoogleDriveSyncService merges remote snapshot, uploads merged DB, and updates SyncViewModel',
      () async {
    final tempDirectory =
        await Directory.systemTemp.createTemp('mm_drive_sync_test_');
    addTearDown(() async {
      if (tempDirectory.existsSync()) {
        await tempDirectory.delete(recursive: true);
      }
    });

    final remoteDependencies = AppDependencies.inMemory();
    addTearDown(remoteDependencies.dispose);

    const foodCategory = Category(
      id: 'cat-food',
      name: 'Food',
      createdAt: 10,
      updatedAt: 10,
    );
    const cashAccount = Asset(
      id: 'acc-cash',
      name: 'Cash',
      type: AssetType.account,
      initialBalanceRp: 1000000,
      createdAt: 10,
      updatedAt: 10,
    );
    const remoteEvent = FinancialEvent(
      id: 'evt-remote',
      type: EventType.expense,
      amountRp: 45000,
      occurredAt: 2000,
      title: 'Phone Coffee',
      fromAssetID: 'acc-cash',
      categoryID: 'cat-food',
      createdAt: 20,
      updatedAt: 20,
    );

    await remoteDependencies.ledgerRepository.saveCategory(foodCategory);
    await remoteDependencies.ledgerRepository.saveAsset(cashAccount);
    await remoteDependencies.ledgerRepository.saveEvent(remoteEvent);

    final remoteSeedFile = File(path.join(tempDirectory.path, 'remote.db'));
    await remoteDependencies.database.exportSnapshot(remoteSeedFile);

    final fakeRemote = FakeDriveRemoteStorage()
      ..storedBytes = await remoteSeedFile.readAsBytes();

    final localDependencies = AppDependencies.inMemory();
    addTearDown(localDependencies.dispose);

    await localDependencies.ledgerRepository.saveCategory(foodCategory);
    await localDependencies.ledgerRepository.saveAsset(cashAccount);
    await localDependencies.ledgerRepository.saveEvent(
      const FinancialEvent(
        id: 'evt-local',
        type: EventType.expense,
        amountRp: 75000,
        occurredAt: 3000,
        title: 'Desktop Lunch',
        fromAssetID: 'acc-cash',
        categoryID: 'cat-food',
        createdAt: 30,
        updatedAt: 30,
      ),
    );

    await localDependencies.oauthConfigResolver.saveCredentials(
      clientID: 'test-client-id',
      clientSecret: 'test-client-secret',
    );
    await localDependencies.oauthTokenStore.writeRefreshToken('refresh-abc');

    var fakeClock = 50000;
    final driveSyncService = GoogleDriveSyncService(
      database: localDependencies.database,
      databaseMerger: localDependencies.databaseMerger,
      ledgerRepository: localDependencies.ledgerRepository,
      tokenStore: localDependencies.oauthTokenStore,
      configResolver: localDependencies.oauthConfigResolver,
      remoteStorageFactory: (credentials, refreshToken) async => fakeRemote,
      tempDirectoryProvider: () async => tempDirectory,
      clockMilliseconds: () => fakeClock += 1000,
    );

    final syncViewModel = SyncViewModel(
      databaseFileService: FakeDatabaseFileService(),
      databaseMerger: localDependencies.databaseMerger,
      googleDriveSyncService: driveSyncService,
      oauthConfigResolver: localDependencies.oauthConfigResolver,
    );
    await pumpEventQueue();

    expect(syncViewModel.isDriveSignedIn, isTrue);
    expect(syncViewModel.hasOAuthCredentials, isTrue);

    await syncViewModel.syncGoogleDrive();

    expect(syncViewModel.errorMessage, isNull);
    expect(syncViewModel.lastDriveSyncAtMilliseconds, isNotNull);
    expect(fakeRemote.uploadCount, 1);

    final localLedger = await localDependencies.ledgerRepository.getLedgerData();
    expect(localLedger.eventsByID.containsKey('evt-remote'), isTrue);
    expect(localLedger.eventsByID.containsKey('evt-local'), isTrue);

    // Verify the uploaded remote snapshot also contains evt-local.
    final verifyDependencies = AppDependencies.inMemory();
    addTearDown(verifyDependencies.dispose);
    final uploadedFile = File(path.join(tempDirectory.path, 'uploaded.db'));
    await uploadedFile.writeAsBytes(fakeRemote.storedBytes!);
    final verifyMerge =
        await verifyDependencies.databaseMerger.mergeFromFile(uploadedFile);
    expect(verifyMerge, isA<Ok>());
    final verifyLedger =
        await verifyDependencies.ledgerRepository.getLedgerData();
    expect(verifyLedger.eventsByID.containsKey('evt-local'), isTrue);
    expect(verifyLedger.eventsByID.containsKey('evt-remote'), isTrue);
  });

  test('SyncViewModel merges dropped snapshot files cleanly', () async {
    final tempDirectory =
        await Directory.systemTemp.createTemp('mm_drop_test_');
    addTearDown(() async {
      if (tempDirectory.existsSync()) {
        await tempDirectory.delete(recursive: true);
      }
    });

    final incomingDependencies = AppDependencies.inMemory();
    addTearDown(incomingDependencies.dispose);
    await incomingDependencies.ledgerRepository.saveCategory(
      const Category(id: 'cat-1', name: 'Food', createdAt: 1, updatedAt: 1),
    );
    final droppedFile = File(path.join(tempDirectory.path, 'dropped.db'));
    await incomingDependencies.database.exportSnapshot(droppedFile);

    final targetDependencies = AppDependencies.inMemory();
    addTearDown(targetDependencies.dispose);

    final syncViewModel = SyncViewModel(
      databaseFileService: FakeDatabaseFileService(),
      databaseMerger: targetDependencies.databaseMerger,
      googleDriveSyncService: targetDependencies.googleDriveSyncService,
      oauthConfigResolver: targetDependencies.oauthConfigResolver,
    );
    await pumpEventQueue();

    await syncViewModel.mergeDroppedFilePaths([droppedFile.path]);
    expect(syncViewModel.errorMessage, isNull);
    expect(syncViewModel.lastMergeSummary?.categoriesMerged, 1);

    final ledger = await targetDependencies.ledgerRepository.getLedgerData();
    expect(ledger.categoriesByID['cat-1']?.name, 'Food');
  });
}
