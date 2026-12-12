import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class BookingService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _bookings =>
      _firestore.collection('bookings');

  CollectionReference<Map<String, dynamic>> get _slotLocks =>
      _firestore.collection('slotLocks');

  CollectionReference<Map<String, dynamic>> get _matches =>
      _firestore.collection('matches');

  CollectionReference<Map<String, dynamic>> get _roomCodes =>
      _firestore.collection('roomCodes');

  CollectionReference<Map<String, dynamic>> _userNotifications(
      String userId,
      ) =>
      _firestore.collection('users').doc(userId).collection('notifications');

  String _dateKey(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  String _slotKey(String turfId, String dateKey, String startTime) {
    return '${turfId}_${dateKey}_${startTime.replaceAll(':', '-')}';
  }

  int _timeToMinutes(String value) {
    final parts = value.split(':');

    if (parts.length != 2) {
      throw Exception('Invalid turf operating hours.');
    }

    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);

    if (hour == null ||
        minute == null ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59) {
      throw Exception('Invalid turf operating hours.');
    }

    return hour * 60 + minute;
  }

  String _formatTime(int minutes) {
    final hour = (minutes ~/ 60).toString().padLeft(2, '0');
    final minute = (minutes % 60).toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  List<Map<String, String>> generateSlots({
    required String openingTime,
    required String closingTime,
    int slotDurationHours = 1,
  }) {
    if (![1, 2].contains(slotDurationHours)) {
      return [];
    }

    final opening = _timeToMinutes(openingTime);
    final closing = _timeToMinutes(closingTime);
    final duration = slotDurationHours * 60;

    if (closing <= opening) {
      return [];
    }

    final slots = <Map<String, String>>[];

    for (var start = opening; start + duration <= closing; start += duration) {
      slots.add({
        'startTime': _formatTime(start),
        'endTime': _formatTime(start + duration),
      });
    }

    return slots;
  }

  List<String> _getHourlySlotKeys({
    required String turfId,
    required String dateKey,
    required String startTime,
    required int durationHours,
  }) {
    final start = _timeToMinutes(startTime);

    return List.generate(
      durationHours,
          (index) => _slotKey(
        turfId,
        dateKey,
        _formatTime(start + index * 60),
      ),
    );
  }

  List<String> _bookingSlotKeys(Map<String, dynamic> booking) {
    final savedKeys = booking['slotKeys'];

    if (savedKeys is List) {
      return savedKeys.whereType<String>().toList();
    }

    final legacyKey = booking['slotKey'];
    if (legacyKey is String && legacyKey.isNotEmpty) {
      return [legacyKey];
    }

    return [];
  }

  Map<String, dynamic> _notificationData({
    required String title,
    required String message,
    required String bookingId,
  }) {
    return {
      'type': 'booking',
      'title': title,
      'message': message,
      'bookingId': bookingId,
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  Stream<List<Map<String, dynamic>>> watchAvailableLocks({
    required String turfId,
    required DateTime date,
  }) {
    final key = _dateKey(date);

    return _slotLocks
        .where('turfId', isEqualTo: turfId)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
          .map((doc) => doc.data())
          .where((data) => data['dateKey'] == key)
          .toList(),
    );
  }

  Stream<List<Map<String, dynamic>>> watchPlayerBookings() {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Please login first.');
    }

    return _bookings
        .where('playerId', isEqualTo: user.uid)
        .snapshots()
        .map((snapshot) {
      final items = snapshot.docs.map((doc) {
        return <String, dynamic>{...doc.data(), 'id': doc.id};
      }).toList();

      items.sort((a, b) {
        final aDate = a['createdAt'];
        final bDate = b['createdAt'];

        final aTime = aDate is Timestamp
            ? aDate.toDate()
            : DateTime.fromMillisecondsSinceEpoch(0);

        final bTime = bDate is Timestamp
            ? bDate.toDate()
            : DateTime.fromMillisecondsSinceEpoch(0);

        return bTime.compareTo(aTime);
      });

      return items;
    });
  }

  Stream<List<Map<String, dynamic>>> watchOwnerBookings() {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Please login first.');
    }

    return _bookings
        .where('ownerId', isEqualTo: user.uid)
        .snapshots()
        .map((snapshot) {
      final items = snapshot.docs.map((doc) {
        return <String, dynamic>{...doc.data(), 'id': doc.id};
      }).toList();

      items.sort((a, b) {
        final aDate = a['createdAt'];
        final bDate = b['createdAt'];

        final aTime = aDate is Timestamp
            ? aDate.toDate()
            : DateTime.fromMillisecondsSinceEpoch(0);

        final bTime = bDate is Timestamp
            ? bDate.toDate()
            : DateTime.fromMillisecondsSinceEpoch(0);

        return bTime.compareTo(aTime);
      });

      return items;
    });
  }

  Future<String> createBooking({
    required String turfId,
    required DateTime date,
    required String startTime,
    required String endTime,
    required int price,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Please login first.');
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final selectedDate = DateTime(date.year, date.month, date.day);

    if (selectedDate.isBefore(today)) {
      throw Exception('Please select today or a future date.');
    }

    final turfRef = _firestore.collection('turfs').doc(turfId);
    final userRef = _firestore.collection('users').doc(user.uid);
    final bookingRef = _bookings.doc();

    final dateKey = _dateKey(date);

    await _firestore.runTransaction((transaction) async {
      final turfSnapshot = await transaction.get(turfRef);
      final userSnapshot = await transaction.get(userRef);

      if (!turfSnapshot.exists) {
        throw Exception('Turf not found.');
      }

      if (!userSnapshot.exists) {
        throw Exception('User profile not found.');
      }

      final turf = turfSnapshot.data()!;
      final userData = userSnapshot.data()!;

      if (turf['status'] != 'approved') {
        throw Exception('This turf is not available for booking.');
      }

      if (userData['role'] != 'player') {
        throw Exception('Only players can book a turf.');
      }

      final durationHours =
          (turf['slotDurationHours'] as num?)?.toInt() ?? 1;

      final closedDays = (turf['closedDays'] as List<dynamic>? ?? [])
          .map((day) => (day as num).toInt())
          .toList();

      if (closedDays.contains(selectedDate.weekday)) {
        throw Exception('This turf is closed on the selected day.');
      }

      final expectedSlots = generateSlots(
        openingTime: turf['openingTime'] as String? ?? '',
        closingTime: turf['closingTime'] as String? ?? '',
        slotDurationHours: durationHours,
      );

      final validSlot = expectedSlots.any(
            (slot) =>
        slot['startTime'] == startTime && slot['endTime'] == endTime,
      );

      if (!validSlot) {
        throw Exception('Selected time slot is invalid.');
      }

      final expectedPrice =
          ((turf['pricePerHour'] as num?)?.toInt() ?? 0) * durationHours;

      if (expectedPrice <= 0 || price != expectedPrice) {
        throw Exception(
          'Booking price is incorrect. Please refresh and try again.',
        );
      }

      final slotKeys = _getHourlySlotKeys(
        turfId: turfId,
        dateKey: dateKey,
        startTime: startTime,
        durationHours: durationHours,
      );

      final lockRefs = slotKeys.map((key) => _slotLocks.doc(key)).toList();

      final lockSnapshots = <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final lockRef in lockRefs) {
        lockSnapshots.add(await transaction.get(lockRef));
      }

      if (lockSnapshots.any((snapshot) => snapshot.exists)) {
        throw Exception(
          'Sorry! This time slot overlaps with an existing booking.',
        );
      }

      final ownerId = turf['ownerId'] as String? ?? '';
      final turfName = turf['name'] as String? ?? 'Turf';
      final playerName =
          userData['name'] as String? ?? user.displayName ?? 'Player';

      if (ownerId.isEmpty) {
        throw Exception('Turf owner information is missing.');
      }

      final ownerNotificationRef =
      _userNotifications(ownerId).doc();

      transaction.set(bookingRef, {
        'turfId': turfId,
        'turfName': turfName,
        'ownerId': ownerId,
        'playerId': user.uid,
        'playerName': playerName,
        'dateKey': dateKey,
        'startTime': startTime,
        'endTime': endTime,
        'price': expectedPrice,
        'status': 'pending',
        'slotKey': slotKeys.first,
        'slotKeys': slotKeys,
        'slotDurationHours': durationHours,
        'createdAt': FieldValue.serverTimestamp(),
      });

      for (var index = 0; index < lockRefs.length; index++) {
        final segmentStart = _timeToMinutes(startTime) + index * 60;

        transaction.set(lockRefs[index], {
          'bookingId': bookingRef.id,
          'turfId': turfId,
          'ownerId': ownerId,
          'playerId': user.uid,
          'dateKey': dateKey,
          'startTime': _formatTime(segmentStart),
          'endTime': _formatTime(segmentStart + 60),
          'status': 'pending',
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      transaction.set(
        ownerNotificationRef,
        _notificationData(
          title: 'New Booking Request',
          message: '$playerName booked $turfName.',
          bookingId: bookingRef.id,
        ),
      );
    });

    return bookingRef.id;
  }

  Future<void> cancelBooking(String bookingId) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Please login first.');
    }

    final bookingRef = _bookings.doc(bookingId);
    final matchRef = _matches.doc(bookingId);

    await _firestore.runTransaction((transaction) async {
      final bookingSnapshot = await transaction.get(bookingRef);
      final matchSnapshot = await transaction.get(matchRef);

      if (!bookingSnapshot.exists) {
        throw Exception('Booking not found.');
      }

      final data = bookingSnapshot.data()!;

      if (data['playerId'] != user.uid) {
        throw Exception('You cannot cancel this booking.');
      }

      if (!['pending', 'confirmed'].contains(data['status'])) {
        throw Exception('This booking cannot be cancelled.');
      }

      final slotKeys = _bookingSlotKeys(data);
      final lockRefs = slotKeys.map((key) => _slotLocks.doc(key)).toList();
      final lockSnapshots = <DocumentSnapshot<Map<String, dynamic>>>[];

      for (final ref in lockRefs) {
        lockSnapshots.add(await transaction.get(ref));
      }

      DocumentReference<Map<String, dynamic>>? roomCodeRef;
      DocumentSnapshot<Map<String, dynamic>>? roomCodeSnapshot;

      if (matchSnapshot.exists) {
        final matchData = matchSnapshot.data()!;

        if (matchData['bookingId'] == bookingId &&
            matchData['creatorId'] == user.uid &&
            matchData['visibility'] == 'private') {
          final roomCode = matchData['roomCode'];

          if (roomCode is String && roomCode.isNotEmpty) {
            roomCodeRef = _roomCodes.doc(roomCode);
            roomCodeSnapshot = await transaction.get(roomCodeRef);
          }
        }
      }

      final ownerId = data['ownerId'] as String? ?? '';
      if (ownerId.isEmpty) {
        throw Exception('Booking owner information is missing.');
      }

      final ownerNotificationRef =
      _userNotifications(ownerId).doc();

      final playerName = data['playerName'] as String? ?? 'Player';
      final turfName = data['turfName'] as String? ?? 'Turf';

      transaction.update(bookingRef, {
        'status': 'cancelled',
        'updatedAt': FieldValue.serverTimestamp(),
      });

      for (var index = 0; index < lockRefs.length; index++) {
        if (lockSnapshots[index].exists) {
          transaction.delete(lockRefs[index]);
        }
      }

      if (matchSnapshot.exists) {
        final matchData = matchSnapshot.data()!;

        if (matchData['bookingId'] == bookingId &&
            matchData['creatorId'] == user.uid &&
            matchData['status'] != 'closed') {
          transaction.update(matchRef, {
            'status': 'closed',
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      }

      if (roomCodeRef != null && roomCodeSnapshot?.exists == true) {
        transaction.delete(roomCodeRef);
      }

      transaction.set(
        ownerNotificationRef,
        _notificationData(
          title: 'Booking Cancelled',
          message: '$playerName cancelled the booking at $turfName.',
          bookingId: bookingId,
        ),
      );
    });
  }

  Future<void> updateBookingStatus({
    required String bookingId,
    required String status,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Please login first.');
    }

    if (!['confirmed', 'rejected'].contains(status)) {
      throw Exception('Invalid booking status.');
    }

    final bookingRef = _bookings.doc(bookingId);
    final matchRef = _matches.doc(bookingId);

    await _firestore.runTransaction((transaction) async {
      final bookingSnapshot = await transaction.get(bookingRef);

      if (!bookingSnapshot.exists) {
        throw Exception('Booking not found.');
      }

      final data = bookingSnapshot.data()!;

      if (data['ownerId'] != user.uid) {
        throw Exception('You cannot manage this booking.');
      }

      final currentStatus = data['status'];

      if (status == 'confirmed' && currentStatus != 'pending') {
        throw Exception('Only pending bookings can be confirmed.');
      }

      if (status == 'rejected' &&
          !['pending', 'confirmed'].contains(currentStatus)) {
        throw Exception('This booking cannot be rejected.');
      }

      final slotKeys = _bookingSlotKeys(data);
      final lockRefs = slotKeys.map((key) => _slotLocks.doc(key)).toList();
      final lockSnapshots = <DocumentSnapshot<Map<String, dynamic>>>[];

      for (final ref in lockRefs) {
        lockSnapshots.add(await transaction.get(ref));
      }

      DocumentSnapshot<Map<String, dynamic>>? matchSnapshot;
      DocumentReference<Map<String, dynamic>>? roomCodeRef;
      DocumentSnapshot<Map<String, dynamic>>? roomCodeSnapshot;

      if (status == 'rejected') {
        matchSnapshot = await transaction.get(matchRef);

        if (matchSnapshot.exists) {
          final matchData = matchSnapshot.data()!;

          if (matchData['bookingId'] == bookingId &&
              matchData['ownerId'] == user.uid &&
              matchData['visibility'] == 'private') {
            final roomCode = matchData['roomCode'];

            if (roomCode is String && roomCode.isNotEmpty) {
              roomCodeRef = _roomCodes.doc(roomCode);
              roomCodeSnapshot = await transaction.get(roomCodeRef);
            }
          }
        }
      }

      final playerId = data['playerId'] as String? ?? '';
      if (playerId.isEmpty) {
        throw Exception('Booking player information is missing.');
      }

      final playerNotificationRef =
      _userNotifications(playerId).doc();

      final turfName = data['turfName'] as String? ?? 'Turf';

      transaction.update(bookingRef, {
        'status': status,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (status == 'rejected') {
        for (var index = 0; index < lockRefs.length; index++) {
          if (lockSnapshots[index].exists) {
            transaction.delete(lockRefs[index]);
          }
        }
      }

      if (status == 'rejected' &&
          matchSnapshot != null &&
          matchSnapshot.exists) {
        final matchData = matchSnapshot.data()!;

        if (matchData['bookingId'] == bookingId &&
            matchData['ownerId'] == user.uid &&
            matchData['status'] != 'closed') {
          transaction.update(matchRef, {
            'status': 'closed',
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      }

      if (status == 'rejected' &&
          roomCodeRef != null &&
          roomCodeSnapshot?.exists == true) {
        transaction.delete(roomCodeRef);
      }

      transaction.set(
        playerNotificationRef,
        _notificationData(
          title: status == 'confirmed'
              ? 'Booking Confirmed'
              : 'Booking Rejected',
          message: status == 'confirmed'
              ? 'Your booking at $turfName has been confirmed.'
              : 'Your booking at $turfName was rejected.',
          bookingId: bookingId,
        ),
      );
    });
  }
}
