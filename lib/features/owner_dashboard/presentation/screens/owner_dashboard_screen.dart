import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../auth/data/services/auth_service.dart';
import '../../../turf/data/services/turf_service.dart';
import '../../../turf/domain/entities/turf.dart';
import '../../../notifications/data/services/notification_service.dart';

class OwnerDashboardScreen extends StatelessWidget {
  const OwnerDashboardScreen({super.key});

  FirebaseFirestore get _firestore => FirebaseFirestore.instance;

  Future<void> _logout(BuildContext context) async {
    await AuthService().logout();

    if (context.mounted) {
      context.go('/login');
    }
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
      case 'active':
        return Colors.green;
      case 'rejected':
      case 'suspended':
        return Colors.red;
      default:
        return Colors.orange;
    }
  }

  Widget _buildVerificationStatus() {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const SizedBox.shrink();
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _firestore.collection('users').doc(user.uid).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || !snapshot.data!.exists) {
          return const SizedBox.shrink();
        }

        final data = snapshot.data!.data();
        final status =
        (data?['accountStatus'] ?? 'pending').toString().toLowerCase();

        final isApproved = status == 'active' || status == 'approved';
        final isRejected = status == 'rejected' || status == 'suspended';

        final color = _statusColor(status);
        final title = isApproved
            ? 'Account Verified'
            : isRejected
            ? 'Account Not Active'
            : 'Verification Pending';

        final message = isApproved
            ? 'Your owner account is verified. You can manage your sports facilities.'
            : isRejected
            ? 'Your owner account is not currently active. Please contact support.'
            : 'Your turf owner account is awaiting administrator verification. '
            'You can submit your facility, but it must be approved before '
            'players can book it.';

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    isApproved
                        ? Icons.verified
                        : isRejected
                        ? Icons.error_outline
                        : Icons.hourglass_top,
                    color: color,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(message),
            ],
          ),
        );
      },
    );
  }

  Widget _metricCard(
      String title,
      String value,
      IconData icon,
      Color color,
      ) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 25),
              const SizedBox(height: 12),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.grey,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBusinessOverview() {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Text('Please log in to view your business overview.');
    }

    return StreamBuilder<List<Turf>>(
      stream: TurfService().getOwnerTurfs(),
      builder: (context, turfSnapshot) {
        final totalTurfs = turfSnapshot.data?.length ?? 0;

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _firestore
              .collection('bookings')
              .where('ownerId', isEqualTo: user.uid)
              .snapshots(),
          builder: (context, bookingSnapshot) {
            if (bookingSnapshot.connectionState == ConnectionState.waiting &&
                !bookingSnapshot.hasData) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              );
            }

            if (bookingSnapshot.hasError) {
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Could not load business overview: ${bookingSnapshot.error}',
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              );
            }

            final bookings = bookingSnapshot.data?.docs ?? [];

            final pendingBookings = bookings.where((doc) {
              return (doc.data()['status'] ?? '')
                  .toString()
                  .toLowerCase() ==
                  'pending';
            }).length;

            final confirmedDocs = bookings.where((doc) {
              return (doc.data()['status'] ?? '')
                  .toString()
                  .toLowerCase() ==
                  'confirmed';
            }).toList();

            final confirmedBookings = confirmedDocs.length;

            final confirmedValue = confirmedDocs.fold<double>(
              0,
                  (total, doc) {
                final price = doc.data()['price'];
                if (price is num) {
                  return total + price.toDouble();
                }
                return total;
              },
            );

            return Column(
              children: [
                Row(
                  children: [
                    _metricCard(
                      'Total Turfs',
                      turfSnapshot.hasError ? '--' : '$totalTurfs',
                      Icons.business,
                      AppTheme.primaryColor,
                    ),
                    const SizedBox(width: 10),
                    _metricCard(
                      'Pending Bookings',
                      '$pendingBookings',
                      Icons.hourglass_top,
                      Colors.orange,
                    ),
                  ],
                ),
                Row(
                  children: [
                    _metricCard(
                      'Confirmed Bookings',
                      '$confirmedBookings',
                      Icons.event_available,
                      Colors.green,
                    ),
                    const SizedBox(width: 10),
                    _metricCard(
                      'Confirmed Value',
                      '৳${confirmedValue.toStringAsFixed(0)}',
                      Icons.payments_outlined,
                      Colors.blue,
                    ),
                  ],
                ),
                if (turfSnapshot.hasError)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Could not load turf count.',
                      style: TextStyle(color: Colors.red, fontSize: 12),
                    ),
                  ),
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    'Confirmed value is based on booking prices, not verified payments.',
                    style: TextStyle(color: Colors.grey, fontSize: 11),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildTurfCard(Turf turf) {
    final statusColor = _statusColor(turf.status);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.business,
                  color: AppTheme.primaryColor,
                  size: 25,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    turf.name,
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
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    turf.status.toUpperCase(),
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.location_on_outlined, size: 17),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    '${turf.address}, ${turf.city}',
                    style: const TextStyle(color: Colors.grey),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.sports, size: 17),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    turf.sports.join(', '),
                    style: const TextStyle(color: Colors.grey),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '৳${turf.pricePerHour} / hour',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: AppTheme.primaryColor,
              ),
            ),
            if (turf.status == 'pending') ...[
              const SizedBox(height: 10),
              const Text(
                'Your turf is waiting for administrator approval.',
                style: TextStyle(color: Colors.orange, fontSize: 12),
              ),
            ],
            if (turf.status == 'rejected') ...[
              const SizedBox(height: 10),
              const Text(
                'This turf was not approved. Please contact support.',
                style: TextStyle(color: Colors.red, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMyTurfs() {
    return StreamBuilder<List<Turf>>(
      stream: TurfService().getOwnerTurfs(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(30),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Could not load your turfs: ${snapshot.error}',
                style: const TextStyle(color: Colors.red),
              ),
            ),
          );
        }

        final turfs = snapshot.data ?? [];

        if (turfs.isEmpty) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                children: [
                  Icon(
                    Icons.business_outlined,
                    size: 45,
                    color: Colors.grey.shade500,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'No turfs added yet',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Add your first sports facility to get started.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            ),
          );
        }

        return Column(children: turfs.map(_buildTurfCard).toList());
      },
    );
  }

  Widget _featureTile(
      BuildContext context,
      IconData icon,
      String title,
      String subtitle, {
        VoidCallback? onTap,
      }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: AppTheme.primaryColor, size: 28),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }

  Widget _buildNotificationButton(BuildContext context) {
    return StreamBuilder<int>(
      stream: NotificationService().watchUnreadCount(),
      builder: (context, snapshot) {
        final unreadCount = snapshot.data ?? 0;

        return IconButton(
          tooltip: 'Notifications',
          onPressed: () => context.push('/notifications'),
          icon: Stack(
            clipBehavior: Clip.none,
            children: [
              const Icon(Icons.notifications_outlined, size: 27),
              if (unreadCount > 0)
                Positioned(
                  right: -7,
                  top: -5,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    constraints: const BoxConstraints(
                      minWidth: 17,
                      minHeight: 17,
                    ),
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      unreadCount > 99 ? '99+' : '$unreadCount',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Owner Dashboard',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          _buildNotificationButton(context),
          IconButton(
            onPressed: () => _logout(context),
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Welcome to PlayArena!',
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(height: 18),
            _buildVerificationStatus(),
            const SizedBox(height: 25),
            const Text(
              'Business Overview',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            _buildBusinessOverview(),
            const SizedBox(height: 25),
            const Text(
              'Owner Features',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 15),
            _featureTile(
              context,
              Icons.add_business,
              'Add Turf',
              'Register your sports facility',
              onTap: () => context.push('/add-turf'),
            ),
            _featureTile(
              context,
              Icons.calendar_month,
              'Manage Bookings',
              'View and manage reservation requests',
              onTap: () => context.push('/owner-bookings'),
            ),
            _featureTile(
              context,
              Icons.schedule,
              'Manage Time Slots',
              'Set opening hours, slot duration and weekly closing days',
              onTap: () => context.push('/owner-time-slots'),
            ),
            const SizedBox(height: 18),
            const Text(
              'My Turfs',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            _buildMyTurfs(),
          ],
        ),
      ),
    );
  }
}
