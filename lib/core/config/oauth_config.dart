import '../../domain/repositories/ledger_repository.dart';

class OAuthCredentials {
  const OAuthCredentials({
    required this.clientID,
    required this.clientSecret,
  });

  final String clientID;
  final String clientSecret;

  bool get isConfigured =>
      clientID.trim().isNotEmpty && clientSecret.trim().isNotEmpty;
}

class OAuthConfigResolver {
  const OAuthConfigResolver(this.ledgerRepository);

  final LedgerRepository ledgerRepository;

  static const String clientIDMetaKey = 'google_oauth_client_id';
  static const String clientSecretMetaKey = 'google_oauth_client_secret';

  static const String environmentClientID =
      String.fromEnvironment('GOOGLE_OAUTH_CLIENT_ID');
  static const String environmentClientSecret =
      String.fromEnvironment('GOOGLE_OAUTH_CLIENT_SECRET');

  Future<OAuthCredentials> resolve() async {
    final storedClientID =
        await ledgerRepository.getLocalMeta(clientIDMetaKey);
    final storedClientSecret =
        await ledgerRepository.getLocalMeta(clientSecretMetaKey);

    final resolvedClientID =
        (storedClientID != null && storedClientID.trim().isNotEmpty)
            ? storedClientID.trim()
            : environmentClientID.trim();
    final resolvedClientSecret =
        (storedClientSecret != null && storedClientSecret.trim().isNotEmpty)
            ? storedClientSecret.trim()
            : environmentClientSecret.trim();

    return OAuthCredentials(
      clientID: resolvedClientID,
      clientSecret: resolvedClientSecret,
    );
  }

  Future<void> saveCredentials({
    required String clientID,
    required String clientSecret,
  }) async {
    final trimmedID = clientID.trim();
    final trimmedSecret = clientSecret.trim();

    if (trimmedID.isEmpty) {
      await ledgerRepository.deleteLocalMeta(clientIDMetaKey);
    } else {
      await ledgerRepository.setLocalMeta(clientIDMetaKey, trimmedID);
    }

    if (trimmedSecret.isEmpty) {
      await ledgerRepository.deleteLocalMeta(clientSecretMetaKey);
    } else {
      await ledgerRepository.setLocalMeta(clientSecretMetaKey, trimmedSecret);
    }
  }
}
