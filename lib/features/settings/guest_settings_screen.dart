import 'package:flutter/material.dart';
import '../../core/localization/app_strings.dart';
import 'widgets/language_selector_tile.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/services/guest_favorites_service.dart';
import '../../core/services/in_app_update_service.dart';
import '../../core/services/update_checker.dart';
import '../../core/utils/mock_data.dart';
import '../../core/widgets/universal_profile_card.dart';
import '../auth_splash/widgets/guest_auth_bottom_sheet.dart';
import '../../core/services/registration_route_helper.dart';
import '../../core/services/main_screen_access_guard.dart';
import '../../core/services/biometric_auth_service.dart';
import '../../core/services/support_contact_service.dart';

class GuestSettingsScreen extends StatefulWidget {
  final bool isModal;
  const GuestSettingsScreen({super.key, this.isModal = false});

  /// Opens the Guest Settings as a modern Bottom Sheet
  static Future<void> showAsBottomSheet(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        minChildSize: 0.5,
        builder: (_, scrollController) => Container(
          decoration: const BoxDecoration(
            color: Color(0xFFF8FAFC),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: const GuestSettingsScreen(isModal: true),
        ),
      ),
    );
  }

  @override
  State<GuestSettingsScreen> createState() => _GuestSettingsScreenState();
}

class _GuestSettingsScreenState extends State<GuestSettingsScreen> {
  bool _notificationSoundEnabled = true;
  bool _isAppLockEnabled = false;
  String _appVersion = 'v1.0.0';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final sound = prefs.getBool('guest_notification_sound_enabled') ?? true;
      final appLock = await BiometricAuthService.instance.isAppLockEnabled();
      final info = await PackageInfo.fromPlatform();

      if (mounted) {
        setState(() {
          _notificationSoundEnabled = sound;
          _isAppLockEnabled = appLock;
          _appVersion = 'v${info.version} (Build ${info.buildNumber})';
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _toggleAppLock(bool value) async {
    final reason = AppStrings.of(
      context,
      value ? 'appLockEnableReason' : 'appLockDisableReason',
    );

    final success = await BiometricAuthService.instance.authenticate(
      localizedReason: reason,
    );
    if (success) {
      await BiometricAuthService.instance.setAppLockEnabled(value);
      if (mounted) {
        setState(() => _isAppLockEnabled = value);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.of(context, value ? 'appLockEnabled' : 'appLockDisabled'),
            ),
            backgroundColor: value ? Colors.green.shade700 : Colors.black87,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } else {
      if (mounted) {
        setState(() {}); // Revert toggle visually
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppStrings.of(context, 'verificationNotCompleted')),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  Future<void> _toggleNotificationSound(bool value) async {
    setState(() {
      _notificationSoundEnabled = value;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('guest_notification_sound_enabled', value);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.of(context, value ? 'soundAlertsOn' : 'soundAlertsOff'),
            ),
            duration: const Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (_) {}
  }

  void _openLikedProfiles(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const GuestLikedProfilesScreen(),
      ),
    );
  }

  Future<void> _contactSupport(BuildContext context) async {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return ListenableBuilder(
          listenable: SupportContactService.instance,
          builder: (context, _) {
            final contact = SupportContactService.instance.current;
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      AppStrings.of(ctx, 'supportDialogTitle'),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E3A8A),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppStrings.of(ctx, 'supportDialogIntro'),
                      style: const TextStyle(fontSize: 13, color: Colors.black87),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        final Uri url = contact.whatsAppUri(
                          AppStrings.of(context, 'whatsappGreeting'),
                        );
                        if (await canLaunchUrl(url)) {
                          await launchUrl(
                            url,
                            mode: LaunchMode.externalApplication,
                          );
                        }
                      },
                      icon: const Icon(Icons.chat_outlined, color: Colors.white),
                      label: Text(
                        AppStrings.of(ctx, 'chatOnWhatsApp'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF25D366),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        final Uri url = contact.telUri;
                        if (await canLaunchUrl(url)) {
                          await launchUrl(url);
                        }
                      },
                      icon: const Icon(Icons.phone, color: Color(0xFF1E3A8A)),
                      label: Flexible(
                        child: Text(
                          AppStrings.of(ctx, 'callPhone', args: {'phone': contact.phone}),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF1E3A8A),
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        TextButton.icon(
                          onPressed: () async {
                            final uri = contact.mailtoUri;
                            if (await canLaunchUrl(uri)) {
                              await launchUrl(uri);
                            }
                          },
                          icon: const Icon(Icons.email_outlined, size: 15),
                          label: Text(
                            contact.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () async {
                            final uri = contact.websiteUri;
                            if (await canLaunchUrl(uri)) {
                              await launchUrl(
                                uri,
                                mode: LaunchMode.externalApplication,
                              );
                            }
                          },
                          icon: const Icon(Icons.language, size: 15),
                          label: Text(
                            contact.websiteDisplay,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      AppStrings.of(ctx, 'emailWebsiteInfo', args: {'email': contact.email, 'site': contact.websiteDisplay}),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black54,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _checkForUpdates(BuildContext context) async {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppStrings.of(context, 'checkingUpdates')),
        duration: const Duration(seconds: 1),
        behavior: SnackBarBehavior.floating,
      ),
    );
    await InAppUpdateService.instance.checkForUpdates(
      context,
      forceCheck: true,
      showNoUpdateToast: true,
    );
  }

  Future<void> _navigateToAuth(BuildContext context) async {
    final status = await RegistrationRouteHelper.getUserVerificationStatus();
    if (!context.mounted) return;

    if (status == 'pending' || status == 'rejected') {
      Navigator.pushNamed(context, '/waiting');
      return;
    } else if (status == 'approved') {
      await MainScreenAccessGuard.navigateIfAllowed(context);
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) =>
          const GuestAuthBottomSheet(isSignUpMode: true, isMalayalam: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
        elevation: 1,
        automaticallyImplyLeading: !widget.isModal,
        leading: widget.isModal
            ? IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                onPressed: () => Navigator.pop(context),
              )
            : null,
        title: Text(
          AppStrings.of(context, 'settings'),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListenableBuilder(
              listenable: MockData(),
              builder: (context, _) => SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildGuestHeaderCard(context),
                  const SizedBox(height: 16),
                  _buildSettingsSection(
                    title: AppStrings.of(context, 'languageLabel'),
                    children: const [LanguageSelectorTile()],
                  ),
                  const SizedBox(height: 16),
                  _buildSettingsSection(
                    title: AppStrings.of(context, 'preferencesSection'),
                    children: [
                      // Sound Toggle
                      SwitchListTile.adaptive(
                        secondary: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E3A8A).withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.volume_up_outlined,
                            color: Color(0xFF1E3A8A),
                            size: 20,
                          ),
                        ),
                        title: Text(
                          AppStrings.of(context, 'soundAlertsTitle'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                        subtitle: Text(
                          AppStrings.of(context, 'soundAlertsSub'),
                          style: const TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                        value: _notificationSoundEnabled,
                        activeTrackColor: const Color(0xFF1E3A8A),
                        onChanged: _toggleNotificationSound,
                      ),
                      const Divider(height: 1),

                      // App Lock Toggle
                      SwitchListTile.adaptive(
                        secondary: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.amber.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.fingerprint_rounded,
                            color: Colors.amber,
                            size: 20,
                          ),
                        ),
                        title: Text(
                          AppStrings.of(context, 'appLockTitle'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                        subtitle: Text(
                          AppStrings.of(context, 'appLockSub'),
                          style: const TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                        value: _isAppLockEnabled,
                        activeTrackColor: const Color(0xFF1E3A8A),
                        onChanged: _toggleAppLock,
                      ),
                      const Divider(height: 1),

                      // My Liked Profiles
                      ListenableBuilder(
                        listenable: GuestFavoritesService.instance,
                        builder: (context, _) {
                          final count =
                              GuestFavoritesService.instance.favoriteIds.length;
                          return ListTile(
                            leading: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.pink.withValues(alpha: 0.1),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.favorite_rounded,
                                color: Colors.pink,
                                size: 20,
                              ),
                            ),
                            title: Text(
                              AppStrings.of(context, 'myLikedTitle'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                              ),
                            ),
                            subtitle: Text(
                              count > 0
                                  ? AppStrings.of(context, 'likedCountSub', args: {'count': '$count'})
                                  : AppStrings.of(context, 'likedEmptySub'),
                              style: const TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (count > 0)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.pink,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      '$count',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.arrow_forward_ios_rounded,
                                  size: 16,
                                  color: Colors.grey,
                                ),
                              ],
                            ),
                            onTap: () => _openLikedProfiles(context),
                          );
                        },
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  _buildSettingsSection(
                    title: AppStrings.of(context, 'appAndSupportSection'),
                    children: [
                      // Check for updates
                      ListTile(
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.amber.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.system_update_rounded,
                            color: Colors.amber,
                            size: 20,
                          ),
                        ),
                        title: Text(
                          AppStrings.of(context, 'appUpdateTitle'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                        subtitle: Text(
                          AppStrings.of(context, 'currentVersion', args: {'version': _appVersion}),
                          style: const TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                        trailing: ValueListenableBuilder<bool>(
                          valueListenable: InAppUpdateService.hasUpdateNotifier,
                          builder: (context, hasRealtimeUpdate, _) {
                            return FutureBuilder<bool>(
                              future: UpdateChecker.checkForUpdate(),
                              builder: (context, snapshot) {
                                final hasNewUpdate =
                                    hasRealtimeUpdate || (snapshot.data ?? false);
                                return Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (hasNewUpdate) ...[
                                      Container(
                                        width: 10,
                                        height: 10,
                                        decoration: const BoxDecoration(
                                          color: Colors.amber,
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                              color: Color(0x66FFC107),
                                              blurRadius: 4,
                                              spreadRadius: 1,
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                    ],
                                    const Icon(
                                      Icons.arrow_forward_ios_rounded,
                                      size: 16,
                                      color: Colors.grey,
                                    ),
                                  ],
                                );
                              },
                            );
                          },
                        ),
                        onTap: () => _checkForUpdates(context),
                      ),
                      const Divider(height: 1),

                      // Help & Support
                      ListTile(
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.green.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.support_agent_rounded,
                            color: Colors.green,
                            size: 20,
                          ),
                        ),
                        title: Text(
                          AppStrings.of(context, 'helpAndSupportTitle'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                        subtitle: Text(
                          AppStrings.of(context, 'helpAndSupportSub'),
                          style: const TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                        trailing: const Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 16,
                          color: Colors.grey,
                        ),
                        onTap: () => _contactSupport(context),
                      ),
                      const Divider(height: 1),

                      // App Version
                      ListTile(
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.blueGrey.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.info_outline_rounded,
                            color: Colors.blueGrey,
                            size: 20,
                          ),
                        ),
                        title: Text(
                          AppStrings.of(context, 'appVersionTitle'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                        subtitle: Text(
                          _appVersion,
                          style: const TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            ),
    );
  }

  Widget _buildGuestHeaderCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1E3A8A), Color(0xFF0F172A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.person_outline_rounded,
                  color: Colors.white,
                  size: 30,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.of(context, 'guestUserTitle'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      AppStrings.of(context, 'guestUserDesc'),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _navigateToAuth(context),
              icon: const Icon(Icons.app_registration_rounded, size: 18),
              label: Text(
                AppStrings.of(context, 'registerOrLogin'),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.amber,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsSection({
    required String title,
    required List<Widget> children,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: Color(0xFF64748B),
              letterSpacing: 0.5,
            ),
          ),
        ),
        Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          elevation: 2,
          shadowColor: Colors.black12,
          clipBehavior: Clip.antiAlias,
          child: Column(children: children),
        ),
      ],
    );
  }
}

/// Dedicated Screen displaying profiles liked by the guest user.
class GuestLikedProfilesScreen extends StatelessWidget {
  const GuestLikedProfilesScreen({super.key});

  Future<void> _openAuth(BuildContext context) async {
    await RegistrationRouteHelper.handleRegisterNavigation(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
        elevation: 1,
        title: Text(
          AppStrings.of(context, 'likedProfilesTitle'),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
      ),
      body: ListenableBuilder(
        listenable: GuestFavoritesService.instance,
        builder: (context, _) {
          final likedIds = GuestFavoritesService.instance.favoriteIds;

          if (likedIds.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.pink.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.favorite_border_rounded,
                        size: 64,
                        color: Colors.pink,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      AppStrings.of(context, 'likedProfilesEmpty'),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E293B),
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppStrings.of(context, 'likedProfilesHint'),
                      style: const TextStyle(fontSize: 14, color: Colors.grey),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          // Fetch profiles matching likedIds from MockData
          final allProfiles = MockData().profiles;
          final likedProfiles =
              allProfiles.where((p) => likedIds.contains(p.id)).toList();

          if (likedProfiles.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.favorite_border, size: 64, color: Colors.grey.shade400),
                  const SizedBox(height: 12),
                  Text(
                    AppStrings.of(context, 'noLikedProfiles'),
                    style: const TextStyle(fontSize: 16, color: Colors.grey, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(vertical: 12),
            itemCount: likedProfiles.length,
            itemBuilder: (context, index) {
              final profile = likedProfiles[index];
              return UniversalProfileCard(
                profile: profile,
                isGuest: true,
                onRegisterLogin: () => _openAuth(context),
              );
            },
          );
        },
      ),
    );
  }
}
