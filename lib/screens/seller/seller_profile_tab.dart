import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';

import '../../providers/auth_provider.dart';
import '../../services/storage_service.dart';
import '../../services/seller_service.dart';
import '../../services/user_service.dart';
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
  final StorageService _storageService = StorageService();
  final UserService _userService = UserService();
  final ImagePicker _picker = ImagePicker();

  SellerProfileModel? _profile;
  String? _profileImageUrl;
  bool _isLoading = true;

  double _uploadProgress = 0;
  bool _isUploading = false;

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
      final user = await _userService.getUser(uid);
      setState(() {
        _profile = profile;
        _profileImageUrl = user?.profileImageUrl;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  // 🔽 PICK IMAGE SOURCE
  Future<ImageSource?> _showImageSourceSheet() async {
    return await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (_) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Camera'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showProfileImageOptions(String userId) async {
    final hasImage = _profileImageUrl != null;

    final option = await showModalBottomSheet<String>(
      context: context,
      builder: (_) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Change Photo'),
              onTap: () => Navigator.pop(context, 'change'),
            ),
            if (hasImage)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: const Text('Remove Photo', style: TextStyle(color: Colors.red)),
                onTap: () => Navigator.pop(context, 'remove'),
            ),
          ],
        ),
      ),
    );

    if (option == 'change') {
      await _pickAndUploadImage(userId);
    } else if (option == 'remove') {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Remove Photo'),
          content: const Text('Are you sure you want to remove your profile photo?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('Remove'),
            ),
          ],
        ),
      );
      if (confirm == true) {
        await _userService.clearProfileImage(userId);
        await _loadProfile();
      }
    }
  }

  // 🔽 MAIN FLOW
  Future<void> _pickAndUploadImage(String userId) async {
    final source = await _showImageSourceSheet();
    if (source == null) return;

    final image = await _picker.pickImage(source: source, imageQuality: 70);

    if (image == null) return;

    setState(() {
      _isUploading = true;
      _uploadProgress = 0;
    });

    final url = await _storageService.uploadProfileImageWithProgress(
      File(image.path),
      userId,
      onProgress: (progress) {
        if (mounted) {
          setState(() => _uploadProgress = progress);
        }
      },
    );
    await _userService.updateProfileImageUrl(userId, url);
    await _loadProfile();

    setState(() {
      _isUploading = false;
    });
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
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => EditSellerProfileScreen(profile: _profile)),
              );
              _loadProfile();
            },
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
                      GestureDetector(
                        onTap: () => _showProfileImageOptions(user.uid),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            CircleAvatar(
                              radius: 50,
                              backgroundColor: Colors.teal,
                              backgroundImage: _profileImageUrl != null
                                  ? NetworkImage(_profileImageUrl!)
                                  : null,
                              child: _profileImageUrl == null
                                  ? Text(
                                      (_profile?.shopName.isNotEmpty == true ? _profile!.shopName[0] : user.email![0])
                                          .toUpperCase(),
                                      style: const TextStyle(fontSize: 36, color: Colors.white),
                                    )
                                  : null,
                            ),

                            // 🔥 PROGRESS OVERLAY
                            if (_isUploading)
                              Positioned.fill(
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.5),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Center(
                                    child: CircularProgressIndicator(value: _uploadProgress, color: Colors.white),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _profileImageUrl != null ? 'Tap to change or remove photo' : 'Tap to add photo',
                        style: TextStyle(color: Colors.grey[600], fontSize: 12),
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
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => EditSellerProfileScreen(profile: _profile)),
                    );
                    _loadProfile();
                  },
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
