import '../../../core/backend/canonical_identity.dart';
import '../../../core/models/user_profile.dart';
import 'tharavadu_group_access.dart';
import 'tharavadu_group_repository.dart';

class TharavaduGroupMessageService {
  TharavaduGroupMessageService(this.repo, this.user);
  final TharavaduGroupRepository repo;
  final UserProfile user;

  Future<void> send({
    required String type,
    String text = '',
    String? mediaUrl,
    String? thumbnailUrl,
    String? fileName,
    int? durationSec,
    int? fileSizeBytes,
    Map<String, dynamic>? replyTo,
    bool announcementOnly = false,
    Set<String> mutedUids = const {},
    String? messageId,
  }) async {
    final uid = CanonicalIdentity.resolveEmailUid(
      email: user.email,
      fallbackUid: user.id,
      rawData: user.rawProfileData,
    );
    if (!TharavaduGroupAccess.canOpen(user, user) || mutedUids.contains(uid)) {
      throw StateError('നിങ്ങളുടെ അക്കൗണ്ടിൽ സന്ദേശം അയയ്ക്കാൻ അനുമതിയില്ല.');
    }
    if (announcementOnly && !user.isAdmin) {
      throw StateError('ഈ ഗ്രൂപ്പിൽ അഡ്മിൻമാർക്ക് മാത്രമേ സന്ദേശം അയയ്ക്കാനാകൂ.');
    }
    await repo.send({
      'sender_uid': uid,
      'sender_name': user.name,
      'sender_photo_url': user.photoUrl,
      'type': type,
      'text': text,
      'media_url': mediaUrl,
      'thumbnail_url': thumbnailUrl,
      'file_name': fileName,
      'duration_sec': durationSec,
      'file_size_bytes': fileSizeBytes,
      'reply_to': replyTo,
    }, messageId: messageId);
  }
}
