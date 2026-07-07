import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../models/user_model.dart';
import '../services/fcm_service.dart';
import '../theme/app_theme.dart';
import 'buyer/buyer_main_screen.dart';
import 'seller/seller_main_screen.dart';

class CompleteProfileScreen extends StatelessWidget {
  const CompleteProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.person_add, size: 80, color: AppColors.primary),
                const SizedBox(height: 16),
                Text(
                  'Complete Your Profile',
                  style: Theme.of(
                    context,
                  ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold, color: AppColors.primary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Please select your role to continue',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.grey[600]),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => authProvider.setSelectedRole(UserRole.buyer),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              color: authProvider.selectedRole == UserRole.buyer
                                  ? AppColors.primary
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Buyer',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: authProvider.selectedRole == UserRole.buyer
                                    ? Colors.white
                                    : Colors.grey[600],
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => authProvider.setSelectedRole(UserRole.seller),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              color: authProvider.selectedRole == UserRole.seller
                                  ? AppColors.primary
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Seller',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: authProvider.selectedRole == UserRole.seller
                                    ? Colors.white
                                    : Colors.grey[600],
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),
                ElevatedButton(
                  onPressed: authProvider.isLoading ? null : () => _continueAs(context, authProvider),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: authProvider.isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Continue', style: TextStyle(fontSize: 16)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _continueAs(BuildContext context, AuthProvider authProvider) async {
    if (authProvider.user == null) return;

    await authProvider.saveUserToFirestore(authProvider.user!, authProvider.selectedRole);
    await authProvider.fetchUserRole(authProvider.user!.uid);

    if (authProvider.selectedRole == UserRole.seller) {
      await FCMService.subscribeSellerTopic(authProvider.user!.uid);
    } else {
      await FCMService.subscribeBuyerTopic(authProvider.user!.uid);
    }

    if (context.mounted) {
      final role = authProvider.selectedRole;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => role == UserRole.seller ? const SellerMainScreen() : const BuyerMainScreen()),
        (route) => false,
      );
    }
  }
}
