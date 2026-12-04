import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/admin_config.dart';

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
    final raw = phoneOverride ?? AdminConfig.adminPhoneNumber;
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

    return StreamBuilder<DocumentSnapshot>(
      stream: footerStream,
      builder: (context, snapshot) {
        String poweredBy = "Powered by Madhu & Rineesh";
        String address = "Alakkamuttam, Kurichar";
        String phone = AdminConfig.formattedAdminPhone;

        if (snapshot.hasData && snapshot.data!.exists) {
          final data = snapshot.data!.data() as Map<String, dynamic>?;
          if (data != null) {
            poweredBy = data['powered_by'] ?? poweredBy;
            address = data['address'] ?? address;
            phone = data['phone'] ?? phone;
          }
        }

        return Container(
          padding: padding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Branding
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
                    Text(
                      poweredBy,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.brown.shade800,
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
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.42),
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
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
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
                      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.42),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.phone, size: 14, color: Colors.blue.shade700),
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
            ],
          ),
        );
      },
    );
  }
}
