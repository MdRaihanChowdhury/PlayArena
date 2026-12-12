import 'package:material_ui/material_ui.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../data/services/tournament_service.dart';

class TournamentDetailsScreen extends StatefulWidget {
  final String tournamentId;

  const TournamentDetailsScreen({
    super.key,
    required this.tournamentId,
  });

  @override
  State<TournamentDetailsScreen> createState() =>
      _TournamentDetailsScreenState();
}

class _TournamentDetailsScreenState
    extends State<TournamentDetailsScreen> {
  final TournamentService _service = TournamentService();
  bool _loading = false;

  String _dateText(dynamic value) {
    if (value is Timestamp) {
      final date = value.toDate();
      return '${date.day}/${date.month}/${date.year}';
    }
    return 'Date unavailable';
  }

  void _message(String text, {bool error = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor:
        error ? Colors.red : const Color(0xFF176B43),
      ),
    );
  }

  Future<void> _runAction(
      Future<void> Function() action,
      String success,
      ) async {
    if (_loading) return;

    setState(() => _loading = true);

    try {
      await action();
      _message(success);
    } catch (e) {
      _message(
        e.toString().replaceFirst('Exception: ', ''),
        error: true,
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F5),
      appBar: AppBar(
        title: const Text('Tournament Details'),
        backgroundColor: const Color(0xFFF7F9F5),
      ),
      body: StreamBuilder<Map<String, dynamic>?>(
        stream: _service.watchTournament(widget.tournamentId),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('Could not load tournament.'),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final tournament = snapshot.data;

          if (tournament == null) {
            return const Center(child: Text('Tournament not found.'));
          }

          final participantIds =
          List<String>.from(tournament['participantIds'] ?? []);

          final participants =
          Map<String, dynamic>.from(tournament['participants'] ?? {});

          final maximum =
              (tournament['maxParticipants'] as num?)?.toInt() ?? 0;

          final organizerId =
              tournament['organizerId']?.toString() ?? '';

          final isOrganizer = uid == organizerId;
          final isJoined = participantIds.contains(uid);
          final isFull =
              maximum > 0 && participantIds.length >= maximum;

          final status =
              tournament['status']?.toString() ?? 'upcoming';

          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF173F2D),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.emoji_events,
                      color: Color(0xFFB7F34A),
                      size: 38,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      tournament['name']?.toString() ?? 'Tournament',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 23,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${tournament['sport'] ?? 'Sport'} • ${_dateText(tournament['date'])}',
                      style: const TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      status.toUpperCase(),
                      style: const TextStyle(
                        color: Color(0xFFB7F34A),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Organizer: ${tournament['organizerName'] ?? 'Player'}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Participants: ${participantIds.length} / $maximum',
                      ),
                      const SizedBox(height: 10),
                      LinearProgressIndicator(
                        value: maximum > 0
                            ? (participantIds.length / maximum)
                            .clamp(0.0, 1.0)
                            : 0,
                        color: const Color(0xFF176B43),
                      ),
                      if ((tournament['description'] ?? '')
                          .toString()
                          .trim()
                          .isNotEmpty) ...[
                        const SizedBox(height: 16),
                        const Text(
                          'About',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        Text(tournament['description'].toString()),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Participants',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              if (participants.isEmpty)
                const Text('No participants yet.')
              else
                ...participants.entries.map((entry) {
                  return Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xFFE8F3EA),
                        child: Icon(
                          Icons.person,
                          color: Color(0xFF176B43),
                        ),
                      ),
                      title: Text(entry.value.toString()),
                      subtitle: entry.key == organizerId
                          ? const Text('Organizer')
                          : null,
                    ),
                  );
                }),
              const SizedBox(height: 18),
              if (isOrganizer && status == 'upcoming')
                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _loading
                        ? null
                        : () => _runAction(
                          () => _service.updateTournamentStatus(
                        widget.tournamentId,
                        'ongoing',
                      ),
                      'Tournament started!',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF176B43),
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Start Tournament'),
                  ),
                ),
              if (isOrganizer && status == 'ongoing')
                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _loading
                        ? null
                        : () => _runAction(
                          () => _service.updateTournamentStatus(
                        widget.tournamentId,
                        'completed',
                      ),
                      'Tournament completed!',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF176B43),
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Complete Tournament'),
                  ),
                ),
              if (!isOrganizer && !isJoined && status == 'upcoming')
                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _loading || isFull
                        ? null
                        : () => _runAction(
                          () => _service.joinTournament(
                        widget.tournamentId,
                      ),
                      'You joined the tournament!',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF176B43),
                      foregroundColor: Colors.white,
                    ),
                    child: Text(
                      isFull ? 'Tournament Full' : 'Join Tournament',
                    ),
                  ),
                ),
              if (!isOrganizer && isJoined && status == 'upcoming')
                SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed: _loading
                        ? null
                        : () => _runAction(
                          () => _service.leaveTournament(
                        widget.tournamentId,
                      ),
                      'You left the tournament.',
                    ),
                    child: const Text('Leave Tournament'),
                  ),
                ),
              if (_loading) ...[
                const SizedBox(height: 14),
                const Center(child: CircularProgressIndicator()),
              ],
            ],
          );
        },
      ),
    );
  }
}
