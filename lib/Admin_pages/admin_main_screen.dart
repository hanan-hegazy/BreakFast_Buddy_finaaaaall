import 'package:flutter/material.dart';

import 'package:breakfast_buddy/widgets/admin_bottom_nav.dart';

import 'admin_dashboard_screen.dart';
import 'admin_profile_screen.dart';
import 'manage_categories_screen.dart';
import 'manage_orders_screen.dart';
import 'manage_products_screen.dart';

class AdminMainScreen extends StatefulWidget {
  const AdminMainScreen({super.key});

  @override
  State<AdminMainScreen> createState() => _AdminMainScreenState();
}

class _AdminMainScreenState extends State<AdminMainScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = [
    const AdminDashboardScreen(),
    const ManageProductsScreen(),
    const ManageCategoriesScreen(),
    const ManageOrdersScreen(),
    const AdminProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _screens),
      bottomNavigationBar: AdminBottomNav(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
      ),
    );
  }
}
