import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/utils/mock_data.dart';
import 'package:kurichiyar_matrimony/core/utils/legal_strings.dart';
import 'package:kurichiyar_matrimony/features/support/user_support_chat_screen.dart';
import 'package:kurichiyar_matrimony/l10n/app_localizations.dart';
import '../../core/services/biometric_auth_service.dart';
import '../../core/services/support_unread_service.dart';
import '../../core/widgets/global_feature_showcase.dart';
import '../../core/services/profile_deletion_service.dart';
import '../../core/services/update_checker.dart';
import '../../core/services/in_app_update_service.dart';
import '../auth_splash/guest_page.dart';
import '../../core/config/admin_config.dart';
import '../../core/services/support_contact_service.dart';
import '../admin/widgets/admin_feature_toggle_panel.dart';

class SettingsPage extends StatefulWidget {
  final bool showAppBar;
  const SettingsPage({super.key, this.showAppBar = true});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _isAppLockEnabled = false;
  bool _isAppLockProcessing = false;

  @override
  void initState() {
    super.initState();
    _checkAppLock();
  }

  Future<void> _checkAppLock() async {
    final enabled = await BiometricAuthService.instance.isAppLockEnabled();
    if (mounted) {
      setState(() => _isAppLockEnabled = enabled);
    }
  }

  Future<void> _toggleAppLock(bool enable) async {
    if (_isAppLockProcessing) return;
    setState(() => _isAppLockProcessing = true);

    try {
      if (enable) {
        final canCheck = await BiometricAuthService.instance.canCheckBiometrics();
        final isSupported = await BiometricAuthService.instance.isDeviceSupported();

        if (!canCheck && !isSupported) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('ഈ ഫോണിൽ ഫിംഗർപ്രിന്റ് അല്ലെങ്കിൽ സ്ക്രീൻ ലോക്ക് ലഭ്യമല്ല.'),
                backgroundColor: Colors.orange,
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
          return;
        }

        final success = await BiometricAuthService.instance.authenticate(
          localizedReason: 'ആപ്പ് ലോക്ക് സജീവമാക്കാൻ ദയവായി നിങ്ങളുടെ ഫോൺ ലോക്ക് അല്ലെങ്കിൽ വിരലടയാളം സ്ഥിരീകരിക്കുക',
        );
        if (success) {
          await BiometricAuthService.instance.setAppLockEnabled(true);
          if (mounted) {
            setState(() => _isAppLockEnabled = true);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text('ആപ്പ് ലോക്ക് വിജയകരമായി സജീവമാക്കി! (App Lock Enabled)'),
                backgroundColor: Colors.green.shade700,
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 3),
              ),
            );
          }
        } else {
          await _checkAppLock();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text('സ്ഥിരീകരണം പൂർത്തിയായില്ല (Verification not completed).'),
                backgroundColor: Colors.red.shade700,
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 2),
              ),
            );
          }
        }
      } else {
        final success = await BiometricAuthService.instance.authenticate(
          localizedReason: 'ആപ്പ് ലോക്ക് ഒഴിവാക്കാൻ ദയവായി സ്ഥിരീകരിക്കുക',
        );
        if (success) {
          await BiometricAuthService.instance.setAppLockEnabled(false);
          if (mounted) {
            setState(() => _isAppLockEnabled = false);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('ആപ്പ് ലോക്ക് ഒഴിവാക്കി (App Lock Disabled).'),
                backgroundColor: Colors.black87,
                behavior: SnackBarBehavior.floating,
                duration: Duration(seconds: 2),
              ),
            );
          }
        } else {
          await _checkAppLock();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text('സ്ഥിരീകരണം പൂർത്തിയായില്ല (Verification cancelled).'),
                backgroundColor: Colors.red.shade700,
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 2),
              ),
            );
          }
        }
      }
    } catch (e) {
      debugPrint('[SettingsPage] _toggleAppLock error: $e');
    } finally {
      if (mounted) {
        setState(() => _isAppLockProcessing = false);
      }
    }
  }

  Widget _buildLeadingIcon(IconData icon, {Color? color, Color? bgColor}) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: bgColor ?? const Color(0xFFF0F4F8),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Center(
        child: Icon(
          icon,
          size: 20,
          color: color ?? const Color(0xFF0F1E36),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: widget.showAppBar
          ? AppBar(title: Text(l10n?.settings ?? 'Settings'))
          : null,
      body: ListenableBuilder(
        listenable: MockData(),
        builder: (context, child) {
          final mockData = MockData();
          final currentUser = mockData.currentUser;
          final bool isAdmin = currentUser?.isAdmin == true ||
              currentUser?.role == 'admin' ||
              currentUser?.role == 'super_admin' ||
              AdminConfig.isSuperAdmin(
                phone: currentUser?.guardianPhone ?? currentUser?.publicDisplayNumber,
                email: currentUser?.email,
              );
          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              ListTile(
                leading: _buildLeadingIcon(Icons.language),
                title: Text(
                  l10n?.selectLanguage ?? 'App Language',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                subtitle: Text(
                  mockData.appLocale.languageCode == 'ml'
                      ? 'മലയാളം'
                      : mockData.appLocale.languageCode == 'hi'
                          ? 'हिन्दी'
                          : 'English',
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: DropdownButton<Locale>(
                  value: mockData.appLocale,
                  underline: const SizedBox(),
                  onChanged: (Locale? locale) {
                    if (locale != null) {
                      mockData.setLocale(locale);
                    }
                  },
                  items: const [
                    DropdownMenuItem(
                      value: Locale('en'),
                      child: Text('English'),
                    ),
                    DropdownMenuItem(
                      value: Locale('ml'),
                      child: Text('മലയാളം'),
                    ),
                    DropdownMenuItem(
                      value: Locale('hi'),
                      child: Text('हिन्दी'),
                    ),
                  ],
                ),
              ),
              if (isAdmin) ...[
                const Divider(height: 1, indent: 64),
                ListTile(
                  leading: _buildLeadingIcon(
                    Icons.tune,
                    color: Colors.blue.shade900,
                    bgColor: Colors.blue.shade50,
                  ),
                  title: const Text(
                    'അഡ്മിൻ കൺട്രോൾ പാനൽ (Admin Controls)',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  subtitle: const Text(
                    'ഫീച്ചർ, ആപ്പ് അപ്‌ഡേറ്റ്, ഡാറ്റ കൺട്രോൾ',
                    style: TextStyle(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                  onTap: () => AdminFeatureTogglePanel.openScreen(context),
                ),
              ],
              const Divider(height: 1, indent: 64),
              ListTile(
                leading: _buildLeadingIcon(
                  Icons.notifications_active_outlined,
                  color: mockData.notificationsEnabled ? Colors.red.shade700 : Colors.grey.shade600,
                  bgColor: mockData.notificationsEnabled ? Colors.red.shade50 : null,
                ),
                title: Text(
                  l10n?.pushNotifications ?? 'Push Notifications',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                subtitle: const Text(
                  'Receive alerts for matches, messages, and updates.',
                  style: TextStyle(fontSize: 12),
                ),
                trailing: Switch(
                  value: mockData.notificationsEnabled,
                  onChanged: (val) => mockData.toggleNotifications(val),
                  activeThumbColor: Colors.red.shade700,
                  activeTrackColor: Colors.red.shade200,
                ),
                onTap: () => mockData.toggleNotifications(!mockData.notificationsEnabled),
              ),
              const Divider(height: 1, indent: 64),
              ListTile(
                leading: _buildLeadingIcon(
                  Icons.shield_outlined,
                  color: mockData.hideProfile ? Colors.red.shade700 : Colors.grey.shade600,
                  bgColor: mockData.hideProfile ? Colors.red.shade50 : null,
                ),
                title: Text(
                  l10n?.accountPrivacy ?? 'Account Privacy',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                subtitle: const Text(
                  'Hide my profile from public searches and recommendations.',
                  style: TextStyle(fontSize: 12),
                ),
                trailing: Switch(
                  value: mockData.hideProfile,
                  onChanged: (val) => mockData.togglePrivacy(val),
                  activeThumbColor: Colors.red.shade700,
                  activeTrackColor: Colors.red.shade200,
                ),
                onTap: () => mockData.togglePrivacy(!mockData.hideProfile),
              ),
              const Divider(height: 1, indent: 64),
              ListTile(
                leading: _buildLeadingIcon(
                  Icons.fingerprint,
                  color: _isAppLockEnabled ? const Color(0xFF8C6D32) : Colors.grey.shade600,
                  bgColor: _isAppLockEnabled ? const Color(0xFFFFF9E6) : null,
                ),
                title: const Text(
                  'ആപ്പ് ലോക്ക് / ഫിംഗർപ്രിന്റ് (App Lock)',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                subtitle: const Text(
                  'ഫോൺ ഫിംഗർപ്രിന്റ് അല്ലെങ്കിൽ സ്ക്രീൻ ലോക്ക് ഉപയോഗിച്ച് ആപ്പ് സുരക്ഷിതമാക്കുക',
                  style: TextStyle(fontSize: 12),
                ),
                trailing: _isAppLockProcessing
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFD4AF37)),
                      )
                    : Switch(
                        value: _isAppLockEnabled,
                        onChanged: (val) => _toggleAppLock(val),
                        activeThumbColor: const Color(0xFFD4AF37),
                        activeTrackColor: Colors.amber.shade200,
                      ),
                onTap: _isAppLockProcessing ? null : () => _toggleAppLock(!_isAppLockEnabled),
              ),
              const Divider(height: 1, indent: 64),
              ListTile(
                leading: ValueListenableBuilder<int>(
                  valueListenable: SupportUnreadService.instance.unreadCount,
                  builder: (context, unreadCount, _) {
                    return Badge(
                      isLabelVisible: unreadCount > 0,
                      label: Text(
                        unreadCount > 99 ? '99+' : '$unreadCount',
                        style: const TextStyle(
                          fontSize: 9,
                          color: Colors.white,
                        ),
                      ),
                      backgroundColor: Colors.red,
                      alignment: AlignmentDirectional.topEnd,
                      child: _buildLeadingIcon(Icons.support_agent_outlined),
                    );
                  },
                ),
                title: Text(
                  l10n?.helpAndSupport ?? 'Help & Support',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                subtitle: ListenableBuilder(
                  listenable: SupportContactService.instance,
                  builder: (context, _) {
                    final contact = SupportContactService.instance.current;
                    return Text(
                      'സൂപ്പർ അഡ്മിൻ റിനീഷ് (Rineesh): ${contact.phone} • ${contact.email}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    );
                  },
                ),
                trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                onTap: () {
                  final user = mockData.currentUser;
                  if (user != null) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => UserSupportChatScreen(
                          userId: user.id,
                          userName: user.name,
                        ),
                      ),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Please log in to use support chat.'),
                      ),
                    );
                  }
                },
              ),
              const Divider(height: 1, indent: 64),
              ListTile(
                leading: _buildLeadingIcon(
                  Icons.system_update_outlined,
                  color: Colors.amber.shade900,
                  bgColor: Colors.amber.shade50,
                ),
                title: const Text(
                  "ആപ്പ് അപ്ഡേറ്റ് പരിശോധിക്കുക",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: const Text(
                  "ഏറ്റവും പുതിയ വെർഷൻ പരിശോധിക്കുക",
                  style: TextStyle(fontSize: 12),
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: ValueListenableBuilder<bool>(
                  valueListenable: InAppUpdateService.hasUpdateNotifier,
                  builder: (context, hasRealtimeUpdate, _) {
                    if (hasRealtimeUpdate) {
                      return const _GlowUpdateIndicator();
                    }
                    return FutureBuilder<bool>(
                      future: UpdateChecker.checkForUpdate(),
                      builder: (context, snapshot) {
                        final bool updateAvailable = snapshot.data ?? false;
                        if (!updateAvailable) {
                          return const Icon(Icons.chevron_right, color: Colors.grey);
                        }
                        return const _GlowUpdateIndicator();
                      },
                    );
                  },
                ),
                onTap: () {
                  InAppUpdateService.instance.showUpdateDialogFromSettings(context);
                },
              ),
              const Divider(height: 1, indent: 64),
              ListTile(
                leading: _buildLeadingIcon(Icons.gavel_outlined),
                title: Text(
                  l10n?.termsOfService ?? 'Terms & Conditions',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                onTap: () => openTermsPage(context),
              ),
              const Divider(height: 1, indent: 64),
              ListTile(
                leading: _buildLeadingIcon(Icons.privacy_tip_outlined),
                title: const Text(
                  'Privacy Policy (സ്വകാര്യതാ നയം)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                onTap: () => openPrivacyPage(context),
              ),
              const Divider(height: 1, indent: 64),
              ListTile(
                leading: _buildLeadingIcon(Icons.currency_rupee_outlined),
                title: const Text(
                  'Refund Policy (റിഫണ്ട് നയം)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                onTap: () => openRefundPage(context),
              ),
              const Divider(),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                child: GlobalFeatureShowcase(),
              ),
              const Divider(),
              ListTile(
                leading: _buildLeadingIcon(Icons.logout, color: Colors.red, bgColor: Colors.red.shade50),
                title: const Text(
                  'Logout',
                  style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 14),
                ),
                onTap: () async {
                  await mockData.logout();
                  if (context.mounted) {
                    Navigator.pushNamedAndRemoveUntil(
                      context,
                      '/guest',
                      (route) => false,
                    );
                  }
                },
              ),
              const Divider(height: 1, indent: 64),
              ListTile(
                leading: _buildLeadingIcon(Icons.favorite, color: Colors.pink, bgColor: Colors.pink.shade50),
                title: const Text(
                  'വിവാഹം ഉറപ്പിച്ചു / അക്കൗണ്ട് ഇല്ലാതാക്കുക',
                  style: TextStyle(
                    color: Colors.pink,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                subtitle: const Text(
                  'Marriage Fixed / Delete Account (Instant deactivation)',
                  style: TextStyle(fontSize: 12),
                ),
                trailing: const Icon(Icons.chevron_right, color: Colors.pink),
                onTap: () => _marriageFixedDeleteAccount(context),
              ),
              const Divider(height: 1, indent: 64),
              ListTile(
                leading: _buildLeadingIcon(Icons.delete_forever, color: Colors.red, bgColor: Colors.red.shade50),
                title: const Text(
                  'Delete Account',
                  style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 14),
                ),
                subtitle: const Text(
                  'Permanently delete profile and data',
                  style: TextStyle(fontSize: 12),
                ),
                trailing: const Icon(Icons.chevron_right, color: Colors.red),
                onTap: () => _confirmAndDeleteAccount(context),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmAndDeleteAccount(BuildContext context) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You must be logged in to delete your account.'),
        ),
      );
      return;
    }

    final nameController = TextEditingController();
    final passwordController = TextEditingController();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        DateTime? selectedDob;
        bool isSubmitting = false;
        String? errorMessage;

        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Confirm Account Deletion'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'This action is permanent and cannot be undone. Please verify your details to proceed.',
                      style: TextStyle(fontSize: 14, color: Colors.grey),
                    ),
                    const SizedBox(height: 16),
                    if (errorMessage != null) ...[
                      Text(
                        errorMessage!,
                        style: const TextStyle(
                          color: Colors.red,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Full Name',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ListTile(
                      title: Text(
                        selectedDob == null
                            ? 'Select Date of Birth'
                            : 'DOB: ${selectedDob!.day}/${selectedDob!.month}/${selectedDob!.year}',
                        style: TextStyle(
                          color: selectedDob == null
                              ? Colors.grey.shade600
                              : Colors.black,
                        ),
                      ),
                      trailing: const Icon(Icons.calendar_today),
                      shape: RoundedRectangleBorder(
                        side: BorderSide(color: Colors.grey.shade400),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: DateTime.now().subtract(
                            const Duration(days: 365 * 18),
                          ),
                          firstDate: DateTime(1900),
                          lastDate: DateTime.now(),
                        );
                        if (picked != null) {
                          setState(() => selectedDob = picked);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: passwordController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Current Password',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    if (isSubmitting) ...[
                      const SizedBox(height: 16),
                      const LinearProgressIndicator(),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting
                      ? null
                      : () => Navigator.pop(dialogCtx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          final enteredName = nameController.text.trim();
                          final enteredPassword = passwordController.text;

                          if (enteredName.isEmpty ||
                              selectedDob == null ||
                              enteredPassword.isEmpty) {
                            setState(
                              () => errorMessage = 'All fields are required.',
                            );
                            return;
                          }

                          // Capture context states before async operations
                          final navigator = Navigator.of(context);
                          final rootNavigator = Navigator.of(dialogCtx);
                          final messenger = ScaffoldMessenger.of(context);

                          setState(() {
                            isSubmitting = true;
                            errorMessage = null;
                          });

                          try {
                            // 1. Fetch profile data from Firestore
                            final kpDoc = await FirebaseFirestore.instance
                                .collection('kurichiyar_profiles')
                                .doc(user.uid)
                                .get();
                            Map<String, dynamic>? profile = kpDoc.data();
                            if (profile == null) {
                              final uDoc = await FirebaseFirestore.instance
                                  .collection('users')
                                  .doc(user.uid)
                                  .get();
                              profile = uDoc.data();
                            }

                            if (profile == null) {
                              setState(() {
                                isSubmitting = false;
                                errorMessage = 'Profile record not found.';
                              });
                              return;
                            }

                            final dbFullName = (profile['full_name'] as String?)
                                ?.trim();
                            final dbDobStr = profile['dob'] as String?;

                            DateTime? dbDob;
                            if (dbDobStr != null) {
                              dbDob = DateTime.tryParse(dbDobStr);
                            }

                            // Match Full Name (Case-insensitive)
                            if (dbFullName == null ||
                                dbFullName.toLowerCase() !=
                                    enteredName.toLowerCase()) {
                              setState(() {
                                isSubmitting = false;
                                errorMessage =
                                    'Verification failed: Full name does not match.';
                              });
                              return;
                            }

                            // Match DOB
                            if (dbDob == null ||
                                dbDob.year != selectedDob!.year ||
                                dbDob.month != selectedDob!.month ||
                                dbDob.day != selectedDob!.day) {
                              setState(() {
                                isSubmitting = false;
                                errorMessage =
                                    'Verification failed: Date of Birth does not match.';
                              });
                              return;
                            }

                            // 2. Re-authenticate using Password
                            try {
                              final cred = EmailAuthProvider.credential(
                                email: user.email!,
                                password: enteredPassword,
                              );
                              await user.reauthenticateWithCredential(cred);
                            } catch (_) {
                              setState(() {
                                isSubmitting = false;
                                errorMessage =
                                    'Verification failed: Incorrect password.';
                              });
                              return;
                            }

                            // 3. Execute permanent cascade account deletion across all collections
                            await ProfileDeletionService.instance
                                .deleteProfilePermanently(
                              user.uid,
                              phone: profile['phone'] ?? user.phoneNumber,
                              email: user.email,
                            );

                            rootNavigator.pop();
                            navigator.pushAndRemoveUntil(
                              MaterialPageRoute(
                                builder: (context) => const GuestScreen(),
                              ),
                              (route) => false,
                            );
                            messenger.showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Your account has been successfully deleted.',
                                ),
                                backgroundColor: Colors.red,
                              ),
                            );
                          } catch (e) {
                            setState(() {
                              isSubmitting = false;
                              errorMessage =
                                  'Error occurred during deletion: $e';
                            });
                          }
                        },
                  child: const Text('Delete Permanently'),
                ),
              ],
            );
          },
        );
      },
    ).whenComplete(() {
      nameController.dispose();
      passwordController.dispose();
    });
  }

  Future<void> _marriageFixedDeleteAccount(BuildContext context) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You must be logged in to delete your account.'),
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('വിവാഹം ഉറപ്പിച്ചു / അക്കൗണ്ട് ഇല്ലാതാക്കുക'),
        content: const Text(
          'നിങ്ങളുടെ വിവാഹം ഉറപ്പിച്ചതിൽ ഞങ്ങൾ സന്തോഷിക്കുന്നു! '
          'അക്കൗണ്ട് ഇല്ലാതാക്കിക്കഴിഞ്ഞാൽ നിങ്ങളുടെ പ്രൊഫൈൽ മറ്റുള്ളവർക്ക് ദൃശ്യമാകില്ല, ഒപ്പം എല്ലാ നോട്ടിഫിക്കേഷനുകളും നിർത്തലാക്കും. '
          'ഈ പ്രക്രിയ ഉടൻ തന്നെ നടപ്പിലാക്കാൻ ആഗ്രഹിക്കുന്നുണ്ടോ?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('അല്ല (Cancel)'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.pink),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('അതെ, ഇല്ലാതാക്കുക (Confirm)'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      final navigator = Navigator.of(context);
      final messenger = ScaffoldMessenger.of(context);

      try {
        // Permanently cascade delete user profile and all associated data
        await ProfileDeletionService.instance.deleteProfilePermanently(
          user.uid,
          phone: user.phoneNumber,
          email: user.email,
        );

        navigator.pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const GuestScreen()),
          (route) => false,
        );

        messenger.showSnackBar(
          const SnackBar(
            content: Text('അക്കൗണ്ട് വിജയകരമായി ഇല്ലാതാക്കി. ആശംസകൾ!'),
            backgroundColor: Colors.pink,
          ),
        );
      } catch (e) {
        messenger.showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }
}

/// Subtle, non-intrusive flashing/glowing light badge indicating a pending app update in Settings
class _GlowUpdateIndicator extends StatefulWidget {
  const _GlowUpdateIndicator();

  @override
  State<_GlowUpdateIndicator> createState() => _GlowUpdateIndicatorState();
}

class _GlowUpdateIndicatorState extends State<_GlowUpdateIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _glowAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _glowAnimation = Tween<double>(begin: 2.0, end: 7.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _glowAnimation,
      builder: (context, child) {
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber.shade700, width: 1),
                ),
                child: Text(
                  'New Update',
                  style: TextStyle(
                    color: Colors.amber.shade900,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Subtle flashing/glowing color light dot
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: Colors.amber.shade600,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.amber.withValues(alpha: 0.7),
                      blurRadius: _glowAnimation.value,
                      spreadRadius: _glowAnimation.value / 2,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
