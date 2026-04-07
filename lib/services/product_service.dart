import 'dart:developer';

import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/product_model.dart';

class ProductService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _products => _firestore.collection('products');

  Future<List<ProductModel>> getAllProducts() async {
    final snapshot = await _products.get();
    return snapshot.docs.map((doc) => ProductModel.fromFirestore(doc.data(), doc.id)).toList();
  }

  Future<List<ProductModel>> getProductsBySeller(String sellerId) async {
    final snapshot = await _products.where('sellerId', isEqualTo: sellerId).get();
    return snapshot.docs.map((doc) => ProductModel.fromFirestore(doc.data(), doc.id)).toList();
  }

  Future<ProductModel?> getProduct(String productId) async {
    final doc = await _products.doc(productId).get();
    if (doc.exists) {
      return ProductModel.fromFirestore(doc.data()!, doc.id);
    }
    return null;
  }

  Future<String> addProduct(ProductModel product) async {
    final docRef = await _products.add(product.toFirestore());

    log("✅ Product added with ID: ${docRef.id}");
    log("📦 Product data: ${product.toFirestore()}");

    return docRef.id;
  }

  Future<void> updateProduct(String productId, ProductModel product) async {
    await _products.doc(productId).update(product.toFirestore());
  }

  Future<void> deleteProduct(String productId) async {
    await _products.doc(productId).delete();
  }

  Future<void> addToFavourites(String productId, String userId) async {
    final doc = await _products.doc(productId).get();
    if (doc.exists) {
      final data = doc.data()!;
      List<String> favouriteBy = List<String>.from(data['favouriteBy'] ?? []);
      if (!favouriteBy.contains(userId)) {
        favouriteBy.add(userId);
        await _products.doc(productId).update({'favouriteBy': favouriteBy});
      }
    }
  }

  Future<void> removeFromFavourites(String productId, String userId) async {
    final doc = await _products.doc(productId).get();
    if (doc.exists) {
      final data = doc.data()!;
      List<String> favouriteBy = List<String>.from(data['favouriteBy'] ?? []);
      favouriteBy.remove(userId);
      await _products.doc(productId).update({'favouriteBy': favouriteBy});
    }
  }

  Future<List<ProductModel>> getUserFavourites(String userId) async {
    final snapshot = await _products.where('favouriteBy', arrayContains: userId).get();
    return snapshot.docs.map((doc) => ProductModel.fromFirestore(doc.data(), doc.id)).toList();
  }

  Future<bool> isFavourited(String productId, String userId) async {
    final doc = await _products.doc(productId).get();
    if (doc.exists) {
      final data = doc.data()!;
      List<String> favouriteBy = List<String>.from(data['favouriteBy'] ?? []);
      return favouriteBy.contains(userId);
    }
    return false;
  }
}
