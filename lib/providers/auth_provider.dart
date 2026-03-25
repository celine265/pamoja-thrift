import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';

class AuthProvider extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? _user;
  bool _isLoading = false;
  String? _errorMessage;
  UserRole _selectedRole = UserRole.buyer;

  User? get user => _user;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isLoggedIn => _user != null;
  UserRole get selectedRole => _selectedRole;

  AuthProvider() {
    _auth.authStateChanges().listen((User? user) {
      _user = user;
      notifyListeners();
    });
  }

  void setSelectedRole(UserRole role) {
    _selectedRole = role;
    notifyListeners();
  }

  Future<void> _saveUserToFirestore(User firebaseUser, UserRole role, {String? name, String? phone, String? shopName, String? location}) async {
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

  Future<void> _updateUserRoleInFirestore(UserRole role) async {
    if (_user == null) return;
    await _firestore.collection('users').doc(_user!.uid).update({
      'role': role == UserRole.seller ? 'seller' : 'buyer',
    });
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
        await _saveUserToFirestore(_user!, _selectedRole);
      }
    } on FirebaseAuthException catch (e) {
      _setError(_getErrorMessage(e.code));
    } catch (e) {
      _setError('An unexpected error occurred');
    }
    _setLoading(false);
  }

  Future<void> signupWithDetails(
    String email,
    String password, {
    String? name,
    String? phone,
    String? shopName,
    String? location,
  }) async {
    _setLoading(true);
    _clearError();
    try {
      await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      if (_user != null) {
        await _saveUserToFirestore(
          _user!,
          _selectedRole,
          name: name,
          phone: phone,
          shopName: shopName,
          location: location,
        );

        if (_selectedRole == UserRole.seller && shopName != null) {
          final sellerProfile = {
            'name': name ?? '',
            'email': email,
            'phone': phone ?? '',
            'shopName': shopName,
            'location': location ?? '',
            'createdAt': Timestamp.now(),
          };
          await _firestore.collection('sellers').doc(_user!.uid).set(sellerProfile);
        }
      }
    } on FirebaseAuthException catch (e) {
      _setError(_getErrorMessage(e.code));
    } catch (e) {
      _setError('An unexpected error occurred');
    }
    _setLoading(false);
  }

  Future<void> login(String email, String password) async {
    _setLoading(true);
    _clearError();
    try {
      await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      _setError(_getErrorMessage(e.code));
    } catch (e) {
      _setError('An unexpected error occurred');
    }
    _setLoading(false);
  }

  Future<void> signInWithGoogle() async {
    _setLoading(true);
    _clearError();
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        _setLoading(false);
        return;
      }

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;

      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      await _auth.signInWithCredential(credential);
      if (_user != null) {
        await _saveUserToFirestore(_user!, _selectedRole);
      }
    } catch (e) {
      _setError('Failed to sign in with Google');
    }
    _setLoading(false);
  }

  Future<void> logout() async {
    _setLoading(true);
    try {
      await _auth.signOut();
      await _googleSignIn.signOut();
    } catch (e) {
      _setError('Failed to sign out');
    }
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
}
