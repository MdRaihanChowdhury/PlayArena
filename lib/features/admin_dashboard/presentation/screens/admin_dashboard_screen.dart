import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../turf/data/services/turf_service.dart';
import '../../../turf/domain/entities/turf.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final TurfService _turfService = TurfService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String _selectedStatus = 'pending';
  String _selectedOwnerStatus = 'pending';

  Future<void> _logout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Logout'),
          content: const Text('Are you sure you want to logout?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Logout'),
            ),
          ],
        );
      },
    );

    if (shouldLogout != true) return;

    await FirebaseAuth.instance.signOut();

    if (!mounted) return;

    context.go('/login');
  }

  Future<void> _updateOwnerStatus(
      String userId,
      String status,
      String ownerName,
      ) async {
    final action = status == 'active' ? 'activate' : 'reject';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('${_capitalize(action)} Owner?'),
          content: Text(
            'Are you sure you want to $action $ownerName\'s account?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(_capitalize(action)),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    try {
      await _firestore.collection('users').doc(userId).update({
        'accountStatus': status,
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            status == 'active'
                ? 'Owner account activated successfully.'
                : 'Owner account rejected.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update owner: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Admin Dashboard',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => setState(() {}),
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Logout',
            onPressed: _logout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: StreamBuilder<List<Turf>>(
        stream: _turfService.getAllTurfs(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text('Error loading turfs: ${snapshot.error}'),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final turfs = snapshot.data ?? [];

          final pendingCount = turfs
              .where((turf) => turf.status == 'pending')
              .length;

          final approvedCount = turfs
              .where((turf) => turf.status == 'approved')
              .length;

          final rejectedCount = turfs
              .where((turf) => turf.status == 'rejected')
              .length;

          final filteredTurfs =
          turfs.where((turf) => turf.status == _selectedStatus).toList()
            ..sort((a, b) {
              return (b.createdAt ?? DateTime(2000)).compareTo(
                a.createdAt ?? DateTime(2000),
              );
            });

          return RefreshIndicator(
            onRefresh: () async {
              setState(() {});
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Overview',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),

                Row(
                  children: [
                    Expanded(
                      child: _buildStatCard(
                        title: 'Pending',
                        count: pendingCount,
                        color: Colors.orange,
                        icon: Icons.pending_actions,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildStatCard(
                        title: 'Approved',
                        count: approvedCount,
                        color: Colors.green,
                        icon: Icons.check_circle_outline,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildStatCard(
                        title: 'Rejected',
                        count: rejectedCount,
                        color: Colors.red,
                        icon: Icons.cancel_outlined,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 28),

                // OWNER MANAGEMENT
                const Text(
                  'Owner Management',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 14),

                _buildOwnerManagement(),

                const SizedBox(height: 28),

                // TURF MANAGEMENT
                const Text(
                  'Turf Management',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 14),

                Wrap(
                  spacing: 8,
                  children: [
                    _buildFilterChip('pending', pendingCount),
                    _buildFilterChip('approved', approvedCount),
                    _buildFilterChip('rejected', rejectedCount),
                  ],
                ),

                const SizedBox(height: 16),

                if (filteredTurfs.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(
                      child: Text(
                        'No turfs found in this category.',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                  )
                else
                  ...filteredTurfs.map(_buildTurfCard),
              ],
            ),
          );
        },
      ),
    );
  }

  // ==============================
  // OWNER MANAGEMENT
  // ==============================

  Widget _buildOwnerManagement() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _firestore
          .collection('users')
          .where('role', isEqualTo: 'turf_owner')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text('Error loading owners: ${snapshot.error}'),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        final owners = snapshot.data?.docs ?? [];

        owners.sort((a, b) {
          final aDate = a.data()['createdAt'] as Timestamp?;
          final bDate = b.data()['createdAt'] as Timestamp?;

          return (bDate?.millisecondsSinceEpoch ?? 0).compareTo(
            aDate?.millisecondsSinceEpoch ?? 0,
          );
        });

        final pendingOwners = owners
            .where((doc) => doc.data()['accountStatus'] == 'pending')
            .length;

        final activeOwners = owners
            .where((doc) => doc.data()['accountStatus'] == 'active')
            .length;

        final rejectedOwners = owners
            .where((doc) => doc.data()['accountStatus'] == 'rejected')
            .length;

        final filteredOwners = owners.where((doc) {
          return doc.data()['accountStatus'] == _selectedOwnerStatus;
        }).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: _buildOwnerStat(
                    'Pending',
                    pendingOwners,
                    Colors.orange,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildOwnerStat(
                    'Active',
                    activeOwners,
                    Colors.green,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildOwnerStat(
                    'Rejected',
                    rejectedOwners,
                    Colors.red,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            Wrap(
              spacing: 8,
              children: [
                _buildOwnerFilterChip('pending', pendingOwners),
                _buildOwnerFilterChip('active', activeOwners),
                _buildOwnerFilterChip('rejected', rejectedOwners),
              ],
            ),

            const SizedBox(height: 14),

            if (filteredOwners.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    'No owner accounts found.',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              )
            else
              ...filteredOwners.map(_buildOwnerCard),
          ],
        );
      },
    );
  }

  Widget _buildOwnerStat(
      String title,
      int count,
      Color color,
      ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            count.toString(),
            style: TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOwnerFilterChip(String status, int count) {
    return ChoiceChip(
      label: Text('${_capitalize(status)} ($count)'),
      selected: _selectedOwnerStatus == status,
      onSelected: (_) {
        setState(() {
          _selectedOwnerStatus = status;
        });
      },
    );
  }

  Widget _buildOwnerCard(
      QueryDocumentSnapshot<Map<String, dynamic>> owner,
      ) {
    final data = owner.data();

    final name = data['name'] as String? ?? 'Unknown Owner';
    final email = data['email'] as String? ?? 'No email';
    final status = data['accountStatus'] as String? ?? 'pending';

    final statusColor = status == 'active'
        ? Colors.green
        : status == 'rejected'
        ? Colors.red
        : Colors.orange;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: Colors.green.withValues(alpha: 0.12),
                  child: const Icon(
                    Icons.person,
                    color: Colors.green,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        email,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.grey,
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
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _capitalize(status),
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),

            if (status == 'pending') ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        _updateOwnerStatus(
                          owner.id,
                          'rejected',
                          name,
                        );
                      },
                      icon: const Icon(Icons.close),
                      label: const Text('Reject'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        _updateOwnerStatus(
                          owner.id,
                          'active',
                          name,
                        );
                      },
                      icon: const Icon(Icons.check),
                      label: const Text('Activate'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ==============================
  // TURF MANAGEMENT
  // ==============================

  Widget _buildStatCard({
    required String title,
    required int count,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 25),
          const SizedBox(height: 12),
          Text(
            count.toString(),
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String status, int count) {
    final selected = _selectedStatus == status;

    return ChoiceChip(
      label: Text('${_capitalize(status)} ($count)'),
      selected: selected,
      onSelected: (_) {
        setState(() {
          _selectedStatus = status;
        });
      },
    );
  }

  Widget _buildTurfCard(Turf turf) {
    Color statusColor;

    switch (turf.status) {
      case 'approved':
        statusColor = Colors.green;
        break;
      case 'rejected':
        statusColor = Colors.red;
        break;
      default:
        statusColor = Colors.orange;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.all(14),
        title: Text(
          turf.name,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${turf.city}, ${turf.address}'),
              const SizedBox(height: 5),
              Text('৳${turf.pricePerHour} / hour'),
              const SizedBox(height: 8),
              Text(
                _capitalize(turf.status),
                style: TextStyle(
                  color: statusColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          context.push('/admin-turf/${turf.id}');
        },
      ),
    );
  }

  String _capitalize(String value) {
    if (value.isEmpty) return value;
    return value[0].toUpperCase() + value.substring(1);
  }
}
