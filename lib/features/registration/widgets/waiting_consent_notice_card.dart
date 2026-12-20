import 'package:flutter/material.dart';
import '../services/waiting_consent_persistence_service.dart';
import 'waiting_consent_notice_content.dart';

/// Dismissible Malayalam guidance & family-verification consent card for waiting screens.
/// Ticking saves consent metadata per email-derived UID + timestamp but never grants approval.
class WaitingConsentNoticeCard extends StatefulWidget {
  final String storageKey;
  final String? explicitEmailUid;
  final bool remoteAccepted;
  final String? remoteAcceptedAt;
  final VoidCallback? onAccepted;

  const WaitingConsentNoticeCard({
    super.key,
    this.storageKey = WaitingConsentPersistenceService.defaultBaseKey,
    this.explicitEmailUid,
    this.remoteAccepted = false,
    this.remoteAcceptedAt,
    this.onAccepted,
  });

  @override
  State<WaitingConsentNoticeCard> createState() =>
      _WaitingConsentNoticeCardState();
}

class _WaitingConsentNoticeCardState extends State<WaitingConsentNoticeCard> {
  bool _isDismissed = false;
  bool _isChecked = false;
  bool _isSaving = false;
  String _lastCheckedKey = '';

  String _ownerKeyForWidget() =>
      '${widget.storageKey}::${(widget.explicitEmailUid ?? '').trim().toLowerCase()}';

  @override
  void initState() {
    super.initState();
    _lastCheckedKey = _ownerKeyForWidget();
    if (widget.remoteAccepted) {
      _isDismissed = true;
      _syncRemoteAcceptance();
    } else {
      _loadSavedDismissal();
    }
  }

  @override
  void didUpdateWidget(covariant WaitingConsentNoticeCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextKey = _ownerKeyForWidget();
    if (widget.remoteAccepted && !_isDismissed) {
      setState(() => _isDismissed = true);
      _syncRemoteAcceptance();
    } else if (nextKey != _lastCheckedKey && !_isDismissed) {
      _lastCheckedKey = nextKey;
      _loadSavedDismissal();
    }
  }

  Future<void> _syncRemoteAcceptance() async {
    try {
      await WaitingConsentPersistenceService.syncLocalFromRemote(
        baseKey: widget.storageKey,
        explicitEmailUid: widget.explicitEmailUid,
        timestampIso: widget.remoteAcceptedAt,
      );
    } catch (_) {}
  }

  Future<void> _loadSavedDismissal() async {
    try {
      final state = await WaitingConsentPersistenceService.load(
        baseKey: widget.storageKey,
        explicitEmailUid: widget.explicitEmailUid,
      );
      if (state.accepted && mounted) {
        setState(() => _isDismissed = true);
        if (widget.onAccepted != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) widget.onAccepted?.call();
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _handleConsentToggle(bool? checked) async {
    if (checked != true || _isDismissed || _isSaving) return;
    _isSaving = true;
    setState(() {
      _isChecked = true;
      _isDismissed = true;
    });
    try {
      await WaitingConsentPersistenceService.saveAcknowledged(
        baseKey: widget.storageKey,
        explicitEmailUid: widget.explicitEmailUid,
      );
    } catch (_) {
    } finally {
      _isSaving = false;
      if (mounted) {
        widget.onAccepted?.call();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, anim) => SizeTransition(
        sizeFactor: anim,
        alignment: Alignment.topCenter,
        child: FadeTransition(opacity: anim, child: child),
      ),
      child: _isDismissed
          ? const SizedBox.shrink(key: ValueKey('waiting_consent_dismissed'))
          : Container(
              key: const ValueKey('waiting_consent_card'),
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFCBD5E1), width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 12,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const WaitingConsentNoticeContent(),
                  const Divider(height: 18, color: Color(0xFFE2E8F0)),
                  Material(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _handleConsentToggle(true),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Checkbox(
                              key: const ValueKey('waiting_consent_checkbox'),
                              value: _isChecked,
                              onChanged: _handleConsentToggle,
                              activeColor: const Color(0xFF1E3A8A),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                            const Expanded(
                              child: Text(
                                WaitingConsentNoticeContent.consentLabel,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0F172A),
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
