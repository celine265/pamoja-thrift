import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/seller_profile_model.dart';

class SellerService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<SellerProfileModel?> getSellerProfile(String uid) async {
    final doc = await _firestore.collection('sellers').doc(uid).get();
    if (doc.exists) {
      return SellerProfileModel.fromFirestore(doc.data()!, doc.id);
    }
    return null;
  }

  Future<void> saveSellerProfile(SellerProfileModel seller) async {
    await _firestore.collection('sellers').doc(seller.uid).set(seller.toFirestore());
  }

  Future<void> updateSellerProfile(String uid, Map<String, dynamic> updates) async {
    await _firestore.collection('sellers').doc(uid).update(updates);
  }

  Future<String?> getSellerName(String sellerId) async {
    final doc = await _firestore.collection('users').doc(sellerId).get();
    if (doc.exists) {
      return doc.data()?['name'] ?? doc.data()?['email'];
    }
    return null;
  }
}
