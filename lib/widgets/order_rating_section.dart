import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:breakfast_buddy/core/constants/app_colors.dart';
import 'package:breakfast_buddy/core/services/rating_service.dart';
import 'package:breakfast_buddy/models/order_model.dart';
import 'package:breakfast_buddy/widgets/checkout/checkout_section_title.dart';

/// Stars for the products in a delivered order.
///
/// Each product is saved on its own. If the write is refused the stars go
/// back to where they were and the customer is told, and the rest of the
/// order screen keeps working.
class OrderRatingSection extends StatefulWidget {
  const OrderRatingSection({super.key, required this.order});

  final OrderModel order;

  @override
  State<OrderRatingSection> createState() => _OrderRatingSectionState();
}

class _OrderRatingSectionState extends State<OrderRatingSection> {
  final RatingService _ratingService = RatingService();

  final Map<String, int> _stars = <String, int>{};
  final Set<String> _saving = <String>{};
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final loaded = <String, int>{};

    for (final item in widget.order.items) {
      if (item.productId.isEmpty) continue;

      final stars = await _ratingService.starsFor(item.productId);

      if (stars != null) loaded[item.productId] = stars;
    }

    if (!mounted) return;

    setState(() {
      _stars
        ..clear()
        ..addAll(loaded);
      _loaded = true;
    });
  }

  Future<void> _rate(String productId, int stars) async {
    if (productId.isEmpty || _saving.contains(productId)) return;

    final previous = _stars[productId];

    setState(() {
      _saving.add(productId);
      _stars[productId] = stars;
    });

    var failed = false;

    try {
      await _ratingService.rateProduct(
        productId: productId,
        stars: stars,
        orderId: widget.order.id,
      );
    } catch (_) {
      failed = true;
    }

    if (!mounted) return;

    setState(() {
      _saving.remove(productId);

      if (failed) {
        if (previous == null) {
          _stars.remove(productId);
        } else {
          _stars[productId] = previous;
        }
      }
    });

    if (failed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save your rating.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.order.status != 'delivered' || !_loaded) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 14),
        const CheckoutSectionTitle(title: 'Rate your order'),
        const SizedBox(height: 8),
        Text(
          'Your stars help the breakfast picks get better.',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 11,
            color: AppColors.secondaryText,
          ),
        ),
        const SizedBox(height: 12),
        ...widget.order.items.map((item) {
          final stars = _stars[item.productId] ?? 0;

          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.creamBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    item.productName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkText,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  children: [
                    for (var value = 1; value <= 5; value++)
                      InkWell(
                        onTap: () {
                          _rate(item.productId, value);
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: Icon(
                            value <= stars ? Icons.star : Icons.star_border,
                            size: 21,
                            color: value <= stars
                                ? AppColors.honey
                                : AppColors.mutedText,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}
