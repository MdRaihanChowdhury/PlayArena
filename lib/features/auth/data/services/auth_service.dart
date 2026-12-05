import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<void> register({
    required String name,
    required String email,
    required String password,
    required String role,
  }) async {
    if (role != 'player' && role != 'turf_owner') {
      throw Exception('Invalid account role.');
    }

    UserCredential credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final user = credential.user;

    if (user == null) {
      throw Exception('Account creation failed.');
    }

    try {
      await user.updateDisplayName(name.trim());

      await _firestore.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'name': name.trim(),
        'email': email.trim(),
        'role': role,
        'accountStatus': role == 'turf_owner' ? 'pending' : 'active',
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (error) {
      await user.delete();
      rethrow;
    }
  }

  Future<String> login({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final user = credential.user;

    if (user == null) {
      throw Exception('Login failed.');
    }

    final document = await _firestore.collection('users').doc(user.uid).get();

    if (!document.exists) {
      await _auth.signOut();
      throw Exception('User profile not found. Please contact support.');
    }

    final data = document.data()!;
    final role = data['role'] as String?;

    if (role != 'player' && role != 'turf_owner' && role != 'admin') {
      await _auth.signOut();
      throw Exception('Invalid user role.');
    }

    return role!;
  }

  Future<void> logout() async {
    await _auth.signOut();
  }

  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }
}
