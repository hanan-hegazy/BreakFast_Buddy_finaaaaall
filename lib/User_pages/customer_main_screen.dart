import 'package:flutter/material.dart';

import 'package:breakfast_buddy/User_pages/favorites_screen.dart';
import 'package:breakfast_buddy/User_pages/home_screen.dart';
import 'package:breakfast_buddy/User_pages/planner_screen.dart';
import 'package:breakfast_buddy/User_pages/profile_screen.dart';
import 'package:breakfast_buddy/User_pages/search_screen.dart';
import 'package:breakfast_buddy/widgets/customer_bottom_nav.dart';

class CustomerMainScreen extends StatefulWidget {
  const CustomerMainScreen({super.key});

  @override
  State<CustomerMainScreen> createState() => _CustomerMainScreenState();
}

class _CustomerMainScreenState extends State<CustomerMainScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = [
    const HomeScreen(),
    const SearchScreen(),
    const PlannerScreen(),
    const FavoritesScreen(),
    const ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _screens),
      bottomNavigationBar: CustomerBottomNav(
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
