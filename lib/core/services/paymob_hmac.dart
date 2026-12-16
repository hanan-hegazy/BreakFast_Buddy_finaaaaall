/// Pure-Dart Paymob HMAC-SHA512 verifier and redirect callback parser.
///
/// Kept free of Flutter and Firebase imports so it is directly unit testable
/// and works identically across Dart VM and Web.
library;

import 'dart:convert';
import 'dart:typed_data';

enum PaymobPaymentOutcomeStatus { paid, pending, failed, cancelled }

class PaymobCallbackOutcome {
  final PaymobPaymentOutcomeStatus status;
  final String? transactionId;
  final String? paymobOrderId;
  final bool hmacVerified;
  final String message;

  const PaymobCallbackOutcome({
    required this.status,
    required this.message,
    this.transactionId,
    this.paymobOrderId,
    this.hmacVerified = false,
  });

  bool get isPaid => status == PaymobPaymentOutcomeStatus.paid;
}

class PaymobHmac {
  const PaymobHmac._();

  /// Official Paymob 20-field order for GET redirect query callbacks.
  static const List<String> redirectFields = <String>[
    'amount_cents',
    'created_at',
    'currency',
    'error_occured',
    'has_parent_transaction',
    'id',
    'integration_id',
    'is_3d_secure',
    'is_auth',
    'is_capture',
    'is_refunded',
    'is_standalone_payment',
    'is_voided',
    'order',
    'owner',
    'pending',
    'source_data.pan',
    'source_data.sub_type',
    'source_data.type',
    'success',
  ];

  /// Concatenates Paymob redirect query parameters in the official 20-field order.
  static String buildRedirectMessage(Map<String, String> queryParams) {
    final buffer = StringBuffer();
    for (final field in redirectFields) {
      buffer.write(queryParams[field] ?? '');
    }
    return buffer.toString();
  }

  /// Concatenates Paymob POST webhook `obj` transaction fields in the official order.
  static String buildWebhookMessage(Map<String, dynamic> obj) {
    final order = obj['order'];
    final sourceData = obj['source_data'];

    String stringify(dynamic value) {
      if (value == null) return '';
      if (value is bool) return value ? 'true' : 'false';
      return value.toString();
    }

    final values = <dynamic>[
      obj['amount_cents'],
      obj['created_at'],
      obj['currency'],
      obj['error_occured'],
      obj['has_parent_transaction'],
      obj['id'],
      obj['integration_id'],
      obj['is_3d_secure'],
      obj['is_auth'],
      obj['is_capture'],
      obj['is_refunded'],
      obj['is_standalone_payment'],
      obj['is_voided'],
      order is Map ? order['id'] : order,
      obj['owner'],
      obj['pending'],
      sourceData is Map ? sourceData['pan'] : null,
      sourceData is Map ? sourceData['sub_type'] : null,
      sourceData is Map ? sourceData['type'] : null,
      obj['success'],
    ];

    final buffer = StringBuffer();
    for (final value in values) {
      buffer.write(stringify(value));
    }
    return buffer.toString();
  }

  static bool verifyRedirectParams(
    Map<String, String> queryParams,
    String hmacSecret,
  ) {
    final received = (queryParams['hmac'] ?? '').trim().toLowerCase();
    if (received.isEmpty || hmacSecret.trim().isEmpty) return false;

    final expected = hmacSha512Hex(
      key: hmacSecret.trim(),
      message: buildRedirectMessage(queryParams),
    );
    return _constantTimeEquals(expected, received);
  }

  static bool verifyWebhookTransaction(
    Map<String, dynamic> obj,
    String receivedHmac,
    String hmacSecret,
  ) {
    final received = receivedHmac.trim().toLowerCase();
    if (received.isEmpty || hmacSecret.trim().isEmpty) return false;

    final expected = hmacSha512Hex(
      key: hmacSecret.trim(),
      message: buildWebhookMessage(obj),
    );
    return _constantTimeEquals(expected, received);
  }

  /// Computes lowercase hex HMAC-SHA512 (RFC 2104 + FIPS 180-4).
  static String hmacSha512Hex({required String key, required String message}) {
    const blockSize = 128;
    var keyBytes = Uint8List.fromList(utf8.encode(key));

    if (keyBytes.length > blockSize) {
      keyBytes = _sha512(keyBytes);
    }

    final paddedKey = Uint8List(blockSize)
      ..setRange(0, keyBytes.length, keyBytes);
    final outerPad = Uint8List(blockSize);
    final innerPad = Uint8List(blockSize);

    for (var i = 0; i < blockSize; i++) {
      outerPad[i] = paddedKey[i] ^ 0x5c;
      innerPad[i] = paddedKey[i] ^ 0x36;
    }

    final msgBytes = utf8.encode(message);
    final innerInput = Uint8List(blockSize + msgBytes.length)
      ..setRange(0, blockSize, innerPad)
      ..setRange(blockSize, blockSize + msgBytes.length, msgBytes);
    final innerHash = _sha512(innerInput);

    final outerInput = Uint8List(blockSize + innerHash.length)
      ..setRange(0, blockSize, outerPad)
      ..setRange(blockSize, blockSize + innerHash.length, innerHash);
    final digest = _sha512(outerInput);

    final hex = StringBuffer();
    for (final byte in digest) {
      hex.write(byte.toRadixString(16).padLeft(2, '0'));
    }
    return hex.toString();
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  static final BigInt _mask64 = BigInt.parse('ffffffffffffffff', radix: 16);

  static final List<BigInt> _initialH = <BigInt>[
    BigInt.parse('6a09e667f3bcc908', radix: 16),
    BigInt.parse('bb67ae8584caa73b', radix: 16),
    BigInt.parse('3c6ef372fe94f82b', radix: 16),
    BigInt.parse('a54ff53a5f1d36f1', radix: 16),
    BigInt.parse('510e527fade682d1', radix: 16),
    BigInt.parse('9b05688c2b3e6c1f', radix: 16),
    BigInt.parse('1f83d9abfb41bd6b', radix: 16),
    BigInt.parse('5be0cd19137e2179', radix: 16),
  ];

  static final List<BigInt> _k = <BigInt>[
    BigInt.parse('428a2f98d728ae22', radix: 16),
    BigInt.parse('7137449123ef65cd', radix: 16),
    BigInt.parse('b5c0fbcfec4d3b2f', radix: 16),
    BigInt.parse('e9b5dba58189dbbc', radix: 16),
    BigInt.parse('3956c25bf348b538', radix: 16),
    BigInt.parse('59f111f1b605d019', radix: 16),
    BigInt.parse('923f82a4af194f9b', radix: 16),
    BigInt.parse('ab1c5ed5da6d8118', radix: 16),
    BigInt.parse('d807aa98a3030242', radix: 16),
    BigInt.parse('12835b0145706fbe', radix: 16),
    BigInt.parse('243185be4ee4b28c', radix: 16),
    BigInt.parse('550c7dc3d5ffb4e2', radix: 16),
    BigInt.parse('72be5d74f27b896f', radix: 16),
    BigInt.parse('80deb1fe3b1696b1', radix: 16),
    BigInt.parse('9bdc06a725c71235', radix: 16),
    BigInt.parse('c19bf174cf692694', radix: 16),
    BigInt.parse('e49b69c19ef14ad2', radix: 16),
    BigInt.parse('efbe4786384f25e3', radix: 16),
    BigInt.parse('0fc19dc68b8cd5b5', radix: 16),
    BigInt.parse('240ca1cc77ac9c65', radix: 16),
    BigInt.parse('2de92c6f592b0275', radix: 16),
    BigInt.parse('4a7484aa6ea6e483', radix: 16),
    BigInt.parse('5cb0a9dcbd41fbd4', radix: 16),
    BigInt.parse('76f988da831153b5', radix: 16),
    BigInt.parse('983e5152ee66dfab', radix: 16),
    BigInt.parse('a831c66d2db43210', radix: 16),
    BigInt.parse('b00327c898fb213f', radix: 16),
    BigInt.parse('bf597fc7beef0ee4', radix: 16),
    BigInt.parse('c6e00bf33da88fc2', radix: 16),
    BigInt.parse('d5a79147930aa725', radix: 16),
    BigInt.parse('06ca6351e003826f', radix: 16),
    BigInt.parse('142929670a0e6e70', radix: 16),
    BigInt.parse('27b70a8546d22ffc', radix: 16),
    BigInt.parse('2e1b21385c26c926', radix: 16),
    BigInt.parse('4d2c6dfc5ac42aed', radix: 16),
    BigInt.parse('53380d139d95b3df', radix: 16),
    BigInt.parse('650a73548baf63de', radix: 16),
    BigInt.parse('766a0abb3c77b2a8', radix: 16),
    BigInt.parse('81c2c92e47edaee6', radix: 16),
    BigInt.parse('92722c851482353b', radix: 16),
    BigInt.parse('a2bfe8a14cf10364', radix: 16),
    BigInt.parse('a81a664bbc423001', radix: 16),
    BigInt.parse('c24b8b70d0f89791', radix: 16),
    BigInt.parse('c76c51a30654be30', radix: 16),
    BigInt.parse('d192e819d6ef5218', radix: 16),
    BigInt.parse('d69906245565a910', radix: 16),
    BigInt.parse('f40e35855771202a', radix: 16),
    BigInt.parse('106aa07032bbd1b8', radix: 16),
    BigInt.parse('19a4c116b8d2d0c8', radix: 16),
    BigInt.parse('1e376c085141ab53', radix: 16),
    BigInt.parse('2748774cdf8eeb99', radix: 16),
    BigInt.parse('34b0bcb5e19b48a8', radix: 16),
    BigInt.parse('391c0cb3c5c95a63', radix: 16),
    BigInt.parse('4ed8aa4ae3418acb', radix: 16),
    BigInt.parse('5b9cca4f7763e373', radix: 16),
    BigInt.parse('682e6ff3d6b2b8a3', radix: 16),
    BigInt.parse('748f82ee5defb2fc', radix: 16),
    BigInt.parse('78a5636f43172f60', radix: 16),
    BigInt.parse('84c87814a1f0ab72', radix: 16),
    BigInt.parse('8cc702081a6439ec', radix: 16),
    BigInt.parse('90befffa23631e28', radix: 16),
    BigInt.parse('a4506cebde82bde9', radix: 16),
    BigInt.parse('bef9a3f7b2c67915', radix: 16),
    BigInt.parse('c67178f2e372532b', radix: 16),
    BigInt.parse('ca273eceea26619c', radix: 16),
    BigInt.parse('d186b8c721c0c207', radix: 16),
    BigInt.parse('eada7dd6cde0eb1e', radix: 16),
    BigInt.parse('f57d4f7fee6ed178', radix: 16),
    BigInt.parse('06f067aa72176fba', radix: 16),
    BigInt.parse('0a637dc5a2c898a6', radix: 16),
    BigInt.parse('113f9804bef90dae', radix: 16),
    BigInt.parse('1b710b35131c471b', radix: 16),
    BigInt.parse('28db77f523047d84', radix: 16),
    BigInt.parse('32caab7b40c72493', radix: 16),
    BigInt.parse('3c9ebe0a15c9bebc', radix: 16),
    BigInt.parse('431d67c49c100d4c', radix: 16),
    BigInt.parse('4cc5d4becb3e42b6', radix: 16),
    BigInt.parse('597f299cfc657e2a', radix: 16),
    BigInt.parse('5fcb6fab3ad6faec', radix: 16),
    BigInt.parse('6c44198c4a475817', radix: 16),
  ];

  static BigInt _rotr64(BigInt x, int n) {
    return ((x >> n) | ((x << (64 - n)) & _mask64)) & _mask64;
  }

  static Uint8List _sha512(Uint8List data) {
    final bitLength = BigInt.from(data.length) * BigInt.from(8);
    final paddedLength = ((data.length + 17 + 127) ~/ 128) * 128;
    final padded = Uint8List(paddedLength)..setRange(0, data.length, data);
    padded[data.length] = 0x80;

    for (var i = 0; i < 16; i++) {
      final shift = (15 - i) * 8;
      padded[paddedLength - 16 + i] = ((bitLength >> shift) & BigInt.from(0xff))
          .toInt();
    }

    final h = List<BigInt>.from(_initialH);
    final w = List<BigInt>.filled(80, BigInt.zero);

    for (var offset = 0; offset < paddedLength; offset += 128) {
      for (var i = 0; i < 16; i++) {
        var word = BigInt.zero;
        for (var j = 0; j < 8; j++) {
          word = (word << 8) | BigInt.from(padded[offset + i * 8 + j]);
        }
        w[i] = word;
      }

      for (var i = 16; i < 80; i++) {
        final s0 =
            _rotr64(w[i - 15], 1) ^ _rotr64(w[i - 15], 8) ^ (w[i - 15] >> 7);
        final s1 =
            _rotr64(w[i - 2], 19) ^ _rotr64(w[i - 2], 61) ^ (w[i - 2] >> 6);
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & _mask64;
      }

      var a = h[0];
      var b = h[1];
      var c = h[2];
      var d = h[3];
      var e = h[4];
      var f = h[5];
      var g = h[6];
      var hh = h[7];

      for (var i = 0; i < 80; i++) {
        final s1 = _rotr64(e, 14) ^ _rotr64(e, 18) ^ _rotr64(e, 41);
        final ch = (e & f) ^ ((~e & _mask64) & g);
        final temp1 = (hh + s1 + ch + _k[i] + w[i]) & _mask64;
        final s0 = _rotr64(a, 28) ^ _rotr64(a, 34) ^ _rotr64(a, 39);
        final maj = (a & b) ^ (a & c) ^ (b & c);
        final temp2 = (s0 + maj) & _mask64;

        hh = g;
        g = f;
        f = e;
        e = (d + temp1) & _mask64;
        d = c;
        c = b;
        b = a;
        a = (temp1 + temp2) & _mask64;
      }

      h[0] = (h[0] + a) & _mask64;
      h[1] = (h[1] + b) & _mask64;
      h[2] = (h[2] + c) & _mask64;
      h[3] = (h[3] + d) & _mask64;
      h[4] = (h[4] + e) & _mask64;
      h[5] = (h[5] + f) & _mask64;
      h[6] = (h[6] + g) & _mask64;
      h[7] = (h[7] + hh) & _mask64;
    }

    final output = Uint8List(64);
    for (var i = 0; i < 8; i++) {
      for (var j = 0; j < 8; j++) {
        final shift = (7 - j) * 8;
        output[i * 8 + j] = ((h[i] >> shift) & BigInt.from(0xff)).toInt();
      }
    }
    return output;
  }
}

class PaymobCallbackParser {
  const PaymobCallbackParser._();

  /// Returns true when [uri] looks like Paymob redirecting back after checkout.
  static bool isCallbackUri(Uri uri, {String? redirectionUrl}) {
    final normalizedRedirection = redirectionUrl?.trim() ?? '';
    if (normalizedRedirection.isNotEmpty) {
      final target = Uri.tryParse(normalizedRedirection);
      if (target != null &&
          uri.host.isNotEmpty &&
          uri.host.toLowerCase() == target.host.toLowerCase() &&
          uri.path == target.path) {
        return true;
      }
    }

    final params = uri.queryParameters;
    final hasOutcomeKey =
        params.containsKey('success') &&
        (params.containsKey('id') ||
            params.containsKey('hmac') ||
            params.containsKey('order'));

    return hasOutcomeKey;
  }

  /// Parses Paymob's redirect query parameters and verifies HMAC when
  /// [hmacSecret] is provided.
  static PaymobCallbackOutcome parse(Uri uri, {String? hmacSecret}) {
    final params = uri.queryParameters;
    final success = (params['success'] ?? '').toLowerCase() == 'true';
    final pending = (params['pending'] ?? '').toLowerCase() == 'true';
    final transactionId = params['id']?.trim();
    final paymobOrderId = params['order']?.trim();
    final dataMessage = params['data.message']?.trim();

    final secret = hmacSecret?.trim() ?? '';
    var hmacVerified = false;

    if (secret.isNotEmpty && params.containsKey('hmac')) {
      hmacVerified = PaymobHmac.verifyRedirectParams(params, secret);
      if (!hmacVerified) {
        return PaymobCallbackOutcome(
          status: PaymobPaymentOutcomeStatus.failed,
          transactionId: transactionId,
          paymobOrderId: paymobOrderId,
          hmacVerified: false,
          message: 'Payment signature verification failed.',
        );
      }
    }

    if (success) {
      return PaymobCallbackOutcome(
        status: PaymobPaymentOutcomeStatus.paid,
        transactionId: transactionId,
        paymobOrderId: paymobOrderId,
        hmacVerified: hmacVerified,
        message: 'Payment approved.',
      );
    }

    if (pending) {
      return PaymobCallbackOutcome(
        status: PaymobPaymentOutcomeStatus.pending,
        transactionId: transactionId,
        paymobOrderId: paymobOrderId,
        hmacVerified: hmacVerified,
        message: 'Payment is still pending confirmation.',
      );
    }

    return PaymobCallbackOutcome(
      status: PaymobPaymentOutcomeStatus.failed,
      transactionId: transactionId,
      paymobOrderId: paymobOrderId,
      hmacVerified: hmacVerified,
      message: (dataMessage != null && dataMessage.isNotEmpty)
          ? dataMessage
          : 'Payment was declined or not completed.',
    );
  }
}
