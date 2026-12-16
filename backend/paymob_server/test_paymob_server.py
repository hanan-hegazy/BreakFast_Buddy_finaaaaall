import hashlib
import hmac
import unittest

from main import (
    build_webhook_hmac_message,
    extract_firestore_order_id,
    normalize_phone,
    split_name,
    verify_paymob_hmac,
)


class PaymobServerHelpersTest(unittest.TestCase):
    def test_hmac_verification_accepts_valid_and_rejects_tampered(self) -> None:
        secret = "TEST_HMAC_SECRET_0123456789ABCDEF"
        obj = {
            "amount_cents": 9500,
            "created_at": "2026-12-14T15:00:00.000000",
            "currency": "EGP",
            "error_occured": False,
            "has_parent_transaction": False,
            "id": 987654321,
            "integration_id": 6103352,
            "is_3d_secure": True,
            "is_auth": False,
            "is_capture": False,
            "is_refunded": False,
            "is_standalone_payment": True,
            "is_voided": False,
            "order": {"id": 677488115, "merchant_order_id": "ord_abc123--1700000000"},
            "owner": 123456,
            "pending": False,
            "source_data": {
                "pan": "2346",
                "sub_type": "MasterCard",
                "type": "card",
            },
            "success": True,
        }
        msg = build_webhook_hmac_message(obj).encode("utf-8")
        sig = hmac.new(secret.encode("utf-8"), msg, hashlib.sha512).hexdigest()

        self.assertTrue(verify_paymob_hmac(obj, sig, secret))
        tampered = dict(obj, amount_cents=100)
        self.assertFalse(verify_paymob_hmac(tampered, sig, secret))

    def test_extract_firestore_order_id(self) -> None:
        self.assertEqual(
            extract_firestore_order_id(
                {"order": {"merchant_order_id": "orderXYZ--1765720000"}}
            ),
            "orderXYZ",
        )
        self.assertEqual(
            extract_firestore_order_id(
                {"payment_key_claims": {"extra": {"order_id": "orderFromExtra"}}}
            ),
            "orderFromExtra",
        )

    def test_phone_and_name_normalization(self) -> None:
        self.assertEqual(normalize_phone("01012345678"), "+201012345678")
        self.assertEqual(normalize_phone("+20 101-234-5678"), "+201012345678")
        self.assertEqual(split_name("Ahmed"), ("Ahmed", "Customer"))
        self.assertEqual(split_name("Ahmed El Khatib"), ("Ahmed", "El Khatib"))


if __name__ == "__main__":
    unittest.main()
