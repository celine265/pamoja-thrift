import 'package:cloud_firestore/cloud_firestore.dart';

class ReviewModel {
  final String id;
  final String orderId;
  final String productId;
  final String productName;
  final String sellerId;
  final String reviewerId;
  final String reviewerName;
  final int rating;
  final String? comment;
  final String conversationId;
  final DateTime createdAt;

  ReviewModel({
    required this.id,
    required this.orderId,
    required this.productId,
    required this.productName,
    required this.sellerId,
    required this.reviewerId,
    required this.reviewerName,
    required this.rating,
    this.comment,
    required this.conversationId,
    required this.createdAt,
  });

  factory ReviewModel.fromFirestore(Map<String, dynamic> data, String docId) {
    return ReviewModel(
      id: docId,
      orderId: data['orderId'] ?? '',
      productId: data['productId'] ?? '',
      productName: data['productName'] ?? '',
      sellerId: data['sellerId'] ?? '',
      reviewerId: data['reviewerId'] ?? '',
      reviewerName: data['reviewerName'] ?? '',
      rating: data['rating'] ?? 0,
      comment: data['comment'],
      conversationId: data['conversationId'] ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'orderId': orderId,
      'productId': productId,
      'productName': productName,
      'sellerId': sellerId,
      'reviewerId': reviewerId,
      'reviewerName': reviewerName,
      'rating': rating,
      'comment': comment,
      'conversationId': conversationId,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  ReviewModel copyWith({
    String? id,
    String? orderId,
    String? productId,
    String? productName,
    String? sellerId,
    String? reviewerId,
    String? reviewerName,
    int? rating,
    String? comment,
    String? conversationId,
    DateTime? createdAt,
  }) {
    return ReviewModel(
      id: id ?? this.id,
      orderId: orderId ?? this.orderId,
      productId: productId ?? this.productId,
      productName: productName ?? this.productName,
      sellerId: sellerId ?? this.sellerId,
      reviewerId: reviewerId ?? this.reviewerId,
      reviewerName: reviewerName ?? this.reviewerName,
      rating: rating ?? this.rating,
      comment: comment ?? this.comment,
      conversationId: conversationId ?? this.conversationId,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}