import 'dart:io';
import 'dart:typed_data';

import 'package:googleapis/drive/v3.dart' as drive;
import 'package:googleapis_auth/auth_io.dart' as google_auth;
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/oauth_config.dart';
import '../../core/result/result.dart';
import '../../domain/repositories/ledger_repository.dart';
import '../database/app_database.dart';
import 'database_merger.dart';
import 'oauth_token_store.dart';

class DriveSyncSummary {
  const DriveSyncSummary({
    required this.mergeSummary,
    required this.uploadedBytes,
    required this.syncedAtMilliseconds,
    required this.downloadedRemote,
  });

  final MergeSummary? mergeSummary;
  final int uploadedBytes;
  final int syncedAtMilliseconds;
  final bool downloadedRemote;
}

class GoogleDriveRemoteStorage {
  GoogleDriveRemoteStorage({
    required this.authClient,
    required this.driveAPI,
  });

  final google_auth.AuthClient authClient;
  final drive.DriveApi driveAPI;

  static const String syncFileName = 'money_manager_sync.db';
  static const String appDataSpace = 'appDataFolder';

  Future<String?> findSyncFileID() async {
    final fileList = await driveAPI.files.list(
      spaces: appDataSpace,
      q: "name = '$syncFileName' and trashed = false",
      $fields: 'files(id, name)',
      pageSize: 1,
    );
    final files = fileList.files;
    if (files == null || files.isEmpty) {
      return null;
    }
    return files.first.id;
  }

  Future<Uint8List?> downloadSyncSnapshot() async {
    final remoteFileID = await findSyncFileID();
    if (remoteFileID == null) {
      return null;
    }

    final response = await driveAPI.files.get(
      remoteFileID,
      downloadOptions: drive.DownloadOptions.fullMedia,
    );
    if (response is! drive.Media) {
      return null;
    }

    final bytesBuilder = BytesBuilder(copy: false);
    await for (final chunk in response.stream) {
      bytesBuilder.add(chunk);
    }
    return bytesBuilder.takeBytes();
  }

  Future<void> uploadSyncSnapshot(Uint8List bytes) async {
    final media = drive.Media(Stream.value(bytes), bytes.length);
    final existingFileID = await findSyncFileID();
    if (existingFileID == null) {
      final metadata = drive.File()
        ..name = syncFileName
        ..parents = [appDataSpace];
      await driveAPI.files.create(metadata, uploadMedia: media);
      return;
    }

    final metadata = drive.File()..name = syncFileName;
    await driveAPI.files.update(
      metadata,
      existingFileID,
      uploadMedia: media,
    );
  }

  Future<void> close() async {
    authClient.close();
  }
}

class GoogleDriveSyncService {
  GoogleDriveSyncService({
    required this.database,
    required this.databaseMerger,
    required this.ledgerRepository,
    required this.tokenStore,
    required this.configResolver,
    Future<GoogleDriveRemoteStorage> Function(
      OAuthCredentials credentials,
      String refreshToken,
    )?
    remoteStorageFactory,
    Future<String> Function(OAuthCredentials credentials)?
    interactiveSignInHandler,
    Future<Directory> Function()? tempDirectoryProvider,
    int Function()? clockMilliseconds,
  }) : remoteStorageFactory = remoteStorageFactory ?? defaultRemoteStorageFactory,
       interactiveSignInHandler =
           interactiveSignInHandler ?? defaultInteractiveSignIn,
       tempDirectoryProvider = tempDirectoryProvider ?? getTemporaryDirectory,
       clockMilliseconds = clockMilliseconds ?? defaultClockMilliseconds;

  static const String lastSyncMetaKey = 'last_drive_sync_at';
  static const List<String> scopes = [drive.DriveApi.driveAppdataScope];

  final AppDatabase database;
  final DatabaseMerger databaseMerger;
  final LedgerRepository ledgerRepository;
  final OAuthTokenStore tokenStore;
  final OAuthConfigResolver configResolver;
  final Future<GoogleDriveRemoteStorage> Function(
    OAuthCredentials credentials,
    String refreshToken,
  )
  remoteStorageFactory;
  final Future<String> Function(OAuthCredentials credentials)
  interactiveSignInHandler;
  final Future<Directory> Function() tempDirectoryProvider;
  final int Function() clockMilliseconds;

  static int defaultClockMilliseconds() => DateTime.now().millisecondsSinceEpoch;

  static Future<GoogleDriveRemoteStorage> defaultRemoteStorageFactory(
    OAuthCredentials credentials,
    String refreshToken,
  ) async {
    final clientID = google_auth.ClientId(
      credentials.clientID,
      credentials.clientSecret,
    );
    final expiredDummyAccessToken = google_auth.AccessToken(
      'Bearer',
      '',
      DateTime.now().toUtc().subtract(const Duration(days: 1)),
    );
    final accessCredentials = google_auth.AccessCredentials(
      expiredDummyAccessToken,
      refreshToken,
      scopes,
    );
    final authClient = google_auth.autoRefreshingClient(
      clientID,
      accessCredentials,
      http.Client(),
    );
    return GoogleDriveRemoteStorage(
      authClient: authClient,
      driveAPI: drive.DriveApi(authClient),
    );
  }

  static Future<String> defaultInteractiveSignIn(
    OAuthCredentials credentials,
  ) async {
    final clientID = google_auth.ClientId(
      credentials.clientID,
      credentials.clientSecret,
    );
    final authClient = await google_auth.clientViaUserConsent(
      clientID,
      scopes,
      launchConsentBrowser,
    );
    try {
      final refreshToken = authClient.credentials.refreshToken;
      if (refreshToken == null || refreshToken.isEmpty) {
        throw StateError('Google OAuth did not return a refresh token.');
      }
      return refreshToken;
    } finally {
      authClient.close();
      if (Platform.isAndroid || Platform.isIOS) {
        try {
          await closeInAppWebView();
        } catch (error) {
          // Ignore if no in-app browser session is active.
        }
      }
    }
  }

  static void launchConsentBrowser(String consentURL) {
    final parsedURI = Uri.parse(consentURL);
    final launchMode = Platform.isAndroid || Platform.isIOS
        ? LaunchMode.inAppBrowserView
        : LaunchMode.externalApplication;
    launchUrl(parsedURI, mode: launchMode);
  }

  Future<bool> isSignedIn() async {
    final token = await tokenStore.readRefreshToken();
    return token != null && token.isNotEmpty;
  }

  Future<int?> getLastSyncAtMilliseconds() async {
    final rawValue = await ledgerRepository.getLocalMeta(lastSyncMetaKey);
    if (rawValue == null) return null;
    return int.tryParse(rawValue);
  }

  Future<Result<void>> signInInteractive() async {
    final credentials = await configResolver.resolve();
    if (!credentials.isConfigured) {
      return const Err(
        'Google OAuth credentials are not configured. Set Client ID and Client Secret first.',
      );
    }

    try {
      final refreshToken = await interactiveSignInHandler(credentials);
      await tokenStore.writeRefreshToken(refreshToken);
      return const Ok(null);
    } catch (error) {
      return Err('Google sign-in failed.', error);
    }
  }

  Future<void> disconnect() async {
    await tokenStore.deleteRefreshToken();
  }

  Future<Result<DriveSyncSummary>> syncTwoWay() async {
    final credentials = await configResolver.resolve();
    if (!credentials.isConfigured) {
      return const Err(
        'Google OAuth credentials are not configured.',
      );
    }

    final refreshToken = await tokenStore.readRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) {
      return const Err('Not connected to Google Drive yet.');
    }

    GoogleDriveRemoteStorage? remoteStorage;
    File? remoteTempFile;
    File? uploadTempFile;

    try {
      remoteStorage = await remoteStorageFactory(credentials, refreshToken);
      final tempDirectory = await tempDirectoryProvider();
      final timestamp = clockMilliseconds();

      MergeSummary? mergeSummary;
      var downloadedRemote = false;

      final remoteBytes = await remoteStorage.downloadSyncSnapshot();
      if (remoteBytes != null && remoteBytes.isNotEmpty) {
        downloadedRemote = true;
        remoteTempFile = File(
          path.join(tempDirectory.path, 'drive_remote_$timestamp.db'),
        );
        await remoteTempFile.writeAsBytes(remoteBytes, flush: true);

        final mergeResult = await databaseMerger.mergeFromFile(remoteTempFile);
        if (mergeResult is Err<MergeSummary>) {
          return Err(mergeResult.message, mergeResult.cause);
        }
        mergeSummary = (mergeResult as Ok<MergeSummary>).value;
      }

      uploadTempFile = File(
        path.join(tempDirectory.path, 'drive_upload_$timestamp.db'),
      );
      await database.exportSnapshot(uploadTempFile);
      final uploadBytes = await uploadTempFile.readAsBytes();
      await remoteStorage.uploadSyncSnapshot(uploadBytes);

      final syncedAt = clockMilliseconds();
      await ledgerRepository.setLocalMeta(
        lastSyncMetaKey,
        syncedAt.toString(),
      );

      return Ok(
        DriveSyncSummary(
          mergeSummary: mergeSummary,
          uploadedBytes: uploadBytes.length,
          syncedAtMilliseconds: syncedAt,
          downloadedRemote: downloadedRemote,
        ),
      );
    } catch (error) {
      return Err('Google Drive sync failed.', error);
    } finally {
      await remoteStorage?.close();
      if (remoteTempFile != null && remoteTempFile.existsSync()) {
        await remoteTempFile.delete();
      }
      if (uploadTempFile != null && uploadTempFile.existsSync()) {
        await uploadTempFile.delete();
      }
    }
  }
}
