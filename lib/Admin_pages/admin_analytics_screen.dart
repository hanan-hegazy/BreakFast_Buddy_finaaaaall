import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'package:breakfast_buddy/core/constants/app_colors.dart';

class AdminAnalyticsScreen extends StatelessWidget {
  const AdminAnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Analytics'),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.primaryBrown,
        elevation: 0,
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('analytics')
            .doc('dashboard_summary')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return const Center(child: Text('Failed to load analytics data'));
          }

          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(
              child: Text(
                'No analytics data found. Run the Python script first.',
              ),
            );
          }

          final data = snapshot.data!.data()!;

          final revenue = _number(data['totalRevenue']);
          final orders = _number(data['totalOrders']).toInt();
          final average = _number(data['averageOrderValue']);

          final products = _mapList(data['bestSellingProducts']);
          final categories = _mapList(data['categorySales']);
          final hours = _mapList(data['peakHours']);
          final months = _mapList(data['monthlySales']);

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'Business Overview',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryBrown,
                ),
              ),
              const SizedBox(height: 16),

              _buildStatCard(
                title: 'Total Revenue',
                value: '${revenue.toStringAsFixed(2)} EGP',
                icon: Icons.payments_outlined,
              ),
              _buildStatCard(
                title: 'Total Orders',
                value: orders.toString(),
                icon: Icons.shopping_bag_outlined,
              ),
              _buildStatCard(
                title: 'Average Order Value',
                value: '${average.toStringAsFixed(2)} EGP',
                icon: Icons.analytics_outlined,
              ),

              const SizedBox(height: 24),

              _buildSectionTitle('Best Selling Products'),
              _buildProductList(products),

              const SizedBox(height: 24),

              _buildSectionTitle('Sales by Category'),
              _buildCategoryChart(categories),

              const SizedBox(height: 24),

              _buildSectionTitle('Peak Order Hours'),
              _buildHoursChart(hours),

              const SizedBox(height: 24),

              _buildSectionTitle('Monthly Sales'),
              _buildMonthlyChart(months),

              const SizedBox(height: 20),
            ],
          );
        },
      ),
    );
  }

  static double _number(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  static List<Map<String, dynamic>> _mapList(dynamic value) {
    if (value is! List) return [];

    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
  }) {
    return Card(
      color: Colors.white,
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: CircleAvatar(
          backgroundColor: AppColors.peach,
          child: Icon(icon, color: AppColors.primaryBrown),
        ),
        title: Text(
          title,
          style: const TextStyle(color: AppColors.secondaryText, fontSize: 13),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            value,
            style: const TextStyle(
              color: AppColors.primaryBrown,
              fontSize: 21,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: AppColors.primaryBrown,
        ),
      ),
    );
  }

  Widget _buildProductList(List<Map<String, dynamic>> products) {
    if (products.isEmpty) {
      return _emptyCard('No product sales data yet');
    }

    return Card(
      color: Colors.white,
      child: Column(
        children: products.map((product) {
          return ListTile(
            title: Text(product['name']?.toString() ?? 'Unknown'),
            subtitle: Text(
              'Quantity sold: ${_number(product['quantity']).toInt()}',
            ),
            trailing: Text(
              '${_number(product['sales']).toStringAsFixed(2)} EGP',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.primaryBrown,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildCategoryChart(List<Map<String, dynamic>> categories) {
    if (categories.isEmpty) {
      return _emptyCard('No category data yet');
    }

    final sections = categories.map((category) {
      return PieChartSectionData(
        value: _number(category['sales']),
        title: category['name']?.toString() ?? '',
        radius: 65,
        titleStyle: const TextStyle(
          fontSize: 11,
          color: Colors.white,
          fontWeight: FontWeight.bold,
        ),
      );
    }).toList();

    return _chartCard(
      SizedBox(
        height: 240,
        child: PieChart(
          PieChartData(
            sections: sections,
            centerSpaceRadius: 35,
            sectionsSpace: 3,
          ),
        ),
      ),
    );
  }

  Widget _buildHoursChart(List<Map<String, dynamic>> hours) {
    if (hours.isEmpty) {
      return _emptyCard('No order time data yet');
    }

    final values = hours.take(6).toList();

    return _chartCard(
      SizedBox(
        height: 240,
        child: BarChart(
          BarChartData(
            alignment: BarChartAlignment.spaceAround,
            barGroups: List.generate(values.length, (index) {
              return BarChartGroupData(
                x: index,
                barRods: [
                  BarChartRodData(
                    toY: _number(values[index]['orders']),
                    width: 20,
                    borderRadius: BorderRadius.circular(5),
                    color: AppColors.orange,
                  ),
                ],
              );
            }),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (value, meta) {
                    final index = value.toInt();
                    if (index < 0 || index >= values.length) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        values[index]['hour']?.toString() ?? '',
                        style: const TextStyle(fontSize: 10),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMonthlyChart(List<Map<String, dynamic>> months) {
    if (months.isEmpty) {
      return _emptyCard('No monthly sales data yet');
    }

    return _chartCard(
      SizedBox(
        height: 240,
        child: LineChart(
          LineChartData(
            lineBarsData: [
              LineChartBarData(
                spots: List.generate(months.length, (index) {
                  return FlSpot(
                    index.toDouble(),
                    _number(months[index]['sales']),
                  );
                }),
                isCurved: true,
                barWidth: 3,
                color: AppColors.orange,
                dotData: const FlDotData(show: true),
                belowBarData: BarAreaData(show: false),
              ),
            ],
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: 1,
                  getTitlesWidget: (value, meta) {
                    final index = value.toInt();
                    if (index < 0 || index >= months.length) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        months[index]['month']?.toString() ?? '',
                        style: const TextStyle(fontSize: 10),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _chartCard(Widget chart) {
    return Card(
      color: Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(padding: const EdgeInsets.all(16), child: chart),
    );
  }

  Widget _emptyCard(String message) {
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Text(
          message,
          style: const TextStyle(color: AppColors.secondaryText),
        ),
      ),
    );
  }
}
