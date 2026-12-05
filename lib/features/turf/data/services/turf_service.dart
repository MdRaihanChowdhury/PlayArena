import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../domain/entities/turf.dart';

class TurfService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _turfCollection =>
      _firestore.collection('turfs');

  // Convert Firestore document into Turf entity.
  Turf _turfFromDocument(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    return Turf.fromMap(doc.data(), doc.id);
  }

  // Create a new turf listing.
  // Every newly submitted turf requires admin approval.
  Future<String> createTurf({
    required String name,
    required String address,
    required String city,
    required String description,
    required List<String> sports,
    required List<String> amenities,
    required int pricePerHour,
    required String openingTime,
    required String closingTime,
    List<String> images = const [],
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Please login first.');
    }

    if (name.trim().isEmpty || address.trim().isEmpty || city.trim().isEmpty) {
      throw Exception('Please provide all required turf details.');
    }

    if (pricePerHour <= 0) {
      throw Exception('Price must be greater than zero.');
    }

    if (sports.isEmpty) {
      throw Exception('Select at least one sport.');
    }

    final userDocument = await _firestore
        .collection('users')
        .doc(user.uid)
        .get();

    if (!userDocument.exists || userDocument.data()?['role'] != 'turf_owner') {
      throw Exception('Only registered turf owners can add turfs.');
    }

    final document = await _turfCollection.add({
      'ownerId': user.uid,
      'name': name.trim(),
      'address': address.trim(),
      'city': city.trim(),
      'description': description.trim(),
      'sports': sports,
      'amenities': amenities,
      'images': images,
      'pricePerHour': pricePerHour,
      'openingTime': openingTime,
      'closingTime': closingTime,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });

    return document.id;
  }

  // Get all approved turfs for players.
  Stream<List<Turf>> getApprovedTurfs() {
    return _turfCollection
        .where('status', isEqualTo: 'approved')
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map(_turfFromDocument).toList();
        });
  }

  // Get all turfs submitted by the logged-in owner.
  Stream<List<Turf>> getOwnerTurfs() {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Please login first.');
    }

    return _turfCollection
        .where('ownerId', isEqualTo: user.uid)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map(_turfFromDocument).toList();
        });
  }

  // ADMIN: Get all turfs, regardless of status.
  Stream<List<Turf>> getAllTurfs() {
    return _turfCollection.snapshots().map((snapshot) {
      return snapshot.docs.map(_turfFromDocument).toList();
    });
  }

  // ADMIN: Get a specific turf.
  Future<Turf?> getTurfById(String turfId) async {
    final document = await _turfCollection.doc(turfId).get();

    if (!document.exists || document.data() == null) {
      return null;
    }

    return Turf.fromMap(document.data()!, document.id);
  }

  // ADMIN: Approve or reject a pending turf.
  Future<void> updateTurfStatus({
    required String turfId,
    required String status,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Please login first.');
    }

    if (status != 'approved' && status != 'rejected') {
      throw Exception('Invalid turf status.');
    }

    // Verify admin role before attempting the update.
    final userDocument = await _firestore
        .collection('users')
        .doc(user.uid)
        .get();

    if (!userDocument.exists || userDocument.data()?['role'] != 'admin') {
      throw Exception('Only administrators can review turfs.');
    }

    final turfDocument = await _turfCollection.doc(turfId).get();

    if (!turfDocument.exists) {
      throw Exception('Turf not found.');
    }

    if (turfDocument.data()?['status'] != 'pending') {
      throw Exception('This turf has already been reviewed.');
    }

    await _turfCollection.doc(turfId).update({
      'status': status,
      'reviewedAt': FieldValue.serverTimestamp(),
      'reviewedBy': user.uid,
    });
  }
}
