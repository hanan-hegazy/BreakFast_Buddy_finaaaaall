import 'dart:async';

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:breakfast_buddy/core/constants/app_colors.dart';
import 'package:breakfast_buddy/core/services/product_service.dart';
import 'package:breakfast_buddy/core/services/rec_event_service.dart';
import 'package:breakfast_buddy/core/services/recommendation_stats_service.dart';
import 'package:breakfast_buddy/models/product_model.dart';
import 'package:breakfast_buddy/widgets/product_card.dart';

/// "Goes well with this": the products usually ordered together with
/// [productIds], read from the single stats/item_pairs document.
///
/// It shows nothing at all when that document is missing, empty or refused
/// by the rules, so a screen never breaks over a suggestion.
class GoesWellWith extends StatefulWidget {
  const GoesWellWith({
    super.key,
    required this.productIds,
    required this.surface,
    required this.onOpenProduct,
    required this.onAddToCart,
    this.title = 'Goes well with this',
    this.subtitle = 'What people usually order with it',
    this.horizontalPadding = 0,
  });

  final List<String> productIds;

  /// Recorded on every event so the rows can be measured separately.
  final String surface;

  final void Function(ProductModel product) onOpenProduct;
  final void Function(ProductModel product) onAddToCart;

  final String title;
  final String subtitle;
  final double horizontalPadding;

  @override
  State<GoesWellWith> createState() => _GoesWellWithState();
}

class _GoesWellWithState extends State<GoesWellWith> {
  final RecommendationStatsService _statsService =
      RecommendationStatsService();
  final RecEventService _events = RecEventService();

  Future<List<ProductModel>>? _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(GoesWellWith oldWidget) {
    super.didUpdateWidget(oldWidget);

    // The cart changes as the customer adds things, so the row has to be
    // built for the products that are there now.
    if (!setEquals(
      oldWidget.productIds.toSet(),
      widget.productIds.toSet(),
    )) {
      setState(() {
        _future = _load();
      });
    }
  }

  Future<List<ProductModel>> _load() async {
    try {
      final stats = await _statsService.load();

      if (stats == null) return const <ProductModel>[];

      final suggestions = stats.suggestionsFor(widget.productIds);

      if (suggestions.isEmpty) return const <ProductModel>[];

      final catalog = await const ProductService()
          .getAllAvailableProducts()
          .first;

      final productsById = <String, ProductModel>{
        for (final product in catalog) product.id: product,
      };

      final items = <ProductModel>[];

      for (final suggestion in suggestions) {
        final product = productsById[suggestion.id];

        if (product != null) items.add(product);
      }

      if (items.isNotEmpty) {
        unawaited(
          _events.logImpression(
            surface: widget.surface,
            itemIds: items.map((product) => product.id).toList(),
            bucket: RecEventService.bucketNone,
          ),
        );
      }

      return items;
    } catch (_) {
      return const <ProductModel>[];
    }
  }

  void _logClick(ProductModel product, String event) {
    unawaited(
      _events.logClick(
        surface: widget.surface,
        itemId: product.id,
        bucket: RecEventService.bucketNone,
        event: event,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<ProductModel>>(
      future: _future,
      builder: (context, snapshot) {
        final items = snapshot.data ?? const <ProductModel>[];

        if (items.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                widget.horizontalPadding,
                22,
                widget.horizontalPadding,
                12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.title,
                    style: GoogleFonts.outfit(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryBrown,
                    ),
                  ),
                  Text(
                    widget.subtitle,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      color: AppColors.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 275,
              child: ListView.separated(
                padding: EdgeInsets.symmetric(
                  horizontal: widget.horizontalPadding,
                ),
                scrollDirection: Axis.horizontal,
                itemCount: items.length,
                separatorBuilder: (_, __) {
                  return const SizedBox(width: 14);
                },
                itemBuilder: (context, index) {
                  final product = items[index];

                  return SizedBox(
                    width: 190,
                    child: GestureDetector(
                      onTap: () {
                        _logClick(product, RecEventService.eventClick);
                        widget.onOpenProduct(product);
                      },
                      child: ProductCard(
                        product: product,
                        onAddToCart: () {
                          _logClick(product, RecEventService.eventAddToCart);
                          widget.onAddToCart(product);
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
