import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/models/models.dart';
import '../../core/services/digipin_service.dart';

/// DIGIPIN (India Post Digital Address) & GPS Location Card for User Profile
class ProfileDigipinCardWidget extends StatefulWidget {
  final UserProfile me;
  final VoidCallback onRefresh;

  const ProfileDigipinCardWidget({
    super.key,
    required this.me,
    required this.onRefresh,
  });

  @override
  State<ProfileDigipinCardWidget> createState() => _ProfileDigipinCardWidgetState();
}

class _ProfileDigipinCardWidgetState extends State<ProfileDigipinCardWidget> {
  bool _isLocating = false;

  /// Fetches current GPS location, generates official DIGIPIN and updates Firestore
  Future<void> _fetchAndSaveDigipin() async {
    if (_isLocating) return;
    setState(() => _isLocating = true);

    try {
      final pin = await DigiPinService.fetchCurrentDigiPin(context: context);
      if (pin != null && pin.isNotEmpty && mounted) {
        final decoded = DigiPinService.decode(pin);

        // Update Firestore user document
        await FirebaseFirestore.instance
            .collection('users')
            .doc(widget.me.id)
            .set({
          'digipin': pin,
          if (decoded != null) ...{
            'home_lat': decoded.lat,
            'home_lng': decoded.lng,
          },
          'updated_at': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

        HapticFeedback.lightImpact();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.check_circle_rounded, color: Colors.white),
                  const SizedBox(width: 8),
                  Expanded(child: Text('DIGIPIN പുതുക്കി: $pin')),
                ],
              ),
              backgroundColor: const Color(0xFF1E3A8A),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          );
        }

        widget.onRefresh();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('ലൊക്കേഷൻ പിഴവ്: $e'),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  /// Copies DIGIPIN to clipboard with feedback
  void _copyToClipboard(String digipin) {
    Clipboard.setData(ClipboardData(text: digipin));
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('ഡിജിപിൻ കോപ്പി ചെയ്തു: $digipin'),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  /// Opens Google Maps direction to current house coordinates
  Future<void> _openMaps(double lat, double lng) async {
    final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final digipin = widget.me.digipin?.trim() ?? '';
    final hasDigipin = digipin.isNotEmpty;
    final decoded = hasDigipin ? DigiPinService.decode(digipin) : null;
    final lat = widget.me.homeLat ?? decoded?.lat;
    final lng = widget.me.homeLng ?? decoded?.lng;

    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: hasDigipin
              ? const Color(0xFF1E3A8A).withValues(alpha: 0.15)
              : Colors.grey.shade200,
        ),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            colors: hasDigipin
                ? [
                    const Color(0xFFF8FAFC),
                    const Color(0xFFEFF6FF),
                  ]
                : [
                    Colors.white,
                    const Color(0xFFF8FAFC),
                  ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E3A8A).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.qr_code_2_rounded,
                    color: Color(0xFF1E3A8A),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ഇന്ത്യ പോസ്റ്റ് DIGIPIN & ജിയോ ലൊക്കേഷൻ',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E3A8A),
                        ),
                      ),
                      Text(
                        'Official India Post Digital Address',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ),
                if (hasDigipin)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green.shade300),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.verified, size: 12, color: Colors.green.shade700),
                        const SizedBox(width: 4),
                        Text(
                          'Verified',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.green.shade800,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const Divider(height: 20),

            if (hasDigipin) ...[
              // Active DIGIPIN Badge Pill
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFCBD5E1)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    const Icon(Icons.pin_drop, color: Color(0xFF1E3A8A), size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'ഡിജിപിൻ നമ്പർ',
                            style: TextStyle(fontSize: 11, color: Colors.black54),
                          ),
                          Text(
                            digipin,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.5,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.copy_rounded, size: 20, color: Color(0xFF1E3A8A)),
                      tooltip: 'Copy DIGIPIN',
                      onPressed: () => _copyToClipboard(digipin),
                    ),
                  ],
                ),
              ),

              // Coordinates & Maps Row
              if (lat != null && lng != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(Icons.location_searching, size: 14, color: Colors.grey.shade600),
                    const SizedBox(width: 6),
                    Text(
                      'GPS: ${lat.toStringAsFixed(4)}° N, ${lng.toStringAsFixed(4)}° E',
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      icon: const Icon(Icons.map_outlined, size: 14, color: Color(0xFF1E3A8A)),
                      label: const Text(
                        'Maps-ൽ കാണുക',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A)),
                      ),
                      onPressed: () => _openMaps(lat, lng),
                    ),
                  ],
                ),
              ],

              const SizedBox(height: 8),
              // Refresh GPS Button
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _isLocating ? null : _fetchAndSaveDigipin,
                  icon: _isLocating
                      ? const SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location_rounded, size: 14),
                  label: Text(
                    _isLocating ? 'GPS എടുക്കുന്നു...' : 'ലൊക്കേഷൻ അപ്‌ഡേറ്റ് ചെയ്യുക',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              ),
            ] else ...[
              // Empty State Prompt
              const Text(
                'വീട്ടിലിരുന്നുകൊണ്ട് ഔദ്യോഗിക DIGIPIN ഡിജിറ്റൽ വിലാസം ഒറ്റ ക്ലിക്കിൽ കണ്ടെത്താം. പൊരുത്തം അംഗീകരിച്ച കുടുംബങ്ങൾക്ക് നാവിഗേഷൻ സുഗമമാക്കാൻ ഇത് സഹായിക്കും.',
                style: TextStyle(fontSize: 12, color: Colors.black87, height: 1.4),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isLocating ? null : _fetchAndSaveDigipin,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E3A8A),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  icon: _isLocating
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.my_location_rounded, size: 18),
                  label: Text(
                    _isLocating ? 'GPS ലൊക്കേഷൻ കണ്ടെത്തുന്നു...' : '📌 GPS വഴി DIGIPIN ചേർക്കുക',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
