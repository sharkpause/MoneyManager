import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../domain/repositories/ledger_repository.dart';

class OAuthTokenStore {
  OAuthTokenStore(
    this.ledgerRepository, {
    FlutterSecureStorage? secureStorage,
    bool? useLocalMetaOnly,
  })  : secureStorage = secureStorage ?? const FlutterSecureStorage(),
        useLocalMetaOnly = useLocalMetaOnly ?? Platform.isIOS;

  static const String refreshTokenMetaKey = 'google_oauth_refresh_token';
  static const String secureStorageKey = 'money_manager_google_refresh_token';

  final LedgerRepository ledgerRepository;
  final FlutterSecureStorage secureStorage;
  // SideStore re-signs the iOS .ipa without paid Keychain groups, so iOS persists tokens in SQLite sandbox.
  final bool useLocalMetaOnly;

  Future<String?> readRefreshToken() async {
    if (useLocalMetaOnly) {
      return ledgerRepository.getLocalMeta(refreshTokenMetaKey);
    }
    try {
      final token = await secureStorage.read(key: secureStorageKey);
      if (token != null && token.isNotEmpty) {
        return token;
      }
    } catch (_) {
      return ledgerRepository.getLocalMeta(refreshTokenMetaKey);
    }
    return ledgerRepository.getLocalMeta(refreshTokenMetaKey);
  }

  Future<void> writeRefreshToken(String token) async {
    if (useLocalMetaOnly) {
      await ledgerRepository.setLocalMeta(refreshTokenMetaKey, token);
      return;
    }
    try {
      await secureStorage.write(key: secureStorageKey, value: token);
    } catch (_) {
      await ledgerRepository.setLocalMeta(refreshTokenMetaKey, token);
    }
  }

  Future<void> deleteRefreshToken() async {
    if (!useLocalMetaOnly) {
      try {
        await secureStorage.delete(key: secureStorageKey);
      } catch (_) {}
    }
    await ledgerRepository.deleteLocalMeta(refreshTokenMetaKey);
  }
}
