import 'dart:async';

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import 'package:breakfast_buddy/core/constants/app_colors.dart';
import 'package:breakfast_buddy/core/services/personal_recommendation_service.dart';
import 'package:breakfast_buddy/core/services/product_service.dart';
import 'package:breakfast_buddy/core/services/rec_event_service.dart';
import 'package:breakfast_buddy/models/product_model.dart';
import 'package:breakfast_buddy/providers/cart_provider.dart';
import 'package:breakfast_buddy/widgets/product_card.dart';

/// The "You Might Love" rail on the home screen.
///
/// The products come from PersonalRecommendationService: the customer's
/// own orders, what goes with their cart, their favorites, their weekly
/// plan and what is popular. The rail rebuilds itself when the cart
/// changes, and a new customer is offered a few sub categories to start
/// from instead of an empty box.
class RecommendationRail extends StatefulWidget {
  const RecommendationRail({
    super.key,
    required this.onOpenProduct,
    required this.onAddToCart,
  });

  final void Function(ProductModel product) onOpenProduct;
  final void Function(ProductModel product) onAddToCart;

  @override
  State<RecommendationRail> createState() => _RecommendationRailState();
}

class _RecommendationRailState extends State<RecommendationRail> {
  final ProductService _productService = const ProductService();
  final PersonalRecommendationService _recommendationService =
      PersonalRecommendationService();
  final RecEventService _events = RecEventService();

  CartProvider? _cart;
  Set<String> _cartIds = <String>{};
  Future<PersonalRecommendations>? _future;
  bool _started = false;
  bool _savingPreferences = false;
  String? _loggedImpression;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final cart = context.read<CartProvider>();

    if (!identical(cart, _cart)) {
      _cart?.removeListener(_onCartChanged);
      _cart = cart;
      cart.addListener(_onCartChanged);
    }

    if (!_started) {
      _started = true;
      _cartIds = cart.items.keys.toSet();
      _future = _load();
    }
  }

  @override
  void dispose() {
    _cart?.removeListener(_onCartChanged);
    super.dispose();
  }

  void _onCartChanged() {
    final ids = _cart?.items.keys.toSet() ?? <String>{};

    if (setEquals(ids, _cartIds)) return;

    _cartIds = ids;

    if (!mounted) return;

    setState(() {
      _future = _load();
    });
  }

  Future<PersonalRecommendations> _load() async {
    try {
      final catalog = await _productService.getAllAvailableProducts().first;

      return await _recommendationService.recommend(
        catalog: catalog,
        cartProductIds: _cartIds,
      );
    } catch (_) {
      // The home screen must keep working even if the recommendations
      // cannot be built right now.
      return PersonalRecommendations.empty;
    }
  }

  // One impression per set of picks, so a rebuild of the same rail is not
  // counted as a second look.
  void _logImpression(PersonalRecommendations data) {
    final key =
        '${data.bucket}|${data.items.map((item) => item.product.id).join(',')}';

    if (key == _loggedImpression) return;

    _loggedImpression = key;

    unawaited(
      _events.logImpression(
        surface: RecEventService.surfaceHomeRail,
        itemIds: data.items.map((item) => item.product.id).toList(),
        bucket: data.bucket,
      ),
    );
  }

  Future<void> _toggleSubCategory(String subCategory, Set<String> current) async {
    final next = <String>{...current};

    if (!next.remove(subCategory)) next.add(subCategory);

    setState(() {
      _savingPreferences = true;
    });

    var failed = false;

    try {
      await _recommendationService.savePreferredSubCategories(next);
    } catch (_) {
      failed = true;
    }

    if (!mounted) return;

    setState(() {
      _savingPreferences = false;
      _future = _load();
    });

    if (failed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save your picks.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PersonalRecommendations>(
      future: _future,
      builder: (context, snapshot) {
        final isFirstLoad =
            snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData;

        if (isFirstLoad) {
          return const RecommendationRailLoading();
        }

        final data = snapshot.data;

        if (data == null || data.items.isEmpty) {
          return const SizedBox.shrink();
        }

        _logImpression(data);

        return RecommendationRailView(
          data: data,
          isSavingPreferences: _savingPreferences,
          onOpenProduct: (product) {
            unawaited(
              _events.logClick(
                surface: RecEventService.surfaceHomeRail,
                itemId: product.id,
                bucket: data.bucket,
              ),
            );
            widget.onOpenProduct(product);
          },
          onAddToCart: (product) {
            unawaited(
              _events.logClick(
                surface: RecEventService.surfaceHomeRail,
                itemId: product.id,
                bucket: data.bucket,
                event: RecEventService.eventAddToCart,
              ),
            );
            widget.onAddToCart(product);
          },
          onToggleSubCategory: (subCategory) {
            _toggleSubCategory(subCategory, data.selectedSubCategories);
          },
        );
      },
    );
  }
}

/// The rail while the first set of recommendations is being built.
class RecommendationRailLoading extends StatelessWidget {
  const RecommendationRailLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const RecommendationRailHeader(),
        const SizedBox(
          height: 275,
          child: Center(
            child: CircularProgressIndicator(color: AppColors.orange),
          ),
        ),
      ],
    );
  }
}

/// The rail itself. It takes the recommendations as data so it can be
/// rendered and tested without Firestore.
class RecommendationRailView extends StatelessWidget {
  const RecommendationRailView({
    super.key,
    required this.data,
    required this.onOpenProduct,
    required this.onAddToCart,
    this.onToggleSubCategory,
    this.isSavingPreferences = false,
    this.title = 'You Might Love',
    this.subtitle = 'Picks for your breakfast',
  });

  final String title;
  final String subtitle;
  final PersonalRecommendations data;
  final void Function(ProductModel product) onOpenProduct;
  final void Function(ProductModel product) onAddToCart;
  final void Function(String subCategory)? onToggleSubCategory;
  final bool isSavingPreferences;

  @override
  Widget build(BuildContext context) {
    final showChips = data.isColdStart && data.subCategoryOptions.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RecommendationRailHeader(title: title, subtitle: subtitle),
        if (showChips) _buildPreferenceChips(context),
        SizedBox(
          height: 275,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            scrollDirection: Axis.horizontal,
            itemCount: data.items.length,
            separatorBuilder: (_, __) {
              return const SizedBox(width: 14);
            },
            itemBuilder: (context, index) {
              final item = data.items[index];

              return SizedBox(
                width: 190,
                child: Semantics(
                  label: item.reason,
                  child: GestureDetector(
                    onTap: () {
                      onOpenProduct(item.product);
                    },
                    child: ProductCard(
                      product: item.product,
                      onAddToCart: () {
                        onAddToCart(item.product);
                      },
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // Shown only while the app knows nothing about the customer yet, so the
  // rail is not just the popular list in a different order.
  Widget _buildPreferenceChips(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: Text(
            'New here? Pick what you like and we will start from there.',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              color: AppColors.secondaryText,
            ),
          ),
        ),
        SizedBox(
          height: 38,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            scrollDirection: Axis.horizontal,
            itemCount: data.subCategoryOptions.length,
            separatorBuilder: (_, __) {
              return const SizedBox(width: 8);
            },
            itemBuilder: (context, index) {
              final option = data.subCategoryOptions[index];
              final selected = data.selectedSubCategories.contains(option);
              final onTap = onToggleSubCategory;

              return GestureDetector(
                onTap: isSavingPreferences || onTap == null
                    ? null
                    : () {
                        onTap(option);
                      },
                child: Container(
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: selected ? AppColors.peach : AppColors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: selected ? AppColors.orange : AppColors.inputBorder,
                    ),
                  ),
                  child: Text(
                    option,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryBrown,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 14),
      ],
    );
  }
}

class RecommendationRailHeader extends StatelessWidget {
  const RecommendationRailHeader({
    super.key,
    this.title = 'You Might Love',
    this.subtitle = 'Picks for your breakfast',
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.outfit(
              fontSize: 21,
              fontWeight: FontWeight.bold,
              color: AppColors.primaryBrown,
            ),
          ),
          Text(
            subtitle,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              color: AppColors.secondaryText,
            ),
          ),
        ],
      ),
    );
  }
}
