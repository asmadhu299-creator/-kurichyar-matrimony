import 'package:flutter/material.dart';

/// User-friendly screen shown when Family Tree feature is temporarily disabled
class FamilyTreeDisabledView extends StatelessWidget {
  final VoidCallback? onBack;

  const FamilyTreeDisabledView({super.key, this.onBack});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('കുടുംബമാല (Family Tree)',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        centerTitle: true,
        backgroundColor: const Color(0xFF000080),
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  color: Color(0xFFEFF6FF),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.build_circle_outlined,
                    size: 64, color: Color(0xFF1D4ED8)),
              ),
              const SizedBox(height: 20),
              const Text(
                'കുടുംബമാല ഫീച്ചർ താൽക്കാലികമായി അപ്‌ഡേറ്റ് ചെയ്യുകയാണ്',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B)),
              ),
              const SizedBox(height: 12),
              const Text(
                'മെയിന്റനൻസിന്റെ ഭാഗമായി കുടുംബമാല ഫീച്ചർ താൽക്കാലികമായി നിർത്തിവെച്ചിരിക്കുന്നു. നിങ്ങളുടെ കുടുംബ വിവരങ്ങൾ സുരക്ഷിതമായി സൂക്ഷിച്ചിട്ടുണ്ട്. അടുത്ത അപ്‌ഡേറ്റിൽ ഈ ഫീച്ചർ വീണ്ടും ലഭ്യമാകുന്നതാണ്.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 13, color: Color(0xFF64748B), height: 1.5),
              ),
              const SizedBox(height: 28),
              ElevatedButton.icon(
                onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back_rounded, size: 18),
                label: const Text('തിരികെ പോകുക (Go Back)',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF000080),
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
