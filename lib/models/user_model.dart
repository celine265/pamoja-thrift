import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

enum UserRole { buyer, seller }

class UserModel {
  final String uid;
  final String email;
  final UserRole role;
  final DateTime createdAt;

  UserModel({
    required this.uid,
    required this.email,
    required this.role,
    required this.createdAt,
  });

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
      role: data['role'] == 'seller' ? UserRole.seller : UserRole.buyer,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'uid': uid,
      'email': email,
      'role': role == UserRole.seller ? 'seller' : 'buyer',
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
