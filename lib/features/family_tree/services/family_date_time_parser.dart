import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Utility methods to parse dates and times from Firestore and serialized formats
class FamilyDateTimeParser {
  /// Parses DateTime from Timestamp, DateTime or formatted string
  static DateTime? parseDateTime(dynamic val) {
    if (val == null) return null;
    if (val is Timestamp) return val.toDate();
    if (val is DateTime) return val;
    if (val is String) {
      final s = val.trim();
      if (s.isEmpty) return null;
      try {
        return DateTime.parse(s);
      } catch (_) {}
      final parts = s.split(RegExp(r'[-/.]'));
      if (parts.length == 3) {
        if (parts[0].length == 4) {
          final y = int.tryParse(parts[0]);
          final m = int.tryParse(parts[1]);
          final d = int.tryParse(parts[2]);
          if (y != null && m != null && d != null) return DateTime(y, m, d);
        } else if (parts[2].length == 4) {
          final d = int.tryParse(parts[0]);
          final m = int.tryParse(parts[1]);
          final y = int.tryParse(parts[2]);
          if (y != null && m != null && d != null) return DateTime(y, m, d);
        }
      }
    }
    return null;
  }

  /// Parses TimeOfDay from TimeOfDay or 24/12h string
  static TimeOfDay? parseTimeOfDay(dynamic val) {
    if (val == null) return null;
    if (val is TimeOfDay) return val;
    if (val is String) {
      final s = val.trim();
      if (s.isEmpty) return null;
      final match = RegExp(r'^(\d{1,2}):(\d{2})(?:\s*(AM|PM))?$',
              caseSensitive: false)
          .firstMatch(s);
      if (match != null) {
        int hour = int.parse(match.group(1)!);
        final int minute = int.parse(match.group(2)!);
        final period = match.group(3)?.toUpperCase();
        if (period == 'PM' && hour < 12) hour += 12;
        if (period == 'AM' && hour == 12) hour = 0;
        return TimeOfDay(hour: hour, minute: minute);
      }
    }
    return null;
  }
}

