import 'package:flutter/material.dart';
import 'seller_home_tab.dart';
import 'seller_listings_tab.dart';
import 'seller_messages_tab.dart';
import 'seller_profile_tab.dart';

class SellerMainScreen extends StatefulWidget {
  const SellerMainScreen({super.key});

  @override
  State<SellerMainScreen> createState() => _SellerMainScreenState();
}

class _SellerMainScreenState extends State<SellerMainScreen> {
  int _currentIndex = 0;
  final GlobalKey<SellerHomeTabState> _homeTabKey = GlobalKey();

  void _onTabChanged(int index) {
    if (index == 0) {
      _homeTabKey.currentState?.refresh();
    }
    setState(() => _currentIndex = index);
  }

  void _navigateToMessages() {
    setState(() => _currentIndex = 2);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          SellerHomeTab(key: _homeTabKey, onViewMessages: _navigateToMessages),
          const SellerListingsTab(),
          const SellerMessagesTab(),
          const SellerProfileTab(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: _onTabChanged,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.shopping_bag_outlined), selectedIcon: Icon(Icons.shopping_bag), label: 'Listings'),
          NavigationDestination(icon: Icon(Icons.chat_bubble_outline), selectedIcon: Icon(Icons.chat_bubble), label: 'Messages'),
          NavigationDestination(icon: Icon(Icons.person_outlined), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}