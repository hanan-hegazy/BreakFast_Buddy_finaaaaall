import 'package:flutter_test/flutter_test.dart';

import 'package:breakfast_buddy/core/services/paymob_config.dart';
import 'package:breakfast_buddy/core/services/paymob_hmac.dart';

void main() {
  group('PaymobHmac', () {
    test('matches standard RFC 4231 HMAC-SHA512 test vector', () {
      // Standard RFC 4231 Case 2: key = "Jefe", data = "what do ya want for nothing?"
      final digest = PaymobHmac.hmacSha512Hex(
        key: 'Jefe',
        message: 'what do ya want for nothing?',
      );

      expect(
        digest,
        '164b7a7bfcf819e2e395fbe73b56e0a3'
        '87bd64222e831fd610270cd7ea250554'
        '9758bf75c05a994a6d034f65f8f0e6fd'
        'caeab1a34d4a6b4b636e070a38bce737',
      );
    });

    test(
      'verifies a valid 20-field Paymob redirect callback and rejects tampering',
      () {
        const secret = 'TEST_HMAC_SECRET_12345';
        final params = <String, String>{
          'amount_cents': '9500',
          'created_at': '2026-12-14T15:00:00.000000',
          'currency': 'EGP',
          'error_occured': 'false',
          'has_parent_transaction': 'false',
          'id': '987654321',
          'integration_id': '6103352',
          'is_3d_secure': 'true',
          'is_auth': 'false',
          'is_capture': 'false',
          'is_refunded': 'false',
          'is_standalone_payment': 'true',
          'is_voided': 'false',
          'order': '677488115',
          'owner': '123456',
          'pending': 'false',
          'source_data.pan': '2346',
          'source_data.sub_type': 'MasterCard',
          'source_data.type': 'card',
          'success': 'true',
        };

        final validHmac = PaymobHmac.hmacSha512Hex(
          key: secret,
          message: PaymobHmac.buildRedirectMessage(params),
        );

        final signedParams = <String, String>{...params, 'hmac': validHmac};
        expect(PaymobHmac.verifyRedirectParams(signedParams, secret), isTrue);

        final tampered = <String, String>{
          ...signedParams,
          'amount_cents': '100',
        };
        expect(PaymobHmac.verifyRedirectParams(tampered, secret), isFalse);
      },
    );

    test('parses Paymob redirect URI and verifies HMAC', () {
      const secret = 'TEST_HMAC_SECRET_12345';
      final params = <String, String>{
        'amount_cents': '3500',
        'created_at': '2026-12-14T15:10:00',
        'currency': 'EGP',
        'error_occured': 'false',
        'has_parent_transaction': 'false',
        'id': '555111',
        'integration_id': '6103352',
        'is_3d_secure': 'true',
        'is_auth': 'false',
        'is_capture': 'false',
        'is_refunded': 'false',
        'is_standalone_payment': 'true',
        'is_voided': 'false',
        'order': '777222',
        'owner': '42',
        'pending': 'false',
        'source_data.pan': '1111',
        'source_data.sub_type': 'Visa',
        'source_data.type': 'card',
        'success': 'true',
      };
      final sig = PaymobHmac.hmacSha512Hex(
        key: secret,
        message: PaymobHmac.buildRedirectMessage(params),
      );

      final uri = Uri.parse(
        PaymobConfig.defaultRedirectionUrl,
      ).replace(queryParameters: <String, String>{...params, 'hmac': sig});

      expect(
        PaymobCallbackParser.isCallbackUri(
          uri,
          redirectionUrl: PaymobConfig.defaultRedirectionUrl,
        ),
        isTrue,
      );

      final outcome = PaymobCallbackParser.parse(uri, hmacSecret: secret);
      expect(outcome.isPaid, isTrue);
      expect(outcome.hmacVerified, isTrue);
      expect(outcome.transactionId, '555111');
      expect(outcome.paymobOrderId, '777222');
    });
  });
}
