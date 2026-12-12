import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/services/turf_service.dart';
import '../../domain/entities/turf.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final TurfService _turfService = TurfService();

  late final Stream<List<Turf>> _turfsStream;

  final TextEditingController _searchController = TextEditingController();

  String _selectedSport = 'All';

  final List<String> _sports = [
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
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Turf> _filterTurfs(List<Turf> turfs) {
    final query = _searchController.text.trim().toLowerCase();

    return turfs.where((turf) {
      final sportMatches = _selectedSport == 'All' ||
          turf.sports.any(
                (sport) => sport.toLowerCase() == _selectedSport.toLowerCase(),
          );

      final searchableText = [
        turf.name,
        turf.address,
        turf.city,
        turf.description,
        ...turf.sports,
      ].join(' ').toLowerCase();

      final searchMatches = searchableText.contains(query);

      return sportMatches && searchMatches;
    }).toList();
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

  Color _sportColor(Turf turf) {
    final sport = turf.sports.isNotEmpty
        ? turf.sports.first.toLowerCase()
        : '';

    if (sport.contains('football')) {
      return const Color(0xFF176B43);
    }

    if (sport.contains('cricket')) {
      return const Color(0xFF285B87);
    }

    if (sport.contains('badminton')) {
      return const Color(0xFF8A5A24);
    }

    if (sport.contains('basketball')) {
      return const Color(0xFF70458A);
    }

    return const Color(0xFF176B43);
  }

  IconData _sportIcon(Turf turf) {
    final sport = turf.sports.isNotEmpty
        ? turf.sports.first.toLowerCase()
        : '';

    if (sport.contains('football')) {
      return Icons.sports_soccer;
    }

    if (sport.contains('cricket')) {
      return Icons.sports_cricket;
    }

    if (sport.contains('badminton')) {
      return Icons.sports_tennis;
    }

    if (sport.contains('basketball')) {
      return Icons.sports_basketball;
    }

    return Icons.sports;
  }

  Widget _buildTurfImage(Turf turf) {
    if (turf.images.isNotEmpty && turf.images.first.isNotEmpty) {
      return Image.network(
        turf.images.first,
        width: double.infinity,
        height: 145,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return _buildImagePlaceholder(turf);
        },
      );
    }

    return _buildImagePlaceholder(turf);
  }

  Widget _buildImagePlaceholder(Turf turf) {
    return Container(
      width: double.infinity,
      height: 145,
      color: _sportColor(turf),
      child: Center(
        child: Icon(
          _sportIcon(turf),
          size: 65,
          color: Colors.white,
        ),
      ),
    );
  }

  Widget _buildTurfCard(Turf turf) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFE7ECE6),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          context.push('/turf/${turf.id}');
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(18),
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
                        vertical: 6,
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
                          color: Color(0xFF176B43),
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    turf.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF17251D),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Tap this location row to open Google Maps.
                  InkWell(
                    onTap: () => _openTurfLocation(turf),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 17,
                            color: Colors.grey.shade600,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              '${turf.address}, ${turf.city}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 5),
                          const Icon(
                            Icons.open_in_new,
                            size: 14,
                            color: Color(0xFF176B43),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 13),
                  Row(
                    children: [
                      Text(
                        '৳${turf.pricePerHour}',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF176B43),
                        ),
                      ),
                      Text(
                        ' / hour',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const Spacer(),
                      const Text(
                        'View details',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF176B43),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.arrow_forward_rounded,
                        size: 16,
                        color: Color(0xFF176B43),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSportFilters() {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        scrollDirection: Axis.horizontal,
        itemCount: _sports.length,
        separatorBuilder: (_, _) => const SizedBox(width: 9),
        itemBuilder: (context, index) {
          final sport = _sports[index];
          final selected = _selectedSport == sport;

          return ChoiceChip(
            label: Text(sport),
            selected: selected,
            selectedColor: const Color(0xFF176B43),
            labelStyle: TextStyle(
              color: selected ? Colors.white : Colors.black87,
              fontWeight: FontWeight.w600,
            ),
            onSelected: (_) {
              setState(() {
                _selectedSport = sport;
              });
            },
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F5),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F9F5),
        title: const Text(
          'Explore Turfs',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: Color(0xFF17251D),
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search turf, location or sport...',
                prefixIcon: const Icon(
                  Icons.search,
                  color: Color(0xFF176B43),
                ),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          _buildSportFilters(),
          Expanded(
            child: StreamBuilder<List<Turf>>(
              stream: _turfsStream,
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
                        'Could not load turfs.\n${snapshot.error}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }

                final allTurfs = snapshot.data ?? [];
                final turfs = _filterTurfs(allTurfs);

                if (allTurfs.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(25),
                      child: Text(
                        'No approved turfs available yet.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFF536158),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  );
                }

                if (turfs.isEmpty) {
                  return const Center(
                    child: Text('No turfs match your search.'),
                  );
                }

                return ListView(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                  children: [
                    Text(
                      '${turfs.length} turfs found',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF17251D),
                      ),
                    ),
                    const SizedBox(height: 14),
                    ...turfs.map(_buildTurfCard),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}