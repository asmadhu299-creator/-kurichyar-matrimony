/// Resolves Post Office to Grama Panchayath binding and multi-town options dynamically.
class PostOfficeLocationResolver {
  static const Map<String, String> _knownKeralaPanchayathMap = {
    'achooranam': 'Achooranam',
    'pozhuthana': 'Pozhuthana',
    'vythiri': 'Vythiri',
    'chundale': 'Vythiri',
    'meppadi': 'Meppadi',
    'kalpetta': 'Kalpetta',
    'kaniyambetta': 'Kaniyambetta',
    'mananthavady': 'Mananthavady',
    'sultan bathery': 'Sultan Bathery',
    'panamaram': 'Panamaram',
    'pulpally': 'Pulpally',
    'padichira': 'Pulpally',
    'ambalavayal': 'Ambalavayal',
    'meenangadi': 'Meenangadi',
    'thirunelli': 'Thirunelli',
    'thavinhal': 'Thavinhal',
    'thondernad': 'Thondernad',
    'vellamunda': 'Vellamunda',
    'muttil': 'Muttil',
    'tariode': 'Thariode',
    'thariode': 'Thariode',
    'kottathara': 'Kottathara',
    'veithiri': 'Vythiri',
  };

  static String resolvePanchayath({
    required String postOffice,
    Map<String, String>? dynamicPincodeMap,
  }) {
    final cleanPo = postOffice.trim().toLowerCase();
    if (cleanPo.isEmpty) return '';

    if (dynamicPincodeMap != null && dynamicPincodeMap.containsKey(postOffice)) {
      final dyn = dynamicPincodeMap[postOffice]!.trim();
      if (dyn.isNotEmpty) return dyn;
    }

    for (final entry in _knownKeralaPanchayathMap.entries) {
      if (cleanPo == entry.key || cleanPo.contains(entry.key)) {
        return entry.value;
      }
    }

    return postOffice.trim();
  }

  static List<String> getAvailablePanchayaths({
    required String postOffice,
    required List<String> allPostOffices,
  }) {
    final set = <String>{};
    final primary = resolvePanchayath(postOffice: postOffice);
    if (primary.isNotEmpty) set.add(primary);

    for (final po in allPostOffices) {
      final p = resolvePanchayath(postOffice: po);
      if (p.isNotEmpty) set.add(p);
    }

    return set.toList();
  }
}
