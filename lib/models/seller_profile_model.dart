import 'package:cloud_firestore/cloud_firestore.dart';

class SellerProfileModel {
  final String uid;
  final String name;
  final String email;
  final String phone;
  final String shopName;
  final String location;
  final String? profileImageUrl;
  final DateTime createdAt;

  SellerProfileModel({
    required this.uid,
    required this.name,
    required this.email,
    required this.phone,
    required this.shopName,
    required this.location,
    this.profileImageUrl,
    required this.createdAt,
  });

  factory SellerProfileModel.fromFirestore(Map<String, dynamic> data, String docId) {
    return SellerProfileModel(
      uid: docId,
      name: data['name'] ?? '',
      email: data['email'] ?? '',
      phone: data['phone'] ?? '',
      shopName: data['shopName'] ?? '',
      location: data['location'] ?? '',
      profileImageUrl: data['profileImageUrl'],
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'email': email,
      'phone': phone,
      'shopName': shopName,
      'location': location,
      'profileImageUrl': profileImageUrl,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  SellerProfileModel copyWith({
    String? uid,
    String? name,
    String? email,
    String? phone,
    String? shopName,
    String? location,
    String? profileImageUrl,
    DateTime? createdAt,
  }) {
    return SellerProfileModel(
      uid: uid ?? this.uid,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      shopName: shopName ?? this.shopName,
      location: location ?? this.location,
      profileImageUrl: profileImageUrl ?? this.profileImageUrl,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
