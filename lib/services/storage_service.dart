import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';

class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;

  Future<String> uploadProductImage(File image, String productId) async {
    final ref = _storage.ref().child('products').child(productId).child('image.jpg');
    final uploadTask = ref.putFile(image);
    final snapshot = await uploadTask;
    return await snapshot.ref.getDownloadURL();
  }

  Future<String> uploadProfileImage(File image, String uid) async {
    final ref = _storage.ref().child('profiles').child(uid).child('profile.jpg');
    final uploadTask = ref.putFile(image);
    final snapshot = await uploadTask;
    return await snapshot.ref.getDownloadURL();
  }

  Future<String> uploadProfileImageWithProgress(
    File image,
    String uid, {
    void Function(double)? onProgress,
  }) async {
    final ref = _storage.ref().child('profiles').child(uid).child('profile.jpg');
    final uploadTask = ref.putFile(image);

    if (onProgress != null) {
      uploadTask.snapshotEvents.listen((snapshot) {
        final progress = snapshot.bytesTransferred / snapshot.totalBytes;
        onProgress(progress);
      });
    }

    final snapshot = await uploadTask;
    return await snapshot.ref.getDownloadURL();
  }

  Future<void> deleteProductImage(String productId) async {
    try {
      final ref = _storage.ref().child('products').child(productId);
      await ref.delete();
    } catch (_) {}
  }

  Future<void> deleteProfileImage(String uid) async {
    try {
      final ref = _storage.ref().child('profiles').child(uid).child('profile.jpg');
      await ref.delete();
    } catch (_) {}
  }
}
