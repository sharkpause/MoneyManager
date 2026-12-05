import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../domain/repositories/ledger_repository.dart';

abstract class OAuthTokenStore {
  Future<String?> readRefreshToken();

  Future<void> writeRefreshToken(String token);

  Future<void> deleteRefreshToken();
}

class LocalMetaOAuthTokenStore implements OAuthTokenStore {
  const LocalMetaOAuthTokenStore(this.ledgerRepository);

  final LedgerRepository ledgerRepository;

  static const String refreshTokenMetaKey = 'google_oauth_refresh_token';

  @override
  Future<String?> readRefreshToken() =>
      ledgerRepository.getLocalMeta(refreshTokenMetaKey);

  @override
  Future<void> writeRefreshToken(String token) =>
      ledgerRepository.setLocalMeta(refreshTokenMetaKey, token);

  @override
  Future<void> deleteRefreshToken() =>
      ledgerRepository.deleteLocalMeta(refreshTokenMetaKey);
}

class PlatformOAuthTokenStore implements OAuthTokenStore {
  PlatformOAuthTokenStore(
    LedgerRepository ledgerRepository, {
    FlutterSecureStorage? secureStorage,
    bool? useLocalMetaOnly,
  })  : fallbackStore = LocalMetaOAuthTokenStore(ledgerRepository),
        secureStorage = secureStorage ?? const FlutterSecureStorage(),
        useLocalMetaOnly = useLocalMetaOnly ?? Platform.isIOS;

  static const String secureStorageKey = 'money_manager_google_refresh_token';

  final LocalMetaOAuthTokenStore fallbackStore;
  final FlutterSecureStorage secureStorage;
  // SideStore re-signs the iOS .ipa without paid Keychain groups, so iOS persists tokens in SQLite sandbox.
  final bool useLocalMetaOnly;

  @override
  Future<String?> readRefreshToken() async {
    if (useLocalMetaOnly) {
      return fallbackStore.readRefreshToken();
    }
    try {
      final token = await secureStorage.read(key: secureStorageKey);
      if (token != null && token.isNotEmpty) {
        return token;
      }
    } catch (_) {
      return fallbackStore.readRefreshToken();
    }
    return fallbackStore.readRefreshToken();
  }

  @override
  Future<void> writeRefreshToken(String token) async {
    if (useLocalMetaOnly) {
      await fallbackStore.writeRefreshToken(token);
      return;
    }
    try {
      await secureStorage.write(key: secureStorageKey, value: token);
    } catch (_) {
      await fallbackStore.writeRefreshToken(token);
    }
  }

  @override
  Future<void> deleteRefreshToken() async {
    if (!useLocalMetaOnly) {
      try {
        await secureStorage.delete(key: secureStorageKey);
      } catch (_) {}
    }
    await fallbackStore.deleteRefreshToken();
  }
}
