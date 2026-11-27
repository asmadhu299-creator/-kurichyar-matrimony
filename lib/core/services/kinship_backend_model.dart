/// Family Tree & Kinship Backend Logic Model
/// This handles all calculations for Panthi, Bandhu, Cross-group (Aliyan/Nathoon), 
/// and Intra-group hierarchical titles (Moothamma, Kunjamma, Moothachan, Pappan, etc.)
class KinshipBackendModel {
  
  // Method to get the exact traditional title based on user rules
  static String calculateRelationshipTerm({
    required String personGroup,     // 'Panthi' or 'Bandhu'
    required String personGender,    // 'Male' or 'Female'
    required int personAge,
    required String targetGroup,     // 'Panthi' or 'Bandhu'
    required String targetGender,    // 'Male' or 'Female'
    required int targetAge,
  }) {
    final pGroup = personGroup.trim().toLowerCase();
    final tGroup = targetGroup.trim().toLowerCase();
    final pGender = personGender.trim().toLowerCase();
    final tGender = targetGender.trim().toLowerCase();

    final bool isPanthiP = pGroup.contains('panthi') || pGroup.contains('പന്തി');
    final bool isPanthiT = tGroup.contains('panthi') || tGroup.contains('പന്തി');
    final bool isBandhuP = pGroup.contains('bandhu') || pGroup.contains('ബന്ധു');
    final bool isBandhuT = tGroup.contains('bandhu') || tGroup.contains('ബന്ധു');

    bool isSameGroup;
    if ((isPanthiP || isBandhuP) && (isPanthiT || isBandhuT)) {
      isSameGroup = (isPanthiP && isPanthiT) || (isBandhuP && isBandhuT);
    } else {
      isSameGroup = (pGroup == tGroup);
    }

    final bool isMaleP = pGender == 'male' || pGender == 'പുരുഷൻ';
    final bool isMaleT = tGender == 'male' || tGender == 'പുരുഷൻ';

    int ageDifference = targetAge - personAge; // Positive means Target is older

    // 1. Cross-Group Rules (Panthi vs Bandhu - Marriage/Alliance candidates)
    if (!isSameGroup) {
      if (isMaleP && isMaleT) {
        return 'Aliyan (അളിയാ / അളി)';
      } 
      else if (!isMaleP && !isMaleT) {
        return targetAge > personAge ? 'Nathoon Chechi (നാത്തൂൻ ചേച്ചി)' : 'Nathoon (നാത്തൂൻ)';
      } 
      else if (isMaleP && !isMaleT) {
        return 'Cross-group relation (Male-Female) - മുറപ്പെണ്ണ് / ആലോചന സാധ്യം';
      } 
      else {
        return 'Cross-group relation (Female-Male) - മുറച്ചെറുക്കൻ';
      }
    } 
    
    // 2. Same-Group Rules (Intra-group: Blood relatives / Same family tree)
    else {
      if (!isMaleT) {
        // Generation & Age gap rules for females in the same group
        if (ageDifference >= 20) {
          return 'Valyamma (വല്യമ്മ)'; // Older generation / Mother's age or above
        } else if (ageDifference > 5 && ageDifference < 20) {
          return 'Kunjamma (കുഞ്ഞമ്മ)'; // Younger than Valyamma generation
        } else if (ageDifference > 0) {
          return 'Chechi / Akka (ചേച്ചി / അക്ക)'; // Older sister figure
        } else {
          return 'By Name / Aniyathi (പേര് വിളിക്കുക / അനുജത്തി)'; // Same age or younger
        }
      } 
      else {
        // Generation & Age gap rules for males in the same group
        if (ageDifference >= 20) {
          return 'Moothachan / Pappan (മൂത്തച്ഛൻ / പാപ്പൻ)'; // Older generation male
        } else if (ageDifference > 0) {
          return 'Chettan (ചേട്ടൻ)'; // Older brother figure
        } else {
          return 'Aniyan / By Name (അനിയൻ / പേര്)'; // Younger or same age
        }
      }
    }
  }
}
