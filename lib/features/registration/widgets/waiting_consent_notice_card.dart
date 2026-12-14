import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'waiting_consent_notice_content.dart';

/// Dismissible Malayalam guidance & family-verification consent card for waiting screens.
class WaitingConsentNoticeCard extends StatefulWidget {
  final String storageKey;

  const WaitingConsentNoticeCard({
    super.key,
    this.storageKey = 'waiting_platform_consent_dismissed',
  });

  @override
  State<WaitingConsentNoticeCard> createState() =>
      _WaitingConsentNoticeCardState();
}

class _WaitingConsentNoticeCardState extends State<WaitingConsentNoticeCard> {
  bool _isDismissed = false;
  bool _isChecked = false;

  @override
  void initState() {
    super.initState();
    _loadSavedDismissal();
  }

  Future<void> _loadSavedDismissal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(widget.storageKey) ?? false;
      if (saved && mounted) {
        setState(() => _isDismissed = true);
      }
    } catch (_) {}
  }

  Future<void> _handleConsentToggle(bool? checked) async {
    if (checked != true) return;
    setState(() {
      _isChecked = true;
      _isDismissed = true;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(widget.storageKey, true);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, anim) => SizeTransition(
        sizeFactor: anim,
        axisAlignment: -1,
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
