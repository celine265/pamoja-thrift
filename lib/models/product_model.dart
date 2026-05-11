import 'package:cloud_firestore/cloud_firestore.dart';

class ProductModel {
  final String id;
  final String name;
  final double price;
  final double costPrice;
  final List<String> imageUrls;
  final List<String> thumbnailUrls;
  final String category;
  final List<String> sizes;
  final int stock;
  final String sellerId;
  final String? description;
  final String condition;
  final bool isSold;
  final List<String> favouriteBy;
  final DateTime? createdAt;

  ProductModel({
    required this.id,
    required this.name,
    required this.price,
    this.costPrice = 0,
    required this.imageUrls,
    this.thumbnailUrls = const [],
    required this.category,
    required this.sizes,
    required this.stock,
    required this.sellerId,
    this.description,
    this.condition = 'New',
    this.isSold = false,
    this.favouriteBy = const [],
    this.createdAt,
  });

  String get primaryImageUrl => imageUrls.isNotEmpty ? imageUrls.first : '';
  String get primaryThumbnailUrl => thumbnailUrls.isNotEmpty ? thumbnailUrls.first : (imageUrls.isNotEmpty ? imageUrls.first : '');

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

    final dynamic thumbnailData = data['thumbnailUrls'];
    List<String> thumbnailUrlsList;
    if (thumbnailData is List) {
      thumbnailUrlsList = thumbnailData.map((e) => e.toString()).toList();
    } else {
      thumbnailUrlsList = [];
    }

    return ProductModel(
      id: docId,
      name: data['name'] ?? '',
      price: (data['price'] ?? 0).toDouble(),
      costPrice: (data['costPrice'] ?? 0).toDouble(),
      imageUrls: imageUrlsList,
      thumbnailUrls: thumbnailUrlsList,
      category: data['category'] ?? '',
      sizes: List<String>.from(data['sizes'] ?? []),
      stock: data['stock'] ?? 0,
      sellerId: data['sellerId'] ?? '',
      description: data['description'],
      condition: data['condition'] ?? 'New',
      isSold: data['isSold'] ?? false,
      favouriteBy: List<String>.from(data['favouriteBy'] ?? []),
      createdAt: data['createdAt'] != null ? (data['createdAt'] is Timestamp ? (data['createdAt'] as Timestamp).toDate() : DateTime.tryParse(data['createdAt'].toString())) : null,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'price': price,
      'costPrice': costPrice,
      'imageUrls': imageUrls,
      'thumbnailUrls': thumbnailUrls,
      'category': category,
      'sizes': sizes,
      'stock': stock,
      'sellerId': sellerId,
      'description': description,
      'condition': condition,
      'isSold': isSold,
      'favouriteBy': favouriteBy,
      'createdAt': createdAt ?? FieldValue.serverTimestamp(),
    };
  }

  ProductModel copyWith({
    String? id,
    String? name,
    double? price,
    List<String>? imageUrls,
    List<String>? thumbnailUrls,
    String? category,
    List<String>? sizes,
    int? stock,
    String? sellerId,
    String? description,
    String? condition,
    bool? isSold,
    List<String>? favouriteBy,
    DateTime? createdAt,
  }) {
    return ProductModel(
      id: id ?? this.id,
      name: name ?? this.name,
      price: price ?? this.price,
      imageUrls: imageUrls ?? this.imageUrls,
      thumbnailUrls: thumbnailUrls ?? this.thumbnailUrls,
      category: category ?? this.category,
      sizes: sizes ?? this.sizes,
      stock: stock ?? this.stock,
      sellerId: sellerId ?? this.sellerId,
      description: description ?? this.description,
      condition: condition ?? this.condition,
      isSold: isSold ?? this.isSold,
      favouriteBy: favouriteBy ?? this.favouriteBy,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}