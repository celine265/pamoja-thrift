import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/seller_dashboard_provider.dart';
import '../../widgets/seller/summary_card.dart';
import '../../widgets/seller/order_list_item.dart';
import '../../widgets/seller/wallet_section.dart';
import '../../widgets/seller/filter_chips.dart';
import '../../theme/app_theme.dart';

class SellerDashboardScreen extends StatefulWidget {
  const SellerDashboardScreen({super.key});

  @override
  State<SellerDashboardScreen> createState() => _SellerDashboardScreenState();
}

class _SellerDashboardScreenState extends State<SellerDashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadData();
    });
  }

  Future<void> _loadData() async {
    final authProvider = context.read<AuthProvider>();
    if (authProvider.user != null) {
      await context.read<SellerDashboardProvider>().loadOrders(authProvider.user!.uid);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<SellerDashboardProvider>(
      builder: (context, provider, _) {
        if (provider.isLoading) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        final screenWidth = MediaQuery.of(context).size.width;
        final cardWidth = (screenWidth - AppSpacing.md * 2 - AppSpacing.sm * 2) / 3;

        return Scaffold(
          backgroundColor: AppColors.background,
          body: RefreshIndicator(
            onRefresh: _loadData,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(provider, cardWidth),
                  _buildFilters(provider),
                  _buildOrdersList(provider),
                  if (provider.topSellingProducts.isNotEmpty) _buildTopSellingSection(provider.topSellingProducts),
                  const SizedBox(height: 120),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(SellerDashboardProvider provider, double cardWidth) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(AppRadius.lg),
          bottomRight: Radius.circular(AppRadius.lg),
        ),
        boxShadow: const [
          BoxShadow(
            color: AppColors.cardShadow,
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Dashboard',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _buildSummaryCardsRow(provider, cardWidth),
              const SizedBox(height: AppSpacing.lg),
              WalletSection(
                availableBalance: provider.availableBalance,
                pendingBalance: provider.pendingBalance,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCardsRow(SellerDashboardProvider provider, double cardWidth) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        SizedBox(
          width: cardWidth,
          child: SummaryCard(
            icon: Icons.shopping_cart,
            label: 'Total Sales',
            value: 'KSh ${provider.totalSales.toStringAsFixed(0)}',
            trend: provider.salesTrend,
            iconColor: AppColors.primary,
          ),
        ),
        SizedBox(
          width: cardWidth,
          child: SummaryCard(
            icon: Icons.trending_up,
            label: 'Net Profit',
            value: 'KSh ${provider.netProfit.toStringAsFixed(0)}',
            iconColor: AppColors.success,
            trendColor: AppColors.success,
          ),
        ),
        SizedBox(
          width: cardWidth,
          child: SummaryCard(
            icon: Icons.account_balance_wallet,
            label: 'Wallet',
            value: 'KSh ${provider.availableBalance.toStringAsFixed(0)}',
            iconColor: AppColors.accent,
          ),
        ),
      ],
    );
  }

  Widget _buildFilters(SellerDashboardProvider provider) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: FilterChips(
        selectedTimeFilter: provider.timeFilter,
        selectedStatusFilter: provider.statusFilter,
        onTimeFilterChanged: provider.setTimeFilter,
        onStatusFilterChanged: provider.setStatusFilter,
      ),
    );
  }

  Widget _buildOrdersList(SellerDashboardProvider provider) {
    if (provider.filteredOrders.isEmpty) {
      return _buildEmptyState();
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        boxShadow: const [
          BoxShadow(
            color: AppColors.cardShadow,
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: provider.filteredOrders.length,
        separatorBuilder: (context, index) => const Divider(height: 1, color: AppColors.divider),
        itemBuilder: (context, index) {
          final order = provider.filteredOrders[index];
          return OrderListItem(order: order);
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      margin: const EdgeInsets.all(AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.receipt_long, size: 64, color: AppColors.textSecondary),
          const SizedBox(height: AppSpacing.md),
          Text(
            'No orders yet',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Orders will appear here once customers purchase your items',
            style: AppTextStyles.caption,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildTopSellingSection(Map<String, int> topProducts) {
    return Container(
      margin: const EdgeInsets.all(AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        boxShadow: const [
          BoxShadow(
            color: AppColors.cardShadow,
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.star, size: 20, color: AppColors.warning),
              SizedBox(width: AppSpacing.sm),
              Text(
                'Top Selling Products',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          ...topProducts.entries.take(5).map((entry) {
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      entry.key,
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '${entry.value} sold',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.success,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}