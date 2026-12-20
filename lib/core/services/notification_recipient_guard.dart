import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import '../utils/mock_data.dart';

/// Rejects notification dispatches whose sender and recipient resolve to the
/// same account, including auth UID/email-derived UID aliases.
class NotificationRecipientGuard {
  NotificationRecipientGuard._();

  static Future<bool> isSelfNotification({
    String? actorUid,
    String? actorEmail,
    String? recipientUid,
    String? recipientEmail,
    Map<String, dynamic>? recipientProfile,
  }) async {
    final authUser =
        Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;
    final currentProfile = MockData().currentUser;
    final actorIds = <String>{};
    final recipientIds = <String>{};
    final actorEmails = <String>{};
    final recipientEmails = <String>{};

    void addIdentity(
      Set<String> ids,
      Set<String> emails, {
      String? uid,
      String? email,
      Map<String, dynamic>? data,
    }) {
      for (final key in [
        uid,
        data?['id']?.toString(),
        data?['uid']?.toString(),
        data?['auth_uid']?.toString(),
        data?['user_id']?.toString(),
        data?['email_uid']?.toString(),
      ]) {
        final value = (key ?? '').trim().toLowerCase();
        if (value.isNotEmpty) {
          ids.add(value);
          if (value.contains('@')) emails.add(value);
        }
      }
      for (final key in [
        email,
        data?['email']?.toString(),
        data?['real_email']?.toString(),
        data?['email_address']?.toString(),
        data?['email_uid']?.toString(),
      ]) {
        final value = (key ?? '').trim().toLowerCase();
        if (value.contains('@')) {
          emails.add(value);
          ids.add(value); // Email-derived UID.
        }
      }
    }

    addIdentity(actorIds, actorEmails,
        uid: actorUid, email: actorEmail, data: currentProfile?.rawProfileData);
    addIdentity(actorIds, actorEmails,
        uid: authUser?.uid, email: authUser?.email);
    addIdentity(actorIds, actorEmails,
        uid: currentProfile?.id, email: currentProfile?.email);
    addIdentity(recipientIds, recipientEmails,
        uid: recipientUid, email: recipientEmail, data: recipientProfile);

    if (Firebase.apps.isNotEmpty) {
      final db = FirebaseFirestore.instance;
      for (final id in {...actorIds, ...recipientIds}) {
        if (id.contains('@')) continue;
        for (final collection in const ['kurichiyar_profiles', 'users']) {
          try {
            final snap = await db.collection(collection).doc(id).get();
            final data = snap.data();
            if (data == null) continue;
            if (actorIds.contains(id)) {
              addIdentity(actorIds, actorEmails, uid: id, data: data);
            }
            if (recipientIds.contains(id)) {
              addIdentity(recipientIds, recipientEmails, uid: id, data: data);
            }
          } catch (_) {
            // Identity can still be compared using supplied IDs and emails.
          }
        }
      }
    }

    return actorIds.intersection(recipientIds).isNotEmpty ||
        actorEmails.intersection(recipientEmails).isNotEmpty;
  }
}
