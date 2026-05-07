import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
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

  Future<String> uploadProfileImageWithProgress(File image, String uid, {void Function(double)? onProgress}) async {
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

  Future<void> deleteProductImages(String productId) async {
    try {
      final ref = _storage.ref().child('products').child(productId);
      final list = await ref.listAll();
      for (final item in list.items) {
        await item.delete();
      }
    } catch (_) {}
  }

  Future<String> uploadProductImageWithThumbnail(File image, String productId, int index) async {
    print('=========== STORAGE DEBUG ===========');
    print('USER: ${FirebaseAuth.instance.currentUser}');
    print('UID: ${FirebaseAuth.instance.currentUser?.uid}');
    print('EMAIL: ${FirebaseAuth.instance.currentUser?.email}');
    print('BUCKET: ${_storage.bucket}');
    print('PRODUCT ID: $productId');
    print('IMAGE PATH: ${image.path}');
    print('====================================');

    final ref = _storage.ref().child('products').child(productId).child('image_$index.jpg');

    print('REF PATH: ${ref.fullPath}');

    final uploadTask = ref.putFile(image);

    final snapshot = await uploadTask;

    final url = await snapshot.ref.getDownloadURL();

    print('UPLOAD SUCCESS: $url');

    return url;
  }

  Future<List<Map<String, String>>> uploadProductImagesWithThumbnailsDetailed(
    List<File> images,
    String productId,
  ) async {
    final results = <Map<String, String>>[];

    for (var i = 0; i < images.length; i++) {
      final mainUrl = await uploadProductImageWithThumbnail(images[i], productId, i);
      results.add({'main': mainUrl, 'thumbnail': mainUrl});
    }

    return results;
  }

  Future<void> deleteProfileImage(String uid) async {
    try {
      final ref = _storage.ref().child('profiles').child(uid).child('profile.jpg');
      await ref.delete();
    } catch (_) {}
  }
}
