class ProductModel {
  final String id;
  final String name;
  final double price;
  final List<String> imageUrls;
  final String category;
  final List<String> sizes;
  final int stock;
  final String sellerId;
  final String? description;
  final String condition;
  final bool isSold;

  ProductModel({
    required this.id,
    required this.name,
    required this.price,
    required this.imageUrls,
    required this.category,
    required this.sizes,
    required this.stock,
    required this.sellerId,
    this.description,
    this.condition = 'New',
    this.isSold = false,
  });

  String get primaryImageUrl => imageUrls.isNotEmpty ? imageUrls.first : '';

  factory ProductModel.fromFirestore(Map<String, dynamic> data, String docId) {
    final dynamic imageData = data['imageUrls'];
    List<String> imageUrlsList;

    if (imageData is List) {
      imageUrlsList = imageData.map((e) => e.toString()).toList();
    } else if (imageData is String && imageData.isNotEmpty) {
      imageUrlsList = [imageData];
    } else {
      final legacyImageUrl = data['imageUrl'];
      if (legacyImageUrl is String && legacyImageUrl.isNotEmpty) {
        imageUrlsList = [legacyImageUrl];
      } else {
        imageUrlsList = [];
      }
    }

    return ProductModel(
      id: docId,
      name: data['name'] ?? '',
      price: (data['price'] ?? 0).toDouble(),
      imageUrls: imageUrlsList,
      category: data['category'] ?? '',
      sizes: List<String>.from(data['sizes'] ?? []),
      stock: data['stock'] ?? 0,
      sellerId: data['sellerId'] ?? '',
      description: data['description'],
      condition: data['condition'] ?? 'New',
      isSold: data['isSold'] ?? false,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'name': name,
      'price': price,
      'imageUrls': imageUrls,
      'category': category,
      'sizes': sizes,
      'stock': stock,
      'sellerId': sellerId,
      'description': description,
      'condition': condition,
      'isSold': isSold,
    };
  }

  ProductModel copyWith({
    String? id,
    String? name,
    double? price,
    List<String>? imageUrls,
    String? category,
    List<String>? sizes,
    int? stock,
    String? sellerId,
    String? description,
    String? condition,
    bool? isSold,
  }) {
    return ProductModel(
      id: id ?? this.id,
      name: name ?? this.name,
      price: price ?? this.price,
      imageUrls: imageUrls ?? this.imageUrls,
      category: category ?? this.category,
      sizes: sizes ?? this.sizes,
      stock: stock ?? this.stock,
      sellerId: sellerId ?? this.sellerId,
      description: description ?? this.description,
      condition: condition ?? this.condition,
      isSold: isSold ?? this.isSold,
    );
  }
}
