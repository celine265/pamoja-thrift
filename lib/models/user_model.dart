import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

enum UserRole { buyer, seller }

class UserModel {
  final String uid;
  final String email;
  final String? name;
  final String? phone;
  final UserRole role;
  final DateTime createdAt;
  final String? profileImageUrl;
  final String? streetAddress;
  final String? city;
  final String? postalCode;
  final String? landmark;

  UserModel({
    required this.uid,
    required this.email,
    this.name,
    this.phone,
    required this.role,
    required this.createdAt,
    this.profileImageUrl,
    this.streetAddress,
    this.city,
    this.postalCode,
    this.landmark,
  });

  String get fullAddress {
    final parts = <String>[];
    if (streetAddress != null && streetAddress!.isNotEmpty) parts.add(streetAddress!);
    if (city != null && city!.isNotEmpty) parts.add(city!);
    if (postalCode != null && postalCode!.isNotEmpty) parts.add(postalCode!);
    if (landmark != null && landmark!.isNotEmpty) parts.add(landmark!);
    return parts.join(', ');
  }

  bool get hasAddress => streetAddress != null && streetAddress!.isNotEmpty && city != null && city!.isNotEmpty;

  factory UserModel.fromFirebaseUser(User user, UserRole role) {
    return UserModel(
      uid: user.uid,
      email: user.email ?? '',
      role: role,
      createdAt: DateTime.now(),
    );
  }

  factory UserModel.fromFirestore(Map<String, dynamic> data) {
    return UserModel(
      uid: data['uid'] ?? '',
      email: data['email'] ?? '',
      name: data['name'],
      phone: data['phone'],
      role: data['role'] == 'seller' ? UserRole.seller : UserRole.buyer,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      profileImageUrl: data['profileImageUrl'],
      streetAddress: data['streetAddress'],
      city: data['city'],
      postalCode: data['postalCode'],
      landmark: data['landmark'],
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'uid': uid,
      'email': email,
      'name': name,
      'phone': phone,
      'role': role == UserRole.seller ? 'seller' : 'buyer',
      'createdAt': Timestamp.fromDate(createdAt),
      'profileImageUrl': profileImageUrl,
      'streetAddress': streetAddress,
      'city': city,
      'postalCode': postalCode,
      'landmark': landmark,
    };
  }

  UserModel copyWith({
    String? uid,
    String? email,
    UserRole? role,
    DateTime? createdAt,
    String? profileImageUrl,
    String? streetAddress,
    String? city,
    String? postalCode,
    String? landmark,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      email: email ?? this.email,
      role: role ?? this.role,
      createdAt: createdAt ?? this.createdAt,
      profileImageUrl: profileImageUrl ?? this.profileImageUrl,
      streetAddress: streetAddress ?? this.streetAddress,
      city: city ?? this.city,
      postalCode: postalCode ?? this.postalCode,
      landmark: landmark ?? this.landmark,
    );
  }
}
