import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';

import '../../data/services/match_service.dart';

class MatchHistoryScreen extends StatelessWidget {
  const MatchHistoryScreen({super.key});

  String _formatDate(String value) {
    final date = DateTime.tryParse(value);
    if (date == null) return value;

    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');

    return '$day/$month/${date.year}';
  }

  List<String> _ids(dynamic value) {
    if (value is List) {
      return value.map((id) => id.toString()).toList();
    }
    return [];
  }

  @override
  Widget build(BuildContext context) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;

    if (currentUid == null) {
      return const Scaffold(
        body: Center(child: Text('Please login first.')),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F5),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F9F5),
        foregroundColor: const Color(0xFF176B43),
        elevation: 0,
        title: const Text(
          'Match History',
          style: TextStyle(
            color: Color(0xFF17251D),
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: MatchService().watchMyMatches(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('Unable to load match history.'),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final history = (snapshot.data ?? []).where((match) {
            if (match['status'] != 'completed') return false;

            return _ids(match['teamAIds']).contains(currentUid) ||
                _ids(match['teamBIds']).contains(currentUid);
          }).toList();

          history.sort(
                (a, b) => (b['dateKey'] ?? '').toString().compareTo(
              (a['dateKey'] ?? '').toString(),
            ),
          );

          if (history.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(30),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.sports_soccer_rounded,
                      size: 55,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(height: 15),
                    const Text(
                      'No match history yet',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF17251D),
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      'Your completed matches will appear here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: history.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final match = history[index];

              final teamAIds = _ids(match['teamAIds']);
              final isTeamA = teamAIds.contains(currentUid);
              final myTeam = isTeamA ? 'Team A' : 'Team B';

              final teamAScore = match['teamAScore'] ?? 0;
              final teamBScore = match['teamBScore'] ?? 0;
              final result = match['result']?.toString() ?? 'Unknown';

              final isWin =
                  (result == 'Team A' && isTeamA) ||
                      (result == 'Team B' && !isTeamA);
              final isDraw = result == 'Draw';

              final resultLabel = isDraw
                  ? 'DRAW'
                  : isWin
                  ? 'WIN'
                  : 'LOSS';

              final resultColor = isDraw
                  ? const Color(0xFFB7791F)
                  : isWin
                  ? const Color(0xFF176B43)
                  : Colors.red.shade700;

              return InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  final matchId = match['id']?.toString();
                  if (matchId != null) {
                    context.push('/matches/$matchId');
                  }
                },
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFE7ECE6),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              match['sport']?.toString() ?? 'Match',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF17251D),
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: resultColor.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              resultLabel,
                              style: TextStyle(
                                color: resultColor,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        match['turfName']?.toString() ?? 'Turf',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF7F9F5),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Team A',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: isTeamA
                                      ? FontWeight.w900
                                      : FontWeight.w600,
                                  color: isTeamA
                                      ? const Color(0xFF176B43)
                                      : Colors.grey.shade700,
                                ),
                              ),
                            ),
                            Text(
                              '$teamAScore  -  $teamBScore',
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF17251D),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                'Team B',
                                textAlign: TextAlign.end,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: !isTeamA
                                      ? FontWeight.w900
                                      : FontWeight.w600,
                                  color: !isTeamA
                                      ? const Color(0xFF176B43)
                                      : Colors.grey.shade700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Icon(
                            Icons.groups_rounded,
                            size: 15,
                            color: Colors.grey.shade600,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'You played in $myTeam',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade700,
                            ),
                          ),
                          const Spacer(),
                          Icon(
                            Icons.calendar_today_rounded,
                            size: 13,
                            color: Colors.grey.shade600,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _formatDate(
                              match['dateKey']?.toString() ?? '',
                            ),
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ],
                      ),
                      if (match['startTime'] != null) ...[
                        const SizedBox(height: 7),
                        Text(
                          '${match['startTime']} - ${match['endTime'] ?? ''}',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
