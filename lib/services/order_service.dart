import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/order_model.dart';

class OrderService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _orders => _firestore.collection('orders');

  Future<String> createOrder(OrderModel order) async {
    final docRef = await _orders.add(order.toFirestore());
    return docRef.id;
  }

  Future<List<OrderModel>> getBuyerOrders(String buyerId) async {
    final snapshot = await _orders.where('buyerId', isEqualTo: buyerId).orderBy('createdAt', descending: true).get();
    return snapshot.docs.map((doc) => OrderModel.fromFirestore(doc.data(), doc.id)).toList();
  }

  Future<List<OrderModel>> getSellerOrders(String sellerId) async {
    final snapshot = await _orders.where('sellerId', isEqualTo: sellerId).orderBy('createdAt', descending: true).get();
    return snapshot.docs.map((doc) => OrderModel.fromFirestore(doc.data(), doc.id)).toList();
  }

  Future<void> updateOrderStatus(String orderId, OrderStatus status) async {
    await _orders.doc(orderId).update({'status': status.name});
  }

  Future<void> cancelOrder(String orderId) async {
    await _orders.doc(orderId).update({'status': 'cancelled'});
  }

  Future<OrderModel?> getOrder(String orderId) async {
    final doc = await _orders.doc(orderId).get();
    if (doc.exists) {
      return OrderModel.fromFirestore(doc.data()!, doc.id);
    }
    return null;
  }

  Stream<List<OrderModel>> streamSellerOrders(String sellerId) {
    return _orders.where('sellerId', isEqualTo: sellerId).orderBy('createdAt', descending: true).snapshots().map((
      snapshot,
    ) {
      return snapshot.docs.map((doc) => OrderModel.fromFirestore(doc.data(), doc.id)).toList();
    });
  }
}
