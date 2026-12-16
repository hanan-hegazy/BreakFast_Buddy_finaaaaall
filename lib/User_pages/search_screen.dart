import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:breakfast_buddy/core/constants/app_colors.dart';
import 'package:breakfast_buddy/core/services/product_service.dart';
import 'package:breakfast_buddy/models/product_model.dart';
import 'package:breakfast_buddy/providers/cart_provider.dart';
import 'package:breakfast_buddy/widgets/loading_widget.dart';

import 'product_details_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final ProductService _productService = const ProductService();
  final TextEditingController _searchController = TextEditingController();

  static const String _recentSearchesKey = 'recent_searches';

  String _searchQuery = '';
  String _selectedCategory = 'All';

  List<String> _recentSearches = [];

  @override
  void initState() {
    super.initState();
    _loadRecentSearches();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // Load recent searches from local storage.
  Future<void> _loadRecentSearches() async {
    final prefs = await SharedPreferences.getInstance();

    if (!mounted) return;

    setState(() {
      _recentSearches = prefs.getStringList(_recentSearchesKey) ?? [];
    });
  }

  // Save the latest search.
  Future<void> _saveRecentSearch(String query) async {
    final value = query.trim();

    if (value.isEmpty) return;

    final prefs = await SharedPreferences.getInstance();

    _recentSearches.removeWhere(
      (item) => item.toLowerCase() == value.toLowerCase(),
    );

    _recentSearches.insert(0, value);

    if (_recentSearches.length > 5) {
      _recentSearches = _recentSearches.take(5).toList();
    }

    await prefs.setStringList(_recentSearchesKey, _recentSearches);

    if (!mounted) return;

    setState(() {});
  }

  // Clear recent searches.
  Future<void> _clearRecentSearches() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.remove(_recentSearchesKey);

    if (!mounted) return;

    setState(() {
      _recentSearches.clear();
    });
  }

  // Select a recent search.
  void _selectRecentSearch(String query) {
    _searchController.text = query;

    setState(() {
      _searchQuery = query;
      _selectedCategory = 'All';
    });
  }

  // Add product to cart.
  Future<void> _addProductToCart(ProductModel product) async {
    try {
      await context.read<CartProvider>().addToCart(product);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${product.name} added to cart'),
          duration: const Duration(milliseconds: 800),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  // Search field.
  Widget _buildSearchField() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
      child: TextField(
        controller: _searchController,
        onChanged: (value) {
          setState(() {
            _searchQuery = value.trim();
          });
        },
        onSubmitted: _saveRecentSearch,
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
                      _selectedCategory = 'All';
                    });
                  },
                  icon: const Icon(Icons.close, color: AppColors.primaryBrown),
                )
              : null,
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
    );
  }

  // Categories generated from Firebase products.
  Widget _buildCategories(List<String> categories) {
    return SizedBox(
      height: 42,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        scrollDirection: Axis.horizontal,
        itemCount: categories.length + 1,
        separatorBuilder: (_, __) => const SizedBox(width: 9),
        itemBuilder: (context, index) {
          final category = index == 0 ? 'All' : categories[index - 1];

          final isSelected = _selectedCategory == category;

          return GestureDetector(
            onTap: () {
              setState(() {
                _selectedCategory = category;
              });
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 19, vertical: 10),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.orange : AppColors.white,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(
                  color: isSelected ? AppColors.orange : AppColors.inputBorder,
                ),
              ),
              child: Text(
                category,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isSelected ? AppColors.white : AppColors.primaryBrown,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // Recent searches section.
  Widget _buildRecentSearches() {
    if (_recentSearches.isEmpty || _searchQuery.isNotEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 25, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Recent Searches',
                style: GoogleFonts.outfit(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryBrown,
                ),
              ),
              TextButton(
                onPressed: _clearRecentSearches,
                child: Text(
                  'Clear All',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: AppColors.orange,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 9,
            runSpacing: 9,
            children: _recentSearches.map((search) {
              return GestureDetector(
                onTap: () => _selectRecentSearch(search),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(25),
                    border: Border.all(color: AppColors.inputBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.history,
                        size: 15,
                        color: AppColors.mutedText,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        search,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          color: AppColors.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // Product card.
  Widget _buildProductCard(ProductModel product) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ProductDetailsScreen(product: product),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 13),
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.inputBorder.withOpacity(0.6)),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: Image.network(
                product.imageUrl,
                width: 105,
                height: 105,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) {
                  return Container(
                    width: 105,
                    height: 105,
                    color: AppColors.softCream,
                    child: const Icon(
                      Icons.breakfast_dining,
                      color: AppColors.orange,
                      size: 35,
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.subCategory,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 10,
                      color: AppColors.orange,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    product.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryBrown,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    product.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 10,
                      color: AppColors.mutedText,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'EGP ${product.price.toStringAsFixed(0)}',
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryBrown,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => _addProductToCart(product),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.orange,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.add,
                            color: AppColors.white,
                            size: 19,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: Text(
                'Find Your Breakfast',
                style: GoogleFonts.outfit(
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryBrown,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 5, 20, 0),
              child: Text(
                'Discover something delicious for your morning.',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  color: AppColors.secondaryText,
                ),
              ),
            ),

            _buildSearchField(),

            Expanded(
              child: StreamBuilder<List<ProductModel>>(
                stream: _productService.getAllAvailableProducts(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const LoadingWidget(message: 'Loading products...');
                  }

                  if (snapshot.hasError) {
                    return const Center(
                      child: Text(
                        'Something went wrong while loading products.',
                        style: TextStyle(color: AppColors.secondaryText),
                      ),
                    );
                  }

                  final allProducts = snapshot.data ?? [];

                  // Get categories from Firebase.
                  final categories =
                      allProducts
                          .map((product) => product.subCategory.trim())
                          .where((category) => category.isNotEmpty)
                          .toSet()
                          .toList()
                        ..sort();

                  // Filter products by search and category.
                  final results = allProducts.where((product) {
                    final query = _searchQuery.toLowerCase();

                    final matchesSearch =
                        query.isEmpty ||
                        product.name.toLowerCase().contains(query) ||
                        product.description.toLowerCase().contains(query) ||
                        product.subCategory.toLowerCase().contains(query);

                    final matchesCategory =
                        _selectedCategory == 'All' ||
                        product.subCategory == _selectedCategory;

                    return matchesSearch && matchesCategory;
                  }).toList();

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildCategories(categories),

                      _buildRecentSearches(),

                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                        child: Text(
                          _searchQuery.isEmpty
                              ? 'Popular Breakfast'
                              : 'Search Results',
                          style: GoogleFonts.outfit(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primaryBrown,
                          ),
                        ),
                      ),

                      Expanded(
                        child: results.isEmpty
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(25),
                                  child: Text(
                                    'No products found. Try another search.',
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 13,
                                      color: AppColors.secondaryText,
                                    ),
                                  ),
                                ),
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  0,
                                  20,
                                  20,
                                ),
                                itemCount: results.length,
                                itemBuilder: (context, index) {
                                  return _buildProductCard(results[index]);
                                },
                              ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
