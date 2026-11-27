import 'package:flutter/material.dart';
import '../../core/utils/photo_helper.dart';

class FamilyTreeNodeCard extends StatelessWidget {
  final String fullName; // യഥാർത്ഥ പേര് (വലിയ അക്ഷരത്തിൽ കാണിക്കാൻ)
  final String relationName; // വിളിക്കുന്ന പേര് (ഉദാ: പാപ്പൻ, മാമൻ, ചേട്ടൻ)
  final String parentSide; // അച്ഛന്റെ വഴിയോ അതോ അമ്മയുടെ വഴിയോ (ഉദാ: "അച്ഛന്റെ വഴി" അല്ലെങ്കിൽ "അമ്മയുടെ വഴി")
  final String? profileImageUrl; // ഫോട്ടോ ഉണ്ടെങ്കിൽ
  final VoidCallback? onTap; // കാർഡിൽ ക്ലിക്ക് ചെയ്യുമ്പോൾ

  const FamilyTreeNodeCard({
    super.key,
    required this.fullName,
    required this.relationName,
    required this.parentSide,
    this.profileImageUrl,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bool isFatherSide = parentSide.contains("അച്ഛൻ");

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              // പ്രൊഫൈൽ ചിത്രം അല്ലെങ്കിൽ ഐക്കോൺ
              CircleAvatar(
                radius: 30,
                backgroundColor: isFatherSide ? Colors.blue.shade100 : Colors.pink.shade100,
                backgroundImage: getSafeImageProvider(profileImageUrl),
                child: getSafeImageProvider(profileImageUrl) == null
                    ? Icon(
                        Icons.person,
                        size: 35,
                        color: isFatherSide ? Colors.blue.shade700 : Colors.pink.shade700,
                      )
                    : null,
              ),
              const SizedBox(width: 16),

              // വിവരങ്ങൾ കാണിക്കുന്ന ഭാഗം
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. യഥാർത്ഥ പേര് വലിയ അക്ഷരത്തിൽ (Uppercase)
                    Text(
                      fullName.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.1,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 4),

                    // 2. വിളിക്കുന്ന പേര് / ബന്ധം (ഉദാ: മാമൻ, പാപ്പൻ)
                    Row(
                      children: [
                        const Icon(Icons.favorite_border, size: 16, color: Colors.redAccent),
                        const SizedBox(width: 4),
                        Text(
                          "വിളിക്കുന്നത്: $relationName",
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.redAccent,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    // 3. അച്ഛന്റെ വഴിയാണോ അമ്മയുടെ വഴിയാണോ എന്ന് കാണിക്കാൻ
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isFatherSide ? Colors.blue.shade50 : Colors.pink.shade50,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: isFatherSide ? Colors.blue.shade200 : Colors.pink.shade200,
                        ),
                      ),
                      child: Text(
                        parentSide, // ഉദാഹരണത്തിന്: "അച്ഛന്റെ വഴി - ചേട്ടൻ" അല്ലെങ്കിൽ "അമ്മയുടെ വഴി - മാമൻ"
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: isFatherSide ? Colors.blue.shade800 : Colors.pink.shade800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              if (onTap != null)
                const Icon(
                  Icons.arrow_forward_ios,
                  size: 16,
                  color: Colors.grey,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ഫാമിലി ട്രീ കാർഡുകൾ പ്രദർശിപ്പിക്കുന്ന സ്ക്രീൻ (Family Tree Node Card Screen)
class FamilyTreeNodeCardScreen extends StatelessWidget {
  const FamilyTreeNodeCardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // സാമ്പിൾ കുടുംബാംഗങ്ങളുടെ ലിസ്റ്റ്
    final List<Map<String, String>> sampleMembers = [
      {
        'fullName': 'രാമൻ കുറിച്ച്യൻ',
        'relationName': 'വല്യച്ഛൻ',
        'parentSide': 'അച്ഛന്റെ വഴി - മൂത്ത സഹോദരൻ',
        'imageUrl': '',
      },
      {
        'fullName': 'കേളപ്പൻ കുറിച്ച്യൻ',
        'relationName': 'ഇളയച്ഛൻ / പാപ്പൻ',
        'parentSide': 'അച്ഛന്റെ വഴി - ഇളയ സഹോദരൻ',
        'imageUrl': '',
      },
      {
        'fullName': 'മാണിക്യം കുറിച്ച്യത്തി',
        'relationName': 'അമ്മായി',
        'parentSide': 'അച്ഛന്റെ വഴി - സഹോദരി',
        'imageUrl': '',
      },
      {
        'fullName': 'ചന്തു കുറിച്ച്യൻ',
        'relationName': 'മാമൻ / കാരണവർ',
        'parentSide': 'അമ്മയുടെ വഴി - മൂത്ത സഹോദരൻ',
        'imageUrl': '',
      },
      {
        'fullName': 'ചിരുത കുറിച്ച്യത്തി',
        'relationName': 'ചിറ്റമ്മ / ഇളയമ്മ',
        'parentSide': 'അമ്മയുടെ വഴി - ഇളയ സഹോദരി',
        'imageUrl': '',
      },
      {
        'fullName': 'ഉണ്ണികൃഷ്ണൻ കുറിച്ച്യൻ',
        'relationName': 'മുറച്ചെറുക്കൻ / അളിയൻ',
        'parentSide': 'അമ്മയുടെ വഴി - മാമന്റെ മകൻ',
        'imageUrl': '',
      },
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FA),
      appBar: AppBar(
        title: const Text(
          'കുടുംബാംഗങ്ങൾ (Family Tree)',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        backgroundColor: const Color(0xFF000080), // Kurichiyar Navy
        foregroundColor: Colors.white,
        elevation: 1,
        centerTitle: true,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 12),
        itemCount: sampleMembers.length,
        itemBuilder: (context, index) {
          final member = sampleMembers[index];
          return FamilyTreeNodeCard(
            fullName: member['fullName']!,
            relationName: member['relationName']!,
            parentSide: member['parentSide']!,
            profileImageUrl: member['imageUrl']!.isNotEmpty ? member['imageUrl'] : null,
            onTap: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    '${member['fullName']} (${member['relationName']}) തിരഞ്ഞെടുത്തു',
                  ),
                  duration: const Duration(seconds: 2),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

