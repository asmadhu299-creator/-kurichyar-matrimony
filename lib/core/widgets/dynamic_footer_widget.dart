import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../localization/app_lang.dart';
import '../localization/app_strings.dart';
import '../services/support_contact_service.dart';

class DynamicFooterWidget extends StatelessWidget {
  final EdgeInsetsGeometry padding;
  final Stream<DocumentSnapshot>? stream;

  const DynamicFooterWidget({
    super.key,
    this.padding = const EdgeInsets.all(16.0),
    this.stream,
  });

  Future<void> _callNumber(BuildContext context, String phone) async {
    final cleanPhone = phone.replaceAll(RegExp(r'\s+'), '');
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
    return ListenableBuilder(
      listenable: SupportContactService.instance,
      builder: (context, _) {
        final serviceContact = SupportContactService.instance.current;
        return StreamBuilder<DocumentSnapshot>(
          stream: stream ?? _sharedFooterStream,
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
                final maxItemWidth =
                    constraints.maxWidth.isFinite && constraints.maxWidth > 0
                        ? constraints.maxWidth
                        : MediaQuery.of(context).size.width;

                return Container(
                  padding: padding,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        poweredBy,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12,
                        runSpacing: 6,
                        children: [
                          ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: maxItemWidth),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.location_on,
                                  size: 14,
                                  color: Colors.grey,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    address,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: maxItemWidth),
                            child: InkWell(
                              onTap: () => _callNumber(context, phone),
                              borderRadius: BorderRadius.circular(4),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                  vertical: 2,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.phone,
                                      size: 14,
                                      color: Colors.grey,
                                    ),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        phone,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: Color(0xFF000080),
                                          fontWeight: FontWeight.w500,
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
                      const SizedBox(height: 6),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 12,
                        runSpacing: 4,
                        children: [
                          ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: maxItemWidth),
                            child: InkWell(
                              onTap: () => launchUrl(contact.mailtoUri),
                              child: Text(
                                contact.email,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF000080),
                                ),
                              ),
                            ),
                          ),
                          ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: maxItemWidth),
                            child: InkWell(
                              onTap: () => launchUrl(
                                contact.websiteUri,
                                mode: LaunchMode.externalApplication,
                              ),
                              child: Text(
                                contact.websiteDisplay,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF000080),
                                ),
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
