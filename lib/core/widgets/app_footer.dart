import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../localization/app_lang.dart';
import '../localization/app_strings.dart';
import '../services/support_contact_service.dart';

export 'dynamic_footer_widget.dart';

class AppFooter extends StatelessWidget {
  final EdgeInsetsGeometry padding;
  final Stream<DocumentSnapshot>? stream;

  const AppFooter({
    super.key,
    this.padding = const EdgeInsets.symmetric(vertical: 24.0, horizontal: 16.0),
    this.stream,
  });

  Future<void> _callAdmin(BuildContext context, [String? phoneOverride]) async {
    final raw = phoneOverride ?? SupportContactService.instance.current.phone;
    final cleanPhone = raw.replaceAll(RegExp(r'\s+'), '');
    final Uri launchUri = Uri(
      scheme: 'tel',
      path: cleanPhone,
    );
    try {
      if (!await launchUrl(launchUri)) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not launch dialer.')),
          );
        }
      }
    } catch (_) {}
  }

  static Stream<DocumentSnapshot<Map<String, dynamic>>>? _defaultFooterStream;
  static Stream<DocumentSnapshot<Map<String, dynamic>>>? get _sharedFooterStream {
    try {
      if (Firebase.apps.isNotEmpty) {
        return _defaultFooterStream ??= FirebaseFirestore.instance
            .collection('app_settings')
            .doc('footer_config')
            .snapshots();
      }
    } catch (_) {}
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final Stream<DocumentSnapshot>? footerStream = stream ?? _sharedFooterStream;

    return ListenableBuilder(
      listenable: SupportContactService.instance,
      builder: (context, _) {
        final serviceContact = SupportContactService.instance.current;
        return StreamBuilder<DocumentSnapshot>(
          stream: footerStream,
          builder: (context, snapshot) {
            final defaultBranding = AppStrings.of(context, 'poweredByBranding');
            String poweredBy = defaultBranding;
            String address = "Alakkamuttam, Kurichar";
            Map<String, dynamic>? data;

            if (snapshot.hasData && snapshot.data!.exists) {
              data = snapshot.data!.data() as Map<String, dynamic>?;
              if (data != null) {
                final remotePoweredBy = (data['powered_by'] ?? '').toString().trim();
                final isDefaultEnglish = remotePoweredBy.isEmpty ||
                    remotePoweredBy.toLowerCase().contains('madhu') &&
                        remotePoweredBy.toLowerCase().contains('rineesh');
                poweredBy = (isDefaultEnglish && resolveAppLang(context) != AppLang.en)
                    ? defaultBranding
                    : (remotePoweredBy.isNotEmpty ? remotePoweredBy : defaultBranding);
                address = data['address'] ?? address;
              }
            }

            final contact = SupportContactInfo.fromMap(
              data,
              fallback: serviceContact,
            );
            final phone = contact.phone;

            return LayoutBuilder(
              builder: (context, constraints) {
                final availableWidth =
                    constraints.maxWidth.isFinite && constraints.maxWidth > 0
                        ? constraints.maxWidth
                        : MediaQuery.of(context).size.width;
                final twoColWidth = (availableWidth - 16) * 0.48;

                return Container(
                  padding: padding,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Branding
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: availableWidth),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.brown.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.auto_awesome,
                                size: 16,
                                color: Colors.brown.shade700,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  poweredBy,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.brown.shade800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                Icons.auto_awesome,
                                size: 16,
                                color: Colors.brown.shade700,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Location & Contact Info
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 16,
                        runSpacing: 8,
                        children: [
                          // Location
                          ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: twoColWidth),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.location_on,
                                  size: 14,
                                  color: Colors.grey.shade600,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    address,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade700,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Contact
                          GestureDetector(
                            onTap: () => _callAdmin(context, phone),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: twoColWidth),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.phone,
                                    size: 14,
                                    color: Colors.blue.shade700,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      phone,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.blue.shade700,
                                        fontWeight: FontWeight.w600,
                                        decoration: TextDecoration.underline,
                                        decorationColor: Colors.blue.shade300,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 14,
                        runSpacing: 4,
                        children: [
                          GestureDetector(
                            onTap: () => launchUrl(contact.mailtoUri),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: availableWidth),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.email_outlined,
                                    size: 13,
                                    color: Colors.grey.shade700,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      contact.email,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: Color(0xFF1E3A8A),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () => launchUrl(
                              contact.websiteUri,
                              mode: LaunchMode.externalApplication,
                            ),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: availableWidth),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.language,
                                    size: 13,
                                    color: Colors.grey.shade700,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      contact.websiteDisplay,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: Color(0xFF1E3A8A),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}
