import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class MatchService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _matches =>
      _firestore.collection('matches');

  CollectionReference<Map<String, dynamic>> get _bookings =>
      _firestore.collection('bookings');

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection('users');

  CollectionReference<Map<String, dynamic>> get _roomCodes =>
      _firestore.collection('roomCodes');

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Please login first.');
    return user.uid;
  }

  String _generateRoomCode() {
    const characters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final random = Random.secure();

    return List.generate(
      6,
          (_) => characters[random.nextInt(characters.length)],
    ).join();
  }

  List<String> _getTeamIds(dynamic value) {
    if (value is List) {
      return value.map((id) => id.toString()).toList();
    }
    return [];
  }

  // Check whether the match date has passed.
  // dateKey format: yyyy-MM-dd
  bool _isMatchExpired(dynamic dateKey) {
    if (dateKey == null) return false;

    final date = DateTime.tryParse(dateKey.toString());
    if (date == null) return false;

    final matchDate = DateTime(date.year, date.month, date.day);
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);

    return matchDate.isBefore(todayDate);
  }

  // Show expired status without changing the Firestore document.
  Map<String, dynamic> _withExpiryStatus(
      Map<String, dynamic> match,
      ) {
    final result = Map<String, dynamic>.from(match);

    final status = result['status']?.toString();

    if (_isMatchExpired(result['dateKey']) &&
        (status == 'open' || status == 'full')) {
      result['status'] = 'expired';
    }

    return result;
  }

  Stream<Map<String, dynamic>?> watchMatch(String matchId) {
    return _matches.doc(matchId).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;

      return _withExpiryStatus({
        ...snapshot.data()!,
        'id': snapshot.id,
      });
    });
  }

  Future<List<Map<String, dynamic>>> getConfirmedBookings() async {
    final uid = _uid;

    final snapshot =
    await _bookings.where('playerId', isEqualTo: uid).get();

    final bookings = snapshot.docs
        .where((doc) => doc.data()['status'] == 'confirmed')
        .map((doc) => <String, dynamic>{
      ...doc.data(),
      'id': doc.id,
    })
        .toList();

    final results = <Map<String, dynamic>>[];

    for (final booking in bookings) {
      final match = await _matches.doc(booking['id']).get();
      if (!match.exists) results.add(booking);
    }

    results.sort(
          (a, b) => (a['dateKey'] ?? '')
          .toString()
          .compareTo((b['dateKey'] ?? '').toString()),
    );

    return results;
  }

  Stream<List<Map<String, dynamic>>> watchPublicMatches() {
    return _matches
        .where('visibility', isEqualTo: 'public')
        .snapshots()
        .map((snapshot) {
      final items = snapshot.docs
          .map((doc) => _withExpiryStatus({
        ...doc.data(),
        'id': doc.id,
      }))
          .where(
            (item) =>
        item['status'] == 'open' ||
            item['status'] == 'expired',
      )
          .toList();

      items.sort(
            (a, b) => (a['dateKey'] ?? '')
            .toString()
            .compareTo((b['dateKey'] ?? '').toString()),
      );

      return items;
    });
  }

  Stream<List<Map<String, dynamic>>> watchMyMatches() {
    final uid = _uid;

    return _matches
        .where('memberIds', arrayContains: uid)
        .snapshots()
        .map((snapshot) {
      final items = snapshot.docs
          .map((doc) => _withExpiryStatus({
        ...doc.data(),
        'id': doc.id,
      }))
          .toList();

      items.sort(
            (a, b) => (a['dateKey'] ?? '')
            .toString()
            .compareTo((b['dateKey'] ?? '').toString()),
      );

      return items;
    });
  }

  // Player match statistics
  Stream<Map<String, int>> watchPlayerStats() {
    final uid = _uid;

    return watchMyMatches().map((matches) {
      var played = 0;
      var wins = 0;
      var losses = 0;
      var draws = 0;

      for (final match in matches) {
        if (match['status'] != 'completed') continue;

        final teamAIds = _getTeamIds(match['teamAIds']);
        final teamBIds = _getTeamIds(match['teamBIds']);

        final isTeamA = teamAIds.contains(uid);
        final isTeamB = teamBIds.contains(uid);

        if (!isTeamA && !isTeamB) continue;

        played++;

        final result = match['result']?.toString();

        if (result == 'Draw') {
          draws++;
        } else if ((result == 'Team A' && isTeamA) ||
            (result == 'Team B' && isTeamB)) {
          wins++;
        } else if (result == 'Team A' || result == 'Team B') {
          losses++;
        }
      }

      return {
        'played': played,
        'wins': wins,
        'losses': losses,
        'draws': draws,
      };
    });
  }

  Future<Map<String, dynamic>> createMatch({
    required String bookingId,
    required String visibility,
    required String sport,
    required int maxPlayers,
    String description = '',
  }) async {
    final uid = _uid;

    if (!['public', 'private'].contains(visibility)) {
      throw Exception('Invalid match visibility.');
    }
    if (sport.trim().isEmpty) {
      throw Exception('Please select a sport.');
    }
    if (maxPlayers < 2 || maxPlayers > 30) {
      throw Exception('Team size must be between 2 and 30.');
    }

    final bookingRef = _bookings.doc(bookingId);
    final matchRef = _matches.doc(bookingId);
    final userRef = _users.doc(uid);

    final roomCode =
    visibility == 'private' ? _generateRoomCode() : null;
    final codeRef = roomCode == null ? null : _roomCodes.doc(roomCode);

    await _firestore.runTransaction((transaction) async {
      final bookingSnapshot = await transaction.get(bookingRef);
      final matchSnapshot = await transaction.get(matchRef);
      final userSnapshot = await transaction.get(userRef);
      final codeSnapshot =
      codeRef == null ? null : await transaction.get(codeRef);

      if (!bookingSnapshot.exists) {
        throw Exception('Booking not found.');
      }
      if (matchSnapshot.exists) {
        throw Exception('A match already exists for this booking.');
      }
      if (!userSnapshot.exists) {
        throw Exception('User profile not found.');
      }

      final booking = bookingSnapshot.data()!;
      final userData = userSnapshot.data()!;

      if (booking['playerId'] != uid) {
        throw Exception('You can only create a match from your own booking.');
      }
      if (booking['status'] != 'confirmed') {
        throw Exception('Only confirmed bookings can create matches.');
      }
      if (_isMatchExpired(booking['dateKey'])) {
        throw Exception('This booking date has already passed.');
      }
      if (codeSnapshot?.exists == true) {
        throw Exception('Room code collision. Please try again.');
      }

      final playerName = userData['name'] as String? ?? 'Player';

      final matchData = <String, dynamic>{
        'bookingId': bookingId,
        'creatorId': uid,
        'creatorName': playerName,
        'turfId': booking['turfId'],
        'turfName': booking['turfName'],
        'ownerId': booking['ownerId'],
        'dateKey': booking['dateKey'],
        'startTime': booking['startTime'],
        'endTime': booking['endTime'],
        'visibility': visibility,
        'roomCode': roomCode,
        'sport': sport.trim(),
        'maxPlayers': maxPlayers,
        'memberIds': [uid],
        'members': {uid: playerName},
        'teamAIds': [uid],
        'teamBIds': [],
        'description': description.trim(),
        'status': 'open',
        'createdAt': FieldValue.serverTimestamp(),
      };

      transaction.set(matchRef, matchData);

      if (codeRef != null) {
        transaction.set(codeRef, {
          'matchId': bookingId,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
    });

    return {'matchId': bookingId, 'roomCode': roomCode};
  }

  Future<void> joinPublicMatch(String matchId) async {
    await _joinMatch(
      matchId: matchId,
      expectedVisibility: 'public',
    );
  }

  Future<void> joinByRoomCode(String inputCode) async {
    final code = inputCode.trim().toUpperCase();

    if (code.length != 6) {
      throw Exception('Please enter a valid 6-character room code.');
    }

    final codeSnapshot = await _roomCodes.doc(code).get();

    if (!codeSnapshot.exists) {
      throw Exception('Room code not found.');
    }

    final matchId = codeSnapshot.data()?['matchId'] as String?;

    if (matchId == null || matchId.isEmpty) {
      throw Exception('Invalid room code.');
    }

    await _joinMatch(
      matchId: matchId,
      expectedVisibility: 'private',
    );
  }

  Future<void> _joinMatch({
    required String matchId,
    required String expectedVisibility,
  }) async {
    final uid = _uid;
    final matchRef = _matches.doc(matchId);
    final userRef = _users.doc(uid);

    await _firestore.runTransaction((transaction) async {
      final matchSnapshot = await transaction.get(matchRef);
      final userSnapshot = await transaction.get(userRef);

      if (!matchSnapshot.exists) throw Exception('Match not found.');
      if (!userSnapshot.exists) throw Exception('User profile not found.');

      final match = matchSnapshot.data()!;
      final userData = userSnapshot.data()!;

      if (match['visibility'] != expectedVisibility) {
        throw Exception('Invalid match type.');
      }

      // Block joining if the match date has passed.
      if (_isMatchExpired(match['dateKey'])) {
        throw Exception('This match has expired. You cannot join.');
      }

      if (match['status'] != 'open') {
        throw Exception('This match is no longer available.');
      }
      if (userData['role'] != 'player') {
        throw Exception('Only players can join matches.');
      }

      final memberIds = List<String>.from(match['memberIds'] ?? []);

      if (memberIds.contains(uid)) return;

      final maxPlayers = (match['maxPlayers'] as num).toInt();

      if (memberIds.length >= maxPlayers) {
        throw Exception('This team is already full.');
      }

      final playerName = userData['name'] as String? ?? 'Player';
      final members = Map<String, dynamic>.from(match['members'] ?? {});

      memberIds.add(uid);
      members[uid] = playerName;

      transaction.update(matchRef, {
        'memberIds': memberIds,
        'members': members,
        'status': memberIds.length >= maxPlayers ? 'full' : 'open',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> assignPlayerToTeam({
    required String matchId,
    required String playerId,
    required String? team,
  }) async {
    final uid = _uid;

    if (team != null && team != 'A' && team != 'B') {
      throw Exception('Invalid team selection.');
    }

    final matchRef = _matches.doc(matchId);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(matchRef);

      if (!snapshot.exists) throw Exception('Match not found.');

      final match = snapshot.data()!;

      if (match['creatorId'] != uid) {
        throw Exception('Only the match creator can manage teams.');
      }
      if (_isMatchExpired(match['dateKey'])) {
        throw Exception('This match has expired.');
      }
      if (!['open', 'full'].contains(match['status'])) {
        throw Exception('Teams cannot be changed after the match ends.');
      }

      final memberIds = _getTeamIds(match['memberIds']);

      if (!memberIds.contains(playerId)) {
        throw Exception('This player is not a match member.');
      }

      final teamAIds = _getTeamIds(match['teamAIds']);
      final teamBIds = _getTeamIds(match['teamBIds']);

      teamAIds.remove(playerId);
      teamBIds.remove(playerId);

      if (team == 'A' || team == 'B') {
        final maxPlayers = (match['maxPlayers'] as num).toInt();
        final capacity = (maxPlayers / 2).ceil();
        final target = team == 'A' ? teamAIds : teamBIds;

        if (target.length >= capacity) {
          throw Exception('Team $team is already full.');
        }

        target.add(playerId);
      }

      transaction.update(matchRef, {
        'teamAIds': teamAIds,
        'teamBIds': teamBIds,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // Submit the final score. Only the match creator can do this.
  Future<void> submitMatchResult({
    required String matchId,
    required int teamAScore,
    required int teamBScore,
  }) async {
    final uid = _uid;

    if (teamAScore < 0 || teamBScore < 0) {
      throw Exception('Scores cannot be negative.');
    }

    final matchRef = _matches.doc(matchId);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(matchRef);

      if (!snapshot.exists) throw Exception('Match not found.');

      final match = snapshot.data()!;

      if (match['creatorId'] != uid) {
        throw Exception('Only the match creator can submit the result.');
      }

      if (_isMatchExpired(match['dateKey'])) {
        throw Exception('This match has expired.');
      }

      if (!['open', 'full'].contains(match['status'])) {
        throw Exception('This match cannot receive a result.');
      }

      final teamAIds = _getTeamIds(match['teamAIds']);
      final teamBIds = _getTeamIds(match['teamBIds']);

      if (teamAIds.isEmpty || teamBIds.isEmpty) {
        throw Exception('Both teams must have at least one player.');
      }

      final result = teamAScore > teamBScore
          ? 'Team A'
          : teamBScore > teamAScore
          ? 'Team B'
          : 'Draw';

      transaction.update(matchRef, {
        'teamAScore': teamAScore,
        'teamBScore': teamBScore,
        'result': result,
        'status': 'completed',
        'completedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> leaveMatch(String matchId) async {
    final uid = _uid;
    final matchRef = _matches.doc(matchId);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(matchRef);

      if (!snapshot.exists) throw Exception('Match not found.');

      final match = snapshot.data()!;

      if (_isMatchExpired(match['dateKey'])) {
        throw Exception('This match has expired.');
      }

      if (match['creatorId'] == uid) {
        throw Exception('The creator cannot leave. Close the match instead.');
      }
      if (!['open', 'full'].contains(match['status'])) {
        throw Exception('This match is no longer active.');
      }

      final memberIds = List<String>.from(match['memberIds'] ?? []);

      if (!memberIds.contains(uid)) {
        throw Exception('You are not a member of this match.');
      }

      final members = Map<String, dynamic>.from(match['members'] ?? {});
      final teamAIds = _getTeamIds(match['teamAIds']);
      final teamBIds = _getTeamIds(match['teamBIds']);

      memberIds.remove(uid);
      members.remove(uid);
      teamAIds.remove(uid);
      teamBIds.remove(uid);

      transaction.update(matchRef, {
        'memberIds': memberIds,
        'members': members,
        'teamAIds': teamAIds,
        'teamBIds': teamBIds,
        'status': 'open',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> closeMatch(String matchId) async {
    final uid = _uid;
    final matchRef = _matches.doc(matchId);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(matchRef);

      if (!snapshot.exists) throw Exception('Match not found.');

      final match = snapshot.data()!;

      if (match['creatorId'] != uid) {
        throw Exception('Only the creator can close this match.');
      }
      if (!['open', 'full'].contains(match['status'])) {
        throw Exception('This match cannot be closed.');
      }

      transaction.update(matchRef, {
        'status': 'closed',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }
}
