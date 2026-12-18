import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:breakfast_buddy/core/services/apriori.dart';
import 'package:breakfast_buddy/core/services/personal_recommendation_service.dart';
import 'package:breakfast_buddy/core/services/rec_event_service.dart';
import 'package:breakfast_buddy/core/services/recommendation_engine.dart';
import 'package:breakfast_buddy/models/product_model.dart';
import 'package:breakfast_buddy/providers/cart_provider.dart';
import 'package:breakfast_buddy/widgets/recommendation_rail.dart';

typedef _Result = ({List<ProductModel> products, bool fromRules});

/// Apriori recommendations from the customer's history and cart.
class RecommendedForYou extends StatefulWidget {
  const RecommendedForYou({
    super.key,
    required this.onOpenProduct,
    required this.onAddToCart,
  });

  final void Function(ProductModel product) onOpenProduct;
  final void Function(ProductModel product) onAddToCart;

  @override
  State<RecommendedForYou> createState() => _RecommendedForYouState();
}

class _RecommendedForYouState extends State<RecommendedForYou> {
  final _events = RecEventService();
  Set<String>? _cartIds;
  Future<_Result>? _future;

  Future<_Result> _load(Set<String> cart) async {
    final db = FirebaseFirestore.instance;
    final uid = FirebaseAuth.instance.currentUser?.uid;

    final stats = await db.collection('stats').doc('association_rules').get();
    final data = stats.data() ?? const <String, dynamic>{};

    final orders = uid == null
        ? null
        : await db.collection('orders').where('userId', isEqualTo: uid).get();

    final catalog = await db.collection('products').get();

    final products = {
      for (final d in catalog.docs) d.id: ProductModel.fromMap(d.id, d.data()),
    };

    final picks = pickRecommendations(
      rules: [
        for (final r in (data['rules'] as List? ?? const []))
          AssociationRule(
            antecedent: Set<String>.from(r['antecedent']),
            consequent: Set<String>.from(r['consequent']),
            support: (r['support'] as num).toDouble(),
            confidence: (r['confidence'] as num).toDouble(),
            lift: (r['lift'] as num).toDouble(),
          ),
      ],
      popular: List<String>.from(data['popular'] ?? const []),
      purchased: {
        for (final d in orders?.docs ?? [])
          if (isSuccessfulOrder(d.data()))
            for (final i in (d.data()['items'] as List? ?? const []))
              '${i['productId']}',
      },
      cart: cart,
      available: {
        for (final p in products.values)
          if (p.isAvailable) p.id,
      },
    );

    return (
      products: [
        for (final id in picks.ids)
          if (products[id] != null) products[id]!,
      ],
      fromRules: picks.fromRules,
    );
  }

  void _log(String event, String id) => unawaited(
    _events.logClick(
      surface: 'home_recommended',
      itemId: id,
      bucket: RecEventService.bucketNone,
      event: event,
    ),
  );

  @override
  Widget build(BuildContext context) {
    // Reload when the set of products in the cart changes.
    final cart = context.watch<CartProvider>().items.keys.toSet();

    if (_cartIds == null || !setEquals(cart, _cartIds)) {
      _cartIds = cart;
      _future = _load(cart);
    }

    return FutureBuilder<_Result>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError) {
          debugPrint('Recommendations failed: ${snapshot.error}');

          return Center(
            child: TextButton(
              onPressed: () => setState(() => _future = _load(cart)),
              child: const Text('Could not load recommendations. Retry'),
            ),
          );
        }

        final result = snapshot.data!;

        if (result.products.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Text('No recommendations yet.'),
          );
        }

        unawaited(
          _events.logImpression(
            surface: 'home_recommended',
            itemIds: [for (final p in result.products) p.id],
            bucket: RecEventService.bucketNone,
          ),
        );

        return RecommendationRailView(
          title: result.fromRules ? 'Recommended for You' : 'Popular Right Now',
          subtitle: result.fromRules
              ? 'Based on your orders and cart'
              : 'What other customers order most',
          data: PersonalRecommendations(
            items: [
              for (final p in result.products)
                RecommendedProduct(product: p, score: 0, reason: p.name),
            ],
            isColdStart: false,
            subCategoryOptions: const [],
            selectedSubCategories: const {},
          ),
          onOpenProduct: (p) {
            _log(RecEventService.eventClick, p.id);
            widget.onOpenProduct(p);
          },
          onAddToCart: (p) {
            _log(RecEventService.eventAddToCart, p.id);
            widget.onAddToCart(p);
          },
        );
      },
    );
  }
}
