
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/services/match_service.dart';

class MatchDetailsScreen extends StatefulWidget {
  final String matchId;

  const MatchDetailsScreen({
    super.key,
    required this.matchId,
  });

  @override
  State<MatchDetailsScreen> createState() => _MatchDetailsScreenState();
}

class _MatchDetailsScreenState extends State<MatchDetailsScreen> {
  final MatchService _matchService = MatchService();

  bool _processing = false;

  late final Stream<Map<String, dynamic>?> _matchStream;

  @override
  void initState() {
    super.initState();
    _matchStream = _matchService.watchMatch(widget.matchId);
  }

  void _showMessage(String message, {bool error = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
        error ? Colors.red.shade700 : Colors.green.shade700,
      ),
    );
  }

  String _formatDate(String? dateKey) {
    if (dateKey == null || dateKey.isEmpty) {
      return 'Date unavailable';
    }

    try {
      final date = DateTime.parse(dateKey);
      return '${date.day}/${date.month}/${date.year}';
    } catch (_) {
      return dateKey;
    }
  }

  Future<void> _copyRoomCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    _showMessage('Room code copied!');
  }

  Future<bool> _showConfirmation({
    required String title,
    required String message,
    required String confirmText,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade700,
                foregroundColor: Colors.white,
              ),
              child: Text(confirmText),
            ),
          ],
        );
      },
    );

    return result ?? false;
  }

  Future<void> _joinMatch() async {
    if (_processing) return;

    setState(() => _processing = true);

    try {
      await _matchService.joinPublicMatch(widget.matchId);

      if (!mounted) return;

      setState(() => _processing = false);
      _showMessage('You joined the match successfully!');
    } catch (e) {
      if (!mounted) return;

      setState(() => _processing = false);

      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
        error: true,
      );
    }
  }

  Future<void> _leaveMatch() async {
    final confirmed = await _showConfirmation(
      title: 'Leave Match?',
      message: 'Are you sure you want to leave this match?',
      confirmText: 'Leave',
    );

    if (!confirmed || !mounted) return;

    setState(() => _processing = true);

    try {
      await _matchService.leaveMatch(widget.matchId);

      if (!mounted) return;

      _showMessage('You have left the match.');
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;

      setState(() => _processing = false);

      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
        error: true,
      );
    }
  }

  Future<void> _closeMatch() async {
    final confirmed = await _showConfirmation(
      title: 'Close Match?',
      message:
      'This will stop everyone from joining this match. Are you sure?',
      confirmText: 'Close Match',
    );

    if (!confirmed || !mounted) return;

    setState(() => _processing = true);

    try {
      await _matchService.closeMatch(widget.matchId);

      if (!mounted) return;

      setState(() => _processing = false);
      _showMessage('Match closed successfully.');
    } catch (e) {
      if (!mounted) return;

      setState(() => _processing = false);

      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
        error: true,
      );
    }
  }

  // Submit Match Result
  Future<void> _submitResult() async {
    if (_processing) return;

    final formKey = GlobalKey<FormState>();
    final teamAController = TextEditingController();
    final teamBController = TextEditingController();

    List<int>? scores;

    try {
      scores = await showDialog<List<int>>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Submit Match Result'),
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: teamAController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Team A Score',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final score = int.tryParse(value?.trim() ?? '');

                      if (score == null) {
                        return 'Enter a valid score';
                      }

                      if (score < 0) {
                        return 'Score cannot be negative';
                      }

                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: teamBController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Team B Score',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final score = int.tryParse(value?.trim() ?? '');

                      if (score == null) {
                        return 'Enter a valid score';
                      }

                      if (score < 0) {
                        return 'Score cannot be negative';
                      }

                      return null;
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                },
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  if (formKey.currentState!.validate()) {
                    Navigator.of(dialogContext).pop([
                      int.parse(teamAController.text.trim()),
                      int.parse(teamBController.text.trim()),
                    ]);
                  }
                },
                child: const Text('Submit'),
              ),
            ],
          );
        },
      );
    } finally {
      teamAController.dispose();
      teamBController.dispose();
    }

    if (scores == null || !mounted) return;

    setState(() => _processing = true);

    try {
      await _matchService.submitMatchResult(
        matchId: widget.matchId,
        teamAScore: scores[0],
        teamBScore: scores[1],
      );

      if (!mounted) return;

      setState(() => _processing = false);
      _showMessage('Match result submitted successfully!');
    } catch (e) {
      if (!mounted) return;

      setState(() => _processing = false);

      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
        error: true,
      );
    }
  }

  Future<void> _assignPlayer({
    required String playerId,
    required String? team,
  }) async {
    if (_processing) return;

    setState(() => _processing = true);

    try {
      await _matchService.assignPlayerToTeam(
        matchId: widget.matchId,
        playerId: playerId,
        team: team,
      );

      if (!mounted) return;

      setState(() => _processing = false);

      if (team == 'A') {
        _showMessage('Player moved to Team A.');
      } else if (team == 'B') {
        _showMessage('Player moved to Team B.');
      } else {
        _showMessage('Player moved to Unassigned.');
      }
    } catch (e) {
      if (!mounted) return;

      setState(() => _processing = false);

      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
        error: true,
      );
    }
  }

  Future<void> _showAssignOptions({
    required String playerId,
    required String currentTeam,
    required String playerName,
  }) async {
    if (_processing) return;

    final selectedTeam = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Assign $playerName',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: const Icon(
                    Icons.groups,
                    color: Color(0xFF176B43),
                  ),
                  title: const Text('Move to Team A'),
                  trailing: currentTeam == 'A'
                      ? const Icon(Icons.check, color: Colors.green)
                      : null,
                  onTap: () => Navigator.pop(context, 'A'),
                ),
                ListTile(
                  leading: const Icon(
                    Icons.groups,
                    color: Colors.blue,
                  ),
                  title: const Text('Move to Team B'),
                  trailing: currentTeam == 'B'
                      ? const Icon(Icons.check, color: Colors.green)
                      : null,
                  onTap: () => Navigator.pop(context, 'B'),
                ),
                ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: const Text('Move to Unassigned'),
                  trailing: currentTeam == 'none'
                      ? const Icon(Icons.check, color: Colors.green)
                      : null,
                  onTap: () => Navigator.pop(context, 'none'),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (selectedTeam == null || !mounted) return;

    await _assignPlayer(
      playerId: playerId,
      team: selectedTeam == 'none' ? null : selectedTeam,
    );
  }

  Widget _buildInfoCard({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF176B43)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    final color = status == 'open'
        ? Colors.green
        : status == 'full'
        ? Colors.orange
        : status == 'completed'
        ? Colors.blue
        : Colors.grey;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildResultCard(Map<String, dynamic> match) {
    final scoreA = (match['teamAScore'] as num?)?.toInt() ?? 0;
    final scoreB = (match['teamBScore'] as num?)?.toInt() ?? 0;
    final result = match['result']?.toString() ?? 'Draw';

    final resultText = result == 'Draw'
        ? 'MATCH DRAW'
        : '$result WINS';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFE8F3EA),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF176B43).withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.emoji_events,
                color: Color(0xFF176B43),
              ),
              SizedBox(width: 8),
              Text(
                'MATCH RESULT',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF176B43),
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Column(
                children: [
                  const Text(
                    'TEAM A',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$scoreA',
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF176B43),
                    ),
                  ),
                ],
              ),
              const Text(
                '-',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Column(
                children: [
                  const Text(
                    'TEAM B',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$scoreB',
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.bold,
                      color: Colors.blue,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 9,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFF176B43),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              resultText,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayerTile({
    required String playerId,
    required String name,
    required String creatorId,
    required String currentTeam,
    required bool canManage,
  }) {
    final isCreator = playerId == creatorId;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: const Color(0xFFE8F3EA),
        child: Text(
          name.isNotEmpty ? name[0].toUpperCase() : 'P',
          style: const TextStyle(
            color: Color(0xFF176B43),
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      title: Text(
        name,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        isCreator ? 'Match Creator' : 'Player',
        style: TextStyle(
          fontSize: 12,
          color: Colors.grey.shade600,
        ),
      ),
      trailing: canManage
          ? TextButton.icon(
        onPressed: _processing
            ? null
            : () => _showAssignOptions(
          playerId: playerId,
          currentTeam: currentTeam,
          playerName: name,
        ),
        icon: const Icon(Icons.swap_horiz, size: 18),
        label: const Text('Assign'),
        style: TextButton.styleFrom(
          foregroundColor: const Color(0xFF176B43),
        ),
      )
          : isCreator
          ? const Icon(
        Icons.workspace_premium,
        color: Colors.amber,
      )
          : null,
    );
  }

  Widget _buildTeamSection({
    required String title,
    required List<String> playerIds,
    required Map<String, dynamic> members,
    required String creatorId,
    required bool canManage,
    required String teamKey,
    required Color accentColor,
    required IconData icon,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accentColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${playerIds.length} Players',
                  style: TextStyle(
                    color: accentColor,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (playerIds.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                'No players assigned yet.',
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 13,
                ),
              ),
            )
          else
            ...playerIds.map((playerId) {
              final name = members[playerId]?.toString() ?? 'Player';

              return _buildPlayerTile(
                playerId: playerId,
                name: name,
                creatorId: creatorId,
                currentTeam: teamKey,
                canManage: canManage,
              );
            }),
        ],
      ),
    );
  }

  Widget _buildLoading() {
    return const Center(child: CircularProgressIndicator());
  }

  Widget _buildError(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              size: 48,
              color: Colors.red,
            ),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Go Back'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetails(Map<String, dynamic> match) {
    final currentUserId =
        FirebaseAuth.instance.currentUser?.uid ?? '';

    final memberIds = List<String>.from(match['memberIds'] ?? []);

    final members = Map<String, dynamic>.from(
      match['members'] ?? {},
    );

    final teamAIds = List<String>.from(match['teamAIds'] ?? []);
    final teamBIds = List<String>.from(match['teamBIds'] ?? []);

    final unassignedIds = memberIds.where((id) {
      return !teamAIds.contains(id) && !teamBIds.contains(id);
    }).toList();

    final maxPlayers = (match['maxPlayers'] as num?)?.toInt() ?? 0;
    final currentPlayers = memberIds.length;

    final creatorId = match['creatorId']?.toString() ?? '';
    final isCreator = creatorId == currentUserId;
    final isMember = memberIds.contains(currentUserId);

    final status = match['status']?.toString() ?? 'open';
    final visibility = match['visibility']?.toString() ?? 'public';

    final isClosed = status == 'closed';
    final isCompleted = status == 'completed';
    final isActive = status == 'open' || status == 'full';
    final isFull = status == 'full' || currentPlayers >= maxPlayers;

    final roomCode = match['roomCode']?.toString();

    final canManageTeams =
        isCreator && isMember && isActive;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Match header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF176B43),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'MATCH DETAILS',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                    _buildStatusBadge(status),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  match['sport']?.toString() ?? 'Sports Match',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 25,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Hosted by ${match['creatorName'] ?? 'Player'}',
                  style: const TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Icon(Icons.people, color: Colors.white),
                    const SizedBox(width: 8),
                    Text(
                      '$currentPlayers / $maxPlayers players',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: maxPlayers > 0
                        ? (currentPlayers / maxPlayers).clamp(0.0, 1.0)
                        : 0,
                    minHeight: 8,
                    backgroundColor: Colors.white24,
                    color: const Color(0xFFB7F34A),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          const Text(
            'Booking Information',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),

          _buildInfoCard(
            icon: Icons.location_on_outlined,
            title: 'Turf',
            value: match['turfName']?.toString() ?? 'Unknown Turf',
          ),
          const SizedBox(height: 10),

          _buildInfoCard(
            icon: Icons.calendar_today_outlined,
            title: 'Date',
            value: _formatDate(match['dateKey']?.toString()),
          ),
          const SizedBox(height: 10),

          _buildInfoCard(
            icon: Icons.access_time,
            title: 'Time',
            value:
            '${match['startTime'] ?? '--'} - ${match['endTime'] ?? '--'}',
          ),

          const SizedBox(height: 24),

          Row(
            children: [
              const Expanded(
                child: Text(
                  'Team Management',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                '$currentPlayers / $maxPlayers',
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          Text(
            canManageTeams
                ? 'Use Assign to move players between teams.'
                : 'View the current team assignments.',
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 14),

          _buildTeamSection(
            title: 'Team A',
            playerIds: teamAIds,
            members: members,
            creatorId: creatorId,
            canManage: canManageTeams,
            teamKey: 'A',
            accentColor: const Color(0xFF176B43),
            icon: Icons.groups,
          ),

          _buildTeamSection(
            title: 'Team B',
            playerIds: teamBIds,
            members: members,
            creatorId: creatorId,
            canManage: canManageTeams,
            teamKey: 'B',
            accentColor: Colors.blue,
            icon: Icons.groups,
          ),

          _buildTeamSection(
            title: 'Unassigned Players',
            playerIds: unassignedIds,
            members: members,
            creatorId: creatorId,
            canManage: canManageTeams,
            teamKey: 'none',
            accentColor: Colors.orange,
            icon: Icons.person_outline,
          ),

          // Match result
          if (isCompleted) ...[
            const SizedBox(height: 10),
            _buildResultCard(match),
          ],

          // Private room code
          if (visibility == 'private' &&
              isMember &&
              roomCode != null &&
              roomCode.isNotEmpty) ...[
            const SizedBox(height: 24),
            const Text(
              'Private Room Code',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F3EA),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      roomCode,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 4,
                        color: Color(0xFF176B43),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copy room code',
                    onPressed: () => _copyRoomCode(roomCode),
                    icon: const Icon(Icons.copy),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Share this code with your friends so they can join your room.',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
          ],

          // Description
          if ((match['description'] ?? '').toString().isNotEmpty) ...[
            const SizedBox(height: 24),
            const Text(
              'Description',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              match['description'].toString(),
              style: TextStyle(color: Colors.grey.shade700),
            ),
          ],

          const SizedBox(height: 28),

          // Join Match
          if (!isMember &&
              !isClosed &&
              !isCompleted &&
              !isFull &&
              visibility == 'public')
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _processing ? null : _joinMatch,
                icon: const Icon(Icons.group_add),
                label: const Text('Join Match'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF176B43),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
              ),
            ),

          if (isMember)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F3EA),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.check_circle,
                    color: Color(0xFF176B43),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      isCreator
                          ? 'You are the Match Creator'
                          : 'You Joined This Match',
                      style: const TextStyle(
                        color: Color(0xFF176B43),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          if (!isMember && isFull && !isClosed && !isCompleted)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'This match is full.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Colors.deepOrange,
                ),
              ),
            ),

          if (isClosed)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.grey.shade200,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'This match has been closed.',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),

          if (isCompleted)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F3EA),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'This match has been completed.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF176B43),
                ),
              ),
            ),

          const SizedBox(height: 14),

          // Creator actions
          if (isActive && isMember && isCreator) ...[
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _processing ? null : _submitResult,
                icon: const Icon(Icons.emoji_events),
                label: const Text('Submit Match Result'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF176B43),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _processing ? null : _closeMatch,
                icon: const Icon(Icons.close),
                label: const Text('Close Match'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
              ),
            ),
          ],

          // Member actions
          if (isActive && isMember && !isCreator)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _processing ? null : _leaveMatch,
                icon: const Icon(Icons.exit_to_app),
                label: const Text('Leave Match'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red.shade700,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
              ),
            ),

          const SizedBox(height: 30),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F5),
      appBar: AppBar(
        title: const Text(
          'Match Details',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFFF7F9F5),
        elevation: 0,
      ),
      body: StreamBuilder<Map<String, dynamic>?>(
        stream: _matchStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _buildError('Could not load match details.');
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return _buildLoading();
          }

          final match = snapshot.data;

          if (match == null) {
            return _buildError('Match not found.');
          }

          return _buildDetails(match);
        },
      ),
    );
  }
}
