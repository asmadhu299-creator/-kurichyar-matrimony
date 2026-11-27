import 'package:flutter/material.dart';

class KinshipPickerSheet {
  static void show({
    required BuildContext context,
    required String currentSelected,
    required Function(String selectedTitle) onSelect,
  }) {
    // മെയിൻ ആപ്പിലെ ഡാറ്റ ലിസ്റ്റ്
    final Map<String, List<String>> categories = {
      'മാതാപിതാക്കൾ': ['അച്ഛൻ', 'അമ്മ'],
      'മുത്തശ്ശി-മുത്തശ്ശന്മാർ / പൂർവ്വികർ': [
        'അച്ചാച്ചൻ',
        'തടിയച്ചൻ',
        'പൂപ്പൻ',
        'അച്ചമ്മ',
        'തടിയമ്മ',
        'ചാച്ചി',
        'മുത്തശ്ശൻ',
        'മുത്തശ്ശി',
      ],
      'അച്ഛൻ/അമ്മയുടെ സഹോദരങ്ങൾ': [
        'പാപ്പൻ (ഇളയച്ഛൻ)',
        'ബാപ്പൻ / വലിയച്ഛൻ',
        'മൂത്തച്ഛൻ',
        'കുഞ്ഞമ്മ',
        'ചെറിയമ്മ',
        'ഇളയമ്മ',
        'മാമൻ / അമ്മാവൻ',
        'അമ്മായി',
      ],
      'സഹോദരങ്ങൾ': [
        'ചേട്ടൻ / ഏട്ടൻ',
        'ചേച്ചി / അക്ക',
        'അനിയൻ',
        'അനിയത്തി / പെങ്ങൾ',
        'ഏടത്തി'
      ],
      'മുറ & വിവാഹ ബന്ധങ്ങൾ': [
        'മുറച്ചെറുക്കൻ',
        'മുറപ്പെണ്ണ്',
        'അളിയൻ',
        'മച്ചനൻ',
        'നാത്തൂൻ (മച്ചനി)',
        'അമ്മായിയപ്പൻ',
        'അമ്മായിയമ്മ',
      ],
      'മക്കൾ & മരുമക്കൾ': [
        'മകൻ',
        'മകൾ',
        'മരുമകൻ',
        'മരുമകൾ',
        'കൊച്ചുമകൻ',
        'കൊച്ചുമകൾ'
      ],
    };

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.75,
          decoration: const BoxDecoration(
            color: Color(0xFFFDFBF7),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              // ഡ്രാഗ് ഹാൻഡിൽ
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'വിളിക്കേണ്ട ബന്ധപ്പേര് തിരഞ്ഞെടുക്കുക',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F1E36),
                ),
              ),
              const SizedBox(height: 8),
              const Divider(height: 1),
              Expanded(
                child: ListView(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  children: categories.entries.map((entry) {
                    return ExpansionTile(
                      initiallyExpanded: true,
                      tilePadding: EdgeInsets.zero,
                      title: Text(
                        entry.key,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF8C6D32),
                        ),
                      ),
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: entry.value.map((title) {
                            final isSelected = title == currentSelected;
                            return ChoiceChip(
                              label: Text(title),
                              selected: isSelected,
                              selectedColor: const Color(0xFF0F1E36),
                              backgroundColor: Colors.white,
                              labelStyle: TextStyle(
                                color: isSelected
                                    ? const Color(0xFFF7D070)
                                    : Colors.black87,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                fontSize: 13,
                              ),
                              side: BorderSide(
                                color: isSelected
                                    ? const Color(0xFFD4AF37)
                                    : Colors.grey.shade300,
                              ),
                              onSelected: (_) {
                                onSelect(title);
                                Navigator.pop(context);
                              },
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 12),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
