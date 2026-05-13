import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';
import 'storage_service.dart';

class UserService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final StorageService _storageService = StorageService();

  Future<void> saveUser(UserModel user) async {
    await _firestore.collection('users').doc(user.uid).set(user.toFirestore());
  }

  Future<UserModel?> getUser(String uid) async {
    final doc = await _firestore.collection('users').doc(uid).get();
    if (doc.exists) {
      return UserModel.fromFirestore(doc.data()!);
    }
    return null;
  }

  Future<void> updateUserRole(String uid, UserRole role) async {
    await _firestore.collection('users').doc(uid).update({
      'role': role == UserRole.seller ? 'seller' : 'buyer',
    });
  }

  Future<void> updateProfileImageUrl(String uid, String profileImageUrl) async {
    await _firestore.collection('users').doc(uid).set(
      {'profileImageUrl': profileImageUrl},
      SetOptions(merge: true),
    );
  }

  Future<void> clearProfileImage(String uid) async {
    await _storageService.deleteProfileImage(uid);
    await _firestore.collection('users').doc(uid).set(
      {'profileImageUrl': null},
      SetOptions(merge: true),
    );
  }

  Future<void> updateUserField(String uid, String field, String value) async {
    await _firestore.collection('users').doc(uid).set(
      {field: value},
      SetOptions(merge: true),
    );
  }
}
