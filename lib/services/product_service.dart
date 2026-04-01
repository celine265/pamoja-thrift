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
    final productId = product.id;
    
    await _products.doc(productId).set(product.toFirestore());

    log("✅ Product added with ID: $productId");
    log("📦 Product data: ${product.toFirestore()}");

    return productId;
  }

  Future<void> updateProduct(String productId, ProductModel product) async {
    await _products.doc(productId).update(product.toFirestore());
  }

  Future<void> deleteProduct(String productId) async {
    await _products.doc(productId).delete();
  }
}
