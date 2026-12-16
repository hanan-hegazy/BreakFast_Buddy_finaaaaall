# Paymob Online Payment Setup (Test & Backend Modes)

Breakfast Buddy supports online payments via **Paymob Egypt (Intention API + Unified Checkout)** for **Credit / Debit Cards** and **Mobile Wallets**.

> **Security:** Never commit `.env` files or real `PAYMOB_SECRET_KEY` / `PAYMOB_HMAC_SECRET` values to Git. `.env` is ignored in `.gitignore`.

---

## Mode 1 — Direct Test Mode (Fastest way to test without a backend server)

In test mode, the Flutter app calls Paymob's test Intention API directly using `--dart-define-from-file=.env`, opens Paymob Unified Checkout inside an in-app WebView (`PaymobCheckoutScreen`), and verifies the 20-field HMAC-SHA512 signature on the redirect callback.

> Live secret keys (`egy_sk_live_...`) are blocked on-device by `PaymobConfig.isLiveSecretKey`.

1. Copy `paymob.env.example` to `.env` in the repo root and put your Paymob **test** values:
   ```env
   PAYMOB_SECRET_KEY=egy_sk_test_...
   PAYMOB_PUBLIC_KEY=egy_pk_test_...
   PAYMOB_HMAC_SECRET=...
   PAYMOB_CARD_INTEGRATION_ID=6103352
   PAYMOB_WALLET_INTEGRATION_ID=
   PAYMOB_NOTIFICATION_URL=
   ```
   *(Note: Verify your Wallet Integration ID in **Paymob Dashboard → Developers → Payment Integrations**; leave `PAYMOB_WALLET_INTEGRATION_ID` blank if you only want Card checkout.)*

2. Run the app passing `.env`:
   ```bash
   flutter run --dart-define-from-file=.env
   ```

3. At checkout (**Review Your Order**), pick **Credit / Debit Card** (or **Mobile Wallet**) and tap **Place Order**. Paymob Unified Checkout opens inside the app.

---

## Mode 2 — Backend + Webhook Mode (Recommended for production)

The FastAPI server in `backend/paymob_server/` keeps `PAYMOB_SECRET_KEY` and `PAYMOB_HMAC_SECRET` off the mobile app and updates `orders/{orderId}.paymentStatus` in Firestore securely after verifying Paymob's server-to-server webhook.

1. Setup the Python backend:
   ```bash
   cd backend/paymob_server
   python -m venv .venv
   # Windows: .venv\Scripts\activate  |  macOS/Linux: source .venv/bin/activate
   pip install -r requirements.txt
   cp .env.example .env
   ```
2. Fill `.env` with your Paymob keys and (optionally) `FIREBASE_SERVICE_ACCOUNT_PATH` pointing to your Firebase Admin SDK JSON key.
3. Run the server:
   ```bash
   uvicorn main:app --host 0.0.0.0 --port 8000
   ```
4. Expose port `8000` (e.g. via ngrok or a deployed host), set `PAYMOB_NOTIFICATION_URL=https://<host>/paymob/webhook`, and run Flutter with:
   ```bash
   flutter run --dart-define=PAYMOB_API_BASE_URL=https://<host>
   ```

---

## Firestore Note

Under production `firestore.rules`, only admins (or the backend webhook using Firebase Admin SDK) may update `orders/{orderId}.paymentStatus`. In **Direct Test Mode** without a backend webhook, the app verifies Paymob's HMAC-signed redirect and completes the customer flow gracefully even if Firestore blocks the client-side status update; running the backend webhook updates `paymentStatus` to `paid` in Firestore automatically.
