import 'package:material_ui/material_ui.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:go_router/go_router.dart';

import '../../data/services/tournament_service.dart';

class TournamentsScreen extends StatelessWidget {
  const TournamentsScreen({super.key});

  String _dateText(dynamic value) {
    if (value is Timestamp) {
      final date = value.toDate();
      return '${date.day}/${date.month}/${date.year}';
    }
    return 'Date unavailable';
  }

  Color _statusColor(String status) {
    if (status == 'ongoing') return Colors.green;
    if (status == 'completed') return Colors.grey;
    if (status == 'archived') return Colors.grey;
    return const Color(0xFF176B43);
  }

  Widget _buildTournamentCard(
      BuildContext context,
      Map<String, dynamic> tournament,
      ) {
    final ids = List<String>.from(
      tournament['participantIds'] ?? [],
    );

    final maximum =
        (tournament['maxParticipants'] as num?)?.toInt() ?? 0;

    final status =
        tournament['status']?.toString() ?? 'upcoming';

    final isArchived = status == 'archived';

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: () => context.push(
          '/tournaments/${tournament['id']}',
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: isArchived
                        ? Colors.grey.shade200
                        : const Color(0xFFE8F3EA),
                    child: Icon(
                      Icons.emoji_events,
                      color: isArchived
                          ? Colors.grey
                          : const Color(0xFF176B43),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tournament['name']?.toString() ??
                              'Tournament',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${tournament['sport'] ?? 'Sport'} • ${_dateText(tournament['date'])}',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: _statusColor(status).withValues(
                        alpha: 0.12,
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      status.toUpperCase(),
                      style: TextStyle(
                        color: _statusColor(status),
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Icon(
                    Icons.person_outline,
                    size: 17,
                  ),
                  const SizedBox(width: 6),
                  Text('${ids.length} / $maximum participants'),
                  const Spacer(),
                  Text(
                    isArchived ? 'View history' : 'View details',
                    style: const TextStyle(
                      color: Color(0xFF176B43),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right,
                    color: Color(0xFF176B43),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: maximum > 0
                    ? (ids.length / maximum).clamp(0.0, 1.0)
                    : 0,
                minHeight: 6,
                borderRadius: BorderRadius.circular(10),
                color: isArchived
                    ? Colors.grey
                    : const Color(0xFF176B43),
                backgroundColor: Colors.grey.shade200,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F5),
      appBar: AppBar(
        title: const Text(
          'Tournaments',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFFF7F9F5),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/tournaments/create'),
        backgroundColor: const Color(0xFF176B43),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Create'),
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: TournamentService().watchTournaments(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('Could not load tournaments.'),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final tournaments = snapshot.data ?? [];

          if (tournaments.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(25),
                child: Text(
                  'No tournaments yet.\nCreate one and invite players!',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
            itemCount: tournaments.length,
            itemBuilder: (context, index) {
              return _buildTournamentCard(
                context,
                tournaments[index],
              );
            },
          );
        },
      ),
    );
  }
}
