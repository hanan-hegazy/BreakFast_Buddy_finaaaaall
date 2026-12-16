import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:breakfast_buddy/core/services/order_training_data.dart';
import 'package:breakfast_buddy/core/services/rail_experiment.dart';
import 'package:breakfast_buddy/core/services/recommendation_scorer.dart';
import 'package:breakfast_buddy/models/product_model.dart';

/// One recommended product, ready for the UI.
class RecommendedProduct {
  final ProductModel product;
  final double score;

  /// Why it is here, for example "Goes with what is in your cart".
  final String reason;

  const RecommendedProduct({
    required this.product,
    required this.score,
    required this.reason,
  });
}

/// What the "You Might Love" rail shows.
class PersonalRecommendations {
  final List<RecommendedProduct> items;

  /// True when the customer has no orders, favorites or plan yet, so the
  /// rail is built from popularity and the kinds they pick.
  final bool isColdStart;

  /// The sub categories the customer can pick from (only used when the
  /// rail has nothing to learn from yet).
  final List<String> subCategoryOptions;

  final Set<String> selectedSubCategories;

  /// Which arm of the A/B test this customer is in: "personalized" or
  /// "popularity". Recorded with every event so the two can be compared.
  final String bucket;

  const PersonalRecommendations({
    required this.items,
    required this.isColdStart,
    required this.subCategoryOptions,
    required this.selectedSubCategories,
    this.bucket = RailExperiment.personalized,
  });

  static const PersonalRecommendations empty = PersonalRecommendations(
    items: <RecommendedProduct>[],
    isColdStart: false,
    subCategoryOptions: <String>[],
    selectedSubCategories: <String>{},
  );
}

/// Builds the personalized rail in the home screen.
///
/// It mixes five signals the app already stores, and nothing here writes
/// to Firestore except the optional sub category picks:
/// - what this customer ordered before (their own delivered orders),
/// - what is in their cart right now, together with what is usually
///   ordered with it (from the association rules over all orders),
/// - their favorites,
/// - their weekly plan,
/// - what is popular in the last 30 days.
class PersonalRecommendationService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final OrderTrainingDataLoader _trainingLoader = OrderTrainingDataLoader.instance;
  final RecommendationScorer _scorer = const RecommendationScorer();

  static const int defaultLimit = 6;
  static const int maxPerSubCategory = 2;
  static const int popularityWindowDays = 30;

  Future<PersonalRecommendations> recommend({
    required List<ProductModel> catalog,
    Set<String> cartProductIds = const <String>{},
    int limit = defaultLimit,
  }) async {
    final available = catalog.where((product) => product.isAvailable).toList();

    if (available.isEmpty) return PersonalRecommendations.empty;

    final training = await _trainingLoader.load();
    final userId = _auth.currentUser?.uid;
    final bucket = RailExperiment.bucketFor(userId);
    final signals = await _loadUserSignals(userId, available);

    final coOccurrence = <String, double>{};
    training.suggestionsFor(cartProductIds).forEach((id, value) {
      coOccurrence[id] = value;
    });

    final popularity = <String, int>{};
    for (final product in available) {
      popularity[product.id] = training.countInLastDays(
        product.id,
        popularityWindowDays,
      );
    }

    final result = _scorer.score(
      RecommendationInputs(
        candidates: <RecommendationCandidate>[
          for (final product in available)
            RecommendationCandidate(
              id: product.id,
              subCategory: product.subCategory,
              categoryId: product.categoryId,
            ),
        ],
        cartIds: cartProductIds,
        favoriteIds: signals.favoriteIds,
        ownOrderCounts: signals.ownOrderCounts,
        lastOrderedAt: signals.lastOrderedAt,
        plannerCounts: signals.plannerCounts,
        coOccurrence: coOccurrence,
        popularityCounts: popularity,
        preferredSubCategories: signals.preferredSubCategories,
        now: DateTime.now(),
        limit: limit,
        maxPerSubCategory: maxPerSubCategory,
        forcePopularity: !RailExperiment.isPersonalized(bucket),
      ),
    );

    final productsById = <String, ProductModel>{
      for (final product in available) product.id: product,
    };

    final items = <RecommendedProduct>[];

    for (final scored in result.items) {
      final product = productsById[scored.id];

      if (product == null) continue;

      items.add(
        RecommendedProduct(
          product: product,
          score: scored.score,
          reason: scored.reason,
        ),
      );
    }

    return PersonalRecommendations(
      items: items,
      isColdStart: result.isColdStart,
      subCategoryOptions: _subCategoryOptions(available),
      selectedSubCategories: signals.preferredSubCategories,
      bucket: bucket,
    );
  }

  /// Saves the kinds the customer picked, so the rail has something to
  /// start from before the first order.
  Future<void> savePreferredSubCategories(Set<String> subCategories) async {
    final user = _auth.currentUser;

    if (user == null) return;

    await _firestore
        .collection('users')
        .doc(user.uid)
        .collection('preferences')
        .doc('recommendations')
        .set({
      'subCategories': subCategories.toList()..sort(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<_UserSignals> _loadUserSignals(
    String? userId,
    List<ProductModel> catalog,
  ) async {
    if (userId == null) return _UserSignals.empty;

    final userDocument = _firestore.collection('users').doc(userId);

    // Started together so the rail waits for one round trip, not four.
    final favoritesFuture = _safeQuery(
      () => userDocument.collection('favorites').get(),
    );
    final ordersFuture = _safeQuery(
      () => _firestore
          .collection('orders')
          .where('userId', isEqualTo: userId)
          .limit(200)
          .get(),
    );
    final plannerFuture = _safeQuery(
      () => userDocument.collection('planner').get(),
    );
    final preferencesFuture = _safeDocument(
      () => userDocument
          .collection('preferences')
          .doc('recommendations')
          .get(),
    );

    final favorites = await favoritesFuture;
    final orders = await ordersFuture;
    final planner = await plannerFuture;
    final preferences = await preferencesFuture;

    final favoriteIds = <String>{};

    if (favorites != null) {
      for (final doc in favorites.docs) {
        final id = (doc.data()['productId'] ?? doc.id).toString().trim();

        if (id.isNotEmpty) favoriteIds.add(id);
      }
    }

    final ownOrderCounts = <String, int>{};
    final lastOrderedAt = <String, DateTime?>{};

    if (orders != null) {
      for (final doc in orders.docs) {
        final data = doc.data();
        final status = (data['status'] ?? '').toString();

        if (status == OrderTrainingData.cancelledStatus) continue;

        final createdAt = (data['createdAt'] as Timestamp?)?.toDate();
        final rawItems = (data['items'] as List<dynamic>?) ?? const <dynamic>[];
        final seen = <String>{};

        for (final item in rawItems.whereType<Map<String, dynamic>>()) {
          final id = (item['productId'] ?? '').toString().trim();

          if (id.isEmpty || !seen.add(id)) continue;

          if (status == OrderTrainingData.deliveredStatus) {
            ownOrderCounts[id] = (ownOrderCounts[id] ?? 0) + 1;
          }

          if (createdAt != null) {
            final previous = lastOrderedAt[id];

            if (previous == null || createdAt.isAfter(previous)) {
              lastOrderedAt[id] = createdAt;
            }
          }
        }
      }
    }

    final plannerCounts = <String, int>{};

    if (planner != null) {
      // The planner stores product names, so map them back to ids.
      final idByName = <String, String>{
        for (final product in catalog)
          product.name.trim().toLowerCase(): product.id,
      };

      for (final doc in planner.docs) {
        final rawNames =
            (doc.data()['productNames'] as List<dynamic>?) ?? const <dynamic>[];
        final seen = <String>{};

        for (final name in rawNames.whereType<String>()) {
          final id = idByName[name.trim().toLowerCase()];

          if (id == null || !seen.add(id)) continue;

          plannerCounts[id] = (plannerCounts[id] ?? 0) + 1;
        }
      }
    }

    final preferredSubCategories = <String>{};

    if (preferences != null && preferences.exists) {
      final rawPicks = (preferences.data()?['subCategories'] as List<dynamic>?) ??
          const <dynamic>[];

      for (final pick in rawPicks.whereType<String>()) {
        final trimmed = pick.trim();

        if (trimmed.isNotEmpty) preferredSubCategories.add(trimmed);
      }
    }

    return _UserSignals(
      favoriteIds: favoriteIds,
      ownOrderCounts: ownOrderCounts,
      lastOrderedAt: lastOrderedAt,
      plannerCounts: plannerCounts,
      preferredSubCategories: preferredSubCategories,
    );
  }

  List<String> _subCategoryOptions(List<ProductModel> catalog) {
    final options = <String>{};

    for (final product in catalog) {
      final subCategory = product.subCategory.trim();

      if (subCategory.isNotEmpty) options.add(subCategory);
    }

    final sorted = options.toList()..sort();

    return sorted;
  }

  Future<QuerySnapshot<Map<String, dynamic>>?> _safeQuery(
    Future<QuerySnapshot<Map<String, dynamic>>> Function() read,
  ) async {
    try {
      return await read();
    } catch (_) {
      return null;
    }
  }

  Future<DocumentSnapshot<Map<String, dynamic>>?> _safeDocument(
    Future<DocumentSnapshot<Map<String, dynamic>>> Function() read,
  ) async {
    try {
      return await read();
    } catch (_) {
      return null;
    }
  }
}

class _UserSignals {
  final Set<String> favoriteIds;
  final Map<String, int> ownOrderCounts;
  final Map<String, DateTime?> lastOrderedAt;
  final Map<String, int> plannerCounts;
  final Set<String> preferredSubCategories;

  const _UserSignals({
    required this.favoriteIds,
    required this.ownOrderCounts,
    required this.lastOrderedAt,
    required this.plannerCounts,
    required this.preferredSubCategories,
  });

  static const _UserSignals empty = _UserSignals(
    favoriteIds: <String>{},
    ownOrderCounts: <String, int>{},
    lastOrderedAt: <String, DateTime?>{},
    plannerCounts: <String, int>{},
    preferredSubCategories: <String>{},
  );
}
