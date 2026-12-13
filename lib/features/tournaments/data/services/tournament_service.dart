import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class TournamentService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _tournaments =>
      _firestore.collection('tournaments');

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection('users');

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Please login first.');
    return user.uid;
  }

  bool _isExpired(dynamic value) {
    if (value is! Timestamp) return false;

    final date = value.toDate();
    final now = DateTime.now();

    final tournamentEnd = DateTime(
      date.year,
      date.month,
      date.day,
      23,
      59,
      59,
    );

    return now.isAfter(tournamentEnd);
  }

  String _displayStatus(Map<String, dynamic> tournament) {
    if (_isExpired(tournament['date'])) {
      return 'archived';
    }

    return tournament['status']?.toString() ?? 'upcoming';
  }

  Stream<List<Map<String, dynamic>>> watchTournaments() {
    return _tournaments.snapshots().map((snapshot) {
      final items = snapshot.docs.map((doc) {
        final tournament = <String, dynamic>{
          ...doc.data(),
          'id': doc.id,
        };

        tournament['status'] = _displayStatus(tournament);

        return tournament;
      }).toList();

      items.sort((a, b) {
        final aDate = a['date'] as Timestamp?;
        final bDate = b['date'] as Timestamp?;

        return (aDate?.compareTo(bDate ?? Timestamp(0, 0)) ?? 0);
      });

      return items;
    });
  }

  Stream<Map<String, dynamic>?> watchTournament(String id) {
    return _tournaments.doc(id).snapshots().map((doc) {
      if (!doc.exists) return null;

      final tournament = <String, dynamic>{
        ...doc.data()!,
        'id': doc.id,
      };

      tournament['status'] = _displayStatus(tournament);

      return tournament;
    });
  }

  Future<void> createTournament({
    required String name,
    required String sport,
    required String description,
    required DateTime date,
    required int maxParticipants,
  }) async {
    final uid = _uid;
    final userDoc = await _users.doc(uid).get();

    if (!userDoc.exists) throw Exception('User profile not found.');

    final userData = userDoc.data()!;

    if (userData['role'] != 'player') {
      throw Exception('Only players can create tournaments.');
    }

    if (name.trim().isEmpty) {
      throw Exception('Tournament name is required.');
    }

    if (sport.trim().isEmpty) {
      throw Exception('Please select a sport.');
    }

    if (maxParticipants < 2 || maxParticipants > 100) {
      throw Exception('Participants must be between 2 and 100.');
    }

    if (date.isBefore(DateTime.now())) {
      throw Exception('Please select a future date.');
    }

    await _tournaments.add({
      'name': name.trim(),
      'sport': sport.trim(),
      'description': description.trim(),
      'date': Timestamp.fromDate(date),
      'maxParticipants': maxParticipants,
      'organizerId': uid,
      'organizerName': userData['name'] ?? 'Player',
      'participantIds': [uid],
      'participants': {
        uid: userData['name'] ?? 'Player',
      },
      'status': 'upcoming',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> joinTournament(String tournamentId) async {
    final uid = _uid;
    final tournamentRef = _tournaments.doc(tournamentId);
    final userRef = _users.doc(uid);

    await _firestore.runTransaction((transaction) async {
      final tournamentDoc = await transaction.get(tournamentRef);
      final userDoc = await transaction.get(userRef);

      if (!tournamentDoc.exists) {
        throw Exception('Tournament not found.');
      }

      if (!userDoc.exists) {
        throw Exception('User profile not found.');
      }

      final tournament = tournamentDoc.data()!;
      final user = userDoc.data()!;

      if (user['role'] != 'player') {
        throw Exception('Only players can join tournaments.');
      }

      if (_isExpired(tournament['date'])) {
        throw Exception('This tournament has been archived.');
      }

      if (tournament['status'] != 'upcoming') {
        throw Exception('This tournament is not open for joining.');
      }

      final ids = List<String>.from(
        tournament['participantIds'] ?? [],
      );

      if (ids.contains(uid)) return;

      final maximum =
      (tournament['maxParticipants'] as num).toInt();

      if (ids.length >= maximum) {
        throw Exception('Tournament is already full.');
      }

      final participants = Map<String, dynamic>.from(
        tournament['participants'] ?? {},
      );

      ids.add(uid);
      participants[uid] = user['name'] ?? 'Player';

      transaction.update(tournamentRef, {
        'participantIds': ids,
        'participants': participants,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> leaveTournament(String tournamentId) async {
    final uid = _uid;
    final ref = _tournaments.doc(tournamentId);

    await _firestore.runTransaction((transaction) async {
      final doc = await transaction.get(ref);

      if (!doc.exists) {
        throw Exception('Tournament not found.');
      }

      final tournament = doc.data()!;

      if (_isExpired(tournament['date'])) {
        throw Exception('This tournament has been archived.');
      }

      if (tournament['organizerId'] == uid) {
        throw Exception('Organizer cannot leave their own tournament.');
      }

      if (tournament['status'] != 'upcoming') {
        throw Exception('You cannot leave after the tournament starts.');
      }

      final ids = List<String>.from(
        tournament['participantIds'] ?? [],
      );

      final participants = Map<String, dynamic>.from(
        tournament['participants'] ?? {},
      );

      ids.remove(uid);
      participants.remove(uid);

      transaction.update(ref, {
        'participantIds': ids,
        'participants': participants,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> updateTournamentStatus(
      String tournamentId,
      String status,
      ) async {
    final uid = _uid;

    if (!['ongoing', 'completed'].contains(status)) {
      throw Exception('Invalid tournament status.');
    }

    final ref = _tournaments.doc(tournamentId);

    await _firestore.runTransaction((transaction) async {
      final doc = await transaction.get(ref);

      if (!doc.exists) {
        throw Exception('Tournament not found.');
      }

      final tournament = doc.data()!;

      if (_isExpired(tournament['date'])) {
        throw Exception('This tournament has been archived.');
      }

      if (tournament['organizerId'] != uid) {
        throw Exception('Only the organizer can update tournament status.');
      }

      final currentStatus = tournament['status'];

      if (currentStatus == 'completed') {
        throw Exception('This tournament is already completed.');
      }

      if (status == 'completed' && currentStatus != 'ongoing') {
        throw Exception('Start the tournament before completing it.');
      }

      transaction.update(ref, {
        'status': status,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }
}
