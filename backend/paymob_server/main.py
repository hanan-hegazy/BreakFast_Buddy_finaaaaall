"""Paymob Egypt (Intention API + Webhook) FastAPI server for Breakfast Buddy.

Endpoints:
  GET  /health          Health check and configuration summary (no secrets)
  POST /create-payment  Creates a Paymob Intention and returns Unified Checkout URL
  POST /paymob/webhook  Verifies 20-field HMAC-SHA512 and updates Firestore order
  GET  /paymob/return   Branded completion page for browser redirects
"""

from __future__ import annotations

import hashlib
import hmac
import html
import os
import time
from pathlib import Path
from typing import Any

import httpx
from dotenv import load_dotenv
from fastapi import FastAPI, HTTPException, Query, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import HTMLResponse
from pydantic import BaseModel, Field

load_dotenv(Path(__file__).resolve().parent / ".env")

PAYMOB_INTENTION_URL = "https://accept.paymob.com/v1/intention/"
PAYMOB_UNIFIED_CHECKOUT_URL = "https://accept.paymob.com/unifiedcheckout/"

PAYMOB_HMAC_FIELDS = (
    "amount_cents",
    "created_at",
    "currency",
    "error_occured",
    "has_parent_transaction",
    "id",
    "integration_id",
    "is_3d_secure",
    "is_auth",
    "is_capture",
    "is_refunded",
    "is_standalone_payment",
    "is_voided",
    "order.id",
    "owner",
    "pending",
    "source_data.pan",
    "source_data.sub_type",
    "source_data.type",
    "success",
)


def _stringify_hmac_value(value: Any) -> str:
    if value is None:
        return ""
    if isinstance(value, bool):
        return "true" if value else "false"
    return str(value)


def build_webhook_hmac_message(obj: dict[str, Any]) -> str:
    """Concatenates Paymob's 20 transaction fields in the official order."""
    order = obj.get("order")
    source_data = obj.get("source_data")
    values = [
        obj.get("amount_cents"),
        obj.get("created_at"),
        obj.get("currency"),
        obj.get("error_occured"),
        obj.get("has_parent_transaction"),
        obj.get("id"),
        obj.get("integration_id"),
        obj.get("is_3d_secure"),
        obj.get("is_auth"),
        obj.get("is_capture"),
        obj.get("is_refunded"),
        obj.get("is_standalone_payment"),
        obj.get("is_voided"),
        order.get("id") if isinstance(order, dict) else order,
        obj.get("owner"),
        obj.get("pending"),
        source_data.get("pan") if isinstance(source_data, dict) else None,
        source_data.get("sub_type") if isinstance(source_data, dict) else None,
        source_data.get("type") if isinstance(source_data, dict) else None,
        obj.get("success"),
    ]
    return "".join(_stringify_hmac_value(v) for v in values)


def verify_paymob_hmac(obj: dict[str, Any], received_hmac: str, secret: str) -> bool:
    received = (received_hmac or "").strip().lower()
    key = (secret or "").strip()
    if not received or not key:
        return False
    message = build_webhook_hmac_message(obj).encode("utf-8")
    expected = hmac.new(key.encode("utf-8"), message, hashlib.sha512).hexdigest()
    return hmac.compare_digest(expected, received)


def extract_firestore_order_id(obj: dict[str, Any]) -> str:
    """Extracts our Firestore orderId from Paymob webhook transaction object."""
    payment_key_claims = obj.get("payment_key_claims")
    if isinstance(payment_key_claims, dict):
        extra = payment_key_claims.get("extra")
        if isinstance(extra, dict) and extra.get("order_id"):
            return str(extra["order_id"]).strip()

    order = obj.get("order")
    if isinstance(order, dict):
        merchant_order_id = str(order.get("merchant_order_id") or "").strip()
        if merchant_order_id:
            return merchant_order_id.split("--", 1)[0]

    return ""


def normalize_phone(raw_phone: str) -> str:
    cleaned = "".join(ch for ch in (raw_phone or "") if ch not in " -()").strip()
    if not cleaned:
        return "+201000000000"
    if cleaned.startswith("+"):
        return cleaned
    if cleaned.startswith("00"):
        return "+" + cleaned[2:]
    if cleaned.startswith("20") and len(cleaned) >= 12:
        return "+" + cleaned
    if cleaned.startswith("0"):
        return "+2" + cleaned
    return "+20" + cleaned


def split_name(full_name: str) -> tuple[str, str]:
    parts = [p for p in (full_name or "").strip().split() if p]
    if not parts:
        return ("Breakfast", "Customer")
    if len(parts) == 1:
        return (parts[0], "Customer")
    return (parts[0], " ".join(parts[1:]))


def _init_firestore():
    cred_path = os.getenv("FIREBASE_SERVICE_ACCOUNT_PATH", "").strip()
    if not cred_path or not Path(cred_path).exists():
        return None
    try:
        import firebase_admin
        from firebase_admin import credentials, firestore

        if not firebase_admin._apps:
            firebase_admin.initialize_app(credentials.Certificate(cred_path))
        return firestore.client()
    except Exception as exc:
        print(f"[paymob_server] Firestore Admin init skipped: {exc}")
        return None


db = _init_firestore()

app = FastAPI(title="Breakfast Buddy Paymob Server", version="1.0.0")
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)


class PaymentItem(BaseModel):
    product_id: str = ""
    name: str
    description: str = ""
    price: float = Field(gt=0)
    quantity: int = Field(default=1, ge=1)


class CreatePaymentRequest(BaseModel):
    order_id: str
    customer_name: str
    email: str
    phone: str
    address: str = "Egypt"
    payment_method: str = "Card"
    attempt_id: str | None = None
    items: list[PaymentItem] = Field(default_factory=list)


def _get_integration_id(payment_method: str) -> int:
    if payment_method == "Mobile Wallet":
        raw = os.getenv("PAYMOB_WALLET_INTEGRATION_ID", "0").strip()
    else:
        raw = os.getenv("PAYMOB_CARD_INTEGRATION_ID", "0").strip()
    try:
        value = int(raw)
    except ValueError:
        value = 0
    if value <= 0:
        raise HTTPException(
            status_code=500,
            detail=f"Paymob integration ID is not configured for {payment_method}.",
        )
    return value


def _load_items_from_firestore(order_id: str) -> list[PaymentItem]:
    if db is None:
        return []
    snap = db.collection("orders").document(order_id).get()
    if not snap.exists:
        return []
    data = snap.to_dict() or {}
    loaded: list[PaymentItem] = []
    for raw in data.get("items") or []:
        if not isinstance(raw, dict):
            continue
        price = float(raw.get("price") or 0)
        qty = max(1, int(raw.get("quantity") or 1))
        if price <= 0:
            continue
        loaded.append(
            PaymentItem(
                product_id=str(raw.get("productId") or ""),
                name=str(raw.get("productName") or "Breakfast Item"),
                description=str(raw.get("description") or ""),
                price=price,
                quantity=qty,
            )
        )
    return loaded


@app.get("/health")
def health() -> dict[str, Any]:
    secret = os.getenv("PAYMOB_SECRET_KEY", "").strip()
    return {
        "status": "ok",
        "mode": "test" if "_sk_test_" in secret else ("live" if secret else "unconfigured"),
        "firestore_connected": db is not None,
        "card_integration_configured": bool(os.getenv("PAYMOB_CARD_INTEGRATION_ID", "").strip()),
        "wallet_integration_configured": bool(os.getenv("PAYMOB_WALLET_INTEGRATION_ID", "").strip()),
    }


@app.post("/create-payment")
async def create_payment(req: CreatePaymentRequest, request: Request) -> dict[str, Any]:
    secret_key = os.getenv("PAYMOB_SECRET_KEY", "").strip()
    public_key = os.getenv("PAYMOB_PUBLIC_KEY", "").strip()
    if not secret_key or not public_key:
        raise HTTPException(status_code=500, detail="PAYMOB_SECRET_KEY or PAYMOB_PUBLIC_KEY missing.")

    items = req.items or _load_items_from_firestore(req.order_id)
    if not items:
        raise HTTPException(status_code=400, detail="Order has no payable items.")

    integration_id = _get_integration_id(req.payment_method)
    attempt_id = (req.attempt_id or str(int(time.time() * 1000))).strip()
    first_name, last_name = split_name(req.customer_name)

    paymob_items: list[dict[str, Any]] = []
    amount_cents = 0
    for item in items:
        unit_cents = round(item.price * 100)
        amount_cents += unit_cents * item.quantity
        desc = (item.description or item.name).strip()[:180]
        paymob_items.append(
            {
                "name": item.name.strip() or "Breakfast Item",
                "amount": unit_cents,
                "description": desc,
                "quantity": item.quantity,
            }
        )

    notification_url = os.getenv("PAYMOB_NOTIFICATION_URL", "").strip()
    redirection_url = os.getenv("PAYMOB_REDIRECTION_URL", "").strip()
    if not redirection_url:
        base_url = str(request.base_url).rstrip("/")
        redirection_url = f"{base_url}/paymob/return"

    payload: dict[str, Any] = {
        "amount": amount_cents,
        "currency": "EGP",
        "payment_methods": [integration_id],
        "items": paymob_items,
        "billing_data": {
            "apartment": "NA",
            "first_name": first_name,
            "last_name": last_name,
            "street": req.address.strip() or "NA",
            "building": "NA",
            "phone_number": normalize_phone(req.phone),
            "city": "Egypt",
            "country": "EG",
            "email": req.email.strip(),
            "floor": "NA",
            "state": "Egypt",
        },
        "customer": {
            "first_name": first_name,
            "last_name": last_name,
            "email": req.email.strip(),
        },
        "special_reference": f"{req.order_id}--{attempt_id}",
        "extras": {"order_id": req.order_id, "attempt_id": attempt_id},
        "redirection_url": redirection_url,
    }
    if notification_url:
        payload["notification_url"] = notification_url

    async with httpx.AsyncClient(timeout=30.0) as client:
        resp = await client.post(
            PAYMOB_INTENTION_URL,
            headers={
                "Authorization": f"Token {secret_key}",
                "Content-Type": "application/json",
            },
            json=payload,
        )

    if resp.status_code not in (200, 201):
        raise HTTPException(
            status_code=502,
            detail=f"Paymob intention error ({resp.status_code}): {resp.text}",
        )

    data = resp.json()
    client_secret = data.get("client_secret", "")
    if not client_secret:
        raise HTTPException(status_code=502, detail="Paymob did not return client_secret.")

    checkout_url = (
        f"{PAYMOB_UNIFIED_CHECKOUT_URL}"
        f"?publicKey={public_key}&clientSecret={client_secret}"
    )

    intention_id = data.get("id")
    paymob_order_id = data.get("intention_order_id")

    if db is not None:
        try:
            from firebase_admin import firestore

            db.collection("orders").document(req.order_id).update(
                {
                    "paymobIntentionId": intention_id,
                    "paymobOrderId": str(paymob_order_id) if paymob_order_id else None,
                    "paymobAttemptId": attempt_id,
                    "updatedAt": firestore.SERVER_TIMESTAMP,
                }
            )
        except Exception as exc:
            print(f"[paymob_server] Could not update order metadata: {exc}")

    return {
        "checkout_url": checkout_url,
        "intention_id": intention_id,
        "paymob_order_id": paymob_order_id,
        "attempt_id": attempt_id,
    }


@app.post("/paymob/webhook")
async def paymob_webhook(
    request: Request,
    hmac_query: str = Query(default="", alias="hmac"),
) -> dict[str, Any]:
    body = await request.json()
    obj = body.get("obj") if isinstance(body, dict) else None
    if not isinstance(obj, dict):
        raise HTTPException(status_code=400, detail="Missing transaction obj.")

    hmac_secret = os.getenv("PAYMOB_HMAC_SECRET", "").strip()
    received_hmac = hmac_query or str(body.get("hmac") or "")
    if hmac_secret and not verify_paymob_hmac(obj, received_hmac, hmac_secret):
        raise HTTPException(status_code=401, detail="Invalid Paymob HMAC signature.")

    order_id = extract_firestore_order_id(obj)
    success = bool(obj.get("success"))
    pending = bool(obj.get("pending"))
    payment_status = "paid" if success else ("pending" if pending else "failed")
    transaction_id = str(obj.get("id") or "")
    paymob_order = obj.get("order")
    paymob_order_id = (
        str(paymob_order.get("id"))
        if isinstance(paymob_order, dict) and paymob_order.get("id") is not None
        else None
    )

    if db is not None and order_id:
        from firebase_admin import firestore

        db.collection("orders").document(order_id).update(
            {
                "paymentStatus": payment_status,
                "transactionId": transaction_id or None,
                "paymobOrderId": paymob_order_id,
                "updatedAt": firestore.SERVER_TIMESTAMP,
            }
        )

    return {
        "received": True,
        "order_id": order_id,
        "payment_status": payment_status,
        "transaction_id": transaction_id,
    }


@app.get("/paymob/return", response_class=HTMLResponse)
def paymob_return(
    success: str = "false",
    pending: str = "false",
    tx_id: str = Query(default="", alias="id"),
) -> str:
    is_paid = success.lower() == "true"
    is_pending = pending.lower() == "true"
    title = (
        "Payment Approved"
        if is_paid
        else ("Payment Pending" if is_pending else "Payment Not Completed")
    )
    subtitle = (
        "You can return to Breakfast Buddy now."
        if is_paid
        else "Return to Breakfast Buddy to check or retry your order."
    )
    safe_tx = html.escape(tx_id)
    tx_line = f"<p style='color:#6b4f3a;font-size:13px;'>Transaction ID: <b>{safe_tx}</b></p>" if safe_tx else ""
    return f"""<!doctype html>
<html>
<head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>{title} - Breakfast Buddy</title></head>
<body style="font-family:system-ui,sans-serif;background:#fff8f0;display:flex;align-items:center;justify-content:center;min-height:100vh;margin:0;padding:24px;">
  <div style="background:#fff;border:1px solid #f2dfc8;border-radius:20px;padding:28px;max-width:380px;text-align:center;">
    <h2 style="color:#4a2c1d;margin:0 0 10px;">{title}</h2>
    <p style="color:#7d6657;font-size:14px;line-height:1.6;">{subtitle}</p>
    {tx_line}
  </div>
</body>
</html>"""
