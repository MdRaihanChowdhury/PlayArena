import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart' as geo;

import '../../../turf/data/services/turf_service.dart';
import '../../../turf/domain/entities/turf.dart';
import '../../../notifications/data/services/notification_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TurfService _turfService = TurfService();
  final NotificationService _notificationService = NotificationService();
  final TextEditingController searchController = TextEditingController();

  late final Stream<List<Turf>> _turfsStream;
  late final Stream<int> _unreadCountStream;

  final geo.Geocoding _geocoding = geo.Geocoding();

  int selectedCategory = 0;

  String _currentLocation = 'Getting location...';
  bool _isLoadingLocation = false;

  final List<String> categories = [
    'All',
    'Football',
    'Cricket',
    'Badminton',
    'Basketball',
  ];

  @override
  void initState() {
    super.initState();
    _turfsStream = _turfService.getApprovedTurfs();
    _unreadCountStream = _notificationService.watchUnreadCount();
    _getCurrentLocation();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> _getCurrentLocation() async {
    if (_isLoadingLocation) return;

    setState(() {
      _isLoadingLocation = true;
      _currentLocation = 'Getting location...';
    });

    try {
      // Check whether device GPS is enabled.
      final serviceEnabled =
      await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        if (!mounted) return;
        setState(() {
          _currentLocation = 'Turn on GPS';
        });
        return;
      }

      // Check location permission.
      LocationPermission permission =
      await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        if (!mounted) return;
        setState(() {
          _currentLocation = 'Location permission denied';
        });
        return;
      }

      if (permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        setState(() {
          _currentLocation = 'Enable location in Settings';
        });
        return;
      }

      // Get current GPS position.
      debugPrint('PLAYARENA: Requesting GPS location...');

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 30),
        ),
      );

      debugPrint(
        'PLAYARENA: GPS SUCCESS - '
            'Lat: ${position.latitude}, '
            'Lng: ${position.longitude}',
      );

      // Show coordinates immediately.
      if (!mounted) return;

      setState(() {
        _currentLocation =
        '${position.latitude.toStringAsFixed(4)}, '
            '${position.longitude.toStringAsFixed(4)}';
      });

      // Convert coordinates into a readable address.
      try {
        debugPrint('PLAYARENA: Starting reverse geocoding...');

        final placemarks =
        await _geocoding.placemarkFromCoordinates(
          position.latitude,
          position.longitude,
        );

        debugPrint(
          'PLAYARENA: GEOCODING SUCCESS - '
              '${placemarks.length} placemark(s) found',
        );

        if (placemarks.isNotEmpty) {
          final place = placemarks.first;

          final List<String?> locationParts = [
            place.subLocality,
            place.locality,
            place.subAdministrativeArea,
            place.administrativeArea,
            place.country,
          ];

          final List<String> formattedLocation =
          locationParts
              .whereType<String>()
              .map((part) => part.trim())
              .where((part) => part.isNotEmpty)
              .toSet()
              .toList();

          if (!mounted) return;

          if (formattedLocation.isNotEmpty) {
            setState(() {
              _currentLocation = formattedLocation.join(', ');
            });
          }
        }
      } catch (e, stackTrace) {
        debugPrint('PLAYARENA: GEOCODING ERROR - $e');
        debugPrintStack(stackTrace: stackTrace);

        // Coordinates are already displayed.
      }
    } on LocationServiceDisabledException catch (e) {
      debugPrint('PLAYARENA: GPS DISABLED - $e');

      if (!mounted) return;
      setState(() {
        _currentLocation = 'Turn on GPS';
      });
    } catch (e, stackTrace) {
      debugPrint('PLAYARENA: LOCATION ERROR - $e');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;
      setState(() {
        _currentLocation = 'Location error: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingLocation = false;
        });
      }
    }
  }

  List<Turf> _filterTurfs(List<Turf> turfs) {
    final query = searchController.text.trim().toLowerCase();

    return turfs.where((turf) {
      final category = categories[selectedCategory];

      final matchesCategory = category == 'All' ||
          turf.sports.any(
                (sport) =>
            sport.toLowerCase() == category.toLowerCase(),
          );

      final searchableText = [
        turf.name,
        turf.address,
        turf.city,
        turf.description,
        ...turf.sports,
      ].join(' ').toLowerCase();

      return matchesCategory && searchableText.contains(query);
    }).toList();
  }

  Color _sportColor(Turf turf) {
    final sport =
    turf.sports.isNotEmpty ? turf.sports.first.toLowerCase() : '';

    if (sport.contains('football')) return const Color(0xFF176B43);
    if (sport.contains('cricket')) return const Color(0xFF285B87);
    if (sport.contains('badminton')) return const Color(0xFF8A5A24);
    if (sport.contains('basketball')) return const Color(0xFF70458A);

    return const Color(0xFF176B43);
  }

  IconData _sportIcon(Turf turf) {
    final sport =
    turf.sports.isNotEmpty ? turf.sports.first.toLowerCase() : '';

    if (sport.contains('football')) return Icons.sports_soccer;
    if (sport.contains('cricket')) return Icons.sports_cricket;
    if (sport.contains('badminton')) return Icons.sports_tennis;
    if (sport.contains('basketball')) return Icons.sports_basketball;

    return Icons.sports;
  }

  Widget _buildTurfImage(Turf turf) {
    if (turf.images.isNotEmpty && turf.images.first.isNotEmpty) {
      return Image.network(
        turf.images.first,
        width: double.infinity,
        height: 112,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _imagePlaceholder(turf),
      );
    }

    return _imagePlaceholder(turf);
  }

  Widget _imagePlaceholder(Turf turf) {
    return Container(
      height: 112,
      width: double.infinity,
      color: _sportColor(turf),
      child: Center(
        child: Icon(_sportIcon(turf), size: 55, color: Colors.white),
      ),
    );
  }

  Widget _buildNotificationButton() {
    return StreamBuilder<int>(
      stream: _unreadCountStream,
      initialData: 0,
      builder: (context, snapshot) {
        final unreadCount = snapshot.data ?? 0;

        return IconButton(
          tooltip: 'Notifications',
          onPressed: () => context.push('/notifications'),
          icon: Stack(
            clipBehavior: Clip.none,
            children: [
              const Icon(
                Icons.notifications_none_rounded,
                size: 28,
                color: Color(0xFF176B43),
              ),
              if (unreadCount > 0)
                Positioned(
                  right: -8,
                  top: -7,
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: 18,
                      minHeight: 18,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red.shade600,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: const Color(0xFFF7F9F5),
                        width: 1.5,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        unreadCount > 99 ? '99+' : unreadCount.toString(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PLAYARENA',
                  style: TextStyle(
                    fontSize: 13,
                    letterSpacing: 2.5,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF176B43),
                  ),
                ),
                SizedBox(height: 7),
                Text(
                  'Find your game.',
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF17251D),
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'Book. Play. Compete.',
                  style: TextStyle(fontSize: 13, color: Colors.grey),
                ),
              ],
            ),
          ),
          _buildNotificationButton(),
          IconButton(
            onPressed: () => context.go('/profile'),
            tooltip: 'My Profile',
            icon: const Icon(
              Icons.person_outline_rounded,
              size: 28,
              color: Color(0xFF176B43),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
      child: Container(
        height: 54,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE7ECE6)),
        ),
        child: TextField(
          controller: searchController,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Search turfs, locations or sports...',
            hintStyle: TextStyle(
              fontSize: 13,
              color: Colors.grey.shade500,
            ),
            prefixIcon: const Icon(
              Icons.search_rounded,
              color: Color(0xFF176B43),
            ),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 17),
          ),
        ),
      ),
    );
  }

  Widget _buildLocation() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 10, 20, 18),
      child: GestureDetector(
        onTap: _getCurrentLocation,
        child: Row(
          children: [
            const Icon(
              Icons.location_on_rounded,
              color: Color(0xFF176B43),
              size: 18,
            ),
            const SizedBox(width: 5),
            Text(
              'Your location',
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 12,
              ),
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                _currentLocation,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF17251D),
                ),
              ),
            ),
            const SizedBox(width: 5),
            if (_isLoadingLocation)
              const SizedBox(
                height: 14,
                width: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              const Icon(
                Icons.refresh_rounded,
                size: 16,
                color: Color(0xFF176B43),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategories() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            'Explore Sports',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: Color(0xFF17251D),
            ),
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 42,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            scrollDirection: Axis.horizontal,
            itemCount: categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 9),
            itemBuilder: (context, index) {
              final selected = selectedCategory == index;

              return GestureDetector(
                onTap: () => setState(() {
                  selectedCategory = index;
                }),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 17),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected
                        ? const Color(0xFF176B43)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: selected
                          ? const Color(0xFF176B43)
                          : const Color(0xFFE7ECE6),
                    ),
                  ),
                  child: Text(
                    categories[index],
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? Colors.white
                          : const Color(0xFF536158),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(String title, String action) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 27, 20, 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: Color(0xFF17251D),
            ),
          ),
          GestureDetector(
            onTap: () => context.go('/explore'),
            child: Text(
              action,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFF176B43),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTurfList(List<Turf> turfs) {
    if (turfs.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: Text('No approved turfs found.')),
      );
    }

    return SizedBox(
      height: 225,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        scrollDirection: Axis.horizontal,
        itemCount: turfs.length,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          final turf = turfs[index];

          return GestureDetector(
            onTap: () => context.push('/turf/${turf.id}'),
            child: Container(
              width: 255,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(19),
                border: Border.all(color: const Color(0xFFE7ECE6)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(19),
                    ),
                    child: Stack(
                      children: [
                        _buildTurfImage(turf),
                        Positioned(
                          top: 12,
                          left: 12,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              turf.sports.isEmpty
                                  ? 'Sports facility'
                                  : turf.sports.join(', '),
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF176B43),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          turf.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF17251D),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on_outlined,
                              size: 13,
                              color: Colors.grey,
                            ),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(
                                '${turf.address}, ${turf.city}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Colors.grey,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 9),
                        Text(
                          '৳${turf.pricePerHour} / hour',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF176B43),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMatchCard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xFF173F2D),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(
                  Icons.groups_rounded,
                  color: Color(0xFFB7F34A),
                  size: 28,
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Open Matches',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Find players. Build your team.',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const Text(
              'Got a team? Need more players?',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 5),
            const Text(
              'Create a match or join one happening near you.',
              style: TextStyle(color: Colors.white70, fontSize: 11),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 42,
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => context.push('/matches'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFB7F34A),
                  foregroundColor: const Color(0xFF173F2D),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Explore Matches',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTournamentCard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xFF263D68),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(
                  Icons.emoji_events_rounded,
                  color: Color(0xFFB7F34A),
                  size: 28,
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tournaments',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Compete. Win. Get recognized.',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Text(
              'Ready to compete?',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 5),
            const Text(
              'Join a tournament or organize your own.',
              style: TextStyle(color: Colors.white70, fontSize: 11),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 42,
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => context.push('/tournaments'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFB7F34A),
                  foregroundColor: const Color(0xFF173F2D),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Explore Tournaments',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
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
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              _buildSearchBar(),
              _buildLocation(),
              _buildCategories(),
              _buildSectionHeader('Featured Turfs', 'See all'),
              StreamBuilder<List<Turf>>(
                stream: _turfsStream,
                builder: (context, snapshot) {
                  if (snapshot.connectionState ==
                      ConnectionState.waiting) {
                    return const SizedBox(
                      height: 225,
                      child: Center(
                        child: CircularProgressIndicator(),
                      ),
                    );
                  }

                  if (snapshot.hasError) {
                    return Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        'Could not load turfs: ${snapshot.error}',
                      ),
                    );
                  }

                  final allTurfs = snapshot.data ?? [];
                  final filteredTurfs = _filterTurfs(allTurfs);

                  return _buildTurfList(filteredTurfs);
                },
              ),
              _buildSectionHeader('Find Players & Matches', 'Explore'),
              _buildMatchCard(),
              _buildSectionHeader('Compete with Others', 'Explore'),
              _buildTournamentCard(),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 25, 20, 5),
                child: Center(
                  child: Text(
                    'Made for the love of sports.',
                    style: TextStyle(
                      color: Colors.grey.shade500,
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
