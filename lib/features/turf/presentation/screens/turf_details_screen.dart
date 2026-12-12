import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../booking/data/services/booking_service.dart';
import '../../data/services/turf_service.dart';
import '../../domain/entities/turf.dart';

class TurfDetailsScreen extends StatefulWidget {
  final String turfId;

  const TurfDetailsScreen({super.key, required this.turfId});

  @override
  State<TurfDetailsScreen> createState() => _TurfDetailsScreenState();
}

class _TurfDetailsScreenState extends State<TurfDetailsScreen> {
  late final Future<Turf?> _turfFuture;

  final BookingService _bookingService = BookingService();
  final ScrollController _scrollController = ScrollController();

  Stream<List<Map<String, dynamic>>>? _locksStream;
  String? _locksStreamDateKey;

  DateTime _selectedDate = DateTime.now();
  String? _selectedStartTime;
  bool _bookingInProgress = false;

  @override
  void initState() {
    super.initState();
    _turfFuture = TurfService().getTurfById(widget.turfId);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  String _dateKey(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  Stream<List<Map<String, dynamic>>> _getLocksStream(String turfId) {
    final dateKey = _dateKey(_selectedDate);

    if (_locksStream == null || _locksStreamDateKey != dateKey) {
      _locksStreamDateKey = dateKey;
      _locksStream = _bookingService.watchAvailableLocks(
        turfId: turfId,
        date: _selectedDate,
      );
    }

    return _locksStream!;
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  int _toMinutes(String value) {
    final parts = value.split(':');
    return int.parse(parts[0]) * 60 + int.parse(parts[1]);
  }

  bool _isSlotLocked(
      String startTime,
      int durationHours,
      Set<String> lockedSlots,
      ) {
    final start = _toMinutes(startTime);

    for (var i = 0; i < durationHours; i++) {
      final segment = start + i * 60;
      final hour = (segment ~/ 60).toString().padLeft(2, '0');
      final minute = (segment % 60).toString().padLeft(2, '0');

      if (lockedSlots.contains('$hour:$minute')) {
        return true;
      }
    }

    return false;
  }

  Future<void> _openTurfLocation(Turf turf) async {
    final location = turf.locationUrl.trim();

    late final Uri mapsUri;

    if (location.isNotEmpty) {
      final parsedUri = Uri.tryParse(location);

      if (parsedUri != null &&
          (parsedUri.scheme == 'https' || parsedUri.scheme == 'http') &&
          parsedUri.host.isNotEmpty) {
        mapsUri = parsedUri;
      } else {
        mapsUri = Uri.https(
          'www.google.com',
          '/maps/search/',
          {
            'api': '1',
            'query': location,
          },
        );
      }
    } else {
      mapsUri = Uri.https(
        'www.google.com',
        '/maps/search/',
        {
          'api': '1',
          'query': '${turf.address}, ${turf.city}',
        },
      );
    }

    try {
      final opened = await launchUrl(
        mapsUri,
        mode: LaunchMode.externalApplication,
      );

      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open Google Maps.'),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open Google Maps.'),
        ),
      );
    }
  }

  Future<void> _selectDate() async {
    final today = DateTime.now();

    final selected = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(today.year, today.month, today.day),
      lastDate: today.add(const Duration(days: 90)),
    );

    if (selected != null && mounted) {
      setState(() {
        _selectedDate = selected;
        _selectedStartTime = null;
        _locksStream = null;
        _locksStreamDateKey = null;
      });
    }
  }

  Future<void> _bookTurf(Turf turf, String endTime) async {
    if (_selectedStartTime == null || _bookingInProgress) return;

    final totalPrice = turf.pricePerHour * turf.slotDurationHours;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm Booking'),
        content: Text(
          'Turf: ${turf.name}\n'
              'Date: ${_formatDate(_selectedDate)}\n'
              'Time: $_selectedStartTime - $endTime\n'
              'Duration: ${turf.slotDurationHours} hour(s)\n'
              'Price: ৳$totalPrice',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _bookingInProgress = true);

    try {
      await _bookingService.createBooking(
        turfId: turf.id,
        date: _selectedDate,
        startTime: _selectedStartTime!,
        endTime: endTime,
        price: totalPrice,
      );

      if (!mounted) return;

      setState(() => _selectedStartTime = null);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Booking request sent successfully!'),
          backgroundColor: Color(0xFF176B43),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.toString().replaceFirst('Exception: ', ''),
          ),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _bookingInProgress = false);
      }
    }
  }

  Widget _buildImage(Turf turf) {
    if (turf.images.isEmpty || turf.images.first.isEmpty) {
      return Container(
        height: 230,
        width: double.infinity,
        color: const Color(0xFF176B43),
        child: const Icon(
          Icons.sports_soccer,
          size: 90,
          color: Colors.white,
        ),
      );
    }

    return Image.network(
      turf.images.first,
      height: 230,
      width: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return Container(
          height: 230,
          color: const Color(0xFF176B43),
          child: const Icon(
            Icons.sports,
            size: 90,
            color: Colors.white,
          ),
        );
      },
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: Color(0xFF17251D),
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String title, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 20,
            color: const Color(0xFF176B43),
          ),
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
                const SizedBox(height: 3),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF17251D),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSlotLegend({
    required Color color,
    required Color borderColor,
    required String label,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            border: Border.all(color: borderColor),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Colors.grey.shade700,
          ),
        ),
      ],
    );
  }

  Widget _buildBookingSection(Turf turf) {
    final isClosedDay = turf.closedDays.contains(_selectedDate.weekday);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('Book this Turf'),
        InkWell(
          onTap: _selectDate,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_month,
                  color: Color(0xFF176B43),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _formatDate(_selectedDate),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                const Icon(Icons.keyboard_arrow_down),
              ],
            ),
          ),
        ),
        const SizedBox(height: 15),
        if (isClosedDay)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: const Color(0xFFFCE8E8),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'This turf is closed on the selected day.',
              style: TextStyle(
                color: Color(0xFFB42318),
                fontWeight: FontWeight.w600,
              ),
            ),
          )
        else
          StreamBuilder<List<Map<String, dynamic>>>(
            stream: _getLocksStream(turf.id),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Text('Could not load booking slots.');
              }

              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(15),
                    child: CircularProgressIndicator(),
                  ),
                );
              }

              final lockedSlots = (snapshot.data ?? [])
                  .map((lock) => lock['startTime'] as String?)
                  .whereType<String>()
                  .toSet();

              final slots = _bookingService.generateSlots(
                openingTime: turf.openingTime,
                closingTime: turf.closingTime,
                slotDurationHours: turf.slotDurationHours,
              );

              final now = DateTime.now();
              final isToday = _selectedDate.year == now.year &&
                  _selectedDate.month == now.month &&
                  _selectedDate.day == now.day;

              bool isPastSlot(String startTime) {
                if (!isToday) return false;

                final parts = startTime.split(':');
                final slotTime = DateTime(
                  now.year,
                  now.month,
                  now.day,
                  int.parse(parts[0]),
                  int.parse(parts[1]),
                );

                return !slotTime.isAfter(now);
              }

              final selectableSlots = slots.where((slot) {
                final start = slot['startTime']!;

                return !_isSlotLocked(
                  start,
                  turf.slotDurationHours,
                  lockedSlots,
                ) &&
                    !isPastSlot(start);
              }).toList();

              final selectedSlot = selectableSlots.where(
                    (slot) => slot['startTime'] == _selectedStartTime,
              );

              final canRequestBooking =
                  selectedSlot.isNotEmpty && !_bookingInProgress;

              if (slots.isEmpty) {
                return const Text(
                  'No bookable slots are available for this schedule.',
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Select a ${turf.slotDurationHours}-hour slot',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF17251D),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Price: ৳${turf.pricePerHour * turf.slotDurationHours} '
                        'for ${turf.slotDurationHours} hour(s)',
                    style: const TextStyle(
                      color: Color(0xFF176B43),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 14,
                    runSpacing: 8,
                    children: [
                      _buildSlotLegend(
                        color: const Color(0xFFEAF4EC),
                        borderColor: const Color(0xFF176B43),
                        label: 'Available',
                      ),
                      _buildSlotLegend(
                        color: const Color(0xFFFCE8E8),
                        borderColor: const Color(0xFFD92D20),
                        label: 'Booked',
                      ),
                      _buildSlotLegend(
                        color: const Color(0xFFEDEFF2),
                        borderColor: const Color(0xFF98A2B3),
                        label: 'Past time',
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: slots.map((slot) {
                      final start = slot['startTime']!;
                      final end = slot['endTime']!;

                      final isBooked = _isSlotLocked(
                        start,
                        turf.slotDurationHours,
                        lockedSlots,
                      );

                      final isPast = isPastSlot(start);
                      final isUnavailable = isBooked || isPast;

                      final selected =
                          _selectedStartTime == start && !isUnavailable;

                      final backgroundColor = isBooked
                          ? const Color(0xFFFCE8E8)
                          : isPast
                          ? const Color(0xFFEDEFF2)
                          : selected
                          ? const Color(0xFFB7F34A)
                          : const Color(0xFFEAF4EC);

                      final foregroundColor = isBooked
                          ? const Color(0xFFB42318)
                          : isPast
                          ? const Color(0xFF667085)
                          : const Color(0xFF176B43);

                      return ChoiceChip(
                        label: Text(
                          '$start - $end${isBooked ? ' • Booked' : ''}',
                        ),
                        selected: selected,
                        onSelected: isUnavailable
                            ? null
                            : (value) {
                          setState(() {
                            _selectedStartTime = value ? start : null;
                          });
                        },
                        backgroundColor: backgroundColor,
                        selectedColor: const Color(0xFFB7F34A),
                        disabledColor: backgroundColor,
                        side: BorderSide(
                          color: isBooked
                              ? const Color(0xFFE7A6A6)
                              : isPast
                              ? const Color(0xFFD0D5DD)
                              : selected
                              ? const Color(0xFF176B43)
                              : const Color(0xFFB7DCC2),
                        ),
                        labelStyle: TextStyle(
                          color: foregroundColor,
                          fontWeight: FontWeight.w700,
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: !canRequestBooking
                          ? null
                          : () {
                        _bookTurf(
                          turf,
                          selectedSlot.first['endTime']!,
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF176B43),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                      ),
                      child: _bookingInProgress
                          ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                          : const Text(
                        'Request Booking',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Booked slots are unavailable while a booking request is '
                        'pending or confirmed.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Your booking will remain pending until the turf owner responds.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              );
            },
          ),
      ],
    );
  }

  Widget _buildDetails(Turf turf) {
    if (turf.status != 'approved') {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'This turf is currently unavailable.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];

    final closedDays = turf.closedDays
        .where((day) => day >= 1 && day <= 7)
        .map((day) => weekdays[day - 1])
        .toList();

    return ListView(
      key: const PageStorageKey<String>('turf-details-list'),
      controller: _scrollController,
      padding: const EdgeInsets.only(bottom: 30),
      children: [
        _buildImage(turf),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                turf.name,
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF17251D),
                ),
              ),
              const SizedBox(height: 10),

              // Tap the address to open Google Maps.
              InkWell(
                onTap: () => _openTurfLocation(turf),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 19,
                        color: Color(0xFF176B43),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${turf.address}, ${turf.city}',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey.shade700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Open in Google Maps',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF176B43),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.open_in_new,
                        size: 16,
                        color: Color(0xFF176B43),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF4EC),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.payments_outlined,
                      color: Color(0xFF176B43),
                      size: 25,
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Price per hour',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      '৳${turf.pricePerHour}',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF176B43),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 25),

              _buildSectionTitle('About this turf'),
              Text(
                turf.description.isEmpty
                    ? 'No description available.'
                    : turf.description,
                style: TextStyle(
                  height: 1.5,
                  fontSize: 14,
                  color: Colors.grey.shade700,
                ),
              ),
              const SizedBox(height: 25),

              _buildSectionTitle('Available Sports'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: turf.sports.map((sport) {
                  return Chip(
                    label: Text(sport),
                    backgroundColor: const Color(0xFFEAF4EC),
                    labelStyle: const TextStyle(
                      color: Color(0xFF176B43),
                      fontWeight: FontWeight.w600,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 25),

              _buildSectionTitle('Amenities'),
              if (turf.amenities.isEmpty)
                const Text('No amenities information available.')
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: turf.amenities.map((amenity) {
                    return Chip(
                      avatar: const Icon(
                        Icons.check_circle_outline,
                        size: 17,
                        color: Color(0xFF176B43),
                      ),
                      label: Text(amenity),
                    );
                  }).toList(),
                ),
              const SizedBox(height: 25),

              _buildSectionTitle('Opening Hours'),
              _buildInfoRow(
                Icons.access_time,
                'Opening time',
                turf.openingTime,
              ),
              _buildInfoRow(
                Icons.schedule,
                'Closing time',
                turf.closingTime,
              ),
              _buildInfoRow(
                Icons.timelapse,
                'Booking duration',
                '${turf.slotDurationHours} hour(s)',
              ),
              _buildInfoRow(
                Icons.event_busy,
                'Weekly closing days',
                closedDays.isEmpty ? 'None' : closedDays.join(', '),
              ),
              const SizedBox(height: 25),

              _buildBookingSection(turf),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F5),
      appBar: AppBar(
        title: const Text(
          'Turf Details',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: Color(0xFF17251D),
          ),
        ),
        backgroundColor: const Color(0xFFF7F9F5),
      ),
      body: FutureBuilder<Turf?>(
        future: _turfFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(
                color: Color(0xFF176B43),
              ),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not load turf details.\n${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final turf = snapshot.data;

          if (turf == null) {
            return const Center(
              child: Text('Turf not found.'),
            );
          }

          return _buildDetails(turf);
        },
      ),
    );
  }
}