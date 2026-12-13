import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../turf/data/services/turf_service.dart';
import '../../../turf/domain/entities/turf.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() =>
      _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final TurfService _turfService = TurfService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String _selectedStatus = 'pending';
  String _selectedOwnerStatus = 'pending';
  String _selectedPlayerStatus = 'active';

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

  // ==============================
  // CONFIRMATION DIALOG
  // ==============================

  Future<bool> _confirmAction({
    required String title,
    required String message,
    required String action,
    bool destructive = false,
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
            FilledButton(
              style: destructive
                  ? FilledButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              )
                  : null,
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(action),
            ),
          ],
        );
      },
    );

    return result == true;
  }

  void _showMessage(String message, {bool error = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? Colors.red : null,
      ),
    );
  }

  // ==============================
  // USER ACCOUNT MANAGEMENT
  // ==============================

  Future<void> _updateAccountStatus({
    required String userId,
    required String name,
    required String role,
    required String status,
  }) async {
    if (userId == FirebaseAuth.instance.currentUser?.uid) {
      _showMessage('You cannot change your own admin account.',
          error: true);
      return;
    }

    final isOwner = role == 'turf_owner';

    String action;
    String message;

    if (status == 'active') {
      action = isOwner ? 'Activate' : 'Unban';
      message = 'Are you sure you want to activate $name\'s account?';
    } else if (status == 'rejected') {
      action = 'Reject';
      message = 'Are you sure you want to reject $name\'s account?';
    } else {
      action = 'Ban';
      message = 'Are you sure you want to ban $name\'s account?';
    }

    final confirmed = await _confirmAction(
      title: '$action Account?',
      message: message,
      action: action,
      destructive: status != 'active',
    );

    if (!confirmed) return;

    try {
      await _firestore.collection('users').doc(userId).update({
        'accountStatus': status,
      });

      if (status == 'active') {
        _showMessage(
          isOwner
              ? 'Owner account activated successfully.'
              : 'Player account unbanned successfully.',
        );
      } else if (status == 'rejected') {
        _showMessage('Owner account rejected.');
      } else {
        _showMessage(
          '${isOwner ? 'Owner' : 'Player'} account banned successfully.',
        );
      }
    } catch (error) {
      _showMessage('Failed to update account: $error', error: true);
    }
  }

  // ==============================
  // TURF REMOVAL
  // ==============================

  Future<void> _removeTurf(Turf turf) async {
    final confirmed = await _confirmAction(
      title: 'Remove Turf?',
      message:
      'Are you sure you want to remove "${turf.name}"?\n\n'
          'This turf will no longer be visible to players. '
          'Existing booking and history records will remain.',
      action: 'Remove',
      destructive: true,
    );

    if (!confirmed) return;

    try {
      final adminUid = FirebaseAuth.instance.currentUser?.uid;

      if (adminUid == null) {
        _showMessage('Admin session not found.', error: true);
        return;
      }

      await _firestore.collection('turfs').doc(turf.id).update({
        'status': 'removed',
        'removedAt': FieldValue.serverTimestamp(),
        'removedBy': adminUid,
      });

      _showMessage('Turf removed successfully.');
    } catch (error) {
      _showMessage('Failed to remove turf: $error', error: true);
    }
  }

  // ==============================
  // MAIN DASHBOARD
  // ==============================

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
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final turfs = snapshot.data ?? [];

          final pendingCount =
              turfs.where((t) => t.status == 'pending').length;

          final approvedCount =
              turfs.where((t) => t.status == 'approved').length;

          final rejectedCount =
              turfs.where((t) => t.status == 'rejected').length;

          final removedCount =
              turfs.where((t) => t.status == 'removed').length;

          final filteredTurfs = turfs
              .where((turf) => turf.status == _selectedStatus)
              .toList()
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

                // PLAYER MANAGEMENT
                const Text(
                  'Player Management',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 14),
                _buildPlayerManagement(),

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
                  runSpacing: 8,
                  children: [
                    _buildFilterChip('pending', pendingCount),
                    _buildFilterChip('approved', approvedCount),
                    _buildFilterChip('rejected', rejectedCount),
                    _buildFilterChip('removed', removedCount),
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
  // PLAYER MANAGEMENT
  // ==============================

  Widget _buildPlayerManagement() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _firestore
          .collection('users')
          .where('role', isEqualTo: 'player')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Text('Error loading players: ${snapshot.error}');
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        final players = snapshot.data?.docs ?? [];

        players.sort((a, b) {
          final aDate = a.data()['createdAt'] as Timestamp?;
          final bDate = b.data()['createdAt'] as Timestamp?;

          return (bDate?.millisecondsSinceEpoch ?? 0).compareTo(
            aDate?.millisecondsSinceEpoch ?? 0,
          );
        });

        final activeCount = players
            .where((doc) => doc.data()['accountStatus'] == 'active')
            .length;

        final bannedCount = players
            .where((doc) => doc.data()['accountStatus'] == 'banned')
            .length;

        final filteredPlayers = players.where((doc) {
          return doc.data()['accountStatus'] == _selectedPlayerStatus;
        }).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: _buildOwnerStat(
                    'Active',
                    activeCount,
                    Colors.green,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildOwnerStat(
                    'Banned',
                    bannedCount,
                    Colors.red,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            Wrap(
              spacing: 8,
              children: [
                _buildPlayerFilterChip('active', activeCount),
                _buildPlayerFilterChip('banned', bannedCount),
              ],
            ),

            const SizedBox(height: 14),

            if (filteredPlayers.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    'No player accounts found.',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              )
            else
              ...filteredPlayers.map(_buildPlayerCard),
          ],
        );
      },
    );
  }

  Widget _buildPlayerFilterChip(String status, int count) {
    return ChoiceChip(
      label: Text('${_capitalize(status)} ($count)'),
      selected: _selectedPlayerStatus == status,
      onSelected: (_) {
        setState(() {
          _selectedPlayerStatus = status;
        });
      },
    );
  }

  Widget _buildPlayerCard(
      QueryDocumentSnapshot<Map<String, dynamic>> player,
      ) {
    final data = player.data();

    final name = data['name'] as String? ?? 'Unknown Player';
    final email = data['email'] as String? ?? 'No email';
    final status = data['accountStatus'] as String? ?? 'active';

    final isBanned = status == 'banned';
    final statusColor = isBanned ? Colors.red : Colors.green;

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
                  backgroundColor:
                  Colors.green.withValues(alpha: 0.12),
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
                _buildStatusBadge(status, statusColor),
              ],
            ),

            const SizedBox(height: 12),

            SizedBox(
              width: double.infinity,
              child: isBanned
                  ? OutlinedButton.icon(
                onPressed: () {
                  _updateAccountStatus(
                    userId: player.id,
                    name: name,
                    role: 'player',
                    status: 'active',
                  );
                },
                icon: const Icon(Icons.lock_open),
                label: const Text('Unban Player'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.green,
                ),
              )
                  : FilledButton.icon(
                onPressed: () {
                  _updateAccountStatus(
                    userId: player.id,
                    name: name,
                    role: 'player',
                    status: 'banned',
                  );
                },
                icon: const Icon(Icons.block),
                label: const Text('Ban Player'),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ),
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

        final bannedOwners = owners
            .where((doc) => doc.data()['accountStatus'] == 'banned')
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
                    'Banned',
                    bannedOwners,
                    Colors.red,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildOwnerFilterChip('pending', pendingOwners),
                _buildOwnerFilterChip('active', activeOwners),
                _buildOwnerFilterChip('rejected', rejectedOwners),
                _buildOwnerFilterChip('banned', bannedOwners),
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
        : status == 'banned' || status == 'rejected'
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
                  backgroundColor:
                  Colors.green.withValues(alpha: 0.12),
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
                _buildStatusBadge(status, statusColor),
              ],
            ),

            const SizedBox(height: 14),

            if (status == 'pending')
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        _updateAccountStatus(
                          userId: owner.id,
                          name: name,
                          role: 'turf_owner',
                          status: 'rejected',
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
                        _updateAccountStatus(
                          userId: owner.id,
                          name: name,
                          role: 'turf_owner',
                          status: 'active',
                        );
                      },
                      icon: const Icon(Icons.check),
                      label: const Text('Activate'),
                    ),
                  ),
                ],
              )
            else if (status == 'active')
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    _updateAccountStatus(
                      userId: owner.id,
                      name: name,
                      role: 'turf_owner',
                      status: 'banned',
                    );
                  },
                  icon: const Icon(Icons.block),
                  label: const Text('Ban Owner'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                  ),
                ),
              )
            else if (status == 'banned')
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      _updateAccountStatus(
                        userId: owner.id,
                        name: name,
                        role: 'turf_owner',
                        status: 'active',
                      );
                    },
                    icon: const Icon(Icons.lock_open),
                    label: const Text('Unban Owner'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.green,
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }

  // ==============================
  // STATUS BADGE
  // ==============================

  Widget _buildStatusBadge(String status, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        _capitalize(status),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 12,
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
      case 'removed':
        statusColor = Colors.grey;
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
              if (turf.status == 'approved') ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _removeTurf(turf),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Remove Turf'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                    ),
                  ),
                ),
              ],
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
