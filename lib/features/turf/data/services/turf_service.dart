import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../domain/entities/turf.dart';

class TurfService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _turfCollection =>
      _firestore.collection('turfs');

  Turf _turfFromDocument(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    return Turf.fromMap(doc.data(), doc.id);
  }

  // Checks whether the current user is an approved turf owner.
  Future<void> ensureOwnerApproved() async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Please login first.');
    }

    final userDocument =
    await _firestore.collection('users').doc(user.uid).get();

    final userData = userDocument.data();

    if (!userDocument.exists || userData?['role'] != 'turf_owner') {
      throw Exception('Only registered turf owners can add turfs.');
    }

    if (userData?['accountStatus'] != 'active') {
      throw Exception(
        'Your owner account is not approved yet. '
            'Please wait for admin approval before submitting a turf.',
      );
    }
  }

  int _timeToMinutes(String value) {
    final parts = value.split(':');

    if (parts.length != 2) {
      throw Exception('Invalid operating time.');
    }

    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);

    if (hour == null ||
        minute == null ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59) {
      throw Exception('Invalid operating time.');
    }

    return hour * 60 + minute;
  }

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
    required String locationUrl,
    List<String> images = const [],
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Please login first.');
    }

    // Verify owner approval before creating a turf.
    await ensureOwnerApproved();

    if (name.trim().isEmpty ||
        address.trim().isEmpty ||
        city.trim().isEmpty) {
      throw Exception('Please provide all required turf details.');
    }

    if (pricePerHour <= 0) {
      throw Exception('Price must be greater than zero.');
    }

    if (sports.isEmpty) {
      throw Exception('Select at least one sport.');
    }

    if (images.isEmpty || images.first.trim().isEmpty) {
      throw Exception('Please upload a turf image.');
    }

    final opening = _timeToMinutes(openingTime);
    final closing = _timeToMinutes(closingTime);

    if (closing <= opening) {
      throw Exception('Closing time must be later than opening time.');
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
      'locationUrl': locationUrl.trim(),
      'pricePerHour': pricePerHour,
      'openingTime': openingTime,
      'closingTime': closingTime,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });

    return document.id;
  }

  Stream<List<Turf>> getApprovedTurfs() {
    return _turfCollection
        .where('status', isEqualTo: 'approved')
        .snapshots()
        .map((snapshot) => snapshot.docs.map(_turfFromDocument).toList());
  }

  Stream<List<Turf>> getOwnerTurfs() {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Please login first.');
    }

    return _turfCollection
        .where('ownerId', isEqualTo: user.uid)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(_turfFromDocument).toList());
  }

  Stream<List<Turf>> getAllTurfs() {
    return _turfCollection.snapshots().map(
          (snapshot) => snapshot.docs.map(_turfFromDocument).toList(),
    );
  }

  Future<Turf?> getTurfById(String turfId) async {
    final document = await _turfCollection.doc(turfId).get();

    if (!document.exists || document.data() == null) {
      return null;
    }

    return Turf.fromMap(document.data()!, document.id);
  }

  Future<void> updateTurfSchedule({
    required String turfId,
    required String openingTime,
    required String closingTime,
    required int slotDurationHours,
    required List<int> closedDays,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Please login first.');
    }

    if (![1, 2].contains(slotDurationHours)) {
      throw Exception('Slot duration must be 1 or 2 hours.');
    }

    if (closedDays.any((day) => day < 1 || day > 7) ||
        closedDays.toSet().length != closedDays.length) {
      throw Exception('Invalid closing days.');
    }

    final opening = _timeToMinutes(openingTime);
    final closing = _timeToMinutes(closingTime);

    if (closing <= opening) {
      throw Exception('Closing time must be later than opening time.');
    }

    if (closing - opening < slotDurationHours * 60) {
      throw Exception(
        'Operating hours are too short for this slot duration.',
      );
    }

    final turfRef = _turfCollection.doc(turfId);

    final bookingsSnapshot = await _firestore
        .collection('bookings')
        .where('ownerId', isEqualTo: user.uid)
        .get();

    final today = DateTime.now();
    final todayKey =
        '${today.year.toString().padLeft(4, '0')}-'
        '${today.month.toString().padLeft(2, '0')}-'
        '${today.day.toString().padLeft(2, '0')}';

    for (final bookingDoc in bookingsSnapshot.docs) {
      final booking = bookingDoc.data();

      if (booking['turfId'] != turfId ||
          !['pending', 'confirmed'].contains(booking['status'])) {
        continue;
      }

      final dateKey = booking['dateKey'] as String? ?? '';

      if (dateKey.compareTo(todayKey) < 0) {
        continue;
      }

      final bookingDate = DateTime.tryParse(dateKey);

      if (bookingDate == null) {
        throw Exception(
          'A booking has an invalid date. Please contact support.',
        );
      }

      if (closedDays.contains(bookingDate.weekday)) {
        throw Exception(
          'Schedule cannot be changed. There is an active booking '
              'on ${_weekdayName(bookingDate.weekday)}.',
        );
      }

      final start = _timeToMinutes(booking['startTime'] as String);
      final end = _timeToMinutes(booking['endTime'] as String);

      final validDuration = end - start == slotDurationHours * 60;
      final insideHours = start >= opening && end <= closing;
      final aligned =
          (start - opening) % (slotDurationHours * 60) == 0;

      if (!validDuration || !insideHours || !aligned) {
        throw Exception(
          'Schedule cannot be changed because it conflicts with an '
              'existing pending or confirmed booking.',
        );
      }
    }

    await _firestore.runTransaction((transaction) async {
      final turfSnapshot = await transaction.get(turfRef);

      if (!turfSnapshot.exists) {
        throw Exception('Turf not found.');
      }

      if (turfSnapshot.data()?['ownerId'] != user.uid) {
        throw Exception('You cannot edit another owner\'s turf.');
      }

      transaction.update(turfRef, {
        'openingTime': openingTime,
        'closingTime': closingTime,
        'slotDurationHours': slotDurationHours,
        'closedDays': closedDays,
      });
    });
  }

  String _weekdayName(int day) {
    const names = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];

    return names[day - 1];
  }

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

    final userDocument =
    await _firestore.collection('users').doc(user.uid).get();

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
