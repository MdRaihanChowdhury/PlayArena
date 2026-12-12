import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../data/services/match_service.dart';

class OpenMatchesScreen extends StatefulWidget {
  const OpenMatchesScreen({super.key});

  @override
  State<OpenMatchesScreen> createState() => _OpenMatchesScreenState();
}

class _OpenMatchesScreenState extends State<OpenMatchesScreen> {
  final MatchService _matchService = MatchService();
  final TextEditingController _roomCodeController = TextEditingController();

  bool _joining = false;

  @override
  void dispose() {
    _roomCodeController.dispose();
    super.dispose();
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

  Future<void> _joinMatch(String matchId) async {
    if (_joining) return;

    setState(() => _joining = true);

    try {
      await _matchService.joinPublicMatch(matchId);

      _showMessage('Successfully joined the match!');
    } catch (e) {
      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
        error: true,
      );
    } finally {
      if (mounted) {
        setState(() => _joining = false);
      }
    }
  }

  Future<void> _joinByCode() async {
    final code = _roomCodeController.text.trim().toUpperCase();

    if (code.isEmpty) {
      _showMessage('Please enter a room code.', error: true);
      return;
    }

    setState(() => _joining = true);

    try {
      await _matchService.joinByRoomCode(code);
      _roomCodeController.clear();

      if (mounted) Navigator.pop(context);

      _showMessage('Successfully joined the private room!');
    } catch (e) {
      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
        error: true,
      );
    } finally {
      if (mounted) {
        setState(() => _joining = false);
      }
    }
  }

  void _showJoinCodeDialog() {
    _roomCodeController.clear();

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Join Private Room'),
          content: TextField(
            controller: _roomCodeController,
            textCapitalization: TextCapitalization.characters,
            maxLength: 6,
            decoration: const InputDecoration(
              labelText: 'Room Code',
              hintText: 'Enter 6-character code',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: _joining ? null : _joinByCode,
              child: const Text('Join Room'),
            ),
          ],
        );
      },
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

  Widget _buildMatchCard(
      Map<String, dynamic> match, {
        bool isMine = false,
      }) {
    final currentUserId =
        FirebaseAuth.instance.currentUser?.uid ?? '';

    final memberIds = List<String>.from(
      match['memberIds'] ?? [],
    );

    final maxPlayers =
        (match['maxPlayers'] as num?)?.toInt() ?? 0;

    final currentPlayers = memberIds.length;

    final creatorId = match['creatorId']?.toString() ?? '';

    // Check whether current user is already a member or creator.
    final isMember =
        currentUserId.isNotEmpty &&
            memberIds.contains(currentUserId);

    final isCreator =
        currentUserId.isNotEmpty &&
            creatorId == currentUserId;

    // Creator and joined players are treated as existing members.
    final alreadyJoined = isMine || isMember || isCreator;

    final status = match['status']?.toString() ?? 'open';
    final visibility = match['visibility']?.toString() ?? 'public';

    final isFull = status == 'full' ||
        (maxPlayers > 0 && currentPlayers >= maxPlayers);

    final isClosed = status == 'closed';

    final color = isClosed
        ? Colors.grey
        : isFull
        ? Colors.orange
        : const Color(0xFF176B43);

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: const Color(0xFFE8F3EA),
                  child: const Icon(
                    Icons.sports_soccer,
                    color: Color(0xFF176B43),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        match['sport']?.toString() ?? 'Sports Match',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Hosted by ${match['creatorName'] ?? 'Player'}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    status.toUpperCase(),
                    style: TextStyle(
                      color: color,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            _infoRow(
              Icons.location_on_outlined,
              match['turfName']?.toString() ?? 'Turf',
            ),

            const SizedBox(height: 8),

            _infoRow(
              Icons.calendar_today_outlined,
              _formatDate(match['dateKey']?.toString()),
            ),

            const SizedBox(height: 8),

            _infoRow(
              Icons.access_time,
              '${match['startTime'] ?? '--'} - ${match['endTime'] ?? '--'}',
            ),

            const SizedBox(height: 8),

            _infoRow(
              Icons.people_outline,
              '$currentPlayers / $maxPlayers players',
            ),

            if ((match['description'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                match['description'].toString(),
                style: TextStyle(color: Colors.grey.shade700),
              ),
            ],

            const SizedBox(height: 14),

            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: maxPlayers > 0
                    ? (currentPlayers / maxPlayers).clamp(0.0, 1.0)
                    : 0,
                minHeight: 7,
                backgroundColor: Colors.grey.shade200,
                color: color,
              ),
            ),

            const SizedBox(height: 14),

            // Existing member or creator.
            if (alreadyJoined)
              Row(
                children: [
                  const Icon(
                    Icons.check_circle_outline,
                    size: 17,
                    color: Color(0xFF176B43),
                  ),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: Text(
                      'You are a member of this match',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF176B43),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      context.push('/matches/${match['id']}');
                    },
                    child: const Text('Manage'),
                  ),
                ],
              )

            // Public match: show Join only to non-members.
            else if (visibility == 'public' &&
                status == 'open' &&
                !isFull &&
                !isClosed)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _joining
                      ? null
                      : () => _joinMatch(match['id'].toString()),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF176B43),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text('Join Match'),
                ),
              )

            else if (isFull)
                const Center(
                  child: Text(
                    'Team Full',
                    style: TextStyle(
                      color: Colors.orange,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(
          icon,
          size: 17,
          color: Colors.grey.shade600,
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color: Colors.grey.shade700,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 45),
      child: Center(
        child: Column(
          children: [
            Icon(
              Icons.sports,
              size: 48,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              style: TextStyle(color: Colors.grey.shade600),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPublicMatches() {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _matchService.watchPublicMatches(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _buildEmptyState('Could not load matches.');
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(30),
              child: CircularProgressIndicator(),
            ),
          );
        }

        final matches = snapshot.data ?? [];

        if (matches.isEmpty) {
          return _buildEmptyState(
            'No public matches available right now.\n'
                'Create one and invite other players!',
          );
        }

        return Column(
          children: matches
              .map((match) => _buildMatchCard(match))
              .toList(),
        );
      },
    );
  }

  Widget _buildMyMatches() {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _matchService.watchMyMatches(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _buildEmptyState('Could not load your matches.');
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(30),
              child: CircularProgressIndicator(),
            ),
          );
        }

        final matches = snapshot.data ?? [];

        if (matches.isEmpty) {
          return _buildEmptyState(
            'You have not joined any matches yet.',
          );
        }

        return Column(
          children: matches
              .map(
                (match) => _buildMatchCard(
              match,
              isMine: true,
            ),
          )
              .toList(),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: const Color(0xFFF7F9F5),
        appBar: AppBar(
          title: const Text(
            'Find Matches',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          backgroundColor: const Color(0xFFF7F9F5),
          elevation: 0,
          bottom: const TabBar(
            labelColor: Color(0xFF176B43),
            unselectedLabelColor: Colors.grey,
            indicatorColor: Color(0xFF176B43),
            tabs: [
              Tab(text: 'Public Matches'),
              Tab(text: 'My Matches'),
            ],
          ),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _showJoinCodeDialog,
                      icon: const Icon(Icons.key),
                      label: const Text('Join by Code'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF176B43),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => context.push('/matches/create'),
                      icon: const Icon(Icons.add),
                      label: const Text('Create Match'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF176B43),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  ListView(
                    padding: const EdgeInsets.all(16),
                    children: [_buildPublicMatches()],
                  ),
                  ListView(
                    padding: const EdgeInsets.all(16),
                    children: [_buildMyMatches()],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
