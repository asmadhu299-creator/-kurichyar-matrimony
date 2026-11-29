import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../../../core/services/profile_email_lookup_helper.dart';

class PublicHubMembershipEntry {
  final String id, fullName, phoneNumber, email, paymentStatus, orderId;
  final double amount;
  final DateTime? createdAt;

  const PublicHubMembershipEntry({
    required this.id,
    required this.fullName,
    required this.phoneNumber,
    required this.email,
    required this.amount,
    required this.paymentStatus,
    required this.orderId,
    this.createdAt,
  });

  bool get isPaid => paymentStatus.toUpperCase() == 'PAID';

  static DateTime? _parseDate(dynamic v) {
    if (v is Timestamp) return v.toDate();
    if (v is DateTime) return v;
    if (v is String && v.trim().isNotEmpty) return DateTime.tryParse(v.trim());
    return null;
  }

  factory PublicHubMembershipEntry.fromMap(Map<String, dynamic> data, String docId) {
    final rawAmt = data['amount'];
    final amt = rawAmt is num ? rawAmt.toDouble() : (double.tryParse('${rawAmt ?? ''}') ?? 29.0);
    return PublicHubMembershipEntry(
      id: docId,
      fullName: (data['full_name'] ?? data['customer_name'] ?? data['name'] ?? 'അംഗം').toString().trim(),
      phoneNumber: (data['phone_number'] ?? data['phone'] ?? data['customer_phone'] ?? 'N/A').toString().trim(),
      email: ProfileEmailLookupHelper.normalizeEmail(data['email'] ?? data['customer_email']),
      amount: amt,
      paymentStatus: (data['payment_status'] ?? data['status'] ?? 'PAID').toString().toUpperCase().trim(),
      orderId: (data['order_id'] ?? data['payment_id'] ?? docId).toString().trim(),
      createdAt: _parseDate(data['paid_at'] ?? data['created_at'] ?? data['updated_at']),
    );
  }
}

/// Streams live ₹29 Public Hub Lifetime Membership records for Admin review.
class PublicHubMembershipService {
  static Stream<List<PublicHubMembershipEntry>> streamEntries() {
    if (Firebase.apps.isEmpty) return Stream.value(const []);
    final db = FirebaseFirestore.instance;
    final controller = StreamController<List<PublicHubMembershipEntry>>.broadcast();
    final Map<String, PublicHubMembershipEntry> byOrder = {};

    void emit() {
      final list = byOrder.values.toList()
        ..sort((a, b) => (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000)));
      if (!controller.isClosed) controller.add(list);
    }

    final sub1 = db.collection('public_hub_memberships').snapshots().listen((snap) {
      for (final doc in snap.docs) {
        byOrder[doc.id] = PublicHubMembershipEntry.fromMap(doc.data(), doc.id);
      }
      emit();
    }, onError: (_) => emit());

    final sub2 = db
        .collection('user_payments')
        .where('plan_tier', isEqualTo: 'Lifetime')
        .snapshots()
        .listen((snap) {
      for (final doc in snap.docs) {
        byOrder.putIfAbsent(doc.id, () => PublicHubMembershipEntry.fromMap(doc.data(), doc.id));
      }
      emit();
    }, onError: (_) => emit());

    controller.onCancel = () {
      sub1.cancel();
      sub2.cancel();
      controller.close();
    };
    return controller.stream;
  }
}
