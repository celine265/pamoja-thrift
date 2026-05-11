import 'package:cloud_firestore/cloud_firestore.dart';

enum OrderStatus { pending, confirmed, delivered, cancelled }

class OrderModel {
  final String orderId;
  final String buyerId;
  final String buyerName;
  final String buyerPhone;
  final String buyerEmail;
  final String? buyerAddress;
  final String sellerId;
  final String sellerName;
  final String productId;
  final String productName;
  final String productImage;
  final int quantity;
  final String size;
  final double totalPrice;
  final double costPrice;
  final OrderStatus status;
  final DateTime createdAt;

  OrderModel({
    required this.orderId,
    required this.buyerId,
    required this.buyerName,
    required this.buyerPhone,
    required this.buyerEmail,
    this.buyerAddress,
    required this.sellerId,
    required this.sellerName,
    required this.productId,
    required this.productName,
    required this.productImage,
    required this.quantity,
    required this.size,
    required this.totalPrice,
    this.costPrice = 0,
    required this.status,
    required this.createdAt,
  });

  factory OrderModel.fromFirestore(Map<String, dynamic> data, String docId) {
    return OrderModel(
      orderId: docId,
      buyerId: data['buyerId'] ?? '',
      buyerName: data['buyerName'] ?? '',
      buyerPhone: data['buyerPhone'] ?? '',
      buyerEmail: data['buyerEmail'] ?? '',
      buyerAddress: data['buyerAddress'],
      sellerId: data['sellerId'] ?? '',
      sellerName: data['sellerName'] ?? '',
      productId: data['productId'] ?? '',
      productName: data['productName'] ?? '',
      productImage: data['productImage'] ?? '',
      quantity: data['quantity'] ?? 1,
      size: data['size'] ?? '',
      totalPrice: (data['totalPrice'] ?? 0).toDouble(),
      costPrice: (data['costPrice'] ?? 0).toDouble(),
      status: _parseStatus(data['status']),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  static OrderStatus _parseStatus(String? status) {
    switch (status) {
      case 'confirmed':
        return OrderStatus.confirmed;
      case 'delivered':
        return OrderStatus.delivered;
      case 'cancelled':
        return OrderStatus.cancelled;
      default:
        return OrderStatus.pending;
    }
  }

  Map<String, dynamic> toFirestore() {
    return {
      'buyerId': buyerId,
      'buyerName': buyerName,
      'buyerPhone': buyerPhone,
      'buyerEmail': buyerEmail,
      'buyerAddress': buyerAddress,
      'sellerId': sellerId,
      'sellerName': sellerName,
      'productId': productId,
      'productName': productName,
      'productImage': productImage,
      'quantity': quantity,
      'size': size,
      'totalPrice': totalPrice,
      'costPrice': costPrice,
      'status': status.name,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  String get statusDisplay {
    switch (status) {
      case OrderStatus.pending:
        return 'Pending';
      case OrderStatus.confirmed:
        return 'Confirmed';
      case OrderStatus.delivered:
        return 'Delivered';
      case OrderStatus.cancelled:
        return 'Cancelled';
    }
  }
}
