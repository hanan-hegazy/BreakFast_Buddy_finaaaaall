# Recommendation data, and the Firestore setup it needs

The recommender keeps everything it learns in three small places, so the app
never reads the whole `orders` collection on the customer's device.

| Where | What | Who writes it |
| --- | --- | --- |
| `stats/item_pairs` | One document: for every product, the products usually ordered with it (count, confidence, lift). | Admin, from **Profile → Rebuild recommendations** |
| `stats/order_signals` | One document: anonymized orders (`items`, `at`, `productNames`) so customers never read the `orders` collection. | Admin, from **Profile → Rebuild recommendations** |
| `rec_events` | One document per impression, click or add to cart on a recommendation surface. | The customer's device, best effort |
| `ratings` | One document per customer and product (`{uid}_{productId}`), with 1 to 5 stars. | The customer's device, best effort |
| `products` | `ratingSum`, `ratingCount`, `ratingAvg` kept up to date. | Same write as the rating; the admin rebuild also recomputes them |

## What has to exist in Firestore

### Collections

`stats`, `rec_events` and `ratings` are created on first write; nothing has to
be created by hand.

### Rules

The security rules live in `firestore.rules` in the repository root and must be
deployed to the Firebase project:

```bash
firebase deploy --only firestore --project breakfast-buddy-174f1
```

Until `firestore.rules` is deployed, writes to `stats/*`, `rec_events`,
`ratings`, `users/{uid}/fcmTokens`, and product rating fields may be refused
depending on your existing console rules. Nothing crashes when recommendation
writes are refused: the "goes well with" rows stay hidden, no events are
recorded, and a star tap shows "Could not save your rating."

### Indexes

None are needed. The training read is a single-field order
(`createdAt` descending) and every other read is by document id.

## Running it

1. Sign in as the admin, open **Profile**, tap **Rebuild recommendations**.
   It rebuilds `stats/item_pairs` and `stats/order_signals` from the newest 500
   orders (cancelled orders are skipped; demo orders are excluded whenever real
   orders exist, and used only as a fallback on fresh demo databases with no
   real orders yet) and recomputes the product rating averages.
2. The customer app then shows "Goes well with this" on a product page and
   "Complete your breakfast" in the cart, both read from that one document.
3. Rows stay hidden until the document exists and has at least one pair seen
   in two orders.

## What is deliberately not in the app

Training a real collaborative filtering model is offline work: export
`rec_events` and `ratings`, fit the model in Python, and write the result
back as a per-customer list. The app captures the data that makes that
possible (who was shown what, what they tapped, what they rated) but does not
fit a model on the device.
