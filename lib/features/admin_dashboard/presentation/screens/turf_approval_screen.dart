import 'package:material_ui/material_ui.dart';

import '../../../turf/data/services/turf_service.dart';
import '../../../turf/domain/entities/turf.dart';

class TurfApprovalScreen extends StatefulWidget {
  final String turfId;

  const TurfApprovalScreen({super.key, required this.turfId});

  @override
  State<TurfApprovalScreen> createState() => _TurfApprovalScreenState();
}

class _TurfApprovalScreenState extends State<TurfApprovalScreen> {
  final TurfService _turfService = TurfService();

  bool _isProcessing = false;

  Future<void> _reviewTurf(String status) async {
    final action = status == 'approved' ? 'Approve' : 'Reject';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('$action Turf?'),
          content: Text(
            'Are you sure you want to $action this turf listing?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(action),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _isProcessing = true;
    });

    try {
      await _turfService.updateTurfStatus(
        turfId: widget.turfId,
        status: status,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Turf successfully ${status.toUpperCase()}.'),
          backgroundColor:
          status == 'approved' ? Colors.green : Colors.red,
        ),
      );

      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update turf: $error'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Review Turf')),
      body: FutureBuilder<Turf?>(
        future: _turfService.getTurfById(widget.turfId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final turf = snapshot.data;

          if (turf == null) {
            return const Center(child: Text('Turf not found.'));
          }

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                turf.name,
                style: const TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),

              _buildInfo('City', turf.city),
              _buildInfo('Address', turf.address),
              _buildInfo('Description', turf.description),
              _buildInfo('Sports', turf.sports.join(', ')),
              _buildInfo('Amenities', turf.amenities.join(', ')),
              _buildInfo('Price per hour', '৳${turf.pricePerHour}'),
              _buildInfo('Opening time', turf.openingTime),
              _buildInfo('Closing time', turf.closingTime),
              _buildInfo('Owner ID', turf.ownerId),
              _buildInfo('Current status', turf.status),
              _buildInfo(
                'Submitted on',
                turf.createdAt?.toLocal().toString() ?? 'Not available',
              ),

              if (turf.images.isNotEmpty) ...[
                const SizedBox(height: 20),
                const Text(
                  'Turf Images',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 180,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: turf.images.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, index) {
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(
                          turf.images[index],
                          width: 240,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) {
                            return Container(
                              width: 240,
                              color: Colors.grey.shade200,
                              child: const Icon(Icons.broken_image),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],

              const SizedBox(height: 30),

              if (turf.status == 'pending') ...[
                SizedBox(
                  height: 50,
                  child: FilledButton.icon(
                    onPressed: _isProcessing
                        ? null
                        : () => _reviewTurf('approved'),
                    icon: const Icon(Icons.check),
                    label: const Text('Approve Turf'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.green,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 50,
                  child: OutlinedButton.icon(
                    onPressed: _isProcessing
                        ? null
                        : () => _reviewTurf('rejected'),
                    icon: const Icon(Icons.close),
                    label: const Text('Reject Turf'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                    ),
                  ),
                ),
                if (_isProcessing) ...[
                  const SizedBox(height: 16),
                  const Center(child: CircularProgressIndicator()),
                ],
              ] else
                const Text(
                  'This turf has already been reviewed.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Colors.grey,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildInfo(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value.isEmpty ? 'Not provided' : value,
            style: const TextStyle(fontSize: 15),
          ),
        ],
      ),
    );
  }
}
