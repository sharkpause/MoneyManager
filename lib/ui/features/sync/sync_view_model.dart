import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/config/oauth_config.dart';
import '../../../core/result/result.dart';
import '../../../data/sync/database_file_service.dart';
import '../../../data/sync/database_merger.dart';
import '../../../data/sync/google_drive_sync_service.dart';

class SyncViewModel extends ChangeNotifier {
  SyncViewModel({
    required this.databaseFileService,
    required this.databaseMerger,
    required this.googleDriveSyncService,
    required this.oauthConfigResolver,
  }) {
    loadSyncStatus();
  }

  final DatabaseFileService databaseFileService;
  final DatabaseMerger databaseMerger;
  final GoogleDriveSyncService googleDriveSyncService;
  final OAuthConfigResolver oauthConfigResolver;

  bool isBusy = false;
  bool isDraggingFile = false;
  bool isDriveSignedIn = false;
  bool hasOAuthCredentials = false;
  bool showOAuthSettings = false;
  String configuredClientID = '';
  String configuredClientSecret = '';
  int? lastDriveSyncAtMilliseconds;
  MergeSummary? lastMergeSummary;
  String? statusMessage;
  String? errorMessage;

  Future<void> runBusyAction(Future<void> Function() action) async {
    if (isBusy) return;
    isBusy = true;
    statusMessage = null;
    errorMessage = null;
    notifyListeners();
    try {
      await action();
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }

  Future<void> loadSyncStatus() async {
    final signedIn = await googleDriveSyncService.isSignedIn();
    final lastSync = await googleDriveSyncService.getLastSyncAtMilliseconds();
    final credentials = await oauthConfigResolver.resolve();

    isDriveSignedIn = signedIn;
    lastDriveSyncAtMilliseconds = lastSync;
    configuredClientID = credentials.clientID;
    configuredClientSecret = credentials.clientSecret;
    hasOAuthCredentials = credentials.isConfigured;
    notifyListeners();
  }

  void setDraggingFile(bool dragging) {
    if (isDraggingFile == dragging) return;
    isDraggingFile = dragging;
    notifyListeners();
  }

  void toggleOAuthSettings() {
    showOAuthSettings = !showOAuthSettings;
    notifyListeners();
  }

  Future<void> saveOAuthCredentials({
    required String clientID,
    required String clientSecret,
  }) async {
    await oauthConfigResolver.saveCredentials(
      clientID: clientID,
      clientSecret: clientSecret,
    );
    await loadSyncStatus();
    statusMessage = 'Saved local OAuth credentials.';
    errorMessage = null;
    showOAuthSettings = false;
    notifyListeners();
  }

  Future<void> exportSnapshot() {
    return runBusyAction(() async {
      final result =
          await databaseFileService.exportSnapshotToUserChosenLocation();
      switch (result) {
        case Ok<String?>(value: final exportedPath):
          statusMessage = exportedPath == null
              ? 'Export cancelled.'
              : 'Exported snapshot to $exportedPath';
        case Err<String?>(message: final message):
          errorMessage = message;
      }
    });
  }

  Future<void> pickAndMergeFile() {
    return runBusyAction(() async {
      final pickResult = await databaseFileService.pickDatabaseFileForMerge();
      switch (pickResult) {
        case Ok<File?>(value: final selectedFile):
          if (selectedFile == null) {
            statusMessage = 'Import cancelled.';
            return;
          }
          await applyMergeFromFile(selectedFile);
        case Err<File?>(message: final message):
          errorMessage = message;
      }
    });
  }

  Future<void> mergeDroppedFilePaths(List<String> filePaths) async {
    isDraggingFile = false;
    if (isBusy || filePaths.isEmpty) {
      notifyListeners();
      return;
    }
    await runBusyAction(() => applyMergeFromFile(File(filePaths.first)));
  }

  Future<void> applyMergeFromFile(File file) async {
    final mergeResult = await databaseMerger.mergeFromFile(file);
    switch (mergeResult) {
      case Ok<MergeSummary>(value: final summary):
        lastMergeSummary = summary;
        statusMessage =
            'Merged ${summary.totalRowsApplied} updated rows from ${file.uri.pathSegments.last}.';
      case Err<MergeSummary>(message: final message):
        errorMessage = message;
    }
  }

  Future<void> connectGoogleDrive() {
    return runBusyAction(() async {
      final signInResult = await googleDriveSyncService.signInInteractive();
      switch (signInResult) {
        case Ok<void>():
          await loadSyncStatus();
          statusMessage = 'Connected to Google Drive.';
        case Err<void>(message: final message):
          errorMessage = message;
      }
    });
  }

  Future<void> syncGoogleDrive() {
    return runBusyAction(() async {
      final syncResult = await googleDriveSyncService.syncTwoWay();
      switch (syncResult) {
        case Ok<DriveSyncSummary>(value: final summary):
          lastMergeSummary = summary.mergeSummary;
          lastDriveSyncAtMilliseconds = summary.syncedAtMilliseconds;
          final mergedRows = summary.mergeSummary?.totalRowsApplied ?? 0;
          statusMessage = summary.downloadedRemote
              ? 'Drive sync complete ($mergedRows remote updates merged, ${summary.uploadedBytes} bytes uploaded).'
              : 'Drive sync complete (uploaded initial ${summary.uploadedBytes} byte snapshot).';
        case Err<DriveSyncSummary>(message: final message):
          errorMessage = message;
      }
    });
  }

  Future<void> disconnectGoogleDrive() {
    return runBusyAction(() async {
      await googleDriveSyncService.disconnect();
      await loadSyncStatus();
      statusMessage = 'Disconnected from Google Drive.';
    });
  }
}
