import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class PrivacySecurityScreen extends StatefulWidget {
  const PrivacySecurityScreen({super.key});

  @override
  State<PrivacySecurityScreen> createState() =>
      _PrivacySecurityScreenState();
}

class _PrivacySecurityScreenState extends State<PrivacySecurityScreen> {
  bool _isSendingReset = false;

  Future<void> _sendPasswordReset() async {
    final user = FirebaseAuth.instance.currentUser;
    final email = user?.email;

    if (email == null || email.isEmpty) {
      _showMessage('No email address is associated with this account.');
      return;
    }

    setState(() => _isSendingReset = true);

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);

      if (!mounted) return;

      _showMessage('Password reset link sent to $email');
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;

      String message;

      switch (error.code) {
        case 'invalid-email':
          message = 'The email address is invalid.';
          break;
        case 'too-many-requests':
          message = 'Too many attempts. Please try again later.';
          break;
        case 'network-request-failed':
          message = 'Check your internet connection.';
          break;
        default:
          message = 'Could not send reset email. Please try again.';
      }

      _showMessage(message);
    } catch (_) {
      if (mounted) {
        _showMessage('Something went wrong. Please try again.');
      }
    } finally {
      if (mounted) {
        setState(() => _isSendingReset = false);
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Widget _buildInfoCard({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Card(
      elevation: 0,
      color: const Color(0xFFF7F9F5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      child: ListTile(
        leading: Icon(
          icon,
          color: const Color(0xFF176B43),
          size: 25,
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(subtitle),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Privacy & Security')),
        body: const Center(child: Text('Please login again.')),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F5),
      appBar: AppBar(
        title: const Text('Privacy & Security'),
        backgroundColor: const Color(0xFFF7F9F5),
        foregroundColor: const Color(0xFF14532D),
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'ACCOUNT INFORMATION',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 12),

          StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('users')
                .doc(user.uid)
                .snapshots(),
            builder: (context, snapshot) {
              final data = snapshot.data?.data();
              final role = data?['role']?.toString() ?? 'Not available';

              return Column(
                children: [
                  _buildInfoCard(
                    icon: Icons.email_outlined,
                    title: 'Email Address',
                    subtitle: user.email ?? 'Not available',
                  ),
                  _buildInfoCard(
                    icon: Icons.person_outline_rounded,
                    title: 'Account Role',
                    subtitle: role.replaceAll('_', ' ').toUpperCase(),
                  ),
                  _buildInfoCard(
                    icon: Icons.verified_user_outlined,
                    title: 'Email Verification',
                    subtitle: user.emailVerified
                        ? 'Your email is verified'
                        : 'Your email is not verified',
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 28),

          const Text(
            'PASSWORD & SECURITY',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 12),

          Card(
            elevation: 0,
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            child: ListTile(
              leading: const Icon(
                Icons.lock_reset_rounded,
                color: Color(0xFF176B43),
                size: 26,
              ),
              title: const Text(
                'Change Password',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Receive a password reset link in your email',
              ),
              trailing: _isSendingReset
                  ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
                  : const Icon(Icons.arrow_forward_ios_rounded, size: 16),
              onTap: _isSendingReset ? null : _sendPasswordReset,
            ),
          ),

          const SizedBox(height: 28),

          const Text(
            'PRIVACY INFORMATION',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 12),

          _buildInfoCard(
            icon: Icons.storage_rounded,
            title: 'Account Data',
            subtitle:
            'Your profile information is stored securely in Firebase.',
          ),
          _buildInfoCard(
            icon: Icons.sports_soccer_rounded,
            title: 'Activity Data',
            subtitle:
            'Booking, match and tournament information is used to provide app features.',
          ),
          _buildInfoCard(
            icon: Icons.security_rounded,
            title: 'Password Protection',
            subtitle:
            'Your password is managed by Firebase Authentication. PlayArena does not display your password.',
          ),

          const SizedBox(height: 20),
          const Center(
            child: Text(
              'PLAYARENA • Privacy & Security',
              style: TextStyle(
                color: Colors.grey,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
