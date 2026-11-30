import 'package:intl/intl.dart';
import '../../core/models/models.dart';

/// Shared Tharavadu normalization, membership checks, and time formatting for chat screens.
class TharavadChatHelpers {
  static String normalizeTharavad(String? str) {
    if (str == null) return '';
    return str
        .toLowerCase()
        .replaceAll(RegExp(r'[()[\]{}\-_,.:;/\\|]'), ' ')
        .replaceAll('panthi', '')
        .replaceAll('bandhu', '')
        .replaceAll('പന്തി', '')
        .replaceAll('ബന്ധു', '')
        .replaceAll('തറവാട്', '')
        .replaceAll('tharavadu', '')
        .replaceAll('tharavad', '')
        .replaceAll('ഗ്രൂപ്പ്', '')
        .replaceAll('group', '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static bool _matchesNormalized(String normUser, String candidate) {
    final normCandidate = normalizeTharavad(candidate);
    if (normCandidate.isEmpty) return false;
    return normUser == normCandidate ||
        normUser.contains(normCandidate) ||
        normCandidate.contains(normUser);
  }

  static bool isMemberOfClan(UserProfile? user, Clan clan) {
    if (user == null || user.id == 'guest' || user.id.isEmpty) return false;
    if (user.isAdmin) return true;

    final targetClanId = clan.id;
    if (targetClanId != 0 &&
        (user.tharavaduId == targetClanId ||
            user.motherClanId == targetClanId ||
            user.fatherClanId == targetClanId ||
            user.motherIllamId == targetClanId)) {
      return true;
    }

    final userTharavadStr = (user.motherTharavadu ??
            user.motherTharavadName ??
            user.mothersTarawad ??
            user.tharavaduName)
        .trim();
    final normUser = normalizeTharavad(userTharavadStr);
    if (normUser.isEmpty) return false;

    return _matchesNormalized(normUser, clan.name) ||
        _matchesNormalized(normUser, clan.nameMl) ||
        _matchesNormalized(normUser, clan.nameEn);
  }

  static bool isMemberOfTharavad(
    UserProfile? me, {
    required String tharavadId,
    required String tharavadName,
  }) {
    if (me == null || me.id == 'guest' || me.id.isEmpty) return false;
    if (me.isAdmin) return true;

    final target = tharavadId.trim().toLowerCase();
    if (me.motherClanId.toString() == target ||
        me.tharavaduId.toString() == target) {
      return true;
    }

    final userTharavadStr = (me.motherTharavadName ??
            me.motherTharavadu ??
            me.mothersTarawad ??
            me.tharavaduName)
        .trim();
    final normUser = normalizeTharavad(userTharavadStr);
    if (normUser.isEmpty) return false;

    return _matchesNormalized(normUser, tharavadId) ||
        _matchesNormalized(normUser, tharavadName);
  }

  static String formatMessageTime(String? dateStr) {
    if (dateStr == null) return '';
    try {
      final dt = DateTime.parse(dateStr).toLocal();
      return DateFormat('hh:mm a').format(dt);
    } catch (_) {
      return '';
    }
  }
}
