import 'dart:convert';

import 'package:http/http.dart' as http;

import 'package:breakfast_buddy/core/services/paymob_config.dart';
import 'package:breakfast_buddy/providers/cart_provider.dart';

class PaymobCheckoutSession {
  final Uri checkoutUri;
  final String? intentionId;
  final String? paymobOrderId;
  final String attemptId;
  final bool usedDirectTestMode;

  const PaymobCheckoutSession({
    required this.checkoutUri,
    required this.attemptId,
    required this.usedDirectTestMode,
    this.intentionId,
    this.paymobOrderId,
  });
}

class PaymobService {
  const PaymobService();

  /// Normalizes Egyptian mobile numbers into E.164 format (`+20...`) for
  /// Paymob billing_data validation.
  static String normalizePhone(String rawPhone) {
    final cleaned = rawPhone.replaceAll(RegExp(r'[\s\-\(\)]'), '').trim();
    if (cleaned.isEmpty) return '+201000000000';
    if (cleaned.startsWith('+')) return cleaned;
    if (cleaned.startsWith('00')) return '+${cleaned.substring(2)}';
    if (cleaned.startsWith('20') && cleaned.length >= 12) return '+$cleaned';
    if (cleaned.startsWith('0')) return '+2$cleaned';
    return '+20$cleaned';
  }

  /// Splits a full name into non-empty first and last names required by Paymob.
  static ({String firstName, String lastName}) splitName(String fullName) {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) {
      return (firstName: 'Breakfast', lastName: 'Customer');
    }
    if (parts.length == 1) {
      return (firstName: parts.first, lastName: 'Customer');
    }
    return (firstName: parts.first, lastName: parts.sublist(1).join(' '));
  }

  /// Builds a Paymob Egypt Intention API request body whose `amount` matches
  /// `sum(item.amount * item.quantity)` exactly in piastres (cents).
  static Map<String, dynamic> buildIntentionPayload({
    required String orderId,
    required String attemptId,
    required String customerName,
    required String email,
    required String phone,
    required String address,
    required List<CartItem> items,
    required int integrationId,
    String? notificationUrl,
    String? redirectionUrl,
  }) {
    final name = splitName(customerName);
    final normalizedPhone = normalizePhone(phone);
    final safeStreet = address.trim().isEmpty ? 'NA' : address.trim();

    final paymobItems = <Map<String, dynamic>>[];
    var amountCents = 0;

    for (final item in items) {
      final unitCents = (item.product.price * 100).round();
      final qty = item.quantity < 1 ? 1 : item.quantity;
      amountCents += unitCents * qty;

      final desc = item.product.description.trim();
      final safeDesc = desc.isEmpty
          ? item.product.name.trim()
          : (desc.length > 180 ? desc.substring(0, 180) : desc);

      paymobItems.add(<String, dynamic>{
        'name': item.product.name.trim().isEmpty
            ? 'Breakfast Item'
            : item.product.name.trim(),
        'amount': unitCents,
        'description': safeDesc,
        'quantity': qty,
      });
    }

    final payload = <String, dynamic>{
      'amount': amountCents,
      'currency': 'EGP',
      'payment_methods': <int>[integrationId],
      'items': paymobItems,
      'billing_data': <String, dynamic>{
        'apartment': 'NA',
        'first_name': name.firstName,
        'last_name': name.lastName,
        'street': safeStreet,
        'building': 'NA',
        'phone_number': normalizedPhone,
        'city': 'Egypt',
        'country': 'EG',
        'email': email.trim(),
        'floor': 'NA',
        'state': 'Egypt',
      },
      'customer': <String, dynamic>{
        'first_name': name.firstName,
        'last_name': name.lastName,
        'email': email.trim(),
      },
      'special_reference': '${orderId}--$attemptId',
      'extras': <String, dynamic>{'order_id': orderId, 'attempt_id': attemptId},
    };

    final notify = notificationUrl?.trim() ?? '';
    if (notify.isNotEmpty) {
      payload['notification_url'] = notify;
    }

    final redirect = redirectionUrl?.trim() ?? '';
    if (redirect.isNotEmpty) {
      payload['redirection_url'] = redirect;
    }

    return payload;
  }

  /// Creates a Paymob checkout session either via the configured backend
  /// server (`PAYMOB_API_BASE_URL`) or directly against Paymob's test
  /// Intention API when running in direct test mode.
  Future<PaymobCheckoutSession> createCheckoutSession({
    required String orderId,
    required String customerName,
    required String email,
    required String phone,
    required String address,
    required List<CartItem> items,
    required String paymentMethod,
  }) async {
    final attemptId = DateTime.now().millisecondsSinceEpoch.toString();

    if (PaymobConfig.hasBackend) {
      return _createViaBackend(
        orderId: orderId,
        attemptId: attemptId,
        customerName: customerName,
        email: email,
        phone: phone,
        address: address,
        items: items,
        paymentMethod: paymentMethod,
      );
    }

    if (PaymobConfig.isLiveSecretKey) {
      throw Exception(
        'Live Paymob secret keys must stay on the backend server. '
        'Pass PAYMOB_API_BASE_URL instead of a live secret key.',
      );
    }

    if (PaymobConfig.canRunDirectTestMode) {
      return _createViaDirectTestIntention(
        orderId: orderId,
        attemptId: attemptId,
        customerName: customerName,
        email: email,
        phone: phone,
        address: address,
        items: items,
        paymentMethod: paymentMethod,
      );
    }

    throw Exception(
      'Paymob is not configured. Run with --dart-define-from-file=.env '
      '(test mode) or --dart-define=PAYMOB_API_BASE_URL=<server_url>.',
    );
  }

  Future<PaymobCheckoutSession> _createViaBackend({
    required String orderId,
    required String attemptId,
    required String customerName,
    required String email,
    required String phone,
    required String address,
    required List<CartItem> items,
    required String paymentMethod,
  }) async {
    final base = PaymobConfig.apiBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.parse('$base/create-payment');

    final serializedItems = items.map((item) {
      return <String, dynamic>{
        'product_id': item.product.id,
        'name': item.product.name,
        'description': item.product.description,
        'price': item.product.price,
        'quantity': item.quantity,
      };
    }).toList();

    final response = await http
        .post(
          uri,
          headers: const <String, String>{'Content-Type': 'application/json'},
          body: jsonEncode(<String, dynamic>{
            'order_id': orderId,
            'attempt_id': attemptId,
            'customer_name': customerName.trim(),
            'email': email.trim(),
            'phone': normalizePhone(phone),
            'address': address.trim(),
            'payment_method': paymentMethod,
            'items': serializedItems,
          }),
        )
        .timeout(const Duration(seconds: 40));

    final dynamic decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('Invalid response from payment server.');
    }

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception(
        decoded['detail']?.toString() ?? 'Could not create Paymob payment.',
      );
    }

    final rawUrl = decoded['checkout_url']?.toString() ?? '';
    final checkoutUri = Uri.tryParse(rawUrl);

    if (checkoutUri == null ||
        checkoutUri.scheme != 'https' ||
        checkoutUri.host.isEmpty) {
      throw Exception('Invalid Paymob checkout URL from server.');
    }

    return PaymobCheckoutSession(
      checkoutUri: checkoutUri,
      intentionId: decoded['intention_id']?.toString(),
      paymobOrderId: decoded['paymob_order_id']?.toString(),
      attemptId: attemptId,
      usedDirectTestMode: false,
    );
  }

  Future<PaymobCheckoutSession> _createViaDirectTestIntention({
    required String orderId,
    required String attemptId,
    required String customerName,
    required String email,
    required String phone,
    required String address,
    required List<CartItem> items,
    required String paymentMethod,
  }) async {
    final integrationId = PaymobConfig.integrationIdFor(paymentMethod);
    if (integrationId <= 0) {
      throw Exception(
        'No Paymob integration ID is configured for $paymentMethod.',
      );
    }

    final payload = buildIntentionPayload(
      orderId: orderId,
      attemptId: attemptId,
      customerName: customerName,
      email: email,
      phone: phone,
      address: address,
      items: items,
      integrationId: integrationId,
      notificationUrl: PaymobConfig.notificationUrl,
      redirectionUrl: PaymobConfig.redirectionUrl,
    );

    final response = await http
        .post(
          Uri.parse(PaymobConfig.intentionEndpoint),
          headers: <String, String>{
            'Authorization': 'Token ${PaymobConfig.secretKey.trim()}',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 40));

    final dynamic decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('Invalid response from Paymob.');
    }

    if (response.statusCode != 200 && response.statusCode != 201) {
      final detail = decoded['detail']?.toString() ?? decoded.toString();
      throw Exception('Paymob error (${response.statusCode}): $detail');
    }

    final clientSecret = decoded['client_secret']?.toString() ?? '';
    if (clientSecret.isEmpty) {
      throw Exception('Paymob did not return a client_secret.');
    }

    final checkoutUri = PaymobConfig.buildUnifiedCheckoutUri(
      publicKey: PaymobConfig.publicKey.trim(),
      clientSecret: clientSecret,
    );

    return PaymobCheckoutSession(
      checkoutUri: checkoutUri,
      intentionId: decoded['id']?.toString(),
      paymobOrderId: decoded['intention_order_id']?.toString(),
      attemptId: attemptId,
      usedDirectTestMode: true,
    );
  }
}
