import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';
import '../services/fcm_service.dart';
import '../services/storage_service.dart';

class SignupResult {
  final bool authSuccess;
  final bool firestoreSuccess;
  final String? errorMessage;

  SignupResult({
    required this.authSuccess,
    required this.firestoreSuccess,
    this.errorMessage,
  });
}

class GoogleSignInResult {
  final bool success;
  final bool needsRoleSelection;
  final String? errorMessage;

  GoogleSignInResult({
    required this.success,
    this.needsRoleSelection = false,
    this.errorMessage,
  });
}

class AuthProvider extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? _user;
  bool _isLoading = false;
  String? _errorMessage;
  UserRole _selectedRole = UserRole.buyer;
  UserRole _currentRole = UserRole.buyer;
  bool _isGuest = false;

  User? get user => _user;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isLoggedIn => _user != null;
  UserRole get selectedRole => _selectedRole;
  UserRole get currentRole => _currentRole;
  bool get isGuest => _isGuest;

  AuthProvider() {
    debugPrint('AuthProvider initialized');
    _auth.authStateChanges().listen((User? user) {
      debugPrint('Auth state changed: ${user?.uid ?? 'null'}');
      _user = user;
      notifyListeners();
    });
  }

  void setSelectedRole(UserRole role) {
    _selectedRole = role;
    notifyListeners();
  }

  void setGuestMode(bool value) {
    _isGuest = value;
    notifyListeners();
  }

  void clearGuestMode() {
    _isGuest = false;
    notifyListeners();
  }

  Future<UserRole> fetchUserRole(String uid) async {
    try {
      final userDoc = await _firestore.collection('users').doc(uid).get();
      if (userDoc.exists) {
        final roleString = userDoc.data()?['role'] as String?;
        _currentRole = roleString == 'seller' ? UserRole.seller : UserRole.buyer;
      } else {
        _currentRole = UserRole.buyer;
      }
      notifyListeners();
      return _currentRole;
    } catch (e) {
      debugPrint('Error fetching user role: $e');
      _currentRole = UserRole.buyer;
      return _currentRole;
    }
  }

  Future<void> subscribeSellerToNotifications(String sellerId) async {
    if (_currentRole == UserRole.seller) {
      await FCMService.subscribeSellerTopic(sellerId);
    }
  }

  Future<void> _subscribeToRoleTopic(String uid, UserRole role) async {
    if (role == UserRole.seller) {
      await FCMService.subscribeSellerTopic(uid);
    } else {
      await FCMService.subscribeBuyerTopic(uid);
    }
  }

  Future<bool> userExistsInFirestore(String uid) async {
    try {
      final userDoc = await _firestore.collection('users').doc(uid).get();
      return userDoc.exists;
    } catch (e) {
      debugPrint('Error checking user existence: $e');
      return false;
    }
  }

  Future<void> saveUserToFirestore(User firebaseUser, UserRole role, {String? name, String? phone, String? shopName, String? location}) async {
    final userDoc = _firestore.collection('users').doc(firebaseUser.uid);
    final docSnapshot = await userDoc.get();

    Map<String, dynamic> userData = {
      'uid': firebaseUser.uid,
      'email': firebaseUser.email ?? '',
      'role': role == UserRole.seller ? 'seller' : 'buyer',
      'createdAt': Timestamp.now(),
    };

    if (name != null) userData['name'] = name;
    if (phone != null) userData['phone'] = phone;
    if (shopName != null) userData['shopName'] = shopName;
    if (location != null) userData['location'] = location;

    if (!docSnapshot.exists) {
      await userDoc.set(userData);
    } else {
      await userDoc.update(userData);
    }
  }

  Future<void> signup(String email, String password) async {
    _setLoading(true);
    _clearError();
    try {
      await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      if (_user != null) {
        await saveUserToFirestore(_user!, _selectedRole);
      }
    } on FirebaseAuthException catch (e) {
      _setError(_getErrorMessage(e.code));
    } catch (e) {
      _setError('An unexpected error occurred');
    }
    _setLoading(false);
  }

  Future<SignupResult> signupWithDetails(
    String email,
    String password, {
    String? name,
    String? phone,
    String? shopName,
    String? location,
  }) async {
    _setLoading(true);
    _clearError();
    bool authSuccess = false;
    bool firestoreSuccess = false;

    try {
      debugPrint('Starting signup for email: $email');
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final newUser = credential.user;
      debugPrint('Firebase user created: ${newUser?.uid}');
      authSuccess = newUser != null;
      
      if (newUser != null) {
        try {
          await saveUserToFirestore(
            newUser,
            _selectedRole,
            name: name,
            phone: phone,
            shopName: shopName,
            location: location,
          );

          await _subscribeToRoleTopic(newUser.uid, _selectedRole);

          firestoreSuccess = true;
          debugPrint('Signup completed successfully');
        } catch (e) {
          debugPrint('Firestore save failed but auth succeeded: $e');
          firestoreSuccess = false;
        }
      }
    } on FirebaseAuthException catch (e) {
      debugPrint('FirebaseAuthException: ${e.code} - ${e.message}');
      _setError(_getErrorMessage(e.code));
      _setLoading(false);
      return SignupResult(
        authSuccess: false,
        firestoreSuccess: false,
        errorMessage: _getErrorMessage(e.code),
      );
    } catch (e, stackTrace) {
      debugPrint('Signup error: $e');
      debugPrint('Stack trace: $stackTrace');
      _setError('An unexpected error occurred: $e');
      _setLoading(false);
      return SignupResult(
        authSuccess: authSuccess,
        firestoreSuccess: firestoreSuccess,
        errorMessage: 'An unexpected error occurred',
      );
    }
    _setLoading(false);
    return SignupResult(
      authSuccess: authSuccess,
      firestoreSuccess: firestoreSuccess,
    );
  }

Future<bool> login(String email, String password) async {
    _setLoading(true);
    _clearError();
    bool loginSuccess = false;
    try {
      debugPrint('Starting login for email: $email');
      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      debugPrint('Login successful');
      loginSuccess = credential.user != null;
      
      if (credential.user != null) {
        await fetchUserRole(credential.user!.uid);
        await _subscribeToRoleTopic(credential.user!.uid, _currentRole);
      }
    } on FirebaseAuthException catch (e) {
      debugPrint('FirebaseAuthException: ${e.code} - ${e.message}');
      _setError(_getErrorMessage(e.code));
    } catch (e, stackTrace) {
      debugPrint('Login error: $e');
      debugPrint('Stack trace: $stackTrace');
      _setError('An unexpected error occurred');
    }
    _setLoading(false);
  return loginSuccess;
  }

Future<GoogleSignInResult> signInWithGoogle() async {
    _setLoading(true);
    _clearError();
    try {
      debugPrint('Starting Google sign in');
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        debugPrint('Google sign in cancelled by user');
        _setLoading(false);
        return GoogleSignInResult(success: false);
      }

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;

      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final result = await _auth.signInWithCredential(credential);
      debugPrint('Google sign in successful: ${result.user?.uid}');
      
      if (result.user != null) {
        final exists = await userExistsInFirestore(result.user!.uid);
        if (exists) {
          await fetchUserRole(result.user!.uid);
          await _subscribeToRoleTopic(result.user!.uid, _currentRole);
          return GoogleSignInResult(success: true);
        } else {
          _setLoading(false);
          return GoogleSignInResult(success: true, needsRoleSelection: true);
        }
      }
      _setLoading(false);
      return GoogleSignInResult(success: false, errorMessage: 'Failed to get user');
    } catch (e, stackTrace) {
      debugPrint('Google sign in error: $e');
      debugPrint('Stack trace: $stackTrace');
      _setError('Failed to sign in with Google: $e');
      _setLoading(false);
      return GoogleSignInResult(success: false, errorMessage: 'Failed to sign in with Google');
    }
  }

  Future<String?> deleteAccount() async {
    _setLoading(true);
    _clearError();

    try {
      final uid = _user?.uid;
      if (uid == null) {
        _setLoading(false);
        return 'User not found';
      }

      final storageService = StorageService();

      // 1. Delete all products by this user
      final productsSnapshot = await _firestore
          .collection('products')
          .where('sellerId', isEqualTo: uid)
          .get();

      for (final doc in productsSnapshot.docs) {
        await storageService.deleteProductImages(doc.id);
        await doc.reference.delete();
      }

      // 2. Delete profile image from storage
      await storageService.deleteProfileImage(uid);

      // 3. Delete conversations and messages
      final conversationsSnapshot = await _firestore
          .collection('conversations')
          .where('participantIds', arrayContains: uid)
          .get();

      for (final doc in conversationsSnapshot.docs) {
        final messagesSnapshot = await _firestore
            .collection('messages')
            .where('conversationId', isEqualTo: doc.id)
            .get();
        for (final msg in messagesSnapshot.docs) {
          await msg.reference.delete();
        }
        await doc.reference.delete();
      }

      // 4. Delete orders
      final buyerOrdersSnapshot = await _firestore
          .collection('orders')
          .where('buyerId', isEqualTo: uid)
          .get();
      for (final doc in buyerOrdersSnapshot.docs) {
        await doc.reference.delete();
      }

      final sellerOrdersSnapshot = await _firestore
          .collection('orders')
          .where('sellerId', isEqualTo: uid)
          .get();
      for (final doc in sellerOrdersSnapshot.docs) {
        await doc.reference.delete();
      }

      // 5. Unsubscribe from FCM topics
      await FCMService.unsubscribeSellerTopic(uid);
      await FCMService.unsubscribeBuyerTopic(uid);

      // 6. Delete user document from Firestore
      await _firestore.collection('users').doc(uid).delete();

      // 7. Delete Firebase Auth user
      if (_auth.currentUser != null) {
        await _auth.currentUser!.delete();
      }

      // 8. Sign out
      await _auth.signOut();
      await _googleSignIn.signOut();

      _user = null;
      _isGuest = false;
      _setLoading(false);
      return null;
    } on FirebaseAuthException catch (e) {
      _setLoading(false);
      if (e.code == 'requires-recent-login') {
        return 'For security, please log out and log back in before deleting your account.';
      }
      return 'Failed to delete account: ${e.message}';
    } catch (e) {
      _setLoading(false);
      return 'Failed to delete account: $e';
    }
  }

  Future<void> logout() async {
    _setLoading(true);
    try {
      final uid = _user?.uid;
      if (uid != null) {
        await FCMService.unsubscribeSellerTopic(uid);
        await FCMService.unsubscribeBuyerTopic(uid);
      }
      await _auth.signOut();
      await _googleSignIn.signOut();
    } catch (e) {
      _setError('Failed to sign out');
    }
    _isGuest = false;
    _setLoading(false);
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void _setError(String message) {
    _errorMessage = message;
    notifyListeners();
  }

  void _clearError() {
    _errorMessage = null;
  }

  String _getErrorMessage(String code) {
    switch (code) {
      case 'weak-password':
        return 'The password provided is too weak.';
      case 'email-already-in-use':
        return 'The account already exists for that email.';
      case 'user-not-found':
        return 'No user found for that email.';
      case 'wrong-password':
        return 'Wrong password provided for that user.';
      case 'invalid-email':
        return 'The email address is invalid.';
      case 'user-disabled':
        return 'This user account has been disabled.';
      case 'too-many-requests':
        return 'Too many requests. Please try again later.';
      default:
        return 'An error occurred. Please try again.';
    }
  }

  Future<void> saveAddress({
    required String streetAddress,
    required String city,
    String? postalCode,
    String? landmark,
  }) async {
    if (_user == null) return;
    
    try {
      await _firestore.collection('users').doc(_user!.uid).update({
        'streetAddress': streetAddress,
        'city': city,
        'postalCode': postalCode ?? '',
        'landmark': landmark ?? '',
      });
      notifyListeners();
    } catch (e) {
      debugPrint('Error saving address: $e');
    }
  }

  Future<Map<String, String?>> getAddress() async {
    if (_user == null) return {};
    
    try {
      final userDoc = await _firestore.collection('users').doc(_user!.uid).get();
      if (userDoc.exists && userDoc.data() != null) {
        final data = userDoc.data()!;
        return {
          'streetAddress': data['streetAddress'],
          'city': data['city'],
          'postalCode': data['postalCode'],
          'landmark': data['landmark'],
        };
      }
    } catch (e) {
      debugPrint('Error getting address: $e');
    }
    return {};
  }
}
