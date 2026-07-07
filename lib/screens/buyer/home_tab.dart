import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../models/product_model.dart';
import '../../models/cart_model.dart';
import '../../services/product_service.dart';
import '../../providers/cart_provider.dart';
import '../../utils/constants.dart';
import '../../theme/app_theme.dart';
import '../../widgets/shimmer_loading.dart';
import 'product_detail_screen.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  final ProductService _productService = ProductService();
  List<ProductModel> _products = [];
  List<ProductModel> _filteredProducts = [];
  String _selectedCategory = 'All';
  bool _isLoading = true;

  final List<String> _categories = ['All', 'Men', 'Women', 'Kids', 'Unisex', 'Bags'];

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final products = await _productService.getAllProducts();
      products.sort((a, b) => (b.createdAt ?? DateTime.now()).compareTo(a.createdAt ?? DateTime.now()));

      if (!mounted) return;

      setState(() {
        _products = products;
        _filteredProducts = products;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to load products: $e'), backgroundColor: AppColors.error));
    }
  }

  void _filterByCategory(String category) {
    setState(() {
      _selectedCategory = category;
      if (category == 'All') {
        _filteredProducts = _products;
      } else {
        _filteredProducts = _products.where((p) => p.category.toLowerCase() == category.toLowerCase()).toList();
      }
    });
  }

  void _addToCart(ProductModel product) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) =>
          _SizeSelectorSheet(product: product, onSizeSelected: (size) => _onSizeSelected(product, size)),
    );
  }

  void _onSizeSelected(ProductModel product, String size) {
    Navigator.pop(context);

    final cartProvider = context.read<CartProvider>();

    cartProvider.addItem(
      CartItem(
        productId: product.id,
        name: product.name,
        price: product.price,
        costPrice: product.costPrice,
        imageUrl: product.primaryImageUrl,
        selectedSize: size,
        sellerId: product.sellerId,
      ),
    );

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('${product.name} added to cart!'), backgroundColor: AppColors.success));
  }

  String _formatKsh(double price) => 'KSh ${NumberFormat('#,##0').format(price)}';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Pamoja Thrift', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
            Text('Buy & Sell Affordable Items', style: TextStyle(fontSize: 12, color: Colors.white70)),
          ],
        ),
      ),
      body: Column(
        children: [
          _CategoryFilterBar(
            categories: _categories,
            selectedCategory: _selectedCategory,
            onCategorySelected: _filterByCategory,
          ),

          Expanded(
            child: _isLoading
                ? const ShimmerGrid(count: 6)
                : _filteredProducts.isEmpty
                ? const _EmptyState()
                : RefreshIndicator(
                    onRefresh: _loadProducts,
                    child: GridView.builder(
                      padding: const EdgeInsets.all(12),
                      physics: const AlwaysScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        childAspectRatio: 0.60,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                      ),
                      itemCount: _filteredProducts.length,
                      itemBuilder: (context, index) {
                        final product = _filteredProducts[index];
                        return _ProductCard(
                          product: product,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => ProductDetailScreen(product: product)),
                          ),
                          onAddToCart: () => _addToCart(product),
                          formatPriceKsh: _formatKsh,
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/* ---------------- CATEGORY BAR ---------------- */

class _CategoryFilterBar extends StatelessWidget {
  final List<String> categories;
  final String selectedCategory;
  final Function(String) onCategorySelected;

  const _CategoryFilterBar({
    required this.categories,
    required this.selectedCategory,
    required this.onCategorySelected,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 70,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        itemCount: categories.length,
        itemBuilder: (context, index) {
          final category = categories[index];
          final isSelected = selectedCategory == category;

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
            child: InkWell(
              onTap: () => onCategorySelected(category),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.accent : Colors.grey[200],
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Center(
                  child: Text(category, style: TextStyle(color: isSelected ? Colors.white : Colors.black)),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/* ---------------- EMPTY STATE ---------------- */

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Center(child: Text('No products found'));
  }
}

/* ---------------- PRODUCT CARD ---------------- */

class _ProductCard extends StatefulWidget {
  final ProductModel product;
  final VoidCallback onTap;
  final VoidCallback onAddToCart;
  final String Function(double) formatPriceKsh;

  const _ProductCard({
    required this.product,
    required this.onTap,
    required this.onAddToCart,
    required this.formatPriceKsh,
  });

  @override
  State<_ProductCard> createState() => _ProductCardState();
}

class _ProductCardState extends State<_ProductCard> {
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      child: Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Image.network(
                widget.product.primaryImageUrl,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  debugPrint('IMAGE FAILED TO LOAD: ${widget.product.primaryImageUrl} error=$error');
                  return Container(
                    color: Colors.grey[200],
                    child: const Center(
                      child: Icon(Icons.broken_image, color: Colors.grey, size: 48),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.product.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Text(widget.formatPriceKsh(widget.product.price)),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(onPressed: widget.onAddToCart, child: const Text("Add to Cart")),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/* ---------------- SIZE SHEET ---------------- */

class _SizeSelectorSheet extends StatelessWidget {
  final ProductModel product;
  final Function(String) onSizeSelected;

  const _SizeSelectorSheet({required this.product, required this.onSizeSelected});

  @override
  Widget build(BuildContext context) {
    final sizes = ['XS', 'S', 'M', 'L', 'XL', 'XXL'];

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Wrap(
        children: sizes.map((size) {
          final available = product.sizes.contains(size);

          return Padding(
            padding: const EdgeInsets.all(4),
            child: ChoiceChip(
              label: Text(size),
              selected: false,
              onSelected: available ? (_) => onSizeSelected(size) : null,
            ),
          );
        }).toList(),
      ),
    );
  }
}
