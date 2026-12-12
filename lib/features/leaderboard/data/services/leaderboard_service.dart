import 'package:cloud_firestore/cloud_firestore.dart';

class LeaderboardService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Stream<List<Map<String, dynamic>>> watchLeaderboard() {
    return _firestore
        .collection('matches')
        .where('visibility', isEqualTo: 'public')
        .snapshots()
        .map((snapshot) {
      final Map<String, Map<String, dynamic>> players = {};

      for (final doc in snapshot.docs) {
        final match = doc.data();

        if (match['status'] != 'completed') continue;

        final teamAIds = _stringList(match['teamAIds']);
        final teamBIds = _stringList(match['teamBIds']);
        final members = Map<String, dynamic>.from(
          match['members'] ?? {},
        );

        final result = match['result']?.toString();

        if (!['Team A', 'Team B', 'Draw'].contains(result)) {
          continue;
        }

        for (final playerId in {...teamAIds, ...teamBIds}) {
          final isTeamA = teamAIds.contains(playerId);
          final isTeamB = teamBIds.contains(playerId);

          if (isTeamA == isTeamB) continue;

          final name = members[playerId]?.toString() ?? 'Player';

          final stats = players.putIfAbsent(
            playerId,
                () => {
              'playerId': playerId,
              'name': name,
              'played': 0,
              'wins': 0,
              'losses': 0,
              'draws': 0,
            },
          );

          stats['played'] = (stats['played'] as int) + 1;

          if (result == 'Draw') {
            stats['draws'] = (stats['draws'] as int) + 1;
          } else if (
          (result == 'Team A' && isTeamA) ||
              (result == 'Team B' && isTeamB)) {
            stats['wins'] = (stats['wins'] as int) + 1;
          } else {
            stats['losses'] = (stats['losses'] as int) + 1;
          }
        }
      }

      final leaderboard = players.values.map((player) {
        final played = player['played'] as int;
        final wins = player['wins'] as int;

        return {
          ...player,
          'winRate': played == 0 ? 0.0 : wins / played * 100,
        };
      }).toList();

      leaderboard.sort((a, b) {
        final winsCompare =
        (b['wins'] as int).compareTo(a['wins'] as int);
        if (winsCompare != 0) return winsCompare;

        final rateCompare =
        (b['winRate'] as double).compareTo(a['winRate'] as double);
        if (rateCompare != 0) return rateCompare;

        return (b['played'] as int).compareTo(a['played'] as int);
      });

      return leaderboard;
    });
  }

  List<String> _stringList(dynamic value) {
    if (value is List) {
      return value.map((item) => item.toString()).toList();
    }
    return [];
  }
}
