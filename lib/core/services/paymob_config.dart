/// Configuration for Paymob Egypt (Intention API + Unified Checkout).
///
/// Values are supplied at build/run time via `--dart-define` or
/// `--dart-define-from-file=.env` so secrets are never committed to Git.
///
/// Two modes are supported:
/// 1. **Backend mode** (recommended for production): set `PAYMOB_API_BASE_URL`
///    to your FastAPI server (see `backend/paymob_server/`). Secret keys stay
///    on the server and webhooks update Firestore securely.
/// 2. **Direct test mode** (for local/demo testing without a backend): pass
///    Paymob *test* keys (`egy_sk_test_...`, `egy_pk_test_...`, integration
///    ids). Live secret keys (`_sk_live_`) are deliberately refused on device.
class PaymobConfig {
  const PaymobConfig._();

  static const String methodCash = 'Cash on Delivery';
  static const String methodCard = 'Card';
  static const String methodWallet = 'Mobile Wallet';

  static const String intentionEndpoint =
      'https://accept.paymob.com/v1/intention/';
  static const String unifiedCheckoutBaseUrl =
      'https://accept.paymob.com/unifiedcheckout/';
  static const String defaultRedirectionUrl =
      'https://breakfast-buddy.local/paymob/return';

  /// Optional backend URL (e.g. https://your-server.example.com).
  static const String apiBaseUrl = String.fromEnvironment(
    'PAYMOB_API_BASE_URL',
  );

  /// Paymob Egypt test secret key (`egy_sk_test_...`) for direct test mode.
  static const String secretKey = String.fromEnvironment('PAYMOB_SECRET_KEY');

  /// Paymob Egypt public key (`egy_pk_test_...`).
  static const String publicKey = String.fromEnvironment('PAYMOB_PUBLIC_KEY');

  /// Paymob HMAC secret used to verify redirect callback parameters in test
  /// mode (optional on client; mandatory on the backend webhook).
  static const String hmacSecret = String.fromEnvironment('PAYMOB_HMAC_SECRET');

  /// Paymob Online Card integration ID (from Paymob Developers -> Integrations).
  static const int cardIntegrationId = int.fromEnvironment(
    'PAYMOB_CARD_INTEGRATION_ID',
    defaultValue: 0,
  );

  /// Paymob Mobile Wallet integration ID (optional; 0 disables wallet option
  /// in direct test mode).
  static const int walletIntegrationId = int.fromEnvironment(
    'PAYMOB_WALLET_INTEGRATION_ID',
    defaultValue: 0,
  );

  /// Optional webhook URL forwarded to Paymob when creating an intention.
  static const String notificationUrl = String.fromEnvironment(
    'PAYMOB_NOTIFICATION_URL',
  );

  /// URL that Paymob redirects to after checkout finishes. The in-app WebView
  /// intercepts this URL and reads Paymob's signed query parameters.
  static const String redirectionUrl = String.fromEnvironment(
    'PAYMOB_REDIRECTION_URL',
    defaultValue: defaultRedirectionUrl,
  );

  static bool get hasBackend => apiBaseUrl.trim().isNotEmpty;

  static bool get isLiveSecretKey {
    final normalized = secretKey.trim().toLowerCase();
    return normalized.contains('_sk_live_') ||
        normalized.startsWith('sk_live_');
  }

  static bool get canRunDirectTestMode =>
      !isLiveSecretKey &&
      secretKey.trim().isNotEmpty &&
      publicKey.trim().isNotEmpty &&
      cardIntegrationId > 0;

  static bool get isConfigured => hasBackend || canRunDirectTestMode;

  static bool get hasWallet => walletIntegrationId > 0;

  static int integrationIdFor(String paymentMethod) {
    if (paymentMethod == methodWallet) {
      return walletIntegrationId;
    }
    return cardIntegrationId;
  }

  static Uri buildUnifiedCheckoutUri({
    required String publicKey,
    required String clientSecret,
  }) {
    return Uri.parse(unifiedCheckoutBaseUrl).replace(
      queryParameters: <String, String>{
        'publicKey': publicKey,
        'clientSecret': clientSecret,
      },
    );
  }
}
