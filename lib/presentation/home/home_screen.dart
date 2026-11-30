import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../billing/billing_screen.dart';
import '../inventory/inventory_screen.dart';
import '../invoices/invoices_screen.dart';
import '../registers/reports_screen.dart';
import '../settings/settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  final Set<int> _visitedTabs = {0};

  int _databaseGeneration = 0;
  Widget _buildTab(int index) => switch (index) {
    0 => BillingScreen(
      key: ValueKey('billing-$_databaseGeneration'),
      active: _currentIndex == 0,
    ),
    1 => InventoryScreen(active: _currentIndex == 1),
    2 => InvoicesScreen(active: _currentIndex == 2),
    3 => ReportsScreen(active: _currentIndex == 3),
    4 => SettingsScreen(
      onDatabaseRestored: () => setState(() => _databaseGeneration++),
    ),
    _ => throw RangeError.index(index, _visitedTabs),
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: List.generate(5, (index) {
          if (!_visitedTabs.contains(index)) return const SizedBox.shrink();
          return TickerMode(
            enabled: index == _currentIndex,
            child: _buildTab(index),
          );
        }),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.border, width: 1)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A000000),
              blurRadius: 10,
              offset: Offset(0, -2),
            ),
          ],
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (i) {
            if (_currentIndex == i) return;
            setState(() {
              _visitedTabs.add(i);
              _currentIndex = i;
            });
          },
          type: BottomNavigationBarType.fixed,
          backgroundColor: Colors.white,
          selectedItemColor: AppColors.primary,
          unselectedItemColor: AppColors.textMuted,
          selectedFontSize: 11,
          unselectedFontSize: 11,
          elevation: 0,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.point_of_sale_outlined),
              activeIcon: Icon(Icons.point_of_sale),
              label: "Counter",
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.inventory_2_outlined),
              activeIcon: Icon(Icons.inventory_2),
              label: "Inventory",
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.receipt_long_outlined),
              activeIcon: Icon(Icons.receipt_long),
              label: "Invoices",
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.bar_chart_outlined),
              activeIcon: Icon(Icons.bar_chart),
              label: "Reports",
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.settings_outlined),
              activeIcon: Icon(Icons.settings),
              label: "Settings",
            ),
          ],
        ),
      ),
    );
  }
}
