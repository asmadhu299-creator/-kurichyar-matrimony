import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/backend/canonical_identity.dart';
import 'kinship_service.dart';
import 'cashfree_payment_service.dart';

/// 📡 പ്രോക്സിമിറ്റി ഡിറ്റക്ഷൻ സർവീസ് (Proximity & Kinship Detection Service)
/// ബ്ലൂടൂത്ത് / NFC / റിയൽടൈം സ്കാനിംഗിലൂടെ അടുത്തുള്ള കുറിച്ച്യർ അംഗങ്ങളെ തിരിച്ചറിയുന്നു.
class ProximityDetectionService {
  static PersonModel? _currentUserCache;

  /// നിലവിലെ ഉപയോക്താവിന്റെ വിവരങ്ങൾ ലഭ്യമാക്കുന്നു
  static Future<PersonModel> getCurrentUser([PersonModel? fallbackUser]) async {
    if (fallbackUser != null) {
      _currentUserCache = fallbackUser;
      return fallbackUser;
    }
    if (_currentUserCache != null) return _currentUserCache!;

    final auth = FirebaseAuth.instance.currentUser;
    if (auth != null) {
      try {
        final doc = await FirebaseFirestore.instance.collection('users').doc(auth.uid).get();
        if (doc.exists && doc.data() != null) {
          _currentUserCache = PersonModel.fromFirestore(doc);
          return _currentUserCache!;
        }
      } catch (_) {}
    }

    _currentUserCache = PersonModel(
      id: auth?.uid ?? 'user_self',
      name: 'ഞാൻ',
      photoUrl: null,
      tharavadu: 'പലോടൻ',
      relationRole: 'ഞാൻ',
      gender: 'male',
      moiety: 'പന്തി',
      isLifetimePaid: false,
    );
    return _currentUserCache!;
  }

  static Future<bool> hasVerifiedKinshipScanAccess() async {
    final emailUid = CanonicalIdentity.resolveEmailUid(
      email: FirebaseAuth.instance.currentUser?.email,
    );
    if (emailUid.isEmpty) return false;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('product_entitlements')
          .doc('${emailUid}_kinship_scan')
          .get(const GetOptions(source: Source.server));
      final data = doc.data();
      return doc.exists &&
          data != null &&
          data['feature_id'] == 'kinship_scan' &&
          data['payment_verified'] == true &&
          data['verified_by'] == 'SERVER_PAYMENT_VERIFIER' &&
          data['status']?.toString().toLowerCase().trim() == 'active';
    } catch (_) {
      return false;
    }
  }
}

/// 📲 ബ്ലൂടൂത്ത് / NFC വഴിയുള്ള പ്രോക്സിമിറ്റി ഡിറ്റക്ഷൻ ഹാൻഡ്‌ലർ
/// 3-ഘട്ട പരിശോധന:
/// ഘട്ടം 1: പേയ്മെന്റ് പരിശോധന (₹51 ലൈഫ് ടൈം പ്ലാൻ അൺലോക്ക് ചെയ്തിട്ടുണ്ടോ?)
/// ഘട്ടം 2: പ്രൈവസി പരിശോധന (ഫോൺ നമ്പർ ഉപയോക്താവിന്റെ ഫോൺ കോൺടാക്റ്റിൽ ഉണ്ടോ?)
/// ഘട്ടം 3: ആചാരപരമായ ബന്ധുത്വവും വിളിപ്പേരും ഡയലോഗിലൂടെ കാണിക്കുന്നു
void handleProximityDetection({
  required BuildContext context,
  required PersonModel targetUser,
  PersonModel? currentUser,
  VoidCallback? onPaymentSuccess,
}) async {
  // നിലവിലെ ഉപയോക്താവിനെ എടുക്കുന്നു
  final effectiveCurrentUser = currentUser ?? await ProximityDetectionService.getCurrentUser();

  // ഘട്ടം 1: പേയ്മെന്റ് പരിശോധന
  final hasVerifiedAccess =
      await ProximityDetectionService.hasVerifiedKinshipScanAccess();
  if (!hasVerifiedAccess) {
    if (context.mounted) {
      showPaywallDialog(
        context: context,
        currentUser: effectiveCurrentUser,
        message: "ബ്ലൂടൂത്ത്/NFC വഴി ബന്ധങ്ങൾ തിരിച്ചറിയാൻ ₹51 ലൈഫ് ടൈം പ്ലാൻ അൺലോക്ക് ചെയ്യുക.",
        onPaymentSuccess: () {
          onPaymentSuccess?.call();
          // അൺലോക്ക് ചെയ്ത ശേഷം വീണ്ടും പ്രോക്സിമിറ്റി ഡിറ്റക്ഷൻ എക്സിക്യൂട്ട് ചെയ്യുന്നു
          handleProximityDetection(
            context: context,
            targetUser: targetUser,
            currentUser: effectiveCurrentUser,
            onPaymentSuccess: onPaymentSuccess,
          );
        },
      );
    }
    return;
  }

  // ഘട്ടം 2: പ്രൈവസി പരിശോധന (ഫോൺ നമ്പർ കോൺടാക്റ്റിൽ ഉണ്ടോ?)
  bool isInContacts = await PrivacyService.isNumberInUserContacts(targetUser.phoneNumber);

  if (!isInContacts) {
    // കോൺടാക്റ്റിൽ ഇല്ലാത്ത ആളാണെങ്കിൽ വിവരങ്ങൾ കാണിക്കില്ല
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("🔒 പ്രൈവസി ലോക്ക്: ഈ വ്യക്തിയുടെ നമ്പർ നിങ്ങളുടെ ഫോൺ കോൺടാക്റ്റിൽ ഇല്ല!"),
          backgroundColor: Colors.orange,
        ),
      );
    }
    return;
  }

  // ഘട്ടം 3: രണ്ടും ഓക്കെയാണെങ്കിൽ മാത്രം ബന്ധം കാണിക്കുന്നു
  final result = KinshipResolver.resolveDynamicKinship(
    scannerUser: effectiveCurrentUser,
    targetUser: targetUser,
  );

  if (context.mounted) {
    showRelationshipDialog(context, result, targetUser);
  }
}

/// 🔒 പേയ്‌വാൾ ഡയലോഗ് (Paywall Dialog)
void showPaywallDialog({
  required BuildContext context,
  String message = "ബ്ലൂടൂത്ത്/NFC വഴി ബന്ധങ്ങൾ തിരിച്ചറിയാൻ ₹51 ലൈഫ് ടൈം പ്ലാൻ അൺലോക്ക് ചെയ്യുക.",
  PersonModel? currentUser,
  VoidCallback? onPaymentSuccess,
}) {
  final paymentService = CashfreePaymentService();
  bool isProcessing = false;

  showDialog(
    context: context,
    builder: (dialogCtx) {
      return StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            backgroundColor: const Color(0xFFFFFDF8),
            title: const Row(
              children: [
                Icon(Icons.lock, color: Colors.amber, size: 28),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    "ബന്ധങ്ങൾ അൺലോക്ക് ചെയ്യുക",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F1E36)),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.amber.shade300),
                  ),
                  child: Text(
                    message,
                    style: const TextStyle(fontSize: 14, height: 1.4, color: Color(0xFF5D4037)),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  "ഒറ്റത്തവണ ₹51 അടച്ച് ലൈഫ് ടൈം ആയി ആരെയും സ്കാൻ ചെയ്ത് മുറവിളി അറിയാം.",
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
            actionsAlignment: MainAxisAlignment.spaceBetween,
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text("പിന്നീട്", style: TextStyle(color: Colors.grey)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0B2046),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                ),
                onPressed: isProcessing
                    ? null
                    : () async {
                        setDialogState(() => isProcessing = true);
                        final user = currentUser ?? await ProximityDetectionService.getCurrentUser();
                        if (!context.mounted) return;

                        paymentService.initialize(
                          context: context,
                          currentUserId: user.id,
                          onPaymentSuccessUI: () {
                            if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                            onPaymentSuccess?.call();
                          },
                        );

                        final success = await paymentService.createOrderAndStartPayment(
                          customerId: user.id,
                          customerPhone: user.phone ?? '9876543210',
                          orderAmount: 51.0,
                        );

                        if (!success && context.mounted) {
                          setDialogState(() => isProcessing = false);
                        }
                      },
                child: isProcessing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Text(
                        "Cashfree വഴി ₹51 അടയ്ക്കുക",
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
              ),
            ],
          );
        },
      );
    },
  );
}

/// 🤝 ബന്ധുത്വ ഫലം കാണിക്കുന്ന ഡയലോഗ് (Relationship Dialog)
void showRelationshipDialog(
  BuildContext context,
  Map<String, dynamic> result,
  PersonModel targetUser,
) {
  final youCallTarget = result['youCallTarget'] ?? result['callTargetAs'] ?? '';
  final targetCallsYou = result['targetCallsYou'] ?? result['targetCallsUserAs'] ?? '';
  final relationshipNote = result['relationshipNote'] ?? result['relationshipTitle'] ?? '';
  final isAllowed = result['isAllowed'] == true;

  showDialog(
    context: context,
    builder: (dialogCtx) {
      return AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: targetUser.isMale ? Colors.blue.shade100 : Colors.pink.shade100,
              backgroundImage: (targetUser.photoUrl != null && targetUser.photoUrl!.startsWith('http'))
                  ? NetworkImage(targetUser.photoUrl!)
                  : null,
              child: (targetUser.photoUrl == null || !targetUser.photoUrl!.startsWith('http'))
                  ? Icon(targetUser.isMale ? Icons.man : Icons.woman, size: 20, color: const Color(0xFF0F1E36))
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    targetUser.name,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    targetUser.tharavadu,
                    style: TextStyle(fontSize: 13, color: Colors.brown[700], fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F5E9),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.green.shade400, width: 1.5),
              ),
              child: Column(
                children: [
                  const Text("വിളിക്കേണ്ടത്:", style: TextStyle(fontSize: 12, color: Colors.grey)),
                  const SizedBox(height: 4),
                  Text(
                    youCallTarget,
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.green),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "അവർ വിളിക്കേണ്ടത്: $targetCallsYou",
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF0F1E36)),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            if (relationshipNote.toString().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                "ബന്ധം: $relationshipNote",
                style: const TextStyle(fontSize: 13, fontStyle: FontStyle.italic, color: Colors.black87),
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: isAllowed ? Colors.green.shade50 : Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: isAllowed ? Colors.green : Colors.red),
              ),
              child: Text(
                isAllowed ? "വിവാഹ പൊരുത്തം: അനുവദനീയം" : "വിവാഹ പൊരുത്തം: ആചാരപരമായ വിലക്ക്",
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: isAllowed ? Colors.green.shade800 : Colors.red.shade800,
                ),
              ),
            ),
          ],
        ),
      ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text("ശരി", style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      );
    },
  );
}
