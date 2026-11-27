// bandhu_list.dart
// BANDHU moiety tharavadu list - single source of truth is Firebase `clans` collection.

import '../../models/models.dart';

/// Empty baseline ID set. Dynamic lookups query Firebase clans collection via TharavaduService.
const Set<int> bandhuClanIds = {};

/// Dynamic list populated strictly from Firebase `clans` collection via TharavaduService.

final List<Clan> bandhuClans = [];
