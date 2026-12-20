// Utility functions to detect and sanitize auto-generated / synthetic dummy emails
// (such as phone-prefixed 8606415175@auth.kurichiyar.com).

/// Checks whether an email address is an auto-generated / synthetic dummy email
/// created for internal Firebase Auth phone-sign-in instead of a real user email.
bool isSyntheticEmail(String? email) {
  if (email == null) return false;
  final e = email.trim().toLowerCase();
  if (e.isEmpty) return false;

  // Phone-prefixed auth domains (e.g. 8606415175@auth.kurichiyar.com, 9876543210@phone.kurichiyar.com)
  if (e.contains('@auth.kurichiyar.com') || e.contains('@phone.kurichiyar.com')) {
    return true;
  }

  // Legacy synthetic matrimony / agent placeholder domains
  if (e.contains('@kurichiyarmatrimony.in') || e.contains('@agent.kurichiyarmatrimony.')) {
    return true;
  }

  // Placeholder emails under kurichiyar.com (except official admin/support)
  if (e.contains('@kurichiyar.com')) {
    if (e.startsWith('admin@') || e.startsWith('support@')) {
      return false;
    }
    return true;
  }

  return false;
}

/// Returns a clean, user-facing email address, or an empty string if it is
/// null, empty, or an auto-generated dummy email.
String getSafeEmail(dynamic email) {
  if (email == null) return '';
  final str = email.toString().trim();
  if (isSyntheticEmail(str)) return '';
  return str;
}
