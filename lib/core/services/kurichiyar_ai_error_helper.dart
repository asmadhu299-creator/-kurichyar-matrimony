import 'dart:async';
import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import '../backend/canonical_identity.dart';

class KurichiyarAiRequestFailure implements Exception {
  const KurichiyarAiRequestFailure(this.code, this.message);
  final String code;
  final String message;
  @override
  String toString() => 'KurichiyarAiRequestFailure($code): $message';
}

String aiErrorMessage(String code) => switch (code) {
  'not-found' => 'AI സേവനം ലഭ്യമല്ല. പിന്നീട് വീണ്ടും ശ്രമിക്കൂ.',
  'unauthenticated' => 'AI ഉപയോഗിക്കാൻ ആദ്യം സൈൻ ഇൻ ചെയ്യുക.',
  'unavailable' => 'ഇപ്പോൾ നെറ്റ്‌വർക്ക്/AI സേവനം ലഭ്യമല്ല. വീണ്ടും ശ്രമിക്കൂ.',
  'deadline-exceeded' => 'മറുപടി ലഭിക്കാൻ വൈകി. വീണ്ടും ശ്രമിക്കൂ.',
  'failed-precondition' => 'AI സേവനം ഇപ്പോൾ തയ്യാറല്ല. പിന്നീട് ശ്രമിക്കൂ.',
  'permission-denied' => 'ഈ അഭ്യർത്ഥനയ്ക്ക് അനുമതിയില്ല.',
  _ => 'AI മറുപടി ഇപ്പോൾ ലഭ്യമല്ല. ദയവായി വീണ്ടും ശ്രമിക്കൂ.',
};

bool isAiUnavailable(Object error) =>
    error is TimeoutException ||
    error is SocketException ||
    error is http.ClientException ||
    (error is KurichiyarAiRequestFailure &&
        const {'not-found', 'unavailable', 'deadline-exceeded', 'internal'}
            .contains(error.code));

Future<String?> ownQuickAnswer(String query) async {
  final q = query.toLowerCase();
  final approval = (q.contains('അപ്രൂവൽ') && q.contains('സ്റ്റാറ്റസ്')) ||
      (q.contains('approval') && q.contains('status'));
  final group = (q.contains('ഗ്രൂപ്പ്') && q.contains('ഏതാണ്')) ||
      q.contains('my group');
  if (!approval && !group) return null;
  final email = FirebaseAuth.instance.currentUser?.email;
  if (!CanonicalIdentity.isRealEmail(email)) return null;
  final uid = CanonicalIdentity.resolveEmailUid(email: email);
  if (uid.isEmpty) return null;
  final snap = await FirebaseFirestore.instance
      .collection('kurichiyar_profiles')
      .doc(uid)
      .get(const GetOptions(source: Source.cache));
  final data = snap.data();
  if (!snap.exists || data == null) return null;
  if (approval) {
    final status = (data['approval_status'] ?? '').toString().toLowerCase();
    if (status == 'approved' || data['is_approved'] == true || data['isApproved'] == true) {
      return 'നിങ്ങളുടെ അക്കൗണ്ട് അംഗീകരിച്ചിട്ടുണ്ട്.';
    }
    if (status == 'rejected' || data['is_rejected'] == true) {
      return 'നിങ്ങളുടെ അക്കൗണ്ട് അംഗീകരിച്ചിട്ടില്ല. സഹായത്തിന് അഡ്മിനെ ബന്ധപ്പെടൂ.';
    }
    return 'നിങ്ങളുടെ അക്കൗണ്ട് പരിശോധനയിലാണ്.';
  }
  final raw = (data['group'] ?? data['group_name'] ?? data['father_category'] ?? '')
      .toString().trim().toLowerCase();
  if (raw == 'പന്തി' || raw == 'panthi' || raw == 'pandi') return 'നിങ്ങളുടെ ഗ്രൂപ്പ് പന്തിയാണ്.';
  if (raw == 'ബന്ധു' || raw == 'bandhu') return 'നിങ്ങളുടെ ഗ്രൂപ്പ് ബന്ധുവാണ്.';
  return null;
}
