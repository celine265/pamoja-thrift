import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';

class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;

  static const int maxFileSizeBytes = 200 * 1024;
  static const int minQuality = 30;

  Future<File> compressImage(File file) async {
    if (!await file.exists()) {
      throw Exception('Image file not found: ${file.path}');
    }

    final originalSize = await file.length();
    print('Original image size: ${(originalSize / 1024).toStringAsFixed(2)} KB');

    if (originalSize <= maxFileSizeBytes) {
      print('Image already <= 200KB, using original');
      return file;
    }

    int quality = 70;
    File? result = file;
    File? bestCompressed;

    while (quality >= minQuality) {
      try {
        final compressed = await FlutterImageCompress.compressWithFile(
          result.absolute.path,
          quality: quality,
          format: CompressFormat.jpeg,
        );

        if (compressed != null && compressed.isNotEmpty) {
          final tempPath = '${result.path}_compressed_${DateTime.now().millisecondsSinceEpoch}.jpg';
          final compressedFile = await File(tempPath).writeAsBytes(compressed);
          final compressedSize = await compressedFile.length();

          print('Compressed at quality $quality: ${(compressedSize / 1024).toStringAsFixed(2)} KB');

          if (compressedSize <= maxFileSizeBytes) {
            if (compressedSize < originalSize) {
              print('Using compressed version (smaller than original)');
              if (bestCompressed != null) {
                try { await bestCompressed.delete(); } catch (_) {}
              }
              return compressedFile;
            } else {
              await compressedFile.delete();
              print('Compressed is larger than original');
            }
          } else {
            if (bestCompressed == null || compressedSize < (await bestCompressed.length())) {
              if (bestCompressed != null) {
                try { await bestCompressed.delete(); } catch (_) {}
              }
              bestCompressed = compressedFile;
            }
          }
          quality -= 10;
        } else {
          quality -= 10;
        }
      } catch (e) {
        quality -= 10;
      }
    }

    if (bestCompressed != null) {
      final bestSize = await bestCompressed.length();
      print('Using best compressed version: ${(bestSize / 1024).toStringAsFixed(2)} KB');
      return bestCompressed;
    }

    print('Could not compress to <= 200KB, using original');
    return result;
  }

  Future<String> uploadProductImage(File image, String productId) async {
    final compressed = await compressImage(image);
    final ref = _storage.ref().child('products').child(productId).child('image.jpg');
    final uploadTask = ref.putFile(compressed);
    final snapshot = await uploadTask;
    return await snapshot.ref.getDownloadURL();
  }

  Future<List<String>> uploadProductImages(List<File> images, String productId) async {
    final uploadTasks = <Future<String>>[];
    
    for (int i = 0; i < images.length; i++) {
      final compressed = await compressImage(images[i]);
      final ref = _storage.ref().child('products').child(productId).child('image_$i.jpg');
      uploadTasks.add(ref.putFile(compressed).then((snapshot) async {
        return await snapshot.ref.getDownloadURL();
      }));
    }
    
    return await Future.wait(uploadTasks);
  }

  Future<String> uploadProfileImage(File image, String uid) async {
    final compressed = await compressImage(image);
    final ref = _storage.ref().child('profiles').child(uid).child('profile.jpg');
    final uploadTask = ref.putFile(compressed);
    final snapshot = await uploadTask;
    return await snapshot.ref.getDownloadURL();
  }

  Future<String> uploadProfileImageWithProgress(
    File image,
    String uid, {
    void Function(double)? onProgress,
  }) async {
    final compressed = await compressImage(image);
    final ref = _storage.ref().child('profiles').child(uid).child('profile.jpg');
    final uploadTask = ref.putFile(compressed);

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

  Future<void> deleteProductImages(String productId, {int count = 5}) async {
    try {
      final productRef = _storage.ref().child('products').child(productId);
      
      for (int i = 0; i < count; i++) {
        try {
          await productRef.child('image_$i.jpg').delete();
        } catch (_) {}
      }
      
      try {
        await productRef.child('image.jpg').delete();
      } catch (_) {}
    } catch (_) {}
  }

  Future<void> deleteProfileImage(String uid) async {
    try {
      final ref = _storage.ref().child('profiles').child(uid).child('profile.jpg');
      await ref.delete();
    } catch (_) {}
  }
}
