/// Centralized Configuration for Admin Details & Contact Info.
/// Note: Client-side role-elevation (`ensureAdminRecord`) has been removed from
/// the Main App; admin privileges must be granted strictly server-side.
class AdminConfig {
  static const String superAdminName = 'റിനീഷ് (Rineesh)';
  static const String superAdminNameMalayalam = 'റിനീഷ്';
  static const String superAdminNameEnglish = 'Rineesh';
  static const String superAdminPhone = '8129057934';
  static const String superAdminPhoneWithCode = '+918129057934';
  static const String adminPhoneNumber = '+918129057934';
  static const String formattedAdminPhone = '+91 81290 57934';
  static const String supportEmail = 'kurichar8@gmail.com';
  static const String websiteDomain = 'kurichya-matrimony.web.app';
  static const String websiteUrl = 'https://kurichya-matrimony.web.app';
  static const String adminEmail = 'kurichar8@gmail.com';

  static const List<String> superAdminPhones = [
    '8129057934',
    '+918129057934',
  ];

  /// Checks if given phone number or email belongs to the Super Admin.
  static bool isSuperAdmin({String? phone, String? email}) {
    if (phone != null && phone.trim().isNotEmpty) {
      final clean = phone.replaceAll(RegExp(r'\D'), '');
      if (clean == '8129057934' || clean == '918129057934') {
        return true;
      }
    }
    if (email != null && email.trim().isNotEmpty) {
      final cleanEmail = email.toLowerCase().trim();
      if (cleanEmail == 'kurichar8@gmail.com') return true;
    }
    return false;
  }
}
