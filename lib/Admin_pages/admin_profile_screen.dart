import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:breakfast_buddy/Shared/login_screen.dart';
import 'package:breakfast_buddy/core/constants/app_colors.dart';
import 'package:breakfast_buddy/features/auth/services/user_service.dart';
import 'package:breakfast_buddy/core/services/rating_service.dart';
import 'package:breakfast_buddy/core/services/recommendation_stats_service.dart';
import 'package:breakfast_buddy/core/services/seed_service.dart';
import 'package:breakfast_buddy/widgets/loading_widget.dart';

import 'manage_users_screen.dart';

class AdminProfileScreen extends StatefulWidget {
  const AdminProfileScreen({super.key});

  @override
  State<AdminProfileScreen> createState() => _AdminProfileScreenState();
}

class _AdminProfileScreenState extends State<AdminProfileScreen> {
  final UserService _userService = UserService();

  String _name = '';
  String _email = '';
  bool _isLoading = true;
  bool _isSeeding = false;
  bool _isSeedingOrders = false;
  bool _isRebuildingStats = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      setState(() {
        _isLoading = false;
      });
      return;
    }

    try {
      final profile = await _userService.getUserProfile(user.uid);
      final data = profile.data();

      if (!mounted) return;

      setState(() {
        _name = data?['name'] ?? user.displayName ?? '';
        _email = data?['email'] ?? user.email ?? '';
        _isLoading = false;
      });
    } catch (error) {
      debugPrint('PROFILE ERROR: $error');

      if (!mounted) return;

      setState(() {
        _email = user.email ?? '';
        _isLoading = false;
      });
    }
  }

  // Adds the sample categories and products with ready image links.
  Future<void> _seedSampleMenu() async {
    if (_isSeeding) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Add sample menu?',
            style: GoogleFonts.outfit(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.primaryBrown,
            ),
          ),
          content: Text(
            'This adds 5 categories and 20 breakfast products with ready image links. Running it again only updates the same items, it never duplicates them.',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              height: 1.6,
              color: AppColors.secondaryText,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text(
                'Cancel',
                style: TextStyle(color: AppColors.secondaryText),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text(
                'Add',
                style: TextStyle(
                  color: AppColors.orange,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    setState(() {
      _isSeeding = true;
    });

    try {
      await SeedService().seedSampleMenu();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sample menu added. Open the app to see it!'),
          duration: Duration(milliseconds: 1500),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error, stackTrace) {
      debugPrint('SEED MENU ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not add sample menu: $error'),
          duration: const Duration(seconds: 8),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSeeding = false;
        });
      }
    }
  }

  // Rebuilds recommendation statistics from orders.
  Future<void> _rebuildRecommendationStats() async {
    if (_isRebuildingStats) return;

    setState(() {
      _isRebuildingStats = true;
    });

    try {
      debugPrint('REBUILD: Started');

      final statsService = RecommendationStatsService.instance;

      debugPrint('REBUILD: Calling statsService.rebuild()');

      final stats = await statsService.rebuild();

      debugPrint('REBUILD: Stats rebuilt successfully');

      var rated = 0;

      try {
        rated = await RatingService().rebuildProductRatings();
      } catch (error, stackTrace) {
        debugPrint('RATING ERROR: $error');
        debugPrintStack(stackTrace: stackTrace);
        rated = -1;
      }

      if (!mounted) return;

      final pairs = stats.isEmpty
          ? 'no pairs yet (the orders do not overlap enough)'
          : '${stats.byItem.length} products have pairs';

      final ratings = rated < 0
          ? 'the ratings could not be read'
          : '$rated products re-rated';

      final sourceLabel = statsService.lastRebuildUsedDemoOrders
          ? 'demo orders'
          : 'orders';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Rebuilt from ${stats.orderCount} $sourceLabel: $pairs, $ratings.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error, stackTrace) {
      debugPrint('REBUILD ERROR: $error');
      debugPrint('REBUILD STACK TRACE: $stackTrace');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Rebuild failed: $error'),
          duration: const Duration(seconds: 10),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isRebuildingStats = false;
        });
      }
    }
  }

  // Adds demo orders for Smart Meal Combos.
  Future<void> _seedDemoOrders() async {
    if (_isSeedingOrders) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Add demo orders?',
            style: GoogleFonts.outfit(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.primaryBrown,
            ),
          ),
          content: Text(
            'This adds a few small demo orders made from your available products, so Smart Meal Combos can learn what goes together. They show as "Demo Customer" in the orders list. Running it again only updates the same orders, it never duplicates them.',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              height: 1.6,
              color: AppColors.secondaryText,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text(
                'Cancel',
                style: TextStyle(color: AppColors.secondaryText),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text(
                'Add',
                style: TextStyle(
                  color: AppColors.orange,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    setState(() {
      _isSeedingOrders = true;
    });

    try {
      final message = await SeedService().seedDemoOrders();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(milliseconds: 1800),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error, stackTrace) {
      debugPrint('SEED ORDERS ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not add demo orders: $error'),
          duration: const Duration(seconds: 8),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSeedingOrders = false;
        });
      }
    }
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();

    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: LoadingWidget(message: 'Loading profile...'),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 25),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Admin Profile',
                style: GoogleFonts.outfit(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryBrown,
                ),
              ),

              const SizedBox(height: 18),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppColors.peachBorder),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primaryBrown.withOpacity(0.06),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 58,
                      height: 58,
                      decoration: const BoxDecoration(
                        color: AppColors.peach,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.admin_panel_settings_outlined,
                        color: AppColors.primaryBrown,
                        size: 29,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _name.isEmpty ? 'Admin' : _name,
                            style: GoogleFonts.outfit(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: AppColors.darkText,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              color: AppColors.secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              Container(
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.creamBorder),
                ),
                child: ListTile(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ManageUsersScreen(),
                      ),
                    );
                  },
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.peach,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.people_outline,
                      color: AppColors.primaryBrown,
                      size: 21,
                    ),
                  ),
                  title: Text(
                    'Manage Users',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkText,
                    ),
                  ),
                  subtitle: Text(
                    'View registered customers and their orders',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      color: AppColors.secondaryText,
                    ),
                  ),
                  trailing: const Icon(
                    Icons.arrow_forward_ios,
                    size: 15,
                    color: AppColors.secondaryText,
                  ),
                ),
              ),

              const SizedBox(height: 11),

              Container(
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.creamBorder),
                ),
                child: ListTile(
                  onTap: _seedSampleMenu,
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.peach,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.restaurant_menu,
                      color: AppColors.primaryBrown,
                      size: 21,
                    ),
                  ),
                  title: Text(
                    'Add sample menu',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkText,
                    ),
                  ),
                  subtitle: Text(
                    'Fills the app with 5 categories and 20 products with images',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      color: AppColors.secondaryText,
                    ),
                  ),
                  trailing: _isSeeding
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.orange,
                          ),
                        )
                      : const Icon(
                          Icons.download_outlined,
                          size: 19,
                          color: AppColors.secondaryText,
                        ),
                ),
              ),

              const SizedBox(height: 11),

              Container(
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.creamBorder),
                ),
                child: ListTile(
                  onTap: _seedDemoOrders,
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.peach,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.auto_awesome,
                      color: AppColors.primaryBrown,
                      size: 21,
                    ),
                  ),
                  title: Text(
                    'Add demo orders',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkText,
                    ),
                  ),
                  subtitle: Text(
                    'Adds a few demo orders so Smart Meal Combos can learn',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      color: AppColors.secondaryText,
                    ),
                  ),
                  trailing: _isSeedingOrders
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.orange,
                          ),
                        )
                      : const Icon(
                          Icons.download_outlined,
                          size: 19,
                          color: AppColors.secondaryText,
                        ),
                ),
              ),

              const SizedBox(height: 11),

              Container(
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.creamBorder),
                ),
                child: ListTile(
                  onTap: _rebuildRecommendationStats,
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.peach,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.auto_awesome,
                      color: AppColors.primaryBrown,
                      size: 21,
                    ),
                  ),
                  title: Text(
                    'Rebuild recommendations',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkText,
                    ),
                  ),
                  subtitle: Text(
                    'Recomputes what goes together from the orders',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      color: AppColors.secondaryText,
                    ),
                  ),
                  trailing: _isRebuildingStats
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.orange,
                          ),
                        )
                      : const Icon(
                          Icons.refresh,
                          size: 19,
                          color: AppColors.secondaryText,
                        ),
                ),
              ),

              const SizedBox(height: 22),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton.icon(
                  onPressed: _logout,
                  icon: const Icon(Icons.logout, size: 19),
                  label: const Text(
                    'Log out',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryBrown,
                    side: const BorderSide(color: AppColors.peachBorder),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
