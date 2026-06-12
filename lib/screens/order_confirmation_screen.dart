import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

import '../providers/cart_provider.dart';
import '../widgets/order_summary_card.dart';
import '../utils/constants.dart';

class OrderConfirmationScreen extends StatefulWidget {
  final void Function(String paymentMethod) onConfirmOrder;

  const OrderConfirmationScreen({super.key, required this.onConfirmOrder});

  @override
  State<OrderConfirmationScreen> createState() => _OrderConfirmationScreenState();
}

class _OrderConfirmationScreenState extends State<OrderConfirmationScreen> {
  String? _userName;
  String? _userPhone;
  String? _userLocation;
  String? _streetAddress;
  String? _city;
  String? _postalCode;
  String? _landmark;
  bool _isLoading = true;
  String? _selectedPaymentMethod;

  String get fullAddress {
    final parts = <String>[];
    if (_streetAddress != null && _streetAddress!.isNotEmpty) parts.add(_streetAddress!);
    if (_city != null && _city!.isNotEmpty) parts.add(_city!);
    if (_postalCode != null && _postalCode!.isNotEmpty) parts.add(_postalCode!);
    if (_landmark != null && _landmark!.isNotEmpty) parts.add(_landmark!);
    return parts.isNotEmpty ? parts.join(', ') : 'No address set';
  }

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
        if (doc.exists) {
          final data = doc.data()!;
          setState(() {
            _userName = data['name'];
            _userPhone = data['phone'];
            _userLocation = data['location'] ?? 'Not provided';
            _streetAddress = data['streetAddress'];
            _city = data['city'];
            _postalCode = data['postalCode'];
            _landmark = data['landmark'];
          });
        }
      }
    } catch (e) {
      print('Error loading user data: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _editAddress() {
    final streetController = TextEditingController(text: _streetAddress);
    final cityController = TextEditingController(text: _city);
    final postalController = TextEditingController(text: _postalCode);
    final landmarkController = TextEditingController(text: _landmark);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delivery Address'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: streetController,
                decoration: const InputDecoration(
                  labelText: 'Street Address *',
                  hintText: 'e.g., P.O. Box 123, House No.',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: cityController,
                decoration: const InputDecoration(
                  labelText: 'City/Area *',
                  hintText: 'e.g., Nairobi, Mombasa',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: postalController,
                decoration: const InputDecoration(
                  labelText: 'Postal Code (Optional)',
                  hintText: 'e.g., 00100',
                ),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: landmarkController,
                decoration: const InputDecoration(
                  labelText: 'Landmark (Optional)',
                  hintText: 'e.g., Near supermarket',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (streetController.text.trim().isEmpty || cityController.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please fill in street address and city')),
                );
                return;
              }
              
              final user = FirebaseAuth.instance.currentUser;
              if (user != null) {
                await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
                  'streetAddress': streetController.text.trim(),
                  'city': cityController.text.trim(),
                  'postalCode': postalController.text.trim(),
                  'landmark': landmarkController.text.trim(),
                });
                
                setState(() {
                  _streetAddress = streetController.text.trim();
                  _city = cityController.text.trim();
                  _postalCode = postalController.text.trim();
                  _landmark = landmarkController.text.trim();
                });
              }
              
              if (context.mounted) {
                Navigator.pop(context);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cartProvider = context.watch<CartProvider>();
    final totalKes = cartProvider.total;

    return Scaffold(
      appBar: AppBar(title: const Text('Place Order'), centerTitle: true),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSectionTitle('Order Items'),
                  const SizedBox(height: 8),
                  ...cartProvider.items.map(
                    (item) => OrderSummaryCard(
                      productName: item.name,
                      imageUrl: item.imageUrl,
                      quantity: item.quantity,
                      size: item.selectedSize,
                      price: item.total,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildSectionTitle('Delivery Address'),
                  const SizedBox(height: 8),
                  _buildDeliveryInfo(),
                  const SizedBox(height: 16),
                  _buildSectionTitle('Payment Method'),
                  const SizedBox(height: 8),
                  _buildPaymentMethodSelection(),
                  const SizedBox(height: 24),
                  _buildTotalSection(totalKes),
                  const SizedBox(height: 24),
                  _buildConfirmButton(),
                ],
              ),
            ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold));
  }

  Widget _buildDeliveryInfo() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Delivery Address', style: TextStyle(fontWeight: FontWeight.bold)),
              TextButton.icon(
                onPressed: _editAddress,
                icon: const Icon(Icons.edit, size: 16),
                label: const Text('Edit'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.person, size: 16, color: Colors.grey),
              const SizedBox(width: 8),
              Text(_userName ?? 'Unknown', style: const TextStyle(fontSize: 14)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.phone, size: 16, color: Colors.grey),
              const SizedBox(width: 8),
              Text(_userPhone ?? 'Not provided', style: const TextStyle(fontSize: 14)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.location_on, size: 16, color: Colors.grey),
              const SizedBox(width: 8),
              Expanded(child: Text(fullAddress, style: const TextStyle(fontSize: 14))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentMethodSelection() {
    return Column(
      children: [
        _paymentTile('M-Pesa', 'Pay via STK Push to your phone', Icons.phone_android, Colors.green, 'mpesa'),
        const SizedBox(height: 8),
        _paymentTile('Cash on Delivery', 'Pay when you receive your order', Icons.local_shipping, Colors.blue, 'cod'),
      ],
    );
  }

  Widget _paymentTile(String title, String subtitle, IconData icon, Color color, String value) {
    final isSelected = _selectedPaymentMethod == value;
    return InkWell(
      onTap: () => setState(() => _selectedPaymentMethod = value),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.1) : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isSelected ? color : Colors.grey.shade300, width: isSelected ? 2 : 1),
        ),
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(subtitle, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                ],
              ),
            ),
            if (isSelected) Icon(Icons.check_circle, color: color),
          ],
        ),
      ),
    );
  }

  Widget _buildTotalSection(double totalKes) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text('Total:', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          Text(
            'KSh ${NumberFormat('#,##0').format(totalKes)}',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.green),
          ),
        ],
      ),
    );
  }

  Widget _buildConfirmButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _selectedPaymentMethod == null
            ? null
            : () {
                widget.onConfirmOrder(_selectedPaymentMethod!);
              },
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 16),
          backgroundColor: Colors.green,
          foregroundColor: Colors.white,
        ),
        child: const Text('Place Order', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ),
    );
  }
}
