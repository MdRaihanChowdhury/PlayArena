import 'package:material_ui/material_ui.dart';

import '../../data/services/turf_service.dart';
import '../../domain/entities/turf.dart';

class TurfDetailsScreen extends StatefulWidget {
  final String turfId;

  const TurfDetailsScreen({
    super.key,
    required this.turfId,
  });

  @override
  State<TurfDetailsScreen> createState() => _TurfDetailsScreenState();
}

class _TurfDetailsScreenState extends State<TurfDetailsScreen> {
  late final Future<Turf?> _turfFuture;

  @override
  void initState() {
    super.initState();
    _turfFuture = TurfService().getTurfById(widget.turfId);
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
          width: double.infinity,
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

    return ListView(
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
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    size: 19,
                    color: Color(0xFF176B43),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${turf.address}, ${turf.city}',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ),
                ],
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
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                        ),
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
              const SizedBox(height: 15),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F3EF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: Color(0xFF176B43),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Online booking will be available in the next update.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF536158),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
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
