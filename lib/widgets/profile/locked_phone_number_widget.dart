import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/backend/canonical_identity.dart';
import '../../core/models/models.dart';
import '../../core/providers/unlocked_contacts_provider.dart';
import '../../core/services/cloud_functions_service.dart';
import '../../core/services/verified_entitlement_registry.dart';
import '../../core/utils/mock_data.dart';
import '../../features/subscriptions/subscription_page.dart';

/// Displays only the contact value returned by the authorized server endpoint.
/// Active Premium users can unlock at no additional charge.
class LockedPhoneNumberWidget extends StatefulWidget {
  final String targetUserId;
  // Retained for source compatibility. Contact data is never read from this value.
  final String? phoneNumber;
  final bool? isAlreadyUnlocked;
  final String? label;
  final bool compact;
  final TextStyle? textStyle;
  final Color? buttonColor;

  const LockedPhoneNumberWidget({
    super.key,
    required this.targetUserId,
    this.phoneNumber,
    this.isAlreadyUnlocked,
    this.label,
    this.compact = false,
    this.textStyle,
    this.buttonColor,
  });

  @override
  State<LockedPhoneNumberWidget> createState() =>
      _LockedPhoneNumberWidgetState();
}

class _LockedPhoneNumberWidgetState extends State<LockedPhoneNumberWidget> {
  String? _serverPhone;
  bool _loading = true;
  bool _unlocking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final user = FirebaseAuth.instance.currentUser;
      if (user != null && !user.isAnonymous) {
        context.read<UnlockedContactsProvider>().fetchUnlockedContacts(user.uid);
      }
      _refreshContact();
    });
  }

  Future<void> _refreshContact() async {
    setState(() => _loading = true);
    final phone = await CloudFunctionsService.instance
        .getMaskedOrUnlockedContact(targetUserId: widget.targetUserId);
    if (!mounted) return;
    setState(() {
      _serverPhone = phone;
      _loading = false;
    });
  }

  String _normalizeWhatsAppNumber(String phone) {
    var digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('91') && digits.length == 12) {
      digits = digits.substring(2);
    }
    return digits.length == 10 ? '91$digits' : digits;
  }

  Future<void> _openWhatsApp(String phone) async {
    final normalized = _normalizeWhatsAppNumber(phone);
    if (normalized.length < 11) return;
    final uri = Uri.https('wa.me', '/$normalized');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  bool _isOwnProfile(User? authUser, UserProfile? mockUser) {
    final authCanonical = CanonicalIdentity.resolveEmailUid(
      email: authUser?.email,
      fallbackUid: authUser?.uid,
    );
    final target = widget.targetUserId.trim();
    final targetEmail = CanonicalIdentity.normalizeEmail(target);
    return (authUser?.uid.isNotEmpty == true && authUser!.uid == target) ||
        (CanonicalIdentity.isRealEmail(authCanonical) &&
            CanonicalIdentity.normalizeEmail(authCanonical) == targetEmail) ||
        (mockUser?.id.trim().isNotEmpty == true && mockUser!.id.trim() == target);
  }

  Future<void> _upgrade() async {
    final me = MockData().currentUser;
    if (me == null || me.id == 'guest') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to upgrade to Premium.')),
      );
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => SubscriptionPage(currentUser: me)),
    );
    if (mounted) await _refreshContact();
  }

  Future<void> _unlock() async {
    if (_unlocking) return;
    final authUser = FirebaseAuth.instance.currentUser;
    final me = MockData().currentUser;
    final ownProfile = _isOwnProfile(authUser, me);
    if (!ownProfile && (me == null || !VerifiedEntitlementRegistry.isActiveFor(me))) {
      await _upgrade();
      return;
    }
    if (ownProfile) {
      await _refreshContact();
      return;
    }
    if (authUser == null || authUser.isAnonymous) {
      await _upgrade();
      return;
    }

    setState(() => _unlocking = true);
    final provider = context.read<UnlockedContactsProvider>();
    final unlocked = await provider.unlockContact(
      currentUserId: authUser.uid,
      targetUserId: widget.targetUserId,
    );
    if (!mounted) return;
    setState(() => _unlocking = false);
    if (unlocked) {
      await _refreshContact();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not confirm contact access. Please try again.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authUser = FirebaseAuth.instance.currentUser;
    final ownProfile = _isOwnProfile(authUser, MockData().currentUser);
    final phone = _serverPhone?.trim() ?? '';
    // The server endpoint is the authority: it returns digits only when the
    // viewer is the owner, an existing unlock holder, an admin, or Premium.
    final isFullNumber = phone.isNotEmpty && !phone.contains('*');
    final canReveal = ownProfile ||
        (MockData().currentUser != null &&
            VerifiedEntitlementRegistry.isActiveFor(MockData().currentUser!));

    Widget action() {
      if (isFullNumber) {
        return Wrap(spacing: 4, children: [
          IconButton(
            tooltip: 'Call',
            icon: const Icon(Icons.call, color: Colors.green),
            onPressed: () => launchUrl(Uri(scheme: 'tel', path: phone)),
          ),
          IconButton(
            tooltip: 'WhatsApp',
            icon: const Icon(Icons.chat_bubble_outline, color: Colors.green),
            onPressed: () => _openWhatsApp(phone),
          ),
        ]);
      }
      if (_unlocking) {
        return const SizedBox.square(
          dimension: 22,
          child: CircularProgressIndicator(strokeWidth: 2),
        );
      }
      return TextButton.icon(
        onPressed: _loading ? null : (canReveal ? _unlock : _upgrade),
        icon: Icon(canReveal ? Icons.lock_open : Icons.workspace_premium),
        label: Text(canReveal ? 'Reveal number' : 'Upgrade to Premium'),
      );
    }

    final content = Row(children: [
      const Icon(Icons.phone, color: Color(0xFF000080)),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          _loading ? 'Loading contact…' : (phone.isEmpty ? 'Number unavailable' : phone),
          style: widget.textStyle ?? const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      action(),
    ]);
    if (widget.compact) return content;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.label ?? 'Contact number',
              style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          content,
        ]),
      ),
    );
  }
}
