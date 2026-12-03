/// Guidance & Documentation for Backend / Cloud Function Push Notification Triggers.
///
/// When the Kurichiyar Matrimony app is closed or terminated, native device push notifications
/// require a Cloud Function trigger or backend service to dispatch messages via Firebase Cloud Messaging (FCM) HTTP v1 API.
///
/// ### Required Cloud Function Triggers (Node.js / Firebase Functions v2):
///
/// 1. **Chat Messages Trigger (`onChatMessageCreated`):**
/// ```javascript
/// exports.onChatMessageCreated = functions.firestore
///   .document('chat_rooms/{roomId}/messages/{messageId}')
///   .onCreate(async (snapshot, context) => {
///     const messageData = snapshot.data();
///     const roomId = context.params.roomId;
///     // Fetch recipient UID and FCM Token from `kurichiyar_profiles` or `users`
///     // Send FCM HTTP v1 payload with `notification` and `data` blocks.
///   });
/// ```
///
/// 2. **Profile Approval Trigger (`onProfileApproved`):**
/// ```javascript
/// exports.onProfileApproved = functions.firestore
///   .document('kurichiyar_profiles/{userId}')
///   .onUpdate(async (change, context) => {
///     const before = change.before.data();
///     const after = change.after.data();
///     if (!before.is_approved && after.is_approved) {
///       // Send push notification to target user: "Your profile has been approved!"
///     }
///   });
/// ```
///
/// 3. **Interests & Match Deal Trigger (`onInterestCreated`):**
/// ```javascript
/// exports.onInterestCreated = functions.firestore
///   .document('interests/{interestId}')
///   .onCreate(async (snapshot, context) => {
///     const data = snapshot.data();
///     // Fetch target user FCM token and dispatch interest alert push notification.
///   });
/// ```
class FcmBackendTriggerGuide {
  FcmBackendTriggerGuide._();

  static const String chatMessageTriggerName = 'onChatMessageCreated';
  static const String profileApprovedTriggerName = 'onProfileApproved';
  static const String interestCreatedTriggerName = 'onInterestCreated';
}
