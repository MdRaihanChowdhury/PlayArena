import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class NotificationService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _notifications {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('User is not logged in.');
    }

    return _firestore
        .collection('users')
        .doc(user.uid)
        .collection('notifications');
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchNotifications() {
    if (_auth.currentUser == null) {
      return const Stream.empty();
    }

    return _notifications
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  Stream<int> watchUnreadCount() {
    if (_auth.currentUser == null) {
      return Stream.value(0);
    }

    return _notifications
        .where('isRead', isEqualTo: false)
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }

  Future<void> markAsRead(String notificationId) async {
    await _notifications.doc(notificationId).update({
      'isRead': true,
      'readAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> markAllAsRead() async {
    final unreadNotifications = await _notifications
        .where('isRead', isEqualTo: false)
        .get();

    if (unreadNotifications.docs.isEmpty) return;

    final batch = _firestore.batch();

    for (final notification in unreadNotifications.docs) {
      batch.update(notification.reference, {
        'isRead': true,
        'readAt': FieldValue.serverTimestamp(),
      });
    }

    await batch.commit();
  }

  Future<void> deleteNotification(String notificationId) async {
    await _notifications.doc(notificationId).delete();
  }
}
