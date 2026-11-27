import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../utils/legal_strings.dart';

/// Service that fetches legal documents (terms, privacy, refund) from Cloud Firestore
class LegalService {
  final FirebaseFirestore _firestore;

  LegalService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  /// Fetches legal sections for a given [documentType] (e.g., 'terms', 'privacy', 'refund')
  /// and maps fields depending on the selected [languageCode].
  Future<List<LegalSection>> fetchLegalSections(
    String documentType,
    String languageCode,
  ) async {
    try {
      final querySnapshot = await _firestore
          .collection('legal_information')
          .where('document_type', isEqualTo: documentType)
          .orderBy('display_order')
          .get(const GetOptions(source: Source.serverAndCache));

      if (querySnapshot.docs.isEmpty) {
        return getLocalFallback(documentType);
      }

      final data = querySnapshot.docs.map((doc) => doc.data()).toList();
      return _mapToSections(data, languageCode);
    } catch (e) {
      debugPrint('Error fetching legal information from Firestore: $e');
      return getLocalFallback(documentType);
    }
  }

  List<LegalSection> getLocalFallback(String documentType) {
    if (documentType == 'terms') return kTcSections;
    if (documentType == 'privacy') return kPrivacySections;
    if (documentType == 'refund') return kRefundSections;
    return [];
  }

  List<LegalSection> _mapToSections(
    List<Map<String, dynamic>> data,
    String languageCode,
  ) {
    return data.map((row) {
      String heading = '';
      String body = '';

      if (languageCode == 'ml') {
        heading = (row['title_ml'] ?? row['title_en'] ?? row['heading'] ?? '')
            .toString();
        body = (row['content_ml'] ?? row['content_en'] ?? row['body'] ?? '')
            .toString();
      } else if (languageCode == 'hi') {
        heading = (row['title_hi'] ?? row['title_en'] ?? row['heading'] ?? '')
            .toString();
        body = (row['content_hi'] ?? row['content_en'] ?? row['body'] ?? '')
            .toString();
      } else {
        heading = (row['title_en'] ?? row['title_ml'] ?? row['heading'] ?? '')
            .toString();
        body = (row['content_en'] ?? row['content_ml'] ?? row['body'] ?? '')
            .toString();
      }

      return LegalSection(heading: heading, body: body);
    }).toList();
  }
}
