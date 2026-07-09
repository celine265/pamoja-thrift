import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/cart_provider.dart';
import '../../screens/cart_screen.dart';
import 'home_tab.dart';
import 'messages_tab.dart';
import 'profile_tab.dart';
import 'chat_screen.dart';

class BuyerMainScreen extends StatefulWidget {
  final int? initialTabIndex;
  final String? conversationId;
  final String? otherUserId;
  final String? otherUserName;

  const BuyerMainScreen({
    super.key,
    this.initialTabIndex,
    this.conversationId,
    this.otherUserId,
    this.otherUserName,
  });

  @override
  BuyerMainScreenState createState() => BuyerMainScreenState();
}

class BuyerMainScreenState extends State<BuyerMainScreen> {
  late int _currentIndex;

  void switchToTab(int index) {
    setState(() => _currentIndex = index);
  }

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialTabIndex ?? 0;
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.conversationId != null && 
          widget.otherUserId != null && 
          widget.otherUserName != null) {
        _openConversation();
      }
    });
  }

  void _openConversation() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          conversationId: widget.conversationId!,
          otherUserId: widget.otherUserId!,
          otherUserName: widget.otherUserName!,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          const HomeTab(),
          const CartScreen(),
          const MessagesTab(),
          const ProfileTab(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) => setState(() => _currentIndex = index),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(
            icon: _CartIconWithBadge(isSelected: false),
            selectedIcon: _CartIconWithBadge(isSelected: true),
            label: 'Cart',
          ),
          const NavigationDestination(icon: Icon(Icons.message_outlined), selectedIcon: Icon(Icons.message), label: 'Messages'),
          const NavigationDestination(icon: Icon(Icons.person_outlined), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}

class _CartIconWithBadge extends StatelessWidget {
  final bool isSelected;

  const _CartIconWithBadge({required this.isSelected});

  @override
  Widget build(BuildContext context) {
    return Consumer<CartProvider>(
      builder: (context, cart, child) {
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(isSelected ? Icons.shopping_cart : Icons.shopping_cart_outlined),
            if (cart.itemCount > 0)
              Positioned(
                right: -8,
                top: -8,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    color: Colors.orange,
                    shape: BoxShape.circle,
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 18,
                    minHeight: 18,
                  ),
                  child: Text(
                    cart.itemCount.toString(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
