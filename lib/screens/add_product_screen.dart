import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'dart:math';
import '../providers/auth_provider.dart';
import '../models/product_model.dart';
import '../services/product_service.dart';
import '../services/storage_service.dart';
import '../widgets/custom_text_field.dart';
import '../theme/app_theme.dart';

class AddProductScreen extends StatefulWidget {
  final ProductModel? product;

  const AddProductScreen({super.key, this.product});

  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  final _costPriceController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _stockController = TextEditingController();
  final StorageService _storageService = StorageService();
  final ProductService _productService = ProductService();
  final ImagePicker _imagePicker = ImagePicker();
  final Random _random = Random();

  String _generateId() {
    const chars = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    return List.generate(20, (_) => chars[_random.nextInt(chars.length)]).join();
  }

  String _selectedCategory = 'Men';
  final List<String> _selectedSizes = ['M', 'L'];
  bool _isLoading = false;
  final List<File> _selectedImages = [];
  List<String> _existingImageUrls = [];

  final List<String> _categories = ['Men', 'Women', 'Kids', 'Bags', 'Unisex'];
  final List<String> _allSizes = ['XS', 'S', 'M', 'L', 'XL', 'XXL'];
  bool _isSold = false;

  static const int maxImages = 5;

  @override
  void initState() {
    super.initState();
    _isSold = widget.product?.isSold ?? false;
    if (widget.product != null) {
      _nameController.text = widget.product!.name;
      _priceController.text = widget.product!.price.toString();
      _costPriceController.text = widget.product!.costPrice.toString();
      _descriptionController.text = widget.product!.description ?? '';
      _stockController.text = widget.product!.stock.toString();
      _selectedCategory = widget.product!.category;
      _existingImageUrls = List<String>.from(widget.product!.imageUrls);
      _selectedSizes.clear();
      _selectedSizes.addAll(widget.product!.sizes);
    }
    _stockController.addListener(_onStockChanged);
  }

  void _onStockChanged() {
    setState(() {});
  }

  bool get _isStockZero {
    final stock = int.tryParse(_stockController.text) ?? -1;
    return stock == 0;
  }

  @override
  void dispose() {
    _stockController.removeListener(_onStockChanged);
    _nameController.dispose();
    _priceController.dispose();
    _costPriceController.dispose();
    _descriptionController.dispose();
    _stockController.dispose();
    super.dispose();
  }

  int get _totalImageCount => _selectedImages.length + _existingImageUrls.length;

  TextEditingController get _buyingPriceController => _costPriceController;

  Future<File> _copyToPermanentDirectory(File sourceFile) async {
    final directory = await getApplicationDocumentsDirectory();
    final permanentDir = Directory('${directory.path}/product_images');
    if (!await permanentDir.exists()) {
      await permanentDir.create(recursive: true);
    }
    final fileName = '${DateTime.now().millisecondsSinceEpoch}_${sourceFile.path.split('/').last}';
    final destinationPath = '${permanentDir.path}/$fileName';
    return await sourceFile.copy(destinationPath);
  }

  Future<void> _pickImages(ImageSource source) async {
    if (_totalImageCount >= maxImages) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Maximum $maxImages images allowed')));
      }
      return;
    }

    final remainingSlots = maxImages - _totalImageCount;

    if (source == ImageSource.gallery) {
      final pickedFiles = await _imagePicker.pickMultiImage(
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85,
        limit: remainingSlots,
      );
      if (pickedFiles.isNotEmpty) {
        final permanentImages = <File>[];
        for (final file in pickedFiles) {
          if (_totalImageCount + permanentImages.length < maxImages) {
            final permanentFile = await _copyToPermanentDirectory(File(file.path));
            permanentImages.add(permanentFile);
          }
        }
        setState(() => _selectedImages.addAll(permanentImages));
      }
    } else {
      final pickedFile = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85,
      );
      if (pickedFile != null && _totalImageCount < maxImages) {
        final permanentFile = await _copyToPermanentDirectory(File(pickedFile.path));
        setState(() => _selectedImages.add(permanentFile));
      }
    }
  }

  void _removeNewImage(int index) {
    setState(() => _selectedImages.removeAt(index));
  }

  void _removeExistingImage(int index) {
    setState(() => _existingImageUrls.removeAt(index));
  }

  void _showImageSourceDialog() {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose  from Gallery'),
              onTap: () {
                Navigator.pop(context);
                _pickImages(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Take a Photo'),
              onTap: () {
                Navigator.pop(context);
                _pickImages(ImageSource.camera);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveProduct() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedSizes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select at least one size')));
      return;
    }

    setState(() => _isLoading = true);

    try {
      final authProvider = context.read<AuthProvider>();
      if (authProvider.user == null) {
        throw Exception('User not logged in');
      }

      final productId = widget.product?.id ?? _generateId();

      List<String> imageUrls = [];
      List<String> thumbnailUrls = [];

      if (_selectedImages.isNotEmpty) {
        final detailedResults = await _storageService.uploadProductImagesWithThumbnailsDetailed(
          _selectedImages,
          productId,
        );
        for (final result in detailedResults) {
          imageUrls.add(result['main']!);
          thumbnailUrls.add(result['thumbnail']!);
        }
      }

      if (widget.product != null && _existingImageUrls.isNotEmpty) {
        final existingThumbnails = List<String>.from(widget.product!.thumbnailUrls);
        imageUrls = [..._existingImageUrls, ...imageUrls];
        thumbnailUrls = [...existingThumbnails, ...thumbnailUrls];
      }

      final productName = _nameController.text
          .trim()
          .split(' ')
          .map((word) => word.isNotEmpty ? '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}' : '')
          .join(' ');

      final product = ProductModel(
        id: productId,
        name: productName,
        price: double.parse(_priceController.text.trim()),
        costPrice: double.parse(_costPriceController.text.trim()),
        imageUrls: imageUrls,
        thumbnailUrls: thumbnailUrls,
        category: _selectedCategory,
        sizes: _selectedSizes,
        stock: int.parse(_stockController.text.trim()),
        sellerId: authProvider.user!.uid,
        description: _descriptionController.text.trim().isEmpty ? null : _descriptionController.text.trim(),
        condition: widget.product?.condition ?? 'New',
        isSold: _isSold,
      );

      if (widget.product != null) {
        await _productService.updateProduct(widget.product!.id, product);
      } else {
        await _productService.addProduct(product);
      }

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(widget.product != null ? 'Product updated!' : 'Product added!')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to save product: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: Text(
          widget.product != null ? 'Edit Product' : 'Add Product',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 200,
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey[300]!),
                ),
                child: _totalImageCount > 0
                    ? _buildImageGrid()
                    : GestureDetector(onTap: _showImageSourceDialog, child: _buildImagePlaceholder()),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton.icon(
                    onPressed: _showImageSourceDialog,
                    icon: const Icon(Icons.camera_alt, size: 20),
                    label: Text(_totalImageCount > 0 ? 'Add More Images' : 'Add Images', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  ),
                  if (_totalImageCount > 0)
                    TextButton.icon(
                      onPressed: _showImageSourceDialog,
                      icon: const Icon(Icons.refresh, size: 20),
                      label: const Text('Change All', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  '$_totalImageCount/$maxImages images',
                  style: TextStyle(color: Colors.grey[600], fontSize: 15),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 16),
              CustomTextField(
                controller: _nameController,
                label: 'Product Name',
                validator: (value) {
                  if (value == null || value.isEmpty) return 'Please enter product name';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              CustomTextField(
                controller: _buyingPriceController,
                label: 'Buying Price (KSh) *',
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (value) {
                  if (value == null || value.isEmpty) return 'Please enter buying price (required for profit tracking)';
                  final cost = double.tryParse(value);
                  if (cost == null) return 'Please enter a valid number';
                  if (cost <= 0) return 'Buying price must be greater than 0';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              CustomTextField(
                controller: _priceController,
                label: 'Selling Price (KSh)',
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (value) {
                  if (value == null || value.isEmpty) return 'Please enter price';
                  if (double.tryParse(value) == null) return 'Please enter a valid number';
                  final sellingPrice = double.tryParse(value) ?? 0;
                  final buyingPrice = double.tryParse(_costPriceController.text.trim()) ?? 0;
                  if (buyingPrice > 0 && sellingPrice <= buyingPrice) {
                    return 'Selling price must be higher than buying price';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              CustomDropdown(
                label: 'Category',
                value: _selectedCategory,
                items: _categories,
                onChanged: (value) {
                  if (value != null) setState(() => _selectedCategory = value);
                },
              ),
              const SizedBox(height: 16),
              CustomTextField(
                controller: _stockController,
                label: 'Stock Quantity',
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (value == null || value.isEmpty) return 'Please enter stock quantity';
                  if (int.tryParse(value) == null) return 'Please enter a valid number';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              CustomTextField(controller: _descriptionController, label: 'Description', maxLines: 4),
              const SizedBox(height: 16),
              Text(
                'Available Sizes',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey[800],
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: _allSizes.map((size) {
                  final isSelected = _selectedSizes.contains(size);
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        if (isSelected) {
                          _selectedSizes.remove(size);
                        } else {
                          _selectedSizes.add(size);
                        }
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      decoration: BoxDecoration(
                        color: isSelected ? const Color(0xFF00695C) : Colors.grey[200],
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        size,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: isSelected ? Colors.white : Colors.grey[700],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              if (_isStockZero) ...[
                const SizedBox(height: 4),
                Text(
                  'Cannot mark as sold - stock is zero',
                  style: TextStyle(fontSize: 15, color: Colors.grey[500], fontStyle: FontStyle.italic),
                ),
              ],
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: _isLoading ? null : _saveProduct,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Text(
                        widget.product != null ? 'Update Product' : 'Add Product',
                        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildImageGrid() {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
        ),
        itemCount: _totalImageCount,
        itemBuilder: (context, index) {
          if (index < _existingImageUrls.length) {
            return _buildImageTile(
              imageUrl: _existingImageUrls[index],
              onRemove: () => _removeExistingImage(index),
              isPrimary: index == 0,
            );
          } else {
            final newImageIndex = index - _existingImageUrls.length;
            return _buildImageTile(
              imageFile: _selectedImages[newImageIndex],
              onRemove: () => _removeNewImage(newImageIndex),
              isPrimary: index == 0,
            );
          }
        },
      ),
    );
  }

  Widget _buildImageTile({String? imageUrl, File? imageFile, required VoidCallback onRemove, bool isPrimary = false}) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: imageUrl != null
              ? Image.network(imageUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _buildImagePlaceholder())
              : Image.file(imageFile!, fit: BoxFit.cover),
        ),
        Positioned(
          top: 4,
          right: 4,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
              child: const Icon(Icons.close, size: 16, color: Colors.white),
            ),
          ),
        ),
        if (isPrimary)
          Positioned(
            bottom: 4,
            left: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(4)),
              child: const Text('PRIMARY', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
            ),
          ),
      ],
    );
  }

  Widget _buildImagePlaceholder() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.add_a_photo, size: 48, color: Colors.grey[400]),
        const SizedBox(height: 8),
        Text('Tap to add images', style: TextStyle(color: const Color.fromARGB(255, 22, 17, 17), fontSize: 17, fontWeight: FontWeight.w500)),
      ],
    );
  }
}
