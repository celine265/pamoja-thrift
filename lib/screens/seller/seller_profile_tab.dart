import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/seller_service.dart';
import '../../models/seller_profile_model.dart';
import '../../screens/login_screen.dart';
import 'edit_seller_profile_screen.dart';

class SellerProfileTab extends StatefulWidget {
  const SellerProfileTab({super.key});

  @override
  State<SellerProfileTab> createState() => _SellerProfileTabState();
}

class _SellerProfileTabState extends State<SellerProfileTab> {
  final SellerService _sellerService = SellerService();
  SellerProfileModel? _profile;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final authProvider = context.read<AuthProvider>();
    final uid = authProvider.user?.uid;
    if (uid == null) return;

    try {
      final profile = await _sellerService.getSellerProfile(uid);
      setState(() {
        _profile = profile;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.user;

    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Seller Profile')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.store_outlined, size: 64, color: Colors.grey[400]),
              const SizedBox(height: 16),
              const Text('Sign in to access your seller profile'),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen())),
                child: const Text('Sign In'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Seller Profile'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => EditSellerProfileScreen(profile: _profile)));
              _loadProfile();
            },
            tooltip: 'Edit Profile',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 50,
                        backgroundColor: Colors.teal,
                        backgroundImage: _profile?.profileImageUrl != null ? NetworkImage(_profile!.profileImageUrl!) : null,
                        child: _profile?.profileImageUrl == null
                            ? Text(
                                (_profile?.shopName.isNotEmpty == true ? _profile!.shopName[0] : user.email![0]).toUpperCase(),
                                style: const TextStyle(fontSize: 36, color: Colors.white),
                              )
                            : null,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _profile?.shopName ?? 'My Shop',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      Text(_profile?.email ?? user.email ?? '', style: TextStyle(color: Colors.grey[600])),
                    ],
                  ),
                ),
                const Divider(),
                _buildInfoTile(Icons.store, 'Shop Name', _profile?.shopName ?? 'Not set'),
                _buildInfoTile(Icons.person, 'Owner Name', _profile?.name ?? 'Not set'),
                _buildInfoTile(Icons.phone, 'Phone', _profile?.phone ?? 'Not set'),
                _buildInfoTile(Icons.location_on, 'Location', _profile?.location ?? 'Not set'),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.edit_note),
                  title: const Text('Edit Shop Profile'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => EditSellerProfileScreen(profile: _profile)));
                    _loadProfile();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.help_outline),
                  title: const Text('Help & Support'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {},
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.logout, color: Colors.red),
                  title: const Text('Logout', style: TextStyle(color: Colors.red)),
                  onTap: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Logout'),
                        content: const Text('Are you sure you want to logout?'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                          TextButton(
                            onPressed: () => Navigator.pop(context, true),
                            style: TextButton.styleFrom(foregroundColor: Colors.red),
                            child: const Text('Logout'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      await authProvider.logout();
                    }
                  },
                ),
              ],
            ),
    );
  }

  Widget _buildInfoTile(IconData icon, String label, String value) {
    return ListTile(
      leading: Icon(icon, color: Colors.teal),
      title: Text(label, style: TextStyle(color: Colors.grey[600], fontSize: 12)),
      subtitle: Text(value, style: const TextStyle(fontWeight: FontWeight.w500)),
    );
  }
}
