import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:breakfast_buddy/core/constants/app_colors.dart';
import 'package:breakfast_buddy/core/services/category_service.dart';
import 'package:breakfast_buddy/core/services/product_service.dart';

import 'package:breakfast_buddy/models/category_model.dart';
import 'package:breakfast_buddy/models/product_model.dart';

import 'package:breakfast_buddy/providers/cart_provider.dart';

import 'package:breakfast_buddy/widgets/app_image.dart';
import 'package:breakfast_buddy/widgets/product_card.dart';
import 'package:breakfast_buddy/widgets/recommendation_rail.dart';
import 'package:breakfast_buddy/widgets/recommended_for_you.dart';

import 'package:breakfast_buddy/User_pages/categories_screen.dart';
import 'package:breakfast_buddy/User_pages/products_screen.dart';
import 'package:breakfast_buddy/User_pages/product_details_screen.dart';
import 'package:breakfast_buddy/User_pages/cart_screen.dart';
import 'package:breakfast_buddy/User_pages/notifications_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final CategoryService _categoryService = const CategoryService();
  final ProductService _productService = const ProductService();

  final TextEditingController _searchController = TextEditingController();

  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(milliseconds: 800),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // Get the current user's name.
  Widget _buildUserGreeting() {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return _greetingText('there');
    }

    final fallbackName = user.displayName?.trim().isNotEmpty == true
        ? user.displayName!.trim()
        : (user.email?.split('@').first ?? 'there');

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .snapshots(),
      builder: (context, snapshot) {
        String userName = fallbackName;

        if (snapshot.hasData && snapshot.data!.exists) {
          final data = snapshot.data!.data();

          if (data != null) {
            final firestoreName =
                data['name'] ?? data['fullName'] ?? data['username'];

            if (firestoreName is String && firestoreName.trim().isNotEmpty) {
              userName = firestoreName.trim();
            }
          }
        }

        return _greetingText(userName);
      },
    );
  }

  Widget _greetingText(String userName) {
    return Text(
      'Good morning, $userName!',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: GoogleFonts.outfit(
        fontSize: 19,
        fontWeight: FontWeight.bold,
        color: AppColors.primaryBrown,
      ),
    );
  }

  // Open product details
  void _openProductDetails(BuildContext context, ProductModel product) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ProductDetailsScreen(product: product)),
    );
  }

  // Open products of selected category
  void _openCategoryProducts(BuildContext context, CategoryModel category) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProductsScreen(
          categoryId: category.id,
          categoryName: category.name,
        ),
      ),
    );
  }

  // Add product to cart
  Future<void> _addProductToCart(
    BuildContext context,
    ProductModel product,
  ) async {
    try {
      await context.read<CartProvider>().addToCart(product);

      if (!context.mounted) return;

      showMessage(context, '${product.name} added to cart');
    } catch (error) {
      if (!context.mounted) return;

      showMessage(context, error.toString().replaceFirst('Exception: ', ''));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(context),
              _buildSearch(context),
              _buildFeaturedBanner(context),
              _buildCategories(context),
              _buildPopularProducts(context),
              RecommendedForYou(
                onOpenProduct: (product) {
                  _openProductDetails(context, product);
                },
                onAddToCart: (product) {
                  _addProductToCart(context, product);
                },
              ),
              RecommendationRail(
                onOpenProduct: (product) {
                  _openProductDetails(context, product);
                },
                onAddToCart: (product) {
                  _addProductToCart(context, product);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Header
  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.peach,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.inputBorder),
            ),
            child: const Icon(
              Icons.person,
              color: AppColors.primaryBrown,
              size: 27,
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildUserGreeting(),

                Text(
                  "What's on your breakfast table?",
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    color: AppColors.mutedMocha,
                  ),
                ),
              ],
            ),
          ),

          IconButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const NotificationsScreen()),
              );
            },
            icon: const Icon(
              Icons.notifications_none,
              color: AppColors.primaryBrown,
              size: 25,
            ),
            style: IconButton.styleFrom(
              backgroundColor: AppColors.white,
              side: const BorderSide(color: AppColors.inputBorder),
              fixedSize: const Size(46, 46),
            ),
          ),

          const SizedBox(width: 10),

          Consumer<CartProvider>(
            builder: (context, cartProvider, child) {
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  IconButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const CartScreen()),
                      );
                    },
                    icon: const Icon(
                      Icons.shopping_bag_outlined,
                      color: AppColors.primaryBrown,
                      size: 25,
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.white,
                      side: const BorderSide(color: AppColors.inputBorder),
                      fixedSize: const Size(46, 46),
                    ),
                  ),

                  if (cartProvider.itemCount > 0)
                    Positioned(
                      right: -3,
                      top: -3,
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        constraints: const BoxConstraints(
                          minWidth: 20,
                          minHeight: 20,
                        ),
                        decoration: const BoxDecoration(
                          color: AppColors.orange,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          cartProvider.itemCount > 99
                              ? '99+'
                              : '${cartProvider.itemCount}',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: AppColors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  // Search
  Widget _buildSearch(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Column(
        children: [
          TextField(
            controller: _searchController,
            onChanged: (value) {
              setState(() {
                _searchQuery = value.trim();
              });
            },
            decoration: InputDecoration(
              hintText: 'Search croissants, coffee, pancakes...',
              hintStyle: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                color: AppColors.mutedText,
              ),
              prefixIcon: const Icon(Icons.search, color: AppColors.mutedText),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      onPressed: () {
                        _searchController.clear();
                        setState(() {
                          _searchQuery = '';
                        });
                      },
                      icon: const Icon(
                        Icons.close,
                        color: AppColors.primaryBrown,
                      ),
                    )
                  : const Icon(Icons.tune, color: AppColors.primaryBrown),
              filled: true,
              fillColor: AppColors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 16),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: const BorderSide(color: AppColors.inputBorder),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: const BorderSide(color: AppColors.inputBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: const BorderSide(color: AppColors.orange),
              ),
            ),
          ),

          if (_searchQuery.isNotEmpty) _buildSearchResults(),
        ],
      ),
    );
  }

  // Search results from Firestore
  Widget _buildSearchResults() {
    return StreamBuilder<List<ProductModel>>(
      stream: _productService.getAllAvailableProducts(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Center(
              child: CircularProgressIndicator(color: AppColors.orange),
            ),
          );
        }

        if (snapshot.hasError) {
          return _searchMessage('Something went wrong while searching.');
        }

        final allProducts = snapshot.data ?? [];

        final results = allProducts.where((product) {
          final name = product.name.toLowerCase();
          final description = product.description.toLowerCase();
          final subCategory = product.subCategory.toLowerCase();
          final query = _searchQuery.toLowerCase();

          return name.contains(query) ||
              description.contains(query) ||
              subCategory.contains(query);
        }).toList();

        if (results.isEmpty) {
          return _searchMessage('No products found. Try another name.');
        }

        return Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.inputBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                child: Text(
                  '${results.length} products found',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryBrown,
                  ),
                ),
              ),

              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: results.length,
                separatorBuilder: (_, __) {
                  return const Divider(color: AppColors.inputBorder, height: 1);
                },
                itemBuilder: (context, index) {
                  final product = results[index];

                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 55,
                        height: 55,
                        child: AppImage(imageUrl: product.imageUrl),
                      ),
                    ),
                    title: Text(
                      product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryBrown,
                      ),
                    ),
                    subtitle: Text(
                      'EGP ${product.price.toStringAsFixed(2)}',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        color: AppColors.orange,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    trailing: const Icon(
                      Icons.arrow_forward_ios,
                      size: 15,
                      color: AppColors.secondaryText,
                    ),
                    onTap: () {
                      FocusScope.of(context).unfocus();
                      _openProductDetails(context, product);
                    },
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _searchMessage(String message) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.inputBorder),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          color: AppColors.secondaryText,
        ),
      ),
    );
  }

  // Featured Banner
  Widget _buildFeaturedBanner(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      height: 220,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        image: const DecorationImage(
          image: NetworkImage(
            'https://images.unsplash.com/photo-1533089860892-a7c6f0a88666?w=900',
          ),
          fit: BoxFit.cover,
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, Colors.black.withOpacity(0.75)],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.peachLight,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                "CHEF'S MORNING SPECIAL",
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryBrown,
                ),
              ),
            ),

            const SizedBox(height: 10),

            Text(
              'Your Morning, Your Way',
              style: GoogleFonts.outfit(
                fontSize: 25,
                fontWeight: FontWeight.bold,
                color: AppColors.white,
              ),
            ),

            Text(
              'Handcrafted breakfast and morning brews',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                color: AppColors.white,
              ),
            ),

            const SizedBox(height: 12),

            ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => CategoriesScreen()),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.orange,
                foregroundColor: AppColors.white,
                shape: const StadiumBorder(),
              ),
              child: const Text('Explore Menu'),
            ),
          ],
        ),
      ),
    );
  }

  // Categories from Firebase
  Widget _buildCategories(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Categories',
                style: GoogleFonts.outfit(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryBrown,
                ),
              ),

              TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => CategoriesScreen()),
                  );
                },
                child: Text(
                  'See All',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.orange,
                  ),
                ),
              ),
            ],
          ),
        ),

        StreamBuilder<List<CategoryModel>>(
          stream: _categoryService.getCategories(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const SizedBox(
                height: 48,
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.orange),
                ),
              );
            }

            if (snapshot.hasError) {
              return const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  'Could not load categories.',
                  style: TextStyle(color: AppColors.secondaryText),
                ),
              );
            }

            final categories = snapshot.data ?? [];

            if (categories.isEmpty) {
              return const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  'No categories available yet.',
                  style: TextStyle(color: AppColors.secondaryText),
                ),
              );
            }

            return SizedBox(
              height: 48,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                itemCount: categories.length,
                separatorBuilder: (_, __) {
                  return const SizedBox(width: 10);
                },
                itemBuilder: (context, index) {
                  final category = categories[index];

                  return OutlinedButton.icon(
                    onPressed: () {
                      _openCategoryProducts(context, category);
                    },
                    icon: Icon(
                      _getCategoryIcon(category),
                      size: 18,
                      color: index == 0 ? AppColors.white : AppColors.orange,
                    ),
                    label: Text(category.name),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: index == 0
                          ? AppColors.orange
                          : AppColors.white,
                      foregroundColor: index == 0
                          ? AppColors.white
                          : AppColors.primaryBrown,
                      side: BorderSide(
                        color: index == 0
                            ? AppColors.orange
                            : AppColors.inputBorder,
                      ),
                      shape: const StadiumBorder(),
                      textStyle: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ],
    );
  }

  IconData _getCategoryIcon(CategoryModel category) {
    final name = category.name.toLowerCase();

    if (name.contains('sweet') || name.contains('bakery')) {
      return Icons.bakery_dining;
    }

    if (name.contains('savory') || name.contains('egg')) {
      return Icons.egg_alt;
    }

    return Icons.restaurant;
  }

  // Products from Firebase
  Widget _buildPopularProducts(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle(
          'Available This Morning',
          'Explore our available breakfast picks',
        ),

        StreamBuilder<List<ProductModel>>(
          stream: _productService.getAllAvailableProducts(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const SizedBox(
                height: 275,
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.orange),
                ),
              );
            }

            if (snapshot.hasError) {
              return const Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'Something went wrong while loading products.',
                  style: TextStyle(color: AppColors.secondaryText),
                ),
              );
            }

            final products = snapshot.data ?? [];

            if (products.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'No products available yet.',
                  style: TextStyle(color: AppColors.secondaryText),
                ),
              );
            }

            final displayedProducts = products.take(6).toList();

            return SizedBox(
              height: 275,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                itemCount: displayedProducts.length,
                separatorBuilder: (_, __) {
                  return const SizedBox(width: 14);
                },
                itemBuilder: (context, index) {
                  final product = displayedProducts[index];

                  return SizedBox(
                    width: 190,
                    child: GestureDetector(
                      onTap: () {
                        _openProductDetails(context, product);
                      },
                      child: ProductCard(
                        product: product,
                        onAddToCart: () {
                          _addProductToCart(context, product);
                        },
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildSectionTitle(String title, String subtitle) {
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
