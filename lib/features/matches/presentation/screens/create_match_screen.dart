import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/services/match_service.dart';

class CreateMatchScreen extends StatefulWidget {
  const CreateMatchScreen({super.key});

  @override
  State<CreateMatchScreen> createState() => _CreateMatchScreenState();
}

class _CreateMatchScreenState extends State<CreateMatchScreen> {
  final MatchService _matchService = MatchService();
  final TextEditingController _descriptionController =
  TextEditingController();

  List<Map<String, dynamic>> _bookings = [];

  String? _selectedBookingId;
  String _selectedSport = 'Football';
  String _visibility = 'public';
  int _maxPlayers = 10;

  bool _loadingBookings = true;
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    _loadBookings();
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadBookings() async {
    try {
      final bookings = await _matchService.getConfirmedBookings();

      if (!mounted) return;

      setState(() {
        _bookings = bookings;
        _loadingBookings = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _loadingBookings = false);

      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
        error: true,
      );
    }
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

  Future<void> _createMatch() async {
    if (_selectedBookingId == null) {
      _showMessage(
        'Please select a confirmed booking.',
        error: true,
      );
      return;
    }

    setState(() => _creating = true);

    try {
      final result = await _matchService.createMatch(
        bookingId: _selectedBookingId!,
        visibility: _visibility,
        sport: _selectedSport,
        maxPlayers: _maxPlayers,
        description: _descriptionController.text.trim(),
      );

      if (!mounted) return;

      setState(() => _creating = false);

      final roomCode = result['roomCode'] as String?;

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.check_circle, color: Colors.green),
                SizedBox(width: 10),
                Expanded(child: Text('Match Created!')),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Your match has been created successfully.',
                ),
                if (roomCode != null) ...[
                  const SizedBox(height: 20),
                  const Text(
                    'Private Room Code',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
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
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 4,
                              color: Color(0xFF176B43),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Copy room code',
                          onPressed: () {
                            Clipboard.setData(
                              ClipboardData(text: roomCode),
                            );

                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Room code copied!'),
                              ),
                            );
                          },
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
              ],
            ),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.pop(dialogContext),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF176B43),
                  foregroundColor: Colors.white,
                ),
                child: const Text('Done'),
              ),
            ],
          );
        },
      );

      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (!mounted) return;

      setState(() => _creating = false);

      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
        error: true,
      );
    }
  }

  Widget _buildSectionTitle(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBookingCard(Map<String, dynamic> booking) {
    final id = booking['id']?.toString() ?? '';
    final selected = _selectedBookingId == id;

    return GestureDetector(
      onTap: () {
        setState(() => _selectedBookingId = id);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFE8F3EA) : Colors.white,
          border: Border.all(
            color: selected
                ? const Color(0xFF176B43)
                : Colors.grey.shade300,
            width: selected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_off,
              color: const Color(0xFF176B43),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    booking['turfName']?.toString() ?? 'Turf',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${_formatDate(booking['dateKey']?.toString())}  •  '
                        '${booking['startTime'] ?? '--'} - ${booking['endTime'] ?? '--'}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.verified,
              color: Colors.green,
              size: 19,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSportDropdown() {
    return DropdownButtonFormField<String>(
      initialValue: _selectedSport,
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.sports),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        filled: true,
        fillColor: Colors.white,
      ),
      items: const [
        DropdownMenuItem(
          value: 'Football',
          child: Text('Football'),
        ),
        DropdownMenuItem(
          value: 'Cricket',
          child: Text('Cricket'),
        ),
        DropdownMenuItem(
          value: 'Badminton',
          child: Text('Badminton'),
        ),
      ],
      onChanged: (value) {
        if (value != null) {
          setState(() => _selectedSport = value);
        }
      },
    );
  }

  Widget _buildVisibilitySelector() {
    return RadioGroup<String>(
      groupValue: _visibility,
      onChanged: (value) {
        if (value != null) {
          setState(() => _visibility = value);
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Column(
          children: [
            RadioListTile<String>(
              value: 'public',
              activeColor: const Color(0xFF176B43),
              title: const Text(
                'Public Match',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Visible to all players. Anyone can join.',
              ),
              secondary: const Icon(Icons.public),
            ),
            const Divider(height: 1),
            RadioListTile<String>(
              value: 'private',
              activeColor: const Color(0xFF176B43),
              title: const Text(
                'Private Room',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Only players with your room code can join.',
              ),
              secondary: const Icon(Icons.lock_outline),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCapacityDropdown() {
    return DropdownButtonFormField<int>(
      initialValue: _maxPlayers,
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.groups),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        filled: true,
        fillColor: Colors.white,
      ),
      items: [2, 4, 6, 8, 10, 12, 14, 16, 20, 22, 30]
          .map(
            (number) => DropdownMenuItem(
          value: number,
          child: Text('$number Players'),
        ),
      )
          .toList(),
      onChanged: (value) {
        if (value != null) {
          setState(() => _maxPlayers = value);
        }
      },
    );
  }

  Widget _buildEmptyBookings() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.event_busy,
              size: 55,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 16),
            const Text(
              'No Confirmed Bookings',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'You need an approved booking before creating a match. Once the turf owner confirms your booking, you can create a match here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600),
            ),
          ],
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
          'Create Match',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFFF7F9F5),
        elevation: 0,
      ),
      body: _loadingBookings
          ? const Center(child: CircularProgressIndicator())
          : _bookings.isEmpty
          ? _buildEmptyBookings()
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionTitle(
              'Select Your Booking',
              'Choose a confirmed turf booking for this match.',
            ),
            ..._bookings.map(_buildBookingCard),

            const SizedBox(height: 20),

            _buildSectionTitle(
              'Select Sport',
              'Choose the sport you want to play.',
            ),
            _buildSportDropdown(),

            const SizedBox(height: 24),

            _buildSectionTitle(
              'Match Visibility',
              'Choose who can join your match.',
            ),
            _buildVisibilitySelector(),

            const SizedBox(height: 24),

            _buildSectionTitle(
              'Total Team Capacity',
              'Include yourself when selecting the total number of players.',
            ),
            _buildCapacityDropdown(),

            const SizedBox(height: 24),

            _buildSectionTitle(
              'Description',
              'Add optional details about your match.',
            ),
            TextField(
              controller: _descriptionController,
              maxLines: 3,
              maxLength: 200,
              decoration: InputDecoration(
                hintText:
                'Example: Friendly match. Beginners welcome!',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Colors.white,
              ),
            ),

            const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _creating ? null : _createMatch,
                icon: _creating
                    ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
                    : const Icon(Icons.add_circle_outline),
                label: Text(
                  _creating ? 'Creating...' : 'Create Match',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF176B43),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
