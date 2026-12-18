# Breakfast Buddy

A breakfast ordering app for a small breakfast shop: a customer app (menu, cart,
checkout with cash on delivery, weekly plan, favorites, order history and a
personalized recommendation rail) and an admin app (products, categories,
orders, users, analytics and the switches that keep the recommender's data
fresh). Built with Flutter and Firebase (Authentication and Cloud Firestore).

The interesting part of the project is the recommendation work: the app learns
what to suggest from real orders, and it does that without ever letting a
customer device read another customer's order.

---

## 1. What the app does

### Customer side (`lib/User_pages/`)

| Screen | What it does |
| --- | --- |
| Onboarding, login, register, forgot password | Email and password sign in through Firebase Auth. The role in `users/{uid}` decides where the app opens. |
| Home | Search, the featured banner, category chips, "Available This Morning", and the **You Might Love** rail (section 3). |
| Categories, products | Browse by category, filter, open a product. |
| Product details | Price, description, quantity, add to cart, and the **Goes well with this** row (section 3.3). |
| Cart | Quantities, totals, and **Complete your breakfast**, the same pair data in cart form. |
| Review order, order success | Delivery details, Cash on Delivery or online payment via Paymob (Card / Mobile Wallet), order creation. See `docs/paymob-setup.md`. |
| My Orders, order details | History, status tracking, and the star rating for the products of a delivered order (section 3.5). |
| Planner | A weekly breakfast plan per day. |
| Favorites | Saved products. |
| My Usual Breakfast, Smart Meal Combos | What the customer orders most, and combos mined from real orders with Apriori. |
| Notifications | Order status updates written by the admin side. |
| Profile | Account details, delivery address and phone. |

### Admin side (`lib/Admin_pages/`)

Dashboard with counts and revenue, product and category management (create,
edit, image URL, availability), order management with status changes (which
notify the customer), user list and user details, analytics charts, and the
admin profile screen with the one-tap tools:

- **Add sample menu**: 5 categories and 20 products with image links, fixed
  document ids, safe to run twice.
- **Add demo orders**: a handful of delivered orders so the combo mining and
  the pair statistics have something to learn from.
- **Rebuild recommendations**: rebuilds `stats/item_pairs` and
  `stats/order_signals` from the newest 500 orders, and recomputes the product
  rating averages from `ratings`. This is the only write path for the
  aggregate documents.

---

## 2. Architecture in one paragraph

Flutter talks to Cloud Firestore directly, with no backend in between: no Cloud
Functions, no server. Every rule that would normally live on a server lives in
`firestore.rules` instead, and every aggregate that would normally be computed
by a server is computed once by the admin app and stored as one small document
that clients read. That keeps the free-tier project viable and keeps customer
data out of other customers' hands.

---

## 3. The recommendation system, end to end

### 3.1 The "You Might Love" rail

`PersonalRecommendationService` builds the rail on the home screen. It mixes
five signals that the app already stores:

1. **What this customer ordered before** (their own delivered orders, read from
   `orders` with a `userId` filter, which the rules allow).
2. **What goes with their current cart**, from the association counts in the
   training data.
3. **Their favorites** (`users/{uid}/favorites`).
4. **Their weekly plan** (`users/{uid}/planner`, matched by product name).
5. **What is popular in the last 30 days**, from the training data.

`RecommendationScorer` turns those into one score per product, keeps at most two
products per sub category so the rail is not five kinds of pastry, and attaches
the reason that carried the most weight: *You order it often*, *Goes with what
is in your cart*, *Saved in your favorites*, *From your weekly plan*,
*Popular today*.

A customer with no orders, favorites or plan is a cold start: the rail offers
sub category chips ("New here? Pick what you like and we will start from there")
and saves the picks to `users/{uid}/preferences/recommendations`.

### 3.2 The A/B bucket

`RailExperiment` hashes the user id with FNV-1a into one of two arms:
`personalized` or `popularity`. The hash is stable across runs and devices
(Dart's `String.hashCode` is not), so a customer never moves between arms. The
arm is recorded on every event so the two can be compared later. Turning
`RailExperiment.enabled` off puts everybody in the personalized arm.

### 3.3 "Goes well with this" pairs

The admin rebuild mines pairs from the newest 500 **successful** orders
(cancelled, pending, failed or refunded orders are skipped, and so are the
`demo_customer` demo orders whenever real orders exist) with a minimum count of
two. A partner is kept only when its **lift is above 1**, so a product that is
in almost every order is not suggested next to everything. The rebuild also
runs automatically (best effort) when an admin marks an order delivered or
cancelled. It writes one document, `stats/item_pairs`, holding every product's
usual partners with count, confidence and lift. `GoesWellWith` reads that one document and
shows the row on the product page and in the cart. No customer device ever
reads the `orders` collection to build it, and the row simply stays hidden when
the document is missing or empty.

### 3.4 `stats/order_signals`, and why customers never read orders

The rail needs to know what is popular and what is usually ordered together,
which used to mean reading up to 500 order documents from the customer device.
Under least-privilege rules that read is refused, and allowing it would hand
every customer the names, phones and addresses of every other customer.

So the admin rebuild writes a second document, `stats/order_signals`: every
order reduced to `{items: [productId, ...], at: timestamp}`, plus the product
names, and nothing about who ordered it. `OrderTrainingDataLoader` reads that
document first and only falls back to the orders collection when it does not
exist yet (which is the admin's own path). Personalization therefore works for
every customer while `orders` stays readable only by the customer who placed the
order and by an admin.

### 3.5 Events and ratings

- `rec_events`: one document per **impression**, **click** or **add to cart** on
  a recommendation surface (`home_rail`, `product_goes_well`, `cart_goes_well`),
  with the A/B bucket. Impressions are de-duplicated per surface, bucket and set
  of products, so a rebuild of the same rail is not a second look. Every write
  is best effort: a refused write never breaks a screen.
- `ratings`: one document per customer and product (`{uid}_{productId}`) with 1
  to 5 stars. The write runs in a transaction that also moves
  `ratingSum`/`ratingCount`/`ratingAvg` on the product. If the rules refuse the
  product part, the rating itself is still saved and the admin rebuild
  recomputes the averages later.

Model training is deliberately offline: export `rec_events` and `ratings`, fit a
model in Python, write the result back as a per-customer list. The app captures
the data that makes that possible but does not fit a model on the device.

---

## 4. Data model

| Collection | Contents | Written by | Rules |
| --- | --- | --- | --- |
| `users/{uid}` | Profile: name, email, phone, address, `role` | The customer (own document), admin | Owner reads and updates everything except `role` and `uid`; only an admin may change those. A new profile may only be created with `role == 'customer'`. |
| `users/{uid}/cart/{productId}` | Cart line | Owner | Owner only (admin may read). |
| `users/{uid}/favorites/{productId}` | Favorite | Owner | Owner only (admin may read). |
| `users/{uid}/planner/{day}` | Weekly plan entry | Owner | Owner only (admin may read). |
| `users/{uid}/preferences/{document}` | Cold-start sub category picks | Owner | Owner only (admin may read). |
| `users/{uid}/fcmTokens/{tokenId}` | Device FCM registration tokens | Owner | Owner only (admin may read). |
| `users/{uid}/notifications/{id}` | Order status messages | Admin | Owner reads and may only change `isRead`; admin writes. |
| `analytics/{document}` | Admin dashboard summary (optional Python job) | Admin | Admin only. |
| `categories/{id}` | Menu categories | Admin | Read for signed-in users, write admin. |
| `products/{id}` | Menu items, `isAvailable`, rating averages | Admin; customers only the three rating fields | Read for signed-in users. Update is admin, or a customer changing **only** `ratingSum`, `ratingCount`, `ratingAvg`. |
| `orders/{id}` | One order with its items | Customer creates their own (`status` and `paymentStatus` must be `pending`); admin updates status | Read by the owner or an admin. Never readable by another customer, and the query must carry a `userId` filter to pass the rules. |
| `stats/item_pairs` | Pair statistics for the "goes well" rows | Admin rebuild | Read for signed-in users, write admin. |
| `stats/order_signals` | Orders reduced to product ids and dates | Admin rebuild | Read for signed-in users, write admin. |
| `rec_events/{id}` | Impressions, clicks, add to cart | The customer's device | Create only, with `userId == request.auth.uid` and a known event name; read admin; no update or delete. |
| `ratings/{uid_productId}` | 1 to 5 stars per customer and product | The customer's device | Create/update own with 1 to 5 stars, read own or admin, delete admin. |

Everything not listed is denied by the catch-all rule at the bottom of
`firestore.rules`.

---

## 5. Local setup from a clean clone

Prerequisites: Flutter (Dart 3.9.2 or newer; the project was built and tested
with Flutter 3.50.3), Node.js for the Firebase CLI, and a Firebase project with
**Authentication (email/password)** and **Cloud Firestore** enabled.

```bash
git clone https://github.com/hanan-hegazy/Breakfast_Buddy2.git
cd Breakfast_Buddy2
flutter pub get
```

Point the app at your project: `lib/firebase_options.dart` is generated by the
FlutterFire CLI (`flutterfire configure`). It currently holds the
`breakfast-buddy-174f1` project's options. For Android push notifications
(`firebase_messaging`), also place `google-services.json` from the Firebase
console into `android/app/google-services.json` (the Gradle config applies the
`google-services` plugin automatically when that file is present).

### Running against the emulator suite

`firebase.json` configures the Auth emulator (9099), Firestore (8080) and the
emulator UI. Nothing here touches a live project.

```bash
firebase emulators:start --only auth,firestore --project demo-breakfast-buddy
```

Then run the app against it. The build flag switches the app to a demo project
id and points Auth and Firestore at the emulators:

```bash
flutter run -d chrome --dart-define=FIREBASE_EMULATOR=true
```

Optional overrides, all defaulted: `FIREBASE_EMULATOR_HOST` (`localhost`),
`FIREBASE_AUTH_EMULATOR_PORT` (9099), `FIREBASE_FIRESTORE_EMULATOR_PORT` (8080).
A normal build without `FIREBASE_EMULATOR` behaves exactly as before and talks
to the real project.

To fill the emulator with something to look at: sign in, open the admin Profile
screen and use **Add sample menu**, then **Add demo orders**, then **Rebuild
recommendations**. The rebuild is what creates `stats/item_pairs` and
`stats/order_signals`; until it runs, the "goes well" rows stay hidden and the
rail has only the customer's own signals to work from.

### Making an admin

Create the account through the app, then set `role` to `admin` on its
`users/{uid}` document in the Firebase console. The rules do not let a client
set or change `role`, which is the point.

---

## 6. Deploying the rules and indexes

```bash
firebase deploy --only firestore --project breakfast-buddy-174f1
```

That deploys `firestore.rules` and `firestore.indexes.json` (`.firebaserc`
already names the project as the default, so `--project` is optional). The rules
are the part that makes the recommendation data work in production: until they
are deployed, writes to `rec_events` and `ratings` are refused, the rating on a
product cannot move, and the "goes well" rows stay hidden. The app degrades
quietly in all three cases instead of breaking a screen.

`firestore.indexes.json` is empty on purpose: the training read is a single
field order (`createdAt` descending), and every other read is by document id or
by a single equality filter, none of which needs a composite index.

---

## 7. Tests

```bash
flutter test
```

34 tests in `test/`, all pure Dart with no Firestore:

| File | Covers |
| --- | --- |
| `recommendation_scorer_test.dart` | The scoring, the reasons, the two-per-sub-category cap, the A/B arms, the cold start. |
| `item_pair_stats_test.dart` | Pair counting, the minimum count, the suggestions, the map round trip. |
| `apriori_test.dart` | Support and confidence thresholds, rule ordering, `recommendFor`. |
| `order_training_data_test.dart` | The `stats/order_signals` document: pairs, dates, names and suggestions survive the round trip, and the document carries no customer detail. |
| `rail_experiment_test.dart` | The stable FNV-1a bucket. |
| `rating_totals_test.dart` | The running average when a customer rates, re-rates, or when a rating is recomputed from scratch. |

---

## 8. Repo layout

```
lib/
  main.dart                 app entry: Firebase init, role routing, theme
  firebase_options.dart     generated FlutterFire options
  core/
    constants/              colours
    services/               Firestore access and the recommendation engine
      personal_recommendation_service.dart   the rail
      recommendation_scorer.dart             scoring and reasons
      rail_experiment.dart                   the A/B bucket
      recommendation_service.dart            combos (Apriori)
      apriori.dart                           the rule miner
      order_training_data.dart               training data, and the
                                             stats/order_signals reader
      recommendation_stats_service.dart      the admin rebuild
      item_pair_stats.dart                   pair statistics
      rec_event_service.dart                 impressions, clicks, add to cart
      rating_service.dart, rating_totals.dart
      firebase_emulator.dart                 the FIREBASE_EMULATOR switch
      seed_service.dart                      sample menu and demo orders
      product_service.dart, category_service.dart, order_service.dart,
      favorites_service.dart, planner_service.dart, notification_service.dart,
      auth_service.dart, image_pick_service.dart
  models/                   product, category, order
  providers/                cart
  widgets/                  product card, the rail, goes well with, rating stars
  User_pages/               the customer app
  Admin_pages/              the admin app
  Shared/                   splash, onboarding, login, register
test/                       unit tests (section 7)
backend/paymob_server/      FastAPI server for Paymob Intention API & webhooks
docs/recommendation-data.md the data contract for the recommender
docs/paymob-setup.md        Paymob online payment setup (test & backend modes)
firestore.rules             security rules (section 4)
firebase.json, .firebaserc, firestore.indexes.json
```

---

## 9. Known limits

- **Model training is offline.** The app captures impressions, clicks and
  ratings; it does not fit a collaborative filtering model on the device.
- **The rules must be deployed** before any of this works against a live
  project. The app tolerates missing rules by staying quiet, which also means a
  silent failure looks like "no recommendations yet" rather than an error.
- **The aggregates are only as fresh as the last rebuild.** `stats/item_pairs`
  and `stats/order_signals` change only when an admin taps **Rebuild
  recommendations**; there is no scheduled job, because the project has no
  Cloud Functions.
- **No composite indexes** are defined, so any future query that filters on one
  field and orders by another will need one added to `firestore.indexes.json`.
- **Local setup was verified against the emulator suite, not against a live
  Firebase project.** The rules, the emulator run and the app build were all
  exercised; deploying to `breakfast-buddy-174f1` and pointing the app at it has
  not been done from here.
