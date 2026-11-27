// pandi_list.dart
// PANDI moiety tharavadu list - single source of truth is Firebase `clans` collection.

import '../../models/models.dart';

/// Empty baseline ID set. Dynamic lookups query Firebase clans collection via TharavaduService.
const Set<int> pandiClanIds = {};

/// Dynamic list populated strictly from Firebase `clans` collection via TharavaduService.
final List<Clan> pandiClans = [];
