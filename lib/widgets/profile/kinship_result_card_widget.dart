import 'package:flutter/material.dart';

/// 📇 കുറിച്ച്യർ സമുദായ ബന്ധുത്വ ഫല കാർഡ് (Kinship Result Card Widget)
/// സ്കാൻ ചെയ്ത ആളിന്റെയും യൂസറുടെയും പേരുകളും തറവാടും വിളിപ്പേരും വ്യക്തമായി പ്രദർശിപ്പിക്കുന്നു.
/// പ്രായം (Age) ബാക്ക്ഗ്രൗണ്ട് ലോജിക്കിൽ മാത്രം ഉപയോഗിക്കുകയും UI-ൽ മനപ്പൂർവ്വം ഒഴിവാക്കുകയും ചെയ്തിരിക്കുന്നു.
class KinshipResultCardWidget extends StatelessWidget {
  final String userName;
  final String userClan;
  final String userGender;
  
  final String targetName;
  final String targetClan;
  final String targetGender;
  
  final String relationshipTitle; // കണക്കുകൂട്ടി കിട്ടിയ വിളിപ്പേര് (ഉദാ: മുറപ്പെണ്ണ് / ചേട്ടൻ)
  final String description;
  final Color badgeColor;

  const KinshipResultCardWidget({
    super.key,
    required this.userName,
    required this.userClan,
    required this.userGender,
    required this.targetName,
    required this.targetClan,
    required this.targetGender,
    required this.relationshipTitle,
    required this.description,
    required this.badgeColor,
  });

  @override
  Widget build(BuildContext context) {
    final isTargetFemale = targetGender.trim().toLowerCase() == 'female';
    final isUserFemale = userGender.trim().toLowerCase() == 'female';

    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      margin: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // മുകളിൽ രണ്ട് പ്രൊഫൈലുകൾ തമ്മിലുള്ള താരതമ്യം (User vs Target)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                // 1. സ്കാൻ ചെയ്ത ആൾ (ഉദാ: മായ)
                Expanded(
                  child: Column(
                    children: [
                      CircleAvatar(
                        backgroundColor: isTargetFemale ? Colors.pink.shade100 : Colors.teal.shade100,
                        child: Text(
                          isTargetFemale ? 'പെൺ' : 'ആൺ',
                          style: TextStyle(
                            color: isTargetFemale ? Colors.pink.shade900 : Colors.teal.shade900,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        targetName,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                      ),
                      Text(
                        targetClan,
                        style: const TextStyle(color: Colors.grey, fontSize: 12),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                      ),
                      // * ഇവിടെ പ്രായം (Age) മനപ്പൂർവ്വം ഒഴിവാക്കിയിരിക്കുന്നു (UI-ൽ കാണിക്കില്ല)
                    ],
                  ),
                ),
                
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8.0),
                  child: Icon(Icons.compare_arrows, color: Colors.grey, size: 28),
                ),

                // 2. സ്കാൻ ചെയ്യുന്ന ആൾ (ഉദാ: മധുസൂദനൻ)
                Expanded(
                  child: Column(
                    children: [
                      CircleAvatar(
                        backgroundColor: isUserFemale ? Colors.pink.shade100 : Colors.blue.shade100,
                        child: Text(
                          isUserFemale ? 'പെൺ' : 'ആൺ',
                          style: TextStyle(
                            color: isUserFemale ? Colors.pink.shade900 : Colors.blue.shade900,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        userName,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                      ),
                      Text(
                        userClan,
                        style: const TextStyle(color: Colors.grey, fontSize: 12),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                      ),
                      // * ഇവിടെയും പ്രായം ഒഴിവാക്കിയിരിക്കുന്നു
                    ],
                  ),
                ),
              ],
            ),

            const Divider(height: 24, thickness: 1),

            // കണക്കുകൂട്ടിയ വിളിപ്പേര് (Badge & Relation Title)
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: badgeColor, width: 1.5),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.family_restroom, color: badgeColor, size: 20),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'വിളിപ്പേര്: $relationshipTitle',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: badgeColor,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 10),

            // ആചാരപരമായ വിശദീകരണം (Description)
            Center(
              child: Text(
                description,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade700,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

